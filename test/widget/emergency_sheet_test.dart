import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/features/emergency/emergency_sheet.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'fake_url_launcher.dart';
import 'sos_session_screen_test.dart'
    show countDown, endSos, holdSos, mockVoice;
import 'test_app.dart' show mockNoLocation, mockSmsPermission;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    pendingSmsService.useStore(MemorySmsQueueStore());
  });
  Widget wrapEmergency() {
    return MaterialApp(
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const EmergencySheet(),
    );
  }

  group('EmergencySheet', () {
    testWidgets('renders 999 number', (tester) async {
      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();
      expect(find.text('৯৯৯'), findsOneWidget);
    });

    testWidgets('renders SOS link', (tester) async {
      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();
      expect(find.text('পরিবর্তে SOS পাঠান'), findsOneWidget);
    });

    testWidgets('has exactly one draggable knob (no duplicate)', (tester) async {
      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();

      // The slide-to-confirm should have exactly one GestureDetector on
      // the knob (not two overlapping ones).
      final gestureDetectors = find
          .bySubtype<GestureDetector>()
          .evaluate()
          .where((e) {
            final gd = e.widget as GestureDetector;
            return gd.onHorizontalDragUpdate != null;
          })
          .length;

      expect(gestureDetectors, 1,
          reason: 'Slide knob should have exactly one drag handler');
    });

    testWidgets('shows slide instruction text', (tester) async {
      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();
      // Should show the slide instruction
      expect(
        find.textContaining('স্লাইড'),
        findsWidgets,
      );
    });
  });

  // ── Plan 008: the slide-to-confirm had no behavioural test ──────────────
  //
  // The drag calls _confirmDial() (dials 999), which was never executed under
  // test — the cases above assert static text
  // only. This repo has already shipped a "button does nothing" bug on the
  // sibling SOS composer (audit F2, 2026-09-08); the composer got a
  // regression test afterwards and this sheet did not.
  group('EmergencySheet — slide to confirm', () {
    const knob = Key('emergencySlideKnob');

    testWidgets('a completed slide dials the emergency number', (tester) async {
      final launcher = installFakeUrlLauncher();

      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();

      // One large delta is enough: onHorizontalDragUpdate accumulates
      // d.delta.dx / maxDrag and clamps at 1.0.
      await tester.drag(find.byKey(knob), const Offset(1000, 0));
      await tester.pumpAndSettle();

      expect(launcher.launchedUrls, isNotEmpty,
          reason: 'a completed slide must actually attempt to dial');
      expect(launcher.launchedUrls.single, startsWith('tel:'));
    });

    testWidgets('a partial slide does not dial', (tester) async {
      // Protects the user who brushes the control in a pocket or drags with a
      // shaking hand: the code requires >= 0.9 of the track.
      final launcher = installFakeUrlLauncher();

      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();

      await tester.drag(find.byKey(knob), const Offset(20, 0));
      await tester.pumpAndSettle();

      expect(launcher.launchedUrls, isEmpty,
          reason: 'a 20px nudge is far below the 0.9 threshold');
    });

    testWidgets('the dialer being unavailable does not crash the sheet',
        (tester) async {
      final launcher = installFakeUrlLauncher()..failCanLaunch = true;

      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();

      await tester.drag(find.byKey(knob), const Offset(1000, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(launcher.launchedUrls.length, lessThanOrEqualTo(1));
    });
  });

  group('EmergencySheet — SOS fallback', () {
    testWidgets('sends an SOS even when GPS is unavailable', (tester) async {
      // Indoors at an exhibition, and in a real flood, GPS often never
      // resolves. The SOS says so in its text and must still go.
      SharedPreferences.setMockInitialValues({});
      mockSmsPermission();
      mockNoLocation();
      mockVoice();
      final sent = <Map<String, dynamic>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.hackathon.shongjog/sms'),
        (call) async {
          if (call.method == 'sendSms') {
            sent.add(Map<String, dynamic>.from(call.arguments as Map));
            return true;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.hackathon.shongjog/sms'), null);
      });

      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();

      await holdSos(tester);
      expect(sent, isEmpty, reason: 'the countdown comes first');
      await countDown(tester);

      expect(tester.takeException(), isNull,
          reason: 'a GPS failure must not take the SOS down');
      expect(sent.map((m) => m['to']), contains('999'));
      // Still pushing the call: 999 may not read texts.
      expect(find.textContaining('এখনই কল করুন'), findsOneWidget);
      expect(find.text('৯৯৯ কল করুন'), findsOneWidget);
      await endSos(tester);
    });
  });

  testWidgets('without SMS permission the SMS app opens with the message ready',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockSmsPermission(granted: false);
    mockNoLocation();
    mockVoice();
    final launcher = installFakeUrlLauncher();
    await tester.pumpWidget(wrapEmergency());
    await tester.pumpAndSettle();
    await holdSos(tester);
    await countDown(tester);
    final url = Uri.parse(launcher.launchedUrls.single);
    expect(url.scheme, 'sms');
    expect(url.path, contains('999'));
    expect(url.toString(), isNot(contains('+')));
    expect(find.textContaining('পাঠান" চাপুন'), findsOneWidget);
    await endSos(tester);
  });

  group('EmergencySheet — reachable by everyone', () {
    testWidgets('slider and SOS stay on a small screen at the largest text',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        maxScaleFactor: 2,
        child: wrapEmergency(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      const screen = Rect.fromLTWH(0, 0, 360, 640);
      for (final f in [
        find.byKey(const Key('emergencySlideKnob')),
        find.text('পরিবর্তে SOS পাঠান'),
      ]) {
        final r = tester.getRect(f);
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight),
            isTrue, reason: '$f is at $r');
      }
    });

    testWidgets('with a screen reader a plain button dials', (tester) async {
      final launcher = installFakeUrlLauncher();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(wrapEmergency());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emergencySlideKnob')), findsNothing);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(launcher.launchedUrls.single, startsWith('tel:'));
    });
  });
}
