import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../household/household_store.dart';
import '../readiness/readiness_models.dart';
import '../readiness/readiness_store.dart';

/// One line of the built-in plan or kit.
class PlanItem {
  final String id;
  final String text;

  /// Goes off or runs down, so it can have a "check again" date.
  final bool expires;

  /// Names an illness. Shared only when the person says so.
  final bool health;

  const PlanItem(this.id, this.text,
      {this.expires = false, this.health = false});
}

// Digits in both scripts. The space matters: "3.5 litres" is no list number.
final _marker =
    RegExp(r'^(?:•\s*|[-*–]\s+|[0-9\u09E6-\u09EF]{1,2}[.)\u0964]\s+)');

/// [text] without its bullet or number: the tick box takes that place.
String bareLine(String text) => text.trim().replaceFirst(_marker, '');

/// One line a model wrote. A line that is no list entry, such as a heading,
/// has no tick box.
class AiLine {
  final String text;
  final bool tick;
  final bool done;

  const AiLine(this.text, {this.tick = true, this.done = false});

  Map<String, dynamic> toJson() => {'text': text, 'tick': tick, 'done': done};

  static List<AiLine> listFrom(Object? j) => [
        if (j is List)
          for (final l in j)
            if (l is Map && l['text'] is String)
              AiLine(l['text'] as String,
                  tick: l['tick'] != false, done: l['done'] == true),
      ];

  /// What the model answered, line by line. A line that [old] had with the
  /// same words keeps its tick.
  static List<AiLine> parse(String raw, List<AiLine> old) {
    final ticked = {
      for (final l in old)
        if (l.done) l.text,
    };
    final rows = [
      for (final line in raw.split('\n'))
        line.replaceAll('**', '').replaceFirst(RegExp(r'^\s*#+'), '').trim(),
    ].where((l) => l.contains(RegExp(r'[^\s\-_*=]')));
    final hasList = rows.any((l) => l.startsWith(_marker));
    return [
      for (final l in rows)
        AiLine(bareLine(l),
            tick: !hasList || l.startsWith(_marker),
            done: ticked.contains(bareLine(l))),
    ];
  }
}

/// The family's one saved plan and kit.
///
/// The built-in lines are not stored: they are worked out from the household,
/// so they are always in the reader's language and right for the family. What
/// is stored is which lines there were, the ticks, the dates and the model's
/// text. A line that is also on the readiness list keeps its tick there.
class OurPlan {
  /// Null until the first plan is made.
  final DateTime? madeAt;

  /// How many people the amounts were for.
  final int people;

  /// Ids of the built-in lines.
  final Set<String> items;
  final Set<String> done;
  final Map<String, DateTime> checkAgain;
  final List<AiLine> aiSteps;
  final List<AiLine> aiKit;

  const OurPlan({
    this.madeAt,
    this.people = 0,
    this.items = const {},
    this.done = const {},
    this.checkAgain = const {},
    this.aiSteps = const [],
    this.aiKit = const [],
  });

  static const empty = OurPlan();

  OurPlan copyWith({
    DateTime? madeAt,
    int? people,
    Set<String>? items,
    Set<String>? done,
    Map<String, DateTime>? checkAgain,
    List<AiLine>? aiSteps,
    List<AiLine>? aiKit,
  }) =>
      OurPlan(
        madeAt: madeAt ?? this.madeAt,
        people: people ?? this.people,
        items: items ?? this.items,
        done: done ?? this.done,
        checkAgain: checkAgain ?? this.checkAgain,
        aiSteps: aiSteps ?? this.aiSteps,
        aiKit: aiKit ?? this.aiKit,
      );

  OurPlan toggled(String id) => copyWith(
      done: done.contains(id) ? done.difference({id}) : {...done, id});

  /// With a new date for [id], or none.
  OurPlan checking(String id, DateTime? on) =>
      copyWith(checkAgain: {...checkAgain}
        ..remove(id)
        ..addAll({id: ?on}));

  /// Lines whose date has come.
  Set<String> due(DateTime now) => {
        for (final e in checkAgain.entries)
          if (items.contains(e.key) && !e.value.isAfter(now)) e.key,
      };

  Map<String, dynamic> toJson() => {
        'madeAt': madeAt?.toIso8601String(),
        'people': people,
        'items': items.toList(),
        'done': done.toList(),
        'checkAgain':
            checkAgain.map((k, v) => MapEntry(k, v.toIso8601String())),
        'aiSteps': aiSteps.map((l) => l.toJson()).toList(),
        'aiKit': aiKit.map((l) => l.toJson()).toList(),
      };

  /// Never throws. What cannot be read is left out.
  factory OurPlan.decode(String? raw) {
    Object? j;
    try {
      j = jsonDecode(raw ?? '');
    } on FormatException {
      return empty;
    }
    if (j is! Map) return empty;
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    Set<String> ids(Object? v) =>
        v is List ? v.whereType<String>().toSet() : const {};
    final dates = j['checkAgain'];
    final people = j['people'];
    return OurPlan(
      madeAt: date(j['madeAt']),
      people: people is int ? people : 0,
      items: ids(j['items']),
      done: ids(j['done']),
      checkAgain: {
        if (dates is Map)
          for (final e in dates.entries) '${e.key}': ?date(e.value),
      },
      aiSteps: AiLine.listFrom(j['aiSteps']),
      aiKit: AiLine.listFrom(j['aiKit']),
    );
  }
}

/// How ready the family is, as one number: the readiness list and the lines
/// of the plan and kit together, each thing counted once.
({int done, int total}) readyCount(
    List<ReadinessItem> list, ReadinessState ticks, OurPlan plan) {
  final listed = {for (final i in list) i.id};
  final all = {...listed, ...plan.items};
  final done = all.where((id) =>
      listed.contains(id) ? ticks.isChecked(id) : plan.done.contains(id));
  return (done: done.length, total: all.length);
}

/// Keeps [OurPlan] next to the household, encrypted the same way.
class PlanStore {
  /// Ticks after every save.
  static final changes = ValueNotifier<int>(0);

  /// Any failure gives an empty plan.
  static Future<OurPlan> load() async {
    try {
      return OurPlan.decode(await HouseholdStore.readPlan());
    } catch (_) {
      return OurPlan.empty;
    }
  }

  /// Read, change, write. False when it could not be saved.
  static Future<bool> update(OurPlan Function(OurPlan) change) async {
    final saved = await HouseholdStore.updatePlan(
        (raw) => jsonEncode(change(OurPlan.decode(raw)).toJson()));
    if (saved) changes.value++;
    return saved;
  }

  /// Makes the plan, or fits it to a family that has changed. Ticks stay. The
  /// exception is water and food when there are more people than before: that
  /// amount is no longer in the house.
  static Future<bool> make(int people, Set<String> items) async {
    var more = false;
    final saved = await update((p) {
      more = p.madeAt != null && people > p.people;
      return p.copyWith(madeAt: DateTime.now(), people: people, items: items);
    });
    if (saved && more) await ReadinessStore.uncheck({'water', 'dry_food'});
    return saved;
  }
}
