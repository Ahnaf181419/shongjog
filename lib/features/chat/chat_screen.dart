import 'dart:async';
import 'dart:math';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../l10n/app_localizations.dart';
import '../../app/main_shell.dart';
import '../../core/quick_location.dart';
import '../../core/api_key_store.dart';
import '../../core/connectivity_provider.dart';
import '../../core/embedder_service.dart';
import '../../core/haptics.dart';
import '../../core/model_manager.dart';
import '../../core/pending_chat_prompt.dart';
import '../../knowledge/kb_loader.dart';
import '../../rag/embedding_retriever.dart';
import '../../rag/keyword_retriever.dart';
import '../../rag/types.dart';
import '../audio/sound_service.dart';
import '../cloud_ai/api_key_ring.dart';
import '../cloud_ai/cloud_ai_service.dart';
import '../privacy/online_choice.dart';
import '../emergency/emergency_sheet.dart';
import '../shelter/shelter_model.dart';
import '../shelter/shelter_repository.dart';
import '../voice/stt_provider.dart';
import '../voice/stt_service.dart';
import '../voice/tts_service.dart';
import 'chat_input.dart';
import 'chat_repository.dart';
import 'chat_store.dart';
import 'message_bubble.dart';

/// Why the microphone gave nothing, in words that say what to do instead.
/// "Try again" is only for causes where trying again can work.
@visibleForTesting
String voiceProblem(
  AppLocalizations l10n,
  SttFailure? failure, {
  required bool missingBangla,
  required bool bangla,
  required bool online,
}) {
  if (missingBangla) return l10n.chatSttNoBangla;
  return switch (failure) {
    SttFailure.languageUnavailable =>
      bangla ? l10n.chatSttNoBangla : l10n.chatSttUnavailable,
    SttFailure.networkRequired => l10n.chatSttNetwork,
    SttFailure.permissionDenied => l10n.chatMicPermission,
    SttFailure.engineUnavailable => l10n.chatSttUnavailable,
    // Offline, many phones report "nothing heard" or no reason at all.
    _ when !online => l10n.chatSttNetwork,
    SttFailure.noMatch => l10n.chatSttNoSpeech,
    _ => l10n.chatTryAgain,
  };
}

/// Chat screen — voice-first Bangla emergency assistant.
///
/// Uses keyword-based RAG retrieval (always offline) to find relevant
/// corpus chunks, then generates an answer via on-device Gemma (preferred,
/// fully offline) or Cloud AI (when online). Falls back to the matched
/// chunk text if no model is available.
///
/// Messages are persisted via [ChatStore] and survive app restarts.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.repository, this.stt});

  /// Tests only: the app builds its own.
  @visibleForTesting
  final ChatRepository? repository;
  @visibleForTesting
  final SttService? stt;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _Msg {
  final String text;
  final bool isUser;
  final bool isThinking;
  final bool isError;
  bool animate;
  final GenerationPath? path;

  /// Who published [text]. Only ever set on text the app took from there.
  final String? source;

  /// [text] is this first-aid card, which can be opened step by step.
  final String? cardId;

  /// The earlier question this belongs to. Not saved.
  final String? about;

  /// Offers the shelter map. Not saved.
  final bool toMap;

  /// Other verified texts that also match. Not saved.
  final List<VerifiedAnswer> others;

  /// The question was about a life in danger: 999 comes before the answer.
  final bool urgent;

  /// Another part of the same answer stands above and already offers 999.
  final bool below;

  /// The person stopped it, or the connection did. Like an error it can be
  /// tried again.
  final bool isStopped;

  /// Stays the same while an answer grows, so that nothing the person opened
  /// closes under their finger.
  final Key key;
  _Msg(this.text, this.isUser,
      {this.isThinking = false,
      this.isError = false,
      this.isStopped = false,
      this.urgent = false,
      this.below = false,
      this.animate = false,
      this.path,
      this.source,
      this.cardId,
      this.about,
      this.toMap = false,
      this.others = const [],
      Key? key})
      : key = key ?? UniqueKey();

  /// Part of the conversation, not a note about how it went.
  bool get isSaid => !isThinking && !isError && !isStopped;
}

