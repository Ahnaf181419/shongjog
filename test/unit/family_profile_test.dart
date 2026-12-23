import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/planner/family_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FamilyProfile', () {
    test('defaults are sensible for a fresh install', () {
      const p = FamilyProfile.empty;
      expect(p.familySize, 0);
      expect(p.childrenCount, 0);
      expect(p.elderlyCount, 0);
      expect(p.hasPets, isFalse);
      expect(p.homeType, HomeType.unknown);
      expect(p.medicalConditions, isEmpty);
      expect(p.nearbyRiver, isFalse);
      expect(p.nearbyCoast, isFalse);
    });

    test('is worked out from the household', () {
      const home = HouseholdProfile(
        members: [
          HouseholdMember(
              name: 'দাদু', relation: 'দাদু', age: 70, medicalNotes: 'ইনসুলিন'),
          HouseholdMember(name: 'রাহাত', relation: 'ছেলে', age: 4),
        ],
        extraPeople: ExtraPeople(people: 3, children: 1),
        hasPets: true,
        homeType: HomeType.tinShed,
        floor: 2,
        healthNotes: ['হাঁপানি'],
        nearRiver: true,
      );
      final p = FamilyProfile.of(home);
      expect(p.familySize, 5);
      expect(p.childrenCount, 2);
      expect(p.elderlyCount, 1);
      expect(p.hasPets, isTrue);
      expect(p.homeType, HomeType.tinShed);
      expect(p.floorNumber, 2);
      expect(p.medicalConditions, ['হাঁপানি', 'ইনসুলিন']);
      expect(p.nearbyRiver, isTrue);
      expect(p.nearbyCoast, isFalse);
    });

    test('isEmpty is true for a fresh profile', () {
      expect(FamilyProfile.empty.isEmpty, isTrue);
    });

    test('isEmpty is false when familySize > 0', () {
      const p = FamilyProfile(familySize: 1);
      expect(p.isEmpty, isFalse);
    });
  });

  group('HomeType', () {
    test('labelBn returns Bangla for each type', () {
      expect(HomeType.tinShed.labelBn, isNotEmpty);
      expect(HomeType.pucka.labelBn, isNotEmpty);
      expect(HomeType.apartment.labelBn, isNotEmpty);
    });

    test('fromString parses the Bangla label back', () {
      for (final t in HomeType.values) {
        if (t == HomeType.unknown) continue;
        expect(HomeType.fromString(t.labelBn), t);
      }
    });

    test('fromString returns unknown for garbage', () {
      expect(HomeType.fromString('xyz'), HomeType.unknown);
    });
  });
}
