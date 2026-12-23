import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_member_editor_screen.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/planner/kit_screen.dart';
import 'package:shongjog/features/planner/our_plan.dart';
import 'package:shongjog/features/planner/planner_screen.dart';
import 'package:shongjog/features/planner/risk_screen.dart';
import 'package:shongjog/features/readiness/readiness_card.dart';
import 'package:shongjog/features/readiness/readiness_store.dart';

import 'fake_url_launcher.dart';
import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const home = HouseholdProfile(
    members: [HouseholdMember(name: 'মা', relation: 'মা', age: 40)],
    extraPeople: ExtraPeople(people: 3, children: 1),
    homeType: HomeType.pucka,
    healthNotes: ['হাঁপানি'],
  );

  var storeFails = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    storeFails = false;
    final secure = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async {
      if (storeFails) throw PlatformException(code: 'keystore');
      final args = call.arguments as Map;
      if (call.method == 'write') {
        secure[args['key'] as String] = args['value'] as String;
      }
      return call.method == 'read' ? secure[args['key']] : null;
    });
  });

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(900, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A new key each time: opening again is a fresh start, as after a restart.
    await tester.pumpWidget(
        localizedApp(KeyedSubtree(key: UniqueKey(), child: screen)));
    await tester.pumpAndSettle();
  }

  Finder tickOf(String text) => find.ancestor(
      of: find.textContaining(text), matching: find.byType(CheckboxListTile));

  bool ticked(WidgetTester tester, String text) =>
      tester.widget<CheckboxListTile>(tickOf(text)).value!;

  testWidgets('one tap makes a plan without a model, and it is there again',
      (tester) async {
    await HouseholdStore.save(home);
    await open(tester, const PlannerScreen());
    expect(find.text('৪ জন'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('শেল্টার'), findsWidgets);
    expect(find.textContaining('১২ লিটার'), findsOneWidget); // 4 people
    expect(find.text('০/২০'), findsOneWidget);
    expect(find.textContaining('AI লিখেছে'), findsNothing);

    await tester.tap(tickOf('হুইসেল'));
    await tester.tap(tickOf('১২ লিটার'));
    await tester.pumpAndSettle();
    expect(find.text('২/২০'), findsOneWidget);

    await open(tester, const KitScreen());
    expect(ticked(tester, 'হুইসেল'), isTrue);
    expect(ticked(tester, '১২ লিটার'), isTrue);
    expect((await ReadinessStore.load()).checked, {'water'},
        reason: 'the same thing on the readiness list');

    // A fifth person: the plan follows, and that water is not enough.
    await HouseholdStore.addMember(
        const HouseholdMember(name: 'ভাই', relation: 'ভাই'),
        counted: false);
    await tester.pumpAndSettle();
    expect(ticked(tester, '১৫ লিটার'), isFalse);
    expect(ticked(tester, 'হুইসেল'), isTrue);
  });

  testWidgets('asks only for what the household does not say, and writes it '
      'back', (tester) async {
    await HouseholdStore.save(
        const HouseholdProfile(members: [
      HouseholdMember(name: 'মা', relation: 'মা', phone: '017'),
    ]));
    await open(tester, const PlannerScreen());
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsNothing,
        reason: 'the people are known');
    await tester.tap(find.text('আধা পাকা'));
    await tester.enterText(find.byType(TextField), 'হাঁপানি, জ্বর');
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
    await tester.pumpAndSettle();
    final p = await HouseholdStore.load();
    expect(p.members.single.phone, '017');
    expect(p.homeType, HomeType.halfPucka);
    expect(p.healthNotes, ['হাঁপানি', 'জ্বর']);
    expect((await PlanStore.load()).madeAt, isNotNull);
  });

  testWidgets('an empty form saves nothing and says what is missing',
      (tester) async {
    await open(tester, const PlannerScreen());
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
    await tester.pump();
    expect(find.text('আপনার পরিবারে কতজন আছেন?'), findsOneWidget);
    expect((await PlanStore.load()).madeAt, isNull);
  });

  testWidgets('named members cannot be stepped away', (tester) async {
    await HouseholdStore.save(home);
    await open(tester, const PlannerScreen());
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byIcon(Icons.remove_circle_outline_rounded).first);
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
    await tester.pumpAndSettle();
    final p = await HouseholdStore.load();
    expect(p.members.single.name, 'মা');
    expect(p.people, 2, reason: 'one named, and the counted child');
  });

  testWidgets('a household that cannot be read shows no form', (tester) async {
    storeFails = true;
    for (final screen in const [PlannerScreen(), RiskScreen()]) {
      await open(tester, screen);
      expect(find.textContaining('তথ্য মুছে যায়নি'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    }
  });

  testWidgets('a date that has come shows in the plan and on the readiness '
      'card', (tester) async {
    await HouseholdStore.save(home);
    await PlanStore.make(4, {'water'});
    await PlanStore.update((p) => p.checking('water', DateTime(2020)));
    await open(tester, const KitScreen());
    expect(find.text('আবার দেখার সময় হয়েছে'), findsOneWidget);
    expect(find.textContaining('১টি জিনিস'), findsOneWidget);

    await open(tester, const Scaffold(body: ReadinessCard()));
    expect(find.textContaining('১টি জিনিস'), findsOneWidget);
  });

  testWidgets('the message has no illness in it unless the box is ticked',
      (tester) async {
    final launcher = installFakeUrlLauncher();
    await HouseholdStore.save(home);
    await PlanStore.make(4, {'water'});
    await PlanStore.update(
        (p) => p.copyWith(aiKit: const [AiLine('ইনহেলার রাখুন')]));
    await open(tester, const PlannerScreen());
    expect(find.textContaining('AI লিখেছে'), findsOneWidget);

    Future<String> send({required bool health}) async {
      await tester.tap(find.byIcon(Icons.share_rounded));
      await tester.pumpAndSettle();
      if (health) {
        await tester.tap(find.text('অসুখের কথাও লিখুন'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('SMS খুলুন'));
      await tester.pumpAndSettle();
      return Uri.decodeComponent(launcher.launchedUrls.last.split('body=').last);
    }

    final plain = await send(health: false);
    expect(plain, contains('১২ লিটার'));
    expect(plain, isNot(contains('হাঁপানি')));
    expect(plain, isNot(contains('ইনহেলার')));
    expect(plain, isNot(contains('মা\n')));
    expect(await send(health: true), contains('হাঁপানি'));
  });

  testWidgets('the risk check keeps its answers', (tester) async {
    await HouseholdStore.save(home);
    await open(tester, const RiskScreen());
    expect(find.text('নিচু'), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsNothing);
    await tester.tap(find.text('নিচু'));
    await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
    await tester.pumpAndSettle();
    expect((await HouseholdStore.load()).elevation, 'low');
    expect((await HouseholdStore.load()).healthNotes, ['হাঁপানি']);

    await open(tester, const RiskScreen());
    expect(find.text('/ ১০'), findsOneWidget, reason: 'the score, at once');
  });

  testWidgets('naming one of the counted people does not add one',
      (tester) async {
    await HouseholdStore.save(home);
    await open(tester, const HouseholdMemberEditorScreen());
    expect(find.textContaining('৩ জনের একজন'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'বাবা');
    await tester.enterText(find.byType(TextField).at(1), 'বাবা');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final p = await HouseholdStore.load();
    expect(p.members, hasLength(2));
    expect(p.people, 4);
  });

  testWidgets('the plan fits a narrow phone with large text', (tester) async {
    await HouseholdStore.save(home);
    await PlanStore.make(4, {'water'});
    await PlanStore.update((p) => p.checking('water', DateTime(2020)));
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localizedApp(Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.6)),
        child: const KitScreen(),
      ),
    )));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, -3000), 4000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
