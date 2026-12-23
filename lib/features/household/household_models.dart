import 'dart:convert';
import 'dart:math';

import '../../l10n/app_localizations.dart';

/// What the home is built of. Decides how it stands up to flood and storm.
enum HomeType {
  tinShed,
  halfPucka,
  pucka,
  apartment,
  unknown;

  String label(AppLocalizations l10n) => switch (this) {
        HomeType.tinShed => l10n.familyHomeTypeTinShed,
        HomeType.halfPucka => l10n.riskHomeMaterialHalfPucka,
        HomeType.pucka => l10n.familyHomeTypePucca,
        HomeType.apartment => l10n.familyHomeTypeFlat,
        HomeType.unknown => l10n.familyHomeTypeUnknown,
      };

  /// Hardcoded Bangla label — kept for unit-test compatibility.
  /// Prefer [label] in UI code (uses AppLocalizations).
  String get labelBn => switch (this) {
        HomeType.tinShed => 'টিনের ঘর',
        HomeType.halfPucka => 'আধা পাকা',
        HomeType.pucka => 'পাকা বাড়ি',
        HomeType.apartment => 'ফ্ল্যাট',
        HomeType.unknown => 'অজানা',
      };

  /// From a saved name, or the Bangla label.
  static HomeType fromString(String s) => values.firstWhere(
        (t) => t.name == s || t.labelBn == s,
        orElse: () => HomeType.unknown,
      );
}

/// The same ages the warning steps use (`house_steps.dart`).
const childMaxAge = 12;
const elderlyMinAge = 60;

T? _as<T>(Object? v) => v is T ? v : null;

int? _int(Object? v) => switch (v) {
      num n when n.isFinite => n.toInt(),
      String s => int.tryParse(s.trim()),
      _ => null,
    };

/// Keys a newer build may have written. Kept, so that saving from this one
/// does not delete them.
Map<String, dynamic> _unknown(Map<String, dynamic> j, Set<String> known) => {
      for (final e in j.entries)
        if (!known.contains(e.key)) e.key: e.value,
    };

/// One person in the user's household ("বাড়ি") — Phase 2's single source
/// of truth for *who* the app belongs to (plan §PHASE 2: "the app holds
/// my people, my place, my plan, my blood type").
///
/// The planner reads [needsHelpMoving] to weigh evacuation/shelter
/// walking time (plan §2.3), and the Phase 3 lock-screen medical card
/// reads [bloodGroup] + [medicalNotes] when the user cannot speak for
/// themselves. Everything is offline-first: no network, no accounts —
/// just SharedPreferences via `household_store.dart`.
class HouseholdMember {
  final String name;

  /// Free-form Bangla relation label (e.g. 'মা', 'ছেলে', 'দাদু'). Deliberately
  /// a string, not an enum — real Bangladeshi households use relations no
  /// enum can predict, and the planner only needs the text for prompts.
  final String relation;

  final int? age;

  /// For the §2.2 "আমি ঠিক আছি" check-in SMS broadcast and the lock-screen
  /// medical card. Optional: a member without a phone is simply skipped by
  /// the broadcast, and the card works off name/blood/notes alone.
  final String? phone;

  /// Evacuation planning flag: elderly, disabled, infant — anyone who
  /// cannot reach a shelter unaided. Feeds shelter ranking later.
  final bool needsHelpMoving;

  /// e.g. 'A+', 'O-'. Consumed by the lock-screen medical card (Phase 3);
  /// free-form on purpose so we never block saving on validation.
  final String? bloodGroup;

  /// Allergies, medications, chronic conditions — plain Bangla text for
  /// the medical card and the personalized chat prompts (plan §2.3).
  final String? medicalNotes;

  /// Their app's signing key, set by pairing. Messages it signed are really
  /// from this person's phone.
  final String? publicKey;

  final Map<String, dynamic> other;

  const HouseholdMember({
    required this.name,
    required this.relation,
    this.age,
    this.phone,
    this.needsHelpMoving = false,
    this.bloodGroup,
    this.medicalNotes,
    this.publicKey,
    this.other = const {},
  });

