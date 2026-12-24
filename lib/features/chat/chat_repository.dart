import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import '../../knowledge/kb_loader.dart';
import '../../rag/answer_text.dart';
import '../../rag/embedding_retriever.dart';
import '../../rag/prompt_builder.dart';
import '../../rag/rumour_checker.dart';
import '../../rag/types.dart';
import '../../rag/urgency_classifier.dart';
import '../cloud_ai/cloud_ai_service.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../rag/persona_loader.dart';
import '../shelter/shelter_intent_detector.dart';
import '../shelter/shelter_model.dart';
import '../shelter/shelter_tool_dispatcher.dart';
import '../shelter/shelter_tool_result_formatter.dart';
import 'local_llm.dart';

/// Text the app can vouch for: a sourced passage or a first-aid card, word
/// for word.
class VerifiedAnswer {
  VerifiedAnswer.of(Chunk chunk, String localeCode)
      : text = chunk.displayText(localeCode),
        title = chunk.displayTitle(localeCode),
        source = chunk.isCard ? null : chunk.source,
        cardId = chunk.cardId;

  final String text;

  /// The card's title; empty for a passage.
  final String title;

  /// Who published the passage. Null for a first-aid card: cards have no
  /// source on record, and the screen must not suggest one.
  final String? source;

  /// Set when [text] is a first-aid card, so the screen can open it.
  final String? cardId;

  bool get isCard => cardId != null;

  /// What to call it in a list: the title, or the words a passage puts
  /// before its first colon.
  String get heading => title.isNotEmpty ? title : text.split(':').first;
}

enum AiState {
  /// No AI text, and none is being written.
  none,
  writing,
  done,

  /// The connection or the length limit cut it short; [ChatAnswer.ai] holds
  /// the complete sentences received until then. Say so: what is missing may
  /// be the warning.
  cut,
}

/// What the screen shows for one question, from top to bottom: 999 first if
/// [emergency], then [verified] (or "not in the verified information" if
/// [notFound]), then [shelters], then [ai] with its AI label.
class ChatAnswer {
  const ChatAnswer({
    this.emergency = false,
    this.verified,
    this.others = const [],
    this.about,
    this.looking = false,
    this.noPosition = false,
    this.shelters,
    this.ai = '',
    this.aiPath,
    this.aiState = AiState.none,
  });

  final bool emergency;
  final VerifiedAnswer? verified;

  /// Up to two more verified texts that also match, for "did you mean". The
  /// search does not always put the right one first.
  final List<VerifiedAnswer> others;

  /// The earlier question [verified] belongs to, when this one says nothing by
  /// itself ("how much for a child?"). Show it, so that the person sees when
  /// it is not what they meant.
  final String? about;

  /// Waiting for the phone's position, to rank the shelters.
  final bool looking;

  /// Shelters were asked for but the phone does not know where it is.
  final bool noPosition;

  /// The nearest shelters, computed on the phone. Null unless asked for.
  final String? shelters;

  /// Written by AI. Never carries a source badge.
  final String ai;
  final GenerationPath? aiPath;
  final AiState aiState;

  /// Show `answerNotFound`, the 999 button and the way to the cards.
  bool get notFound =>
      verified == null && shelters == null && !looking && !noPosition;

  ChatAnswer _with({
    bool looking = false,
    bool noPosition = false,
    String? shelters,
    String? ai,
    GenerationPath? aiPath,
    AiState? aiState,
  }) =>
      ChatAnswer(
        emergency: emergency,
        verified: verified,
        others: others,
        about: about,
        looking: looking,
        noPosition: noPosition,
        shelters: shelters ?? this.shelters,
        ai: ai ?? this.ai,
        aiPath: aiPath ?? this.aiPath,
        aiState: aiState ?? this.aiState,
      );
}

/// Answers one question. The verified text comes first and needs nothing but
/// the phone; AI text may follow under it.
///
/// AI order: cloud when online (faster and better), otherwise the on-device
/// model. AI is only asked when there is verified text to work from, or when
/// the question is clearly small talk. A health question the app has no
/// verified text for gets no AI advice.
class ChatRepository {
  final KnowledgeBase kb;

  /// The on-device LLM contract (see [LocalLlm]). In production this is
  /// [modelManager] (which `implements LocalLlm` via duck typing on the
  /// three members `isReady`, `isAnyOnDisk`, `generate`); in tests it
  /// is a 30-line fake. Either way the repository never depends on
  /// ModelManager's larger surface (download state, variant switching,
  /// ChangeNotifier plumbing).
  final LocalLlm? model;

