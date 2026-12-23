import 'dart:convert';

import '../../core/text_loader.dart';

const _kAssetPath = 'assets/data/readiness.json';

/// Bangladesh's two cyclone seasons: pre-monsoon (Mar–May) and
/// post-monsoon (Sep–Nov).
///
/// Deliberately a second copy of `_cycloneSeasonMonths` in
/// `core/threat_state_service.dart`, which is library-private and may
/// not be modified from here. Keep the two in step: this one only picks
/// the card's tone/headline, the other one escalates the threat level.
const Set<int> cycloneSeasonMonths = {3, 4, 5, 9, 10, 11};

/// One line of the cyclone-season checklist — a short imperative title
/// plus a one-line reason, so a low-literacy user (and the weekly spoken
/// tip) gets the *why*, not just a task.
class ReadinessItem {
  final String id;
  final String title;
  final String why;

  const ReadinessItem({
    required this.id,
    required this.title,
    required this.why,
  });

  /// Tolerant decode: an entry missing a field degrades to an empty
  /// string rather than throwing, because one bad row must not blank the
  /// whole checklist on Home.
  factory ReadinessItem.fromJson(Map<String, dynamic> j) => ReadinessItem(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        why: j['why'] as String? ?? '',
      );
}

/// The bilingual checklist bundle plus the three labels the card needs.
/// All Bangla lives in `assets/data/readiness.json` — the sanctioned
/// content path (`test/lint/no_scattered_bangla_test.dart`) — so this
/// file and the card stay free of Bangla literals.
class ReadinessContent {
  final String title;
  final String seasonActive;
  final String seasonAhead;
  final List<ReadinessItem> items;

  const ReadinessContent({
    this.title = '',
    this.seasonActive = '',
    this.seasonAhead = '',
    this.items = const [],
  });

  static const empty = ReadinessContent();
}

/// Load the checklist for [locale]. Never throws: a missing or corrupt
/// asset degrades to [ReadinessContent.empty], which the card renders as
/// an empty checklist rather than crashing Home.
Future<ReadinessContent> loadReadinessContent(String? locale) =>
    TextLoader.loadJson<ReadinessContent>(
      _kAssetPath,
      (raw, localeCode) {
        try {
          final outer = jsonDecode(raw) as Map<String, dynamic>;
          final block = TextLoader.pickBundle(outer, localeCode);
          return ReadinessContent(
            title: block['title'] as String? ?? '',
            seasonActive: block['seasonActive'] as String? ?? '',
            seasonAhead: block['seasonAhead'] as String? ?? '',
            // whereType skips non-map rows; the id filter drops the ones
            // that would otherwise be uncheckable and inflate the total.
            items: ((block['items'] as List?) ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(ReadinessItem.fromJson)
                .where((i) => i.id.isNotEmpty)
                .toList(growable: false),
          );
        } catch (_) {
          return ReadinessContent.empty;
        }
      },
      locale: locale,
    );

/// Persisted readiness state: which items are checked and when the
/// weekly spoken tip last went out.
///
/// A ring, not a streak (master plan §2.4): there is no daily payoff to
/// lose, so nothing here resets, decays, or punishes a missed day.
class ReadinessState {
  final Set<String> checked;

  /// When a weekly tip was last *spoken*. Null = never.
  final DateTime? lastTipAt;

  const ReadinessState({this.checked = const {}, this.lastTipAt});

  static const empty = ReadinessState();

  /// One tip per week — long enough to stay calm, short enough that the
  /// user meets every item over a season.
  static const Duration tipInterval = Duration(days: 7);

  bool isChecked(String id) => checked.contains(id);

  /// Pure toggle — copies the set so a `const {}` (or a state already
  /// painted) is never mutated underneath its owner.
  ReadinessState toggle(String id) {
    final next = {...checked};
    if (!next.remove(id)) next.add(id);
    return ReadinessState(checked: next, lastTipAt: lastTipAt);
  }

  /// How many of [items] are checked. Counting against the live list —
  /// not `checked.length` — keeps an id left behind by a removed
  /// checklist item from inflating the ring past 100%.
  int doneCount(List<ReadinessItem> items) =>
      items.where((i) => checked.contains(i.id)).length;

  /// Ring fill in 0..1.
  double progress(List<ReadinessItem> items) =>
      items.isEmpty ? 0 : doneCount(items) / items.length;

  /// Whether the weekly tip is due. A timestamp in the future (clock
  /// moved back, or a corrupt write) counts as due so one bad value can
  /// never silence the tip permanently.
  bool isTipDue(DateTime now) {
    final last = lastTipAt;
    if (last == null || last.isAfter(now)) return true;
    return now.difference(last) >= tipInterval;
  }

  /// The item this week's tip speaks: a deterministic rotation by week
  /// index, so every item surfaces once per season and the same week
  /// always says the same thing.
  ReadinessItem? tipItem(List<ReadinessItem> items, DateTime now) {
    if (items.isEmpty) return null;
    final week = now.millisecondsSinceEpoch ~/ tipInterval.inMilliseconds;
    return items[week % items.length];
  }

  Map<String, dynamic> toJson() => {
        'checked': checked.toList(),
        'lastTipAt': lastTipAt?.toIso8601String(),
      };

  /// Tolerant decode: wrong-shaped or unparseable fields are dropped,
  /// never thrown.
  factory ReadinessState.fromJson(Map<String, dynamic> j) => ReadinessState(
        checked:
            ((j['checked'] as List?) ?? const []).whereType<String>().toSet(),
        lastTipAt: j['lastTipAt'] is String
            ? DateTime.tryParse(j['lastTipAt'] as String)
            : null,
      );

  static String encode(ReadinessState s) => jsonEncode(s.toJson());

  /// Never throws: absent, corrupt, or wrong-shape input degrades to
  /// [empty] — same contract as `HouseholdProfile.decode`.
  static ReadinessState decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return ReadinessState.fromJson(decoded);
    } catch (_) {
      // Corrupt JSON — fall through to the empty default.
    }
    return empty;
  }
}
