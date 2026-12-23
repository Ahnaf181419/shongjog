import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:background_downloader/background_downloader.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/locale_controller.dart';
import 'core/prompt_cache_warmer.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_litertlm/flutter_gemma_litertlm.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'app/app.dart';
import 'core/admin_broadcast_service.dart';
import 'core/connectivity_provider.dart';
import 'core/community_report_service.dart';
import 'core/device_registry_service.dart';
import 'core/embedder_service.dart';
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

  // Prime every locale-dependent asset cache (quick cards, districts,
  // and the six prompt-string bundles) and listen for language switches.
  await PromptCacheWarmer(localeController).start();

  // Global error handlers — capture uncaught errors in release mode where
  // debugPrint is a no-op. Without this, errors vanish silently on a
  // real phone with no logcat attached.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError] ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('[ZoneError] $error\\n$stack');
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

  // flutter_gemma 1.x is modular and registers NO inference engine on its own,
  // so this must run before any getActiveModel() call or it throws "add the
  // engine package". LiteRtLmEngine reads `.litertlm` over FFI — the only
  // Android path for Gemma 4 (its lone `.task` is a web/WASM build).
  try {
    await FlutterGemma.initialize(inferenceEngines: [LiteRtLmEngine()]);
  } catch (e) {
    debugPrint('FlutterGemma.initialize failed: $e');
  }
  try {
    await connectivityProvider.initialize();
  } catch (e) {
    debugPrint('Connectivity init failed: $e');
  }
  // Network-dependent boot (Firebase, auth, remote key, notifications,
  // broadcasts, device registry, model auto-select) runs BEHIND the first
  // frame, not in front of it. The awaited chain used to hold main()
  // hostage before runApp() — on flaky rural 2G that is seconds to
  // tens-of-seconds of black screen, on precisely the networks this app
  // targets. The splash (1.6s) covers most of the work; every step is
  // non-fatal and the offline core never depended on any of them.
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
    try {
      await FlutterDisplayMode.setHighRefreshRate();
    } catch (e) {
      debugPrint('FlutterDisplayMode failed: $e');
    }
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
  // Warm the engine in the background, so the FIRST AI tap doesn't pay for it.
  //
  // `autoSelectBestModel()` only flips state to `ready` when the weights are
  // on disk — it never loads them, so `isReady` returns true while `_model`
  // is still null. The full `getActiveModel()` load (2.5 GB mmap + tensor
  // allocation, documented at 3–10s and guarded by a 60s ceiling) was
  // therefore paid by whichever AI tool the user happened to open first, on
  // top of that tool's own generation time — and because the state already
  // said "ready", the UI had no way to show that a model load was even
  // happening. It just looked like the tool was slow.
  //
  // Deliberately NOT awaited: this must not delay the first frame. Errors
  // are swallowed because a failed warm-up costs nothing — `generate()` calls
  // `initialize()` itself and will simply retry the load on demand, exactly
  // as it did before.
  unawaited(Future(() async {
    try {
      if (await modelManager.isAnyOnDisk()) {
        final sw = Stopwatch()..start();
        await modelManager.initialize();
        debugPrint('[warmup] model ready in ${sw.elapsedMilliseconds}ms');
      }
    } catch (e) {
      debugPrint('[warmup] deferred model load failed (non-fatal): $e');
    }
  }));
  // Same pattern for the semantic-search embedder (EmbeddingGemma 300M):
  // never delays the first frame, never fatal — when absent or broken the
  // chat silently uses keyword retrieval.
  //
  // For prebuilt APKs (EMBEDDER_SOURCE=asset) the model ships in the
  // APK assets, but flutter_gemma still needs us to call install() once
  // to copy it into its docs directory. We do that here, then refresh
  // the status + create the live Embedder so the first chat message
  // doesn't pay the install cost.
  unawaited(Future(() async {
    try {
      if (embedderService.source == EmbedderSource.asset) {
        // Prebuilt APK: install copies the bundled asset into the docs
        // dir. Idempotent — if it's already there, the plugin no-ops.
        await embedderService.install();
      }
      await embedderService.refreshStatus();
      if (embedderService.status == EmbedderStatus.ready) {
        final sw = Stopwatch()..start();
        await embedderService.createEmbedder();
        debugPrint('[warmup] embedder ready in ${sw.elapsedMilliseconds}ms');
      }
    } catch (e) {
      debugPrint('[warmup] embedder load failed (non-fatal): $e');
    }
  }));
}
