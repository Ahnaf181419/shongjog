import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/planner/family_profile.dart';
import 'package:shongjog/features/planner/kit_prompt_builder.dart';
import 'package:shongjog/features/planner/kit_strings_loader.dart';
import 'package:shongjog/features/planner/our_plan.dart';
import 'package:shongjog/features/planner/planner_prompt_builder.dart';
import 'package:shongjog/features/planner/planner_strings_loader.dart';
import 'package:shongjog/features/planner/risk_prompt_builder.dart';
import 'package:shongjog/features/readiness/readiness_models.dart';
import 'package:shongjog/features/readiness/readiness_store.dart';
import 'package:shongjog/rag/prompt_builder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AiLine.parse', () {
    test('list entries get a tick box, headings do not', () {
      final lines = AiLine.parse(
          '## পরিকল্পনা\n**১. শেল্টার চিনে রাখুন**\n- পানি ৩.৫ লিটার\n\n---\nশেষ কথা',
          const []);
      expect(lines.map((l) => (l.text, l.tick)), [
        ('পরিকল্পনা', false),
        ('শেল্টার চিনে রাখুন', true),
        ('পানি ৩.৫ লিটার', true),
        ('শেষ কথা', false),
      ]);
    });

    test('an amount at the start of a line is not taken for a list number', () {
      expect(bareLine('3.5 litres of water'), '3.5 litres of water');
      expect(bareLine('৩.৫ লিটার'), '৩.৫ লিটার');
      expect(bareLine('৩. পানি'), 'পানি');
      expect(bareLine('• পানি'), 'পানি');
    });

    test('a tick stays where the words are the same, and only there', () {
      final old = AiLine.parse('- এক\n- দুই', const [])
          .map((l) => AiLine(l.text, done: true))
          .toList();
      final again = AiLine.parse('- এক\n- দুই বার', old);
      expect(again.map((l) => l.done), [true, false]);
    });
  });

  group('OurPlan', () {
    test('survives a restart, and junk costs only itself', () async {
      final day = DateTime(2027, 3, 1);
      await PlanStore.make(4, {'water', 'whistle'});
      await PlanStore.update((p) => p
          .toggled('whistle')
          .checking('water', day)
          .copyWith(aiKit: const [AiLine('রেডিও', done: true)]));
      final p = await PlanStore.load();
      expect(p.madeAt, isNotNull);
      expect(p.done, {'whistle'});
      expect(p.checkAgain, {'water': day});
      expect(p.aiKit.single.done, isTrue);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty,
          reason: 'the plan can name an illness');

      expect(OurPlan.decode('{oops').madeAt, isNull);
      final odd = OurPlan.decode(
          '{"madeAt":"2027-03-01","people":"x","done":[1,"a"],"checkAgain":{"w":"soon"}}');
      expect(odd.madeAt, isNotNull);
      expect(odd.done, {'a'});
      expect(odd.checkAgain, isEmpty);
    });

    test('more people untick water and food, and nothing else', () async {
      const items = {'water', 'dry_food', 'documents', 'whistle'};
      await PlanStore.make(3, items);
      await PlanStore.update((p) => p.toggled('whistle'));
      await ReadinessStore.save(
          const ReadinessState(checked: {'water', 'dry_food', 'documents'}));
      await PlanStore.make(3, items);
      expect((await ReadinessStore.load()).checked, hasLength(3));
      await PlanStore.make(2, items);
      expect((await ReadinessStore.load()).checked, hasLength(3));
      await PlanStore.make(5, items);
      expect((await ReadinessStore.load()).checked, {'documents'});
      expect((await PlanStore.load()).done, {'whistle'});
    });

    test('due on the day, not before, and only for things in the bag', () {
      final p = const OurPlan(items: {'water'})
          .checking('water', DateTime(2027, 3, 10))
          .checking('pet_food', DateTime(2027, 1, 1));
      expect(p.due(DateTime(2027, 3, 9, 23)), isEmpty);
      expect(p.due(DateTime(2027, 3, 10)), {'water'});
      expect(p.checking('water', null).due(DateTime(2028)), isEmpty);
    });

    test('one number: a thing on both lists counts once', () {
      const list = [
        ReadinessItem(id: 'water', title: '', why: ''),
        ReadinessItem(id: 'radio', title: '', why: ''),
      ];
      const plan = OurPlan(items: {'water', 'whistle'}, done: {'whistle'});
      expect(
          readyCount(list, const ReadinessState(checked: {'water'}), plan),
          (done: 2, total: 3));
      expect(readyCount(list, ReadinessState.empty, OurPlan.empty),
          (done: 0, total: 2));
    });
  });

  test('ids shared with the readiness list really are on it', () async {
    final listed = {
      for (final i in (await loadReadinessContent('bn')).items) i.id,
    };
    const family = FamilyProfile(
        familySize: 4,
        childrenCount: 1,
        elderlyCount: 1,
        hasPets: true,
        medicalConditions: ['হাঁপানি'],
        nearbyRiver: true);
    final kit = KitPromptBuilder.items(family, s: await loadKitStrings('bn'));
    final steps =
        PlannerPromptBuilder.steps(family, s: await loadPlannerStrings('bn'));
    expect({for (final i in kit) i.id}.intersection(listed), {
      'water', 'dry_food', 'torch', 'first_aid', 'medicines', 'documents', //
    });
    expect({for (final i in steps) i.id}.intersection(listed),
        {'documents', 'shelter_route'});
    // Only this line may name an illness, and it says so.
    expect(kit.where((i) => i.text.contains('হাঁপানি')).single.health, isTrue);
    expect(kit.where((i) => i.health), hasLength(1));
  });

  test('the risk check reads the household', () {
    const home = HouseholdProfile(
        homeType: HomeType.halfPucka,
        nearCoast: true,
        floodHistory: 'major',
        elevation: 'low',
        extraPeople: ExtraPeople(people: 3, elderly: 1));
    final r = RiskInputs.of(home);
    expect(r.homeMaterial, HomeMaterial.halfPucka);
    expect(r.previousFloods, FloodHistory.major);
    expect(r.elevation, Elevation.low);
    expect([r.nearRiver, r.nearCoast, r.hasElderly, r.hasInfants],
        [false, true, true, false]);
    for (final t in HomeType.values.where((t) => t != HomeType.unknown)) {
      expect(HomeMaterial.values.asNameMap(), contains(t.name));
    }
  });

  test('the assistant is told of people known only as numbers', () async {
    await primePlannerCache('bn');
    addTearDown(() => primePlannerCache('bn'));
    const home = HouseholdProfile(
        extraPeople: ExtraPeople(people: 5, children: 2, elderly: 1),
        healthNotes: ['হাঁপানি, ফোন 01712345678']);
    final bn = buildHouseholdContext(home);
    expect(bn, contains('সদস্য: ৫ জন, শিশু: ২ জন, প্রবীণ: ১ জন'));
    expect(bn, contains('হাঁপানি'));
    expect(bn, isNot(contains('01712345678')));
    expect(bn.length, lessThanOrEqualTo(kMaxHouseholdBlockChars));

    await primePlannerCache('en');
    expect(buildHouseholdContext(home, localeCode: 'en'),
        contains('Members: 5, Children: 2, Elderly: 1'));
  });
}
