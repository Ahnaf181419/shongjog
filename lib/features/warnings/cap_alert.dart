import 'dart:convert';
import 'dart:math' as math;

import 'package:xml/xml.dart';

import '../places/place.dart';

/// How loudly a warning should reach its reader.
enum WarningLoudness {
  /// In the app only.
  info,

  /// A normal notification.
  prepare,

  /// Sound, vibration, spoken, full screen.
  danger,
}

enum WarningEvent {
  cyclone, wind, thunderstorm, rain, flood, landslide, heat, cold, fog, other,
}

enum CapSeverity { unknown, minor, moderate, severe, extreme }

/// The words of one warning in one language, exactly as the sender wrote them.
class CapText {
  const CapText({
    required this.headline,
    required this.description,
    required this.instruction,
  });

  final String headline;
  final String description;
  final String instruction;

  factory CapText.fromJson(Map<String, dynamic> j) => CapText(
        headline: j['h'] as String,
        description: j['d'] as String,
        instruction: j['i'] as String,
      );

  Map<String, dynamic> toJson() =>
      {'h': headline, 'd': description, 'i': instruction};
}

/// One place the warning names, with its outline when the sender drew one.
class CapArea {
  const CapArea(this.name, this.polygons);

  final String name;

  /// Rings of (lat, lon).
  final List<List<(double, double)>> polygons;
}

/// One Common Alerting Protocol 1.2 message.
///
/// The app never rewrites a warning: [bn] and [en] are the sender's own words,
/// and either may be missing.
class CapAlert {
  const CapAlert({
    required this.id,
    required this.sent,
    required this.effective,
    required this.expires,
    required this.event,
    required this.severity,
    required this.areas,
    this.signal,
    this.bn,
    this.en,
    this.web,
    this.isCancel = false,
    this.replaces = const [],
  });

  final String id;
  final DateTime sent;

  /// From when the warning counts. BMD sends some days ahead.
  final DateTime effective;
  final DateTime expires;
  final WarningEvent event;
  final CapSeverity severity;

  /// The maritime port signal the warning asks for, 1 to 11. Null if none.
  final int? signal;
  final List<CapArea> areas;
  final CapText? bn;
  final CapText? en;
  final String? web;

  /// The sender took back the warnings in [replaces].
  final bool isCancel;

  /// Ids of earlier messages this one updates or cancels.
  final List<String> replaces;

  /// Whether this asks for more than an earlier message with [signal] and
  /// [severity]: signal 10 after signal 5 is news, though both are "danger".
  bool exceeds(int? signal, CapSeverity severity) =>
      (this.signal ?? 0) > (signal ?? 0) ||
      this.severity.index > severity.index;

  bool isLiveAt(DateTime now) => !isCancel && now.isBefore(expires);

  /// Port signals 5 to 7 are BMD's "danger", 8 and up its "great danger".
  /// Rain and thunderstorms carry no signal, so only an Extreme one is loud:
  /// a siren for every wet monsoon day teaches people to switch it off.
  /// [outdoors] is lightning mode, for people who work under open sky.
  WarningLoudness loudness({bool outdoors = false}) {
    if (severity == CapSeverity.extreme || (signal ?? 0) >= 5) {
      return WarningLoudness.danger;
    }
    if (severity == CapSeverity.minor) return WarningLoudness.info;
    if (outdoors && event == WarningEvent.thunderstorm) {
      return WarningLoudness.danger;
    }
    return WarningLoudness.prepare;
  }

  /// Whether this warning is for any of [places].
  bool affectsAny(Iterable<Place> places) => places.any(affects);

  /// Whether [place] lies inside the warned area. The outline decides when
  /// there is one: BMD writes "Rajshahi" for both the district and the whole
  /// division, so a name alone would guess.
  bool affects(Place place) => areas.any((a) => a.polygons.isNotEmpty
      ? a.polygons.any((ring) => _reaches(place.lat, place.lon, ring))
      : place.isNamed(a.name));

  // ── Reading ────────────────────────────────────────────────────

  /// Whether [body] is a readable message that is no warning for the public,
  /// such as a drill. Anything else [tryParseXml] refuses may hide a warning.
  static bool notForPublic(String body) {
    try {
      final root = XmlDocument.parse(body).rootElement;
      final status = _field(root, 'status'), scope = _field(root, 'scope');
      return root.localName == 'alert' &&
          status != null &&
          scope != null &&
          (status != 'Actual' || scope != 'Public');
    } catch (_) {
      return false;
    }
  }