class _ChatScreenState extends State<ChatScreen> {
  final List<_Msg> _messages = [];
  final _tts = TtsService();
  late final _stt = widget.stt ?? SttService();
  final _sound = SoundService.instance;
  final _store = ChatStore();
  final _inputKey = GlobalKey<ChatInputState>();
  ChatRepository? _repo;
  bool _busy = false;

  /// The answer being given: its question's number, what came of it so far,
  /// and how many of the newest messages show it.
  int _run = 0;
  ChatAnswer? _answer;
  int _parts = 0;
  StreamSubscription<ChatAnswer>? _sub;
  final _scroll = ScrollController();

  /// Asked before the search was ready.
  String? _early;

  /// What to do with the text the microphone gave, or why it gave none.
  String? _voiceNote;
  bool _listening = false;
  // Bug-fix: the chat screen used to read PendingChatPrompt once
  // during initState, so any prompt requested after the screen was
  // already on screen (the normal case — MainShell caches tabs) was
  // silently dropped. We now subscribe to the notifier so the chat
  // screen reacts for its entire lifetime.
  ValueNotifier<String?>? _pendingPromptNotifier;
  // H10 FIX: must default to false. pref_auto_read requires explicit opt-in.
  // Defaulting true meant TTS could fire on the first answer before
  // SharedPreferences loaded (race window of ~200ms on cold start).
  bool _autoRead = false;
  bool _voiceInputEnabled = true;
  bool _sttReady = false;
  String? _lastQuery;

  /// Cached result of `modelManager.isAnyOnDisk()` evaluated once at
  /// first app-bar build. Used so the chat-screen status chip can
  /// reflect "a model file is here, even if initialize() hasn't run
  /// yet" without triggering disk I/O on every rebuild.
  bool? _hasLocalModelOnDisk;

  /// KB loaded at boot; kept here so an embedder install that happens after
  /// _loadPrefsAndBootstrap() can rebuild ChatRepository without reloading.
  KnowledgeBase? _kb;

  /// Tracks the last embedder service status we wired a repo for, so we
  /// only rebuild when a new embedder appeared (not on every notify).
  EmbedderStatus _wiredEmbedderStatus = EmbedderStatus.unknown;

  @override
  void initState() {
    super.initState();
    ChatStore.cleared.addListener(_onCleared);
    _repo = widget.repository;
    if (_repo != null) return;
    _sound.init();
    // Read the weights while the person is still typing.
    unawaited(modelManager.warmUp());
    _loadPrefsAndBootstrap();
    modelManager.addListener(_onModelManagerChanged);
    embedderService.addListener(_onEmbedderServiceChanged);
  }

  @override
  void dispose() {
    ChatStore.cleared.removeListener(_onCleared);
    unawaited(_sub?.cancel());
    _scroll.dispose();
    modelManager.removeListener(_onModelManagerChanged);
    embedderService.removeListener(_onEmbedderServiceChanged);
    _pendingPromptNotifier?.removeListener(_onPendingPromptChanged);
    _stt.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe to the cross-tab PendingChatPrompt notifier so the
    // chat screen reacts for its entire lifetime, not just the first
    // build. The same call also establishes the dependency on the
    // InheritedNotifier so we get notified if the ancestor itself
    // is swapped out (e.g. during a hot reload).
    final notifier = PendingChatPrompt.of(context)?.notifier;
    if (identical(notifier, _pendingPromptNotifier)) return;
    _pendingPromptNotifier?.removeListener(_onPendingPromptChanged);
    _pendingPromptNotifier = notifier;
    _pendingPromptNotifier?.addListener(_onPendingPromptChanged);
    // Cold-start drain: if a prompt was already queued before this
    // screen was built, consume it now. _loadPrefsAndBootstrap()
    // also drains once the repo is ready, so this is safe to call
    // even when _repo is still null.
    _drainPendingPrompt();
  }

