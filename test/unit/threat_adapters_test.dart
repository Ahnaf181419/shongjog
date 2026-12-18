import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/hazards/eonet_service.dart';
import 'package:shongjog/features/hazards/gdacs_service.dart';
import 'package:shongjog/features/hazards/usgs_earthquake_service.dart';
import 'package:shongjog/features/home/threat_adapters.dart';
import 'package:shongjog/features/weather/weather_service.dart';

void main() {
  // Dhaka, the app's documented fallback reference point.
  const userLat = 23.81;
  const userLon = 90.41;

  group('gdacsSignals', () {
    test('red cyclone alert near the user maps to high severity and the '
        'warning distance bucket', () {
      // ~90 km south of the user: inside "near" (150 km), outside
      // "very near" (50 km) — the bucket that means warning.
      final alert = GdacsAlert(
        title: 'Red alert for Bangladesh',
        latitude: 23.0,
        longitude: 90.5,
        severity: GdacsSeverity.red,
        eventType: 'TC',
      );

      final signals = gdacsSignals([alert], userLat: userLat, userLon: userLon);

      expect(signals, hasLength(1));
      final s = signals.single;
      expect(s.source, HazardSource.gdacs);
      expect(s.type, HazardType.cyclone);
      expect(s.severity, SignalSeverity.high);
      expect(s.distanceKm, inExclusiveRange(80, 100));
      // End-to-end through the real evaluator: high severity at ~90 km
      // must read as warning — never crisis without very-near numbers.
      expect(
        evaluateThreatLevel(
          hazards: signals,
          weather: null,
          broadcast: null,
          now: DateTime.now(),
        ),
        ThreatLevel.warning,
      );
    });

    test('same red alert very near the user escalates to crisis', () {
      // ~8 km from the user: inside "very near".
      final alert = GdacsAlert(
        title: 'Red alert for Bangladesh',
        latitude: 23.75,
        longitude: 90.45,
        severity: GdacsSeverity.red,
        eventType: 'FL',
      );
      final signals = gdacsSignals([alert], userLat: userLat, userLon: userLon);
      expect(
        evaluateThreatLevel(
            hazards: signals, weather: null, broadcast: null),
        ThreatLevel.crisis,
      );
    });

    test('severity ladder: orange high, green low, unknown unknown', () {
      GdacsAlert alert(GdacsSeverity severity) => GdacsAlert(
            title: 't',
            latitude: 23.0,
            longitude: 90.5,
            severity: severity,
            eventType: 'FL',
          );
      final signals = gdacsSignals([
        alert(GdacsSeverity.orange),
        alert(GdacsSeverity.green),
        alert(GdacsSeverity.unknown),
      ], userLat: userLat, userLon: userLon);
      expect(
        signals.map((s) => s.severity),
        containsAll([
          SignalSeverity.high,
          SignalSeverity.low,
          SignalSeverity.unknown,
        ]),
      );
    });

    test('no user position degrades distance to null (never far, never '
        'very-near)', () {
      final alert = GdacsAlert(
        title: 't',
        latitude: 23.0,
        longitude: 90.5,
        severity: GdacsSeverity.red,
        eventType: 'EQ',
      );
      final signals = gdacsSignals([alert]);
      expect(signals.single.distanceKm, isNull);
      // Null distance + high severity maps to the near boundary in the
      // evaluator: warning, not crisis.
      expect(
        evaluateThreatLevel(hazards: signals, weather: null, broadcast: null),
        ThreatLevel.warning,
      );
    });

    test('missing event type falls to other, pubDate carries through', () {
      final when = DateTime.utc(2026, 12, 1, 6, 30);
      final alert = GdacsAlert(
        title: 't',
        latitude: 23.0,
        longitude: 90.5,
        severity: GdacsSeverity.green,
        pubDate: when,
      );
      final signals = gdacsSignals([alert], userLat: userLat, userLon: userLon);
      expect(signals.single.type, HazardType.other);
      expect(signals.single.eventTime, when);
    });
  });

  group('usgsSignals', () {
    EarthquakeEvent quake(double magnitude) => EarthquakeEvent(
          id: 'm$magnitude',
          magnitude: magnitude,
          place: '32 km E of Sylhet, Bangladesh',
          time: DateTime.now(),
          latitude: 24.9,
          longitude: 91.9,
          depthKm: 10,
        );

    test('reuses the hazards card buckets: M6+ high, M5+ moderate, below '
        'low', () {
      final signals = usgsSignals(
        [quake(6.4), quake(5.2), quake(4.1)],
        userLat: userLat,
        userLon: userLon,
      );
      expect(signals.map((s) => s.severity), [
        SignalSeverity.high,
        SignalSeverity.moderate,
        SignalSeverity.low,
      ]);
      expect(
        signals.every((s) => s.type == HazardType.earthquake),
        isTrue,
      );
    });

    test('no user position degrades distance to null', () {
      final signals = usgsSignals([quake(6.4)]);
      expect(signals.single.distanceKm, isNull);
    });
  });

  group('eonetSignals', () {
    test('severe storm maps to cyclone, unknown severity, open = active',
        () {
      final event = EonetEvent(
        id: 'E1',
        title: 'Tropical Cyclone Remal',
        category: EonetCategory.severeStorms,
        latitude: 20.5,
        longitude: 91.0,
      );
      final signals = eonetSignals([event], userLat: userLat, userLon: userLon);
      final s = signals.single;
      expect(s.source, HazardSource.eonet);
      expect(s.type, HazardType.cyclone);
      expect(s.severity, SignalSeverity.unknown);
      expect(s.isActive, isTrue); // closed == null
      // A live low-severity regional signal keeps the cockpit at watch.
      expect(
        evaluateThreatLevel(hazards: signals, weather: null, broadcast: null),
        ThreatLevel.watch,
      );
    });

    test('closed event maps isActive false (ignored by the evaluator)', () {
      final event = EonetEvent(
        id: 'E2',
        title: 'Flooding in Assam, India',
        category: EonetCategory.floods,
        latitude: 26.0,
        longitude: 92.0,
        closed: DateTime.now(),
      );
      final signals = eonetSignals([event]);
      expect(signals.single.isActive, isFalse);
      expect(
        evaluateThreatLevel(hazards: signals, weather: null, broadcast: null),
        ThreatLevel.peace,
      );
    });
  });

  group('weatherSignal', () {
    test('maps the current-condition fields 1:1', () {
      final snapshot = WeatherSnapshot(
        tempC: 28,
        humidityPct: 90,
        precipitationMm: 25,
        weatherCode: 95,
        windKph: 70,
        tempMaxC: 30,
        tempMinC: 24,
        precipProbabilityPct: 80,
        daily: const [],
      );
      final w = weatherSignal(snapshot);
      expect(w.precipitationMmPerHour, 25);
      expect(w.windKph, 70);
      expect(w.weatherCode, 95);
      // End-to-end: cloudburst rain + cyclonic-storm wind = warning.
      expect(
        evaluateThreatLevel(hazards: const [], weather: w, broadcast: null),
        ThreatLevel.warning,
      );
    });

    test('null weather contributes nothing (degrades to peace)', () {
      expect(
        evaluateThreatLevel(hazards: const [], weather: null, broadcast: null),
        ThreatLevel.peace,
      );
    });
  });

  group('broadcastSignal', () {
    test('no broadcast degrades to null', () {
      expect(broadcastSignal(null), isNull);
    });

    test('present broadcast maps to the all-clear shape (no flags yet)', () {
      final msg = AdminMessage(
        id: '1',
        text: 'message',
        timestamp: DateTime.now(),
      );
      final b = broadcastSignal(msg)!;
      expect(b.isEmergency, isFalse);
      expect(b.isCrisis, isFalse);
      // And therefore contributes nothing to the level.
      expect(
        evaluateThreatLevel(hazards: const [], weather: null, broadcast: b),
        ThreatLevel.peace,
      );
    });

    test('a crisis-flagged broadcast forces crisis end-to-end', () {
      expect(
        evaluateThreatLevel(
          hazards: const [],
          weather: null,
          broadcast: const BroadcastSignal(isCrisis: true),
        ),
        ThreatLevel.crisis,
      );
    });
  });
}
