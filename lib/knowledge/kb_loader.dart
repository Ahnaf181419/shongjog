import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;

import '../rag/keyword_retriever.dart';
import '../rag/search_words.dart';
import '../rag/types.dart';

/// The verified passages and the search over them, all from bundled assets,
/// so answers work in airplane mode from the first launch.
class KnowledgeBase {
  /// The sourced passages only; cards are found through [keywordRetriever].
  final List<Chunk> chunks;
  final KeywordRetriever keywordRetriever;

  const KnowledgeBase({required this.chunks, required this.keywordRetriever});

  /// Throws only when the passages themselves cannot be read. Without the
  /// cards or the word lists the search is poorer but still works.
  static Future<KnowledgeBase> load() async {
    final chunks =
        parseCorpus(await rootBundle.loadString('assets/data/corpus.json'));
    var cards = const <Chunk>[];
    try {
      cards = parseCards(await rootBundle.loadString('assets/data/cards.json'));
    } catch (e) {
      debugPrint('KB: cards not searchable: $e');
    }
    SearchWords? words;
    try {
      words = SearchWords.parse(
          await rootBundle.loadString('assets/data/search_words.json'));
    } catch (e) {
      debugPrint('KB: no word lists, plain word search only: $e');
    }
    return KnowledgeBase(
      chunks: chunks,
      keywordRetriever:
          KeywordRetriever(chunks: [...chunks, ...cards], words: words),
    );
  }
}