  bool get isChild => (age ?? 99) <= childMaxAge;
  bool get isElderly => (age ?? 0) >= elderlyMinAge;

  static const _keys = {
    'name', 'relation', 'age', 'phone', 'needsHelpMoving', 'bloodGroup',
    'medicalNotes', 'publicKey',
  };

  Map<String, dynamic> toJson() => {
        ...other,
        'name': name,
        'relation': relation,
        'age': age,
        'phone': phone,
        'needsHelpMoving': needsHelpMoving,
        'bloodGroup': bloodGroup,
        'medicalNotes': medicalNotes,
        if (publicKey != null) 'publicKey': publicKey,
      };

  /// Tolerant decode: an entry written by an older build (or partially
  /// corrupt) must never take the whole household down with it, so a missing
  /// or wrongly typed field becomes its default.
  factory HouseholdMember.fromJson(Map<String, dynamic> j) =>
      HouseholdMember(
        name: _as<String>(j['name']) ?? '',
        relation: _as<String>(j['relation']) ?? '',
        age: _int(j['age']),
        phone: _as<String>(j['phone']),
        needsHelpMoving: _as<bool>(j['needsHelpMoving']) ?? false,
        bloodGroup: _as<String>(j['bloodGroup']),
        medicalNotes: _as<String>(j['medicalNotes']),
        publicKey: _as<String>(j['publicKey']),
        other: _unknown(j, _keys),
      );

  /// Same contract as [Contact.copyWith]: omitted args keep their value,
  /// so a null optional can never be written back to null via copyWith —
  /// callers that mean to clear a field build a fresh member instead.
  HouseholdMember copyWith({
    String? name,
    String? relation,
    int? age,
    String? phone,
    bool? needsHelpMoving,
    String? bloodGroup,
    String? medicalNotes,
    String? publicKey,
  }) =>
      HouseholdMember(
        name: name ?? this.name,
        relation: relation ?? this.relation,
        age: age ?? this.age,
        phone: phone ?? this.phone,
        needsHelpMoving: needsHelpMoving ?? this.needsHelpMoving,
        bloodGroup: bloodGroup ?? this.bloodGroup,
        medicalNotes: medicalNotes ?? this.medicalNotes,
        publicKey: publicKey ?? this.publicKey,
        other: other,
      );
}

/// People known only as numbers.
///
/// [children] and [elderly] may add up to more than [people]: a member saved
/// without an age can be one of them.
class ExtraPeople {
  final int people;
  final int children;
  final int elderly;

  const ExtraPeople({this.people = 0, this.children = 0, this.elderly = 0});

  int get adults => max(0, people - children - elderly);

  Map<String, dynamic> toJson() =>
      {'people': people, 'children': children, 'elderly': elderly};

  factory ExtraPeople.fromJson(Object? j) {
    int count(String key) => j is Map ? (_int(j[key]) ?? 0).clamp(0, 99) : 0;
    return ExtraPeople(
        people: count('people'),
        children: count('children'),
        elderly: count('elderly'));
  }
}

/// The whole household: who lives there, and in what kind of home. The only
/// place the app keeps this; the planner, the kit and the risk check read it.
class HouseholdProfile {
  final List<HouseholdMember> members;

  /// Canonical, locale-independent district id as produced by
  /// `districtCanonicalId` in `features/profile/districts_loader.dart`
  /// (`__district_<div>_<dist>`). The store fills it from the user profile.
  final String? homeDistrictId;

  /// People who live here but are not in [members].
  final ExtraPeople extraPeople;

  final HomeType homeType;
  final int? floor;
  final bool nearRiver;
  final bool nearCoast;
  final bool hasPets;

  /// Illnesses in the family that are not tied to one member.
  final List<String> healthNotes;

  /// Answers of the risk check, as the names of its enums. Null: not asked.
  final String? floodHistory;
  final String? elevation;

  /// The planner's old `family_*` preferences are already in here. Saved in
  /// the same write as the values, so they can never be added twice.
  final bool familyMoved;

  final Map<String, dynamic> other;

