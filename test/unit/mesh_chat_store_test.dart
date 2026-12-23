import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shongjog/features/mesh_comm/mesh_chat_store.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';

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
    tempDir = Directory.systemTemp.createTempSync('mesh_chat_store_test_');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  MeshChatMessage msg(String text, {String senderId = 'peer-1'}) =>
      MeshChatMessage(
        senderId: senderId,
        senderName: 'করিম',
        text: text,
        type: MessageType.text,
      );

  // Names made of [a-zA-Z0-9_-] map 1:1 to filenames.
  File peerFile(String name) => File('${tempDir.path}/mesh_chat/$name.json');

  group('MeshChatStore persistence', () {
    test('save is atomic: no .tmp remains and target has valid JSON', () async {
      final store = MeshChatStore();
      await store.save('Karim', [msg('হ্যালো')]);
      final f = peerFile('Karim');
      expect(await f.exists(), isTrue, reason: 'target file must exist');
      expect(
        File('${f.path}.tmp').existsSync(),
        isFalse,
        reason: 'tmp file must be renamed away, not left behind',
      );
      final list = jsonDecode(await f.readAsString()) as List;
      expect(list, hasLength(1));
      expect(list[0]['text'], 'হ্যালো');
    });

    test('load on corrupt file backs it up as .corrupt and returns empty', () async {
      final f = peerFile('Karim');
      f.createSync(recursive: true);
      // Simulate a crash mid-write: truncated JSON on disk.
      await f.writeAsString('{"truncat');
      final store = MeshChatStore();
      expect(await store.load('Karim'), isEmpty);
      expect(
        await f.exists(),
        isFalse,
        reason: 'corrupt file must be moved aside, not treated as history',
      );
      final backup = File('${f.path}.corrupt');
      expect(await backup.exists(), isTrue, reason: 'corrupt data preserved');
      expect(await backup.readAsString(), '{"truncat');
      // Next save must recreate a clean file rather than overwrite evidence.
      await store.save('Karim', [msg('recovered')]);
      expect(jsonDecode(await f.readAsString()), isA<List>());
      expect(await backup.exists(), isTrue);
    });

    test('migration of corrupt old-key file backs it up, not dropped', () async {
      final oldFile = peerFile('EP123');
      oldFile.createSync(recursive: true);
      await oldFile.writeAsString('{"truncat');
      final store = MeshChatStore();
      expect(await store.load('Karim', oldEndpointId: 'EP123'), isEmpty);
      expect(await peerFile('Karim').exists(), isFalse);
      expect(await File('${peerFile('Karim').path}.corrupt').exists(), isTrue);
    });

    test('append grows the persisted history', () async {
      final store = MeshChatStore();
      await store.append('Karim', msg('one'));
      await store.append('Karim', msg('two'));
      final loaded = await store.load('Karim');
      expect(loaded.map((m) => m.text), ['one', 'two']);
    });

    test('save caps persisted history at the newest 200 messages', () async {
      final store = MeshChatStore();
      final msgs = List.generate(250, (i) => msg('msg $i'));
      await store.save('Karim', msgs);
      final loaded = await store.load('Karim');
      expect(loaded.length, MeshChatStore.maxPersistedMessages);
      // The oldest 50 are dropped; the newest 200 survive in order.
      expect(loaded.first.text, 'msg 50');
      expect(loaded.last.text, 'msg 249');
    });

    // "করিম" and "রহিম" are both four code units: one file before the fix.
    MeshChatMessage from(String name, String text) => MeshChatMessage(
        senderId: 'ep-$name',
        senderName: name,
        text: text,
        type: MessageType.text);

    test('Bangla names of equal length keep separate chats', () async {
      final store = MeshChatStore();
      await store.append('করিম', from('করিম', 'a'));
      await store.append('রহিম', from('রহিম', 'b'));
      expect((await store.load('করিম')).map((m) => m.text), ['a']);
      expect((await store.load('রহিম')).map((m) => m.text), ['b']);
      await store.clearPeer('করিম');
      expect(await store.load('করিম'), isEmpty);
      expect(await store.load('রহিম'), hasLength(1));
    });

    test('an old shared file is split by sender', () async {
      final old = peerFile('____')..createSync(recursive: true);
      old.writeAsStringSync(jsonEncode([
        from('করিম', 'a'),
        msg('mine', senderId: kMeshSelfId),
        from('রহিম', 'b'),
      ].map((m) => m.toJson()).toList()));
      final store = MeshChatStore();
      expect((await store.load('করিম')).map((m) => m.text), ['a']);
      expect((await store.load('রহিম')).map((m) => m.text), ['b']);
      expect(File('${old.path}.mixed').existsSync(), isTrue);
      await store.clearPeer('করিম');
      expect(await store.load('করিম'), isEmpty, reason: 'must stay deleted');
      expect(File('${old.path}.mixed').existsSync(), isFalse);
    });

    test('an old file with one person keeps the sent messages too', () async {
      peerFile('____')
        ..createSync(recursive: true)
        ..writeAsStringSync(jsonEncode([
          from('করিম', 'a'),
          msg('mine', senderId: kMeshSelfId),
        ].map((m) => m.toJson()).toList()));
      expect((await MeshChatStore().load('করিম')).map((m) => m.text),
          ['a', 'mine']);
    });
  });
}
