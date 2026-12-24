import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  @override
  Future<String> ask(Locale? locale, String userQuery,
      {List<ChatTurn> history = const [],
      void Function(GenerationPath path)? onPath,
      void Function(String? source)? onSource}) async {
    asked.add(userQuery);
    final c = Completer<String>();
    pending.add(c);
    final text = await c.future;
    onPath?.call(path);
    onSource?.call(null);
    return text;
  }
}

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

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(360, 640);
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
    answers.path = GenerationPath.corpus;
    await send(tester, 'বাবা অজ্ঞান');
    answers.pending[0].complete('উত্তর');
    await tester.pump();
    expect(tester.getTopLeft(find.text(_l10n.chatFallback999)).dy,
        lessThan(tester.getTopLeft(find.text('উত্তর')).dy));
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
    await open(tester, scale: 2);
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
}
