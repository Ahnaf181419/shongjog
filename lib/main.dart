import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:background_downloader/background_downloader.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/locale_controller.dart';
import 'core/prompt_cache_warmer.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'app/app.dart';
import 'core/admin_broadcast_service.dart';
import 'core/connectivity_provider.dart';
import 'core/community_report_service.dart';
import 'core/crash_log.dart';
import 'core/device_registry_service.dart';
import 'core/firebase_auth_service.dart';
import 'core/local_notification_service.dart';
import 'core/model_manager.dart';
import 'core/remote_key_service.dart';
import 'features/admin/campaign_request.dart';
import 'features/safe_beacon/safety_status_service.dart';
import 'core/pending_sms_service.dart';

/// Global key for the root [ScaffoldMessenger]. Lets background operations
/// (e.g. model download completion) show snackbars without a valid
/// [BuildContext] — the widget that started the operation may be long gone.
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Restore the persisted locale before any locale-dependent warm-up so
  // the first frame already renders in the user's chosen language.
  await localeController.ensureLoaded();

  unawaited(crashLog.start());
  // Global error handlers — capture uncaught errors in release mode where
  // debugPrint is a no-op. Without this, errors vanish silently on a
  // real phone with no logcat attached.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError] ${details.exceptionAsString()}');
    crashLog.add(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[ZoneError] $error\n$stack');
    crashLog.add(error, stack);
    return true;
  };

  // Opt every gallery pick into Android's system photo picker.
  //
  // image_picker defaults `useAndroidPhotoPicker` to FALSE, which sends
  // gallery picks through `Intent.ACTION_GET_CONTENT`. On Android 11+ that
  // intent does not resolve unless the app declares it under <queries>, and
  // it drags in the legacy storage-permission model on older devices. The
  // system photo picker needs no permission at all, shows the modern UI, and
  // only hands back the one file the user chose.
  //
  // Set once here because ImagePickerPlatform.instance is a singleton — the
  // damage scanner, mesh chat and profile screens all pick it up.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final picker = ImagePickerPlatform.instance;
    if (picker is ImagePickerAndroid) {
      picker.useAndroidPhotoPicker = true;
    }
  }

  // Nothing below may stand in front of the first frame: only the locale is
  // awaited. Each part tells its own listeners when it is ready.
  unawaited(PromptCacheWarmer(localeController).start());
  unawaited(connectivityProvider.initialize().catchError(
      (Object e) => debugPrint('Connectivity init failed: $e')));

  // Network-dependent boot (Firebase, auth, remote key, notifications,
  // broadcasts, device registry, model auto-select) runs BEHIND the first
  // frame, not in front of it. The awaited chain used to hold main()
  // hostage before runApp() — on flaky rural 2G that is seconds to
  // tens-of-seconds of black screen, on precisely the networks this app
  // targets. Every step is non-fatal and the offline core never depended on any of them.
  unawaited(_initBackendServices());

  // Deliberately NOT `dart:io`'s Platform.isAndroid. That compiles fine for
  // web but throws `Unsupported operation: Platform._operatingSystem` at
  // runtime — and because this check sits outside the try/catch below, the
  // throw aborted main() before runApp(), leaving the web build stuck on the
  // #89CFF0 HTML splash forever. defaultTargetPlatform is web-safe, and the
  // kIsWeb guard keeps it honest: on web it reports the host OS, which can
  // legitimately be `android` in a mobile browser where this plugin has no
  // implementation.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    unawaited(FlutterDisplayMode.setHighRefreshRate().catchError(
        (Object e) => debugPrint('FlutterDisplayMode failed: $e')));
  }
  runApp(const ShongjogApp());
}

