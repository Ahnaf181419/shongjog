import 'package:flutter/foundation.dart';

/// The app's global threat posture — the "Cockpit" brain (master plan §1.1).
///
/// The whole home surface reorganises around this value: `peace` shows the
/// everyday dashboard, `warning`/`crisis` collapse it to three giant targets.
/// Because it drives layout, it must NEVER be null or throw — a broken
/// evaluation must degrade to [ThreatLevel.peace] (the familiar, calm
/// surface) rather than to an error screen at the worst possible moment.
///
/// Order is load-bearing: escalation (`+1 level`) walks `values[index + 1]`,
/// so `peace` must stay first and `crisis` last.
enum ThreatLevel { peace, watch, warning, crisis }

/// One step up the ladder, saturating at [ThreatLevel.crisis].
extension ThreatLevelEscalation on ThreatLevel {
  ThreatLevel get escalated => this == ThreatLevel.crisis
      ? ThreatLevel.crisis
      : ThreatLevel.values[index + 1];
}

/// Which feed a signal came from. Provenance only — it never changes the
/// evaluation, but the Cockpit UI will want to say *why* it is in a state
/// ("GDACS reports…"), and debugging a wrong level without source tags is
/// guesswork.
enum HazardSource {
  bmd('BMD'),
  gdacs('GDACS'),
  usgs('USGS'),
  eonet('NASA EONET');

  const HazardSource(this.label);

  /// Proper name of the feed, shown to the user as the source of an alert.
  final String label;
}

/// Hazard taxonomy across the three feeds. `cyclone` exists as its own
/// value (not just "storm") because it is the only type the season rule
/// and Bangladesh's cyclone culture treat specially.
enum HazardType {
  cyclone,
  flood,
  earthquake,
  wildfire,
  volcano,
  landslide,
  drought,
  other,
}

/// Severity of a single hazard event, normalised across feeds.
///
/// Adapter contract (Round 2):
///   GDACS `red`/`orange` → `high`, `green` → `low`, `unknown` → `unknown`.
///   USGS  `strong` (M ≥ 6) → `high`, `moderate` (M ≥ 5) → `moderate`,
///         `light` → `low` — reusing the buckets the hazards card already
///         defines, so the cockpit and the card can never disagree.
///   EONET carries no severity at all → `unknown`.
enum SignalSeverity { high, moderate, low, unknown }

/// One GDACS/USGS/EONET event projected into the shape the evaluator
/// needs — plain Dart, const-constructible, no imports from the feed
/// classes (they are `http`+Flutter-bound; this file must stay pure so
/// the brain is unit-testable without a device).
///
/// Field semantics:
///   [distanceKm] — distance from the *user*, null when it cannot be
///   computed (no GPS fix, or the adapter hasn't run yet). Null does NOT
///   mean far: the feeds are pre-filtered to the Bangladesh region, so an
///   unknown distance is treated as "in the region" (near, but never
///   very-near — that judgement needs real numbers). Cyclones are kept from
///   the whole Bay of Bengal, so the GDACS adapter measures those from the
///   coast when there is no fix instead of passing null.
///
///   [eventTime] — when the event happened/started. Null means undated;
///   undated events are assumed current rather than dropped, because the
///   feeds themselves only list recent/active items. Dropping them would
///   make the cockpit go blind exactly when a feed omits a timestamp.
///
///   [isActive] — three states, because the feeds differ:
///     null  = one-shot/unknown lifetime (any earthquake) — expires via
///             the 24 h staleness gate;
///     true  = confirmed ongoing (EONET `closed == null`, GDACS
///             `iscurrent`) — stays live regardless of age: a flood open
///             for 3 days is still flooding;
///     false = confirmed over (EONET `closed != null`, GDACS no longer
///             current) — ignored entirely.
class HazardSignal {
  final HazardSource source;
  final HazardType type;
  final SignalSeverity severity;
  final double? distanceKm;
  final DateTime? eventTime;
  final bool? isActive;

