import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';
import 'package:shongjog/features/mesh_comm/mesh_service.dart';
import 'package:shongjog/features/mesh_comm/mesh_voice_service.dart';

class _FakePaths extends PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async => '/nonexistent';
  @override
  Future<String?> getApplicationDocumentsPath() async => '/nonexistent';
}

/// MeshService against a faked Nearby Connections channel: what it asks the
/// radio to do, and what it reports back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> nearby;
  late bool radioOn;
  late bool sendFails;

  int count(String method) => nearby.where((c) => c.method == method).length;
  List<String> sentTo(String method) => [
        for (final c in nearby)
          if (c.method == method) c.arguments['endpointId'] as String,
      ];

  setUp(() {
    nearby = [];
    radioOn = true;
    sendFails = false;
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = _FakePaths();
    messenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permissions/methods'),
        (call) async => call.method == 'requestPermissions'
            ? {for (final p in call.arguments as List) p: 1}
            : 1);
    // No network at all: the towers are down.
    messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => ['none']);
    messenger.setMockMethodCallHandler(
        const MethodChannel('nearby_connections'), (call) async {
      nearby.add(call);
      if (!radioOn) throw PlatformException(code: 'Failure');
      return switch (call.method) {
        'startAdvertising' || 'startDiscovery' => true,
        'sendPayload' when sendFails => throw PlatformException(code: 'x'),
        'sendFilePayload' => 7,
        _ => null,
      };
    });
  });

  tearDown(() async {
    radioOn = true;
    meshService.resume();
    await meshService.stop();
  });

  test('starts with no network at all — the whole point of mesh', () async {
    final result = await meshService.start();
    expect(result.ok, isTrue);
    expect(meshService.isRunning, isTrue);
  });

  test('concurrent starts share one attempt', () async {
    await Future.wait([meshService.start(), meshService.start()]);
    expect(count('startAdvertising'), 1);
  });

  test('a failed start is reported, then retried on resume', () async {
    radioOn = false;
    final result = await meshService.start();
    expect(result.ok, isFalse);
    expect(result.reason, 'radio_unavailable');

    radioOn = true;
    meshService.resume();
    await pumpEventQueue();
    expect(meshService.isRunning, isTrue);
  });

  testWidgets('the refresh timer stops while paused and resumes after',
      (tester) async {
    await meshService.start();
    await tester.pump(const Duration(seconds: 16));
    expect(count('startDiscovery'), 2, reason: 'start + one refresh');

    meshService.pause();
    expect(count('stopDiscovery'), 2);
    await tester.pump(const Duration(minutes: 5));
    expect(count('startDiscovery'), 2);

    meshService.resume();
    await tester.pump();
    expect(count('startDiscovery'), 3);
    await tester.pump(const Duration(seconds: 16));
    expect(count('startDiscovery'), 4);
    await meshService.stop();
  });

  group('sending', () {
    setUp(() => meshService.debugSeedPeers([
          MeshPeer(endpointId: 'a', name: 'Shongjog-A'),
          MeshPeer(endpointId: 'b', name: 'Shongjog-B'),
          MeshPeer(
            endpointId: 'c',
            name: 'Shongjog-C',
            status: PeerStatus.reconnecting,
          ),
        ]));

    test('reports delivered only when the radio accepted the payload',
        () async {
      final echoed = <MeshMessage>[];
      final sub = meshService.messages.listen(echoed.add);
      addTearDown(sub.cancel);

      sendFails = true;
      expect(await meshService.sendMessage('hi'), isFalse);
      sendFails = false;
      expect(await meshService.sendMessage('x', targetEndpointId: 'c'), isFalse);
      await pumpEventQueue();
      expect(echoed, isEmpty);

      expect(await meshService.sendMessage('hi'), isTrue);
      await pumpEventQueue();
      expect(echoed, hasLength(1));
    });

    test('an incoming DANGER is passed on to every connected peer', () async {
      meshService.ensureRelayEngine();
      meshService.debugReceive(
          'a',
          'DANGER:${jsonEncode({
                'id': 'danger-relay',
                'userId': 'u',
                'status': 'danger',
                'timestamp': DateTime.now().toIso8601String(),
              })}');
      await pumpEventQueue();
      expect(sentTo('sendPayload'), ['a', 'b']);
      final wire =
          utf8.decode(nearby.last.arguments['bytes'] as Uint8List);
      expect(wire, startsWith('DANGER:'));
      expect(jsonDecode(wire.substring(7))['hopCount'], 1);
    });

    testWidgets('a voice note cut off at 60 s goes only to its target',
        (tester) async {
      messenger.setMockMethodCallHandler(
          const MethodChannel('com.llfbandit.record/messages'),
          (call) async {
        if (call.method == 'create') {
          // The recorder listens on a channel named after its own id.
          messenger.setMockMethodCallHandler(
              MethodChannel('com.llfbandit.record/events/'
                  '${call.arguments['recorderId']}'),
              (_) async => null);
        }
        return switch (call.method) {
          'hasPermission' => true,
          'stop' => '/nonexistent/voice.m4a',
          _ => null,
        };
      });
      bool? sent;
      await meshVoiceService.startRecording(
        targetEndpointId: 'b',
        onAutoStop: (ok) => sent = ok,
      );
      await tester.pump(const Duration(seconds: 61));
      // sendVoiceMessage touches the real file system, which fake time
      // does not drive.
      for (var i = 0; i < 20 && sent == null; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      expect(sent, isTrue);
      expect(sentTo('sendFilePayload'), ['b']);
      await tester.pump(const Duration(seconds: 11));
    });
  });
}
