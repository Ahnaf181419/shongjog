import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/places/place.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';
import 'package:shongjog/features/warnings/warning_delivery.dart';
import 'package:shongjog/l10n/app_localizations.dart';

CapAlert _fixture(String id) => CapAlert.tryParseXml(
    File('test/fixtures/bmd/$id.xml').readAsStringSync())!;

const _home = Place(id: 'home', name: '', lat: 22, lon: 90, district: 'Bhola');
const _village =
    Place(id: 'village', name: '', lat: 25, lon: 89, district: 'Rangpur');
final _now = DateTime.utc(2026, 11, 20, 6);

CapAlert _w(
  String id, {
  WarningLoudness level = WarningLoudness.danger,
  WarningEvent event = WarningEvent.cyclone,
  List<String> areas = const ['Bhola'],
  List<String> replaces = const [],
  bool cancel = false,
  int? signal,
  int hours = 24,
}) =>
    CapAlert(
      id: id,
      sent: _now,
      effective: _now,
      expires: _now.add(Duration(hours: hours)),
      event: event,
      severity: switch (level) {
        WarningLoudness.danger => CapSeverity.extreme,
        WarningLoudness.prepare => CapSeverity.severe,
        WarningLoudness.info => CapSeverity.minor,
      },
      signal: signal,
      areas: [for (final a in areas) CapArea(a, const [])],
      bn: CapText(headline: 'bn $id', description: '', instruction: ''),
      en: CapText(headline: 'en $id', description: '', instruction: ''),
      isCancel: cancel,
      replaces: replaces,
    );

/// One phone over time. Each check goes through storage, as after a restart.
class _Phone {
  _Phone({this.places = const [_home]});

  List<Place> places;
  bool outdoors = false;
  String? stored;

  List<String> check(List<CapAlert> all,
      {int afterHours = 0, bool fresh = true}) {
    final (notices, next) = decide(
      all: all,
      places: places,
      outdoors: outdoors,
      record: DeliveryRecord.decode(stored),
      now: _now.add(Duration(hours: afterHours)),
      fresh: fresh,
    );
    stored = next.encode();
    return [
      for (final n in notices)
        switch (n) {
          WarningNotice() =>
            '${n.quiet ? 'quiet ' : ''}${n.level.name} ${n.alert.id}'
                '${n.noPlace ? ' (no place)' : ''}',
          AllClearNotice() => 'over ${n.ended.keys.join('+')}'
              '${n.othersInForce ? ' (others)' : ''}',
          WeeklyNotice() => 'weekly ${n.count}',
        },
    ];
  }
}

const _prepare = WarningLoudness.prepare;
const _info = WarningLoudness.info;

