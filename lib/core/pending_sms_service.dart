import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/safe_beacon/sms_queue.dart';
import 'connectivity_provider.dart';
import 'sms_channel.dart';
import 'sms_queue_store.dart';

/// App-lifetime owner of the offline emergency-SMS queue.
///
/// The queue used to be created in `_SafetyStatusScreenState.initState()` and
/// the connectivity listener removed in that screen's `dispose()`. So the
/// promise the UI makes when the user taps "I'm in danger" offline —
/// "{count} people will be notified when the connection returns" — only held
/// while that one screen stayed mounted. Navigating away, or the OS
/// reclaiming the backgrounded app, dropped every queued message with no
/// crash, no log and no notice to the user.
///
/// Owning it here instead means the queue outlives any screen, is written to
/// disk on every mutation, and is restored on the next launch.
class PendingSmsService extends ChangeNotifier {
  PendingSmsService({SmsQueueStore? store, SendSms? sendSms})
      : _sendSms = sendSms ?? SmsChannel.send {
    _queue = SmsQueue(_send,
        store: store ?? FileSmsQueueStore(), onSent: notifyListeners);
  }

  final SendSms _sendSms;
  late final SmsQueue _queue;
  Timer? _retry;
  int _attempts = 0;

  /// Swap the persistence layer. Only for tests: the default store resolves
  /// the app documents directory through path_provider, whose Android
  /// implementation is a JNI call that never returns under `flutter test`.
  void useStore(SmsQueueStore store) => _queue.replaceStore(store);

  /// Messages given up because they had aged past [SmsQueue.maxAge]: promised
  /// to the user, never sent. MainShell says so once.
  int get expired => _queue.expired;
  int takeExpired() {
    final n = _queue.expired;
    _queue.expired = 0;
    return n;
  }

  bool _initialized = false;
  bool get isInitialized => _initialized;

  int get pending => _queue.pending;

  /// Whether the radio confirmed the message [reportId] to [phone].
  bool wasSent(String reportId, String phone) =>
      _queue.wasSent(reportId, phone);

  /// See [SmsQueue.waitingFor].
  Future<Set<String>> waitingFor(String reportId) =>
      _queue.waitingFor(reportId);

  /// Give up on what is still unsent. See [SmsQueue.forget].
  Future<void> forget(String reportId, [String? phone]) =>
      _queue.forget(reportId, phone);

  /// Try [body] once, now, and never later: for news that a newer message will
  /// replace, such as where someone is. Never asks for permission. Returns the
  /// phones the radio confirmed.
  Future<Set<String>> sendOnce(String body, List<String> phones) async {
    if (!await _permitted(ask: false)) return {};
    final sent = <String>{};
    await Future.wait(phones.map((phone) async {
      try {
        if (await _sendSms(phone, body)) sent.add(phone);
      } catch (_) {
        // Same as "not sent".
      }
    }));
    return sent;
  }

  Future<bool> _send(String body, String phone) => _sendSms(phone, body);

  /// How long a button may spin before the user is told "still waiting". The
  /// send itself carries on.
  static const Duration _uiWait = Duration(seconds: 12);

  /// Send [body] to [phones] now, and keep retrying whatever does not go.
  ///
  /// SMS needs a cell signal, not internet, so this never looks at
  /// connectivity. Without the SMS permission it opens the phone's own SMS
  /// app with the message filled in instead. The counts are what the radio
  /// confirmed, never what we hoped.
  Future<SmsReport> sendNow(
    String body,
    List<String> phones, {
    required String reportId,
  }) async {
    await _dropOpposite(reportId);
    if (phones.isEmpty) return (sent: 0, pending: 0, handedOff: false);
    // Before the permission dialog: Android may kill the app while it is open,
    // and the message must be there at the next start.
    for (final phone in phones) {
      _queue.enqueue(body, phone, reportId: reportId);
    }
    if (!await _permitted(ask: true) && await _openSmsApp(body, phones)) {
      for (final phone in phones) {
        unawaited(_queue.forget(reportId, phone));
      }
      return (sent: 0, pending: 0, handedOff: true);
    }
    _attempts = 0;
    await drain().timeout(_uiWait, onTimeout: () => 0);
    final sent = phones.where((p) => _queue.wasSent(reportId, p)).length;
    return (sent: sent, pending: phones.length - sent, handedOff: false);
  }

  /// Whether a report id stands for "I'm safe" or for a call for help. Null for
  /// anything else, such as a question.
  static bool? _saysSafe(String id) =>
      id.endsWith('-safe') || id.startsWith('safe-') || id.startsWith('household-')
          ? true
          : id.startsWith('sos-') || id.startsWith('danger-')
              ? false
              : null;

  /// "Help" that was still waiting for a signal must not arrive after "I'm
  /// safe", nor the other way round. A slow disk must not hold up the new one.
  Future<void> _dropOpposite(String reportId) async {
    final safe = _saysSafe(reportId);
    if (safe == null) return;
    try {
      await _queue
          .forgetWhere((id, _) => _saysSafe(id) == !safe)
          .timeout(const Duration(seconds: 2), onTimeout: () {});
    } catch (e) {
      debugPrint('PendingSmsService: queue unreadable: ${e.runtimeType}');
    }
  }

  static Future<bool> _permitted({required bool ask}) async {
    try {
      return ask
          ? await Permission.sms.request().isGranted
          : await Permission.sms.isGranted;
    } catch (_) {
      return true; // No plugin (tests, desktop): let the platform send decide.
    }
  }

  static Future<bool> _openSmsApp(String body, List<String> phones) async {
    try {
      return await launchUrl(Uri(
        scheme: 'sms',
        path: phones.join(';'),
        query: 'body=${Uri.encodeComponent(body)}',
      ));
    } catch (_) {
      return false;
    }
  }

  /// Restore anything left from a previous launch and keep trying for as long
  /// as the app is alive. Best-effort: never throws, never blocks first paint.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    connectivityProvider.addListener(_tryAgain);
    AppLifecycleListener(onResume: _tryAgain);
    try {
      if (await _queue.restore() > 0) notifyListeners();
      await drain();
    } catch (e) {
      debugPrint('PendingSmsService: restore failed: $e');
    }
  }

  void _tryAgain() {
    _attempts = 0;
    unawaited(drain());
  }

  /// Attempt delivery now. Returns how many were sent.
  Future<int> drain() async {
    if (_queue.pending == 0) return 0;
    final before = _queue.expired;
    final sent = await _queue.drain();
    if (_queue.expired != before) notifyListeners();
    _scheduleRetry();
    return sent;
  }

  /// 1, 2, 4, 8, then every 15 minutes. A message that keeps failing (no
  /// balance, wrong number) must not be hammered all day.
  void _scheduleRetry() {
    _retry?.cancel();
    if (!_initialized || _queue.pending == 0) return;
    final minutes = _attempts < 4 ? 1 << _attempts : 15;
    _attempts++;
    _retry = Timer(Duration(minutes: minutes), () => unawaited(drain()));
  }

  @override
  void dispose() {
    _retry?.cancel();
    connectivityProvider.removeListener(_tryAgain);
    super.dispose();
  }
}

/// What happened to one message: [sent] confirmed by the radio, [pending]
/// still being retried, or [handedOff] to the phone's own SMS app, where the
/// user has to press send.
typedef SmsReport = ({int sent, int pending, bool handedOff});

/// Signature of the platform SMS send, injectable for tests.
typedef SendSms = Future<bool> Function(String phone, String body);

/// App-wide instance. Initialised from `lib/main.dart`.
final PendingSmsService pendingSmsService = PendingSmsService();
