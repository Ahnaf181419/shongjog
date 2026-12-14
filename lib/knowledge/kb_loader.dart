import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint, kReleaseMode;
import 'package:flutter/services.dart' show rootBundle;

import '../rag/keyword_retriever.dart';
import '../rag/retriever.dart';
import '../rag/types.dart';

/// In-memory handle to the loaded on-device knowledge base.
///
/// Loads `assets/data/corpus.json` (the verified Bangla chunks) and
/// `assets/kb/vectors.bin` (the float32 [N, 768] L2-normalized embeddings
/// produced by `tools/build_kb.py`). Both ship inside the APK so the KB is
/// present in airplane mode with no first-run network step
/// (docs/architecture.md §6).
///
/// The [keywordRetriever] is always available. The [cosineRetriever] is
/// nullable because it requires vectors.bin (present after build_kb.py runs).
class KnowledgeBase {
  final List<Chunk> chunks;
  final KeywordRetriever keywordRetriever;
  final BruteForceRetriever? cosineRetriever;

  const KnowledgeBase({
    required this.chunks,
    required this.keywordRetriever,
    this.cosineRetriever,
  });

  /// Load the KB from the bundled assets.
  ///
  /// If vectors.bin is missing or fails to load, only the keyword retriever
  /// is available (graceful degradation).
  static Future<KnowledgeBase> load() async {
    final jsonStr = await rootBundle.loadString('assets/data/corpus.json');
    final chunks = parseCorpus(jsonStr);

    BruteForceRetriever? cosine;
    try {
      final raw = await rootBundle.load('assets/kb/vectors.bin');
      final vectors = raw.buffer.asFloat32List();

      // The corpus and the vectors live in DIFFERENT asset directories
      // (assets/data/ and assets/kb/), so they can be changed independently —
      // editing the corpus without re-running tools/build_kb.py leaves
      // vectors[i] describing a chunk that is no longer chunks[i].
      //
      // BruteForceRetriever derives its dimension as vectors.length ~/
      // chunks.length, so a mismatch does not throw: it silently produces a
      // wrong dimension and scores every query against misaligned rows. Its
      // own dimension assert is debug-only, so a release build would answer
      // emergency questions from the wrong passages with no error anywhere.
      //
      // meta.json is the build manifest for exactly this pair; honour it.
      final meta = jsonDecode(
        await rootBundle.loadString('assets/kb/meta.json'),
      ) as Map<String, dynamic>;
      final expectedChunks = meta['num_chunks'] as int?;
      final dim = meta['embedding_dim'] as int?;

      if (expectedChunks != null && expectedChunks != chunks.length) {
        throw StateError(
          'KB mismatch: meta.json records $expectedChunks chunks but '
          'assets/data/corpus.json holds ${chunks.length}. '
          'Re-run tools/build_kb.py.',
        );
      }
      if (dim != null && vectors.length != chunks.length * dim) {
        throw StateError(
          'KB mismatch: vectors.bin holds ${vectors.length} floats, expected '
          '${chunks.length} x $dim = ${chunks.length * dim}. '
          'Re-run tools/build_kb.py.',
        );
      }

      cosine = BruteForceRetriever(chunks: chunks, vectors: vectors);
    } catch (e) {
      // Degrading to keyword-only is correct and already the documented
      // behaviour when vectors.bin is absent. A MISALIGNED index degrades the
      // same way rather than answering from the wrong chunk.
      if (!kReleaseMode) debugPrint('KB: cosine retriever unavailable — $e');
    }

    return KnowledgeBase(
      chunks: chunks,
      keywordRetriever: KeywordRetriever(chunks: chunks),
      cosineRetriever: cosine,
    );
  }
}