  /// Null for anything that is not a real, public, readable warning. Tests
  /// and drills carry another `status` and must never reach a person.
  static CapAlert? tryParseXml(String body) {
    try {
      final root = XmlDocument.parse(body).rootElement;
      if (root.localName != 'alert') return null;
      if (_field(root, 'status') != 'Actual') return null;
      if (_field(root, 'scope') != 'Public') return null;
      final type = _field(root, 'msgType');
      if (type != 'Alert' && type != 'Update' && type != 'Cancel') return null;

      CapText? bn, en;
      XmlElement? main;
      for (final info in _all(root, 'info')) {
        final text = CapText(
          headline: _clean(_field(info, 'headline')),
          description: _clean(_field(info, 'description')),
          instruction: _clean(_field(info, 'instruction')),
        );
        if (text.headline.isEmpty && text.description.isEmpty) continue;
        // CAP's default language, when none is given, is English.
        if ((_field(info, 'language') ?? 'en').toLowerCase().startsWith('bn')) {
          bn ??= text;
          main ??= info;
        } else {
          // The English block is the one the rules below can read.
          if (en == null) main = info;
          en ??= text;
        }
      }
      final sent = DateTime.parse(_field(root, 'sent')!);
      final isCancel = type == 'Cancel';
      if (main == null && !isCancel) return null;
      final effective = _time(main, 'onset') ?? _time(main, 'effective') ?? sent;

      return CapAlert(
        id: _field(root, 'identifier')!,
        sent: sent,
        effective: effective,
        // CAP allows no expiry. A warning must still end some day.
        expires:
            _time(main, 'expires') ?? effective.add(const Duration(hours: 24)),
        event: _event(_field(main, 'event') ?? '', en?.headline ?? ''),
        severity: CapSeverity.values.asNameMap()[
                (_field(main, 'severity') ?? '').toLowerCase()] ??
            CapSeverity.unknown,
        signal: signalIn('${en?.headline ?? ''}. ${en?.instruction ?? ''}'),
        areas: [
          if (main != null)
            for (final a in _all(main, 'area'))
              CapArea(_clean(_field(a, 'areaDesc')), [
                for (final p in _all(a, 'polygon'))
                  ?_ring(p.innerText),
              ]),
        ],
        bn: bn,
        en: en,
        web: _field(main, 'web'),
        isCancel: isCancel,
        // "sender,identifier,sent", separated by spaces.
        replaces: [
          for (final r in (_field(root, 'references') ?? '').split(RegExp(r'\s+')))
            if (r.split(',') case [_, final id, ...]) id,
        ],
      );
    } catch (_) {
      return null;
    }
  }

  factory CapAlert.fromJson(Map<String, dynamic> j) => CapAlert(
        id: j['id'] as String,
        sent: DateTime.parse(j['sent'] as String),
        effective: DateTime.parse(j['from'] as String),
        expires: DateTime.parse(j['to'] as String),
        event: WarningEvent.values.byName(j['event'] as String),
        severity: CapSeverity.values.byName(j['severity'] as String),
        signal: j['signal'] as int?,
        areas: [
          for (final a in j['areas'] as List)
            CapArea(a['n'] as String, [
              for (final ring in a['p'] as List)
                [
                  for (var i = 0; i + 1 < (ring as List).length; i += 2)
                    ((ring[i] as num).toDouble(), (ring[i + 1] as num).toDouble()),
                ],
            ]),
        ],
        bn: j['bn'] == null ? null : CapText.fromJson(j['bn'] as Map<String, dynamic>),
        en: j['en'] == null ? null : CapText.fromJson(j['en'] as Map<String, dynamic>),
        web: j['web'] as String?,
        isCancel: j['cancel'] as bool,
        replaces: (j['replaces'] as List).cast<String>(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sent': sent.toIso8601String(),
        'from': effective.toIso8601String(),
        'to': expires.toIso8601String(),
        'event': event.name,
        'severity': severity.name,
        'signal': signal,
        'areas': [
          for (final a in areas)
            {
              'n': a.name,
              'p': [
                for (final ring in a.polygons)
                  [for (final (lat, lon) in ring) ...[lat, lon]],
              ],
            },
        ],
        'bn': bn?.toJson(),
        'en': en?.toJson(),
        'web': web,
        'cancel': isCancel,
        'replaces': replaces,
      };

  static String encodeAll(List<CapAlert> alerts, {List<Uri> missing = const []}) =>
      jsonEncode([
        for (final a in alerts) a.toJson(),
        for (final m in missing) {'missing': '$m'},
      ]);
}

/// The sender's own words for one part of a warning, and whether they had to
/// come from the other language. Each part is looked up by itself, because a
/// bulletin may have, say, a Bangla headline and no Bangla instruction.
({String text, bool other}) wordsOf(
    CapAlert a, String locale, String Function(CapText) part) {
  final (own, other) = locale.startsWith('en') ? (a.en, a.bn) : (a.bn, a.en);
  final mine = own == null ? '' : part(own);
  if (mine.isNotEmpty) return (text: mine, other: false);
  final theirs = other == null ? '' : part(other);
  return (text: theirs, other: theirs.isNotEmpty);
}

/// The headline word for word; a bulletin without one opens with its text.
({String text, bool other}) headlineOf(CapAlert a, String locale) {
  final h = wordsOf(a, locale, (t) => t.headline);
  return h.text.isEmpty ? wordsOf(a, locale, (t) => t.description) : h;
}

/// The warnings in force at [now]: not expired, not taken back, and not
/// overtaken by a newer message about the same thing. Loudest first.
List<CapAlert> liveWarnings(List<CapAlert> all, DateTime now) {
  final replaced = {for (final a in all) ...a.replaces};
  return [
    for (final a in all)
      if (a.isLiveAt(now) && !replaced.contains(a.id)) a,
  ]..sort((a, b) {
      final byLoudness = b.loudness().index.compareTo(a.loudness().index);
      return byLoudness != 0 ? byLoudness : b.sent.compareTo(a.sent);
    });
}

const _numberWords = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6,
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
};