  final CloudAiService? cloudAi;

  /// Optional semantic retriever (EmbeddingGemma 300M). When null — or
  /// when it fails at runtime — retrieval is keyword-only, exactly as
  /// before this seam existed.
  final EmbeddingRetriever? embedding;

  /// Optional shelter list for the conversational shelter-search feature
  /// (Option 1 in docs/AI-MAP-FEATURES.md). When null, shelter-intent
  /// queries fall through to the normal RAG path.
  final FutureOr<List<Shelter>> Function()? shelterProvider;

  /// Optional user-location provider for shelter ranking. Returns the
  /// user's GPS as a `(lat, lon)` record, or null when unavailable.
  final Future<({double lat, double lon})?> Function()? userLocationProvider;

  /// Household facts for the personalized prompt block (plan §2.3).
  /// Defaults to the SharedPreferences store; injectable for tests. A
  /// load failure degrades to "no block" — the offline path must never
  /// wait on it.
  final Future<HouseholdProfile> Function()? householdProvider;

  ChatRepository({
    required this.kb,
    this.model,
    this.cloudAi,
    this.embedding,
    this.shelterProvider,
    this.userLocationProvider,
    this.householdProvider,
  });


  /// The answer to [query], updated as more of it arrives. The first event
  /// comes from the phone alone, before any network, model or GPS. The stream
  /// closes when nothing more will come.
  ///
  /// Stop = cancel the subscription. That ends the cloud request or the
  /// on-device generation; the last event stays valid.
  Stream<ChatAnswer> answer(
    Locale? locale,
    String query, {
    List<ChatTurn> history = const [],
  }) {
    final stop = Completer<void>();
    // Not an async* generator: one that waits on a dead connection cannot be
    // cancelled.
    late final StreamController<ChatAnswer> out;
    out = StreamController<ChatAnswer>(
      onListen: () async {
        try {
          await _answer(locale, query, history, out.add, stop);
        } catch (e) {
          debugPrint('[ChatRepo] AI part failed: ${e.runtimeType}');
        } finally {
          unawaited(out.close());
        }
      },
      onCancel: () {
        if (!stop.isCompleted) stop.complete();
      },
    );
    return out.stream;
  }

  Future<void> _answer(
    Locale? locale,
    String query,
    List<ChatTurn> history,
    void Function(ChatAnswer) emit,
    Completer<void> stop,
  ) async {
    final localeCode = locale?.languageCode ?? 'bn';
    final (:hits, :about) = _search(query, history);
    final forShelter = ShelterIntentDetector.isShelterQuery(query);
    final found = [for (final h in hits) VerifiedAnswer.of(h.chunk, localeCode)];
    var answer = ChatAnswer(
      emergency:
          UrgencyClassifier.classify(query).level == UrgencyLevel.critical ||
              kb.keywordRetriever.isEmergency(query),
      verified: found.firstOrNull,
      others: found.skip(1).toList(),
      about: about,
      looking: forShelter &&
          shelterProvider != null &&
          userLocationProvider != null,
    );
    void show(ChatAnswer next) {
      answer = next;
      if (!stop.isCompleted) emit(next);
    }

    show(answer);

    // Never AI for this one: it would make shelters up.
    if (forShelter) {
      if (!answer.looking) return;
      final shelters = await _nearestShelters(query, localeCode);
      show(answer._with(shelters: shelters, noPosition: shelters == null));
      return;
    }
    if (hits.isEmpty && !kb.keywordRetriever.isSmallTalk(query)) return;

    final persona = await loadPersona(locale?.languageCode);
    final household = await _loadHousehold();
    final context = await _aiContext(query, hits, localeCode);
    final guard = hits.isEmpty ? kNotVerifiedGuard : kVerifiedShownGuard;

    if (cloudAi != null && !stop.isCompleted && await cloudAi!.isOnline) {
      show(answer._with(aiPath: GenerationPath.cloud, aiState: AiState.writing));
      var cut = false;
      try {
        final message = buildUserMessage(
          query: query,
          hits: context,
          persona: persona,
          localeCode: localeCode,
          household: await _cloudMayUseHousehold() ? household : null,
        );
        final text = await cloudAi!.generateWithHistory(
          userMessage: '$guard\n\n$message',
          history: history,
          locale: locale?.languageCode,
          abort: stop.future,
          onCut: () => cut = true,
          onText: (soFar) {
            // A second model starts again from nothing. What can be read
            // stays until there is more.
            final text = completeSentences(soFar);
            if (text.length > answer.ai.length) show(answer._with(ai: text));
          },
        );
        show(answer._with(
            ai: text, aiState: cut ? AiState.cut : AiState.done));
        return;
      } catch (e) {
        debugPrint('[ChatRepo] cloud failed: ${e.runtimeType}');
        if (answer.ai.isNotEmpty) {
          show(answer._with(aiState: AiState.cut));
          return;
        }
      }
    }

    final llm = model;
    if (llm != null &&
        !stop.isCompleted &&
        (llm.isReady || await llm.isAnyOnDisk())) {
      show(
          answer._with(aiPath: GenerationPath.device, aiState: AiState.writing));
      final isRumour =
          await isRumourQuery(query, locale: locale?.languageCode);
      final prompt = isRumour
          ? buildRumourCheckPrompt(
              query: query, hits: context, history: history, locale: localeCode)
          : buildPrompt(
              query: query,
              hits: context,
              history: history,
              persona: persona,
              localeCode: localeCode,
              household: household,
            );
      final guarded = '$guard\n\n$prompt';
      llm.setThinkingMode(UrgencyClassifier.classify(query).enableThinking);
      try {
        if (stop.isCompleted) return;
        unawaited(stop.future.then((_) => llm.stop(guarded)));
        final raw = await llm.generate(guarded);
        // The engine does not say whether it ran into its length limit, so an
        // unfinished last sentence is dropped. Empty means only control
        // tokens came out.
        final all = truncateAtTurnMarker(raw);
        final text = withoutCutOff(all);
        if (text.trim().isNotEmpty) {
          show(answer._with(
              ai: text, aiState: text == all ? AiState.done : AiState.cut));
          return;
        }
      } catch (e) {
        debugPrint('[ChatRepo] device model failed: ${e.runtimeType}');
      }
    }
    if (answer.aiState == AiState.writing) {
      show(ChatAnswer(
          emergency: answer.emergency,
          verified: answer.verified,
          others: answer.others,
          about: answer.about));
    }
  }

