import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/http_body.dart';
import '../../core/quick_location.dart';
import '../environment/air_quality_service.dart';
import '../environment/marine_service.dart';
import '../hazards/eonet_service.dart';
import '../hazards/gdacs_service.dart';
import '../hazards/usgs_earthquake_service.dart';
import '../shelter/nearest_shelter.dart';
import '../warnings/bmd_service.dart';
import '../warnings/cap_alert.dart';
import '../weather/weather_service.dart';

/// One public feed: its last good answer and when that answer arrived.
class Feed<T> {
  Feed(this.key, this.parse, this.maxAge);

  final String key;
  final T? Function(String body) parse;

  /// Older answers are not shown at all.
  final Duration maxAge;

  T? _value;
  DateTime? _at;

  /// Whether the latest request got no usable answer.
  bool failed = false;

  T? get value => fresh(maxAge);
  DateTime? get at => _at;

  /// The answer if it is no older than [age]. A time in the future means the
  /// phone's clock was changed, so its age is unknown and it is not used.
  T? fresh(Duration age, {DateTime? now}) {
    final at = _at;
    if (at == null) return null;
    final old = (now ?? DateTime.now()).difference(at);
    return old > age || old < const Duration(minutes: -5) ? null : _value;
  }

  /// Take a new answer. Null or unusable keeps the previous one.
  Future<bool> _accept(String? body, SharedPreferences? prefs) async {
    final parsed = body == null ? null : parse(body);
    failed = parsed == null;
    if (parsed == null) return false;
    _value = parsed;
    _at = DateTime.now();
    // The GDACS fallback feed is far too big for a preferences file.
    // Warnings are kept whatever their size: the closed-app check reads them.
    if (prefs != null && (key == 'bmd' || body!.length < 200000)) {
      await prefs.setString('feed_$key', body!);
      await prefs.setInt('feed_${key}_at', _at!.millisecondsSinceEpoch);
    }
    return true;
  }

  void _restore(SharedPreferences prefs) {
    final body = prefs.getString('feed_$key');
    final at = prefs.getInt('feed_${key}_at');
    if (body == null || at == null) return;
    final kept = DateTime.fromMillisecondsSinceEpoch(at);
    if (_at case final mine? when !kept.isAfter(mine)) return;
    final parsed = parse(body);
    if (parsed == null) return;
    _value = parsed;
    _at = kept;
  }
}

/// Everything Home knows about the outside world.
///
/// Home's cards and the threat level all read from here. They used to fetch
/// for themselves: four location fixes and up to seven requests per launch,
/// 1.4 MB of it the same GDACS feed downloaded twice.
class HomeData extends ChangeNotifier {
  static const _hazardAge = Duration(hours: 12);

  /// Official warnings. Each carries its own expiry, so this age only covers
  /// a phone that has been offline for days.
  final bmd = Feed<List<CapAlert>>(
      'bmd', BmdService.parse, const Duration(days: 4));
  final eonet =
      Feed<List<EonetEvent>>('eonet', EonetService.parse, _hazardAge);
  final quakes = Feed<List<EarthquakeEvent>>(
      'usgs', UsgsEarthquakeService.parse, _hazardAge);
  final gdacs =
      Feed<List<GdacsAlert>>('gdacs', GdacsService.parse, _hazardAge);
  final weather = Feed<WeatherSnapshot>(
      'weather', WeatherService.parse, const Duration(hours: 24));
  final air = Feed<AirQualitySnapshot>(
      'air', AirQualityService.parse, const Duration(hours: 6));
  final marine = Feed<MarineSnapshot>(
      'marine', MarineService.parse, const Duration(hours: 24));

  late final List<Feed<Object>> _all = [
    bmd, eonet, quakes, gdacs, weather, air, marine,
  ];

  /// Where this phone is, or null. Never written to disk.
  ({double lat, double lon})? get position => _position;
  ({double lat, double lon})? _position;

  /// Whether [weather] and [air] are about where this phone is, rather than
  /// Dhaka. Kept with the answers, so it stays true after a restart.
  bool get located => _located;
  bool _located = false;

  /// The stretch of coast [marine] is about. Null inland.
  CoastalPoint? get coast => _coastPoint;
  CoastalPoint? _coastPoint;

