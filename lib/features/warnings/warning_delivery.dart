import 'dart:convert';

import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../places/place.dart';
import 'cap_alert.dart';

/// A warning this phone has already told its person about.
class Announced {
  const Announced({
    required this.level,
    required this.places,
    required this.expires,
    this.signal,
    this.severity = CapSeverity.unknown,
    this.bn,
    this.en,
  });

  final WarningLoudness level;

  /// Ids of the watched places it was for. Empty: no place was known.
  final Set<String> places;
  final DateTime expires;
  final int? signal;
  final CapSeverity severity;

  /// Headlines, kept to say what ended after the sender's file is gone.
  final String? bn;
  final String? en;

  String headline(String locale) =>
      (locale.startsWith('en') ? en ?? bn : bn ?? en) ?? '';

  factory Announced.fromJson(Map<String, dynamic> j) => Announced(
        level: WarningLoudness.values.byName(j['l'] as String),
        places: {...(j['p'] as List).cast<String>()},
        expires: DateTime.fromMillisecondsSinceEpoch(j['to'] as int),
        signal: j['s'] as int?,
        severity: CapSeverity.values.byName(j['v'] as String),
        bn: j['bn'] as String?,
        en: j['en'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'l': level.name,
        'p': [...places],
        'to': expires.millisecondsSinceEpoch,
        's': signal,
        'v': severity.name,
        'bn': bn,
        'en': en,
      };
}

/// What this phone has said so far. Kept across restarts and shared by the
/// app and the background check.
class DeliveryRecord {
  const DeliveryRecord({
    this.announced = const {},
    this.minor = const {},
    this.minorCount = 0,
    this.minorSince,
  });

  final Map<String, Announced> announced;

  /// Minor warnings already counted, with the time each expires.
  final Map<String, DateTime> minor;

  /// How many of them the next weekly summary will report.
  final int minorCount;
  final DateTime? minorSince;

  /// An unreadable record counts as empty: hearing a warning twice is better
  /// than not at all.
  factory DeliveryRecord.decode(String? raw) {
    if (raw == null) return const DeliveryRecord();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final since = j['since'] as int?;
      return DeliveryRecord(
        announced: {
          for (final e in (j['said'] as Map<String, dynamic>).entries)
            e.key: Announced.fromJson(e.value as Map<String, dynamic>),
        },
        minor: {
          for (final e in (j['minor'] as Map<String, dynamic>).entries)
            e.key: DateTime.fromMillisecondsSinceEpoch(e.value as int),
        },
        minorCount: j['count'] as int,
        minorSince: since == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(since),
      );
    } catch (_) {
      return const DeliveryRecord();
    }
  }

  String encode() => jsonEncode({
        'said': {for (final e in announced.entries) e.key: e.value.toJson()},
        'minor': {
          for (final e in minor.entries) e.key: e.value.millisecondsSinceEpoch,
        },
        'count': minorCount,
        'since': minorSince?.millisecondsSinceEpoch,
      });
}

/// One thing to tell the person now.
sealed class Notice {
  const Notice();
}

class WarningNotice extends Notice {
  const WarningNotice(this.alert, this.level,
      {this.replaces = const [], this.quiet = false, this.noPlace = false});

  final CapAlert alert;
  final WarningLoudness level;

  /// Announced warnings this one updates.
  final List<String> replaces;

  /// An update that says nothing worse: change the words, make no sound.
  final bool quiet;

  /// Shown although nobody knows whether the person is in the area.
  final bool noPlace;
}

/// Why a warning stopped. Only [cancelled] is the sender's word that it is
/// over; a cyclone does not end because one bulletin ran out.
enum EndReason { cancelled, changed, expired }

class AllClearNotice extends Notice {
  const AllClearNotice(this.ended, this.why, {required this.othersInForce});

  final Map<String, Announced> ended;
  final EndReason why;
  final bool othersInForce;
}

class WeeklyNotice extends Notice {
  const WeeklyNotice(this.count);

  final int count;
}

const _week = Duration(days: 7);

