import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/environment/marine_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('MarineService', () {
    test('an unusable answer is null', () {
      expect(MarineService.parse('<html>busy</html>'), isNull);
    });

    test('a day without a height is left out, not shown as a calm sea', () {
      final snap = MarineSnapshot.fromOpenMeteo(const {
        'time': ['2026-07-24', '2026-07-25'],
        'wave_height_max': [null, 3.2],
      });
      expect(snap.days.single.waveHeightMaxM, 3.2);
    });
  });

  group('MarineSnapshot.fromOpenMeteo', () {
    const payload = {
      'time': ['2026-07-24', '2026-07-25', '2026-07-26'],
      'wave_height_max': [1.5, 3.2, 5.0],
      'wave_direction_dominant': [180.0, 135.0, 90.0],
      'wind_wave_height_max': [1.0, 2.0, 4.0],
    };

    test('parses up to 3 days', () {
      final snap = MarineSnapshot.fromOpenMeteo(payload);
      expect(snap.days.length, 3);
    });

    test('truncates to 3 days if the API returns more', () {
      final snap = MarineSnapshot.fromOpenMeteo({
        ...payload,
        'time': ['2026-07-24', '2026-07-25', '2026-07-26', '2026-07-27'],
        'wave_height_max': [1.5, 3.2, 5.0, 6.0],
        'wave_direction_dominant': [180, 135, 90, 45],
        'wind_wave_height_max': [1, 2, 4, 5],
      });
      expect(snap.days.length, 3);
    });

    test('today() returns the first day', () {
      final snap = MarineSnapshot.fromOpenMeteo(payload);
      expect(snap.today, isNotNull);
      expect(snap.today!.waveHeightMaxM, 1.5);
    });

    test('missing direction defaults to 0, missing height drops the day', () {
      final snap = MarineSnapshot.fromOpenMeteo({
        'time': ['2026-07-24', '2026-07-25'],
        'wave_height_max': [1.0],
      });
      // 0 m would read as "calm": the one thing we do not know.
      expect(snap.days.single.waveHeightMaxM, 1.0);
      expect(snap.days.single.waveDirectionDeg, 0);
    });
  });

  group('MarineDay.severity (wave-height thresholds)', () {
    MarineDay day(double h) => MarineDay(
          date: DateTime(2026),
          waveHeightMaxM: h,
          waveDirectionDeg: 0,
          windWaveHeightMaxM: 0,
        );

    test('< 1.2 m is calm', () {
      expect(day(0).severity, WaveSeverity.calm);
      expect(day(1.1).severity, WaveSeverity.calm);
    });

    test('1.2–2.5 m is moderate', () {
      expect(day(1.2).severity, WaveSeverity.moderate);
      expect(day(2.5).severity, WaveSeverity.moderate);
    });

    test('2.6–4.0 m is rough', () {
      expect(day(2.6).severity, WaveSeverity.rough);
      expect(day(4.0).severity, WaveSeverity.rough);
    });

    test('> 4.0 m is very rough', () {
      expect(day(4.1).severity, WaveSeverity.veryRough);
      expect(day(10).severity, WaveSeverity.veryRough);
    });
  });

}
