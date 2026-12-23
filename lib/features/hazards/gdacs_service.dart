import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shongjog/core/http_body.dart';
import 'package:shongjog/l10n/app_localizations.dart';

/// GDACS disaster-alerts client — UN/JRC global alerts feed.
///
/// GDACS (Global Disaster Alert and Coordination System) is a
/// cooperation framework between the UN and the European Commission.
/// It publishes near-real-time alerts for cyclones, earthquakes,
/// floods, volcanoes, and droughts with severity scoring
/// (Green / Orange / Red). Free, no key, open data.
///
/// Feed URL: https://www.gdacs.org/xml/rss.xml
/// Docs:    https://www.gdacs.org/
///
/// Used by the home screen to surface authoritative UN-grade alerts
/// currently active near Bangladesh — complements NASA EONET with
/// severity scoring and official alert levels. Degrades to null when
/// offline.
class GdacsService {
  /// Bangladesh bounding box (loose). GDACS items carry lat/lon as
  /// georss:point; we filter to within this box after parsing.
  static const double _minLat = 18.0;
  static const double _maxLat = 28.0;
  static const double _minLon = 87.0;
  static const double _maxLon = 95.0;

  /// Tropical cyclones are kept from the whole Bay of Bengal. Storms that hit
  /// Bangladesh form around 8-15N and take two to five days to arrive; the
  /// country box above only sees them in the last day.
  static const double _cycloneMinLat = 5.0;
  static const double _cycloneMaxLat = 27.0;
  static const double _cycloneMinLon = 78.0;
  static const double _cycloneMaxLon = 100.0;

  /// The search API returns at most this many events and does not say when it
  /// dropped some, so a full page counts as an incomplete answer.
  static const _apiPageSize = 100;

  static const _rss = 'https://www.gdacs.org/xml/rss.xml';

  /// The three searches that together cover what [parse] keeps. Asking for
  /// everything at once would let wildfires on other continents push a flood
  /// off the page.
  @visibleForTesting
  static List<Uri> searches(DateTime now) {
    String day(int offset) => now
        .toUtc()
        .add(Duration(days: offset))
        .toIso8601String()
        .split('T')
        .first;
    Uri search(String types, int daysBack, [String extra = '']) => Uri.parse(
          'https://www.gdacs.org/gdacsapi/api/events/geteventlist/SEARCH'
          '?eventlist=$types'
          '&fromdate=${day(-daysBack)}&todate=${day(1)}'
          '&alertlevel=green;orange;red$extra',
        );
    return [
      search('TC;FL', 10),
      search('EQ', 2),
      search('WF;DR;VO', 30, '&country=Bangladesh'),
    ];
  }

  /// Raw answer for [parse]: about 8 KB from the search API. If any search
  /// fails or fills its page, the full 690 KB feed is fetched instead, so a
  /// cyclone is never missed to save data.
  static Future<String?> fetch({http.Client? client, DateTime? now}) async {
    final bodies = await Future.wait([
      for (final uri in searches(now ?? DateTime.now()))
        fetchBody(uri, client: client),
    ]);
    final features = <Object?>[];
    for (final body in bodies) {
      final page = body == null ? null : _features(body);
      if (page == null || page.length >= _apiPageSize) {
        return fetchBody(Uri.parse(_rss),
            client: client, timeout: const Duration(seconds: 30));
      }
      features.addAll(page);
    }
    return jsonEncode({'features': features});
  }

  static List<dynamic>? _features(String body) {
    // "Nothing found" is an empty body, not an empty list.
    if (body.trim().isEmpty) return const [];
    try {
      return (jsonDecode(body) as Map<String, dynamic>)['features'] as List;
    } catch (_) {
      return null;
    }
  }

  /// Alerts that matter in Bangladesh, from either source. Empty means none
  /// right now; null means [body] is unusable.
  static List<GdacsAlert>? parse(String body) {
    if (body.trimLeft().startsWith('<')) return _parseRss(body);
    final features = _features(body);
    if (features == null) return null;
    return [
      for (final f in features)
        if (f is Map<String, dynamic>)
          if (GdacsAlert.tryParseFeature(f) case final a?)
            if (_isRelevant(a)) a,
    ];
  }

