import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/threat_state_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A fixed "now" so recency and season tests never depend on the wall
  // clock. 10 April 2026 is inside the pre-monsoon cyclone season.
  final now = DateTime(2026, 4, 10, 12);

  // --- Signal factories: one per feed shape, per the adapter contract
  // in the HazardSignal doc comment.

  HazardSignal gdacs({
    SignalSeverity severity = SignalSeverity.high,
    double? distanceKm,
    DateTime? eventTime,
    bool? isActive,
  }) =>
      HazardSignal(
        source: HazardSource.gdacs,
        type: HazardType.flood,
        severity: severity,
        distanceKm: distanceKm,
        eventTime: eventTime,
        isActive: isActive,
      );

  HazardSignal quake({
    SignalSeverity severity = SignalSeverity.high,
    double? distanceKm,
    DateTime? eventTime,
  }) =>
      HazardSignal(
        source: HazardSource.usgs,
        type: HazardType.earthquake,
        severity: severity,
        distanceKm: distanceKm,
        eventTime: eventTime,
      );

  HazardSignal storm({
    SignalSeverity severity = SignalSeverity.unknown,
    double? distanceKm,
    DateTime? eventTime,
    bool? isActive = true,
  }) =>
      HazardSignal(
        source: HazardSource.eonet,
        type: HazardType.cyclone,
        severity: severity,
        distanceKm: distanceKm,
        eventTime: eventTime,
        isActive: isActive,
      );

  ThreatLevel evaluate({
    List<HazardSignal> hazards = const [],
    WeatherSignal? weather,
    BroadcastSignal? broadcast,
    DateTime? at,
  }) =>
      evaluateThreatLevel(
        hazards: hazards,
        weather: weather,
        broadcast: broadcast,
        now: at ?? now,
      );

  group('evaluateThreatLevel — peace', () {
    test('no signals at all → peace', () {
      expect(evaluate(), ThreatLevel.peace);
    });

    test('null weather and null broadcast degrade to feeds-only, then peace',
        () {
      expect(evaluate(weather: null, broadcast: null), ThreatLevel.peace);
    });

    test('weather with all-null fields contributes nothing (graceful, no throw)',
        () {
      expect(evaluate(weather: const WeatherSignal()), ThreatLevel.peace);
    });
  });

  group('evaluateThreatLevel — hazard rules', () {
    test('high severity + near (≤150 km) + recent (≤24 h) → warning', () {
      expect(
        evaluate(hazards: [
          gdacs(distanceKm: 100, eventTime: now.subtract(const Duration(hours: 2))),
        ]),
        ThreatLevel.warning,
      );
    });

    test('high severity + very near (≤50 km) → crisis', () {
      expect(
        evaluate(hazards: [
          quake(distanceKm: 40, eventTime: now.subtract(const Duration(hours: 2))),
        ]),
        ThreatLevel.crisis,
      );
    });

    test('undated distance counts as near but never very-near', () {
      // No GPS fix: a red GDACS alert in-region is warning, not crisis —
      // "possibly 40 km away" must not trigger the 3-target collapse.
      expect(
        evaluate(hazards: [
          gdacs(eventTime: now.subtract(const Duration(hours: 2))),
        ]),
        ThreatLevel.warning,
      );
    });

    test('undated event (no timestamp) is assumed current, not dropped', () {
      expect(
        evaluate(hazards: [quake(distanceKm: 100)]),
        ThreatLevel.warning,
      );
    });

    test('old one-shot event (>24 h) is ignored → peace', () {
      expect(
        evaluate(hazards: [
          quake(distanceKm: 40, eventTime: now.subtract(const Duration(hours: 30))),
        ]),
        ThreatLevel.peace,
      );
    });

    test('confirmed-over event (isActive false) is ignored even when recent',
        () {
      expect(
        evaluate(hazards: [
          storm(isActive: false, eventTime: now.subtract(const Duration(hours: 1))),
        ]),
        ThreatLevel.peace,
      );
    });

    test('confirmed-ongoing event (isActive true) stays live past 24 h', () {
      // An EONET flood open for 3 days is still flooding.
      expect(
        evaluate(hazards: [
          gdacs(
            severity: SignalSeverity.high,
            distanceKm: 40,
            eventTime: now.subtract(const Duration(hours: 72)),
            isActive: true,
          ),
        ]),
        ThreatLevel.crisis,
      );
    });

    test('moderate severity → watch, never warning on severity alone', () {
      expect(
        evaluate(hazards: [
          quake(
            severity: SignalSeverity.moderate,
            distanceKm: 20,
            eventTime: now.subtract(const Duration(hours: 1)),
          ),
        ]),
        ThreatLevel.watch,
      );
    });

    test('low and unknown severity (EONET-style) → watch', () {
      // An EONET flood (unknown severity, no scoring in that feed).
      // Cyclone signals are avoided here so the season bump stays out
      // of this test — severity alone is what's under test.
      expect(
        evaluate(hazards: [
          gdacs(severity: SignalSeverity.low, eventTime: now),
          HazardSignal(
            source: HazardSource.eonet,
            type: HazardType.flood,
            severity: SignalSeverity.unknown,
            eventTime: now,
          ),
        ]),
        ThreatLevel.watch,
      );
    });

    test('high severity but far (>150 km) → watch, not warning', () {
      expect(
        evaluate(hazards: [
          gdacs(distanceKm: 400, eventTime: now.subtract(const Duration(hours: 1))),
        ]),
        ThreatLevel.watch,
      );
    });

    test('duplicate signals take the max, not the sum (de-dup)', () {
      final s = quake(distanceKm: 40, eventTime: now);
      expect(evaluate(hazards: [s]), evaluate(hazards: [s, s, s]));

      // Two watch-level signals also never stack into a warning.
      final w1 = gdacs(severity: SignalSeverity.low, eventTime: now);
      final w2 = quake(severity: SignalSeverity.moderate, eventTime: now);
      expect(evaluate(hazards: [w1, w2]), ThreatLevel.watch);
    });
  });

  group('evaluateThreatLevel — cyclone distance tiers', () {
    // July: no season bump, so the tiers stand alone.
    ThreatLevel at(double km, [SignalSeverity s = SignalSeverity.high]) =>
        evaluate(
          hazards: [storm(severity: s, distanceKm: km)],
          at: DateTime(2026, 7, 15),
        );

    test('high severity: 100 km crisis, 300 km warning, beyond watch', () {
      expect(at(100), ThreatLevel.crisis);
      expect(at(101), ThreatLevel.warning);
      expect(at(300), ThreatLevel.warning);
      expect(at(301), ThreatLevel.watch);
    });

    test('distance alone never lifts a low-severity storm past watch', () {
      expect(at(20, SignalSeverity.low), ThreatLevel.watch);
    });

    test('in season a storm at 250 km is still a warning, not a crisis', () {
      expect(
        evaluate(hazards: [
          storm(severity: SignalSeverity.high, distanceKm: 250),
        ]),
        ThreatLevel.warning,
      );
    });
  });

  group('evaluateThreatLevel — weather thresholds', () {
    test('rain alone never passes watch: a monsoon shower is not an alarm',
        () {
      expect(
        evaluate(weather: const WeatherSignal(precipitationMmPerHour: 60)),
        ThreatLevel.watch,
      );
    });

    test('rain ≥8 mm/h → watch', () {
      expect(
        evaluate(weather: const WeatherSignal(precipitationMmPerHour: 9)),
        ThreatLevel.watch,
      );
    });

    test('wind ≥62 kph (BMD cyclonic-storm floor) → warning', () {
      expect(
        evaluate(weather: const WeatherSignal(windKph: 70)),
        ThreatLevel.warning,
      );
    });

    test('wind ≥40 kph → watch', () {
      expect(
        evaluate(weather: const WeatherSignal(windKph: 45)),
        ThreatLevel.watch,
      );
    });

    test('WMO thunderstorm code (95) → watch even with no numbers', () {
      expect(
        evaluate(weather: const WeatherSignal(weatherCode: 95)),
        ThreatLevel.watch,
      );
    });

    test('calm weather contributes nothing', () {
      expect(
        evaluate(
          weather: const WeatherSignal(
            precipitationMmPerHour: 1,
            windKph: 10,
            weatherCode: 0,
          ),
        ),
        ThreatLevel.peace,
      );
    });
  });

  group('evaluateThreatLevel — broadcast escalation', () {
    test('emergency flag escalates one level above the feeds', () {
      const b = BroadcastSignal(isEmergency: true);
      expect(evaluate(broadcast: b), ThreatLevel.watch); // peace → watch
      expect(
        evaluate(
          hazards: [gdacs(severity: SignalSeverity.low, eventTime: now)],
          broadcast: b,
        ),
        ThreatLevel.warning, // watch → warning
      );
      expect(
        evaluate(
          hazards: [gdacs(distanceKm: 100, eventTime: now)],
          broadcast: b,
        ),
        ThreatLevel.crisis, // warning → crisis, saturating
      );
    });

    test('emergency escalation saturates at crisis (never beyond)', () {
      expect(
        evaluate(
          hazards: [quake(distanceKm: 40, eventTime: now)],
          broadcast: const BroadcastSignal(isEmergency: true),
        ),
        ThreatLevel.crisis,
      );
    });

    test('crisis-flagged broadcast forces crisis from peace', () {
      expect(
        evaluate(broadcast: const BroadcastSignal(isCrisis: true)),
        ThreatLevel.crisis,
      );
    });
  });

  group('evaluateThreatLevel — cyclone season', () {
    test('in-season (April) + nearby storm signal escalates one level', () {
      // Storm alone (unknown severity) → watch; April bumps it to warning.
      expect(
        evaluate(hazards: [storm(distanceKm: 120)]),
        ThreatLevel.warning,
      );
    });

    test('out of season (July) + same storm → no escalation', () {
      expect(
        evaluate(
          hazards: [storm(distanceKm: 120)],
          at: DateTime(2026, 7, 15),
        ),
        ThreatLevel.watch,
      );
    });

    test('post-monsoon season (Sep–Nov) also escalates', () {
      expect(
        evaluate(hazards: [storm()], at: DateTime(2026, 10, 1)),
        ThreatLevel.warning,
      );
    });

    test('storm far out to sea (400 km) does not trigger the season bump', () {
      expect(
        evaluate(hazards: [storm(distanceKm: 400)]),
        ThreatLevel.watch,
      );
    });

    test('non-cyclone hazard in season → no escalation', () {
      expect(
        evaluate(hazards: [gdacs(severity: SignalSeverity.low, eventTime: now)]),
        ThreatLevel.watch,
      );
    });

    test('season escalation saturates at crisis', () {
      expect(
        evaluate(hazards: [quake(distanceKm: 40, eventTime: now), storm()]),
        ThreatLevel.crisis,
      );
    });
  });

  group('ThreatStateService (singleton behaviour)', () {
    test('update notifies listeners only when the level changes', () {
      final svc = ThreatStateService();
      var calls = 0;
      svc.addListener(() => calls++);

      svc.update(hazards: [gdacs(distanceKm: 100, eventTime: now)], now: now);
      expect(svc.level, ThreatLevel.warning);
      expect(calls, 1);

      // Same inputs, same level — feed re-poll must not re-run the
      // AnimatedSwitcher transition.
      svc.update(hazards: [gdacs(distanceKm: 100, eventTime: now)], now: now);
      expect(calls, 1);

      svc.update(hazards: [quake(distanceKm: 40, eventTime: now)], now: now);
      expect(svc.level, ThreatLevel.crisis);
      expect(calls, 2);
    });

    test('update with no signals falls back to peace', () {
      final svc = ThreatStateService();
      svc.update(hazards: [gdacs(distanceKm: 100, eventTime: now)], now: now);
      expect(svc.level, ThreatLevel.warning);

      svc.update(now: now);
      expect(svc.level, ThreatLevel.peace);
    });

    test('reset returns to peace and notifies exactly once', () {
      final svc = ThreatStateService();
      var calls = 0;
      svc.addListener(() => calls++);

      svc.update(hazards: [quake(distanceKm: 40, eventTime: now)], now: now);
      expect(calls, 1);

      svc.reset();
      expect(svc.level, ThreatLevel.peace);
      expect(calls, 2);

      // Already at peace — a second reset is silent.
      svc.reset();
      expect(calls, 2);
    });

    test('initial state is peace (no data, no alarm)', () {
      expect(ThreatStateService().level, ThreatLevel.peace);
    });
  });
}
