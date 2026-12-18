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
///     feed flapping warning→peace→warning cannot machine-gun the user.
///
/// Pure: no listeners, no I/O, no clock of its own — [shouldAlert] takes
/// `now`, so every rule above is unit-testable without a device.
class AlertController {
  AlertController({
    required ThreatLevel initialLevel,
    this.dedupeWindow = const Duration(seconds: 60),
  }) : _previous = initialLevel;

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
    if (next.index <= previous.index) return false;
    if (next.index < ThreatLevel.warning.index) return false;

    final lastAt = _lastAlertedAt;
    if (_lastAlerted == next &&
        lastAt != null &&
        now.difference(lastAt) < dedupeWindow) {
      return false;
    }

    _lastAlerted = next;
    _lastAlertedAt = now;
    return true;
  }
}