  /// Parse the GDACS RSS XML and filter to Bangladesh.
  /// Exposed for unit testing.
  @visibleForTesting
  static List<GdacsAlert>? parseRssForTest(String xmlBody) => _parseRss(xmlBody);

  static List<GdacsAlert>? _parseRss(String xml) {
    // A Wi-Fi login page is not a feed without alerts.
    if (!xml.contains('<rss')) return null;
    // Lightweight regex parse — avoids pulling in an XML dependency
    // for a single feed. GDACS RSS items are flat and predictable.
    final itemRegex = RegExp(r'<item>([\s\S]*?)</item>', caseSensitive: false);
    final items = itemRegex.allMatches(xml);
    final out = <GdacsAlert>[];
    for (final match in items) {
      final block = match.group(1) ?? '';
      final alert = GdacsAlert.tryParse(block);
      if (alert == null) continue;
      if (!_isRelevant(alert)) continue;
      out.add(alert);
    }
    return out;
  }

  static bool _isRelevant(GdacsAlert alert) {
    if (!_inBangladeshBox(alert.latitude, alert.longitude) &&
        !(alert.eventType == 'TC' &&
            _inBayOfBengal(alert.latitude, alert.longitude))) {
      return false;
    }
    // The bounding box alone is not enough to mean "this is Bangladesh"
    // — Bangladesh is surrounded on three sides by India, so the same
    // rectangle that covers it also covers West Bengal, Assam, Meghalaya,
    // Tripura, and part of Myanmar. GDACS titles name the affected
    // country as a matter of format ("... alert for Bangladesh", "...
    // in Assam, India"), so require that mention rather than trusting
    // lat/lon alone. Multi-country alerts ("... for Bangladesh, India")
    // still pass, correctly, since they do mention Bangladesh.
    //
    // The exception is hazard types that cross borders by nature —
    // cyclones, trans-boundary river floods, earthquakes. Those stay
    // relevant to a Bangladeshi user whichever country GDACS files them
    // under, so they're kept and labelled rather than dropped. Wildfire
    // and drought alerts still require the Bangladesh mention.
    return mentionsBangladesh(alert) ||
        crossBorderEventTypes.contains(alert.eventType);
  }

  static bool _inBangladeshBox(double lat, double lon) =>
      lat >= _minLat &&
      lat <= _maxLat &&
      lon >= _minLon &&
      lon <= _maxLon;

  static bool _inBayOfBengal(double lat, double lon) =>
      lat >= _cycloneMinLat &&
      lat <= _cycloneMaxLat &&
      lon >= _cycloneMinLon &&
      lon <= _cycloneMaxLon;

  /// GDACS `gdacs:eventtype` codes whose hazards reach across a national
  /// border: earthquake, tropical cyclone, flood. Wildfire (`WF`) and
  /// drought (`DR`) stay country-scoped.
  static const crossBorderEventTypes = <String>{'EQ', 'TC', 'FL'};

  /// Whether an alert's title or description names Bangladesh. Exposed
  /// for testing.
  @visibleForTesting
  static bool mentionsBangladesh(GdacsAlert alert) {
    if (alert.title.toLowerCase().contains('bangladesh')) return true;
    final desc = alert.description;
    return desc != null && desc.toLowerCase().contains('bangladesh');
  }
}

/// A single GDACS alert.
class GdacsAlert {
  final String title;
  final String? description;
  final String? link;
  final DateTime? pubDate;
  final double latitude;
  final double longitude;
  final GdacsSeverity severity;

  /// GDACS `gdacs:eventtype` code — `EQ`, `TC`, `FL`, `WF`, `DR`. Null when
  /// the feed omits it (older items occasionally do).
  final String? eventType;

  /// `gdacs:iscurrent` — GDACS's own word on whether the event is still on.
  final bool? isCurrent;

