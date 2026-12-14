import 'dart:async';

import 'package:flutter/foundation.dart';

import '../features/emergency/emergency_actions.dart';
import '../features/safe_beacon/sms_queue.dart';
import 'connectivity_provider.dart';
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
      : _sendSms = sendSms ?? EmergencyActions.sendSmsTo {
    _queue = SmsQueue(_send, store: store ?? FileSmsQueueStore());
  }

  final SendSms _sendSms;
  late final SmsQueue _queue;

  /// Swap the persistence layer. Only for tests: the default store resolves
  /// the app documents directory through path_provider, whose Android
  /// implementation is a JNI call that never returns under `flutter test`,
  /// so every widget test touching the queue would hang on the first
  /// persist. An in-memory store keeps the queue logic identical.
  void useStore(SmsQueueStore store) {
    _queue.replaceStore(store);
  }

  /// Entries dropped on the last [initialize] because they had aged past
  /// [SmsQueue.maxAge]. The safety screen surfaces this once: those messages
  /// were promised to the user and never went out.
  int expiredOnRestore = 0;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  int get pending => _queue.pending;

  Future<bool> _send(String body, String phone) => _sendSms(phone, body);

  /// Restore anything left from a previous launch and start draining when the
  /// device is online. Best-effort: never throws, never blocks first paint.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    connectivityProvider.addListener(_onConnectivityChanged);
    try {
      expiredOnRestore = await _queue.restore();
      if (expiredOnRestore > 0) notifyListeners();
      await _onConnectivityChanged();
    } catch (e) {
      debugPrint('PendingSmsService: restore failed: $e');
    }
  }

  /// Queue one message. [reportId] makes delivery idempotent across restarts.
  Future<void> enqueue(String body, String phone, {String? reportId}) async {
    _queue.enqueue(body, phone, reportId: reportId);
    notifyListeners();
    await _onConnectivityChanged();
  }

  /// Attempt delivery now. Returns how many were sent.
  Future<int> drain() async {
    final sent = await _queue.drain();
    if (sent > 0) notifyListeners();
    return sent;
  }

  Future<void> _onConnectivityChanged() async {
    if (connectivityProvider.isOnline && _queue.pending > 0) {
      await drain();
    }
  }

  @override
  void dispose() {
    connectivityProvider.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}

/// Signature of the platform SMS send, injectable for tests.
typedef SendSms = Future<bool> Function(String phone, String body);

/// App-wide instance. Initialised from `lib/main.dart`.
final PendingSmsService pendingSmsService = PendingSmsService();