  const HazardSignal({
    required this.source,
    required this.type,
    required this.severity,
    this.distanceKm,
    this.eventTime,
    this.isActive,
  });
}

/// Warning-relevant slice of an Open-Meteo [WeatherSnapshot]. Only the
/// fields that can move the threat level; the UI keeps using the full
/// snapshot for display.
///
///   [precipitationMmPerHour] — rain rate. Open-Meteo reports a 15-minute
///   total; `WeatherSnapshot` converts it. Null = no data → no contribution.
///   [windKph] — Open-Meteo `current.wind_speed_10m`.
///   [weatherCode] — WMO interpretation code (95/96/99 thunderstorm,
///   65 heavy rain, 82 heavy showers). A qualitative backstop for when
///   the quantitative fields are absent or zero.
///   [observedAt] — when the reading was taken. Provenance only.
class WeatherSignal {
  final double? precipitationMmPerHour;
  final double? windKph;
  final int? weatherCode;
  final DateTime? observedAt;

  const WeatherSignal({
    this.precipitationMmPerHour,
    this.windKph,
    this.weatherCode,
    this.observedAt,
  });
}

/// A coordinator/admin broadcast, projected from `AdminMessage`.
///
/// Today's messages carry only free text, so the adapter always passes both
/// flags as false and **no broadcast changes the threat level yet**. The
/// evaluator is ready for the day the coordinator screen sends a real flag.
class BroadcastSignal {
  /// "Authorities say pay attention" — raises whatever the machine
  /// signals concluded by one level.
  final bool isEmergency;

  /// "Authorities say this is a crisis" — forces
  /// [ThreatLevel.crisis]. Distinct from [isEmergency] because a human
  /// must be able to cut through every machine-derived threshold.
  final bool isCrisis;

  const BroadcastSignal({this.isEmergency = false, this.isCrisis = false});
}

// --- Tunables. Every number below is a judgement call, not a law. -------

/// "Near" — matches the marine card's coast-awareness convention
/// (anything within ~150 km of the reference point is coastal). The same
/// radius reads correctly for cyclones and trans-border floods.
const double _nearKm = 150;

/// "Very near" — inside this, a high-severity event is no longer
/// regional news; it is probably about to affect the user directly.
const double _veryNearKm = 50;

/// Cyclones get their own, larger radii, because the feed gives the position
/// of the EYE while the harm reaches far beyond it:
///
///   * a Bay of Bengal storm moves about 15-25 km/h. 300 km is roughly 12-20
///     hours before the eye arrives — the time people need to move livestock,
///     papers and children in daylight. That is `warning`.
///   * damaging wind and the surge arrive hours before the eye, and gale winds
///     commonly reach 100 km or more from it. At 100 km it is time to already
///     be in shelter. That is `crisis`.
///
/// Anything farther out in the Bay is `watch`, whatever its severity.
const double _cycloneNearKm = 300;
const double _cycloneVeryNearKm = 100;

/// A one-shot/undated event stops counting 24 h after its timestamp. A
/// M6 quake or a red GDACS alert from 3 days ago must not keep the app
/// locked in warning mode — alert fatigue is itself a safety hazard.
const Duration _staleAfter = Duration(hours: 24);

/// Rain rate, mm per hour. BMD-style conventions are stated per day
/// (44+ mm/24 h = "heavy"); Open-Meteo gives us the current hour, so
/// this is the hourly rate that feels equivalent. Tunable.
///
/// Rain alone never goes past `watch`. A 15-minute monsoon shower easily
/// passes 20 mm/h, and a full-screen warning for every shower teaches people
/// to dismiss the one that matters.
const double _rainWatchMmPerHour = 8; // ~200 mm/day sustained: heavy rain.

/// Wind, kph. 62 kph is the BMD "cyclonic storm" floor — the point at
/// which a storm stops being weather and becomes a named event. 40 kph
/// is squally-gale territory: kite weather, not shelter weather, but a
/// signal to watch. Tunable.
const double _windWatchKph = 40;
const double _windWarningKph = 62;