  /// `gdacs:todate` — the last moment GDACS has data for. Moves forward with
  /// every bulletin, unlike [pubDate], which stays at the first one.
  final DateTime? toDate;

  const GdacsAlert({
    required this.title,
    this.description,
    this.link,
    this.pubDate,
    required this.latitude,
    required this.longitude,
    required this.severity,
    this.eventType,
    this.isCurrent,
    this.toDate,
  });

  /// Whether the event is still happening: true, false, or null when the feed
  /// gives no lifetime (then the caller's age limit decides).
  ///
  /// `iscurrent` alone is not enough. GDACS keeps it true for about four days
  /// after the last data, which is right for a flood (its `todate` lags by up
  /// to three days while the water is still up) but would keep a dead cyclone
  /// alive. Cyclone bulletins come every 6 hours, so a cyclone with no new
  /// data for [_cycloneSilence] is over. An earthquake is one moment, never
  /// ongoing, so it reports null.
  bool? isActiveAt(DateTime now) {
    if (isCurrent == false) return false;
    if (eventType == 'EQ') return null;
    final to = toDate;
    if (eventType == 'TC' && to != null) {
      return now.difference(to) <= _cycloneSilence;
    }
    return isCurrent;
  }

  static const _cycloneSilence = Duration(hours: 24);

  /// Whether this alert names Bangladesh. False means it is a cross-border
  /// hazard kept for relevance but labelled as being outside the country.
  bool get isBangladesh => GdacsService.mentionsBangladesh(this);

  /// Parse one event of the search API. Null without a title or a position.
  static GdacsAlert? tryParseFeature(Map<String, dynamic> f) {
    try {
      final p = f['properties'] as Map<String, dynamic>;
      final at = (f['geometry'] as Map<String, dynamic>)['coordinates'] as List;
      final title = (p['name'] ?? p['description']) as String?;
      if (title == null || title.isEmpty) return null;
      // The API gives UTC without saying so.
      DateTime? utc(Object? raw) =>
          raw is String ? DateTime.tryParse('${raw}Z') : null;
      return GdacsAlert(
        title: title,
        description: [
          p['country'],
          (p['severitydata'] as Map?)?['severitytext'],
        ].whereType<String>().join('. '),
        link: (p['url'] as Map?)?['report'] as String?,
        pubDate: utc(p['fromdate']),
        latitude: (at[1] as num).toDouble(),
        longitude: (at[0] as num).toDouble(),
        severity: switch ('${p['alertlevel']}'.toLowerCase()) {
          'red' => GdacsSeverity.red,
          'orange' => GdacsSeverity.orange,
          'green' => GdacsSeverity.green,
          _ => GdacsSeverity.unknown,
        },
        eventType: '${p['eventtype']}'.toUpperCase(),
        isCurrent: switch ('${p['iscurrent']}'.toLowerCase()) {
          'true' => true,
          'false' => false,
          _ => null,
        },
        toDate: utc(p['todate']),
      );
    } catch (_) {
      return null;
    }
  }

  /// Parse a single `item` block. Returns null if required
  /// fields are missing (title, georss:point).
  static GdacsAlert? tryParse(String block) {
    final title = _tag(block, 'title');
    if (title == null || title.isEmpty) return null;

    // georss:point is "lat lon" (space-separated).
    final geopt = _tag(block, 'georss:point') ?? _tag(block, 'point');
    if (geopt == null) return null;
    final parts = geopt.trim().split(RegExp(r'[\s,]+'));
    if (parts.length < 2) return null;
    final lat = double.tryParse(parts[0]);
    final lon = double.tryParse(parts[1]);
    if (lat == null || lon == null) return null;

    final pub = _tag(block, 'pubDate');
    DateTime? pubDate;
    if (pub != null) {
      pubDate = _tryParseRfc822(pub);
    }

    return GdacsAlert(
      title: title,
      description: _tag(block, 'description'),
      link: _tag(block, 'link'),
      pubDate: pubDate,
      latitude: lat,
      longitude: lon,
      severity: parseGdacsSeverity(block),
      eventType: (_tag(block, 'gdacs:eventtype') ?? _tag(block, 'eventtype'))
          ?.toUpperCase(),
      isCurrent: switch (_tag(block, 'gdacs:iscurrent')?.toLowerCase()) {
        'true' => true,
        'false' => false,
        _ => null,
      },
      toDate: switch (_tag(block, 'gdacs:todate')) {
        final String raw => _tryParseRfc822(raw),
        null => null,
      },
    );
  }