/// What to announce now, and the record as it stands once all of it is shown.
///
/// [all] is everything the sender's list holds, with cancellations. [fresh]
/// says that the list was just read: only then is a warning called over,
/// because an old copy cannot know that the sender has extended it.
(List<Notice>, DeliveryRecord) decide({
  required List<CapAlert> all,
  required List<Place> places,
  required bool outdoors,
  required DeliveryRecord record,
  required DateTime now,
  bool fresh = true,
}) {
  final live = liveWarnings(all, now);
  final noPlace = places.isEmpty;

  /// How loud [a] should be for this person. Null: not theirs.
  WarningLoudness? levelHere(CapAlert a) {
    if (noPlace) {
      return a.loudness() == WarningLoudness.danger
          ? WarningLoudness.prepare
          : null;
    }
    return a.affectsAny(places) ? a.loudness(outdoors: outdoors) : null;
  }

  bool matters(WarningLoudness? l) => l != null && l != WarningLoudness.info;

  final byId = {for (final a in all) a.id: a};

  /// Every message [a] overtakes, also through updates this phone missed.
  Set<String> before(CapAlert a) {
    final out = <String>{};
    final todo = [...a.replaces];
    while (todo.isNotEmpty) {
      final id = todo.removeLast();
      if (out.add(id)) todo.addAll(byId[id]?.replaces ?? const []);
    }
    return out;
  }

  final notices = <Notice>[];
  final said = {...record.announced};
  final minor = {...record.minor}..removeWhere((_, to) => !now.isBefore(to));
  var minorCount = record.minorCount;
  var minorSince = record.minorSince;

  for (final a in live) {
    final level = levelHere(a);
    if (level == null) continue;
    if (level == WarningLoudness.info) {
      if (!minor.containsKey(a.id) && !before(a).any(minor.containsKey)) {
        if (minorCount++ == 0) minorSince = now;
      }
      minor[a.id] = a.expires;
      continue;
    }

    final here = {
      for (final p in places)
        if (a.affects(p)) p.id,
    };
    final own = record.announced[a.id];
    final old = [
      for (final id in before(a))
        if (record.announced.containsKey(id)) id,
    ];
    // One that has run out has left the screen, so what follows it is news.
    final known = [
      ?own,
      for (final id in old)
        if (record.announced[id] case final k? when now.isBefore(k.expires)) k,
    ];
    final louder = known.every((k) =>
        level.index > k.level.index || a.exceeds(k.signal, k.severity));
    final reachesMore = own == null &&
        !{for (final k in known) ...k.places}.containsAll(here);
    if (louder || reachesMore) {
      notices.add(
          WarningNotice(a, level, replaces: old, noPlace: noPlace));
    } else if (own == null) {
      notices.add(WarningNotice(a, level,
          replaces: old, quiet: true, noPlace: noPlace));
    }
    old.forEach(said.remove);
    said[a.id] = Announced(
      // Switching lightning mode off and on must not sound the alarm again.
      level: own != null && !louder ? own.level : level,
      places: {...here, ...?own?.places},
      expires: a.expires,
      signal: a.signal,
      severity: a.severity,
      bn: a.bn?.headline,
      en: a.en?.headline,
    );
  }

  if (fresh) {
    final ended = <EndReason, Map<String, Announced>>{};
    final hereKnown = places.any((p) => p.id == Place.hereId);
    for (final MapEntry(key: id, value: was) in record.announced.entries) {
      if (!said.containsKey(id)) continue; // An update took over.
      final chain = [
        for (final a in all)
          if (a.id == id || before(a).contains(id)) a,
      ];
      final alive = live.where(chain.contains);
      // With no place known, only the warning itself can say it is over.
      if (alive.any((a) =>
          a.id == id ||
          matters(noPlace ? a.loudness() : levelHere(a)))) {
        continue;
      }
      final cancelled = chain.any((a) => a.isCancel);
      final early = alive.isNotEmpty || cancelled;
      // Told because of where the phone was. With the app closed nobody knows
      // where it is now, so only the sender or the clock can end it.
      if (!cancelled &&
          !hereKnown &&
          was.places.contains(Place.hereId) &&
          now.isBefore(was.expires)) {
        continue;
      }
      // Gone from the list before its time: we cannot say why.
      if (!early && chain.isEmpty && now.isBefore(was.expires)) continue;

      said.remove(id);
      final stillTheirs = noPlace ||
          was.places.isEmpty ||
          was.places.contains(Place.hereId) ||
          places.any((p) => was.places.contains(p.id));
      if (stillTheirs && (early || was.level == WarningLoudness.danger)) {
        final why = alive.isNotEmpty
            ? EndReason.changed
            : cancelled
                ? EndReason.cancelled
                : EndReason.expired;
        (ended[why] ??= {})[id] = was;
      }
    }
    for (final MapEntry(key: why, value: which) in ended.entries) {
      notices.add(AllClearNotice(which, why,
          othersInForce: live.any((a) => matters(levelHere(a)))));
    }
  }

  if (minorCount > 0 && now.difference(minorSince ?? now) >= _week) {
    notices.add(WeeklyNotice(minorCount));
    minorCount = 0;
  }

  return (
    notices,
    DeliveryRecord(
      announced: said,
      minor: minor,
      minorCount: minorCount,
      minorSince: minorSince,
    ),
  );
}

/// [next], but as if [failed] had not been decided, so the next check tries
/// those again.
DeliveryRecord withoutFailed(
    DeliveryRecord next, DeliveryRecord before, List<Notice> failed) {
  final said = {...next.announced};
  var minorCount = next.minorCount;
  for (final n in failed) {
    switch (n) {
      case WarningNotice():
        for (final id in [n.alert.id, ...n.replaces]) {
          final was = before.announced[id];
          was == null ? said.remove(id) : said[id] = was;
        }
      case AllClearNotice():
        said.addAll(n.ended);
      case WeeklyNotice():
        minorCount = n.count;
    }
  }
  return DeliveryRecord(
    announced: said,
    minor: next.minor,
    minorCount: minorCount,
    minorSince: next.minorSince,
  );
}

