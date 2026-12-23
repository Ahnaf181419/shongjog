import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/household/ask_ok.dart';
import 'package:shongjog/features/household/family_screen.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'fake_url_launcher.dart';
import 'test_app.dart';

final _l10n = lookupAppLocalizations(const Locale('bn'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.hackathon.shongjog/sms');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<(String, String)> sent;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'user_name': 'রহিম',
      'pref_household_profile': HouseholdProfile.encode(
        const HouseholdProfile(members: [
          HouseholdMember(name: 'আয়েশা', relation: 'মা', phone: '01711111111'),
          HouseholdMember(name: 'করিম', relation: 'ভাই', phone: '01822222222'),
          HouseholdMember(name: 'নূর', relation: 'মেয়ে'),
        ]),
      ),
    });
    pendingSmsService.useStore(MemorySmsQueueStore());
    mockSmsPermission();
    mockNoLocation();
    sent = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      sent.add((args['to'] as String, args['body'] as String));
      return true;
    });
  });
  tearDown(() {
    safetyStatusService.clear();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> open(WidgetTester tester,
      {Size size = const Size(400, 2600), double text = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery.withClampedTextScaling(
      minScaleFactor: text,
      maxScaleFactor: text,
      child: MaterialApp(
        locale: const Locale('bn'),
        theme: ShongjogTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const FamilyScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> ask(WidgetTester tester) async {
    await tester.tap(find.text(_l10n.askButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.askSend('২')));
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('my people first, then ask, then places, then the rest',
      (tester) async {
    await open(tester);
    final order = [
      _l10n.householdCardTitle,
      _l10n.askTitle,
      _l10n.placeTitle,
      _l10n.emergencyContacts,
    ].map((t) => top(tester, t)).toList();
    expect(order, [...order]..sort());
  });

  testWidgets('"I\'m OK" is one tap away on a small phone', (tester) async {
    await open(tester, size: const Size(360, 640));
    final button = find.text(_l10n.householdCheckIn);
    expect(tester.getRect(button).bottom, lessThan(640 - 80));
    await tester.tap(button);
    // Not pumpAndSettle: the spinner turns until everything is sent.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect([for (final (p, _) in sent) p], ['01711111111', '01822222222']);
    expect(sent.first.$2, contains('আমি নিরাপদ আছি'));
  });

  testWidgets('asks everyone with a phone, and an answer 2 goes on top',
      (tester) async {
    final launcher = installFakeUrlLauncher();
    await open(tester);
    await ask(tester);
    expect([for (final (p, _) in sent) p], ['01711111111', '01822222222']);
    expect(sent.first.$2, allOf(contains('রহিম'), contains('১ = ঠিক আছি')));
    expect(find.textContaining('এখনো উত্তর নেই'), findsNWidgets(2));

    await tester.tap(find.text(_l10n.askOpenMessages).first);
    await tester.pumpAndSettle();
    expect(launcher.launchedUrls.single, 'sms:01711111111');

    await tester.tap(find.text(_l10n.askSaidFine).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.askSaidHelp));
    await tester.pumpAndSettle();
    expect(find.textContaining('এখনো উত্তর নেই'), findsNothing);
    expect(top(tester, 'করিম'), lessThan(top(tester, _l10n.householdCardTitle)));
    // No position came with a text message, so no map is promised.
    expect(find.text(_l10n.askMaps), findsNothing);
    await tester.tap(find.text(_l10n.callTooltip));
    await tester.pumpAndSettle();
    expect(launcher.launchedUrls.last, 'tel:01822222222');

    final kept = await AskStore.load();
    expect({for (final a in kept) a.name: a.answer},
        {'আয়েশা': AskAnswer.fine, 'করিম': AskAnswer.help});
  });

  testWidgets('cannot ask the same people again right away', (tester) async {
    await open(tester);
    await ask(tester);
    sent.clear();
    await tester.tap(find.text(_l10n.askButton));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.askTooSoon), findsNWidgets(2));
    await tester.tap(find.text(_l10n.askSend('০')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
  });

  testWidgets('a danger status from their app fills in by itself, with a map',
      (tester) async {
    await open(tester);
    await ask(tester);
    safetyStatusService.ingest(SafetyReport(
      id: 'r1',
      userId: 'u1',
      userPhone: '+8801711111111',
      status: SafetyReport.dangerStatus,
      lat: 23.8,
      lon: 90.4,
      timestamp: DateTime.now().add(const Duration(seconds: 5)),
      viaMesh: true,
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('সাহায্য দরকার'), findsOneWidget);
    expect(find.text(_l10n.askMaps), findsOneWidget);
    expect(find.textContaining('কল করে নিশ্চিত হোন'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    SharedPreferences.setMockInitialValues({
      AskStore.prefKey: '[]',
    });
    final asks = withAsked([], const [
      (name: 'আয়েশা সিদ্দিকা বেগম চৌধুরী', phone: '01711111111'),
      (name: 'করিম', phone: '01822222222'),
      (name: 'নূর', phone: '01933333333'),
    ], 'a', DateTime.now());
    asks[0].set(AskAnswer.help, DateTime.now());
    asks[1].set(AskAnswer.fine, DateTime.now());
    await AskStore.save(asks);
    await open(tester, size: const Size(360, 4000), text: 1.5);
    expect(tester.takeException(), isNull);
    expect(find.text('নূর'), findsOneWidget);
  });
}
