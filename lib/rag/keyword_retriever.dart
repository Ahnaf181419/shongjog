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

  static final _indexes = Expando<_Index>();
  _Index get _index => _indexes[this] ??= _Index(chunks, _words);
  SearchWords get _words => words ?? SearchWords.empty;

  bool isEmergency(String query) => _words.isEmergency(query);
  bool isMedical(String query) => _words.isMedical(query);
  bool isSmallTalk(String query) => _words.isSmallTalk(query);

  /// True when every subject word of [query] also occurs in the passages.
  /// "How much for a child?" does; "who won the cricket?" does not.
  bool knowsAllWords(String query) =>
      _words.terms(query).every(_index.spread.containsKey);

  /// The best [k] passages, best first.
  List<RetrievalHit> topK(String query, {int k = 3}) {
    if (chunks.isEmpty) return const [];
    return _index.search(_words.terms(query).toSet(), k);
  }
}

class _Index {
  // All numbers here were tuned on eval/dev_set.json, never on test_set.json.
  static const _k1 = 1.2; // how fast repeating a word stops helping
  static const _b = 0.75; // how much long passages are held back
  static const _minScore = 2.0;
  static const _minCover = 0.3; // share of the question a passage must cover
  static const _minCoverWeak = 0.7; // same, when only general words match
  static const _cardFactor = 0.9; // a sourced passage wins a near tie
  static const _missingMeaning = 2.0;
  static const _plainWord = 0.4;
  static const _strayWord = 0.2;
  static const _setting = 0.3;

  final List<Chunk> chunks;
  final SearchWords words;
  final docs = <Map<String, double>>[]; // term -> count, per passage
  final lengths = <double>[];
  final subjects = <Set<String>>[]; // terms of title, topic and keywords
  final spread = <String, int>{}; // term -> number of passages with it
  late final double average;

  _Index(this.chunks, this.words) {
    for (final c in chunks) {
      final counts = <String, double>{};
      final subject = <String>{};
      void add(String text, {bool isSubject = false}) {
        final terms = words.terms(text);
        if (isSubject) subject.addAll(terms);
        for (final t in terms) {
          if (!words.notHere.contains(t)) counts[t] = (counts[t] ?? 0) + 1;
        }
      }

      add(c.text);
      add(c.textEn);
      for (final s in [
        c.title,
        c.titleEn,
        c.topic,
        ...c.keywordsBn,
        ...c.keywordsEn,
      ]) {
        add(s, isSubject: true);
      }
      docs.add(counts);
      subjects.add(subject);
      lengths.add(counts.values.fold(0, (a, b) => a + b));
      for (final t in counts.keys) {
        spread[t] = (spread[t] ?? 0) + 1;
      }
    }
    average = max(1, lengths.fold(0.0, (a, b) => a + b) / chunks.length);
  }

  /// Without word lists there are no meanings to judge by: any shared word
  /// is a match. Only happens if the word list asset cannot be read.
  late final _plain = identical(words, SearchWords.empty);

  bool _isMeaning(String t) => t.startsWith('#');

  double _rarity(String t) {
    final n = spread[t] ?? 0;
    return log(1 + (docs.length - n + 0.5) / (n + 0.5));
  }

  /// How much each word of the question counts, both for finding a passage
  /// and for judging whether that passage covers the question. An unlisted
  /// word nobody wrote about (a name) says little; a listed meaning that no
  /// passage covers (cancer) says the answer is not here.
  Map<String, double> _weights(Set<String> query) {
    final hasNeed = query.any(
      (t) => _isMeaning(t) && !words.setting.contains(t),
    );
    return {
      for (final t in query)
        t:
            _rarity(t) *
            switch ((_isMeaning(t), spread.containsKey(t))) {
              (true, false) => _missingMeaning,
              (true, true) =>
                hasNeed && words.setting.contains(t) ? _setting : 1,
              (false, true) => _plainWord,
              (false, false) => _strayWord,
            },
    };
  }

  List<RetrievalHit> search(Set<String> query, int k) {
    final weights = _weights(query);
    final asked = weights.values.fold(0.0, (a, b) => a + b);
    final hits = <RetrievalHit>[];
    for (var i = 0; i < docs.length; i++) {
      var score = 0.0, covered = 0.0;
      var proven = false, related = false;
      for (final MapEntry(key: t, value: w) in weights.entries) {
        final f = docs[i][t];
        if (f == null) continue;
        covered += w;
        score +=
            w *
            f *
            (_k1 + 1) /
            (f + _k1 * (1 - _b + _b * lengths[i] / average));
        if (!_isMeaning(t)) continue;
        final isSubject = subjects[i].contains(t);
        related |= isSubject;
        // The passage is about this, it does not just mention it.
        proven |= (isSubject || spread[t]! <= 3) && !words.weak.contains(t);
      }
      if (_plain) {
        if (covered == 0) continue;
      } else {
        if (!proven && !related) continue;
        if (covered / asked < (proven ? _minCover : _minCoverWeak)) continue;
        if (score < _minScore) continue;
      }
      hits.add(
        RetrievalHit(chunks[i], chunks[i].isCard ? score * _cardFactor : score),
      );
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(k).toList();
  }
}
