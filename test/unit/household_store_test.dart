import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // SharedPreferences uses a mock in test mode automatically.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HouseholdMember', () {
    test('JSON round-trip preserves every field incl. Bangla strings', () {
      const original = HouseholdMember(
        name: 'আয়েশা বেগম',
        relation: 'মা',
        age: 62,
        phone: '01712345678',
        needsHelpMoving: true,
        bloodGroup: 'O+',
        medicalNotes: 'উচ্চ রক্তচাপের ওষুধ খান',
      );
      final restored = HouseholdMember.fromJson(original.toJson());
      expect(restored.name, 'আয়েশা বেগম');
      expect(restored.relation, 'মা');
      expect(restored.age, 62);
      expect(restored.phone, '01712345678');
      expect(restored.needsHelpMoving, isTrue);
      expect(restored.bloodGroup, 'O+');
      expect(restored.medicalNotes, 'উচ্চ রক্তচাপের ওষুধ খান');
    });

    test('JSON round-trip keeps null optionals null', () {
      const original = HouseholdMember(name: 'শিশু', relation: 'মেয়ে');
      final restored = HouseholdMember.fromJson(original.toJson());
      expect(restored.age, isNull);
      expect(restored.phone, isNull);
      expect(restored.needsHelpMoving, isFalse);
      expect(restored.bloodGroup, isNull);
      expect(restored.medicalNotes, isNull);
    });

    test('needsHelpMoving + bloodGroup + phone survive a round-trip', () {
      const original = HouseholdMember(
        name: 'দাদু',
        relation: 'দাদু',
        age: 78,
        phone: '+8801811000000',
        needsHelpMoving: true,
        bloodGroup: 'O-',
      );
      final restored = HouseholdMember.fromJson(original.toJson());
      expect(restored.needsHelpMoving, isTrue);
      expect(restored.bloodGroup, 'O-');
      expect(restored.phone, '+8801811000000');
    });

    test('copyWith overrides the given fields, keeps the rest', () {
      const base = HouseholdMember(
        name: 'নূর',
        relation: 'ছেলে',
        age: 3,
        phone: '01999887766',
        needsHelpMoving: true,
        bloodGroup: 'B+',
        medicalNotes: 'দুধে অ্যালার্জি',
      );
      final edited = base.copyWith(age: 4, needsHelpMoving: false);
      expect(edited.name, 'নূর');
      expect(edited.relation, 'ছেলে');
      expect(edited.age, 4);
      expect(edited.phone, '01999887766');
      expect(edited.needsHelpMoving, isFalse);
      expect(edited.bloodGroup, 'B+');
      expect(edited.medicalNotes, 'দুধে অ্যালার্জি');
    });

    test('fromJson degrades missing/unknown fields to defaults', () {
      final m = HouseholdMember.fromJson({});
      expect(m.name, '');
      expect(m.relation, '');
      expect(m.age, isNull);
      expect(m.needsHelpMoving, isFalse);
    });

    test('fromJson accepts an age encoded as a double', () {
      final m = HouseholdMember.fromJson(<String, dynamic>{'age': 70.0});
      expect(m.age, 70);
    });
  });

  group('HouseholdProfile', () {
    test('empty defaults: no members, no district, isEmpty', () {
      const p = HouseholdProfile.empty;
      expect(p.members, isEmpty);
      expect(p.homeDistrictId, isNull);
      expect(p.isEmpty, isTrue);
    });

    test('full profile round-trips members and canonical district id', () {
      const original = HouseholdProfile(
        members: [
          HouseholdMember(name: 'রফিক', relation: 'বাবা', age: 65),
          HouseholdMember(
            name: 'নূর',
            relation: 'ছেলে',
            age: 3,
            needsHelpMoving: true,
            bloodGroup: 'B+',
            medicalNotes: 'দুধে অ্যালার্জি',
          ),
        ],
        homeDistrictId: '__district_3_7',
      );
      final restored = HouseholdProfile.fromJson(original.toJson());
      expect(restored.members, hasLength(2));
      expect(restored.members[1].name, 'নূর');
      expect(restored.members[1].needsHelpMoving, isTrue);
      expect(restored.homeDistrictId, '__district_3_7');
      expect(restored.isEmpty, isFalse);
    });

    test('decode returns empty for null and empty strings', () {
      expect(HouseholdProfile.decode(null).isEmpty, isTrue);
      expect(HouseholdProfile.decode('').isEmpty, isTrue);
    });

    test('decode degrades corrupt JSON to empty (never throws)', () {
      expect(HouseholdProfile.decode('{"members": [not json').isEmpty, isTrue);
      expect(HouseholdProfile.decode(' }}} ').isEmpty, isTrue);
    });

    test('decode degrades non-map top-level JSON to empty', () {
      expect(HouseholdProfile.decode('[1,2,3]').isEmpty, isTrue);
    });

    test('decode skips a corrupt member entry, keeps the rest', () {
      const raw =
          '{"members":["garbage",{"name":"মা","relation":"মা"}],"homeDistrictId":null}';
      final p = HouseholdProfile.decode(raw);
      expect(p.members, hasLength(1));
      expect(p.members[0].name, 'মা');
    });
  });

  group('HouseholdStore', () {
    test('load with nothing saved returns the empty profile', () async {
      final p = await HouseholdStore.load();
      expect(p.isEmpty, isTrue);
      expect(p.homeDistrictId, isNull);
    });

    test('save then load round-trips through SharedPreferences', () async {
      const original = HouseholdProfile(
        members: [
          HouseholdMember(
            name: 'আয়েশা বেগম',
            relation: 'মা',
            age: 62,
            phone: '01712345678',
            needsHelpMoving: true,
            bloodGroup: 'O+',
            medicalNotes: 'ডায়াবেটিস',
          ),
          HouseholdMember(name: 'নূর', relation: 'ছেলে', age: 3),
        ],
        homeDistrictId: '__district_0_5',
      );
      await HouseholdStore.save(original);
      final loaded = await HouseholdStore.load();
      expect(loaded.members, hasLength(2));
      expect(loaded.members[0].name, 'আয়েশা বেগম');
      expect(loaded.members[0].phone, '01712345678');
      expect(loaded.members[0].needsHelpMoving, isTrue);
      expect(loaded.members[0].bloodGroup, 'O+');
      expect(loaded.members[0].medicalNotes, 'ডায়াবেটিস');
      expect(loaded.members[1].age, 3);
      expect(loaded.homeDistrictId, '__district_0_5');
    });

    test('corrupt persisted JSON degrades to the empty profile', () async {
      SharedPreferences.setMockInitialValues(
          {'pref_household_profile': '{{{corrupt'});
      final p = await HouseholdStore.load();
      expect(p.isEmpty, isTrue);
    });

    test('addMember appends and persists', () async {
      await HouseholdStore.addMember(
          const HouseholdMember(name: 'রফিক', relation: 'বাবা'));
      await HouseholdStore.addMember(const HouseholdMember(
          name: 'জারিনা', relation: 'মা', needsHelpMoving: true));
      final p = await HouseholdStore.load();
      expect(p.members, hasLength(2));
      expect(p.members[0].name, 'রফিক');
      expect(p.members[1].name, 'জারিনা');
      expect(p.members[1].needsHelpMoving, isTrue);
    });

    test('removeMemberAt removes the right member and persists', () async {
      await HouseholdStore.save(const HouseholdProfile(members: [
        HouseholdMember(name: 'এক', relation: 'বাবা'),
        HouseholdMember(name: 'দুই', relation: 'মা'),
        HouseholdMember(name: 'তিন', relation: 'ছেলে'),
      ]));
      await HouseholdStore.removeMemberAt(1);
      final p = await HouseholdStore.load();
      expect(p.members, hasLength(2));
      expect(p.members.map((m) => m.name), ['এক', 'তিন']);
    });

    test('removeMemberAt keeps homeDistrictId intact', () async {
      await HouseholdStore.save(const HouseholdProfile(
        members: [HouseholdMember(name: 'এক', relation: 'বাবা')],
        homeDistrictId: '__district_2_4',
      ));
      await HouseholdStore.removeMemberAt(0);
      final p = await HouseholdStore.load();
      expect(p.isEmpty, isTrue);
      expect(p.homeDistrictId, '__district_2_4');
    });

    test('updateMemberAt replaces the member in place', () async {
      await HouseholdStore.save(const HouseholdProfile(members: [
        HouseholdMember(name: 'পুরনো নাম', relation: 'মা'),
      ]));
      await HouseholdStore.updateMemberAt(
          0, const HouseholdMember(name: 'নতুন নাম', relation: 'মা', age: 50));
      final p = await HouseholdStore.load();
      expect(p.members, hasLength(1));
      expect(p.members[0].name, 'নতুন নাম');
      expect(p.members[0].age, 50);
    });

    test('out-of-range remove/update are safe no-ops (never throw)', () async {
      await HouseholdStore.save(const HouseholdProfile(members: [
        HouseholdMember(name: 'এক', relation: 'বাবা'),
      ]));
      await HouseholdStore.removeMemberAt(99);
      await HouseholdStore.removeMemberAt(-1);
      await HouseholdStore.updateMemberAt(
          5, const HouseholdMember(name: 'x', relation: 'y'));
      final p = await HouseholdStore.load();
      expect(p.members, hasLength(1));
      expect(p.members[0].name, 'এক');
    });
  });

  group('encrypted storage', () {
    const key = 'pref_household_profile';
    const channel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    const one = HouseholdProfile(members: [HouseholdMember(name: 'মা', relation: 'মা')]);
    late Map<String, String> secure;
    late bool writesFail, readsFail;

    setUp(() {
      secure = {};
      writesFail = readsFail = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        final args = (call.arguments as Map).cast<String, dynamic>();
        if (call.method == 'write') {
          if (writesFail) throw PlatformException(code: 'keystore');
          secure[args['key'] as String] = args['value'] as String;
        }
        if (call.method == 'read') {
          if (readsFail) throw PlatformException(code: 'keystore');
          return secure[args['key']];
        }
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    Future<String?> plain() async =>
        (await SharedPreferences.getInstance()).getString(key);

    test('a new profile never touches plain preferences', () async {
      await HouseholdStore.save(one);
      expect(await plain(), isNull);
      expect(secure[key], HouseholdProfile.encode(one));
      expect((await HouseholdStore.load()).members.single.name, 'মা');
    });

    test('an old plain profile is moved once, then deleted', () async {
      SharedPreferences.setMockInitialValues(
          {key: HouseholdProfile.encode(one)});
      expect((await HouseholdStore.load()).members.single.name, 'মা');
      expect(await plain(), isNull);
      expect(secure[key], HouseholdProfile.encode(one));
      expect((await HouseholdStore.load()).members.single.name, 'মা');
    });

    test('a failing store keeps the plain copy and retries later', () async {
      SharedPreferences.setMockInitialValues(
          {key: HouseholdProfile.encode(one)});
      writesFail = true;
      await HouseholdStore.addMember(const HouseholdMember(name: 'বাবা', relation: 'বাবা'));
      expect((await HouseholdStore.load()).members.length, 2);
      expect(await plain(), isNotNull);

      writesFail = false;
      expect((await HouseholdStore.load()).members.length, 2);
      expect(await plain(), isNull);
    });

    test('an unreadable profile is not overwritten by an edit', () async {
      await HouseholdStore.save(one);
      readsFail = true;
      expect((await HouseholdStore.load()).members, isEmpty);
      await HouseholdStore.addMember(const HouseholdMember(name: 'বাবা', relation: 'বাবা'));
      readsFail = false;
      expect((await HouseholdStore.load()).members.single.name, 'মা');
    });
  });
}
