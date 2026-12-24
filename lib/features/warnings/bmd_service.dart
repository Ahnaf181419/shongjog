import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../../core/http_body.dart';
import 'cap_alert.dart';

/// Warnings of the Bangladesh Meteorological Department, the official source.
///
/// A list (RSS) that links to one CAP file per warning. The feed declares
/// itself public domain.
/// The warnings in one answer from BMD.
class BmdAnswer extends UnmodifiableListView<CapAlert> {
  BmdAnswer(super.source, {this.complete = true});

  /// False when a listed message could not be loaded or read. The warnings
  /// here are real, but nobody may conclude that there are no others.
  final bool complete;
}

abstract final class BmdService {
  /// Overridden only by a test build that replays recorded warnings.
  static const _feed = String.fromEnvironment('BMD_FEED_URL',
      defaultValue: 'https://cap.bmd.gov.bd/api/cap/rss.xml');

  /// Older messages than this have expired: BMD's warnings run for a day or
  /// two, and at most four after being sent.
  static const _lookBack = Duration(days: 5);

  /// Every recent warning as compact JSON for [parse], or null without any
  /// usable answer: "we could not ask" must not read as "no warnings".
  ///
  /// One lost file must not hide the others, so what did load is returned and
  /// the rest is marked missing, see [BmdAnswer.complete]. A message never
  /// changes once sent, so those in [known] are not downloaded again, and each
  /// try on a bad connection gets further than the last.
  ///
  /// With the phone's clock wrong, warnings in force look expired or not yet
  /// sent. So that is marked as incomplete too.
  static Future<String?> fetch(
      {http.Client? client,
      DateTime? now,
      List<CapAlert> known = const []}) async {
    final c = client ?? http.Client();
    try {
      final phone = now ?? DateTime.now();
      DateTime? server;
      final list = await fetchBody(Uri.parse(_feed),
          client: c, onHeaders: (h) => server = _serverTime(h));
      if (list == null) return null;
      final wrongClock =
          server != null && phone.difference(server!).abs() > _clockSlack;
      final links = recentLinks(list, wrongClock ? server! : phone);
      if (links == null) return null;
      final have = {for (final a in known) a.id: a};
      final missing = <Uri>[];
      final alerts = await Future.wait(links.map((link) async {
        final kept = have[link.pathSegments.last.replaceAll('.xml', '')];
        if (kept != null) return kept;
        final file = await fetchBody(link, client: c);
        final alert = file == null ? null : CapAlert.tryParseXml(file);
        if (alert == null && !(file != null && CapAlert.notForPublic(file))) {
          missing.add(link);
        }
        return alert;
      }));
      final loaded = alerts.nonNulls.toList();
      if (loaded.isEmpty && missing.isNotEmpty) return null;
      return CapAlert.encodeAll(loaded,
          missing: [...missing, if (wrongClock) Uri.parse(_feed)]);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Wide enough for a clock set by hand and a slow cache.
  static const _clockSlack = Duration(hours: 2);

  static DateTime? _serverTime(Map<String, String> headers) => _date(
      headers['date'], Duration(seconds: int.tryParse(headers['age'] ?? '') ?? 0));

  /// Links to the warnings sent in the last days. Null if [rss] is not a feed.
  static List<Uri>? recentLinks(String rss, DateTime now) {
    try {
      final feed = XmlDocument.parse(rss).rootElement;
      if (feed.localName != 'rss') return null;
      final home = Uri.parse(_feed);
      return [
        for (final item in feed.findAllElements('item'))
          if (Uri.tryParse(item.getElement('link')?.innerText.trim() ?? '')
              case final link?)
            // Only files from the feed's own server, and asked for as safely
            // as the feed itself.
            if (link.host == home.host &&
                (link.isScheme('https') || link.isScheme('http')))
              if (_recent(item.getElement('pubDate')?.innerText, now))
                link.replace(scheme: home.scheme),
      ];
    } catch (_) {
      return null;
    }
  }

  static BmdAnswer? parse(String body) {
    try {
      final all = (jsonDecode(body) as List).cast<Map<String, dynamic>>();
      return BmdAnswer(
        [
          for (final j in all)
            if (!j.containsKey('missing')) CapAlert.fromJson(j),
        ],
        complete: !all.any((j) => j.containsKey('missing')),
      );
    } catch (_) {
      return null;
    }
  }

  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };

  /// "Thu, 10 Dec 2026 08:00:00 GMT", in GMT as HTTP and this feed write it.
  static DateTime? _date(String? date, [Duration add = Duration.zero]) {
    final m = RegExp(r'(\d{1,2}) ([A-Za-z]{3})[a-z]* (\d{4})(?: (\d\d):(\d\d))?')
        .firstMatch(date ?? '');
    final month = _months[m?[2]?.toLowerCase()];
    if (m == null || month == null) return null;
    return DateTime.utc(int.parse(m[3]!), month, int.parse(m[1]!),
            int.parse(m[4] ?? '0'), int.parse(m[5] ?? '0'))
        .add(add);
  }

  /// Undated counts as recent.
  static bool _recent(String? date, DateTime now) {
    final sent = _date(date);
    return sent == null ||
        now.difference(sent) < _lookBack + const Duration(days: 1);
  }
}
