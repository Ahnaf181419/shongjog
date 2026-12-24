import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/features/chat/chat_repository.dart';
import 'package:shongjog/features/chat/local_llm.dart';
import 'package:shongjog/features/cloud_ai/api_key_ring.dart';
import 'package:shongjog/features/cloud_ai/cloud_ai_service.dart';
import 'package:shongjog/features/privacy/online_choice.dart';
import 'package:shongjog/features/shelter/shelter_model.dart';
import 'package:shongjog/knowledge/kb_loader.dart';
import 'package:shongjog/rag/types.dart';

/// A server whose reply the test writes piece by piece, or never.
class _Server extends http.BaseClient {
  _Server({this.answers = true});
  final bool answers;
  final body = StreamController<List<int>>();
  final requests = <http.BaseRequest>[];
  bool aborted = false;

  void say(String text, {String? finish}) => body.add(
    utf8.encode(
      'data: ${jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': text},
              ],
            },
            'finishReason': ?finish,
          },
        ],
      })}\n\n',
    ),
  );

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    final gone = Completer<http.StreamedResponse>();
    (request as http.Abortable).abortTrigger?.then((_) {
      aborted = true;
      if (!gone.isCompleted) {
        gone.completeError(http.RequestAbortedException(request.url));
      }
      if (!body.isClosed) {
        body.addError(http.RequestAbortedException(request.url));
        body.close();
      }
    });
    if (answers) gone.complete(http.StreamedResponse(body.stream, 200));
    return gone.future;
  }
}

class _Llm extends LocalLlm {
  _Llm({this.reply});
  final String? reply; // null = never finishes
  final prompts = <String>[];
  final stopped = <String>[];

  @override
  bool get isReady => true;
  @override
  Future<bool> isAnyOnDisk() async => true;
  @override
  Future<String> generate(String prompt) {
    prompts.add(prompt);
    return reply == null ? Completer<String>().future : Future.value(reply);
  }

  @override
  void stop(String prompt) => stopped.add(prompt);
}

CloudAiService _cloud(http.Client client) =>
    CloudAiService(keys: ApiKeyRing.single('test-key'), httpClient: client);

