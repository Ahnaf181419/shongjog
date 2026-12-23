import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Signature of the platform call that actually raises a notification.
/// Swapped out in tests — [FlutterLocalNotificationsPlugin] is a hard
/// singleton with no injection seam, so the seam lives here instead.
typedef NotificationSink = Future<void> Function(
    int id, String title, String body);

/// System-tray notifications for admin broadcasts and incoming mesh calls.
///
/// **This is deliberately not FCM push.** Delivering to a phone whose app is
/// fully closed needs a server holding a service-account credential to call
/// the FCM HTTP v1 API — a client cannot send to other devices, and the
/// Cloud Function that would do it requires the paid Blaze plan. So this
/// rides the Firestore snapshot stream [AdminBroadcastService] already keeps
/// open: when a broadcast written by another device arrives, that device
/// raises the notification locally. The user-visible result is the same — a
/// real tray notification on every device, not just the admin's — with the
/// documented limit that this device's isolate must be alive to receive the
/// snapshot (foreground, or backgrounded but not yet reaped by Android).
///
/// Every method swallows its failures. A missing notification must never
/// take down an emergency app: the in-app bell on the home screen is the
/// source of truth, and this is an escalation on top of it.
class LocalNotificationService {
  LocalNotificationService();

  // ── Admin broadcast channel ──────────────────────────────────────────
  static const String channelId = 'shongjog_broadcasts';
  static const String channelName = 'জরুরি ঘোষণা';
  static const String channelDescription =
      'কর্তৃপক্ষের পাঠানো জরুরি বার্তা';

  // ── Incoming mesh call channel ────────────────────────────────────────
  static const String callChannelId = 'shongjog_calls';
  static const String callChannelName = 'মেশ কল';
  static const String callChannelDescription =
      'অফলাইন মেশ নেটওয়ার্ক থেকে আসা কল';

  /// Status-bar icon.
  ///
  /// This used to be `@mipmap/ic_launcher` — a resource that does not exist in
  /// this project. The launcher icon is named `launcher_icon`, so Android
  /// resolved the identifier to 0, and posting a notification with
  /// `setSmallIcon(0)` is rejected with "Invalid notification (no valid small
  /// icon)". Every broadcast notification failed at the platform boundary.
  ///
  /// It is also a dedicated monochrome asset rather than the launcher icon.
  /// Android renders a small icon's ALPHA CHANNEL ONLY and tints it, so a
  /// full-colour icon collapses to a solid white blob — the blue ground and
  /// the navy S both become opaque. `ic_notification` is the S alone as a
  /// silhouette, generated at 24/36/48/72/96px.
  static const String smallIcon = '@drawable/ic_notification';

  /// Accent applied to the tinted small icon and the app name in the shade.
  ///
  /// Hardcoded rather than read from `ShongjogTheme.ocean`: `core/` does not
  /// depend on the `app/` theme layer, and inverting that for one colour is
  /// not worth it. Keep in step with docs/design.md §5.1 if the brand moves.
  static const Color accent = Color(0xFF0369A1);

  /// Test seam — set to intercept [show] instead of hitting the platform
  /// channel. Mirrors `debugFilesDirOverride` on the persistence services.
  @visibleForTesting
  NotificationSink? debugSinkOverride;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  FlutterLocalNotificationsPlugin get _plugin =>
      FlutterLocalNotificationsPlugin();

  /// Set up the plugin. Safe to call more than once. Asks for nothing: see
  /// [askPermission].
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (debugSinkOverride != null) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(smallIcon),
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService: initialize failed: $e');
    }
  }

  /// Ask for Android 13's notification permission. Onboarding asks with the
  /// reason beside it; the shell calls this for anyone who skipped that page,
  /// because a warning nobody sees is worth nothing. Android shows no dialog
  /// once the question has been answered for good.
  Future<void> askPermission() async {
    if (debugSinkOverride != null) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('LocalNotificationService: permission request failed: $e');
    }
  }

  /// Raise a notification. [id] should be stable per message so the same
  /// broadcast arriving twice (e.g. a snapshot replay after reconnect)
  /// updates one notification rather than stacking duplicates.
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    final sink = debugSinkOverride;
    if (sink != null) {
      await sink(id, title, body);
      return;
    }
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: smallIcon,
            color: accent,
            styleInformation: BigTextStyleInformation(''),
          ),
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService: show failed: $e');
    }
  }

  /// Raise an incoming-call notification with max importance (heads-up +
  /// full-screen intent when backgrounded). [callerName] is the display
  /// name of the remote peer. [onTap] is invoked when the user taps the
  /// notification.
  Future<void> showCallNotification({
    required String callerName,
    required VoidCallback? onTap,
    String? titleOverride,
    String? bodyOverride,
  }) async {
    // Locale-aware title/body (user-reported 2026-09-09: English mode
    // still showed the Bangla tray text). Callers that have a context
    // pass the localized strings; the Bangla fallback keeps the
    // no-context call sites (and tests) unchanged.
    final title = titleOverride ?? 'মেশ কল';
    final body = bodyOverride ?? '$callerName আপনাকে কল করছে';
    if (debugSinkOverride != null) {
      await debugSinkOverride!(
        _callNotificationId,
        title,
        body,
      );
      onTap?.call();
      return;
    }
    try {
      // Create the call notification channel on first use.
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          callChannelId,
          callChannelName,
          description: callChannelDescription,
          importance: Importance.max,
          enableVibration: true,
          enableLights: true,
        ),
      );

      await _plugin.show(
        id: _callNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            callChannelId,
            callChannelName,
            channelDescription: callChannelDescription,
            importance: Importance.max,
            priority: Priority.max,
            fullScreenIntent: true,
            // No custom `sound`: naming a raw resource that is not shipped
            // makes the plugin reject the whole notification. The channel's
            // default sound plays instead.
            styleInformation: const BigTextStyleInformation(''),
          ),
        ),
      );
    } catch (e) {
      debugPrint('LocalNotificationService: showCallNotification failed: $e');
    }
    onTap?.call();
  }

  /// Dismiss the incoming-call notification (e.g. when call is answered).
  Future<void> dismissCallNotification() async {
    try {
      await _plugin.cancel(id: _callNotificationId);
    } catch (_) {}
  }

  static const int _callNotificationId = 999001;
}

/// App-wide singleton — one per app instance.
final LocalNotificationService localNotificationService =
    LocalNotificationService();
