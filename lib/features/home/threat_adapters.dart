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

import '../../core/admin_broadcast_service.dart';
import '../../core/bangla_numerals.dart';
import '../../core/threat_state_service.dart';
import '../../l10n/app_localizations.dart';
import '../alerts/alert_controller.dart';
import '../hazards/eonet_service.dart';
import '../hazards/gdacs_service.dart';
import '../hazards/usgs_earthquake_service.dart';
import '../warnings/warning_check.dart';
import '../places/place.dart';
import '../places/places_store.dart';
import '../shelter/nearest_shelter.dart';
import '../shelter/shelter_model.dart';
import '../shelter/shelter_repository.dart';
import '../warnings/cap_alert.dart';
import '../weather/weather_service.dart';
import 'home_data.dart';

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

/// Official warnings to signals. The outline already says who is warned, so
/// there is no distance to weigh: inside is 0 km. A danger for one of [places]
/// is a crisis; anything quieter keeps the app at watch, and the cyclone
/// season rule may raise it. Without a place nobody can say who is warned, so
/// the most it can do is watch.
List<HazardSignal> bmdSignals(
  List<CapAlert> alerts,
  List<Place> places, {
  bool outdoors = false,
  DateTime? now,
}) =>
    [
      for (final a in liveWarnings(alerts, now ?? DateTime.now()))
        if (a.loudness(outdoors: outdoors) != WarningLoudness.info)
          if (places.isEmpty || a.affectsAny(places))
            HazardSignal(
              source: HazardSource.bmd,
              type: a.event == WarningEvent.cyclone && places.isNotEmpty
                  ? HazardType.cyclone
                  : HazardType.other,
              severity: places.isNotEmpty &&
                      a.loudness(outdoors: outdoors) == WarningLoudness.danger
                  ? SignalSeverity.high
                  : SignalSeverity.moderate,
              distanceKm: 0,
              eventTime: a.sent,
              isActive: true,
            ),
    ];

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

  /// Start from an answer kept on disk, with its real age.
  void seed(T? value, DateTime? at) {
    if (value == null || at == null) return;
    if (_at case final mine? when !at.isAfter(mine)) return;
    _value = value;
    _at = at;
  }

  void clear() {
    _value = null;
    _at = null;
  }
}

// Hazards: two 6-hourly cyclone bulletins. Weather goes stale much faster.
const _hazardMaxAge = Duration(hours: 12);
// Warnings end by their own expiry, not by the age of the answer.
final _bmd = _LastGood<List<CapAlert>>(const Duration(days: 4));
final _eonet = _LastGood<List<EonetEvent>>(_hazardMaxAge);
final _quakes = _LastGood<List<EarthquakeEvent>>(_hazardMaxAge);
final _gdacs = _LastGood<List<GdacsAlert>>(_hazardMaxAge);
final _weather = _LastGood<WeatherSnapshot>(const Duration(hours: 2));

bool _seeded = false;

/// Pick up what the last run knew, so a restart without internet during a
/// cyclone does not start from "all normal".
Future<void> _seedFromDisk() async {
  if (_gdacs._at != null || _weather._at != null) return;
  await homeData.restore();
  _bmd.seed(homeData.bmd.value, homeData.bmd.at);
  _eonet.seed(homeData.eonet.value, homeData.eonet.at);
  _quakes.seed(homeData.quakes.value, homeData.quakes.at);
  _gdacs.seed(homeData.gdacs.value, homeData.gdacs.at);
  _weather.seed(homeData.weather.value, homeData.weather.at);
  _seeded = [_bmd, _eonet, _quakes, _gdacs, _weather].any((f) => f._at != null);
}

@visibleForTesting
void debugClearFeeds() {
  _seeded = false;
  for (final feed in [_bmd, _eonet, _quakes, _gdacs, _weather]) {
    feed.clear();
  }
}

/// Push one pass of feed answers into the evaluator. Null means that feed
/// failed; its last good answer is used instead. Raw answers are kept rather
/// than signals, so distance and "still active" are worked out fresh.
@visibleForTesting
void applyFeeds({
  List<CapAlert>? bmd,
  List<Place> places = const [],
  bool outdoors = false,
  List<EonetEvent>? eonet,
  List<EarthquakeEvent>? quakes,
  List<GdacsAlert>? gdacs,
  WeatherSnapshot? weather,
  double? userLat,
  double? userLon,
  DateTime? now,
}) {
  // Nothing answered => we learned nothing; the last level stands. Answers
  // kept from before a restart do count, once.
  // So does a kept official warning: it says itself when it ends.
  if (!_seeded &&
      _bmd._value == null &&
      bmd == null &&
      eonet == null &&
      quakes == null &&
      gdacs == null &&
      weather == null) {
    return;
  }
  _seeded = false;
  final at = now ?? DateTime.now();
  final currentWeather = _weather.next(weather, at);

  threatStateService.update(
    hazards: [
      ...bmdSignals(_bmd.next(bmd, at) ?? const [], places,
          outdoors: outdoors, now: at),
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

  // Must be in memory before the level can rise, or a warning that was
  // already shown before a restart would sound again.
  await AlertController.restore();
  await _seedFromDisk();
  await homeData.rereadWarnings();
  _bmd.seed(homeData.bmd.value, homeData.bmd.at);
  final saved = await PlacesStore.load();
  final outdoors = await PlacesStore.worksOutdoors();
  if (!isOnline) {
    applyFeeds(places: [...saved, ?_here], outdoors: outdoors);
    runWarningCheck(here: _here).ignore();
    return;
  }

  await homeData.refresh();
  // The same warnings as notifications, for whoever is not looking at Home.
  runWarningCheck(here: _here).ignore();
  final pos = homeData.position;

  // Nearest-shelter line first, so the crisis surface that may appear on the
  // update below finds the distance already resolved.
  final ranked = pos == null
      ? const <RankedShelter>[]
      : nearestShelters(lat: pos.lat, lon: pos.lon, all: shelters, k: 1);
  nearestShelterKm.value = ranked.isEmpty ? null : ranked.first.km;

  T? answer<T>(Feed<T> feed) => feed.failed ? null : feed.value;
  applyFeeds(
    bmd: answer(homeData.bmd),
    places: [...saved, ?_here],
    outdoors: outdoors,
    eonet: answer(homeData.eonet),
    quakes: answer(homeData.quakes),
    gdacs: answer(homeData.gdacs),
    weather: answer(homeData.weather),
    userLat: pos?.lat,
    userLon: pos?.lon,
  );
}

/// Wherever this phone is now, watched like a saved place.
Place? get _here => switch (homeData.position) {
      null => null,
      final p => Place(id: Place.hereId, name: '', lat: p.lat, lon: p.lon),
    };

/// Shelter distance formatted the way every shelter surface formats
/// it (Bangla numerals in bn, one decimal, the km unit token), ready
/// for the `{distance}` placeholder of `crisisNearestShelter`.
String formatShelterDistance(AppLocalizations l10n, double km) =>
    '${digitsForLocale(km.toStringAsFixed(1), l10n.localeName)} ${l10n.shelterKm}';