const _snake = 'সাপে কামড়েছে কী করব';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late KnowledgeBase kb;

  setUpAll(() async => kb = await KnowledgeBase.load());
  setUp(() {
    // Asked for: without a yes no question leaves the phone.
    SharedPreferences.setMockInitialValues({OnlineChoice.aiKey: true});
    connectivityProvider.debugSetOnline(true);
  });
  tearDown(() => connectivityProvider.debugSetOnline(false));

  group('verified answer first', () {
    test('shows at once when the server never answers', () async {
      final server = _Server(answers: false);
      final repo = ChatRepository(kb: kb, cloudAi: _cloud(server));

      final first = await repo
          .answer(null, _snake)
          .first
          .timeout(const Duration(milliseconds: 500));

      final passage = kb.chunks.firstWhere((c) => c.topic == 'snakebite');
      expect(first.verified!.source, passage.source);
      expect(
        kb.chunks.map((c) => c.text),
        contains(first.verified!.text),
        reason: 'word for word',
      );
      expect(first.others.map((o) => o.text), isNot(contains(first.verified!.text)));
      expect(first.others, isNotEmpty);
      expect(first.verified!.heading.length, lessThan(60));
      expect(first.emergency, isTrue);
      expect(first.aiState, AiState.none);
    });

    test('AI text is added under it and never replaces it', () async {
      final repo = ChatRepository(
        kb: kb,
        model: _Llm(reply: 'লেখা।'),
      );
      connectivityProvider.debugSetOnline(false);

      final events = await repo.answer(null, _snake).toList();

      expect(events.map((e) => e.verified!.text).toSet(), hasLength(1));
      expect(events.first.ai, isEmpty);
      expect(events.last.ai, 'লেখা।');
      expect(events.last.aiPath, GenerationPath.device);
    });

    test('a card has no source', () async {
      final repo = ChatRepository(kb: kb);
      final answer = await repo.answer(null, 'ভূমিকম্পের সময় কী করব').first;
      expect(answer.verified!.cardId, 'earthquake');
      expect(answer.verified!.source, isNull);
      expect(answer.verified!.title, isNotEmpty);
    });

    test('ask() returns it without waiting for AI', () async {
      final repo = ChatRepository(
        kb: kb,
        cloudAi: _cloud(_Server(answers: false)),
      );
      final text = await repo
          .ask(null, _snake)
          .timeout(const Duration(seconds: 1));
      expect(kb.chunks.map((c) => c.text), contains(text));
    });

    test('a follow-up uses the question before it', () async {
      final repo = ChatRepository(kb: kb);
      const before = ChatTurn(text: _snake, isUser: true);
      final alone = await repo.answer(null, 'তারপর কী করব').first;
      final after = await repo
          .answer(null, 'তারপর কী করব', history: [before])
          .first;
      expect(alone.notFound, isTrue);
      expect(after.verified, isNotNull);
      expect(after.about, _snake);
    });

    test('a new problem never gets the text of the question before it',
        () async {
      final repo = ChatRepository(kb: kb);
      const before = ChatTurn(text: _snake, isUser: true);
      for (final q in ['পেট ব্যথা', 'pani te pore geche', 'সাহায্য', 'help']) {
        final a = await repo.answer(null, q, history: [before]).first;
        expect(a.verified, isNull, reason: q);
      }
    });
  });

  group('nothing verified', () {
    test('an unmatched health question gets no AI at all', () async {
      final server = _Server();
      final llm = _Llm(reply: 'advice');
      final repo = ChatRepository(kb: kb, cloudAi: _cloud(server), model: llm);
      for (final q in ['আমার দাঁতে ব্যথা', 'kidney stone', 'lump in breast']) {
        final events = await repo.answer(null, q).toList();
        expect(events.single.notFound, isTrue, reason: q);
        expect(events.single.aiState, AiState.none);
      }
      expect(server.requests, isEmpty);
      expect(llm.prompts, isEmpty);
    });

    test('small talk may use AI, but is still marked not verified', () async {
      connectivityProvider.debugSetOnline(false);
      final llm = _Llm(reply: 'হ্যালো!');
      final answer = await ChatRepository(
        kb: kb,
        model: llm,
      ).answer(null, 'হ্যালো').last;
      expect(answer.notFound, isTrue);
      expect(answer.ai, 'হ্যালো!');
      expect(llm.prompts.single, contains('give no advice'));
    });

    test('says so and offers 999', () async {
      final text = await ChatRepository(kb: kb).ask(null, 'kidney stone');
      expect(text, contains('উৎস থেকে নেওয়া কোনো তথ্য নেই'));
      expect(text, contains('৯৯৯'));
    });
  });

  test('emergency words put 999 first in all three ways of writing', () async {
    final repo = ChatRepository(kb: kb);
    for (final q in [
      'শ্বাস নিচ্ছে না',
      'অজ্ঞান হয়ে গেছে',
      'প্রচুর রক্ত পড়ছে',
      'he is not breathing',
      'unconscious',
      'heavy bleeding',
      'he is drowning',
      'snake bite',
      'panite dube geche',
      'shape kamor diyeche',
      'রক্ত পড়া বন্ধ হচ্ছে না',
      'রক্ত ঝরছে থামে না',
      'হাত কেটে রক্ত বের হচ্ছে অনেক',
      'rokto bondho hoy na',
      'rokto porche onek',
      'losing blood',
      'ঘরে আগুন',
      'আগুন লাগছে',
      'agun lagche',
      'fire in my house',
      'আগুনে পুড়ে গেছে সারা শরীর',
      'fell in the pond',
      'pani te pore geche',
      'dubey geche',
      'ogyan hoye geche',
      'no pulse',
      'baby is blue',
      'বাচ্চা নীল হয়ে গেছে',
      'বুকে ব্যাথা',
      'গলায় কিছু আটকেছে',
      'দেয়াল চাপা পড়েছে',
      'বজ্রপাতে পড়ে গেছে',
      'sap e katse',
    ]) {
      expect((await repo.answer(null, q).first).emergency, isTrue, reason: q);
    }
    for (final q in ['how to boil water', 'ভেজা কাগজ শুকাব কীভাবে', 'হ্যালো']) {
      expect((await repo.answer(null, q).first).emergency, isFalse, reason: q);
    }
  });

  group('streaming and Stop', () {
    test('cloud text grows by whole sentences', () async {
      final server = _Server();
      final repo = ChatRepository(kb: kb, cloudAi: _cloud(server));
      final events = <ChatAnswer>[];
      final done = repo
          .answer(null, _snake)
          .listen(events.add)
          .asFuture<void>();
      await pumpEventQueue(times: 200);
      server.say('প্রথম কথা। এটা কখনো দে');
      await pumpEventQueue();
      expect(events.last.ai, 'প্রথম কথা।');
      expect(events.last.aiState, AiState.writing);
      server.say('বেন না।', finish: 'STOP');
      await server.body.close();
      await done;
      expect(events.last.ai, 'প্রথম কথা। এটা কখনো দেবেন না।');
      expect(events.last.aiState, AiState.done);
      expect(
        server.requests.single.url.path,
        endsWith(':streamGenerateContent'),
      );
    });

    test('Stop closes the connection and keeps what was shown', () async {
      final server = _Server();
      final llm = _Llm(reply: 'x');
      final repo = ChatRepository(kb: kb, cloudAi: _cloud(server), model: llm);
      final events = <ChatAnswer>[];
      final sub = repo.answer(null, _snake).listen(events.add);
      await pumpEventQueue(times: 200);
      server.say('প্রথম কথা। দ্বি');
      await pumpEventQueue();
      final before = events.length;

      await sub.cancel();
      await pumpEventQueue(times: 200);

      expect(server.aborted, isTrue);
      expect(server.requests, hasLength(1), reason: 'no other model is tried');
      expect(llm.prompts, isEmpty, reason: 'nor the one on the phone');
      expect(events, hasLength(before));
      expect(events.last.verified, isNotNull);
      expect(events.last.ai, 'প্রথম কথা।');
    });

    test('Stop reaches the on-device model', () async {
      connectivityProvider.debugSetOnline(false);
      final llm = _Llm();
      final sub = ChatRepository(
        kb: kb,
        model: llm,
      ).answer(null, _snake).listen(null);
      await pumpEventQueue(times: 200);
      expect(llm.prompts, hasLength(1));
      await sub.cancel();
      await pumpEventQueue();
      expect(llm.stopped, llm.prompts);
    });
  });

  test(
    'a shelter question gets the list, the verified text, and no AI',
    () async {
      final llm = _Llm(reply: 'made-up shelter');
      final repo = ChatRepository(
        kb: kb,
        model: llm,
        shelterProvider: () => const <Shelter>[],
        userLocationProvider: () async => null,
      );
      final last = await repo.answer(null, 'আশ্রয়কেন্দ্র কোথায়').last;
      expect(last.shelters, isNotNull);
      expect(last.notFound, isFalse);
      expect(llm.prompts, isEmpty);
    },
  );
}