  /// Notifier callback. The InheritedNotifier drives this when any
  /// caller (QuickCardsScreen, HomeScreen, etc.) sets a pending prompt
  /// via `requestPrompt(...)`.
  void _onPendingPromptChanged() {
    _drainPendingPrompt();
  }

  /// Pop the pending prompt and submit it — IF the repository is ready
  /// and we're not already running a query. Otherwise the prompt is
  /// left in the notifier and a later call (the bootstrap completion,
  /// or the next user-submit) will pick it up.
  void _drainPendingPrompt() {
    if (_repo == null || _busy) return;
    final pending = _early ?? PendingChatPrompt.consume(context);
    _early = null;
    if (pending != null) _onSubmit(pending);
  }

  /// Invalidate the on-disk cache when ModelManager's state changes
  /// (e.g. download completes, `isReady` flips). Without this the
  /// appbar would show stale "অফলাইন (তথ্যকোষ)" until the widget is
  /// rebuilt for some other reason.
  void _onModelManagerChanged() {
    _hasLocalModelOnDisk = null;
    if (mounted) setState(() {});
  }

  /// Rebuilds ChatRepository with a freshly-installed EmbeddingGemma retriever
  /// when Settings installs one mid-session. Without this, the retriever
  /// wired at _loadPrefsAndBootstrap() stays keyword-only until cold restart.
  /// Idempotent: bails when status hasn't moved to ready for the first time.
  Future<void> _onEmbedderServiceChanged() async {
    final s = embedderService.status;
    if (s != EmbedderStatus.ready || _wiredEmbedderStatus == EmbedderStatus.ready) {
      return;
    }
    if (_repo == null) return;
    final embedder = await embedderService.createEmbedder();
    if (embedder == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final embedding = EmbeddingRetriever(
        embedder: embedder,
        chunks: _kb?.chunks ?? const [],
        cacheFile: File(
            '${dir.path}/${EmbeddingRetriever.cacheFilename(await embedder.dim())}'),
      );
      setState(() {
        _wiredEmbedderStatus = EmbedderStatus.ready;
        // Preserve all behaviour the previous repo had: same KB, same model,
        // same cloud tier (if any), same shelter/location providers. We
        // simply add `embedding` and bump the instance.
        final previous = _repo!;
        _repo = ChatRepository(
          kb: _kb ?? _emptyKb(),
          model: modelManager,
          cloudAi: previous.cloudAi,
          embedding: embedding,
          shelterProvider: _shelterProvider,
          userLocationProvider: _resolveUserLocation,
        );
      });
    } catch (e) {
      debugPrint('Embedder wire-on-install error: $e');
    }
  }

  Future<void> _loadPrefsAndBootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    _autoRead = prefs.getBool('pref_auto_read') ?? false;
    _voiceInputEnabled = prefs.getBool('pref_voice_input') ?? true;

    final saved = await _store.load();
    final restored = saved.reversed
        .map((m) {
          GenerationPath? genPath;
          if (m.path != null) {
            try {
              genPath = GenerationPath.values.firstWhere(
                (e) => e.name == m.path,
              );
            } catch (_) {}
          }
          return _Msg(m.text, m.isUser,
              path: genPath, source: m.source, cardId: m.cardId);
        })
        .toList();

    KnowledgeBase? kb;
    try {
      kb = await KnowledgeBase.load();
      _kb = kb;
    } catch (e) {
      debugPrint('KB load error: $e');
    }

    // Semantic retrieval (EmbeddingGemma) — attach only when an embedder
    // is installed. Constructing the retriever is cheap (the corpus index
    // loads from cache or builds lazily on the first query), so this
    // never delays the chat becoming usable below.
    EmbeddingRetriever? embedding;
    if (kb != null) {
      try {
        final embedder = await embedderService.createEmbedder();
        if (embedder != null) {
          final dir = await getApplicationDocumentsDirectory();
          embedding = EmbeddingRetriever(
            embedder: embedder,
            chunks: kb.chunks,
            cacheFile: File(
                '${dir.path}/${EmbeddingRetriever.cacheFilename(await embedder.dim())}'),
          );
        }
      } catch (e) {
        debugPrint('Embedder init error (keyword-only fallback): $e');
      }
    }