/// Bangladesh's two cyclone seasons: pre-monsoon (Mar–May) and
/// post-monsoon (Sep–Nov). The Bay of Bengal spawns almost all of the
/// country's worst storms in these windows; a storm signal here deserves
/// more respect than the same signal in February.
const Set<int> _cycloneSeasonMonths = {3, 4, 5, 9, 10, 11};

/// Pure evaluation of the app's [ThreatLevel]. Never null, never throws
/// on odd input — worst case it returns [ThreatLevel.peace].
///
/// Evaluation order (later steps can only raise, never lower):
///   1. hazard feeds — max level over all live signals;
///   2. weather thresholds;
///   3. cyclone-season bump;
///   4. admin broadcast — last, so a human flag outranks every
///      machine-derived threshold.
ThreatLevel evaluateThreatLevel({
  required List<HazardSignal> hazards,
  required WeatherSignal? weather,
  required BroadcastSignal? broadcast,
  DateTime? now,
}) =>
    _evaluate(hazards, weather, broadcast, now ?? DateTime.now()).level;

/// [evaluateThreatLevel] plus the signal that drove the result, so the alert
/// screen can say who reported the danger and when.
({ThreatLevel level, String? source, DateTime? time}) _evaluate(
  List<HazardSignal> hazards,
  WeatherSignal? weather,
  BroadcastSignal? broadcast,
  DateTime at,
) {
  var level = ThreatLevel.peace;
  String? source;
  DateTime? time;
  for (final signal in hazards) {
    final s = _hazardSignalLevel(signal, at);
    if (s.index > level.index) {
      level = s;
      source = signal.source.label;
      time = signal.eventTime;
    }
  }

  final w = _weatherLevel(weather);
  if (w.index > level.index) {
    level = w;
    source = 'Open-Meteo';
    time = weather?.observedAt;
  }

  // Cyclone season + ANY active nearby tropical-storm signal → +1.
  // "Nearby" reuses the 150 km near test; an undated distance counts as
  // nearby because the feeds are already region-filtered. A storm in
  // season that is 400 km out to sea is the classic "signal 1-4" day:
  // feeds alone say watch, the season says take it seriously. The bump keeps
  // the 150 km radius rather than the 300 km cyclone tier: bumping at 300 km
  // would jump straight from watch to crisis and skip the warning entirely.
  final stormNearby = hazards.any(
    (s) => _counts(s, at) && s.type == HazardType.cyclone && _isNear(s),
  );
  if (_cycloneSeasonMonths.contains(at.month) && stormNearby) {
    level = level.escalated;
  }

  if (broadcast != null) {
    // An emergency flag is one level above what the feeds concluded —
    // authorities escalate, the machine only advises. It saturates at
    // crisis: there is nothing above "everything is about the 3 targets".
    if (broadcast.isEmergency) level = level.escalated;
    if (broadcast.isCrisis) {
      level = ThreatLevel.crisis;
      // A human raised this, not a feed — do not credit one.
      source = null;
      time = null;
    }
  }

  return (level: level, source: source, time: time);
}

/// Level contribution of a single hazard signal.
ThreatLevel _hazardSignalLevel(HazardSignal s, DateTime now) {
  if (!_counts(s, now)) return ThreatLevel.peace;

  // Not high severity (GDACS green/unknown, USGS light/moderate, every
  // EONET event): any live regional signal keeps the app at watch —
  // "something is brewing, prep-checklist surfaces". Severity alone
  // cannot reach warning; that needs high severity AND proximity.
  if (s.severity != SignalSeverity.high) return ThreatLevel.watch;

  // High severity (GDACS red/orange, USGS M6+). Undated distance maps
  // to the near boundary: in-region but never very-near without real
  // numbers — "possibly 40 km away" must not put the app in crisis.
  final isCyclone = s.type == HazardType.cyclone;
  final effectiveKm = s.distanceKm ?? _nearKm;
  if (effectiveKm <= (isCyclone ? _cycloneVeryNearKm : _veryNearKm)) {
    return ThreatLevel.crisis;
  }
  if (effectiveKm <= (isCyclone ? _cycloneNearKm : _nearKm)) {
    return ThreatLevel.warning;
  }

  // High severity but far: serious, regional, not yet this user's
  // emergency.
  return ThreatLevel.watch;
}