  const HouseholdProfile({
    this.members = const [],
    this.homeDistrictId,
    this.extraPeople = const ExtraPeople(),
    this.homeType = HomeType.unknown,
    this.floor,
    this.nearRiver = false,
    this.nearCoast = false,
    this.hasPets = false,
    this.healthNotes = const [],
    this.floodHistory,
    this.elevation,
    this.familyMoved = false,
    this.other = const {},
  });

  static const empty = HouseholdProfile();

  /// The UI treats "no members" as "household not created yet" — a saved
  /// district alone is not a household.
  bool get isEmpty => members.isEmpty;

  int get people => members.length + extraPeople.people;
  int get children =>
      members.where((m) => m.isChild).length + extraPeople.children;
  int get elderly =>
      members.where((m) => m.isElderly).length + extraPeople.elderly;

  HouseholdProfile copyWith({
    List<HouseholdMember>? members,
    String? homeDistrictId,
    ExtraPeople? extraPeople,
    HomeType? homeType,
    int? floor,
    bool? nearRiver,
    bool? nearCoast,
    bool? hasPets,
    List<String>? healthNotes,
    String? floodHistory,
    String? elevation,
    bool? familyMoved,
  }) =>
      HouseholdProfile(
        members: members ?? this.members,
        homeDistrictId: homeDistrictId ?? this.homeDistrictId,
        extraPeople: extraPeople ?? this.extraPeople,
        homeType: homeType ?? this.homeType,
        floor: floor ?? this.floor,
        nearRiver: nearRiver ?? this.nearRiver,
        nearCoast: nearCoast ?? this.nearCoast,
        hasPets: hasPets ?? this.hasPets,
        healthNotes: healthNotes ?? this.healthNotes,
        floodHistory: floodHistory ?? this.floodHistory,
        elevation: elevation ?? this.elevation,
        familyMoved: familyMoved ?? this.familyMoved,
        other: other,
      );

  /// The household when its owner says how many live there in all. Members win
  /// over the numbers: only what they do not cover becomes [extraPeople], and
  /// a total too small for the people named in it is raised.
  HouseholdProfile withCounts(
      {required int total, required int children, required int elderly}) {
    final kids =
        max(0, children - members.where((m) => m.isChild).length);
    final old =
        max(0, elderly - members.where((m) => m.isElderly).length);
    final ageless = members.where((m) => m.age == null).length;
    return copyWith(
      extraPeople: ExtraPeople(
        people: max(max(0, total - members.length), kids + old - ageless),
        children: kids,
        elderly: old,
      ),
    );
  }

  /// [members] after one of them was added, changed or removed. [counted]
  /// people leave [extraPeople], as [child] or [elder] if they are one.
  HouseholdProfile _withMembers(List<HouseholdMember> members,
      {int counted = 0, bool child = false, bool elder = false}) {
    var kids = extraPeople.children, old = extraPeople.elderly;
    if (child && kids > 0) kids--;
    if (elder && old > 0) old--;
    final ageless = members.where((m) => m.age == null).length;
    return copyWith(
      members: members,
      extraPeople: ExtraPeople(
        people: max(max(0, extraPeople.people - counted), kids + old - ageless),
        children: kids,
        elderly: old,
      ),
    );
  }

  /// With [m] added. [counted]: they are one of [extraPeople], now named.
  HouseholdProfile withMember(HouseholdMember m, {bool counted = true}) =>
      _withMembers([...members, m],
          counted: counted ? 1 : 0,
          child: counted && m.isChild,
          elder: counted && m.isElderly);

  /// With the member at [index] replaced. Somebody whose age was unknown may
  /// have been one of the counted children or elderly.
  HouseholdProfile withMemberAt(int index, HouseholdMember m) {
    final aged = _ageFillsGap && members[index].age == null;
    return _withMembers([...members]..[index] = m,
        child: aged && m.isChild, elder: aged && m.isElderly);
  }

  HouseholdProfile withoutMemberAt(int index) {
    final gone = _ageFillsGap && members[index].age == null;
    return _withMembers([...members]..removeAt(index),
        child: gone && extraPeople.children > 0,
        elder: gone && extraPeople.children == 0);
  }

