/// Cockpit feed adapters (master plan PHASE 1) — the bridge between
/// the app's real data sources and [threatStateService].
///
/// The pure projections at the top map each feed's events into
/// [HazardSignal]s; [updateThreatState] is the single orchestrator
/// Home calls to run one fetch pass and push the full signal set into
/// the evaluator. Projections never throw and never guess — absent
/// data stays absent so the evaluator's documented degrade rules own
/// every judgement call.
library;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/admin_broadcast_service.dart';
import '../../core/bangla_numerals.dart';
import '../../core/threat_state_service.dart';
import '../../l10n/app_localizations.dart';
import '../alerts/alert_controller.dart';
import '../hazards/eonet_service.dart';
import '../hazards/gdacs_service.dart';
import '../hazards/usgs_earthquake_service.dart';
import '../shelter/nearest_shelter.dart';
import '../shelter/shelter_model.dart';
import '../shelter/shelter_repository.dart';
import '../weather/weather_service.dart';

// ════════════════════════════════════════════════════════════════
//  Pure projections (unit-testable, no I/O)
// ════════════════════════════════════════════════════════════════

/// Distance from the user to an event, null when either coordinate is
/// unknown. Null never means "far" — see [HazardSignal.distanceKm] for
/// how the evaluator reads an unknown distance.
double? _distanceKm(double? userLat, double? userLon, double lat, double lon) {
  if (userLat == null || userLon == null) return null;
  return haversineKm(userLat, userLon, lat, lon);
}

/// GDACS alertlevel to normalised severity, exactly as the contract on
/// [SignalSeverity] documents: red and orange are both "authorities
/// say this is serious" (high), green is informational (low).
SignalSeverity _gdacsSeverity(GdacsSeverity s) => switch (s) {
      GdacsSeverity.red || GdacsSeverity.orange => SignalSeverity.high,
      GdacsSeverity.green => SignalSeverity.low,
      GdacsSeverity.unknown => SignalSeverity.unknown,
    };

/// GDACS `gdacs:eventtype` code to the taxonomy. Null or unknown codes
/// fall to `other` — a live alert of unknown type still keeps the
/// cockpit at watch, it just cannot be season-bumped as a cyclone.
HazardType _gdacsType(String? eventType) => switch (eventType) {
      'TC' => HazardType.cyclone,
      'FL' => HazardType.flood,
      'EQ' => HazardType.earthquake,
      'WF' => HazardType.wildfire,
      'DR' => HazardType.drought,
      _ => HazardType.other,
    };

/// Points along the Bangladesh coast, west to east: Sundarbans, Kuakata,
/// Chattogram, Teknaf.
const _coast = [(21.7, 89.1), (21.8, 90.1), (22.3, 91.8), (20.8, 92.3)];

/// Distance for a cyclone when the phone has no position. GDACS cyclones are
/// kept from the whole Bay, so "unknown" can no longer mean "near": a storm
/// over open sea is measured from the coast. Once it is within 150 km of the
/// coast the distance goes back to null — near, but never very near, because
/// we do not know where in the country this person is.
double? _cycloneKmFromCoast(double lat, double lon) {
  final km = _coast
      .map((p) => haversineKm(p.$1, p.$2, lat, lon))
      .reduce((a, b) => a < b ? a : b);
  return km > 150 ? km : null;
}

/// GDACS alerts to signals. [GdacsAlert.isActiveAt] reads the feed's own
/// lifetime fields; only alerts without them fall back to the evaluator's
/// 24 h staleness gate. The event time is the latest data time when GDACS
/// gives one, because `pubDate` never moves after the first bulletin.
List<HazardSignal> gdacsSignals(
  List<GdacsAlert> alerts, {
  double? userLat,
  double? userLon,
  DateTime? now,
}) =>
    [
      for (final a in alerts)
        HazardSignal(
          source: HazardSource.gdacs,
          type: _gdacsType(a.eventType),
          severity: _gdacsSeverity(a.severity),
          distanceKm:
              _distanceKm(userLat, userLon, a.latitude, a.longitude) ??
                  (a.eventType == 'TC'
                      ? _cycloneKmFromCoast(a.latitude, a.longitude)
                      : null),
          eventTime: a.toDate ?? a.pubDate,
          isActive: a.isActiveAt(now ?? DateTime.now()),
        ),
    ];