/// Whether a signal is live at all. See [HazardSignal.isActive] for the
/// three-state contract; stale one-shot events (>24 h) are dropped so
/// alert fatigue can't set in, while confirmed-ongoing events (an open
/// EONET flood) stay live past 24 h — "open" means still happening.
bool _counts(HazardSignal s, DateTime now) {
  if (s.isActive == false) return false;
  final age = s.eventTime == null ? null : now.difference(s.eventTime!);
  if (age != null && age > _staleAfter && s.isActive != true) return false;
  return true;
}

bool _isNear(HazardSignal s) => s.distanceKm == null || s.distanceKm! <= _nearKm;

/// Level contribution of weather. Null weather (offline, fetch failure)
/// contributes nothing — the cockpit degrades to feeds-only rather than
/// guessing.
ThreatLevel _weatherLevel(WeatherSignal? w) {
  if (w == null) return ThreatLevel.peace;

  var level = ThreatLevel.peace;

  final rain = w.precipitationMmPerHour;
  if (rain != null && rain >= _rainWatchMmPerHour) {
    level = ThreatLevel.watch;
  }

  final wind = w.windKph;
  if (wind != null && wind >= _windWarningKph) {
    if (level.index < ThreatLevel.warning.index) {
      level = ThreatLevel.warning;
    }
  } else if (wind != null && wind >= _windWatchKph) {
    if (level == ThreatLevel.peace) level = ThreatLevel.watch;
  }

  // WMO codes as a qualitative backstop: thunderstorm (95/96/99) or
  // heavy rain/showers (65/82) when the numbers are missing.
  final code = w.weatherCode;
  if (code != null && (code >= 95 || code == 65 || code == 82)) {
    if (level == ThreatLevel.peace) level = ThreatLevel.watch;
  }

  return level;
}

/// Reactive holder of the app's [ThreatLevel].
///
/// Mirrors [ConnectivityProvider]: a cached value plus [ChangeNotifier],
/// so UI surfaces rebuild on state change instead of re-deriving it.
/// No timers and no network — Round 2 adapters push fresh signals in
/// via [update] whenever the feeds reload. [notifyListeners] fires only
/// when the level actually changes: the Cockpit's AnimatedSwitcher
/// transition should run once per state change, not once per feed poll.
class ThreatStateService extends ChangeNotifier {
  ThreatLevel _level = ThreatLevel.peace;

  ThreatLevel get level => _level;

  String? _source;
  DateTime? _sourceTime;

  /// Name of the feed behind the current [level] ("GDACS"), and the time of
  /// its report. Null at peace, or when the feed gave no time. Updated on
  /// every [update], including ones that leave the level unchanged.
  String? get source => _source;
  DateTime? get sourceTime => _sourceTime;

  /// Re-evaluate from fresh signals. Pass the full signal set each call
  /// (not a delta) — evaluation is a pure function of its inputs.
  void update({
    List<HazardSignal> hazards = const [],
    WeatherSignal? weather,
    BroadcastSignal? broadcast,
    DateTime? now,
  }) {
    final next =
        _evaluate(hazards, weather, broadcast, now ?? DateTime.now());
    _source = next.source;
    _sourceTime = next.time;
    if (next.level != _level) {
      _level = next.level;
      notifyListeners();
    }
  }

  /// Back to [ThreatLevel.peace]. For app-reset / forced-calm flows.
  void reset() {
    _source = null;
    _sourceTime = null;
    if (_level != ThreatLevel.peace) {
      _level = ThreatLevel.peace;
      notifyListeners();
    }
  }
}

/// App-wide singleton. Feed adapters (Round 2) call [update] on it;
/// UI listens. Initialize nothing — initial state is peace by design,
/// matching the offline-first thesis: never claim danger without data.
final ThreatStateService threatStateService = ThreatStateService();