void main() {
  group('A warning', () {
    test('for a watched place is announced once, across restarts', () {
      final phone = _Phone();
      expect(phone.check([_w('a')]), ['danger a']);
      expect(phone.check([_w('a')]), isEmpty);
      expect(phone.check([_w('a')], afterHours: 5), isEmpty);
    });

    test('for somewhere else is not announced', () {
      expect(_Phone(places: [_village]).check([_w('a')]), isEmpty);
    });

    test('that expired, was cancelled or was overtaken is not announced', () {
      expect(_Phone().check([_w('a')], afterHours: 24), isEmpty);
      expect(
          _Phone().check([_w('a'), _w('b', cancel: true, replaces: ['a'])]),
          isEmpty);
      expect(
          _Phone().check([_w('a'), _w('b', level: _prepare, replaces: ['a'])]),
          ['prepare b']);
    });

    test('is louder in lightning mode, and turning it on tells once more', () {
      final storm = _w('a', level: _prepare, event: WarningEvent.thunderstorm);
      final phone = _Phone();
      expect(phone.check([storm]), ['prepare a']);
      phone.outdoors = true;
      expect(phone.check([storm]), ['danger a']);
      phone.outdoors = false;
      expect(phone.check([storm]), isEmpty);
      phone.outdoors = true;
      expect(phone.check([storm]), isEmpty);
    });

    test('is announced again if the record cannot be read', () {
      final phone = _Phone()..check([_w('a')]);
      phone.stored = '{broken';
      expect(phone.check([_w('a')]), ['danger a']);
    });
  });

  group('An update', () {
    test('that says nothing worse only changes the words', () {
      final phone = _Phone()..check([_w('a')]);
      final b = _w('b', replaces: ['a'], hours: 48);
      expect(phone.check([_w('a'), b]), ['quiet danger b']);
      expect(phone.check([_w('a'), b]), isEmpty);
      final c = _w('c', level: _prepare, replaces: ['b'], hours: 48);
      expect(phone.check([_w('a'), b, c]), ['quiet prepare c']);
      // Worse again than what was last said.
      expect(phone.check([_w('d', replaces: ['c'])]), ['danger d']);
    });

    test('that is louder is announced', () {
      final phone = _Phone()..check([_w('a', level: _prepare)]);
      expect(phone.check([_w('a', level: _prepare), _w('b', replaces: ['a'])]),
          ['danger b']);
    });

    test('from signal 5 to signal 10 sounds again, down to 6 does not', () {
      final five = _w('a', signal: 5);
      final ten = _w('b', signal: 10, replaces: ['a']);
      final six = _w('c', signal: 6, replaces: ['b']);
      final phone = _Phone()..check([five]);
      expect(phone.check([five, ten]), ['danger b']);
      expect(phone.check([five, ten, six]), ['quiet danger c']);
    });

    test('that comes after the old one ran out is announced', () {
      final phone = _Phone()..check([_w('a')]);
      final longer = _w('b', hours: 72, replaces: ['a']);
      expect(phone.check([_w('a'), longer], afterHours: 26), ['danger b']);
    });

    test('that reaches another place is announced', () {
      final phone = _Phone(places: [_home, _village])..check([_w('a')]);
      final b = _w('b', areas: ['Bhola', 'Rangpur'], replaces: ['a']);
      expect(phone.check([_w('a'), b]), ['danger b']);
    });

    test('is known through an update this phone missed', () {
      final phone = _Phone()..check([_w('a')]);
      expect(
          phone.check([
            _w('a'),
            _w('b', replaces: ['a']),
            _w('c', replaces: ['b']),
          ]),
          ['quiet danger c']);
    });
  });

  group('All clear', () {
    test('once when a warning is cancelled', () {
      for (final level in [_prepare, WarningLoudness.danger]) {
        final a = _w('a', level: level);
        final phone = _Phone()..check([a]);
        final cancel = _w('x', cancel: true, replaces: ['a']);
        expect(phone.check([a, cancel]), ['over a']);
        expect(phone.check([a, cancel]), isEmpty);
      }
    });

    test('when an update makes it minor or leaves the place out', () {
      for (final b in [
        _w('b', level: _info, replaces: ['a']),
        _w('b', areas: ['Rangpur'], replaces: ['a']),
      ]) {
        final phone = _Phone()..check([_w('a', level: _prepare)]);
        expect(phone.check([_w('a', level: _prepare), b]), ['over a']);
      }
    });

    test('at its normal end only for danger', () {
      final danger = _Phone()..check([_w('a')]);
      expect(danger.check([_w('a')], afterHours: 24), ['over a']);
      expect(danger.check([_w('a')], afterHours: 25), isEmpty);
      final mild = _Phone()..check([_w('a', level: _prepare)]);
      expect(mild.check([_w('a', level: _prepare)], afterHours: 24), isEmpty);
    });

    test('says so when another warning is still in force', () {
      final rain = _w('rain', level: _prepare, hours: 72);
      final phone = _Phone()..check([_w('a'), rain]);
      expect(phone.check([_w('a'), rain], afterHours: 24), ['over a (others)']);
    });

    test('never from an old copy of the list', () {
      final phone = _Phone()..check([_w('a')]);
      expect(phone.check([_w('a')], afterHours: 24, fresh: false), isEmpty);
      expect(phone.check([_w('a')], afterHours: 24), ['over a']);
    });

    test('not when the warning just vanished from the list', () {
      final phone = _Phone()..check([_w('a')]);
      expect(phone.check([]), isEmpty);
      expect(phone.check([_w('a')]), isEmpty);
      expect(phone.check([], afterHours: 24), ['over a']);
    });

    test('not while only the position of the phone is unknown', () {
      const here = Place(id: Place.hereId, name: '', lat: 22, lon: 90,
          district: 'Bhola');
      final phone = _Phone(places: const [_village, here])..check([_w('a')]);
      // The closed-app check knows the saved places only.
      phone.places = const [_village];
      expect(phone.check([_w('a')]), isEmpty);
      phone.places = const [_village, here];
      expect(phone.check([_w('a')]), isEmpty);
      phone.places = const [_village];
      expect(phone.check([_w('a'), _w('x', cancel: true, replaces: ['a'])]),
          ['over a']);
    });

    test('says the danger may go on when only the time ran out', () {
      final (notices, _) = decide(
        all: [_w('a')], places: const [_home], outdoors: false,
        record: DeliveryRecord(announced: {
          'a': Announced(
              level: WarningLoudness.danger, places: const {'home'},
              expires: _now.add(const Duration(hours: 24)), en: 'en a'),
        }),
        now: _now.add(const Duration(hours: 24)),
      );
      final en = lookupAppLocalizations(const Locale('en'));
      expect(compose(notices.single, en).body,
          contains('has not said that the danger is over'));
    });

    test('not when the places could not be read this time', () {
      final phone = _Phone()..check([_w('a')]);
      phone.places = const [];
      final b = _w('b', level: _prepare, replaces: ['a']);
      expect(phone.check([_w('a'), b]), isEmpty);
    });

    test('not for a warning nobody was told about', () {
      expect(
          _Phone().check([_w('a'), _w('x', cancel: true, replaces: ['a'])]),
          isEmpty);
    });
  });

  group('Minor warnings', () {
    test('are counted into one summary a week', () {
      final phone = _Phone();
      expect(phone.check([_w('a', level: _info)]), isEmpty);
      expect(phone.check([_w('a', level: _info)]), isEmpty);
      final b = _w('b', level: _info, hours: 24 * 9);
      // An update of a counted one is not another one.
      final c = _w('c', level: _info, replaces: ['b'], hours: 24 * 9);
      expect(phone.check([b], afterHours: 48), isEmpty);
      expect(phone.check([b, c], afterHours: 49), isEmpty);
      expect(phone.check([c], afterHours: 24 * 7), ['weekly 2']);
      expect(phone.check([c], afterHours: 24 * 7 + 1), isEmpty);
      expect(phone.check([], afterHours: 24 * 15), isEmpty);
    });
  });

  group('With no place known', () {
    test('only danger is announced, as a normal notification, once', () {
      final phone = _Phone(places: const []);
      final all = [_w('a'), _w('b', level: _prepare), _w('c', level: _info)];
      expect(phone.check(all), ['prepare a (no place)']);
      expect(phone.check(all), isEmpty);
    });

    test('adding a place inside the area raises the real alarm', () {
      final phone = _Phone(places: const [])..check([_w('a')]);
      phone.places = const [_home];
      expect(phone.check([_w('a')]), ['danger a']);
    });
  });

  test('a notification the phone refused is tried again', () {
    final before = DeliveryRecord.decode(null);
    final (notices, next) = decide(
        all: [_w('a')], places: const [_home], outdoors: false,
        record: before, now: _now);
    expect(next.announced, contains('a'));
    expect(withoutFailed(next, before, notices).announced, isEmpty);

    final (ending, after) = decide(
        all: [_w('a')], places: const [_home], outdoors: false,
        record: next, now: _now.add(const Duration(hours: 24)));
    expect(after.announced, isEmpty);
    expect(withoutFailed(after, next, ending).announced, contains('a'));
  });

  group('Words', () {
    final bn = lookupAppLocalizations(const Locale('bn'));
    final en = lookupAppLocalizations(const Locale('en'));
    final signal3 = _fixture('6b32ae0d-0d31-4283-b237-a76916f15060');

    test('are the sender\'s own, in the reader\'s language', () {
      for (final (l10n, text) in [(bn, signal3.bn!), (en, signal3.en!)]) {
        final w = compose(WarningNotice(signal3, _prepare), l10n);
        expect(w.title, text.headline);
        expect(w.body, startsWith('${text.instruction}\n\n${text.description}'));
        expect(w.body, contains('BMD'));
        expect(w.body, contains(whenText(l10n, signal3.expires)));
        expect(w.speech, '${text.headline}\n${text.instruction}');
      }
    });

    test('fall back to the other language, never to a translation', () {
      final a = CapAlert(
        id: 'a', sent: _now, effective: _now, expires: _now,
        event: WarningEvent.other, severity: CapSeverity.severe,
        areas: const [],
        en: signal3.en,
      );
      expect(compose(WarningNotice(a, _prepare), bn).title,
          signal3.en!.headline);
    });

    test('of a very long warning still end with the source and the time', () {
      final a = CapAlert(
        id: 'a', sent: _now, effective: _now, expires: _now,
        event: WarningEvent.other, severity: CapSeverity.severe,
        areas: const [],
        bn: CapText(headline: 'h', description: 'শব্দ ' * 3000, instruction: 'i'),
      );
      final body = compose(WarningNotice(a, _prepare), bn).body;
      expect(body.length, lessThanOrEqualTo(maxBody));
      expect(body, endsWith(bn.warnNotifySource(whenText(bn, _now))));
    });

    test('say above the title who warns and until when', () {
      expect(compose(WarningNotice(_w('a'), _prepare), en).note,
          allOf(contains('BMD'), contains(whenText(en, _w('a').expires))));
    });

    test('name the area when nobody knows where the person is', () {
      final body =
          compose(WarningNotice(signal3, _prepare, noPlace: true), en).body;
      expect(body, startsWith('We do not know where you are.'));
      expect(body, contains('Warned area: Chittagong'));
      expect(body, contains(signal3.en!.instruction));
    });

    test('times and numbers use the reader\'s digits', () {
      String at(AppLocalizations l, int hour) =>
          whenText(l, DateTime(2026, 9, 23, hour, 5));
      expect(at(bn, 18), '২৩/৯, সন্ধ্যা ৬:০৫');
      expect(at(en, 18), '23/9, 6:05 pm');
      expect(at(bn, 0), '২৩/৯, রাত ১২:০৫');
      expect(at(en, 0), '23/9, 12:05 am');
      expect(at(en, 12), '23/9, 12:05 pm');
      expect(compose(const WeeklyNotice(12), bn).body, contains('১২টি'));
    });

    test('an all clear names what ended', () {
      final (notices, _) = decide(
        all: [_w('a'), _w('x', cancel: true, replaces: ['a'])],
        places: const [_home], outdoors: false,
        record: DeliveryRecord(announced: {
          'a': Announced(
              level: _prepare, places: const {'home'}, expires: _now,
              bn: 'bn a', en: 'en a'),
        }),
        now: _now,
      );
      final w = compose(notices.single, bn);
      expect(w.title, bn.warnNotifyOverTitle('cancelled'));
      expect(w.body, contains('bn a'));
    });
  });

  group('Home screen widget', () {
    WidgetStatus status(List<CapAlert>? all,
            {List<Place> places = const [_home], int afterHours = 0}) =>
        widgetStatus(
          all: all, places: places, outdoors: false, locale: 'bn',
          now: _now.add(Duration(hours: afterHours)),
        );

    test('shows the loudest warning for this person', () {
      final s = status([_w('r', level: _prepare), _w('a')]);
      expect((s.level, s.title), ('danger', 'bn a'));
      expect(s.until, _now.add(const Duration(hours: 24)));
      expect(status([_w('a')], afterHours: 24).level, 'none');
      expect(status([_w('a')], places: const [_village]).level, 'none');
    });

    test('never says "none" when it does not know', () {
      expect(status(null).level, 'unknown');
      expect(status([], places: const []).level, 'noplace');
      expect(status([_w('a')], places: const []).level, 'prepare');
    });
  });
}
