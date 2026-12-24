import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/chat/chat_store.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/features/chat/chat_repository.dart';
import 'package:shongjog/features/chat/chat_screen.dart';
import 'package:shongjog/features/chat/message_bubble.dart';
import 'package:shongjog/features/voice/stt_provider.dart';
import 'package:shongjog/features/voice/stt_service.dart';
import 'package:shongjog/knowledge/kb_loader.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import 'package:shongjog/rag/keyword_retriever.dart';
import 'package:shongjog/rag/types.dart';

final _l10n = lookupAppLocalizations(const Locale('bn'));

class _Voice extends Fake implements SttService {
  String? heard;
  @override
  SttFailure? lastFailure;
  @override
  List<String> availableLocales = ['bn_BD'];
  @override
  String get diagnostics => '';
  @override
  bool hasLanguage(String code) => availableLocales.any(
      (l) => l.startsWith(code));
  @override
  Future<bool> init() async => true;
  @override
  Future<String?> listen({String localeId = 'bn-BD'}) async => heard;
  @override
  void dispose() {}
}

class _Answers extends ChatRepository {
  _Answers()
      : super(
            kb: KnowledgeBase(
                chunks: const [],
                keywordRetriever: const KeywordRetriever(chunks: [])));

  final asked = <String>[];
  final pending = <Completer<String>>[];
  GenerationPath path = GenerationPath.device;

  /// Set to be shown at once, before the text of [pending] arrives.
  VerifiedAnswer? verified;
  List<VerifiedAnswer> others = const [];
  bool emergency = false;
  int stops = 0;

  @override
  Stream<ChatAnswer> answer(Locale? locale, String query,
      {List<ChatTurn> history = const []}) {
    asked.add(query);
    turns = history;
    if (steps case final steps?) return steps.stream;
    final text = Completer<String>();
    pending.add(text);
    late final StreamController<ChatAnswer> out;
    ChatAnswer now(String ai, AiState state) => ChatAnswer(
        emergency: emergency,
        verified: verified,
        others: others,
        ai: ai,
        aiPath: path,
        aiState: state);
    out = StreamController(
      onListen: () async {
        if (verified != null) out.add(now('', AiState.writing));
        try {
          final t = await text.future;
          out.add(path == GenerationPath.canned
              ? const ChatAnswer()
              : now(t, AiState.done));
        } catch (e) {
          out.addError(e);
        }
        unawaited(out.close());
      },
      onCancel: () => stops++,
    );
    return out.stream;
  }

  List<ChatTurn> turns = const [];

  /// Answers given one by one, by the test itself.
  StreamController<ChatAnswer>? steps;
}

VerifiedAnswer _passage(String text, {String source = 'WHO'}) =>
    VerifiedAnswer.of(
        Chunk(id: text, topic: '', source: source, text: text, keywordsBn: const []),
        'bn');

