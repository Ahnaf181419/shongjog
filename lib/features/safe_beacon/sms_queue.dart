import 'dart:async';
import 'dart:convert';

/// Where a queue persists itself between app launches.
///
/// An injected seam rather than direct file access: [SmsQueue] stays pure
/// Dart (no `path_provider`), so its existing unit tests keep running with no
/// harness, and the real store lives in `lib/core/sms_queue_store.dart`.
abstract class SmsQueueStore {
  Future<List<String>> load();
  Future<void> save(List<String> entries);
}

/// Pure-Dart SMS queue.
///
/// Each entry is a JSON-encoded map with `body`, `phone`, and — when the
/// caller supplies one — a `reportId` used to avoid re-sending after a
/// restart, plus a `queuedAt` timestamp used to expire stale entries.
///
/// An entry leaves the queue only once [_sendOne] confirms it, so a crash in
/// the middle of a send repeats a message rather than losing it. Sending
/// never waits for the disk.
class SmsQueue {
  final List<String> _pending = [];
  final Future<bool> Function(String body, String phone) _sendOne;

  /// Entries a running [drain] is already sending, so two overlapping drains
  /// cannot send the same message twice.
  final Map<String, Future<bool>> _inFlight = {};

  /// Optional persistence. When null the queue is memory-only.
  SmsQueueStore? _store;
  Future<int>? _restored;
  Future<void> _writes = Future.value();

  /// Entries older than this are dropped rather than delivered.
  /// A "you are in danger" SMS arriving two days late is worse than none.
  static const Duration maxAge = Duration(hours: 24);

  /// No phone can have run this queue earlier. A phone whose battery was empty
  /// often starts years back, until the network sets its clock.
  static final DateTime _oldestReal = DateTime.utc(2026, 9);

  /// Whether [at] was written by a clock that had not been set.
  static bool clockWasUnset(DateTime at) => at.isBefore(_oldestReal);

  /// How many messages were given up as too old, until somebody says so.
  int expired = 0;

  /// `"reportId|phone"` pairs already delivered, kept so a restart cannot
  /// send the same alert to the same contact twice. Capped so the persisted
  /// file cannot grow without bound.
  final List<String> _completed = [];
  static const int _maxCompleted = 100;

  // `store` is the public parameter name; `_store` is the private field. An
  // initializing formal would leak the underscore into the public API.
  // ignore: prefer_initializing_formals
  SmsQueue(this._sendOne, {SmsQueueStore? store, this.onSent}) : _store = store;

  /// Called after each confirmed message, while slower ones still wait.
  final void Function()? onSent;

  /// Pending message count.
  int get pending => _pending.length;

  /// Whether the message for [reportId] to [phone] was confirmed sent.
  bool wasSent(String reportId, String phone) =>
      _completed.contains('$reportId|$phone');

  /// The phones the message for [reportId] still has to reach, including what
  /// the previous launch left.
  Future<Set<String>> waitingFor(String reportId) async {
    await restore();
    return {
      for (final e in _pending)
        if (_decode(e) case final d? when d['reportId'] == reportId)
          '${d['phone']}',
    };
  }

  /// Stop trying to send [reportId], to everyone or only to [phone]. Also for
  /// messages left from the previous launch. One the radio already has cannot
  /// be called back.
  Future<void> forget(String reportId, [String? phone]) => forgetWhere(
      (id, to) => id == reportId && (phone == null || to == phone));

  /// The same for every message that [which] picks by report id and phone.
  Future<void> forgetWhere(
      bool Function(String reportId, String phone) which) async {
    void drop() => _pending.removeWhere((e) {
          final d = _decode(e);
          return d != null && which('${d['reportId']}', '${d['phone']}');
        });
    drop(); // Now, however slow the disk is.
    await restore();
    drop();
    unawaited(_persist());
  }

  /// Completes when everything written so far is on disk.
  Future<void> get flushed => _writes;

  /// Swap the persistence layer. Used by tests to avoid the file-backed
  /// store's path_provider dependency.
  void replaceStore(SmsQueueStore? store) {
    _store = store;
    _restored = null;
    _writes = Future.value();
  }

  /// Append a message. [reportId] is the id of the SafetyReport it belongs
  /// to; when given it makes delivery idempotent across restarts.
  void enqueue(String body, String phone, {String? reportId}) {
    _pending.add(jsonEncode({
      'body': body,
      'phone': phone,
      'reportId': ?reportId,
      'queuedAt': DateTime.now().toUtc().toIso8601String(),
    }));
    unawaited(_persist());
  }