  /// Age of the oldest answer on screen: a fresh weather report must not make
  /// an old hazard list look fresh.
  DateTime? get updatedAt {
    final times = [
      for (final f in _all)
        if (f.value != null && (f != marine || coast != null)) f.at!,
    ];
    return times.isEmpty
        ? null
        : times.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  bool get loading => _running != null;
  Future<void>? _running;
  Future<void>? _restored;

  /// Null when the store cannot be opened; the feeds still work without it.
  static Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('[HomeData] no store: $e');
      return null;
    }
  }

  /// Load the answers kept from last time. Runs once.
  Future<void> restore() => _restored ??= () async {
        final prefs = await _prefs();
        if (prefs == null) return;
        for (final feed in _all) {
          feed._restore(prefs);
        }
        _located = prefs.getBool('feed_located') ?? false;
        final name = prefs.getString('feed_coast');
        _coastPoint = _coast.where((p) => p.name == name).firstOrNull;
        notifyListeners();
      }();

  /// Pick up what the closed-app check has learned since: it runs apart from
  /// the open app and can only leave its answer on disk.
  Future<void> rereadWarnings() async {
    await restore();
    final prefs = await _prefs();
    if (prefs == null) return;
    try {
      await prefs.reload();
    } catch (e) {
      debugPrint('[HomeData] reload: $e');
    }
    final before = bmd.at;
    bmd._restore(prefs);
    if (bmd.at != before) notifyListeners();
  }

  /// Fetch every feed once. A call during a refresh joins it.
  Future<void> refresh() => _running ??= _refresh().whenComplete(() {
        _running = null;
        notifyListeners();
      });

  Future<void> _refresh() async {
    await restore();
    notifyListeners();
    // Never opens a dialog: people meet the location question where there is
    // a reason beside it (onboarding, the weather card, the shelter map).
    _position = await quickLocation(ask: false, precise: false) ?? _position;
    final prefs = await _prefs();

    // Dhaka until we know better; the Today card says so.
    final here = _position;
    final lat = here?.lat ?? 23.81;
    final lon = here?.lon ?? 90.41;
    final coast = here == null ? null : nearestCoast(here);

    Future<bool> load(Feed<Object> feed, Future<String?> body) async {
      final ok = await feed._accept(await body, prefs);
      notifyListeners();
      return ok;
    }

    Future<void> loadWeather() async {
      if (!await load(
          weather, fetchBody(WeatherService.uri(lat: lat, lon: lon)))) {
        return;
      }
      _located = here != null;
      await prefs?.setBool('feed_located', _located);
    }

    Future<void> loadSea() async {
      if (here == null) return; // Unknown is not inland.
      if (coast == null) {
        _coastPoint = null;
        await prefs?.remove('feed_coast');
      } else if (await load(marine,
          fetchBody(MarineService.uri(lat: coast.lat, lon: coast.lon)))) {
        _coastPoint = coast;
        await prefs?.setString('feed_coast', coast.name);
      }
    }

    await Future.wait([
      load(bmd, BmdService.fetch(known: bmd._value ?? const [])),
      load(eonet, fetchBody(EonetService.uri())),
      load(quakes, fetchBody(UsgsEarthquakeService.uri())),
      load(gdacs, GdacsService.fetch()),
      loadWeather(),
      loadSea(),
      load(air, fetchBody(AirQualityService.uri(lat: lat, lon: lon))),
    ]);
  }

  /// Ask for the location permission, because the person tapped for it.
  Future<void> askForLocation() async {
    try {
      final p = await Geolocator.requestPermission();
      if (p == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
    } catch (e) {
      debugPrint('[HomeData] location permission: $e');
    }
    await refresh();
  }

  @visibleForTesting
  void debugReset() {
    for (final feed in _all) {
      feed
        .._value = null
        .._at = null
        ..failed = false;
    }
    _position = null;
    _located = false;
    _coastPoint = null;
    _restored = null;
    _running = null;
  }

  @visibleForTesting
  void debugSet<T>(Feed<T> feed, T value, {DateTime? at}) {
    feed
      .._value = value
      .._at = at ?? DateTime.now();
    notifyListeners();
  }

  @visibleForTesting
  void debugSetPosition(double lat, double lon) {
    _position = (lat: lat, lon: lon);
    _located = true;
    _coastPoint = nearestCoast(_position!);
    notifyListeners();
  }
}

/// App-wide singleton.
final HomeData homeData = HomeData();

/// A stretch of coast with a sea forecast. [name] picks its label.
typedef CoastalPoint = ({String name, double lat, double lon});

const _coast = <CoastalPoint>[
  (name: 'CoxsBazar', lat: 20.45, lon: 92.34),
  (name: 'Chattogram', lat: 22.33, lon: 91.82),
  (name: 'Bhola', lat: 22.17, lon: 90.76),
  (name: 'Patuakhali', lat: 22.35, lon: 90.43),
  (name: 'Sundarbans', lat: 21.95, lon: 89.08),
  (name: 'Teknaf', lat: 21.65, lon: 91.97),
];

/// The closest forecast point within 150 km, or null inland, where a sea
/// forecast means nothing.
CoastalPoint? nearestCoast(({double lat, double lon}) at) {
  double km(CoastalPoint p) => haversineKm(at.lat, at.lon, p.lat, p.lon);
  final nearest = _coast.reduce((a, b) => km(a) <= km(b) ? a : b);
  return km(nearest) <= 150 ? nearest : null;
}
