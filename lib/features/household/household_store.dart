import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'household_check_in.dart';
import 'household_models.dart';

/// Persistence for the Phase 2 household ("বাড়ি") layer: static methods, one
/// JSON blob per key, kept in the encrypted store because it holds the
/// family's ages and health conditions.
///
/// It used to live in plain SharedPreferences. A value still found there is
/// the newest one — either not migrated yet, or written there because the
/// encrypted store was failing — so it wins, and each read tries again to
/// move it over. The plain copy goes only after the encrypted one reads back
/// identical.
///
/// The planner and the kit used to keep their own family as plain `family_*`
/// preferences. The first read adds those to the household and, by the same
/// rule, deletes them only after the household reads back with them in it.
///
/// Never throws — every method degrades to an empty profile (or a
/// silent no-op for writes) on corrupt JSON or storage failure. The
/// household card will sit on Home (the busiest screen in the app), so
/// a broken read must show "no household yet", never crash (plan §0:
/// data loss and crashes are the worst bug class in a life-safety app).
class HouseholdStore {
  /// Ticks after every save: the household shows on two tabs at once.
  static final changes = ValueNotifier<int>(0);

  static const _key = 'pref_household_profile';

  /// Whether the cloud assistant may be told the family's ages and health
  /// details. Plain preference, off unless the user turns it on in settings.
  static const prefCloudHousehold = 'pref_cloud_household';