    if (!mounted) return;

    // ── Make the chat usable HERE, not at the end of this method. ──────
    //
    // `_onSubmit` bails while `_repo` is null, so the input box was dead
    // until every remaining await below had finished, and `ApiKeyStore`
    // reads go through Android Keystore crypto, which is slow.
    //
    // Everything the offline path actually needs is ready now: the corpus
    // (measured at ~10ms cold, <1ms warm) and the on-device model. Cloud
    // attaches itself below when it arrives.
    setState(() {
      _messages.addAll(restored);
      _wiredEmbedderStatus = embedding != null
          ? EmbedderStatus.ready
          : EmbedderStatus.notInstalled;
      _repo = ChatRepository(
        kb: kb ?? _emptyKb(),
        model: modelManager,
        cloudAi: null, // attached below, once the key ring resolves
        embedding: embedding,
        shelterProvider: _shelterProvider,
        userLocationProvider: _resolveUserLocation,
      );
    });
    _drainPendingPrompt();

    // ── Cloud tier: attach when the key ring is available. ─────────────
    // Only ever *upgrades* the repository — a query that starts before this
    // lands keeps its own reference and simply falls through device →
    // corpus, exactly as it would with no key at all.
    try {
      // Runtime keys first (secure storage, populated from Firestore by
      // RemoteKeyService), then the compile-time define as a last resort.
      // The ring rotates past any key whose daily free-tier quota is spent —
      // see ApiKeyRing.
      final keyStore = ApiKeyStore();
      var keys = await keyStore.getKeys();
      if (keys.isEmpty) {
        const compiled = String.fromEnvironment('GEMINI_API_KEY');
        if (compiled.isNotEmpty) keys = [compiled];
      }
      if (keys.isNotEmpty && mounted) {
        final cloudAi = CloudAiService(
          keys: ApiKeyRing(
            keys: keys,
            // Resume on the key that last worked — a fresh start would spend
            // a round trip rediscovering that key #1 is out of quota on
            // every single app launch.
            startIndex: await keyStore.getActiveIndex(),
            onIndexChanged: keyStore.saveActiveIndex,
          ),
        );
        if (mounted) {
          setState(() {
            _repo = ChatRepository(
              kb: kb ?? _emptyKb(),
              model: modelManager,
              cloudAi: cloudAi,
              embedding: embedding,
              shelterProvider: _shelterProvider,
              userLocationProvider: _resolveUserLocation,
            );
          });
        }
      }
    } catch (e) {
      debugPrint('CloudAI init error: $e');
    }

