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
import '../hazards/eonet_service.dart';
import '../hazards/gdacs_service.dart';
import '../hazards/usgs_earthquake_service.dart';
import '../shelter/nearest_shelter.dart';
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

/// GDACS alerts to signals. GDACS alerts are one-shot (no open/closed
/// lifetime), so [HazardSignal.isActive] stays null and the evaluator's
/// 24 h staleness gate owns expiry via [GdacsAlert.pubDate].
List<HazardSignal> gdacsSignals(
  List<GdacsAlert> alerts, {
  double? userLat,
  double? userLon,
}) =>
    [
      for (final a in alerts)
        HazardSignal(
          source: HazardSource.gdacs,
          type: _gdacsType(a.eventType),
          severity: _gdacsSeverity(a.severity),
          distanceKm: _distanceKm(userLat, userLon, a.latitude, a.longitude),
          eventTime: a.pubDate,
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
      precipitationMmPerHour: snapshot.precipitationMm,
      windKph: snapshot.windKph,
      weatherCode: snapshot.weatherCode,
    );

/// Latest coordinator broadcast to [BroadcastSignal]. [AdminMessage]
/// carries only free text today — no emergency/crisis flag exists — so
/// a present broadcast maps to an all-clear-shaped signal (both flags
/// false: contributes nothing to the level). The shape is wired now so
/// a future flag lands in exactly one place.
BroadcastSignal? broadcastSignal(AdminMessage? latest) => latest == null
    ? null
    : const BroadcastSignal(isEmergency: false, isCrisis: false);

// ════════════════════════════════════════════════════════════════
//  Orchestrator (the one entry point Home calls)
// ════════════════════════════════════════════════════════════════

/// Nearest cyclone shelter from the user, in km — null when it cannot
/// be computed (no GPS fix, no shelters). Set by [updateThreatState];
/// the warning banner and crisis mode render the distance line only
/// while it is non-null, so the line omits itself rather than lie.
final ValueNotifier<double?> nearestShelterKm = ValueNotifier<double?>(null);

/// One fetch pass over every cockpit input (three hazard feeds +
/// weather + broadcast), then a full re-evaluate on
/// [threatStateService.update].
///
/// Offline, or online with every hazard feed failed, leaves the last
/// level standing: "we don't know" must never read as "all clear",
/// and the initial peace level already encodes "no data yet".
Future<void> updateThreatState({required bool isOnline}) async {
  if (!isOnline) return;

  // GPS via the marine card's helper pattern (low accuracy, 5 s cap,
  // silent null on denial) — one fix shared by hazard distance and the
  // nearest-shelter line. No separate location flow.
  final pos = await _tryPosition();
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
  final eonet = results[0] as List<EonetEvent>?;
  final quakes = results[1] as List<EarthquakeEvent>?;
  final gdacs = results[2] as List<GdacsAlert>?;
  final weather = results[3] as WeatherSnapshot?;

  // Nearest-shelter line first (a local asset read), so the crisis
  // surface that may appear on the update below finds the distance
  // already resolved instead of flashing a missing line.
  if (pos == null) {
    nearestShelterKm.value = null;
  } else {
    try {
      final shelters = await ShelterRepository().loadAll();
      final ranked = nearestShelters(
        lat: pos.latitude,
        lon: pos.longitude,
        all: shelters,
        k: 1,
      );
      nearestShelterKm.value = ranked.isEmpty ? null : ranked.first.km;
    } catch (e) {
      debugPrint('[ThreatAdapters] shelter distance failed: $e');
      nearestShelterKm.value = null;
    }
  }

  // Every hazard feed failed => we learned nothing new; keep the last
  // level rather than re-evaluating on an empty signal set.
  if (eonet == null && quakes == null && gdacs == null) return;

  threatStateService.update(
    hazards: [
      ...eonetSignals(eonet ?? const [],
          userLat: pos?.latitude, userLon: pos?.longitude),
      ...usgsSignals(quakes ?? const [],
          userLat: pos?.latitude, userLon: pos?.longitude),
      ...gdacsSignals(gdacs ?? const [],
          userLat: pos?.latitude, userLon: pos?.longitude),
    ],
    weather: weather == null ? null : weatherSignal(weather),
    broadcast: broadcastSignal(
      adminBroadcastService.messages.isEmpty
          ? null
          : adminBroadcastService.messages.first,
    ),
  );
}

/// GPS fix — the same permission-gated, low-accuracy, capped pattern
/// the marine card uses. Returns null (never throws) on any failure.
Future<Position?> _tryPosition() async {
  try {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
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
