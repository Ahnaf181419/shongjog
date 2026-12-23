import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/threat_state_service.dart';

/// Decides whether a threat-level transition deserves the full-screen
/// alert (master plan PHASE 3.1).
///
/// Every rule here is a trust rule, not a styling rule — one false alarm
/// costs more than a missed one (Google killed AEAS in Brazil over
/// exactly that):
///
///   * only a RISE presents. De-escalation stays silent, and the level
///     already standing when the listener attached never re-alerts (the
///     constructor seeds [_previous] with it);
///   * only `warning` and `crisis` present — `watch` is the home banner's
///     job, and `peace` is not an event at all;
///   * the same level does not alert twice inside [dedupeWindow], so a
///     feed flapping warning→peace→warning cannot machine-gun the user;
///   * a danger already shown before the app restarted stays quiet for
///     [standingWindow]. The level always starts at peace on a cold start, so
///     without this a standing warning would sound on every launch.
///
/// No listeners and no clock of its own — [shouldAlert] takes `now`. The only
/// I/O is the last alert in SharedPreferences, read once by [restore].
class AlertController {
  AlertController({
    required ThreatLevel initialLevel,
    this.dedupeWindow = const Duration(seconds: 60),
  }) : _previous = initialLevel;

  /// How long an alert shown in an earlier run silences the same danger.
  /// After this a cold start may remind the user once more.
  static const Duration standingWindow = Duration(hours: 12);

  /// "level|epochMs" in ONE key, so two quick saves cannot interleave.
  static const _prefsKey = 'last_alert';

  /// The alert shown in an EARLIER run. Never set by this run's own alerts:
  /// those are covered by [_previous] and [dedupeWindow].
  static ({ThreatLevel level, DateTime at})? _earlierRun;
  static bool _restored = false;

  /// Load the last alert of the previous run. Must finish before the level can
  /// rise; `updateThreatState` awaits it. Repeat calls do nothing.
  static Future<void> restore() async {
    if (_restored) return;
    _restored = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final parts = (prefs.getString(_prefsKey) ?? '').split('|');
      final level = ThreatLevel.values.asNameMap()[parts.first];
      final at = int.tryParse(parts.last);
      if (level != null && at != null) {
        _earlierRun =
            (level: level, at: DateTime.fromMillisecondsSinceEpoch(at));
      }
    } catch (_) {
      // Unreadable: alert as if it were new. A repeat beats a silence.
    }
  }

  /// Forget the in-memory state, as a process restart does.
  @visibleForTesting
  static void debugRestart() {
    _earlierRun = null;
    _restored = false;
  }

  /// Whether an earlier run already alerted for [level] or something worse.
  static bool seenInEarlierRun(ThreatLevel level, DateTime now) {
    final e = _earlierRun;
    return e != null &&
        level.index <= e.level.index &&
        now.difference(e.at) < standingWindow;
  }

  static Future<void> _save(ThreatLevel? level, DateTime at) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (level == null) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(
            _prefsKey, '${level.name}|${at.millisecondsSinceEpoch}');
      }
    } catch (_) {
      // Losing this only costs one repeated alert.
    }
  }

  /// A re-alert for the same level inside this window is ignored.
  final Duration dedupeWindow;

  ThreatLevel _previous;
  ThreatLevel? _lastAlerted;
  DateTime? _lastAlertedAt;

  /// Feed EVERY level change through here, in order. Returns true when
  /// the alert should be presented for [next].
  bool shouldAlert(ThreatLevel next, DateTime now) {
    final previous = _previous;
    _previous = next;
    if (next.index < previous.index) {
      // The danger eased, so a later rise is news again, in this run and
      // after a restart.
      _earlierRun = null;
      final stillAlerting = next.index >= ThreatLevel.warning.index;
      unawaited(_save(stillAlerting ? next : null, now));
      return false;
    }
    if (next == previous) return false;

    // This run has now seen the danger at a lower level than the earlier run
    // left it, so climbing back up is news, not a repeat.
    final earlier = _earlierRun;
    if (earlier != null && next.index < earlier.level.index) {
      _earlierRun = (level: next, at: earlier.at);
      unawaited(_save(
          next.index >= ThreatLevel.warning.index ? next : null, earlier.at));
    }
    if (next.index < ThreatLevel.warning.index) return false;

    final lastAt = _lastAlertedAt;
    if (_lastAlerted == next &&
        lastAt != null &&
        now.difference(lastAt) < dedupeWindow) {
      return false;
    }

    if (seenInEarlierRun(next, now)) return false;

    unawaited(_save(next, now));
    _lastAlerted = next;
    _lastAlertedAt = now;
    return true;
  }
}
