import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../../core/http_body.dart';
import 'cap_alert.dart';

/// Warnings of the Bangladesh Meteorological Department, the official source.
///
/// A list (RSS) that links to one CAP file per warning. The feed declares
/// itself public domain.
abstract final class BmdService {
  /// Overridden only by a test build that replays recorded warnings.
  static const _feed = String.fromEnvironment('BMD_FEED_URL',
      defaultValue: 'https://cap.bmd.gov.bd/api/cap/rss.xml');

  /// Older messages than this have expired: BMD's warnings run for a day or
  /// two, and at most four after being sent.
  static const _lookBack = Duration(days: 7);

  /// Every recent warning as compact JSON for [parse], or null when any part
  /// of the answer is missing: "we could not ask" must not read as "no
  /// warnings". A file that arrives but makes no sense is left out instead,
  /// so one bad bulletin cannot hide the others.
  static Future<String?> fetch({http.Client? client, DateTime? now}) async {
    final c = client ?? http.Client();
    try {
      final list = await fetchBody(Uri.parse(_feed), client: c);
      if (list == null) return null;
      final links = recentLinks(list, now ?? DateTime.now());
      if (links == null) return null;
      final files =
          await Future.wait([for (final l in links) fetchBody(l, client: c)]);
      if (files.contains(null)) return null;
      return CapAlert.encodeAll([
        for (final f in files)
          ?CapAlert.tryParseXml(f!),
      ]);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Links to the warnings sent in the last week. Null if [rss] is not a feed.
  static List<Uri>? recentLinks(String rss, DateTime now) {
    try {
      final feed = XmlDocument.parse(rss).rootElement;
      if (feed.localName != 'rss') return null;
      final home = Uri.parse(_feed);
      return [
        for (final item in feed.findAllElements('item'))
          if (Uri.tryParse(item.getElement('link')?.innerText.trim() ?? '')
              case final link?)
            // Only files from the feed's own server.
            if (link.host == home.host && link.scheme == home.scheme)
              if (_recent(item.getElement('pubDate')?.innerText, now)) link,
      ];
    } catch (_) {
      return null;
    }
  }

  static List<CapAlert>? parse(String body) {
    try {
      return [
        for (final j in jsonDecode(body) as List)
          CapAlert.fromJson(j as Map<String, dynamic>),
      ];
    } catch (_) {
      return null;
    }
  }

  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };

  /// "Thu, 10 Dec 2026 08:00:00 +0000". Undated counts as recent.
  static bool _recent(String? date, DateTime now) {
    final m = RegExp(r'(\d{1,2}) ([A-Za-z]{3})[a-z]* (\d{4})').firstMatch(date ?? '');
    final month = _months[m?[2]?.toLowerCase()];
    if (m == null || month == null) return true;
    final sent = DateTime.utc(int.parse(m[3]!), month, int.parse(m[1]!));
    return now.difference(sent) < _lookBack + const Duration(days: 1);
  }
}