    // Drain again: a prompt may have been queued while the cloud tier
    // was still attaching. The earlier drain, right after
    // the repository was created, is the one that matters for cold start.
    if (mounted) _drainPendingPrompt();
  }

  KnowledgeBase _emptyKb() {
    // Localized fallback chunk. Bangla is the SSOT (used for prompt
    // construction by the LLM); the en block is added so an English
    // locale can also retrieve against it.
    const fallbackChunk = Chunk(
      id: 'fallback',
      topic: 'general',
      source: 'Shongjog',
      text: 'জরুরি সাহায্যের জন্য ৯৯৯ এ কল করুন।',
      keywordsBn: ['জরুরি', 'সাহায্য', '999'],
    );
    return KnowledgeBase(
      chunks: const [fallbackChunk],
      keywordRetriever: const KeywordRetriever(chunks: [fallbackChunk]),
    );
  }

  /// Loaded once, on the first use. A failed load is retried next time and,
  /// for this question, counts as "no list".
  Future<List<Shelter>>? _shelters;
  Future<List<Shelter>> _shelterProvider() async {
    try {
      return await (_shelters ??= ShelterRepository().loadAll());
    } catch (e) {
      debugPrint('Shelter list failed to load: $e');
      _shelters = null;
      return const [];
    }
  }

  /// Resolve the user's GPS for shelter ranking. Returns null when the
  /// permission is denied or the fix times out — the repository then
  /// falls through to the normal chat tiers.
  Future<({double lat, double lon})?> _resolveUserLocation() =>
      quickLocation();

  void _onSubmit(String q) {
    if (_repo == null) {
      setState(() => _early = q);
      return;
    }
    if (_busy) return;
    _lastQuery = q;
    _parts = 0;
    // "Try again" always means the newest question.
    _messages.removeWhere((m) => !m.isSaid);
    _messages.insert(0, _Msg(q, true));
    _ask();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _retry() {
    if (_lastQuery == null || _busy) return;
    _ask();
  }

  /// Puts the parts of the running answer, newest first, in place of the
  /// parts shown before.
  void _replace(List<_Msg> parts) => setState(() {
        _messages.replaceRange(0, _parts, parts);
        _parts = parts.length;
      });

  _Msg _thinking(AppLocalizations l10n) => _Msg(l10n.chatThinking, false,
      isThinking: true, key: ValueKey((_run, 'thinking')));

  void _ask() {
    final run = ++_run;
    _busy = true;
    _voiceNote = null;
    _answer = null;
    _replace([_thinking(AppLocalizations.of(context))]);
    // The turns before this question, oldest first. An answer in several
    // parts is one turn: the AI expects question and answer to alternate.
    final history = <ChatTurn>[];
    for (final m in _messages.skip(2).toList().reversed) {
      // What the phone's own model wrote may repeat the family's health notes,
      // and the history goes to the online AI.
      if (!m.isSaid ||
          m.path == GenerationPath.canned ||
          m.path == GenerationPath.device) {
        continue;
      }
      final last = history.lastOrNull;
      if (last != null && last.isUser == m.isUser) history.removeLast();
      history.add(ChatTurn(
          text: last != null && last.isUser == m.isUser
              ? '${last.text}\n${m.text}'
              : m.text,
          isUser: m.isUser));
    }
    _sub = _repo!
        .answer(Localizations.localeOf(context), _lastQuery!, history: history)
        .listen(
          (a) => _show(a, run),
          onError: (Object e) =>
              debugPrint('ChatScreen: answer failed: ${e.runtimeType}'),
          onDone: () => _finish(run),
        );
  }

  /// From the bottom of the screen up: AI, verified text, shelters. Who asks
  /// where the shelter is reads that first and the advice after it.
  List<_Msg> _partsOf(ChatAnswer a, AppLocalizations l10n) {
    final v = a.verified;
    final shelters = a.shelters ?? (a.noPosition ? l10n.answerNoPosition : null);
    return [
      if (a.aiState == AiState.writing) _thinking(l10n),
      if (a.aiState == AiState.cut)
        _Msg(l10n.answerCut, false, isStopped: true),
      if (a.ai.isNotEmpty)
        _Msg(a.ai, false,
            path: a.aiPath,
            below: true,
            // The phone's own model hands over everything at once.
            animate: a.aiPath == GenerationPath.device &&
                a.aiState == AiState.done,
            key: ValueKey((_run, 'ai'))),
      if (v != null)
        _Msg(v.isCard ? '${v.title}\n${v.text}' : v.text, false,
            path: GenerationPath.corpus,
            source: v.source,
            cardId: v.cardId,
            about: a.about,
            others: a.others,
            below: shelters != null,
            urgent: shelters == null && a.emergency,
            key: ValueKey((_run, 'verified')))
      else if (a.notFound)
        _Msg(l10n.answerNotFound, false,
            path: GenerationPath.canned,
            urgent: a.emergency,
            key: ValueKey((_run, 'verified'))),
      if (a.looking)
        _Msg(l10n.answerLooking, false,
            isThinking: true, key: ValueKey((_run, 'thinking')))
      else if (shelters != null)
        _Msg(shelters, false,
            toMap: true,
            urgent: a.emergency,
            key: ValueKey((_run, 'shelters'))),
    ];
  }

  void _show(ChatAnswer a, int run) {
    if (!mounted || run != _run) return;
    final first = _answer == null;
    _answer = a;
    _replace(_partsOf(a, AppLocalizations.of(context)));
    if (first && a.verified != null) {
      if (!a.looking) _arrived();
      // Loading a model next is when Android likes to close the app.
      _persist();
    }
  }

  /// Something to read is on the screen.
  void _arrived() {
    unawaited(HapticService.success());
    _sound.chime();
    if (!_autoRead) return;
    final said = _messages.take(_parts).where((m) => m.isSaid).toList();
    _tts.speak(said.reversed.map(_spoken).join('\n'));
  }

  /// Who cannot read must also hear that a text was written by AI.
  String _spoken(_Msg m) {
    final byAi =
        m.path == GenerationPath.cloud || m.path == GenerationPath.device;
    return byAi
        ? '${AppLocalizations.of(context).guideAiWrote}\n${m.text}'
        : m.text;
  }

  void _finish(int run) {
    if (!mounted || run != _run) return;
    final a = _answer;
    if (a == null) {
      _replace([
        _Msg(AppLocalizations.of(context).chatError, false, isError: true),
      ]);
    } else {
      if (a.verified == null || a.shelters != null || a.noPosition) _arrived();
      _persist();
    }
    setState(() => _busy = false);
    // Drain any prompt that arrived while we were generating.
    _drainPendingPrompt();
  }

  void _onCleared() {
    _run++;
    unawaited(_sub?.cancel());
    setState(() {
      _messages.clear();
      _parts = 0;
      _answer = null;
      _lastQuery = null;
      _busy = false;
    });
  }

  /// Ends the work and gives the screen back. What has arrived stays.
  void _stop() {
    _run++;
    unawaited(_sub?.cancel());
    unawaited(HapticService.lightTap());
    _busy = false;
    _replace([
      _Msg(AppLocalizations.of(context).guideStopped, false, isStopped: true),
      ..._messages.take(_parts).where((m) => m.isSaid),
    ]);
    if (_answer != null) _persist();
    _drainPendingPrompt();
  }

  void _persist() {
    final storeMsgs = _messages.reversed
        .where((m) => m.isSaid)
        .map((m) => ChatMessage(
              text: m.text,
              isUser: m.isUser,
              path: m.path?.name,
              source: m.source,
              cardId: m.cardId,
            ))
        .toList();
    _store.save(storeMsgs);
  }

  /// True when a model file is on disk but `modelManager.isReady` has
  /// not yet flipped — i.e. between cold-boot and the first successful
  /// `initialize()`. Used by the app-bar status to show "অফলাইন এআই"
  /// even when the model hasn't been initialized yet.
  ///
  /// The disk check is cached after the first call because
  /// `isAnyOnDisk()` reads `File.length()` which we don't want running
  /// on every widget rebuild. The cache is invalidated when the
  /// model-manager fires `notifyListeners()` (see [_onModelChanged]).
  bool _hasLocalFileAwaitingInit() {
    final cached = _hasLocalModelOnDisk;
    if (cached != null) return cached;
    // Fire the async probe but return the optimistic default; the
    // second rebuild after `_onModelChanged` fires will show the real
    // result. We also early-return false when no widget is mounted
    // (defensive).
    if (!mounted) return false;
    () async {
      _hasLocalModelOnDisk = await modelManager.isAnyOnDisk();
      if (mounted) setState(() {});
    }();
    return false; // First frame: assume no until probed.
  }

  Future<void> _onMicPressed() async {
    if (!_voiceInputEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).chatVoiceInputDisabled)),
      );
      return;
    }
    setState(() => _voiceNote = null);
    if (_listening) {
      HapticService.warn();
      await _stt.stop();
      setState(() => _listening = false);
      return;
    }
    // First tap on the mic: init() asks for the microphone, so it must never
    // run just because the tab was opened. Retried on every tap until ready.
    if (!_sttReady) {
      try {
        _sttReady = await _stt.init();
      } catch (e) {
        debugPrint('STT re-init failed: $e');
        _sttReady = false;
      }
      if (!mounted) return;
    }

    if (!_sttReady) {
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      // Distinguish the two causes. They need opposite actions from the
      // user, and conflating them sent people to re-grant a microphone
      // permission they had already granted — which of course changed
      // nothing, because the real problem was that no speech recogniser was
      // reachable at all.
      final micStatus = await Permission.microphone.status;
      if (!mounted) return;

      if (micStatus.isGranted) {
        setState(() => _voiceNote = l10n.chatSttUnavailable);
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.chatMicPermission),
            action: SnackBarAction(
              label: l10n.settingsTitle,
              onPressed: () => openAppSettings(),
            ),
          ),
        );
      }
      return;
    }
    HapticService.lightTap();
    setState(() => _listening = true);
    final l10n = AppLocalizations.of(context);
    final bangla = l10n.localeName == 'bn';
    final heard =
        (await _stt.listen(localeId: bangla ? 'bn-BD' : 'en-US'))?.trim() ?? '';
    if (!mounted) return;
    if (heard.isEmpty) debugPrint(_stt.diagnostics);
    setState(() {
      _listening = false;
      _voiceNote = heard.isNotEmpty
          ? l10n.guideVoiceCheck
          : voiceProblem(
              l10n,
              _stt.lastFailure,
              missingBangla: bangla &&
                  _stt.availableLocales.isNotEmpty &&
                  !_stt.hasLanguage('bn'),
              bangla: bangla,
              online: connectivityProvider.isOnline,
            );
    });
    if (heard.isEmpty) return;
    // Voice mishears. The words wait in the box, after anything already
    // typed there, until the person has read them and presses Send.
    final box = _inputKey.currentState!;
    box.setText('${box.text} $heard'.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Two lines, which the usual height cuts off at large text.
        // Android enlarges small text more, so measure with the small line.
        toolbarHeight: kToolbarHeight *
            max(1, MediaQuery.textScalerOf(context).scale(14) / 14),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).chatTitle),
            Builder(builder: (context) {
              final l10n = AppLocalizations.of(context);
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final hasCloud = _repo?.cloudAi != null &&
                  connectivityProvider.isOnline &&
                  OnlineChoice.aiOn.value;
              // Show "অফলাইন এআই" whenever the offline model is *available*,
              // not only after initialize() has run. Before this fix, the
              // appbar falsely showed "অফলাইন (তথ্যকোষ)" on a freshly-launched
              // app where autoSelectBestModel hadn't yet promoted the on-disk
              // variant — even though `isAnyOnDisk()` would say "yes, a model
              // is here, just give it a moment to cold-start". The user
              // assumed the offline model was broken.
              final hasLocal =
                  modelManager.isReady || _hasLocalFileAwaitingInit();

              String status = l10n.chatStatusCorpus;
              if (hasCloud) {
                status = l10n.chatStatusCloud;
              } else if (hasLocal) {
                status = l10n.chatStatusLocal;
              }

              return Text(
                status,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: hasCloud || hasLocal
                      ? (isDark
                          ? ShongjogTheme.successBright
                          : ShongjogTheme.success)
                      : ShongjogTheme.bodySecondary(context),
                ),
              );
            }),
          ],
        ),
        actions: [
          const CallAction(),
        ],
      ),
      body: Column(
        children: [
          if (_repo == null && _messages.isEmpty) _waiting(AppLocalizations.of(context).chatLoading),
          Expanded(
            child: _messages.isEmpty && _repo != null
                ? _emptyState()
                : _repo == null
                    ? const SizedBox.shrink()
                    : _messageList(),
          ),
          if (_voiceNote case final note?)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: ShongjogTheme.space4),
              child: Semantics(
                liveRegion: true,
                child: Text(note, style: Theme.of(context).textTheme.bodyMedium),
              ),
            ),
          ChatInput(
            key: _inputKey,
            onStop: _busy ? _stop : null,
            onSubmit: _onSubmit,
            onMicPressed: _onMicPressed,
            isListening: _listening,
            voiceInputEnabled: _voiceInputEnabled,
          ),
        ],
      ),
    );
  }

  Widget _waiting(String what, {Key? key}) {
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(what, style: Theme.of(context).textTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageList() {
    // The newest question and what comes after it: read from the top.
    final now = _run == 0 ? 0 : _parts + 1;
    const nowKey = ValueKey('now');
    return CustomScrollView(
      controller: _scroll,
      // Everything before it grows upwards from here, so an answer that gets
      // longer never moves what is being read. Before the first question the
      // earlier conversation stands at the bottom.
      center: nowKey,
      anchor: now == 0 ? 1 : 0,
      slivers: [
        _bubbles(_messages.length - now, (i) => now + i),
        KeyedSubtree(key: nowKey, child: _bubbles(now, (i) => now - 1 - i)),
      ],
    );
  }

  /// [count] messages, where position i shows message [at] (i).
  Widget _bubbles(int count, int Function(int) at) => SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        sliver: SliverList.builder(
          itemCount: count,
          findChildIndexCallback: (key) {
            for (var i = 0; i < count; i++) {
              if (_messages[at(i)].key == key) return i;
            }
            return null;
          },
          itemBuilder: (_, i) => _bubble(_messages[at(i)]),
        ),
      );

  Widget _bubble(_Msg m) {
    if (m.isThinking) return _waiting(m.text, key: m.key);
    if (!m.isSaid) return _failedBubble(m);
    return MessageBubble(
      key: m.key,
      text: m.text,
      isUser: m.isUser,
      animate: m.animate,
      path: m.path,
      source: m.source,
      cardId: m.cardId,
      about: m.about,
      others: m.others,
      question: m.isUser
          ? ''
          : _messages
                  .skip(_messages.indexOf(m) + 1)
                  .where((q) => q.isUser)
                  .firstOrNull
                  ?.text ??
              '',
      urgent: m.urgent,
      below: m.below,
      onCards: m.path == GenerationPath.canned ? _openCards : null,
      onMap: m.toMap ? () => MainShell.goToTab(context, AppTab.shelter) : null,
      onSpeak: m.isUser ? null : () => _tts.speak(_spoken(m)),
      onAnimateComplete: m.animate && !m.isUser
          ? () {
              if (mounted) setState(() => m.animate = false);
            }
          : null,
    );
  }

  /// An answer that did not come, or was stopped: try again, or call 999.
  Widget _failedBubble(_Msg m) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: m.key,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: AppCard(
        color: m.isError ? cs.errorContainer : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                m.text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: m.isError ? cs.onErrorContainer : cs.onSurface),
              ),
            ),
            Wrap(
              spacing: ShongjogTheme.space2,
              children: [
                TextButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.chatRetry),
                ),
                TextButton.icon(
                  onPressed: () => EmergencySheet.show(context),
                  style: TextButton.styleFrom(foregroundColor: cs.error),
                  icon: const Icon(Icons.call_rounded),
                  label: Text(l10n.chatCall999),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 36,
                color: _listening
                    ? ShongjogTheme.alert
                    : Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _listening ? AppLocalizations.of(context).chatListening : AppLocalizations.of(context).chatEmptyPrompt,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: ShongjogTheme.bodyLargeFloor,
                  fontWeight: FontWeight.w500),
            ),
            if (!_listening) ...[
              const SizedBox(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _suggestion(l10n.chatSuggestionOrs),
                  _suggestion(l10n.chatSuggestionShelter),
                  _suggestion(l10n.chatSuggestionSnakebite),
                  _suggestion(l10n.chatSuggestionRumorSnakebite),
                ],
              ),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: _openCards,
                icon: const Icon(Icons.style_outlined, size: 18),
                label: Text(AppLocalizations.of(context).chatQuickCards),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openCards() => MainShell.goToTab(context, AppTab.help);

  Widget _suggestion(String label) {
    return ActionChip(
      label: Text(label),
      onPressed: () => _onSubmit(label),
    );
  }
}