  /// One text for callers that cannot show an answer in parts: the shelters,
  /// else the verified text (at once, AI is not waited for), else that nothing
  /// verified was found, with any AI text after it.
  Future<String> ask(
    Locale? locale,
    String userQuery, {
    List<ChatTurn> history = const [],
    void Function(GenerationPath path)? onPath,
    void Function(String? source)? onSource,
  }) async {
    var last = const ChatAnswer();
    final waitForShelters = ShelterIntentDetector.isShelterQuery(userQuery);
    await for (last in answer(locale, userQuery, history: history)) {
      if (last.verified != null && !waitForShelters) break;
    }
    final verified = last.shelters == null ? last.verified : null;
    onPath?.call(last.notFound
        ? last.aiPath ?? GenerationPath.canned
        : GenerationPath.corpus);
    onSource?.call(verified?.source);
    if (last.shelters != null) return last.shelters!;
    if (verified != null) {
      return [verified.title, verified.text]
          .where((s) => s.isNotEmpty)
          .join('\n');
    }
    final l10n = await AppLocalizations.delegate
        .load(Locale(locale?.languageCode ?? 'bn'));
    return [l10n.answerNotFound, if (last.ai.isNotEmpty) last.ai].join('\n\n');
  }

  /// The passages and cards that answer [query]. "How much for a child?" says
  /// nothing by itself, so a question made only of words the passages know is
  /// tried again together with the one before it. Never when it names a health
  /// problem or a danger of its own: that is a new question.
  ({List<RetrievalHit> hits, String? about}) _search(
      String query, List<ChatTurn> history) {
    final search = kb.keywordRetriever;
    final hits = search.topK(query);
    final before = history.where((t) => t.isUser).lastOrNull?.text;
    if (hits.isNotEmpty ||
        before == null ||
        search.isMedical(query) ||
        !search.knowsAllWords(query)) {
      return (hits: hits, about: null);
    }
    final joined = search.topK('$before $query');
    return (hits: joined, about: joined.isEmpty ? null : before);
  }

  /// Names, ages and illnesses leave the phone only if the user switched it
  /// on in Settings. Any doubt means no.
  static Future<bool> _cloudMayUseHousehold() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(HouseholdStore.prefCloudHousehold) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Any failure means "no household context"; the answer goes on without it.
  Future<HouseholdProfile?> _loadHousehold() async {
    try {
      return await (householdProvider ?? HouseholdStore.load)();
    } catch (e) {
      debugPrint('[ChatRepo] household not loaded: ${e.runtimeType}');
      return null;
    }
  }