  /// Some counted child or elderly person must be a member without an age.
  bool get _ageFillsGap =>
      extraPeople.children + extraPeople.elderly > extraPeople.people;

  static const _keys = {
    'members', 'homeDistrictId', 'extraPeople', 'homeType', 'floor',
    'nearRiver', 'nearCoast', 'hasPets', 'healthNotes', 'floodHistory',
    'elevation', 'familyMoved',
  };

  Map<String, dynamic> toJson() => {
        ...other,
        'members': members.map((m) => m.toJson()).toList(),
        'homeDistrictId': homeDistrictId,
        'extraPeople': extraPeople.toJson(),
        'homeType': homeType.name,
        'floor': floor,
        'nearRiver': nearRiver,
        'nearCoast': nearCoast,
        'hasPets': hasPets,
        'healthNotes': healthNotes,
        'floodHistory': floodHistory,
        'elevation': elevation,
        'familyMoved': familyMoved,
      };

  factory HouseholdProfile.fromJson(Map<String, dynamic> j) =>
      HouseholdProfile(
        // whereType skips corrupt non-map entries: one bad row must not
        // erase the entire household (life-safety data, plan §0.2).
        members: (_as<List>(j['members']) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(HouseholdMember.fromJson)
            .toList(),
        homeDistrictId: _as<String>(j['homeDistrictId']),
        extraPeople: ExtraPeople.fromJson(j['extraPeople']),
        homeType: HomeType.fromString(_as<String>(j['homeType']) ?? ''),
        floor: _int(j['floor']),
        nearRiver: _as<bool>(j['nearRiver']) ?? false,
        nearCoast: _as<bool>(j['nearCoast']) ?? false,
        hasPets: _as<bool>(j['hasPets']) ?? false,
        healthNotes:
            (_as<List>(j['healthNotes']) ?? []).whereType<String>().toList(),
        floodHistory: _as<String>(j['floodHistory']),
        elevation: _as<String>(j['elevation']),
        familyMoved: _as<bool>(j['familyMoved']) ?? false,
        other: _unknown(j, _keys),
      );

  /// JSON-string helpers mirroring Contact.encodeList/decodeList — the
  /// store only ever moves strings through SharedPreferences.
  static String encode(HouseholdProfile p) => jsonEncode(p.toJson());

  /// Never throws: absent, corrupt, or wrong-shape input degrades to
  /// [empty] so a broken read can never crash the UI.
  static HouseholdProfile decode(String? raw) => tryDecode(raw) ?? empty;

  /// Null when [raw] holds something that cannot be read.
  static HouseholdProfile? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return HouseholdProfile.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt JSON.
    }
    return null;
  }
}

/// The preferences the planner and the kit used to keep for themselves.
const oldFamilyKeys = {
  'family_size', 'family_children', 'family_elderly', 'family_pets',
  'family_home_type', 'family_floor', 'family_medical', 'family_river',
  'family_coast',
};

/// [home] with the old answers [old] (preference key to raw value) added.
/// What the household already says stays.
HouseholdProfile foldOldFamily(HouseholdProfile home, Map<String, Object?> old) {
  int count(String key) => (_int(old[key]) ?? 0).clamp(0, 99);
  bool yes(String key) => old[key] == true || old[key] == 'true';
  final medical = old['family_medical'];
  final notes = medical is List
      ? medical.whereType<String>()
      : (_as<String>(medical) ?? '').split(',');
  final counted = home.withCounts(
    total: max(count('family_size'), home.people),
    children: max(count('family_children'), home.children),
    elderly: max(count('family_elderly'), home.elderly),
  );
  return counted.copyWith(
    homeType: home.homeType == HomeType.unknown
        ? HomeType.fromString(_as<String>(old['family_home_type']) ?? '')
        : null,
    floor: home.floor ?? _int(old['family_floor']),
    nearRiver: home.nearRiver || yes('family_river'),
    nearCoast: home.nearCoast || yes('family_coast'),
    hasPets: home.hasPets || yes('family_pets'),
    healthNotes: {
      ...home.healthNotes,
      for (final n in notes)
        if (n.trim().isNotEmpty) n.trim(),
    }.toList(),
    familyMoved: true,
  );
}
