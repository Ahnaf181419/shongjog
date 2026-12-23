import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/emergency/emergency_sheet.dart';
import 'package:shongjog/features/emergency/hold_to_send.dart';
import 'package:shongjog/features/emergency/sos_session.dart';
import 'package:shongjog/features/emergency/sos_session_screen.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'fake_url_launcher.dart';
import 'test_app.dart';

final _l10n = lookupAppLocalizations(const Locale('bn'));

/// Records what is said aloud. Unmocked, the voice never answers.
List<String> mockVoice() {
  final spoken = <String>[];
  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'speak') {
      final a = call.arguments;
      spoken.add('${a is Map ? a['text'] : a}');
    }
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return spoken;
}

Future<void> holdSos(WidgetTester tester,
    {Duration time = const Duration(milliseconds: 2100)}) async {
  final finger =
      await tester.startGesture(tester.getCenter(find.byType(HoldToSend)));
  await tester.pump();
  await tester.pump(time);
  await finger.up();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> countDown(WidgetTester tester) async {
  for (var i = 0; i < SosSessionScreen.seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  // Not pumpAndSettle: it would wait out the sending spinner.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The session outlives its screen, and so does its timer: end it inside the
/// test, where the clock is.
Future<void> endSos(WidgetTester tester) async {
  final done = sosSession.finish(safe: false);
  await tester.pump();
  await done;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.hackathon.shongjog/sms');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<(String, String)> sent;
  late Set<String> unreachable;
  late List<String> spoken;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(
        const HouseholdProfile(members: [
          HouseholdMember(name: 'আয়েশা', relation: 'মা', phone: '01711111111'),
        ]),
      ),
    });
    pendingSmsService.useStore(MemorySmsQueueStore());
    mockSmsPermission();
    mockNoLocation();
    spoken = mockVoice();
    sent = [];
    unreachable = {};
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      if (unreachable.contains(args['to'])) return false;
      sent.add((args['to'] as String, args['body'] as String));
      return true;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> openSheet(WidgetTester tester, {bool calm = false}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (calm) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
    await tester.pumpWidget(localizedApp(Builder(
      builder: (context) => TextButton(
        onPressed: () => EmergencySheet.show(context),
        child: const Text('home'),
      ),
    )));
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
  }

  for (final calm in [false, true]) {
    testWidgets('a short press starts nothing (reduced motion: $calm)',
        (tester) async {
      await openSheet(tester, calm: calm);
      await holdSos(tester, time: const Duration(milliseconds: 1500));
      expect(find.byType(SosSessionScreen), findsNothing);
      expect(find.text(_l10n.sosHoldMore), findsOneWidget);

      await tester.tap(find.byType(HoldToSend));
      await tester.pumpAndSettle();
      expect(find.byType(SosSessionScreen), findsNothing);

      await holdSos(tester);
      expect(find.byType(SosSessionScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('sosCancel')));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a finger that slides away has let go', (tester) async {
    await openSheet(tester);
    final finger =
        await tester.startGesture(tester.getCenter(find.byType(HoldToSend)));
    await tester.pump(const Duration(seconds: 1));
    await finger.moveBy(const Offset(0, -300));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(SosSessionScreen), findsNothing);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('counts down aloud, and cancel sends nothing', (tester) async {
    await openSheet(tester);
    await holdSos(tester);
    expect(spoken.first, contains('৫'));
    expect(find.text(_l10n.sosCall999Button), findsOneWidget);
    final cancel = tester.getSize(find.byKey(const Key('sosCancel')));
    expect(cancel.height, greaterThanOrEqualTo(120));

    await tester.pump(const Duration(seconds: 3));
    expect(spoken, contains('২'));
    await tester.tap(find.byKey(const Key('sosCancel')));
    await tester.pumpAndSettle();
    expect(find.byType(EmergencySheet), findsOneWidget);
    expect(find.text(_l10n.sosCancelled), findsOneWidget);
    expect(spoken.last, _l10n.sosCancelled);

    await tester.pump(const Duration(seconds: 30));
    expect(sent, isEmpty);
    expect(sosSession.record, isNull);
  });

  testWidgets('back during the countdown cancels too', (tester) async {
    await openSheet(tester);
    await holdSos(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    expect(find.byType(SosSessionScreen), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('a screen reader double-tap starts the same countdown once',
      (tester) async {
    final handle = tester.ensureSemantics();
    await openSheet(tester);
    final node = tester.getSemantics(find.bySemanticsLabel(
        RegExp('^${RegExp.escape(_l10n.emergencySendSos)}')));
    for (var i = 0; i < 2; i++) {
      node.owner!.performAction(node.id, SemanticsAction.tap);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(sent, isEmpty);
    expect(find.byType(SosSessionScreen, skipOffstage: false), findsOneWidget);
    await countDown(tester);
    expect(sent.where((m) => m.$1 == '999'), hasLength(1));
    await endSos(tester);
    handle.dispose();
  });

  testWidgets('shows for each person what the radio confirmed, stays open, and '
      'keeps 999 in reach', (tester) async {
    final launcher = installFakeUrlLauncher();
    unreachable = {'01711111111'};
    await openSheet(tester);
    await holdSos(tester);
    await countDown(tester);

    expect(find.text('আয়েশা'), findsOneWidget);
    expect(find.text(_l10n.sosPersonSent), findsOneWidget); // 999
    expect(find.text(_l10n.sosPersonWaiting), findsOneWidget);

    unreachable = {};
    await pendingSmsService.drain();
    await tester.pump();
    expect(find.text(_l10n.sosPersonSent), findsNWidgets(2));
    expect(find.textContaining('২টি মেসেজ'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SosSessionScreen), findsOneWidget);
    expect(find.text(_l10n.sosStayHint), findsOneWidget);

    await tester.tap(find.text(_l10n.sosCall999Button));
    await tester.pump();
    expect(launcher.launchedUrls.single, 'tel:999');
    await endSos(tester);
  });

  testWidgets('"I am safe now" asks first, then sends one closing message',
      (tester) async {
    await openSheet(tester);
    await holdSos(tester);
    await countDown(tester);
    sent.clear();

    await tester.tap(find.text(_l10n.sosSafeNow));
    await tester.pump(const Duration(milliseconds: 400));
    expect(sent, isEmpty);
    await tester.tap(find.text(_l10n.sosKeepOn));
    await tester.pump(const Duration(milliseconds: 400));
    expect(sosSession.record, isNotNull);

    await tester.tap(find.text(_l10n.sosSafeNow));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text(_l10n.sosSafeNow)));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '01711111111');
    expect(sent.single.$2, contains('আমি এখন নিরাপদ'));
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(EmergencySheet), findsNothing);
  });

  testWidgets('a cut-off SOS is offered at the next start, not resumed',
      (tester) async {
    final old = SosRecord(
      id: 'sos-1',
      at: DateTime.now().subtract(const Duration(hours: 1)),
      name: '',
      family: [(name: 'আয়েশা', phone: '01711111111')],
    );
    SharedPreferences.setMockInitialValues({SosSession.prefKey: old.encode()});
    late BuildContext context;
    await tester.pumpWidget(localizedApp(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    final offer = offerSosSession(context);
    await tester.pumpAndSettle();
    expect(find.text(_l10n.sosWasStopped), findsOneWidget);
    expect(find.text(_l10n.sosResume), findsOneWidget);
    expect(find.text(_l10n.sosCall999Button), findsOneWidget);
    await tester.pump(const Duration(minutes: 30));
    expect(sent, isEmpty);

    await tester.tap(find.text(_l10n.sosStop));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text(_l10n.sosStop)));
    await tester.pumpAndSettle();
    await offer;
    expect(sent, isEmpty);
    expect(find.byType(SosSessionScreen), findsNothing);
  });

  testWidgets('999 and cancel stay on a small screen with large text',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery.withClampedTextScaling(
      minScaleFactor: 1.5,
      maxScaleFactor: 1.5,
      child: MaterialApp(
        locale: const Locale('bn'),
        theme: ShongjogTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SosSessionScreen(countdown: true),
      ),
    ));
    await tester.pump();
    const screen = Rect.fromLTWH(0, 0, 360, 640);
    void fits(Finder f) {
      final r = tester.getRect(f);
      expect(screen.contains(r.topLeft) && r.bottom <= 640, isTrue,
          reason: '$f at $r');
    }

    expect(tester.takeException(), isNull);
    fits(find.byKey(const Key('sosCancel')));
    fits(find.text(_l10n.sosCall999Button));
    await countDown(tester);
    expect(tester.takeException(), isNull);
    fits(find.text(_l10n.sosCall999Button));
    fits(find.text(_l10n.sosSafeNow));
    fits(find.text(_l10n.sosStop));
    await endSos(tester);
  });
}