  /// What the AI may work from: the verified text the person sees, then up to
  /// two more passages. The embedder, where there is one, only helps to choose
  /// those two; it never decides what is shown as verified.
  Future<List<RetrievalHit>> _aiContext(
      String query, List<RetrievalHit> hits, String localeCode) async {
    final semantic = embedding;
    // The embedding index holds only the Bangla text.
    if (hits.isEmpty || semantic == null || localeCode == 'en') return hits;
    try {
      if (await semantic.ensureIndex()) {
        final shown = hits.first.chunk.id;
        final more = await semantic.topK(query, k: 3);
        if (more.isNotEmpty) {
          return [
            hits.first,
            ...more.where((h) => h.chunk.id != shown).take(2),
          ];
        }
      }
    } catch (e) {
      debugPrint('[ChatRepo] embedder failed, keyword hits only: '
          '${e.runtimeType}');
    }
    return hits;
  }

  /// The nearest shelters as text, ranked in plain Dart. Null when there is
  /// no position or no shelter list to rank.
  Future<String?> _nearestShelters(String query, String localeCode) async {
    try {
      final shelters = await shelterProvider!();
      if (shelters.isEmpty) {
        return ShelterToolResultFormatter.toMessage(const [],
            localeCode: localeCode);
      }
      final pos = await userLocationProvider!();
      if (pos == null) return null;
      final count = ShelterToolDispatcher.parseRequestedCount(query);
      final ranked = ShelterToolDispatcher.dispatch(
        args: count == null ? const {} : {'count': count},
        userLat: pos.lat,
        userLon: pos.lon,
        shelters: shelters,
      );
      if (ranked.isEmpty) return null;
      return ShelterToolResultFormatter.toMessage(ranked,
          localeCode: localeCode);
    } catch (e) {
      debugPrint('[ChatRepo] shelter search failed: ${e.runtimeType}');
      return null;
    }
  }

  /// Clean the raw model output of internal-control tokens that should
  /// never be visible to the user.
  ///
  /// Three classes of artifact are stripped (cut at the EARLIEST
  /// occurrence so a real answer that appears before any of them
  /// survives):
  ///
  /// 1. **`\nUser:` / `<start_of_turn>` / `\nassistant\n`** — turn
  ///    markers. After a valid answer the model emits a second
  ///    turn and rambles; we cut everything from the first marker
  ///    onward. This is what the LiteRT-LM SDK can't fix for us
  ///    (no `stopStrings` API on the .litertlm path).
  ///
  /// 2. **`<|channel|>...<|channel|>` blocks** — LiteRT-LM's
  ///    internal channel tokens. With `enableThinking: true` the
  ///    engine leaks the model's internal "thought" channel into
  ///    the visible response as raw text. The user sees gibberish
  ///    like `<|channel|>thought Thinking<|channel|><|channel|>...`.
  ///    We strip everything from the first channel marker onward.
  ///
  /// 3. **`\nAssistant\b`** — bilingual safety (the model
  ///    reinjects the role marker in Bangla: `\nঅassistent:`).
  ///
  /// Exposed as `static` so the unit test exercises the real
  /// production code path, not a private copy.
  /// Exposed as a public static so it can be called from the shelter
  /// map screen (AI brief row) as well as from unit tests.
  static String truncateAtTurnMarker(String raw) {
    if (raw.isEmpty) return raw;
    // Single regex with alternation so we get the global earliest
    // match in one pass instead of looping.
    final cutPattern = RegExp(
      r'\nUser:' // legacy prompt format
      r'|<start_of_turn>' // SDK chat template
      r'|<\|?channel\|>' // LiteRT-LM thinking channel leak
      r'|\nAssistant\b' // model reinjects role marker (en)
      r'|\n[উA]ssistant:', // bilingual safety
      caseSensitive: false,
    );
    final m = cutPattern.firstMatch(raw);
    final cutAt = m?.start ?? raw.length;
    return raw.substring(0, cutAt).trimRight();
  }
}

/// Which generation path answered a given query.
enum GenerationPath {
  cloud,
  device,
  corpus,
  canned;

  String label(BuildContext context) {
    switch (this) {
      case GenerationPath.cloud:
        return AppLocalizations.of(context).chatPathCloud;
      case GenerationPath.device:
        return AppLocalizations.of(context).chatPathDevice;
      case GenerationPath.corpus:
        return AppLocalizations.of(context).chatPathCorpus;
      case GenerationPath.canned:
        return AppLocalizations.of(context).chatPathCanned;
    }
  }
}