  // Own namespace, and no resetOnError: the plugin's default answer to one
  // failed decryption is to erase everything it holds.
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(
      resetOnError: false,
      storageNamespace: 'shongjog_household',
    ),
  );

  /// The stored blob. Throws if the encrypted store cannot be read, so that
  /// an edit is never built on top of a profile that only looks empty.
  static Future<String?> _read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final plain = prefs.getString(key);
    if (plain != null) {
      await _migrate(prefs, key, plain);
      return plain;
    }
    try {
      return await _secure.read(key: key);
    } on MissingPluginException {
      return null; // no encrypted store on this platform, so nothing in it
    }
  }

  static Future<void> _write(String key, String raw) async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(key)) {
      try {
        await _secure.write(key: key, value: raw);
        return;
      } catch (_) {
        // Fall through: a plain copy beats losing the family's details.
      }
    }
    await prefs.setString(key, raw);
    await _migrate(prefs, key, raw);
  }

  /// Copy, verify, then delete. Any failure leaves the plain copy in place.
  static Future<void> _migrate(
      SharedPreferences prefs, String key, String raw) async {
    try {
      await _secure.write(key: key, value: raw);
      final copied = await _secure.read(key: key) == raw;
      // Re-check the source: a save may have replaced it in the meantime.
      if (copied && prefs.getString(key) == raw) await prefs.remove(key);
    } catch (_) {
      // Retried on the next read.
    }
  }

  /// Edits wait for each other, so that two of them never start from the same
  /// profile and lose one.
  static Future<void>? _busy;

  static Future<T> _inTurn<T>(Future<T> Function() job) async {
    while (_busy != null) {
      await _busy;
    }
    final done = Completer<void>();
    _busy = done.future;
    try {
      return await job();
    } finally {
      _busy = null;
      done.complete();
    }
  }

  static Future<HouseholdProfile> _loadOrThrow() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = await _read(_key);
    final saved = HouseholdProfile.tryDecode(raw);
    var p = saved ?? HouseholdProfile.empty;
    if (oldFamilyKeys.any(prefs.containsKey)) {
      if (!p.familyMoved) {
        p = foldOldFamily(p, {for (final k in oldFamilyKeys) k: prefs.get(k)});
        // A profile that cannot be decoded is left as it is, and one still
        // waiting in plain preferences means the encrypted store is failing.
        // The old answers are shown either way and moved on a later read.
        if (saved == null || prefs.containsKey(_key)) return _placed(prefs, p);
        final moved = HouseholdProfile.encode(p);
        try {
          await _secure.write(key: _key, value: moved);
          if (await _secure.read(key: _key) != moved) return _placed(prefs, p);
        } catch (_) {
          return _placed(prefs, p);
        }
      }
      try {
        for (final k in oldFamilyKeys) {
          await prefs.remove(k);
        }
      } catch (_) {
        // Already in the household, and marked as such. Tried again later.
      }
    }
    return _placed(prefs, p);
  }

  /// The district is chosen in the user profile, so that one is the newest.
  static HouseholdProfile _placed(SharedPreferences prefs, HouseholdProfile p) {
    final district = prefs.get('user_district');
    return district is String ? p.copyWith(homeDistrictId: district) : p;
  }

  /// The household, or null when it exists but cannot be read right now.
  /// Editors use this: a form on top of a profile that only looks empty would
  /// ask the family for everything again.
  static Future<HouseholdProfile?> tryLoad() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return oldFamilyKeys.any(prefs.containsKey)
          ? await _inTurn(_loadOrThrow)
          : await _loadOrThrow();
    } catch (_) {
      return null;
    }
  }

  /// Whole-profile read. Any failure → [HouseholdProfile.empty].
  static Future<HouseholdProfile> load() async =>
      await tryLoad() ?? HouseholdProfile.empty;

  /// Read, change, write. False when it could not be read or saved; then the
  /// stored household is untouched.
  static Future<bool> update(
          HouseholdProfile Function(HouseholdProfile) change) =>
      _inTurn(() async {
        try {
          final p = await _loadOrThrow();
          final next = change(p);
          if (identical(next, p)) return true;
          await _write(_key, HouseholdProfile.encode(next));
          changes.value++;
          return true;
        } catch (_) {
          return false;
        }
      });

  /// Whole-profile write, over whatever is there. To change something use
  /// [update].
  static Future<void> save(HouseholdProfile p) => _inTurn(() async {
        try {
          await _write(_key, HouseholdProfile.encode(p));
          changes.value++;
        } catch (_) {
          // Silent no-op — never throw at the UI.
        }
      });

  /// Append a member. If people are known only as a number, [counted] says
  /// that this is one of them and not one more.
  static Future<bool> addMember(HouseholdMember m, {bool counted = true}) =>
      update((p) => p.withMember(m, counted: counted));

  /// Remove by list position. Members have no stable id, and JSON arrays
  /// preserve order, so the index is the honest handle for a positional
  /// list — round-2 UI passes the index it rendered. Out of range: no-op.
  static Future<bool> removeMemberAt(int index) => update((p) =>
      index < 0 || index >= p.members.length ? p : p.withoutMemberAt(index));

  /// Replace the member at [index] (e.g. the round-2 edit form saving).
  /// Out of range: no-op.
  static Future<bool> updateMemberAt(int index, HouseholdMember m) =>
      update((p) =>
          index < 0 || index >= p.members.length ? p : p.withMemberAt(index, m));

  /// The family's saved plan may name an illness, so it is kept the same way.
  static const _planKey = 'pref_our_plan';

  static Future<String?> readPlan() => _read(_planKey);

  /// Read, change, write. False when it could not be read or saved.
  static Future<bool> updatePlan(String Function(String? raw) change) =>
      _inTurn(() async {
        try {
          await _write(_planKey, change(await _read(_planKey)));
          return true;
        } catch (_) {
          return false;
        }
      });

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
      return _decodeCheckIns(await _read(_checkInKey));
    } catch (_) {
      return {};
    }
  }

  static Map<String, DateTime> _decodeCheckIns(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final out = <String, DateTime>{};
      decoded.forEach((name, value) {
        final ts = value is String ? DateTime.tryParse(value) : null;
        if (ts != null) out[name] = ts;
      });
      return out;
    } on FormatException {
      return {};
    }
  }

  /// Merge-write: an update only moves a member's timestamp forward
  /// ([mergeCheckIns]), so a stale report can never regress the card.
  static Future<void> recordCheckIns(Map<String, DateTime> updates) async {
    if (updates.isEmpty) return;
    try {
      final merged =
          mergeCheckIns(_decodeCheckIns(await _read(_checkInKey)), updates);
      await _write(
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
