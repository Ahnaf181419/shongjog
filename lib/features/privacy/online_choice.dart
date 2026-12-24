import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the person lets out over the internet. Null until they choose.
///
/// Asked calmly on Home, never at the moment of danger. SMS, calls, nearby
/// phones and warnings do not look at this at all.
abstract final class OnlineChoice {
  static const coordinatorsKey = 'pref_online_coordinators';
  static const aiKey = 'pref_online_ai';

  /// Set while the coordinators' last word from this phone is "in danger".
  static const _openDangerKey = 'pref_online_open_danger';

  /// For labels that cannot wait. Decisions use [mayUseAi].
  static final ValueNotifier<bool> aiOn = ValueNotifier(false);

  static Future<({bool? coordinators, bool? ai})> read() async {
    final prefs = await SharedPreferences.getInstance();
    final ai = prefs.getBool(aiKey);
    aiOn.value = ai ?? false;
    return (coordinators: prefs.getBool(coordinatorsKey), ai: ai);
  }

  static Future<void> save({bool? coordinators, bool? ai}) async {
    final prefs = await SharedPreferences.getInstance();
    if (coordinators != null) {
      await prefs.setBool(coordinatorsKey, coordinators);
    }
    if (ai != null) {
      await prefs.setBool(aiKey, ai);
      aiOn.value = ai;
    }
  }

  /// Any doubt means no.
  static Future<bool> mayUseAi() async {
    try {
      return (await read()).ai ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> mayListName() async {
    try {
      return (await read()).coordinators ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The safety [report] as the coordinators may get it, or null.
  ///
  /// - Yes: all of it.
  /// - Not asked yet: only "in danger". Pressing that is the wish to be found,
  ///   and nobody should have to answer a question first.
  /// - No: nothing, also not in danger. The screen says so.
  ///
  /// One exception: after a danger they were told about, "safe" always goes,
  /// without name, number or place. Otherwise people would search in vain.
  static Future<Map<String, dynamic>?> forCoordinators(
      Map<String, dynamic> report) async {
    final danger = report['status'] == 'danger';
    try {
      final prefs = await SharedPreferences.getInstance();
      final choice = prefs.getBool(coordinatorsKey);
      if (danger) {
        if (choice == false) return null;
        await prefs.setBool(_openDangerKey, true);
        return report;
      }
      final open = prefs.getBool(_openDangerKey) ?? false;
      if (open) await prefs.remove(_openDangerKey);
      if (choice ?? false) return report;
      return open ? _nameless(report) : null;
    } catch (e) {
      debugPrint('[OnlineChoice] not read: ${e.runtimeType}');
      return danger ? report : null;
    }
  }

  static Map<String, dynamic> _nameless(Map<String, dynamic> report) => {
        for (final key in ['id', 'userId', 'status', 'timestamp', 'hopCount'])
          key: report[key],
        'userName': null,
        'userPhone': '',
      };

  /// What is left of a [report] from [forCoordinators] that had to wait, if
  /// the answer has become no since.
  static Future<Map<String, dynamic>?> stillAllowed(
      Map<String, dynamic> report) async {
    if ((await read()).coordinators ?? true) return report;
    if (report['status'] != 'danger') return _nameless(report);
    await dangerDeleted(); // they never heard of it
    return null;
  }

  static Future<void> setCoordinators(bool? choice) async {
    final prefs = await SharedPreferences.getInstance();
    choice == null
        ? await prefs.remove(coordinatorsKey)
        : await prefs.setBool(coordinatorsKey, choice);
  }

  static const _knownKey = 'pref_online_known';

  /// True once: at the first start after an update from a version that never
  /// asked. That version listed the name, which has to come off until there is
  /// a yes, and may have reported a danger, which "safe" must still call off.
  static Future<bool> takeOver() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_knownKey) ?? false) return false;
    await prefs.setBool(_knownKey, true);
    if (!(prefs.getBool('pref_has_onboarded') ?? false) ||
        prefs.containsKey(coordinatorsKey)) {
      return false;
    }
    await prefs.setBool(_openDangerKey, true);
    return true;
  }

  /// The danger report itself was deleted, so there is nothing to call off.
  static Future<void> dangerDeleted() async =>
      (await SharedPreferences.getInstance()).remove(_openDangerKey);
}
