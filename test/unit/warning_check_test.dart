import 'dart:convert';
import 'dart:io';

import 'package:shongjog/features/planner/our_plan.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/local_notification_service.dart';
import 'package:shongjog/features/places/place.dart';
import 'package:shongjog/features/places/places_store.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';
import 'package:shongjog/features/warnings/warning_check.dart';

/// The one bulletin in the recorded list that is recent on this day.
const _id = 'aef312a2-f7dc-4e1a-86dd-7a7f9de5e22f';
final _now = DateTime.utc(2026, 12, 12, 13);
const _dhaka = Place(id: 'd', name: '', lat: 23.772, lon: 90.354);

/// BMD's server, with the bulletin raised to [severity].
http.Client _bmd({String severity = 'Moderate', int status = 200}) =>
    MockClient((r) async {
      final name = r.url.pathSegments.last.replaceAll('.xml', '');
      final body = File('test/fixtures/bmd/$name.xml')
          .readAsStringSync()
          .replaceAll('>Moderate<', '>$severity<');
      return http.Response.bytes(utf8.encode(body), status);
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const tts = MethodChannel('flutter_tts');

  final shown = <(int, String, String)>[];
  final spoken = <String>[];

  setUp(() async {
    shown.clear();
    spoken.clear();
    SharedPreferences.setMockInitialValues({'pref_locale': 'bn'});
    await PlacesStore.save(const [_dhaka]);
    localNotificationService.debugSinkOverride =
        (id, title, body) async => shown.add((id, title, body));
    messenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'speak') {
        // The plugin wraps the text in a map on Android only.
        final sent = call.arguments;
        spoken.add('${sent is Map ? sent['text'] : sent}');
      }
      return call.method == 'isLanguageAvailable' ? true : 1;
    });
  });
  tearDown(() {
    localNotificationService.debugSinkOverride = null;
    messenger.setMockMethodCallHandler(tts, null);
  });

  Future<bool> background(http.Client c, {DateTime? at}) =>
      runWarningCheck(background: true, client: c, at: at ?? _now);

  test('tells once, in the background and in the app together', () async {
    expect(await background(_bmd()), isTrue);
    expect(shown, hasLength(1));
    expect(shown.single.$2, contains('ভারী'));
    expect(shown.single.$1,
        LocalNotificationService.warningNotificationId(_id));

    await background(_bmd());
    await runWarningCheck(at: _now);
    expect(shown, hasLength(1));
    expect(spoken, isEmpty);
  });

  test('checks that run at the same moment tell once', () async {
    await Future.wait([for (var i = 0; i < 4; i++) background(_bmd())]);
    expect(shown, hasLength(1));
  });

  test('a lock left by a killed check does not block the next', () async {
    final lock = File('${Directory.systemTemp.path}/shongjog_warning_check')
      ..createSync();
    addTearDown(() {
      if (lock.existsSync()) lock.deleteSync();
    });
    // Held by a live check: the open app steps aside.
    expect(await runWarningCheck(at: _now), isFalse);
    lock.setLastModifiedSync(
        DateTime.now().subtract(const Duration(minutes: 2)));
    expect(await background(_bmd()), isTrue);
    expect(shown, hasLength(1));
  });

  test('danger is read aloud, unless switched off', () async {
    await background(_bmd(severity: 'Extreme'));
    expect(spoken.single, contains('ভারী'));

    SharedPreferences.setMockInitialValues({speakDangerKey: false});
    await PlacesStore.save(const [_dhaka]);
    await background(_bmd(severity: 'Extreme'));
    expect(shown, hasLength(2));
    expect(spoken, hasLength(1));
  });

  test('a broken voice does not stop the notification', () async {
    messenger.setMockMethodCallHandler(
        tts, (_) async => throw PlatformException(code: 'no voice'));
    expect(await background(_bmd(severity: 'Extreme')), isTrue);
    expect(shown, hasLength(1));
  });

  test('no answer says nothing and calls nothing over', () async {
    await background(_bmd(severity: 'Extreme'));
    shown.clear();
    // Two days later the warning has ended by its own clock.
    final later = _now.add(const Duration(days: 2));
    expect(await background(_bmd(status: 503), at: later), isFalse);
    expect(await runWarningCheck(at: later), isTrue);
    expect(shown, isEmpty);

    expect(await background(_bmd(severity: 'Extreme'), at: later), isTrue);
    expect(shown, hasLength(1));
  });

  test('leaves the answer for the app and the status for the widget',
      () async {
    final prefs = await SharedPreferences.getInstance();
    expect(await runWarningCheck(at: _now), isFalse);
    expect(prefs.getString('widget_level'), 'unknown');
    expect(prefs.getInt('widget_checked_ms'), 0);

    await background(_bmd());
    await prefs.reload();
    expect(prefs.getString('feed_bmd'), contains(_id));
    expect(prefs.getInt('feed_bmd_at'), _now.millisecondsSinceEpoch);
    expect(prefs.getString('widget_level'), 'prepare');
    expect(prefs.getString('widget_title'), contains('ভারী'));
    expect(prefs.getInt('widget_until_ms'),
        DateTime.utc(2026, 12, 14, 12).millisecondsSinceEpoch);
    expect(prefs.getInt('widget_checked_ms'), _now.millisecondsSinceEpoch);
  });

  group('What Android is asked to show', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];
    var enabled = true;
    var active = <int>[];

    setUp(() {
      calls.clear();
      enabled = true;
      active = [];
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' => true,
          'areNotificationsEnabled' => enabled,
          'getActiveNotifications' => [
              for (final id in active) {'id': id},
            ],
          'getNotificationAppLaunchDetails' => {
              'notificationLaunchedApp': true,
              'notificationResponse': {
                'notificationResponseType': 0,
                'payload': 'w1',
              },
            },
          _ => null,
        };
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<bool> show(LocalNotificationService service,
            {WarningLoudness loudness = WarningLoudness.danger,
            bool quiet = false}) =>
        service.showWarning(
          id: 2, loudness: loudness, channelName: 'Danger',
          channelDescription: 'd', title: 't', body: 'b', warningId: 'w2',
          replaces: const [1], quiet: quiet,
        );
    Map<dynamic, dynamic>? sent() =>
        calls.where((c) => c.method == 'show').firstOrNull?.arguments as Map?;

    test('danger uses the alarm sound, strong and full screen', () async {
      expect(await show(LocalNotificationService()), isTrue);
      final n = sent()!;
      final d = n['platformSpecifics'] as Map;
      expect(n['payload'], 'w2');
      expect(d['sound'], 'content://settings/system/alarm_alert');
      expect(d['importance'], Importance.max.value);
      expect(d['fullScreenIntent'], isTrue);
      expect(d['category'], 'alarm');
      expect(d['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
      final made = calls
          .firstWhere((c) => c.method == 'createNotificationChannel')
          .arguments as Map;
      expect(made['name'], 'Danger');
      expect(made['sound'], d['sound']);
      // The one it takes over from is gone.
      expect(calls.last.method, 'cancel');
    });

    test('the other channels do not', () async {
      await show(LocalNotificationService(), loudness: WarningLoudness.prepare);
      final d = sent()!['platformSpecifics'] as Map;
      expect(d['sound'], isNull);
      expect(d['importance'], Importance.high.value);
      expect(d['fullScreenIntent'], isFalse);
    });

    test('with notifications off it reports failure, so it is tried again',
        () async {
      enabled = false;
      expect(await show(LocalNotificationService()), isFalse);
      expect(sent(), isNull);
    });

    test('a quiet update only touches a notification still on screen',
        () async {
      final service = LocalNotificationService();
      expect(await show(service, quiet: true), isTrue);
      expect(sent(), isNull);
      active = [1];
      await show(service, quiet: true);
      final d = sent()!['platformSpecifics'] as Map;
      expect(d['silent'], isTrue);
      expect(d['fullScreenIntent'], isFalse);
    });

    test('a tap that starts the app names its warning', () async {
      final service = LocalNotificationService();
      await service.initialize();
      expect(service.tappedWarningId.value, 'w1');

      // Android reports the tap that restored a closed app a second time.
      service.tappedWarningId.value = null;
      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        'dexterous.com/flutter/local_notifications',
        codec.encodeMethodCall(const MethodCall(
            'didReceiveNotificationResponse',
            {'notificationId': 1, 'payload': 'w1', 'notificationResponseType': 0})),
        (_) {},
      );
      expect(service.tappedWarningId.value, isNull);
    });
  });

  test('a warning keeps its notification number on every run', () {
    expect(LocalNotificationService.warningNotificationId('a'),
        0xe40c292c & 0x7fffffff);
  });

  group('with the wrong date on the phone', () {
    http.Client dated(DateTime server) => MockClient((r) async {
          final file = await _bmd().get(r.url);
          return http.Response.bytes(file.bodyBytes, 200,
              headers: {'date': HttpDate.format(server)});
        });

    test('nothing is called "no warning"', () async {
      final prefs = await SharedPreferences.getInstance();
      final ahead = _now.add(const Duration(days: 30));
      expect(await background(dated(_now), at: ahead), isFalse);
      await prefs.reload();
      expect(prefs.getString('widget_level'), isNot('none'));
      expect(shown, isEmpty);
    });

    test('a clock a few minutes off is fine', () async {
      expect(
          await background(
              dated(_now.subtract(const Duration(minutes: 20)))),
          isTrue);
      expect(shown, hasLength(1));
    });
  });

  test('a closed app does not take away a warning for where the phone was',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await PlacesStore.save(
        const [Place(id: 'far', name: '', lat: 10, lon: 80)]);
    await prefs.setString('feed_bmd', '[]');
    await background(_bmd());
    await runWarningCheck(
        at: _now,
        here: const Place(
            id: Place.hereId, name: '', lat: 23.772, lon: 90.354));
    await prefs.reload();
    expect(prefs.getString('widget_level'), 'prepare');
    await background(_bmd());
    await prefs.reload();
    expect(prefs.getString('widget_level'), 'prepare');
    // Until it has ended.
    await background(_bmd(), at: _now.add(const Duration(days: 3)));
    await prefs.reload();
    expect(prefs.getString('widget_level'), 'none');
  });

  test('says once that something in the bag has to be checked, by day only',
      () async {
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await PlanStore.make(4, {'water', 'medicine'});
    await PlanStore.update(
        (p) => p.checking('medicine', _now.subtract(const Duration(days: 1))));
    await remindPlan(prefs, DateTime(2026, 12, 12, 23));
    expect(shown, isEmpty);
    final day = DateTime(2026, 12, 13, 10);
    await remindPlan(prefs, day);
    await remindPlan(prefs, day);
    expect(shown.single.$3, contains('১'));
    await PlanStore.update((p) => p.checking('water', _now));
    await remindPlan(prefs, day.add(const Duration(days: 1)));
    expect(shown, hasLength(2));
  });
}
