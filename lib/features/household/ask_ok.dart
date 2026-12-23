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
  });

  /// The report id of the question in the SMS queue.
  String id;
  final String name;
  final String phone;
  DateTime at;

  /// The radio confirmed the question.
  bool sent = false;

  /// The phone's SMS app was opened instead: nobody knows whether it went.
  bool handedOff = false;

  AskAnswer? answer;
  DateTime? answeredAt;

  /// The answer came through the app, where nothing proves who wrote it.
  bool fromApp = false;
  double? lat;
  double? lon;

  /// Reports already used, so that correcting an answer by hand holds.
  final Set<String> seen = {};

  bool get needsHelp => answer == AskAnswer.help;

  void set(AskAnswer? value, DateTime when) {
    answer = value;
    answeredAt = value == null ? null : when;
    fromApp = false;
    lat = lon = null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'at': at.toIso8601String(),
        'sent': sent,
        'handedOff': handedOff,
        'answer': answer?.name,
        'answeredAt': answeredAt?.toIso8601String(),
        'fromApp': fromApp,
        'lat': lat,
        'lon': lon,
        'seen': seen.toList(),
      };

  factory Ask.fromJson(Map<String, dynamic> j) => Ask(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String,
        at: DateTime.parse(j['at'] as String),
      )
        ..sent = j['sent'] as bool
        ..handedOff = j['handedOff'] as bool
        ..answer = AskAnswer.values.asNameMap()[j['answer']]
        ..answeredAt = DateTime.tryParse(j['answeredAt'] as String? ?? '')
        ..fromApp = j['fromApp'] as bool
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
      return stillKept(asks, now ?? DateTime.now());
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
    final next = Ask(id: id, name: p.name, phone: p.phone, at: now);
    if (before != null && before.needsHelp) {
      next
        ..answer = before.answer
        ..answeredAt = before.answeredAt
        ..fromApp = before.fromApp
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
    if (phone.isEmpty) continue;
    if (out.any((a) => phoneKey(a.phone) == phoneKey(phone))) continue;
    final (:proven, :claimed) = newsAbout(m, reports);
    final r = [?claimed, ?proven].where((r) => r.isDanger).firstOrNull;
    if (r == null || now.difference(r.timestamp) >= AskStore.keep) continue;
    // Just before the report, which then counts as the answer.
    out.add(Ask(
        id: r.id,
        name: m.name.trim(),
        phone: phone,
        at: r.timestamp.subtract(const Duration(milliseconds: 1)))
      ..sent = true);
  }
  return out;
}

/// Fill in answers from statuses that came in through the app. True when
/// something changed. [keys] are the family's signing keys by [phoneKey].
///
/// Anyone nearby can forge a mesh report, so it may raise an alarm but not
/// call one off: a mesh "safe" replaces "needs help" only when that person's
/// own phone signed it.
bool fillFromReports(List<Ask> asks, Iterable<SafetyReport> reports,
    {Map<String, String> keys = const {}}) {
  var changed = false;
  for (final r in reports) {
    final key = phoneKey(r.userPhone);
    // Whose key signed it counts for more than whose number is in it.
    final signers = [
      if (r.signedBy != null)
        for (final a in asks)
          if (keys[phoneKey(a.phone)] == r.signedBy) a,
    ];
    var who = [
      if (signers.isNotEmpty)
        ...signers
      else if (key.isNotEmpty)
        for (final a in asks)
          if (phoneKey(a.phone) == key) a,
    ];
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
      // Only news since the question. "Safe" must also be newer than the
      // answer we have; "danger" counts even when it was held up on the way.
      final since = r.isDanger ? a.at : a.answeredAt ?? a.at;
      if (!r.timestamp.isAfter(since)) continue;
      if (a.needsHelp && !r.isDanger && r.viaMesh && signers.isEmpty) continue;
      if (!a.seen.add(r.id)) continue;
      a
        ..set(r.isDanger ? AskAnswer.help : AskAnswer.fine, r.timestamp)
        ..fromApp = true
        ..lat = r.lat
        ..lon = r.lon;
      changed = true;
    }
  }
  return changed;
}
