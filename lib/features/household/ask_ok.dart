import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../emergency/emergency_actions.dart';
import '../pairing/member_reports.dart';
import '../safe_beacon/safety_status_service.dart';
import 'household_check_in.dart';
import 'household_models.dart';

enum AskAnswer { fine, help }

/// One person who was asked "are you OK?", and what is known since.
///
/// The app cannot read SMS, so the answer is what the person holding the phone
/// taps, or a status that arrives from the other person's app.
class Ask {
  Ask({
    required this.id,
    required this.name,
    required this.phone,
    required this.at,
    this.key,
  });

  /// The report id of the question in the SMS queue.
  String id;
  final String name;
  final String phone;
  DateTime at;

  /// Their signing key, kept for a paired person whose number we do not have.
  final String? key;

  /// The radio confirmed the question.
  bool sent = false;

  /// The phone's SMS app was opened instead: nobody knows whether it went.
  bool handedOff = false;

  AskAnswer? answer;
  DateTime? answeredAt;

  /// The answer came through the app. [proven]: from their own phone.
  bool fromApp = false;
  bool proven = false;

  /// An unproven "I'm safe" since the question. A note, never an answer.
  DateTime? claimedAt;

  /// When they were last known to be fine, also from before the question.
  DateTime? fineAt;
  double? lat;
  double? lon;

  /// Reports already used, so that correcting an answer by hand holds.
  final Set<String> seen = {};

  bool get needsHelp => answer == AskAnswer.help;

  void set(AskAnswer? value, DateTime when) {
    answer = value;
    answeredAt = value == null ? null : when;
    fromApp = proven = false;
    lat = lon = claimedAt = null;
    if (value == AskAnswer.fine) fineAt = when;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'key': key,
        'at': at.toIso8601String(),
        'sent': sent,
        'handedOff': handedOff,
        'answer': answer?.name,
        'answeredAt': answeredAt?.toIso8601String(),
        'fromApp': fromApp,
        'proven': proven,
        'claimedAt': claimedAt?.toIso8601String(),
        'fineAt': fineAt?.toIso8601String(),
        'lat': lat,
        'lon': lon,
        'seen': seen.toList(),
      };

  factory Ask.fromJson(Map<String, dynamic> j) => Ask(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String,
        at: DateTime.parse(j['at'] as String),
        key: j['key'] as String?,
      )
        ..sent = j['sent'] as bool
        ..handedOff = j['handedOff'] as bool
        ..answer = AskAnswer.values.asNameMap()[j['answer']]
        ..answeredAt = DateTime.tryParse(j['answeredAt'] as String? ?? '')
        ..fromApp = j['fromApp'] as bool
        ..proven = j['proven'] == true
        ..claimedAt = DateTime.tryParse(j['claimedAt'] as String? ?? '')
        ..fineAt = DateTime.tryParse(j['fineAt'] as String? ?? '')
        ..lat = (j['lat'] as num?)?.toDouble()
        ..lon = (j['lon'] as num?)?.toDouble()
        ..seen.addAll((j['seen'] as List).cast<String>());
}

abstract final class AskStore {
  static const prefKey = 'ask_ok';
  static const keep = Duration(hours: 48);

  static Future<List<Ask>> load({DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final asks = <Ask>[];
      for (final j in jsonDecode(prefs.getString(prefKey) ?? '[]') as List) {
        try {
          asks.add(Ask.fromJson(j as Map<String, dynamic>));
        } catch (_) {
          // One bad row must not hide the others.
        }
      }
      final kept = stillKept(asks, now ?? DateTime.now());
      // Names, numbers and places do not stay on disk past their time.
      if (kept.length < asks.length) await save(kept);
      return kept;
    } catch (e) {
      debugPrint('AskStore: load failed: ${e.runtimeType}');
      return [];
    }
  }

  static Future<void> save(List<Ask> asks) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          prefKey, jsonEncode([for (final a in asks) a.toJson()]));
    } catch (e) {
      debugPrint('AskStore: save failed: ${e.runtimeType}');
    }
  }
}

/// Without what is more than [AskStore.keep] old: an answer from two days ago
/// says nothing about now.
List<Ask> stillKept(List<Ask> asks, DateTime now) => [
      for (final a in asks)
        if (now.difference(a.answeredAt ?? a.at) < AskStore.keep ||
            now.difference(a.at) < AskStore.keep)
          a,
    ];

/// Not twice within five minutes, whichever way the number is written.
bool canAsk(List<Ask> asks, String phone, DateTime now) => !asks.any((a) =>
    phoneKey(a.phone) == phoneKey(phone) &&
    now.difference(a.at).abs() < const Duration(minutes: 5));