/// The highest port signal [text] asks to hoist. A bulletin as a storm weakens
/// says "lower danger signal seven and hoist signal three": the signal being
/// lowered is not in force.
int? signalIn(String text) {
  final inForce = text
      .toLowerCase()
      .replaceAll(RegExp(r'\blower(?:ed|ing)?\b.*?(?=\bhoist|\.\s|$)', dotAll: true), ' ');
  int? highest;
  for (final m in RegExp(r'\bsignals?\s*(?:number|no\.?)?\s*[-:]?\s*'
          r'(\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten|eleven)\b')
      .allMatches(inForce)) {
    final n = int.tryParse(m[1]!) ?? _numberWords[m[1]!];
    if (n != null && n >= 1 && n <= 11 && n > (highest ?? 0)) highest = n;
  }
  return highest;
}

/// The event field decides. The headline only splits "Wind", which BMD uses
/// for every cyclone bulletin; a rain warning that names the storm behind it
/// is still about rain.
WarningEvent _event(String event, String headline) {
  final e = event.toLowerCase();
  final h = headline.toLowerCase();
  bool has(String s, String pattern) => RegExp(pattern).hasMatch(s);
  if (has(e, 'cyclon|hurricane|typhoon|surge')) return WarningEvent.cyclone;
  if (has(e, 'thunder|lightning|squall|wester|hail|tornado')) {
    return WarningEvent.thunderstorm;
  }
  if (has(e, 'land ?slide')) return WarningEvent.landslide;
  if (has(e, 'flood')) return WarningEvent.flood;
  if (has(e, 'rain')) return WarningEvent.rain;
  if (has(e, 'heat|high temp')) return WarningEvent.heat;
  if (has(e, 'cold|low temp|freez')) return WarningEvent.cold;
  if (has(e, 'fog')) return WarningEvent.fog;
  if (has(h, 'thunder|lightning|wester')) return WarningEvent.thunderstorm;
  if (has(e, 'wind|storm|gale')) {
    return has(h, 'cyclon|depression') ? WarningEvent.cyclone : WarningEvent.wind;
  }
  return WarningEvent.other;
}

Iterable<XmlElement> _all(XmlElement parent, String name) =>
    parent.childElements.where((e) => e.localName == name);

String? _field(XmlElement? parent, String name) {
  if (parent == null) return null;
  final text = _all(parent, name).firstOrNull?.innerText.trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _time(XmlElement? parent, String name) =>
    DateTime.tryParse(_field(parent, name) ?? '');

/// Join words the sender's editor broke across lines; keep paragraphs.
String _clean(String? s) => (s ?? '')
    .split(RegExp(r'\n\s*\n'))
    .map((p) => p.replaceAll(RegExp(r'\s+'), ' ').trim())
    .where((p) => p.isNotEmpty)
    .join('\n\n');

/// "lat,lon lat,lon ...", to about 100 m, which is finer than any warning.
List<(double, double)>? _ring(String raw) {
  final numbers = [
    for (final m in RegExp(r'-?\d+(?:\.\d+)?').allMatches(raw))
      (double.parse(m[0]!) * 1000).roundToDouble() / 1000,
  ];
  if (numbers.length.isOdd) return null;
  final points = [
    for (var i = 0; i < numbers.length; i += 2) (numbers[i], numbers[i + 1]),
  ];
  // Closed, so a triangle is four points.
  return points.length < 4 ? null : points;
}

/// BMD simplifies its outlines so far that islands fall into the gaps: the
/// November 2026 cyclone warning for Barishal division, as drawn, missed Bhola
/// by metres and Barguna by 500 m. Better to warn someone 5 km outside.
const _marginKm = 5.0;

bool _reaches(double lat, double lon, List<(double, double)> ring) {
  if (_inside(lat, lon, ring)) return true;
  const kmPerDegree = 111.3;
  final kmPerLon = kmPerDegree * math.cos(lat * math.pi / 180);
  for (var i = 1; i < ring.length; i++) {
    // Flat geometry with the place at (0, 0): exact enough over 5 km.
    final ax = (ring[i - 1].$2 - lon) * kmPerLon;
    final ay = (ring[i - 1].$1 - lat) * kmPerDegree;
    final dx = (ring[i].$2 - lon) * kmPerLon - ax;
    final dy = (ring[i].$1 - lat) * kmPerDegree - ay;
    final length2 = dx * dx + dy * dy;
    final t =
        length2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / length2).clamp(0.0, 1.0);
    final x = ax + t * dx, y = ay + t * dy;
    if (x * x + y * y <= _marginKm * _marginKm) return true;
  }
  return false;
}

bool _inside(double lat, double lon, List<(double, double)> ring) {
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final (yi, xi) = ring[i];
    final (yj, xj) = ring[j];
    if ((yi > lat) != (yj > lat) &&
        lon < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}
