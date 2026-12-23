import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/device_capability.dart';
import 'package:shongjog/core/model_manager.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/home/air_quality_card.dart';
import 'package:shongjog/features/home/crisis_mode.dart';
import 'package:shongjog/features/home/home_screen.dart';
import 'package:shongjog/features/home/live_hazards_card.dart';
import 'package:shongjog/features/home/marine_card.dart';
import 'package:shongjog/features/home/threat_adapters.dart';
import 'package:shongjog/features/home/threat_banner.dart';
import 'package:shongjog/features/weather/weather_card.dart';
import 'package:shongjog/main.dart';
import 'package:shongjog/l10n/app_localizations.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Widget wrapHome({
    ValueChanged<int>? onNavigateToTab,
    bool reduceMotion = false,
  }) {
    return MaterialApp(
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      scaffoldMessengerKey: scaffoldMessengerKey,
      // reduceMotion overrides MediaQuery.disableAnimations for the whole
      // subtree — the flag design.md §5.5 says every animation must respect.
      home: reduceMotion
          ? Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: HomeScreen(onNavigateToTab: onNavigateToTab),
              ),
            )
          : HomeScreen(onNavigateToTab: onNavigateToTab),
      routes: {
        '/settings': (_) => const Scaffold(body: Center(child: Text('Settings'))),
        '/emergency-contacts': (_) =>
            const Scaffold(body: Center(child: Text('Contacts'))),
        '/safe-beacon': (_) =>
            const Scaffold(body: Center(child: Text('SafeBeacon'))),
      },
    );
  }

  /// Pump once past the first frame (animations never settle — the status
  /// dot and breathing pulse run forever by design).
  Future<void> pumpOnce(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));  }

  /// The home list is a lazy [ListView]: children below the fold are not
  /// instantiated, so a card that moved further down the page is not in
  /// the tree until it is scrolled to.
  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.dragUntilVisible(
      target,
      find.byType(ListView),
      const Offset(0, -220),
    );
    await tester.pump();
  }

  group('HomeScreen', () {
    setUp(() => WeatherCard.debugSkipGps = true);
    tearDown(() => WeatherCard.debugSkipGps = false);

    testWidgets('renders app bar with profile title', (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // The AppBar title is now a _ProfileTitle widget (avatar + name).
      // With no profile set, it shows a person icon.
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    });

    testWidgets('renders 2-tile emergency triad + AppBar 999 pill',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // Audit N1b (2026-09-08): this test previously expected 'জরুরি কার্ড'
      // and 'নিকটস্থ আশ্রয়' — tiles that no longer exist. The cards entry
      // moved to the কার্ড tab; the triad is now triage + status beacon
      // (plus a directory tile below). Updated to the current labels.
      expect(find.text('জরুরি সহায়ক'), findsOneWidget);
      expect(find.text('আমার অবস্থা জানান'), findsOneWidget);
      expect(find.text('জরুরি নম্বর'), findsOneWidget);
      // জরুরি কল lives in the AppBar pill exactly once.
      expect(find.text('জরুরি কল'), findsOneWidget);
      // Settings still in AppBar — must NOT appear in body.
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
    });

    testWidgets('app bar shows জরুরি কল pill left of settings icon',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      final pillBox = tester.getRect(find.text('জরুরি কল'));
      final settingsBox = tester.getRect(find.byIcon(Icons.settings_rounded));
      // The meaningful invariant: pill is to the left of settings. Y-axis
      // alignment is incidental (the pill has its own vertical padding).
      expect(pillBox.right, lessThan(settingsBox.left + 1));
    });

    testWidgets('app bar জরুরি কল pill routes to emergency contacts',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      await tester.tap(find.text('জরুরি কল'));
      // Pump the page transition without pumpAndSettle — the hero
      // press-scale + the breathing dot are infinite by design.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // wrapHome stubs /emergency-contacts with a Scaffold that renders
      // 'Contacts' as body text.
      expect(find.text('Contacts'), findsOneWidget);
    });

    testWidgets('renders status line', (tester) async {
      // Force offline branch so this test deterministically exercises the
      // label the rest of the test file was written against.
      connectivityProvider.debugSetOnline(false);
      addTearDown(() => connectivityProvider.debugSetOnline(true));
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.text('অফলাইনে চলে'), findsOneWidget);
      // The old "data ready" chip was a constant, not a fact.
      expect(find.text('তথ্য প্রস্তুত'), findsNothing);
    });

    testWidgets('status line shows online label when provider reports online',
        (tester) async {
      connectivityProvider.debugSetOnline(true);
      addTearDown(() => connectivityProvider.debugSetOnline(false));
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.text('অনলাইনে চলছে'), findsOneWidget);
      // The old "data ready" chip was a constant, not a fact.
      expect(find.text('তথ্য প্রস্তুত'), findsNothing);
      expect(find.text('অফলাইনে চলে'), findsNothing);
    });

    testWidgets('status line flips when connectivity changes', (tester) async {
      connectivityProvider.debugSetOnline(true);
      addTearDown(() => connectivityProvider.debugSetOnline(false));
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.text('অনলাইনে চলছে'), findsOneWidget);

      connectivityProvider.debugSetOnline(false);
      await tester.pump();
      expect(find.text('অফলাইনে চলে'), findsOneWidget);
      expect(find.text('অনলাইনে চলছে'), findsNothing);
    });

    testWidgets('renders weather card in some state', (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // Real weather fetches never complete in widget tests, so the card
      // is in skeleton / offline state. Verifying the widget type itself
      // is present guarantees the new WeatherCard replaces the old tile.
      expect(find.byType(WeatherCard), findsOneWidget);
      // Every state label contains 'আবহাওয়া' for consistency.
      final hasBangla = find.textContaining('আবহাওয়া').evaluate().isNotEmpty;
      expect(hasBangla, isTrue);
    });

    testWidgets('mounts the air quality card', (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // Offline (the test default) collapses the card to a SizedBox, but
      // the widget must be mounted — it was fully implemented (with a
      // service test) yet never referenced before this.
      expect(find.byType(AirQualityCard), findsOneWidget);
    });

    testWidgets('infinite animations fall silent under reduced motion',
        (tester) async {
      await tester.pumpWidget(wrapHome(reduceMotion: true));
      await pumpOnce(tester);
      // The glow tile and the offline dot must not have started their
      // repeating controllers: nothing may be scheduling frames.
      expect(tester.binding.transientCallbackCount, 0);

      // Sanity-check the probe itself: with motion enabled the same tree
      // does tick (the glow runs by design), so a 0 above means the gate
      // works — not that the animations vanished.
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
    });

  });

  // ════════════════════════════════════════════════════════════════
  //  Download progress chip — visible on Home when modelManager reports
  //  a variant downloading. Lets the user leave Settings mid-download.
  // ════════════════════════════════════════════════════════════════
  group('HomeScreen download progress chip', () {
    setUp(() {
      WeatherCard.debugSkipGps = true;
      for (final v in ModelVariant.values) {
        modelManager.debugClearDownloadingState(v);
      }
    });

    tearDown(() {
      WeatherCard.debugSkipGps = false;
      for (final v in ModelVariant.values) {
        modelManager.debugClearDownloadingState(v);
      }
    });

    testWidgets('shows progress chip when a variant is downloading',
        (tester) async {
      modelManager.debugSetDownloadingState(ModelVariant.e2b, 0.45);
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.textContaining('ডাউনলোড'), findsWidgets);
      expect(find.textContaining('৪৫'), findsWidgets);
    });

    testWidgets('updates percentage when progress changes', (tester) async {
      modelManager.debugSetDownloadingState(ModelVariant.e2b, 0.45);
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.textContaining('৪৫'), findsWidgets);

      modelManager.debugSetDownloadingState(ModelVariant.e2b, 0.80);
      await tester.pump();
      expect(find.textContaining('৮০'), findsWidgets);
    });

    testWidgets('hides progress chip when no download is active',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // "মডেল ডাউনলোড" is the chip text — must not appear when idle.
      expect(find.textContaining('মডেল ডাউনলোড'), findsNothing);
    });

    testWidgets('hides chip after download completes', (tester) async {
      modelManager.debugSetDownloadingState(ModelVariant.e2b, 0.90);
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      expect(find.textContaining('ডাউনলোড'), findsWidgets);

      modelManager.debugClearDownloadingState(ModelVariant.e2b);
      await tester.pump();
      expect(find.textContaining('মডেল ডাউনলোড'), findsNothing);
    });

    testWidgets('shows completion snackbar when download finishes',
        (tester) async {
      modelManager.debugSetDownloadingState(ModelVariant.e2b, 0.95);
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);

      // Simulate download completing: state goes downloading → not-downloaded.
      modelManager.debugClearDownloadingState(ModelVariant.e2b);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(SnackBar), findsOneWidget);
      // No variant ended up on disk, so the honest result is "failed". This
      // used to look for 'প্রস্তুত' and matched the constant "data ready" chip.
      expect(find.textContaining('ডাউনলোড ব্যর্থ'), findsOneWidget);
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  Cockpit — Home goes state-adaptive around threatStateService.
  //  Levels are forced through the service's real update() API (the
  //  same path the feed adapters take), so these tests exercise the
  //  real evaluator, not a test-only back door.
  // ════════════════════════════════════════════════════════════════
  group('HomeScreen Cockpit (threat state)', () {
    setUp(() {
      WeatherCard.debugSkipGps = true;
      // Mocked prefs so the TTS announce gate resolves deterministically
      // (auto-read off) instead of hitting a missing plugin channel.
      SharedPreferences.setMockInitialValues({});
      // Offline keeps the cockpit's own fetch pass silent, so the
      // forced levels below are the only input.
      connectivityProvider.debugSetOnline(false);
    });

    tearDown(() {
      WeatherCard.debugSkipGps = false;
      threatStateService.reset();
      nearestShelterKm.value = null;
      hasShelterList.value = false;
    });

    testWidgets('peace: no banner, exactly the familiar dashboard',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // Every card of today's home is still mounted…
      expect(find.byType(WeatherCard), findsOneWidget);
      expect(find.byType(LiveHazardsCard), findsOneWidget);
      // …the two below the fold are only instantiated once scrolled to.
      await scrollTo(tester, find.byType(MarineCard));
      expect(find.byType(MarineCard), findsOneWidget);
      await scrollTo(tester, find.byType(AirQualityCard));
      expect(find.byType(AirQualityCard), findsOneWidget);
      expect(find.text('জরুরি সহায়ক'), findsOneWidget);
      expect(find.text('আমার অবস্থা জানান'), findsOneWidget);
      // …and no cockpit surface appeared.
      expect(find.byType(ThreatBanner), findsNothing);
    });

    testWidgets('threat refresh runs every 15 minutes and on resume',
        (tester) async {
      // The shelter asset read is real I/O; give it real time to finish.
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump();
        }
      }

      // An earlier test may have left a half-finished read in the cache.
      rootBundle.clear();
      await tester.pumpWidget(wrapHome());
      await settle();

      // Every pass re-reads the shelter list, which is empty, so a forced
      // true flips back only if a pass really ran.
      hasShelterList.value = true;
      await tester.pump(const Duration(minutes: 14));
      expect(hasShelterList.value, isTrue);
      await tester.pump(const Duration(minutes: 1));
      await settle();
      expect(hasShelterList.value, isFalse);

      hasShelterList.value = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle();
      expect(hasShelterList.value, isFalse);
    });

    testWidgets('watch: banner strip renders with the watch label, '
        'dashboard intact', (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // A live low-severity regional signal → watch, via the real path.
      threatStateService.update(hazards: const [
        HazardSignal(
          source: HazardSource.eonet,
          type: HazardType.flood,
          severity: SignalSeverity.unknown,
          isActive: true,
        ),
      ]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ThreatBanner), findsOneWidget);
      expect(
        find.text('দুর্যোগের আভাস রয়েছে — প্রস্তুতি সম্পন্ন করুন'),
        findsOneWidget,
      );
      // Watch only ADDS the strip — the rest of home is untouched.
      expect(find.byType(WeatherCard), findsOneWidget);
      expect(find.byType(LiveHazardsCard), findsOneWidget);
    });

    testWidgets('warning: banner renders with the warning label',
        (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      // Cyclonic-storm wind → warning, via the real path.
      threatStateService.update(
        weather: const WeatherSignal(windKph: 70),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ThreatBanner), findsOneWidget);
      expect(
        find.text(
            'বড় বিপদের আশঙ্কা — কোথায় আশ্রয় নেবেন, এখনই জেনে রাখুন'),
        findsOneWidget,
      );
      // Shelter distance line omits itself without a GPS fix.
      expect(find.textContaining('নিকটস্থ আশ্রয়'), findsNothing);
      // With no verified list it says so and names who to ask.
      expect(find.textContaining('যাচাই করা আশ্রয়কেন্দ্রের তালিকা নেই'),
          findsOneWidget);
      expect(find.textContaining('ইউনিয়ন পরিষদ'), findsOneWidget);
    });

    testWidgets('crisis: three giant targets, everything else REMOVED',
        (tester) async {
      var tab = -1;
      await tester.pumpWidget(wrapHome(onNavigateToTab: (i) => tab = i));
      await pumpOnce(tester);
      // A crisis-flagged broadcast → crisis, via the real path.
      threatStateService.update(
        broadcast: const BroadcastSignal(isCrisis: true),
      );
      await tester.pump();
      // Pump past the AnimatedSwitcher fade (durBase 250ms) so the
      // outgoing dashboard is gone — without pumpAndSettle, the
      // breathing dot ticks forever by design.
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('জরুরি অবস্থা'), findsOneWidget);
      expect(find.text('সাহায্য চাই'), findsOneWidget);
      expect(find.text('আমি ঠিক আছি'), findsOneWidget);
      expect(find.text('আশ্রয়'), findsOneWidget);
      // Radical subtraction: no card survives into crisis mode.
      expect(find.byType(WeatherCard), findsNothing);
      expect(find.byType(LiveHazardsCard), findsNothing);
      expect(find.byType(MarineCard), findsNothing);
      expect(find.byType(AirQualityCard), findsNothing);
      expect(find.byType(ThreatBanner), findsNothing);
      expect(find.text('জরুরি সহায়ক'), findsNothing);

      // Tap targets are giant: all three are well past the 96dp minimum
      // (itself double the 48dp accessibility floor).
      final targets = find.descendant(
        of: find.byType(CrisisMode),
        matching: find.byType(InkWell),
      );
      expect(targets, findsNWidgets(3));
      for (final element in targets.evaluate()) {
        final size = tester.getSize(
          find.byWidgetPredicate((w) => identical(w, element.widget)),
        );
        expect(size.height, greaterThanOrEqualTo(96));
        expect(size.width, greaterThan(200));
      }

      // Shelter target switches to the shelter tab (index 4).
      await tester.tap(find.text('আশ্রয়'));
      await tester.pump();
      expect(tab, 4);

      // I'm-safe target routes to the existing safe-beacon screen.
      await tester.tap(find.text('আমি ঠিক আছি'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('SafeBeacon'), findsOneWidget);
    });

    testWidgets('crisis: nearest shelter line appears with Bangla '
        'numerals when distance is known', (tester) async {
      await tester.pumpWidget(wrapHome());
      await pumpOnce(tester);
      nearestShelterKm.value = 2.4;
      threatStateService.update(
        broadcast: const BroadcastSignal(isCrisis: true),
      );
      await tester.pump();
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('নিকটস্থ আশ্রয়: ২.৪ কিমি'), findsOneWidget);
    });
  });
}
