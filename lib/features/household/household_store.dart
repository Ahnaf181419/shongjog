import 'package:shared_preferences/shared_preferences.dart';

import 'household_models.dart';

/// SharedPreferences-backed persistence for the Phase 2 household
/// ("বাড়ি") layer. Follows the ContactsRepository shape exactly:
/// static methods, one JSON blob under a `pref_*` key.
///
/// Never throws — every method degrades to an empty profile (or a
/// silent no-op for writes) on corrupt JSON or storage failure. The
/// household card will sit on Home (the busiest screen in the app), so
/// a broken read must show "no household yet", never crash (plan §0:
/// data loss and crashes are the worst bug class in a life-safety app).
class HouseholdStore {
  static const _key = 'pref_household_profile';

  /// Whole-profile read. Any failure → [HouseholdProfile.empty].
  static Future<HouseholdProfile> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return HouseholdProfile.decode(prefs.getString(_key));
    } catch (_) {
      // shortcut: platform-channel/storage failure is unrecoverable
      // here; revisit if a reporting hook for silent data loss lands.
      return HouseholdProfile.empty;
    }
  }

  /// Whole-profile write. Members are a small list — one blob write is
  /// cheaper and more atomic than per-key writes (plan §0.2 lesson).
  static Future<void> save(HouseholdProfile p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, HouseholdProfile.encode(p));
    } catch (_) {
      // Silent no-op — same reasoning as load(): never throw at the UI.
    }
  }

  /// Append a member and persist (mirrors ContactsRepository.addCustom's
  /// read-modify-write).
  static Future<void> addMember(HouseholdMember m) async {
    final p = await load();
    await save(HouseholdProfile(
      members: [...p.members, m],
      homeDistrictId: p.homeDistrictId,
    ));
  }

  /// Remove by list position. Members have no stable id, and JSON arrays
  /// preserve order, so the index is the honest handle for a positional
  /// list — round-2 UI passes the index it rendered.
  static Future<void> removeMemberAt(int index) async {
    final p = await load();
    if (index < 0 || index >= p.members.length) return; // no-op, never throws
    final list = [...p.members]..removeAt(index);
    await save(
        HouseholdProfile(members: list, homeDistrictId: p.homeDistrictId));
  }

  /// Replace the member at [index] (e.g. the round-2 edit form saving).
  static Future<void> updateMemberAt(int index, HouseholdMember m) async {
    final p = await load();
    if (index < 0 || index >= p.members.length) return; // no-op, never throws
    final list = [...p.members];
    list[index] = m;
    await save(
        HouseholdProfile(members: list, homeDistrictId: p.homeDistrictId));
  }
}
