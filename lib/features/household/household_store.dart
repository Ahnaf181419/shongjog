import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'household_check_in.dart';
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

  // ── Check-in timestamps (§2.2 "আমি ঠিক আছি") ────────────────────
  //
  // `name → last known "ঠিক আছে" time`, kept under its own key rather
  // than inside the profile blob so the profile's persisted shape — and
  // every existing test on it — stays byte-identical. Keyed by member
  // NAME (members have no stable id); see `checkInsFromReports` in
  // household_check_in.dart for how a report is matched to a member.
  static const _checkInKey = 'pref_household_checkins';

  /// Whole-map read. Any failure → an empty map (never throws).
  static Future<Map<String, DateTime>> loadCheckIns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_checkInKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final out = <String, DateTime>{};
      decoded.forEach((name, value) {
        final ts = value is String ? DateTime.tryParse(value) : null;
        if (ts != null) out[name] = ts;
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  /// Merge-write: an update only moves a member's timestamp forward
  /// ([mergeCheckIns]), so a stale report can never regress the card.
  static Future<void> recordCheckIns(Map<String, DateTime> updates) async {
    if (updates.isEmpty) return;
    try {
      final merged = mergeCheckIns(await loadCheckIns(), updates);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _checkInKey,
        jsonEncode(
          merged.map((k, v) => MapEntry(k, v.toIso8601String())),
        ),
      );
    } catch (_) {
      // Silent no-op — same reasoning as save(): never throw at the UI.
    }
  }
}