  /// Load anything left over from a previous launch, ahead of messages
  /// already queued in this one. Runs once; later calls return the same
  /// result.
  ///
  /// Drops entries older than [maxAge] and entries already delivered. Returns
  /// the number of expired entries dropped so the caller can tell the user
  /// that a promised message never went out.
  Future<int> restore() => _restored ??= _load();

  Future<int> _load() async {
    final store = _store;
    if (store == null) return 0;
    final raw = await store.load();
    final loaded = <String>[];
    for (final entry in raw) {
      final decoded = _decode(entry);
      if (decoded == null) continue;
      if (decoded['completed'] == true) {
        final key = decoded['key'] as String?;
        if (key != null && !_completed.contains(key)) _completed.add(key);
        continue;
      }
      loaded.add(entry);
    }
    loaded.removeWhere((e) {
      final d = _decode(e)!;
      final id = d['reportId'] as String?;
      return id != null && wasSent(id, d['phone'] as String? ?? '');
    });
    _pending.insertAll(0, loaded);
    final expired = _dropExpired();
    unawaited(_persist());
    return expired;
  }

  static Map<String, dynamic>? _decode(String entry) {
    try {
      return jsonDecode(entry) as Map<String, dynamic>;
    } catch (_) {
      return null; // malformed, drop
    }
  }

  int _dropExpired() {
    final now = DateTime.now().toUtc();
    final before = _pending.length;
    for (final (i, e) in _pending.indexed.toList()) {
      final d = _decode(e);
      final at = DateTime.tryParse(d?['queuedAt'] as String? ?? '');
      if (at == null || !clockWasUnset(at) || clockWasUnset(now)) continue;
      if (_inFlight.containsKey(e)) continue;
      // Its real age is unknown. A call for help counts as new then; losing it
      // the moment the network is back would be worse.
      _pending[i] = jsonEncode({...d!, 'queuedAt': now.toIso8601String()});
    }
    _pending.removeWhere((e) {
      if (_inFlight.containsKey(e)) return false;
      final d = _decode(e);
      if (d == null || (d['phone'] as String? ?? '').isEmpty) return true;
      final at = DateTime.tryParse(d['queuedAt'] as String? ?? '');
      return at != null && now.difference(at) > maxAge;
    });
    final dropped = before - _pending.length;
    expired += dropped;
    return dropped;
  }

  void _markCompleted(Map<String, dynamic> decoded) {
    final id = decoded['reportId'] as String?;
    if (id == null) return;
    final key = '$id|${decoded['phone'] as String? ?? ''}';
    if (_completed.contains(key)) return;
    _completed.add(key);
    while (_completed.length > _maxCompleted) {
      _completed.removeAt(0);
    }
  }

  /// Writes run one at a time, and never before [restore] has read the file:
  /// saving first would erase messages left from the previous launch.
  Future<void> _persist() => _writes = _writes.then((_) async {
        final store = _store;
        if (store == null) return;
        await restore();
        await store.save([
          ..._pending,
          for (final key in _completed)
            jsonEncode({'completed': true, 'key': key}),
        ]);
      });

  /// Try every waiting message once, all at the same time, so one slow or bad
  /// number cannot hold up the rest. Failures stay queued in their original
  /// order. Returns how many were confirmed sent. Also waits for messages that
  /// another call is sending, so that the caller knows how they ended.
  Future<int> drain() async {
    _dropExpired();
    final others = _inFlight.values.toList();
    final batch = _pending.where((e) => !_inFlight.containsKey(e)).toList();
    Future<bool> send(String entry) async {
      await null; // or it could end before it is in the map
      final d = _decode(entry)!;
      var ok = false;
      try {
        ok = await _sendOne(d['body'] as String? ?? '', d['phone'] as String);
      } catch (_) {
        // Same as "not sent": it stays queued.
      }
      _inFlight.remove(entry);
      if (ok) {
        _pending.remove(entry);
        _markCompleted(d);
        onSent?.call();
      }
      return ok;
    }

    final sending = [for (final e in batch) _inFlight[e] = send(e)];
    final results = await Future.wait(sending);
    if (batch.isNotEmpty) unawaited(_persist());
    await Future.wait(others);
    return results.where((ok) => ok).length;
  }
}
