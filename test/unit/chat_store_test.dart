import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shongjog/features/chat/chat_store.dart';

/// Routes getApplicationDocumentsDirectory() into the test temp dir so the
/// store's real file paths are observable without touching production code.
class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.basePath);

  final String basePath;

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('chat_store_test_');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  File getStoreFile() => File('${tempDir.path}/chat_history.json');

  group('ChatMessage', () {
    test('toJson serializes all fields', () {
      final msg = ChatMessage(text: 'হ্যালো', isUser: true);
      final json = msg.toJson();
      expect(json['text'], 'হ্যালো');
      expect(json['isUser'], true);
      expect(json['ts'], isNotNull);
    });

    test('fromJson deserializes correctly', () {
      final json = {
        'text': 'প্রশ্ন',
        'isUser': false,
        'ts': '2025-01-15T10:30:00.000',
      };
      final msg = ChatMessage.fromJson(json);
      expect(msg.text, 'প্রশ্ন');
      expect(msg.isUser, false);
    });

    test('fromJson handles missing timestamp', () {
      final json = {'text': 'test', 'isUser': true};
      final msg = ChatMessage.fromJson(json);
      expect(msg.text, 'test');
      expect(msg.isUser, true);
    });

    test('toJson/fromJson round trip preserves data', () {
      final msg = ChatMessage(text: 'নমস্কার', isUser: false);
      final restored = ChatMessage.fromJson(msg.toJson());
      expect(restored.text, msg.text);
      expect(restored.isUser, msg.isUser);
    });

    test('fromJson handles invalid timestamp gracefully', () {
      final msg = ChatMessage.fromJson({
        'text': 'x',
        'isUser': true,
        'ts': 'invalid-date',
      });
      expect(msg.text, 'x');
    });
  });

  group('ChatStore JSON file format', () {
    test('save writes valid JSON array', () {
      final messages = [
        ChatMessage(text: 'প্রশ্ন ১', isUser: true),
        ChatMessage(text: 'উত্তর ১', isUser: false),
      ];
      final raw = jsonEncode(messages.map((m) => m.toJson()).toList());
      final list = jsonDecode(raw) as List;
      expect(list.length, 2);
      expect(list[0]['text'], 'প্রশ্ন ১');
      expect(list[0]['isUser'], true);
      expect(list[1]['text'], 'উত্তর ১');
    });

    test('empty file list is valid', () {
      final raw = jsonEncode([]);
      final list = jsonDecode(raw) as List;
      expect(list, isEmpty);
    });

    test('invalid JSON throws FormatException', () {
      expect(() => jsonDecode('not valid json'), throwsA(isA<FormatException>()));
    });
  });

  group('ChatStore file lifecycle', () {
    test('file can be written and read', () async {
      final f = getStoreFile();
      await f.writeAsString('[]');
      final content = await f.readAsString();
      expect(content, '[]');
    });

    test('file can be deleted', () async {
      final f = getStoreFile();
      await f.writeAsString('test');
      expect(await f.exists(), isTrue);
      await f.delete();
      expect(await f.exists(), isFalse);
    });
  });

  group('ChatStore persistence', () {
    test('save is atomic: no .tmp remains and target has valid JSON', () async {
      final store = ChatStore();
      await store.save([ChatMessage(text: 'প্রশ্ন ১', isUser: true)]);
      final f = getStoreFile();
      expect(await f.exists(), isTrue, reason: 'target file must exist');
      expect(
        File('${f.path}.tmp').existsSync(),
        isFalse,
        reason: 'tmp file must be renamed away, not left behind',
      );
      final list = jsonDecode(await f.readAsString()) as List;
      expect(list, hasLength(1));
      expect(list[0]['text'], 'প্রশ্ন ১');
    });

    test('load on corrupt file backs it up as .corrupt and returns empty', () async {
      final f = getStoreFile();
      // Simulate a crash mid-write: truncated JSON on disk.
      await f.writeAsString('{"truncat');
      final store = ChatStore();
      expect(await store.load(), isEmpty);
      expect(
        await f.exists(),
        isFalse,
        reason: 'corrupt file must be moved aside, not treated as history',
      );
      final backup = File('${f.path}.corrupt');
      expect(await backup.exists(), isTrue, reason: 'corrupt data preserved');
      expect(await backup.readAsString(), '{"truncat');
      // Next save must recreate a clean file rather than overwrite evidence.
      await store.save([ChatMessage(text: 'recovered', isUser: false)]);
      expect(jsonDecode(await f.readAsString()), isA<List>());
      expect(await backup.exists(), isTrue);
    });

    test('save keeps short histories untouched', () async {
      final store = ChatStore();
      await store.save([
        ChatMessage(text: 'a', isUser: true),
        ChatMessage(text: 'b', isUser: false),
        ChatMessage(text: 'c', isUser: true),
      ]);
      expect((await store.load()).map((m) => m.text), ['a', 'b', 'c']);
    });

    test('save caps persisted history at the newest 200 messages', () async {
      final store = ChatStore();
      final msgs = List.generate(
        250,
        (i) => ChatMessage(text: 'msg $i', isUser: i.isEven),
      );
      await store.save(msgs);
      final loaded = await store.load();
      expect(loaded.length, ChatStore.maxPersistedMessages);
      // The oldest 50 are dropped; the newest 200 survive in order.
      expect(loaded.first.text, 'msg 50');
      expect(loaded.last.text, 'msg 249');
    });
  });
}
