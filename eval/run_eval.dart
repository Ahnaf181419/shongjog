// Measures the app's own offline search (lib/rag) on a set of questions.
//
//   dart run eval/run_eval.dart eval/dev_set.json --misses
//
// Tune on dev_set.json only. test_set.json is held out: run it to report,
// never to adjust the search or the word lists.
import 'dart:convert';
import 'dart:io';

import 'package:shongjog/rag/keyword_retriever.dart';
import 'package:shongjog/rag/search_words.dart';
import 'package:shongjog/rag/types.dart';

/// The corpus topic each first-aid card belongs to, where one exists. Other
/// cards (earthquake, fire, ...) are their own topic.
const cardTopics = {
  'shelter': 'cyclone',
  'flood': 'cyclone',
  'cyclone_tornado': 'cyclone',
  'heatwave': 'heat',
  'cold_wave': 'cold',
  'choking': 'cpr',
  'recovery_position': 'cpr',
  'burn': 'bleeding',
};

String topicOf(Chunk c) =>
    c.isCard ? cardTopics[c.cardId] ?? c.cardId! : c.topic;

KeywordRetriever realSearch({bool cards = true}) {
  String read(String name) => File('assets/data/$name').readAsStringSync();
  return KeywordRetriever(
    chunks: [
      ...parseCorpus(read('corpus.json')),
      if (cards) ...parseCards(read('cards.json')),
    ],
    words: SearchWords.parse(read('search_words.json')),
  );
}

class EvalResult {
  int asked = 0, first = 0, topThree = 0, offTopic = 0, refused = 0;
  final misses = <String>[];

  @override
  String toString() =>
      'right first $first/$asked, '
      'in top three $topThree/$asked, off-topic refused $refused/$offTopic';
}

EvalResult evaluate(KeywordRetriever search, String setPath) {
  final r = EvalResult();
  final set = jsonDecode(File(setPath).readAsStringSync()) as List;
  for (final q in set.cast<Map<String, dynamic>>()) {
    final expected = q['expected_topic'] as String?;
    final hits = search.topK(q['query'] as String);
    final topics = [for (final h in hits) topicOf(h.chunk)];
    void miss() => r.misses.add(
      '${q['id']} want ${expected ?? 'nothing'}, got '
      '${[for (final h in hits) '${h.chunk.id} ${h.score.toStringAsFixed(1)}']}'
      ' | ${q['query']}',
    );
    if (expected == null) {
      r.offTopic++;
      hits.isEmpty ? r.refused++ : miss();
      continue;
    }
    r.asked++;
    if (topics.contains(expected)) r.topThree++;
    topics.isNotEmpty && topics.first == expected ? r.first++ : miss();
  }
  return r;
}

void main(List<String> args) {
  final path = args.firstWhere(
    (a) => !a.startsWith('--'),
    orElse: () => 'eval/dev_set.json',
  );
  final all = evaluate(realSearch(), path);
  stdout
    ..writeln(path)
    ..writeln('passages and cards: $all')
    ..writeln(
      'passages only:      ${evaluate(realSearch(cards: false), path)}',
    );
  if (args.contains('--misses')) all.misses.forEach(stdout.writeln);
}
