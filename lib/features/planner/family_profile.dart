import '../household/household_models.dart';

export '../household/household_models.dart' show HomeType;

/// The family as the prompt builders need it: a few counts and facts, worked
/// out from the household. It has no storage of its own.
class FamilyProfile {
  final int familySize;
  final int childrenCount;
  final int elderlyCount;
  final bool hasPets;
  final HomeType homeType;
  final int? floorNumber;
  final List<String> medicalConditions;
  final bool nearbyRiver;
  final bool nearbyCoast;

  const FamilyProfile({
    this.familySize = 0,
    this.childrenCount = 0,
    this.elderlyCount = 0,
    this.hasPets = false,
    this.homeType = HomeType.unknown,
    this.floorNumber,
    this.medicalConditions = const [],
    this.nearbyRiver = false,
    this.nearbyCoast = false,
  });

  factory FamilyProfile.of(HouseholdProfile home) => FamilyProfile(
        familySize: home.people,
        childrenCount: home.children,
        elderlyCount: home.elderly,
        hasPets: home.hasPets,
        homeType: home.homeType,
        floorNumber: home.floor,
        medicalConditions: {
          ...home.healthNotes,
          for (final m in home.members)
            if ((m.medicalNotes ?? '').trim().isNotEmpty)
              m.medicalNotes!.trim().replaceAll(RegExp(r'\s+'), ' '),
        }.toList(),
        nearbyRiver: home.nearRiver,
        nearbyCoast: home.nearCoast,
      );

  static const empty = FamilyProfile();

  bool get isEmpty => familySize == 0;
}