/// [asks] with [people] asked at [now]. Someone who said they need help stays
/// that way until they say otherwise: asking again must not hide it.
List<Ask> withAsked(
    List<Ask> asks, List<Person> people, String id, DateTime now) {
  final out = [...asks];
  for (final p in people) {
    final key = phoneKey(p.phone);
    final before = out.where((a) => phoneKey(a.phone) == key).firstOrNull;
    out.remove(before);
    final next = Ask(id: id, name: p.name, phone: p.phone, at: now)
      ..fineAt = before?.fineAt
      ..seen.addAll(before?.seen ?? const {});
    if (before != null && before.needsHelp) {
      next
        ..answer = before.answer
        ..answeredAt = before.answeredAt
        ..fromApp = before.fromApp
        ..proven = before.proven
        ..lat = before.lat
        ..lon = before.lon;
    }
    out.add(next);
  }
  return out;
}

/// [asks] with everyone in [members] who reported danger without being asked,
/// so that they get the same red card.
List<Ask> withAlarms(List<Ask> asks, List<HouseholdMember> members,
    List<SafetyReport> reports, DateTime now) {
  final out = [...asks];
  for (final m in members) {
    final phone = m.phone?.trim() ?? '';
    final name = m.name.trim();
    if (out.any((a) => phone.isNotEmpty && a.phone.isNotEmpty
        ? phoneKey(a.phone) == phoneKey(phone)
        : a.key != null && a.key == m.publicKey || a.name == name)) {
      continue;
    }
    final (:proven, :claimed) = newsAbout(m, reports);
    final r = [?claimed, ?proven].where((r) => r.isDanger).firstOrNull;
    if (r == null || now.difference(r.timestamp) >= AskStore.keep) continue;
    // Just before the report, which then counts as the answer.
    out.add(Ask(
        id: r.id,
        name: name,
        phone: phone,
        key: m.publicKey,
        at: r.timestamp.subtract(const Duration(milliseconds: 1)))
      ..sent = true);
  }
  return out;
}

/// Fill in answers from statuses that came in through the app. True when
/// something changed. [keys] are the family's signing keys by [phoneKey].
///
/// Anyone nearby can forge a mesh report, so it may raise an alarm but not
/// call one off: only a "safe" that the person's own phone signed counts as
/// their answer.
bool fillFromReports(List<Ask> asks, Iterable<SafetyReport> reports,
    {Map<String, String> keys = const {}}) {
  var changed = false;
  // Oldest first, so that the newest has the last word.
  for (final r in [...reports]
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp))) {
    final phone = phoneKey(r.userPhone);
    // Whose key signed it counts for more than whose number is in it.
    var who = [
      if (r.signedBy != null)
        for (final a in asks)
          if ((keys[phoneKey(a.phone)] ?? a.key) == r.signedBy) a,
    ];
    final proven = who.isNotEmpty;
    if (!proven && phone.isNotEmpty) {
      who = [
        for (final a in asks)
          if (phoneKey(a.phone) == phone) a,
      ];
    }
    if (who.isEmpty) {
      final name = r.userName?.trim() ?? '';
      who = [
        if (name.isNotEmpty)
          for (final a in asks)
            if (a.name == name) a,
      ];
      // Two people with this name: warn about both, clear neither.
      if (who.length > 1 && !r.isDanger) continue;
    }
    for (final a in who) {
      final at = r.timestamp;
      final answeredAt = a.answeredAt;
      if (r.isDanger) {
        // One that was held up on the way, or written just before the
        // question, still counts. Not one from before they were last fine.
        if (!at.isAfter(a.at) &&
            (at.isBefore(a.at.subtract(AskStore.keep)) ||
                !at.isAfter(a.fineAt ?? at.subtract(AskStore.keep)))) {
          continue;
        }
        // Their own phone has the last word: over an older danger, and over
        // one that only claims to be theirs.
        if (a.proven &&
            (a.needsHelp ? !proven : !at.isAfter(answeredAt ?? a.at))) {
          continue;
        }
      } else if (!at.isAfter(answeredAt ?? a.at)) {
        continue;
      } else if (!proven) {
        final claimed = a.claimedAt;
        if (a.answer == null && (claimed == null || at.isAfter(claimed))) {
          a.claimedAt = at;
          changed = true;
        }
        continue;
      }
      // All three: a forged copy must not use up the id of the real one.
      if (!a.seen.add('${r.id}|${r.status}|${r.signedBy ?? ''}')) continue;
      changed = true;
      if (!r.isDanger && !at.isAfter(a.at)) {
        // Ends the older danger, but does not answer the newer question.
        a
          ..set(null, at)
          ..fineAt = at;
        continue;
      }
      a
        ..set(r.isDanger ? AskAnswer.help : AskAnswer.fine, at)
        ..fromApp = true
        ..proven = proven
        ..lat = r.lat
        ..lon = r.lon;
    }
  }
  return changed;
}