/// USGS quakes to signals. Severity reuses the magnitude buckets the
/// hazards card already displays ([EarthquakeEvent.severity]), so the
/// cockpit and the card can never disagree about the same quake.
List<HazardSignal> usgsSignals(
  List<EarthquakeEvent> quakes, {
  double? userLat,
  double? userLon,
}) =>
    [
      for (final q in quakes)
        HazardSignal(
          source: HazardSource.usgs,
          type: HazardType.earthquake,
          severity: switch (q.severity) {
            EarthquakeSeverity.strong => SignalSeverity.high,
            EarthquakeSeverity.moderate => SignalSeverity.moderate,
            EarthquakeSeverity.light => SignalSeverity.low,
          },
          distanceKm: _distanceKm(userLat, userLon, q.latitude, q.longitude),
          eventTime: q.time,
        ),
    ];

/// EONET events to signals. EONET carries no severity, so every event
/// projects as `unknown` — a live regional signal (watch) that severity
/// alone can never escalate. The open/closed lifetime maps straight
/// onto [HazardSignal.isActive]: an open flood stays live past 24 h
/// ("open" means still happening), a closed one is ignored entirely.
List<HazardSignal> eonetSignals(
  List<EonetEvent> events, {
  double? userLat,
  double? userLon,
}) =>
    [
      for (final e in events)
        HazardSignal(
          source: HazardSource.eonet,
          type: _eonetType(e.category),
          severity: SignalSeverity.unknown,
          distanceKm: _distanceKm(userLat, userLon, e.latitude, e.longitude),
          eventTime: e.opened,
          isActive: e.isActive,
        ),
    ];

HazardType _eonetType(EonetCategory c) => switch (c) {
      EonetCategory.severeStorms => HazardType.cyclone,
      EonetCategory.floods => HazardType.flood,
      EonetCategory.earthquakes => HazardType.earthquake,
      EonetCategory.wildfires => HazardType.wildfire,
      EonetCategory.volcanoes => HazardType.volcano,
      EonetCategory.landslides => HazardType.landslide,
      EonetCategory.drought => HazardType.drought,
      _ => HazardType.other,
    };

/// Current conditions to [WeatherSignal] — fields map 1:1. Exists as a
/// named function so the boundary is explicit and testable; a null
/// snapshot is represented by passing a null signal, never by zeroing
/// fields (0 mm rain is a claim; "no data" is not).
WeatherSignal weatherSignal(WeatherSnapshot snapshot) => WeatherSignal(
      precipitationMmPerHour: snapshot.precipitationMmPerHour,
      windKph: snapshot.windKph,
      weatherCode: snapshot.weatherCode,
      observedAt: snapshot.observedAt,
    );

/// Latest coordinator broadcast to [BroadcastSignal].
///
/// **An admin broadcast does not change the threat level today**, however
/// urgent its text is: [AdminMessage] carries only free text, with no
/// emergency flag to read, so both flags are always false here. It does not
/// mean "all clear" either. Broadcasts reach people through the notification
/// tray and the bell on Home. When a real flag is added to the message, this
/// is the one place to read it.
BroadcastSignal? broadcastSignal(AdminMessage? latest) => latest == null
    ? null
    : const BroadcastSignal(isEmergency: false, isCrisis: false);

// ════════════════════════════════════════════════════════════════
//  Orchestrator (the one entry point Home calls)
// ════════════════════════════════════════════════════════════════

/// Nearest verified shelter from the user, in km — null when it cannot
/// be computed (no GPS fix, no shelters). Set by [updateThreatState].
final ValueNotifier<double?> nearestShelterKm = ValueNotifier<double?>(null);

/// Whether this phone has any verified shelter at all. False today: the
/// bundled list is empty until real data exists. See `NearestShelterLine`.
final ValueNotifier<bool> hasShelterList = ValueNotifier<bool>(false);

/// The last good answer of one feed. A failed fetch is not news: the previous
/// answer stands until this same feed succeeds again or [maxAge] runs out.
class _LastGood<T> {
  _LastGood(this.maxAge);

  final Duration maxAge;
  T? _value;
  DateTime? _at;

  T? next(T? fresh, DateTime now) {
    if (fresh != null) {
      _value = fresh;
      _at = now;
    } else if (_at != null && now.difference(_at!) > maxAge) {
      _value = null;
    }
    return _value;
  }

  void clear() => _value = null;
}

// Hazards: two 6-hourly cyclone bulletins. Weather goes stale much faster.
// ponytail: memory only, so a restart while a feed is down starts blind.
// Persist the raw answers if that turns out to matter.
const _hazardMaxAge = Duration(hours: 12);
final _eonet = _LastGood<List<EonetEvent>>(_hazardMaxAge);
final _quakes = _LastGood<List<EarthquakeEvent>>(_hazardMaxAge);
final _gdacs = _LastGood<List<GdacsAlert>>(_hazardMaxAge);
final _weather = _LastGood<WeatherSnapshot>(const Duration(hours: 2));

@visibleForTesting
void debugClearFeeds() {
  for (final feed in [_eonet, _quakes, _gdacs, _weather]) {
    feed.clear();
  }
}

