import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/local_notification_service.dart';
import 'package:shongjog/features/mesh_comm/mesh_chat_store.dart';
import 'package:shongjog/features/mesh_comm/mesh_inbox.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';
import 'package:shongjog/features/mesh_comm/mesh_service.dart';

class _FakePaths extends PathProviderPlatform {
  _FakePaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// Messages used to be saved only by an open chat screen, so anything that
/// arrived with the chat closed — a DANGER report included — was lost.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late List<String> shown;

  setUp(() {
    SharedPreferences.setMockInitialValues({'pref_locale': 'en'});
    dir = Directory.systemTemp.createTempSync('mesh_inbox_test_');
    PathProviderPlatform.instance = _FakePaths(dir.path);
    shown = [];
    localNotificationService.debugSinkOverride =
        (id, title, body) async => shown.add('$title|$body');
    meshService.debugSeedPeers([
      MeshPeer(endpointId: 'a', name: 'Shongjog-Alice'),
      MeshPeer(endpointId: 'b', name: 'Shongjog-Bob'),
    ]);
  });

  tearDown(() {
    localNotificationService.debugSinkOverride = null;
    meshService.debugSeedPeers(const []);
    dir.deleteSync(recursive: true);
  });

  MeshMessage incoming(String text) => MeshMessage(
        senderId: 'a',
        senderName: 'Shongjog-Alice',
        text: text,
        type: MessageType.text,
      );

  String danger(DateTime at) => 'DANGER:${jsonEncode({
            'id': 'danger-1',
            'userId': 'u-1',
            'userName': 'Rahim',
            'userPhone': '01700000000',
            'status': 'danger',
            'dangerType': 'flood',
            'timestamp': at.toIso8601String(),
          })}';

  Future<List<String>> stored(String name) async =>
      [for (final m in await MeshChatStore().load(name)) m.text];

  test('stores a burst of messages with no chat open, in order', () async {
    await Future.wait(
        [for (var i = 0; i < 10; i++) meshInbox.handle(incoming('m$i'))]);
    expect(await stored('Alice'), [for (var i = 0; i < 10; i++) 'm$i']);
    expect(await stored('Bob'), isEmpty);
    expect(shown, isEmpty);
  });

  test('files our own message only under the peer it was sent to', () async {
    await meshInbox.handle(MeshMessage(
      senderId: kMeshSelfId,
      senderName: 'Me',
      text: 'private',
      type: MessageType.text,
      recipientId: 'b',
    ));
    expect(await stored('Bob'), ['private']);
    expect(await stored('Alice'), isEmpty);
  });

  test('raises a notification for DANGER, naming the person in danger',
      () async {
    await meshInbox.handle(incoming(danger(DateTime.now())));
    expect(shown.single, contains('Rahim'));
    expect(shown.single, contains('01700000000'));
    expect(await stored('Alice'), hasLength(1));
  });

  test('keeps an old or malformed DANGER without raising an alarm', () async {
    await meshInbox.handle(incoming(
        danger(DateTime.now().subtract(const Duration(hours: 3)))));
    await meshInbox.handle(incoming('DANGER: {not json'));
    expect(shown, isEmpty);
    expect(await stored('Alice'), hasLength(2));
  });
}