VerifiedAnswer _card(String id, String title, String text) => VerifiedAnswer.of(
    Chunk(
        id: 'card_$id',
        cardId: id,
        topic: '',
        source: '',
        title: title,
        text: text,
        keywordsBn: const []),
    'bn');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Answers answers;
  late _Voice voice;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    answers = _Answers();
    voice = _Voice();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'plugins.flutter.io/path_provider',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(name),
          (_) async => name.endsWith('path_provider') ? '/no/such/place' : null);
      addTearDown(() =>
          messenger.setMockMethodCallHandler(MethodChannel(name), null));
    }
  });

  Future<void> open(WidgetTester tester,
      {double scale = 1, double height = 1200}) async {
    tester.view.physicalSize = Size(360, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ShongjogTheme.light(),
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: ChatScreen(repository: answers, stt: voice),
    ));
    await tester.pump();
  }

  Future<void> speak(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel(_l10n.voiceInputDesc));
    await tester.pump();
    await tester.pump();
  }

  Future<void> send(WidgetTester tester, String words) async {
    await tester.enterText(find.byType(TextField), words);
    await tester.tap(find.text(_l10n.chatSend));
    await tester.pump();
  }

  String box(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('what the microphone heard waits to be corrected and sent',
      (tester) async {
    await open(tester);
    voice.heard = 'সাপে কামড়েছে';
    await tester.enterText(find.byType(TextField), 'মাকে');
    await speak(tester);
    expect(answers.asked, isEmpty);
    expect(box(tester), 'মাকে সাপে কামড়েছে');
    expect(find.text(_l10n.guideVoiceCheck), findsOneWidget);

    await tester.tap(find.text(_l10n.chatSend));
    await tester.pump();
    expect(answers.asked, ['মাকে সাপে কামড়েছে']);
    expect(box(tester), isEmpty);
    expect(find.text(_l10n.guideVoiceCheck), findsNothing);
  });

  testWidgets('when listening fails the reason stays on the page',
      (tester) async {
    await open(tester);
    voice.lastFailure = SttFailure.engineUnavailable;
    await speak(tester);
    expect(find.text(_l10n.chatSttUnavailable), findsOneWidget);
    expect(answers.asked, isEmpty);
  });

  test('every voice failure says what to do instead', () {
    String say(SttFailure? f, {bool missing = false, bool online = true}) =>
        voiceProblem(_l10n, f,
            missingBangla: missing, bangla: true, online: online);
    expect(say(null, missing: true), _l10n.chatSttNoBangla);
    expect(say(SttFailure.networkRequired), _l10n.chatSttNetwork);
    expect(say(SttFailure.permissionDenied, online: false),
        _l10n.chatMicPermission);
    expect(say(SttFailure.noMatch), _l10n.chatSttNoSpeech);
    // "Try again" cannot work without internet.
    expect(say(SttFailure.noMatch, online: false), _l10n.chatSttNetwork);
    expect(say(null, online: false), _l10n.chatSttNetwork);
  });

  testWidgets('Stop gives the page back and drops the late answer',
      (tester) async {
    await open(tester);
    await send(tester, 'প্রথম');
    expect(find.text(_l10n.chatSend), findsNothing);
    await tester.tap(find.text(_l10n.guideStop));
    await tester.pump();
    expect(find.text(_l10n.guideStopped), findsOneWidget);
    expect(find.text(_l10n.chatSend), findsOneWidget);

    await tester.tap(find.text(_l10n.chatRetry));
    await tester.pump();
    expect(answers.asked, ['প্রথম', 'প্রথম']);
    expect(find.text(_l10n.guideStopped), findsNothing);

    // The stopped run ends while the new one is still going.
    answers.pending[0].complete('পুরনো');
    await tester.pump();
    expect(find.textContaining('পুরনো'), findsNothing);
    expect(find.text(_l10n.guideStop), findsOneWidget);

    answers.pending[1].complete('নতুন');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('নতুন'), findsOneWidget);
    expect(find.text(_l10n.chatSend), findsOneWidget);
  });

  testWidgets('a failed answer can be tried again', (tester) async {
    await open(tester);
    await send(tester, 'প্রশ্ন');
    answers.pending[0].completeError(StateError('x'));
    await tester.pump();
    expect(find.text(_l10n.chatError), findsOneWidget);
    await tester.tap(find.text(_l10n.chatRetry));
    await tester.pump();
    expect(find.text(_l10n.chatError), findsNothing);
    expect(answers.asked, hasLength(2));
  });

  testWidgets('a life in danger: 999 stands above the answer',
      (tester) async {
    await open(tester);
    answers
      ..emergency = true
      ..verified = _passage('উত্তর');
    await send(tester, 'বাবা অজ্ঞান');
    await tester.pump();
    expect(tester.getTopLeft(find.text(_l10n.chatFallback999)).dy,
        lessThan(tester.getTopLeft(find.text('উত্তর')).dy));
  });

  testWidgets('a long answer is read from its top and AI text does not move it',
      (tester) async {
    await open(tester, height: 640);
    answers
      ..emergency = true
      ..path = GenerationPath.cloud
      ..verified = _passage('শুরু ${'লম্বা লেখা ' * 120}শেষ')
      ..others = [_passage('পুড়ে গেলে: পানি দিন')];
    for (final q in ['প্রথম', 'দ্বিতীয়']) {
      await send(tester, q);
      await tester.pump();
      final list = tester.getRect(find.byType(CustomScrollView));
      Rect call() => tester.getRect(find.text(_l10n.chatFallback999).last);
      expect(list.top <= call().top && call().bottom <= list.bottom, isTrue,
          reason: '$list ${call()}');
      final before = call();
      expect(tester.getRect(find.textContaining('শুরু').last).top,
          lessThan(list.bottom));
      answers.pending.last.complete('এআই ${'লেখা ' * 200}');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(call(), before);
    }
    // The first question and its answer are still there, above.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pump();
    expect(find.textContaining('এআই লেখা'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Try again" is only offered for the newest question',
      (tester) async {
    await open(tester);
    await send(tester, 'এক');
    await tester.tap(find.text(_l10n.guideStop));
    await tester.pump();
    await send(tester, 'দুই');
    expect(find.text(_l10n.chatRetry), findsNothing);
    expect(find.text(_l10n.guideStopped), findsNothing);
  });

  testWidgets('an answer to an earlier question says which one',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ShongjogTheme.light(),
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
          body: MessageBubble(
              text: 'উত্তর',
              isUser: false,
              path: GenerationPath.corpus,
              about: 'সাপে কামড়েছে')),
    ));
    expect(find.text(_l10n.answerAbout('সাপে কামড়েছে')), findsOneWidget);
  });

  testWidgets('no answer offers the first-aid cards', (tester) async {
    await open(tester);
    answers.path = GenerationPath.canned;
    await send(tester, 'ক্রিকেট');
    answers.pending[0].complete('নেই');
    await tester.pump();
    expect(find.text(_l10n.chatQuickCards), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('sourced text shows before the AI has written anything',
      (tester) async {
    await open(tester);
    answers
      ..verified = _passage('ক্ষত ধুয়ে নিন')
      ..others = [_passage('পুড়ে গেলে: পানি দিন', source: 'IFRC')];
    await send(tester, 'কেটে গেছে');
    await tester.pump();
    expect(find.text('ক্ষত ধুয়ে নিন'), findsOneWidget);
    expect(find.text(_l10n.answerSourceWith('WHO')), findsOneWidget);
    expect(find.text(_l10n.chatThinking), findsOneWidget);

    // What the person opened stays open when the AI text arrives.
    await tester.ensureVisible(find.text('পুড়ে গেলে'));
    await tester.tap(find.text('পুড়ে গেলে'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_l10n.answerSourceWith('IFRC')), findsOneWidget);
    answers.path = GenerationPath.cloud;
    answers.pending[0].complete('এআই লেখা');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('এআই লেখা'), findsOneWidget);
    expect(find.text(_l10n.guideAiWrote), findsOneWidget);
    expect(find.text(_l10n.answerSourceWith('IFRC')), findsOneWidget);
    // Only the sourced text carries its source, and 999 is offered once.
    expect(find.text(_l10n.answerSourceWith('WHO')), findsOneWidget);
    expect(find.text(_l10n.chatFallback999), findsOneWidget);
    expect(tester.getTopLeft(find.text(_l10n.guideAiWrote)).dy,
        greaterThan(tester.getTopLeft(find.text('ক্ষত ধুয়ে নিন')).dy));
  });

  testWidgets('Stop keeps the sourced text and ends the work', (tester) async {
    await open(tester);
    answers.verified = _passage('ক্ষত ধুয়ে নিন');
    await send(tester, 'কেটে গেছে');
    await tester.pump();
    await tester.tap(find.text(_l10n.guideStop));
    await tester.pump();
    expect(answers.stops, 1);
    expect(find.text('ক্ষত ধুয়ে নিন'), findsOneWidget);
    expect(find.text(_l10n.guideStopped), findsOneWidget);

    // Trying again replaces the answer, it does not add a second one.
    await tester.tap(find.text(_l10n.chatRetry));
    await tester.pump();
    await tester.pump();
    expect(find.text('ক্ষত ধুয়ে নিন'), findsOneWidget);
    expect(find.text('কেটে গেছে'), findsOneWidget);
  });

  testWidgets('a card is called a card, has no source and opens step by step',
      (tester) async {
    await open(tester);
    answers.verified = _card('burn', 'পুড়ে গেলে', '১. পানি দিন');
    await send(tester, 'পুড়ে গেছে');
    await tester.pump();
    expect(find.text(_l10n.answerCardLabel), findsOneWidget);
    expect(find.text(_l10n.chatPathCorpus), findsNothing);
    expect(find.textContaining(_l10n.answerSourceWith('')), findsNothing);
    expect(find.text(_l10n.guideStart), findsOneWidget);
  });

  testWidgets('an answer in parts is one turn of the conversation',
      (tester) async {
    await open(tester);
    answers
      ..verified = _passage('যাচাই')
      ..path = GenerationPath.cloud;
    await send(tester, 'এক');
    answers.pending[0].complete('লেখা');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await send(tester, 'দুই');
    expect([for (final t in answers.turns) (t.isUser, t.text)],
        [(true, 'এক'), (false, 'যাচাই\nলেখা')]);
  });

  testWidgets('verified text is badged above; AI text is labelled above',
      (tester) async {
    Future<void> show(GenerationPath path) => tester.pumpWidget(MaterialApp(
          theme: ShongjogTheme.light(),
          locale: const Locale('bn'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: MessageBubble(
                  text: 'উত্তর', isUser: false, path: path, source: 'WHO')),
        ));
    double top(String s) => tester.getTopLeft(find.text(s)).dy;

    await show(GenerationPath.corpus);
    expect(top(_l10n.chatPathCorpus), lessThan(top('উত্তর')));
    expect(top(_l10n.answerSourceWith('WHO')), lessThan(top('উত্তর')));
    expect(find.text(_l10n.guideAiWrote), findsNothing);
    for (final path in [GenerationPath.cloud, GenerationPath.device]) {
      await show(path);
      expect(top(_l10n.guideAiWrote), lessThan(top('উত্তর')));
      expect(find.text(_l10n.chatPathCorpus), findsNothing);
    }
  });

  testWidgets('fits a small phone at double text, and every button is named',
      (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, scale: 2, height: 640);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await send(tester, 'প্রশ্ন');
    expect(tester.takeException(), isNull);
    answers.pending[0].complete('উত্তর');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await send(tester, 'আবার');
    await tester.tap(find.text(_l10n.guideStop));
    await tester.pump();
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('who asks for a shelter reads that first, then the advice',
      (tester) async {
    answers.steps = StreamController();
    await open(tester);
    await send(tester, 'আশ্রয়কেন্দ্র কোথায়?');
    final advice = _passage('ঝড়ের আগে প্রস্তুতি');
    double top(String text) => tester.getTopLeft(find.text(text)).dy;

    answers.steps!.add(ChatAnswer(verified: advice, looking: true));
    await tester.pump();
    await tester.pump();
    expect(top(_l10n.answerLooking), lessThan(top('ঝড়ের আগে প্রস্তুতি')));

    answers.steps!.add(ChatAnswer(verified: advice, noPosition: true));
    await tester.pump();
    await tester.pump();
    expect(top(_l10n.answerNoPosition), lessThan(top('ঝড়ের আগে প্রস্তুতি')));
    expect(find.text(_l10n.chatFallback999), findsOneWidget);
    unawaited(answers.steps!.close());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(_l10n.chatSend), findsOneWidget, reason: 'not busy');
  });

  testWidgets('a deleted history is also gone from the open chat',
      (tester) async {
    await open(tester);
    await send(tester, 'আমার গোপন প্রশ্ন');
    expect(find.text('আমার গোপন প্রশ্ন'), findsOneWidget);
    unawaited(ChatStore().clear());
    await tester.pump();
    expect(find.text('আমার গোপন প্রশ্ন'), findsNothing);
    // And the page still works.
    await send(tester, 'নতুন প্রশ্ন');
    expect(find.text('নতুন প্রশ্ন'), findsOneWidget);
  });
}
