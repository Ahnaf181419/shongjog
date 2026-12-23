import 'dart:convert';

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

  const HouseholdMember({
    required this.name,
    required this.relation,
    this.age,
    this.phone,
    this.needsHelpMoving = false,
    this.bloodGroup,
    this.medicalNotes,
    this.publicKey,
  });

  Map<String, dynamic> toJson() => {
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
  /// corrupt) must never take the whole household down with it — unknown
  /// or missing fields degrade to defaults. Ages cast via `num` because
  /// jsonDecode hands back a double when a value was written as `70.0`.
  factory HouseholdMember.fromJson(Map<String, dynamic> j) =>
      HouseholdMember(
        name: j['name'] as String? ?? '',
        relation: j['relation'] as String? ?? '',
        age: (j['age'] as num?)?.toInt(),
        phone: j['phone'] as String?,
        needsHelpMoving: j['needsHelpMoving'] as bool? ?? false,
        bloodGroup: j['bloodGroup'] as String?,
        medicalNotes: j['medicalNotes'] as String?,
        publicKey: j['publicKey'] as String?,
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
      );
}

/// The whole household: its members plus where they live.
class HouseholdProfile {
  final List<HouseholdMember> members;

  /// Canonical, locale-independent district id as produced by
  /// `districtCanonicalId` in `features/profile/districts_loader.dart`
  /// (`__district_<div>_<dist>`) — the same id `UserProfileData` persists,
  /// so both resolve identically via `districtFromCanonicalId`. Kept as an
  /// opaque string here so this model stays pure Dart (no asset loading)
  /// and unit-testable without the district bundle.
  final String? homeDistrictId;

  const HouseholdProfile({
    this.members = const [],
    this.homeDistrictId,
  });

  static const empty = HouseholdProfile();

  /// The UI treats "no members" as "household not created yet" — a saved
  /// district alone is not a household.
  bool get isEmpty => members.isEmpty;

  Map<String, dynamic> toJson() => {
        'members': members.map((m) => m.toJson()).toList(),
        'homeDistrictId': homeDistrictId,
      };

  factory HouseholdProfile.fromJson(Map<String, dynamic> j) =>
      HouseholdProfile(
        // whereType skips corrupt non-map entries: one bad row must not
        // erase the entire household (life-safety data, plan §0.2).
        members: ((j['members'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(HouseholdMember.fromJson)
            .toList(),
        homeDistrictId: j['homeDistrictId'] as String?,
      );

  /// JSON-string helpers mirroring Contact.encodeList/decodeList — the
  /// store only ever moves strings through SharedPreferences.
  static String encode(HouseholdProfile p) => jsonEncode(p.toJson());

  /// Never throws: absent, corrupt, or wrong-shape input degrades to
  /// [empty] so a broken read can never crash the UI.
  static HouseholdProfile decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return HouseholdProfile.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt JSON — fall through to the empty default.
    }
    return empty;
  }
}
