import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/mesh_comm/mesh_call_service.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';
import 'package:shongjog/features/mesh_comm/mesh_service.dart';

/// A connected peer used to be able to send `invite` then `accept` and open
/// this phone's microphone with no tap from its owner: `accept` was honoured
/// for any ringing call, from anyone. Signals here go in through
/// [MeshService], the same path a real payload takes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every call to the recorder. Empty means the microphone was not touched.
  late List<String> mic;

  setUp(() {
    mic = [];
    messenger.setMockMethodCallHandler(
        const MethodChannel('com.llfbandit.record/messages'), (call) async {
      if (call.method != 'create' && call.method != 'stop') {
        mic.add(call.method);
      }
      return call.method == 'hasPermission' ? true : null;
    });
    for (final name in [
      'dev.hackathon.shongjog/audio_track',
      'nearby_connections',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(name), (call) async => null);
    }
    meshService.debugSeedPeers([
      MeshPeer(endpointId: 'friend', name: 'Shongjog-Friend'),
      MeshPeer(endpointId: 'mallory', name: 'Shongjog-Mallory'),
    ]);
  });

  void signal(String from, CallSignal sig) => meshService.debugReceive(
      from,
      'CALL_SIG:${jsonEncode(CallSignalMessage(
        signal: sig,
        fromId: from,
        fromName: from,
      ).toJson())}');

  /// Long enough for a call to start its audio, or to finish ending.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  tearDown(() async {
    await meshCallService.hangUp();
    await settle();
    expect(meshCallService.state, CallState.idle);
    meshService.debugSeedPeers(const []);
  });

  Future<void> callFriend() =>
      meshCallService.call(meshService.peerList.first);

  test('ATTACK: invite then accept from a peer never opens the microphone',
      () async {
    signal('mallory', CallSignal.invite);
    signal('mallory', CallSignal.accept);
    await settle();
    expect(mic, isEmpty);
    expect(meshCallService.state, CallState.ringing);
  });

  test('ATTACK: a third peer cannot answer our outgoing call', () async {
    await callFriend();
    signal('mallory', CallSignal.accept);
    await settle();
    expect(mic, isEmpty);
    expect(meshCallService.state, CallState.ringing);
  });

  test('ATTACK: an accept left over from an ended call does nothing',
      () async {
    await callFriend();
    signal('friend', CallSignal.reject);
    signal('friend', CallSignal.accept);
    await settle();
    signal('friend', CallSignal.invite);
    signal('friend', CallSignal.accept);
    await settle();
    expect(mic, isEmpty);
  });

  test('the called peer accepting does open the microphone', () async {
    await callFriend();
    signal('friend', CallSignal.accept);
    await settle();
    expect(mic, contains('startStream'));
    expect(meshCallService.state, CallState.active);
  });

  test('answering an incoming call ourselves opens the microphone', () async {
    signal('friend', CallSignal.invite);
    await meshCallService.accept();
    await settle();
    expect(mic, contains('startStream'));
  });

  test('hanging up while the microphone is still starting keeps it closed',
      () async {
    await callFriend();
    signal('friend', CallSignal.accept);
    signal('friend', CallSignal.hangup);
    await settle();
    expect(mic, isNot(contains('startStream')));
    expect(meshCallService.state, CallState.idle);
  });

  test('only the current remote peer can end the call', () async {
    await callFriend();
    signal('friend', CallSignal.accept);
    await settle();
    signal('mallory', CallSignal.hangup);
    signal('mallory', CallSignal.reject);
    expect(meshCallService.state, CallState.active);
    signal('friend', CallSignal.hangup);
    expect(meshCallService.state, CallState.ended);
  });
}
