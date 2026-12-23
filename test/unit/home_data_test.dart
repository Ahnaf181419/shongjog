import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/home/home_data.dart';
import 'package:shongjog/features/home/threat_adapters.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';

import '../fixtures/bmd_alert.dart';

String _weather(double wind) => jsonEncode({
      'current': {
        'time': '2026-05-26T12:00',
        'temperature_2m': 28,
        'wind_speed_10m': wind,
        'weather_code': 3,
      },
      'daily': {
        'time': ['2026-05-26'],
        'temperature_2m_max': [31],
        'temperature_2m_min': [25],
        'weather_code': [3],
        'precipitation_probability_max': [60],
      },
    });

Future<void> _restartWith(Map<String, Object> disk) async {
  SharedPreferences.setMockInitialValues(disk);
  homeData.debugReset();
  debugClearFeeds();
  threatStateService.reset();
}

int _ago(Duration d) => DateTime.now().subtract(d).millisecondsSinceEpoch;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('answers survive a restart, with their real age', () async {
    await _restartWith({
      'feed_weather': _weather(10),
      'feed_weather_at': _ago(const Duration(hours: 5)),
      'feed_located': true,
      'feed_coast': 'Bhola',
    });
    await homeData.restore();
    expect(homeData.weather.value!.tempC, 28);
    expect(homeData.located, isTrue);
    expect(homeData.coast!.name, 'Bhola');
    expect(DateTime.now().difference(homeData.updatedAt!).inHours, 5);
  });

  test('an answer past its age, or from the future, is not shown', () async {
    for (final at in [
      _ago(const Duration(hours: 25)),
      _ago(const Duration(hours: -2)),
    ]) {
      await _restartWith({'feed_weather': _weather(10), 'feed_weather_at': at});
      await homeData.restore();
      expect(homeData.weather.value, isNull);
      expect(homeData.updatedAt, isNull);
    }
  });

  test('restarting offline in a storm keeps the warning', () async {
    await _restartWith({
      'feed_weather': _weather(70),
      'feed_weather_at': _ago(const Duration(minutes: 30)),
    });
    await updateThreatState(isOnline: false);
    expect(threatStateService.level, ThreatLevel.warning);
  });

  test('yesterday\'s storm does not raise a warning today', () async {
    await _restartWith({
      'feed_weather': _weather(70),
      'feed_weather_at': _ago(const Duration(hours: 20)),
    });
    await updateThreatState(isOnline: false);
    expect(threatStateService.level, ThreatLevel.peace);
  });

  test('the sea forecast is for the nearest coast, and only near one', () {
    expect(nearestCoast((lat: 22.36, lon: 91.8))!.name, 'Chattogram');
    expect(nearestCoast((lat: 25.74, lon: 89.25)), isNull); // Rangpur
  });

  test('what the closed-app check found reaches the open app', () async {
    await _restartWith({
      'feed_bmd': '[]',
      'feed_bmd_at': _ago(const Duration(hours: 2)),
    });
    await homeData.restore();
    expect(homeData.bmd.value, isEmpty);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('feed_bmd', CapAlert.encodeAll([bmdAlert(akvanRain)]));
    await prefs.setInt('feed_bmd_at', _ago(const Duration(minutes: 1)));
    await homeData.rereadWarnings();
    expect(homeData.bmd.value!.single.id, akvanRain);
  });
}
