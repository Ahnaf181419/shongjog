import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shongjog/features/hazards/gdacs_service.dart';
import 'package:shongjog/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GdacsService', () {
    String page(int count) => jsonEncode({
          'features': [
            for (var i = 0; i < count; i++)
              {
                'geometry': {'type': 'Point', 'coordinates': [90.4, 21.9]},
                'properties': {
                  'eventtype': 'TC',
                  'eventid': i,
                  'name': 'Tropical Cyclone TEST-$i',
                  'alertlevel': 'Orange',
                  'fromdate': '2026-05-24T00:00:00',
                  'todate': '2026-05-26T00:00:00',
                  'country': 'Bangladesh',
                  'url': {'report': 'https://www.gdacs.org/report.aspx'},
                },
              },
          ],
        });
    const rss = '<?xml version="1.0"?><rss><channel></channel></rss>';

    test('three small searches replace the full feed', () async {
      final asked = <Uri>[];
      final body = await GdacsService.fetch(
        client: MockClient((r) async {
          asked.add(r.url);
          return http.Response(page(asked.length == 1 ? 1 : 0), 200);
        }),
        now: DateTime.utc(2026, 5, 26),
      );
      expect(asked, hasLength(3));
      final alert = GdacsService.parse(body!)!.single;
      expect(alert.title, contains('TEST-0'));
      expect(alert.latitude, 21.9);
      expect(alert.longitude, 90.4);
    });

    // A search that failed, or one cut off at its 100-event limit, could be
    // missing the one cyclone that matters.
    for (final (name, status, count) in [
      ('a failed search', 500, 0),
      ('a full page', 200, 100),
    ]) {
      test('$name falls back to the full feed', () async {
        final body = await GdacsService.fetch(
          client: MockClient((r) async => r.url.path.endsWith('.xml')
              ? http.Response(rss, 200)
              : http.Response(page(count), status)),
          now: DateTime.utc(2026, 5, 26),
        );
        expect(body, rss);
        expect(GdacsService.parse(body!), isEmpty);
      });
    }

    test('an unusable answer is null, never "no alerts"', () {
      expect(GdacsService.parse('<html>busy</html>'), isNull);
      expect(GdacsService.parse('{}'), isNull);
    });
  });

  group('GdacsService.parseRssForTest', () {
    test('parses a cyclone alert inside the Bangladesh box', () {
      const xml = '''
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>GCDDS CYCLONE 01 near Bangladesh coast</title>
      <description>Developing cyclone, winds 120 km/h.</description>
      <link>https://www.gdacs.org/...</link>
      <pubDate>Wed, 24 Jul 2026 12:00:00 GMT</pubDate>
      <georss:point>22.0 91.0</georss:point>
      <gdacs:alertlevel>Orange</gdacs:alertlevel>
    </item>
  </channel>
</rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      final a = alerts.first;
      expect(a.title, 'GCDDS CYCLONE 01 near Bangladesh coast');
      expect(a.latitude, closeTo(22.0, 0.001));
      expect(a.longitude, closeTo(91.0, 0.001));
      expect(a.severity, GdacsSeverity.orange);
      expect(a.pubDate, isNotNull,
          reason: 'RFC-822 pubDate must parse.');
    });

    test('excludes alerts outside the Bangladesh bounding box', () {
      const xml = '''
<rss><channel>
  <item>
    <title>Pacific cyclone</title>
    <georss:point>15.0 140.0</georss:point>
    <gdacs:alertlevel>Red</gdacs:alertlevel>
  </item>
  <item>
    <title>Bangladesh flood</title>
    <georss:point>24.0 90.0</georss:point>
    <gdacs:alertlevel>Green</gdacs:alertlevel>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      expect(alerts.first.title, 'Bangladesh flood');
      expect(alerts.first.severity, GdacsSeverity.green);
    });

    test(
        'excludes an alert whose lat/lon falls inside the loose bounding '
        'box but is actually a neighboring country (e.g. India)', () {
      // Bangladesh is surrounded on three sides by India, so the
      // rectangular bbox alone cannot distinguish e.g. Kolkata (India)
      // from a genuine Bangladesh location — this is the reported bug:
      // "other country" reports appearing in the caution card.
      const xml = '''
<rss><channel>
  <item>
    <title>Green earthquake alert (Magnitude 4.5M) in Assam, India</title>
    <georss:point>22.5 90.5</georss:point>
    <gdacs:alertlevel>Green</gdacs:alertlevel>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts, isEmpty,
          reason: 'Title names India, not Bangladesh — must be excluded '
              'even though the point falls inside the loose bbox.');
    });

    test('a multi-country alert that DOES mention Bangladesh is kept', () {
      const xml = '''
<rss><channel>
  <item>
    <title>Orange Tropical Cyclone alert for Bangladesh, India, Myanmar</title>
    <georss:point>21.5 91.5</georss:point>
    <gdacs:alertlevel>Orange</gdacs:alertlevel>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1,
          reason: 'Bangladesh is named, even alongside other countries — '
              'still relevant and must be kept.');
    });

    test('mentionsBangladesh checks description when title does not mention it',
        () {
      const xml = '''
<rss><channel>
  <item>
    <title>Flood alert</title>
    <description>Heavy rainfall affecting low-lying areas of Bangladesh.</description>
    <georss:point>23.5 90.0</georss:point>
    <gdacs:alertlevel>Orange</gdacs:alertlevel>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
    });

    test('keeps an in-box cross-border cyclone that never names Bangladesh — '
        'a Bay of Bengal storm filed under India still makes landfall here',
        () {
      const xml = '''
<rss><channel>
  <item>
    <title>Orange cyclone alert in India</title>
    <georss:point>21.0 90.5</georss:point>
    <gdacs:alertlevel>Orange</gdacs:alertlevel>
    <gdacs:eventtype>TC</gdacs:eventtype>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      expect(alerts.first.eventType, 'TC');
      expect(alerts.first.isBangladesh, isFalse,
          reason: 'Kept for relevance, but must still be marked foreign so '
              'the UI badges it rather than implying it is domestic.');
    });

    test('still drops an in-box wildfire filed under another country — the '
        'exact noise that made the card show Indian fires as Bangladesh '
        'hazards', () {
      const xml = '''
<rss><channel>
  <item>
    <title>Green wildfire alert in India</title>
    <georss:point>25.8 91.0</georss:point>
    <gdacs:alertlevel>Green</gdacs:alertlevel>
    <gdacs:eventtype>WF</gdacs:eventtype>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts, isEmpty);
    });

    test('a Bangladesh-named alert is domestic regardless of event type', () {
      const xml = '''
<rss><channel>
  <item>
    <title>Green wildfire alert in Bangladesh</title>
    <georss:point>24.0 90.0</georss:point>
    <gdacs:alertlevel>Green</gdacs:alertlevel>
    <gdacs:eventtype>WF</gdacs:eventtype>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      expect(alerts.first.isBangladesh, isTrue);
    });

    test('only cyclones are kept from the wider Bay of Bengal box', () {
      String item(String type, String point) => '''
  <item>
    <title>$type $point</title>
    <georss:point>$point</georss:point>
    <gdacs:eventtype>$type</gdacs:eventtype>
  </item>''';
      final alerts = GdacsService.parseRssForTest([
        '<rss><channel>',
        item('TC', '10.0 86.0'),
        item('FL', '10.0 86.0'),
        item('TC', '10.0 70.0'), // Arabian Sea
        '</channel></rss>',
      ].join());
      expect(alerts!.map((a) => a.title), ['TC 10.0 86.0']);
    });

    test('returns empty list when feed has no items', () {
      const xml = '<rss><channel></channel></rss>';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts, isEmpty);
    });

    test('skips items missing required georss:point', () {
      const xml = '''
<rss><channel>
  <item>
    <title>No location in Bangladesh</title>
    <gdacs:alertlevel>Red</gdacs:alertlevel>
  </item>
  <item>
    <title>With location in Bangladesh</title>
    <georss:point>23.0 90.5</georss:point>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      expect(alerts.first.title, 'With location in Bangladesh');
      expect(alerts.first.severity, GdacsSeverity.unknown,
          reason: 'Missing alertlevel tag → unknown.');
    });

    test('handles CDATA-wrapped title', () {
      const xml = '''
<rss><channel>
  <item>
    <title><![CDATA[Heavy rain alert: 400mm expected in Bangladesh]]></title>
    <georss:point>22.5 91.5</georss:point>
    <gdacs:alertlevel>Red</gdacs:alertlevel>
  </item>
</channel></rss>
''';
      final alerts = GdacsService.parseRssForTest(xml);
      expect(alerts, isNotNull);
      expect(alerts!.length, 1);
      expect(alerts.first.title, 'Heavy rain alert: 400mm expected in Bangladesh');
      expect(alerts.first.severity, GdacsSeverity.red);
    });
  });

  group('GdacsAlert.isActiveAt', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    bool? active(String type, {bool? current, int? hoursAgo}) => GdacsAlert(
          title: 't',
          latitude: 22,
          longitude: 90,
          severity: GdacsSeverity.red,
          eventType: type,
          isCurrent: current,
          toDate:
              hoursAgo == null ? null : now.subtract(Duration(hours: hoursAgo)),
        ).isActiveAt(now);

    test('follows iscurrent, except where it lies', () {
      expect(active('FL', current: false, hoursAgo: 1), isFalse);
      // Real floods stay current with a todate three days old.
      expect(active('FL', current: true, hoursAgo: 80), isTrue);
      expect(active('TC', current: true, hoursAgo: 6), isTrue);
      expect(active('TC', current: true, hoursAgo: 25), isFalse);
      // GDACS keeps a quake "current" for days; a quake is one moment.
      expect(active('EQ', current: true, hoursAgo: 40), isNull);
      expect(active('FL'), isNull);
    });
  });

  group('GdacsSeverity.label', () {
    testWidgets('every severity has a non-empty label', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(builder: (context) {
          ctx = context;
          return const SizedBox();
        }),
      ));
      for (final s in GdacsSeverity.values) {
        expect(s.label(ctx).isNotEmpty, isTrue);
      }
    });
  });
}
