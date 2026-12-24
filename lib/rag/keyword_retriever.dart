import 'dart:math';

import 'search_words.dart';
import 'types.dart';

/// Offline search over the verified passages and the first-aid cards (BM25).
///
/// Both languages of every passage are indexed, so a question in Bangla,
/// English or Banglish finds the same text. Returns nothing when no passage
/// is really about the question: an honest "not here" is safer than the
/// least bad match.
class KeywordRetriever {
  final List<Chunk> chunks;

  /// Null means no word lists: plain word matching only.
  final SearchWords? words;

  const KeywordRetriever({required this.chunks, this.words});

  static final _indexes = Expando<SearchIndex>();
  SearchIndex get _index => _indexes[this] ??= SearchIndex(chunks, _words);
  SearchWords get _words => words ?? SearchWords.empty;

  bool isEmergency(String query) => _words.isEmergency(query);
  bool isMedical(String query) => _words.isMedical(query);

  /// True when every subject word of [query] also occurs in the passages.
  /// "How much for a child?" does; "who won the cricket?" does not.
  bool knowsAllWords(String query) =>
      _words.terms(query).every(_index.spread.containsKey);

  double cover(String q, Chunk c) => _index.cover(_words.terms(q).toSet(), c);
  /// The best [k] passages, best first.
  List<RetrievalHit> topK(String query, {int k = 3}) {
    if (chunks.isEmpty) return const [];
    return _index.search(_words.terms(query).toSet(), k);
  }
}

class SearchIndex {
  SearchIndex(this.chunks, SearchWords words)
      : listed = words != SearchWords.empty, weak = words.weak {
    for (final c in chunks) {
      final counts = <String, double>{};
      void add(String text, double weight) {
        for (final t in words.terms(text)) {
          if (words.notHere.contains(t)) continue;
          counts[t] = (counts[t] ?? 0) + weight;
        }
      }

      add(c.text, 1);
      add(c.textEn, 1);
      final subject = [c.title, c.titleEn, c.topic, ...c.keywordsBn, ...c.keywordsEn];
      for (final s in subject) {
        add(s, kSubjectWeight);
      }
      docs.add(counts);
      lengths.add(counts.values.fold(0, (a, b) => a + b));
      subjects.add({for (final s in subject) ...words.terms(s)});
      for (final t in counts.keys) {
        spread[t] = (spread[t] ?? 0) + 1;
      }
    }
    average = lengths.isEmpty ? 1 : lengths.reduce((a, b) => a + b) / lengths.length;
  }

  // Tuned on eval/dev_set.json.
  static double kSubjectWeight = 1;
  static double k1 = 1.2;
  static double b = 0.5;
  static double minCover = 0.38;
  static double minScore = 2;
  static double cardFactor = 0.9;

  final List<Chunk> chunks;
  final bool listed;
  final Set<String> weak;
  static double weakCover = 0.8;
  final docs = <Map<String, double>>[];
  final lengths = <double>[];
  final subjects = <Set<String>>[];
  final spread = <String, int>{}; // term -> number of passages with it
  late final double average;

  double _rarity(String t) {
    final n = spread[t] ?? 0;
    return log(1 + (docs.length - n + 0.5) / (n + 0.5));
  }

  static double strayWord = 0.35;
  static double missingMeaning = 2;

  /// How much of the question a passage must cover. An unlisted word nobody
  /// wrote about ("yesterday", a name) says little; a listed meaning that no
  /// passage covers (cancer, stroke) says the answer is not here.
  static double plainWord = 0.4;
  double _weight(String t) => spread.containsKey(t)
      ? (t.startsWith('#') ? _rarity(t) : _rarity(t) * plainWord)
      : _rarity(t) * (t.startsWith('#') ? missingMeaning : strayWord);

  double cover(Set<String> q, Chunk c) { final d = docs[chunks.indexOf(c)]; return q.where(d.containsKey).fold(0.0, (s, t) => s + _weight(t)) / q.fold(0.0, (s, t) => s + _weight(t)); }
  List<RetrievalHit> search(Set<String> query, int k) {
    final asked = query.fold(0.0, (sum, t) => sum + _weight(t));
    final hits = <RetrievalHit>[];
    for (var i = 0; i < docs.length; i++) {
      var score = 0.0, covered = 0.0, subject = 0.0, strong = false;
      for (final t in query) {
        final f = docs[i][t];
        if (f == null) continue;
        final r = _rarity(t);
        covered += _weight(t);
        if (subjects[i].contains(t) && (!listed || t.startsWith('#'))) subject += r;
        if (subjects[i].contains(t) && (!listed || (t.startsWith('#') && !weak.contains(t)))) strong = true;
        score += (t.startsWith('#') ? r : r * plainWord) * f * (k1 + 1) / (f + k1 * (1 - b + b * lengths[i] / average));
      }
      if (subject == 0) continue;
      if (covered / asked < (strong ? minCover : weakCover) || score < minScore) continue;
      hits.add(RetrievalHit(chunks[i], chunks[i].isCard ? score * cardFactor : score));
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(k).toList();
  }
}