/// Push one pass of feed answers into the evaluator. Null means that feed
/// failed; its last good answer is used instead. Raw answers are kept rather
/// than signals, so distance and "still active" are worked out fresh.
@visibleForTesting
void applyFeeds({
  List<EonetEvent>? eonet,
  List<EarthquakeEvent>? quakes,
  List<GdacsAlert>? gdacs,
  WeatherSnapshot? weather,
  double? userLat,
  double? userLon,
  DateTime? now,
}) {
  // Nothing answered => we learned nothing; the last level stands.
  if (eonet == null && quakes == null && gdacs == null && weather == null) {
    return;
  }
  final at = now ?? DateTime.now();
  final currentWeather = _weather.next(weather, at);

  threatStateService.update(
    hazards: [
      ...eonetSignals(_eonet.next(eonet, at) ?? const [],
          userLat: userLat, userLon: userLon),
      ...usgsSignals(_quakes.next(quakes, at) ?? const [],
          userLat: userLat, userLon: userLon),
      ...gdacsSignals(_gdacs.next(gdacs, at) ?? const [],
          userLat: userLat, userLon: userLon, now: at),
    ],
    weather: currentWeather == null ? null : weatherSignal(currentWeather),
    broadcast: broadcastSignal(
      adminBroadcastService.messages.isEmpty
          ? null
          : adminBroadcastService.messages.first,
    ),
    now: at,
  );
}

/// Last known position, so one failed GPS fix cannot turn a storm 80 km away
/// into a storm at an unknown distance.
Position? _lastPosition;

/// One fetch pass over every cockpit input (three hazard feeds +
/// weather + broadcast), then a full re-evaluate on
/// [threatStateService.update].
///
/// Offline leaves the last level standing: "we don't know" must never read
/// as "all clear", and the initial peace level already encodes "no data yet".
Future<void> updateThreatState({required bool isOnline}) async {
  var shelters = const <Shelter>[];
  try {
    shelters = await ShelterRepository().loadAll();
  } catch (e) {
    debugPrint('[ThreatAdapters] shelter load failed: $e');
  }
  hasShelterList.value = shelters.isNotEmpty;
  if (!isOnline) return;

  // Must be in memory before the level can rise, or a warning that was
  // already shown before a restart would sound again.
  await AlertController.restore();

  // GPS via the marine card's helper pattern (low accuracy, 5 s cap,
  // silent null on denial) — one fix shared by hazard distance and the
  // nearest-shelter line. No separate location flow.
  final pos = _lastPosition = await _tryPosition() ?? _lastPosition;
  // Weather needs coordinates even without a fix — the Dhaka fallback
  // is exactly what the weather card fetches and displays in that
  // case, so the cockpit's level agrees with the weather the user sees.
  final lat = pos?.latitude ?? 23.81;
  final lon = pos?.longitude ?? 90.41;

  final results = await Future.wait([
    EonetService.fetchOpenHazards(isOnline: true),
    UsgsEarthquakeService.fetchRecent(isOnline: true),
    GdacsService.fetchBangladeshAlerts(isOnline: true),
    WeatherService.fetch(lat: lat, lon: lon, isOnline: true),
  ]);

  // Nearest-shelter line first, so the crisis surface that may appear on the
  // update below finds the distance already resolved.
  final ranked = pos == null
      ? const <RankedShelter>[]
      : nearestShelters(
          lat: pos.latitude, lon: pos.longitude, all: shelters, k: 1);
  nearestShelterKm.value = ranked.isEmpty ? null : ranked.first.km;

  applyFeeds(
    eonet: results[0] as List<EonetEvent>?,
    quakes: results[1] as List<EarthquakeEvent>?,
    gdacs: results[2] as List<GdacsAlert>?,
    weather: results[3] as WeatherSnapshot?,
    userLat: pos?.latitude,
    userLon: pos?.longitude,
  );
}

/// The permission dialog may appear once per run. This pass repeats every 15
/// minutes, and nobody should be asked every 15 minutes.
bool _askedForPermission = false;

/// GPS fix — the same permission-gated, low-accuracy, capped pattern
/// the marine card uses. Returns null (never throws) on any failure.
Future<Position?> _tryPosition() async {
  try {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && !_askedForPermission) {
      _askedForPermission = true;
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 5),
      ),
    );
  } catch (_) {
    return null;
  }
}

/// Shelter distance formatted the way every shelter surface formats
/// it (Bangla numerals in bn, one decimal, the km unit token), ready
/// for the `{distance}` placeholder of `crisisNearestShelter`.
String formatShelterDistance(AppLocalizations l10n, double km) =>
    '${digitsForLocale(km.toStringAsFixed(1), l10n.localeName)} ${l10n.shelterKm}';
