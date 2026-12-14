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
/// [drain] attempts to send every queued message via the injected
/// [sendOne] callback. On failure the message is re-queued at the
/// head so the next drain will retry it first.
///
/// The queue has no built-in connectivity awareness — the
/// `safe_beacon` screen wires the connectivity_provider stream to
/// call [drain] when the device comes online.
class SmsQueue {
  final List<String> _pending = [];
  final Future<bool> Function(String body, String phone) _sendOne;

  /// Optional persistence. When null the queue is memory-only, which is
  /// exactly the pre-existing behaviour and what the unit tests use.
  SmsQueueStore? _store;

  /// Entries older than this are dropped on [restore] rather than delivered.
  /// A "you are in danger" SMS arriving two days late is worse than none.
  static const Duration maxAge = Duration(hours: 24);

  /// `"reportId|phone"` pairs already delivered, kept so a restart cannot
  /// send the same alert to the same contact twice. Capped so the persisted
  /// file cannot grow without bound.
  final List<String> _completed = [];
  static const int _maxCompleted = 100;

  // `store` is the public parameter name; `_store` is the private field. An
  // initializing formal would leak the underscore into the public API.
  // ignore: prefer_initializing_formals
  SmsQueue(this._sendOne, {SmsQueueStore? store}) : _store = store;

  /// Pending message count.
  int get pending => _pending.length;

  /// Swap the persistence layer. Used by tests to avoid the file-backed
  /// store's path_provider dependency.
  void replaceStore(SmsQueueStore? store) {
    _store = store;
  }

  /// Append a message. If the queue is empty, the caller may call
  /// [drain] immediately; if it's non-empty, the message waits.
  ///
  /// [reportId] is the id of the SafetyReport this message belongs to; when
  /// given it makes delivery idempotent across restarts.
  void enqueue(String body, String phone, {String? reportId}) {
    _pending.add(jsonEncode({
      'body': body,
      'phone': phone,
      'reportId': ?reportId,
      'queuedAt': DateTime.now().toUtc().toIso8601String(),
    }));
    unawaited(_persist());
  }

  /// Load anything left over from a previous launch.
  ///
  /// Drops entries older than [maxAge] and entries already delivered. Returns
  /// the number of expired entries dropped so the caller can tell the user
  /// that a promised message never went out.
  Future<int> restore() async {
    final store = _store;
    if (store == null) return 0;
    final raw = await store.load();
    _pending.clear();
    _completed.clear();
    var expired = 0;
    final now = DateTime.now().toUtc();
    for (final entry in raw) {
      Map<String, dynamic> decoded;
      try {
        decoded = jsonDecode(entry) as Map<String, dynamic>;
      } catch (_) {
        continue; // malformed, drop
      }
      if (decoded['completed'] == true) {
        final key = decoded['key'] as String?;
        if (key != null) _completed.add(key);
        continue;
      }
      final queuedAt = DateTime.tryParse(decoded['queuedAt'] as String? ?? '');
      if (queuedAt != null && now.difference(queuedAt) > maxAge) {
        expired++;
        continue;
      }
      final id = decoded['reportId'] as String?;
      final phone = decoded['phone'] as String? ?? '';
      if (id != null && _completed.contains('$id|$phone')) continue;
      _pending.add(entry);
    }
    await _persist();
    return expired;
  }

  void _markCompleted(Map<String, dynamic> decoded) {
    final id = decoded['reportId'] as String?;
    if (id == null) return;
    final phone = decoded['phone'] as String? ?? '';
    final key = '$id|$phone';
    if (_completed.contains(key)) return;
    _completed.add(key);
    while (_completed.length > _maxCompleted) {
      _completed.removeAt(0);
    }
  }

  Future<void> _persist() async {
    final store = _store;
    if (store == null) return;
    await store.save([
      ..._pending,
      for (final key in _completed) jsonEncode({'completed': true, 'key': key}),
    ]);
  }

  /// Drain until either the queue is empty or a send fails.
  /// Failed entries are skipped (moved to a retry list) so one
  /// bad contact does not block the remaining ones.
  Future<int> drain() async {
    final List<String> retry = [];
    int sent = 0;
    while (_pending.isNotEmpty) {
      final entry = _pending.removeAt(0);
      final Map<String, dynamic> decoded;
      try {
        decoded = jsonDecode(entry) as Map<String, dynamic>;
      } catch (_) {
        // Malformed entry, drop it.
        continue;
      }
      final body = decoded['body'] as String? ?? '';
      final phone = decoded['phone'] as String? ?? '';
      if (phone.isEmpty) continue;
      final ok = await _sendOne(body, phone);
      if (!ok) {
        retry.add(entry);
        continue;
      }
      _markCompleted(decoded);
      sent++;
    }
    // Re-queue failed entries at the head for the next drain attempt.
    _pending.insertAll(0, retry);
    // Persist AFTER the drain, so a crash mid-drain leaves the unsent
    // entries on disk rather than losing them.
    await _persist();
    return sent;
  }
}