  /// RFC-822 date parser for RSS pubDate values like
  /// "Wed, 24 Jul 2026 12:00:00 GMT". Dart's DateTime.parse can't
  /// handle this format, so we hand-parse the month abbreviation and
  /// build an ISO string.
  static DateTime? _tryParseRfc822(String raw) {
    final months = {
      'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
      'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
    };
    // Strip the weekday + comma, then split.
    final withoutWeekday = raw.contains(',')
        ? raw.substring(raw.indexOf(',') + 1).trim()
        : raw.trim();
    final parts = withoutWeekday.split(RegExp(r'\s+'));
    if (parts.length < 5) return null;
    final day = int.tryParse(parts[0]);
    final month = months[parts[1]];
    final year = int.tryParse(parts[2]);
    final timeParts = parts[3].split(':');
    if (day == null || month == null || year == null || timeParts.length < 3) {
      return null;
    }
    final hour = int.tryParse(timeParts[0]);
    final minute = int.tryParse(timeParts[1]);
    final second = int.tryParse(timeParts[2]);
    if (hour == null || minute == null || second == null) return null;
    // Normalise 2-digit years (some feeds use them).
    final fullYear = year < 100 ? (year < 70 ? 2000 + year : 1900 + year) : year;
    // Build as UTC; the zone in parts[4] (GMT etc.) is good enough for
    // a pubDate that's only used for sorting.
    return DateTime.utc(fullYear, month, day, hour, minute, second);
  }

  static String? _tag(String block, String name) =>
      tryParseTag(block, name);

  /// Public tag extractor used by both [tryParse] and the severity
  /// parser. Exposed so [parseGdacsSeverity] can read the same
  /// `gdacs:alertlevel` block without duplicating the regex.
  static String? tryParseTag(String block, String name) {
    final m = RegExp(
      '<$name[^>]*>([\\s\\S]*?)</$name>',
      caseSensitive: false,
    ).firstMatch(block);
    return m?.group(1)?.trim().replaceAll(RegExp(r'<!\[CDATA\[|\]\]>'), '');
  }
}

/// GDACS severity levels, derived from the `gdacs:alertlevel` tag.
enum GdacsSeverity { green, orange, red, unknown }

/// Parse the severity from an RSS `item` block.
GdacsSeverity parseGdacsSeverity(String block) {
  final raw = GdacsAlert.tryParseTag(block, 'gdacs:alertlevel') ??
      GdacsAlert.tryParseTag(block, 'alertlevel') ??
      '';
  switch (raw.toLowerCase()) {
    case 'green':
      return GdacsSeverity.green;
    case 'orange':
      return GdacsSeverity.orange;
    case 'red':
      return GdacsSeverity.red;
    default:
      return GdacsSeverity.unknown;
  }
}

extension GdacsSeverityLabel on GdacsSeverity {
  String label(BuildContext context) => labelL10n(AppLocalizations.of(context));

  /// Localized label against an explicit [AppLocalizations].
  String labelL10n(AppLocalizations l10n) => switch (this) {
        GdacsSeverity.green => l10n.severityGreen,
        GdacsSeverity.orange => l10n.severityOrange,
        GdacsSeverity.red => l10n.severityRed,
        GdacsSeverity.unknown => l10n.severityUnknown,
      };
}

extension GdacsSeverityLabelBn on GdacsSeverity {
  String get labelBn => switch (this) {
        GdacsSeverity.green => 'সবুজ',
        GdacsSeverity.orange => 'কমলা',
        GdacsSeverity.red => 'লাল',
        GdacsSeverity.unknown => 'অজানা',
      };
}
