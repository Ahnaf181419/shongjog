import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/home/threat_adapters.dart';
import 'package:shongjog/features/places/place.dart';
import 'package:shongjog/features/places/places_store.dart';
import 'package:shongjog/features/profile/districts_loader.dart';
import 'package:shongjog/features/warnings/bmd_service.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';

/// Real BMD bulletins of September to December 2026, saved as sent.
String _file(String id) => File('test/fixtures/bmd/$id.xml').readAsStringSync();
const _depressionSignal3 = '6b32ae0d-0d31-4283-b237-a76916f15060';
const _akvanRain = '478f3b0c-2fb8-42b8-ad23-e428ea29fa9d';
const _hillRain = '778339bb-aa90-4b4f-aad5-687abf172332';
const _bayOnly = '33f837a8-c1d1-481c-8230-0512abb2824e';
const _moderateRain = 'aef312a2-f7dc-4e1a-86dd-7a7f9de5e22f';

CapAlert _read(String id) => CapAlert.tryParseXml(_file(id))!;

Future<Set<String>> _districtsIn(CapAlert a) async {
  final out = <String>{};
  final en = await loadDistricts('en');
  for (final e in en.entries) {
    for (final d in e.value) {
      final p = await PlacesStore.placeForDistrict(
          districtCanonicalId(en, e.key, d));
      if (a.affects(p!)) out.add(d);
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Reading a real bulletin', () {
    test('keeps the sender\'s own Bangla and English', () {
      final a = _read(_depressionSignal3);
      expect(a.bn!.headline, contains('সতর্ক সংকেত ৩'));
      expect(a.en!.headline, contains('Signal 3'));
      expect(headlineOf(a, 'bn').text, a.bn!.headline);
      expect(wordsOf(a, 'en', (t) => t.instruction).text, contains('come close to the coast'));
      expect(a.event, WarningEvent.cyclone);
      expect(a.severity, CapSeverity.severe);
      expect(a.signal, 3);
      expect(a.expires, DateTime.utc(2026, 9, 23, 12));
      expect(a.replaces, contains('3a49168e-cff5-4db6-b80c-f467f2983fb7'));
    });

    test('a rain warning caused by a cyclone is still about rain', () {
      expect(_read(_akvanRain).event, WarningEvent.rain);
    });

    test('drills, private messages and nonsense are never warnings', () {
      final real = _file(_hillRain);
      for (final fake in [
        real.replaceFirst('>Actual<', '>Exercise<'),
        real.replaceFirst('>Actual<', '>Test<'),
        real.replaceFirst('>Public<', '>Private<'),
        real.substring(0, 900),
        '<html>busy</html>',
        '',
      ]) {
        expect(CapAlert.tryParseXml(fake), isNull);
      }
    });

    test('survives being stored', () {
      for (final id in [_depressionSignal3, _akvanRain, _bayOnly]) {
        final a = _read(id);
        final body = CapAlert.encodeAll([a]);
        expect(CapAlert.encodeAll(BmdService.parse(body)!), body);
      }
    });
  });

  group('Who is warned', () {
    test('a district warning reaches exactly its districts', () async {
      expect(await _districtsIn(_read(_hillRain)), {
        "Cox's Bazar", 'Bandarban', 'Rangamati', 'Khagrachhari', 'Chattogram',
      });
    });

    test('"Rajshahi" drawn as a division reaches the whole division', () async {
      final en = await loadDistricts('en');
      expect(await _districtsIn(_read(_akvanRain)), {
        for (final d in ['Rajshahi', 'Khulna', 'Dhaka', 'Barishal', 'Chattogram'])
          ...en[d]!,
      });
    });

    test('a warning for the open sea reaches no district', () async {
      expect(await _districtsIn(_read(_bayOnly)), isEmpty);
    });

    test('without an outline, old and new spellings match', () {
      const place = Place(
          id: 'x', name: '', lat: 0, lon: 0,
          district: 'Cumilla', division: 'Chattogram');
      expect(place.isNamed('Comilla'), isTrue);
      expect(place.isNamed('Chittagong Division'), isTrue);
      expect(place.isNamed('Sylhet'), isFalse);
      expect(place.isNamed(''), isFalse);
    });
  });

  group('Port signals', () {
    for (final (text, signal) in [
      ('hoist local cautionary signal number three (3)', 3),
      ('distant cautionary signal number one (R) one', 1),
      ('Great danger signal No. 10 for Payra, signal 9 for Mongla', 10),
      ('advised to lower danger signal number seven and hoist local '
          'cautionary signal number three', 3),
      ('advised to lower all signals. Fishing may resume', null),
      ('heavy rainfall over 88 mm', null),
    ]) {
      test('$signal in "$text"', () => expect(signalIn(text), signal));
    }
  });

  group('How loud', () {
    CapAlert w(CapSeverity s, {int? signal, WarningEvent e = WarningEvent.rain}) =>
        CapAlert(
          id: 'a', sent: DateTime(2026), effective: DateTime(2026),
          expires: DateTime(2027), event: e, severity: s, signal: signal,
          areas: const [],
        );

    test('danger is for extreme warnings and danger signals only', () {
      expect(_read(_depressionSignal3).loudness(), WarningLoudness.prepare);
      expect(_read(_akvanRain).loudness(), WarningLoudness.prepare);
      expect(_read(_bayOnly).loudness(), WarningLoudness.info);
      expect(w(CapSeverity.extreme).loudness(), WarningLoudness.danger);
      expect(w(CapSeverity.severe, signal: 7).loudness(), WarningLoudness.danger);
      expect(w(CapSeverity.unknown).loudness(), WarningLoudness.prepare);
    });

    test('lightning mode makes thunderstorms loud, not rain', () {
      final storm = w(CapSeverity.moderate, e: WarningEvent.thunderstorm);
      expect(storm.loudness(), WarningLoudness.prepare);
      expect(storm.loudness(outdoors: true), WarningLoudness.danger);
      expect(w(CapSeverity.severe).loudness(outdoors: true),
          WarningLoudness.prepare);
    });
  });

  group('What is still in force', () {
    final old = _read(_hillRain);

    test('an expired warning is gone', () {
      expect(liveWarnings([old], DateTime.utc(2026, 9, 30)), hasLength(1));
      expect(liveWarnings([old], DateTime.utc(2026, 10, 1, 12)), isEmpty);
    });

    test('an update or a cancellation takes its place', () {
      for (final type in ['Update', 'Cancel']) {
        final next = CapAlert.tryParseXml(_file(_hillRain)
            .replaceFirst('>Alert<', '>$type<')
            .replaceFirst('778339bb-aa90', '99999999-aa90')
            .replaceFirst('<cap:scope>',
                '<cap:references>swc@bmd.gov.bd,$_hillRain,2026-09-29T15:23:00+00:00</cap:references><cap:scope>'))!;
        final live = liveWarnings([old, next], DateTime.utc(2026, 9, 30));
        expect(live, type == 'Update' ? [next] : isEmpty);
      }
    });
  });

  group('Fetching', () {
    http.Client serving({Set<String> broken = const {}, int status = 200}) =>
        MockClient((r) async {
          final name = r.url.pathSegments.last.replaceAll('.xml', '');
          if (broken.contains(name)) return http.Response('no', 503);
          // Bytes without a charset, as the real server sends them.
          return http.Response.bytes(utf8.encode(_file(name)), status);
        });

    test('reads the list and then each recent warning, in Bangla', () async {
      final body = await BmdService.fetch(
          client: serving(), now: DateTime.utc(2026, 12, 12));
      final a = BmdService.parse(body!)!.single;
      expect(a.id, _moderateRain);
      expect(a.bn!.headline, contains('ভারী'));
      expect(body.length, lessThan(200000));
    });

    test('a file that will not load means "unknown", not "no warnings"',
        () async {
      expect(
          await BmdService.fetch(
              client: serving(broken: {_moderateRain}),
              now: DateTime.utc(2026, 12, 12)),
          isNull);
      expect(BmdService.recentLinks('<html/>', DateTime(2026)), isNull);
      expect(BmdService.parse('nonsense'), isNull);
    });

    test('one lost file does not hide the others, and only it is asked again',
        () async {
      // Both bulletins recent, the second one lost at first.
      const lost = '778339bb-aa90-4b4f-aad5-687abf172332';
      final asked = <String>[];
      http.Client feed({required bool up}) => MockClient((r) async {
            final name = r.url.pathSegments.last.replaceAll('.xml', '');
            asked.add(name);
            if (name == lost && !up) return http.Response('no', 503);
            return http.Response.bytes(
                utf8.encode(name == 'rss'
                    ? '<rss><channel>${[
                        for (final id in [_moderateRain, lost])
                          '<item><link>http://cap.bmd.gov.bd/api/cap/$id.xml'
                              '</link><pubDate>Thu, 10 Dec 2026 08:00:00 +0000'
                              '</pubDate></item>',
                      ].join()}</channel></rss>'
                    : _file(name)),
                200);
          });
      final now = DateTime.utc(2026, 12, 12);
      final first =
          BmdService.parse((await BmdService.fetch(client: feed(up: false), now: now))!)!;
      expect(first.single.id, _moderateRain);
      expect(first.complete, isFalse);

      asked.clear();
      final then = BmdService.parse((await BmdService.fetch(
          client: feed(up: true), now: now, known: first))!)!;
      expect(asked, ['rss', lost]);
      expect(then, hasLength(2));
      expect(then.complete, isTrue);
    });

    test('a page that is no warning counts as missing, a drill does not', () {
      expect(CapAlert.notForPublic('<html>Sorry</html>'), isFalse);
      expect(CapAlert.notForPublic(_file(_moderateRain)), isFalse);
      expect(
          CapAlert.notForPublic(
              _file(_moderateRain).replaceFirst('>Actual<', '>Exercise<')),
          isTrue);
    });

    test('a damaged outline does not lose the warning', () {
      for (final bad in ['', '22.1, 90.2 22.3, 90.4 22.5, 90.1 22.1, 90.2']) {
        final a = CapAlert.tryParseXml(_file(_moderateRain).replaceFirst(
            RegExp(r'<cap:polygon>[^<]*'), '<cap:polygon>$bad'));
        expect(a, isNotNull);
      }
    });

    test('links to any other server are ignored', () {
      final rss = _file('rss').replaceAll(
          'https://cap.bmd.gov.bd/api/cap/aef', 'https://example.com/aef');
      expect(BmdService.recentLinks(rss, DateTime.utc(2026, 12, 12)), isEmpty);
    });
  });

  group('Threat level', () {
    setUp(() {
      debugClearFeeds();
      threatStateService.reset();
    });
    final now = DateTime.utc(2026, 9, 30);
    const cox = Place(id: 'c', name: '', lat: 21.801, lon: 91.986);
    const dhaka = Place(id: 'd', name: '', lat: 23.772, lon: 90.354);
    ThreatLevel level(CapAlert a, List<Place> places) {
      applyFeeds(bmd: [a], places: places, now: now);
      return threatStateService.level;
    }

    CapAlert danger() => CapAlert.tryParseXml(
        _file(_hillRain).replaceAll('>Severe<', '>Extreme<'))!;

    test('danger where I am is a crisis, elsewhere it is not mine', () {
      expect(level(danger(), [cox]), ThreatLevel.crisis);
      expect(threatStateService.source, 'BMD');
      debugClearFeeds();
      expect(level(danger(), [dhaka]), ThreatLevel.peace);
    });

    test('with no place known it is only something to watch', () {
      expect(level(danger(), const []), ThreatLevel.watch);
    });

    test('a warning ends by its own clock, even offline', () {
      expect(level(danger(), [cox]), ThreatLevel.crisis);
      applyFeeds(places: [cox], now: DateTime.utc(2026, 10, 1, 13));
      expect(threatStateService.level, ThreatLevel.peace);
    });
  });
}