/// Network-dependent boot chain — everything here used to run awaited in
/// `main()` before `runApp()`. Order is preserved exactly; only the timing
/// moved. Each step stays individually non-fatal.
Future<void> _initBackendServices() async {
  // Unsent emergency SMS first: they need only a cell signal and a local file,
  // so nothing network-bound may stand in front of them.
  unawaited(pendingSmsService.initialize());
  // Same reasoning for the on-device model: picking it reads the disk only.
  try {
    await modelManager.autoSelectBestModel();
  } catch (e) {
    debugPrint('Model auto-select failed: $e');
  }
  // Firestore backend for the admin panel (campaigns, broadcasts, safety
  // reports) — cross-device sync so an admin on one phone can see data
  // submitted on another. Anonymous auth only, no PII beyond what the
  // existing local services already store. Non-fatal: the app must still
  // boot and work fully offline if Firebase is unreachable (no network on
  // first launch, or no Firebase project configured at all).
  //
  // No explicit `options:` — this is an Android-only build, and the
  // `com.google.gms.google-services` Gradle plugin (android/app/build.gradle.kts)
  // reads android/app/google-services.json at build time and wires the
  // native config automatically. That's also why there's no
  // `firebase_options.dart` / `flutterfire configure` step for this project.
  try {
    await Firebase.initializeApp();
    await firebaseAuthService.ensureSignedIn();
    // Before any service subscribes: the admin flag decides WHICH Firestore
    // query they issue, and a non-admin device must not send one the rules
    // will reject wholesale.
    await firebaseAuthService.loadAdminFlag();
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }
  // Pull the cloud-AI key from Firestore into the device's secure store, so
  // the published APK can ship with NO key compiled into it (a --dart-define
  // key is a plaintext literal in libapp.so — one `grep` recovers it from a
  // public download). Runs in this background task rather than awaited in
  // main(): the tier order runs on-device Gemma FIRST even when online, so
  // a key landing a few seconds after launch only delays the first
  // cloud-tier *fallback* — never the primary path. One small doc read,
  // served from Firestore's offline cache on every launch after the first.
  try {
    await remoteKeyService.syncOrRevoke();
  } catch (e) {
    debugPrint('RemoteKeyService sync failed: $e');
  }
  // Must precede adminBroadcastService.initialize(): that subscribes to the
  // broadcast stream, and the first inbound broadcast raises a tray
  // notification through this service.
  try {
    await localNotificationService.initialize();
  } catch (e) {
    debugPrint('LocalNotificationService init failed: $e');
  }
  // Reconcile in-flight model downloads that completed or were killed while
  // the app was suspended or swiped away: WorkManager may have finished the
  // 2.47 GB pull natively, and rescheduleKilledTasks re-enqueues interrupted
  // ones. ModelManager's on-disk size check picks the result up from there.
  try {
    await FileDownloader().start(autoCleanDatabase: true);
  } catch (e) {
    debugPrint('FileDownloader start failed: $e');
  }
  try {
    await adminBroadcastService.initialize();
  } catch (e) {
    debugPrint('AdminBroadcastService init failed: $e');
  }
  // Registers this device in `users/{uid}` and starts its heartbeat, so the
  // admin panel's Users page and stat row reflect every device running the
  // app — not just the Bluetooth peers within mesh range of the admin.
  try {
    await deviceRegistryService.initialize();
  } catch (e) {
    debugPrint('DeviceRegistryService init failed: $e');
  }
  try {
    await campaignRequestService.initialize();
  } catch (e) {
    debugPrint('CampaignRequestService init failed: $e');
  }
  try {
    safetyStatusService.initialize();
  } catch (e) {
    debugPrint('SafetyStatusService init failed: $e');
  }
  // Community damage reports (Phase 5): the pending count on the
  // coordinator dashboard must be live before an admin opens it.
  try {
    await communityReportService.initialize();
  } catch (e) {
    debugPrint('CommunityReportService init failed: $e');
  }
  _startOnlineLater();
}

/// After a first start without internet there is no account, and the server
/// has cut every listener off. Catch up as soon as there is one.
void _startOnlineLater() {
  try {
    if (firebaseAuthService.uid != null) return;
  } catch (_) {
    return; // no Firebase
  }
  Timer? timer;
  var busy = false;
  Future<void> attempt() async {
    if (busy || timer == null || !connectivityProvider.isOnline) return;
    busy = true;
    try {
      if (!await firebaseAuthService.signedIn()) return;
      timer?.cancel();
      timer = null;
      adminBroadcastService.resubscribe();
      campaignRequestService.resubscribe();
      await deviceRegistryService.registerSelf();
      await remoteKeyService.syncOrRevoke();
    } catch (e) {
      debugPrint('Late start failed: ${e.runtimeType}');
    } finally {
      busy = false;
    }
  }

  timer = Timer.periodic(const Duration(minutes: 2), (_) => attempt());
  connectivityProvider.addListener(attempt);
}
