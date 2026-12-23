import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'readiness_models.dart';

/// SharedPreferences-backed persistence for the seasonal readiness loop
/// (master plan §2.4). Mirrors `HouseholdStore` exactly: static methods,
/// one JSON blob under a `pref_*` key, and nothing that throws — this
/// card sits on Home, so a broken read must show an empty ring, never a
/// crash.
class ReadinessStore {
  static const _key = 'pref_readiness_state';

  /// Ticks after every save: the list and the plan share their ticks.
  static final changes = ValueNotifier<int>(0);

  /// Whole-state read. Any failure → [ReadinessState.empty].
  static Future<ReadinessState> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return ReadinessState.decode(prefs.getString(_key));
    } catch (_) {
      // shortcut: platform-channel/storage failure is unrecoverable
      // here; revisit if a reporting hook for silent data loss lands.
      return ReadinessState.empty;
    }
  }

  /// Whole-state write. One blob, so a check and a tip timestamp can
  /// never be half-written (plan §0.2 lesson).
  static Future<void> save(ReadinessState s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, ReadinessState.encode(s));
      changes.value++;
    } catch (_) {
      // Silent no-op — same reasoning as load(): never throw at the UI.
    }
  }

  /// Read-modify-write toggle, returning the state the caller should
  /// paint. The card paints optimistically and saves the same value.
  static Future<ReadinessState> toggle(String id) async {
    final next = (await load()).toggle(id);
    await save(next);
    return next;
  }

  /// Take the ticks off [ids], if they are on.
  static Future<void> uncheck(Set<String> ids) async {
    final s = await load();
    if (!s.checked.any(ids.contains)) return;
    await save(ReadinessState(
        checked: s.checked.difference(ids), lastTipAt: s.lastTipAt));
  }

  /// Record that a weekly tip was spoken. Merge-write: keeps the checked
  /// set, moves only the timestamp.
  static Future<void> markTipSpoken(DateTime at) async {
    final s = await load();
    await save(ReadinessState(checked: s.checked, lastTipAt: at));
  }
}
