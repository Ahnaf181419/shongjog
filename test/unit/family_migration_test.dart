import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';

/// The planner's old `family_*` preferences move into the household, once,
/// and are deleted only when the encrypted household holds them for certain.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const key = 'pref_household_profile';
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  const full = <String, Object>{
    'family_size': 5,
    'family_children': 2,
    'family_elderly': 1,
    'family_pets': true,
    'family_home_type': 'apartment',
    'family_floor': 3,
    'family_medical': ['ডায়াবেটিস', 'হাঁপানি'],
    'family_river': true,
    'family_coast': false,
  };
  const ma = HouseholdMember(name: 'মা', relation: 'মা', phone: '01712345678');
  const bhai = HouseholdMember(name: 'ভাই', relation: 'ভাই');

  late Map<String, String> secure;
  late bool writesFail, readsFail, writesLie;

  setUp(() {
    secure = {};
    writesFail = readsFail = writesLie = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map).cast<String, dynamic>();
      final k = args['key'] as String;
      if (call.method == 'write') {
        if (writesFail) throw PlatformException(code: 'keystore');
        if (!writesLie) secure[k] = args['value'] as String;
      }
      if (call.method == 'read') {
        if (readsFail) throw PlatformException(code: 'keystore');
        return secure[k];
      }
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  Future<Set<String>> oldKeysLeft() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getKeys().intersection(oldFamilyKeys);
  }

  void expectFull(HouseholdProfile p) {
    expect([p.people, p.children, p.elderly], [5, 2, 1]);
    expect(p.homeType, HomeType.apartment);
    expect(p.floor, 3);
    expect(p.hasPets, isTrue);
    expect(p.nearRiver, isTrue);
    expect(p.nearCoast, isFalse);
    expect(p.healthNotes, ['ডায়াবেটিস', 'হাঁপানি']);
  }

  test('everything typed in the planner arrives, encrypted, and nothing plain '
      'is left', () async {
    SharedPreferences.setMockInitialValues(full);
    expectFull(await HouseholdStore.load());
    expect(await oldKeysLeft(), isEmpty);
    expectFull(HouseholdProfile.decode(secure[key]));
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
  });

  test('named members win: 5 typed and 2 named is 3 more', () async {
    SharedPreferences.setMockInitialValues(full);
    secure[key] =
        jsonEncode({'members': [ma.toJson(), bhai.toJson()], 'homeDistrictId': 'd'});
    final p = await HouseholdStore.load();
    expect(p.members.map((m) => m.name), ['মা', 'ভাই']);
    expect(p.members.first.phone, '01712345678');
    expect(p.extraPeople.people, 3);
    expect(p.homeDistrictId, 'd');
    expectFull(p);
  });

  test('a member whose age is known is not counted again', () async {
    SharedPreferences.setMockInitialValues(full);
    secure[key] = HouseholdProfile.encode(const HouseholdProfile(members: [
      HouseholdMember(name: 'রাহাত', relation: 'ছেলে', age: 4),
      HouseholdMember(name: 'দাদু', relation: 'দাদু', age: 70),
    ]));
    final p = await HouseholdStore.load();
    expect(p.extraPeople.toJson(), {'people': 3, 'children': 1, 'elderly': 0});
    expectFull(p);
  });

  test('typed children are kept when every member is already named', () async {
    SharedPreferences.setMockInitialValues(
        {'family_size': 2, 'family_children': 1});
    secure[key] = HouseholdProfile.encode(
        const HouseholdProfile(members: [ma, bhai]));
    final p = await HouseholdStore.load();
    expect([p.people, p.children], [2, 1]);
  });

  test('more members than were typed: the members stand', () async {
    SharedPreferences.setMockInitialValues({'family_size': 1});
    secure[key] = HouseholdProfile.encode(
        const HouseholdProfile(members: [ma, bhai]));
    expect((await HouseholdStore.load()).people, 2);
  });

  test('a partly written family keeps what is there', () async {
    SharedPreferences.setMockInitialValues(
        {'family_children': 2, 'family_home_type': 'tinShed'});
    final p = await HouseholdStore.load();
    expect([p.people, p.children], [2, 2]);
    expect(p.homeType, HomeType.tinShed);
    expect(await oldKeysLeft(), isEmpty);
  });

  test('with no old family nothing is written', () async {
    SharedPreferences.setMockInitialValues({});
    expect((await HouseholdStore.load()).people, 0);
    expect(secure, isEmpty);
  });

  test('values of the wrong type neither crash nor hide the good ones',
      () async {
    SharedPreferences.setMockInitialValues({
      'family_size': '4',
      'family_children': true,
      'family_pets': 'maybe',
      'family_home_type': 7,
      'family_medical': 'হাঁপানি, জ্বর',
      'family_river': true,
    });
    final p = await HouseholdStore.load();
    expect([p.people, p.children], [4, 0]);
    expect(p.homeType, HomeType.unknown);
    expect(p.healthNotes, ['হাঁপানি', 'জ্বর']);
    expect(p.nearRiver, isTrue);
  });

  test('a household that cannot be decoded is left alone, and so are the old '
      'answers', () async {
    SharedPreferences.setMockInitialValues(full);
    secure[key] = '{"members": [oops';
    expectFull(await HouseholdStore.load());
    expect(secure[key], '{"members": [oops');
    expect(await oldKeysLeft(), full.keys.toSet());
  });

  for (final (name, fail) in <(String, void Function(bool))>[
    ('cannot be written', (v) => writesFail = v),
    ('does not keep what it was given', (v) => writesLie = v),
  ]) {
    test('an encrypted store that $name: shown now, moved later', () async {
      SharedPreferences.setMockInitialValues(full);
      fail(true);
      expectFull(await HouseholdStore.load());
      expect(await oldKeysLeft(), full.keys.toSet());
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(key), isFalse,
          reason: 'the old copy is enough; do not make a second plain one');

      fail(false);
      expectFull(await HouseholdStore.load());
      expect(await oldKeysLeft(), isEmpty);
      expectFull(HouseholdProfile.decode(secure[key]));
    });
  }

  test('an encrypted store that cannot be read: nothing is touched', () async {
    SharedPreferences.setMockInitialValues(full);
    secure[key] = HouseholdProfile.encode(const HouseholdProfile(members: [ma]));
    final before = secure[key];
    readsFail = true;
    expect(await HouseholdStore.tryLoad(), isNull);
    expect(await HouseholdStore.update((p) => p.copyWith(floor: 1)), isFalse);
    expect(await oldKeysLeft(), full.keys.toSet());
    expect(secure[key], before);

    readsFail = false;
    final p = await HouseholdStore.load();
    expect(p.members.single.name, 'মা');
    expectFull(p);
  });

  test('running twice changes nothing, even if the old keys came back',
      () async {
    SharedPreferences.setMockInitialValues(full);
    await HouseholdStore.load();
    final once = secure[key];
    await HouseholdStore.update(
        (p) => p.copyWith(nearRiver: false, healthNotes: const []));

    // As if the deletion had failed half way.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('family_children', 2);
    await prefs.setBool('family_river', true);
    await prefs.setStringList('family_medical', ['ডায়াবেটিস']);
    final p = await HouseholdStore.load();
    expect([p.people, p.children, p.elderly], [5, 2, 1]);
    expect(p.nearRiver, isFalse, reason: 'their later answer stands');
    expect(p.healthNotes, isEmpty);
    expect(await oldKeysLeft(), isEmpty);
    expect(once, isNotNull);
  });

  test('many readers at the first start end with one household', () async {
    SharedPreferences.setMockInitialValues(full);
    final all = await Future.wait([
      HouseholdStore.load(),
      HouseholdStore.addMember(bhai).then((_) => HouseholdStore.load()),
      HouseholdStore.load(),
    ]);
    all.forEach(expectFull);
    expect((await HouseholdStore.load()).members.single.name, 'ভাই');
  });

  group('household', () {
    test('two edits at once are both kept', () async {
      SharedPreferences.setMockInitialValues({});
      await Future.wait(
          [HouseholdStore.addMember(ma), HouseholdStore.addMember(bhai)]);
      expect((await HouseholdStore.load()).members, hasLength(2));
    });

    test('member edits keep the home and the counted people', () async {
      SharedPreferences.setMockInitialValues(full);
      await HouseholdStore.addMember(ma); // one of the five
      expect((await HouseholdStore.load()).people, 5);
      await HouseholdStore.addMember(bhai, counted: false); // a sixth
      final p = await HouseholdStore.load();
      expect(p.people, 6);
      expect(p.floor, 3);
      expect(p.healthNotes, hasLength(2));
      await HouseholdStore.removeMemberAt(1);
      expectFull(await HouseholdStore.load());
    });

    test('giving a member an age does not make a second child', () {
      const home = HouseholdProfile(members: [ma, bhai]);
      final typed = home.withCounts(total: 2, children: 1, elderly: 0);
      expect([typed.people, typed.children], [2, 1]);
      final aged = typed.withMemberAt(1, bhai.copyWith(age: 8));
      expect([aged.people, aged.children], [2, 1]);
      final gone = typed.withoutMemberAt(1);
      expect(gone.people, 1);
    });

    test('a total below the people named in it is raised, never lowered', () {
      const home = HouseholdProfile(members: [ma]);
      expect(home.withCounts(total: 0, children: 0, elderly: 0).people, 1);
      final p = home.withCounts(total: 1, children: 2, elderly: 1);
      expect([p.children, p.elderly], [2, 1]);
      expect(p.people, greaterThanOrEqualTo(3));
    });

    test('old, newer and partly broken blobs are all read', () {
      final p = HouseholdProfile.decode(jsonEncode({
        'members': [
          {'name': 'মা', 'relation': 'মা', 'age': '62', 'phone': 17, 'pet': 'x'},
          'junk',
        ],
        'homeType': 'castle',
        'extraPeople': 'many',
        'floor': 2.0,
        'roof': 'tin',
      }));
      expect(p.members.single.age, 62);
      expect(p.homeType, HomeType.unknown);
      expect(p.floor, 2);
      final saved = jsonDecode(HouseholdProfile.encode(
              p.withMemberAt(0, p.members.single.copyWith(age: 63))))
          as Map<String, dynamic>;
      expect(saved['roof'], 'tin');
      expect((saved['members'] as List).single['pet'], 'x');
    });

    test('the home district follows the user profile', () async {
      SharedPreferences.setMockInitialValues(
          {'user_district': '__district_1_2'});
      expect((await HouseholdStore.load()).homeDistrictId, '__district_1_2');
    });
  });
}
