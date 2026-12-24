import 'dart:convert';

import '../core/bangla_numerals.dart';

/// A verified guidance chunk from the on-device knowledge base.
///
/// Source of truth: docs/architecture.md §7 (data model), docs/corpus.md §3.
class Chunk {
  final String id;
  final String topic;
  final String source;
  final String text;
  final List<String> keywordsBn;
  final String textEn;
  final List<String> keywordsEn;

  /// Set only for a first-aid card, which has a title and NO source.
  final String? cardId;
  final String title;
  final String titleEn;

  bool get isCard => cardId != null;

  const Chunk({
    required this.id,
    required this.topic,
    required this.source,
    required this.text,
    required this.keywordsBn,
    this.textEn = '',
    this.keywordsEn = const [],
    this.cardId,
    this.title = '',
    this.titleEn = '',
  });

  factory Chunk.fromJson(Map<String, dynamic> j) => Chunk(
        id: j['id'] as String,
        topic: j['topic'] as String,
        source: j['source'] as String,
        text: j['text'] as String,
        keywordsBn: (j['keywords_bn'] as List).cast<String>(),
        textEn: j['text_en'] as String? ?? '',
        keywordsEn: ((j['keywords_en'] as List?) ?? const [])
            .cast<String>(),
      );

  /// Returns the locale-appropriate display text for retrieval grounding
  /// and Tier-3 answers.
  String displayText(String localeCode) =>
      localeCode.toLowerCase().startsWith('en') && textEn.isNotEmpty
          ? textEn
          : text;

  /// The card's title in the reader's language; empty for a passage.
  String displayTitle(String localeCode) =>
      localeCode.toLowerCase().startsWith('en') && titleEn.isNotEmpty
          ? titleEn
          : title;

  /// How a prompt names this text. A card never gets a made-up source.
  String get citation => isCard ? 'First-aid card, no source' : source;
}

/// A retrieval result: a chunk plus its cosine similarity score.
class RetrievalHit {
  final Chunk chunk;
  final double score;
  const RetrievalHit(this.chunk, this.score);
}

/// Parse a corpus JSON array string into a list of [Chunk]s.
List<Chunk> parseCorpus(String jsonString) => (jsonDecode(jsonString) as List)
    .map((e) => Chunk.fromJson(e as Map<String, dynamic>))
    .toList(growable: false);

/// The first-aid cards as searchable text, steps word for word and numbered.
List<Chunk> parseCards(String jsonString) {
  final all = jsonDecode(jsonString) as Map<String, dynamic>;
  List<Map<String, dynamic>> side(String locale) =>
      ((all[locale] as Map<String, dynamic>)['cards'] as List)
          .cast<Map<String, dynamic>>();
  String steps(Map<String, dynamic> card, String locale) => [
        for (final (i, s) in (card['steps'] as List).indexed)
          '${numberForLocale(i + 1, locale)}. $s',
      ].join('\n');
  final en = {for (final c in side('en')) c['id']: c};
  return [
    for (final c in side('bn'))
      Chunk(
        id: 'card_${c['id']}',
        cardId: c['id'] as String,
        topic: '',
        source: '',
        title: c['title'] as String,
        titleEn: en[c['id']]?['title'] as String? ?? '',
        text: steps(c, 'bn'),
        textEn: en[c['id']] == null ? '' : steps(en[c['id']]!, 'en'),
        keywordsBn: const [],
      ),
  ];
}

/// A single conversation turn for multi-turn prompts.
class ChatTurn {
  final String text;
  final bool isUser;

  const ChatTurn({required this.text, required this.isUser});
}