/// What a notification says. Android itself cuts text off after about 5000
/// characters.
const maxBody = 4096;

/// Android refuses to read out more than 4000 characters.
const _maxSpeech = 3900;

///
/// The note stands in the line above the title, which a long body cannot push
/// off the screen.
typedef Words = ({String title, String body, String speech, String? note});

/// The words of [notice]. Those of a warning are the sender's own, never
/// changed or translated: the other language if the reader's is missing.
Words compose(Notice notice, AppLocalizations l10n) {
  final locale = l10n.localeName;
  switch (notice) {
    case WarningNotice(:final alert):
      final headline = headlineOf(alert, locale).text;
      final instruction = wordsOf(alert, locale, (t) => t.instruction).text;
      final title = headline.isEmpty ? l10n.warnNotifyChannelPrepare : headline;
      final names = {
        for (final a in alert.areas)
          if (a.name.isNotEmpty) a.name,
      };
      final when = whenText(l10n, alert.expires);
      final end = '\n\n${l10n.warnNotifySource(when)}';
      final main = [
        if (notice.noPlace)
          l10n.warnNotifyNoPlace(
              '${names.take(10).join(', ')}${names.length > 10 ? '…' : ''}'),
        instruction,
        wordsOf(alert, locale, (t) => t.description).text,
      ].where((s) => s.isNotEmpty).join('\n\n');
      return (
        title: title,
        body: '${_clip(main, maxBody - end.length)}$end'.trim(),
        speech: _clip('$title\n$instruction'.trim(), _maxSpeech),
        note: 'BMD · ${l10n.warnUntil(when)}',
      );
    case AllClearNotice(:final ended, :final why, :final othersInForce):
      return (
        title: othersInForce
            ? l10n.warnNotifyOverOthersTitle
            : l10n.warnNotifyOverTitle(why.name),
        body: l10n.warnNotifyOverBody(why.name, _clip(
            {for (final e in ended.values) e.headline(locale)}.join('\n'),
            maxBody - 500)),
        speech: '',
        note: null,
      );
    case WeeklyNotice(:final count):
      return (
        title: l10n.warnNotifyWeeklyTitle,
        body: l10n.warnNotifyWeeklyBody(numberForLocale(count, locale)),
        speech: '',
        note: null,
      );
  }
}

/// "23/9, 6:00 pm" in the phone's own time, words and digits of the reader.
String whenText(AppLocalizations l10n, DateTime at) {
  final t = at.toLocal();
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  String n(String s) => digitsForLocale(s, l10n.localeName);
  return l10n.warnNotifyWhen(
    n('${t.day}'),
    n('${t.month}'),
    switch (t.hour) {
      < 4 => 'late',
      < 6 => 'dawn',
      < 12 => 'morning',
      < 15 => 'noon',
      < 18 => 'afternoon',
      < 20 => 'evening',
      _ => 'night',
    },
    n('$hour:${t.minute.toString().padLeft(2, '0')}'),
  );
}

/// [s], cut at a space when it is longer than [max].
String _clip(String s, int max) {
  if (s.length <= max) return s;
  final cut = s.substring(0, max - 2);
  final space = cut.lastIndexOf(RegExp(r'\s'));
  return '${space > 0 ? cut.substring(0, space) : cut} …';
}

/// What the home screen widget shows.
typedef WidgetStatus = ({String level, String title, DateTime? until});

/// Null [all] means nobody has ever answered. A person without a saved place
/// reads "noplace", never "none": we do not know which warnings are theirs.
WidgetStatus widgetStatus({
  required List<CapAlert>? all,
  required List<Place> places,
  required bool outdoors,
  required DateTime now,
  required String locale,
}) {
  WidgetStatus show(CapAlert a, WarningLoudness level) => (
        level: level.name,
        title: headlineOf(a, locale).text,
        until: a.expires,
      );
  const noPlace = (level: 'noplace', title: '', until: null);
  if (all == null) return (level: 'unknown', title: '', until: null);
  final live = liveWarnings(all, now);
  if (places.isEmpty) {
    final worst = live.firstOrNull;
    return worst?.loudness() == WarningLoudness.danger
        ? show(worst!, WarningLoudness.prepare)
        : noPlace;
  }
  final mine = [
    for (final a in live)
      if (a.affectsAny(places)) (a, a.loudness(outdoors: outdoors)),
  ];
  if (mine.isEmpty) {
    return places.every((p) => p.id == Place.hereId)
        ? noPlace
        : (level: 'none', title: '', until: null);
  }
  final (a, level) =
      mine.reduce((x, y) => y.$2.index > x.$2.index ? y : x);
  return show(a, level);
}
