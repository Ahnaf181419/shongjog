import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';
import 'package:shongjog/features/mesh_comm/sos_payload.dart';
import 'package:shongjog/features/mesh_comm/sos_relay.dart';
import 'package:shongjog/features/mesh_comm/sos_relay_listener.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String encodeSos({String id = 'a', int hops = 0, int hopCount = 0}) {
    final p = SosPayload(
      id: id,
      originName: 'A',
      originPhone: '',
      message: 'help',
      lat: 0,
      lon: 0,
      timestamp: DateTime.now(),
      hopCount: hopCount,
      hops: List.filled(hops, 'x'),
    );
    return p.encode();
  }

  group('SosRelayListener', () {
    test('on non-SOS payload, listener emits with no hopCount', () async {
      final sent = <String>[];
      final emitted = <MeshMessage>[];
      final listener = SosRelayListener(
        engine: SosRelayEngine(localDevice: 'me'),
        sendToAll: (Uint8List bytes) async => sent.add(utf8.decode(bytes)),
        emit: emitted.add,
      );
      await listener.onIncoming(
        MeshMessage(
          senderId: 'phone-b', senderName: 'B',
          text: 'hello world', type: MessageType.text,
        ),
        rawBytes: Uint8List.fromList(utf8.encode('hello world')),
      );
      expect(sent, isEmpty);
      expect(emitted, hasLength(1));
      expect(emitted.first.hopCount, isNull);
    });

    test('on first SOS, listener re-broadcasts the relayed payload', () async {
      final sent = <String>[];
      final emitted = <MeshMessage>[];
      final listener = SosRelayListener(
        engine: SosRelayEngine(localDevice: 'me'),
        sendToAll: (Uint8List bytes) async => sent.add(utf8.decode(bytes)),
        emit: emitted.add,
      );
      final encoded = encodeSos(id: 'first', hops: 0);
      await listener.onIncoming(
        MeshMessage(
          senderId: 'phone-b', senderName: 'B',
          text: encoded, type: MessageType.text,
        ),
        rawBytes: Uint8List.fromList(utf8.encode(encoded)),
      );
      expect(sent, hasLength(1));
      final re = SosPayload.decode(sent.first);
      expect(re.id, 'first');
      expect(re.hopCount, 1);
      expect(re.hops, ['me']);
    });

    test('on second SOS with the same id, listener does NOT re-broadcast',
        () async {
      final sent = <String>[];
      final emitted = <MeshMessage>[];
      final listener = SosRelayListener(
        engine: SosRelayEngine(localDevice: 'me'),
        sendToAll: (Uint8List bytes) async => sent.add(utf8.decode(bytes)),
        emit: emitted.add,
      );
      final encoded = encodeSos(id: 'dup', hops: 0);
      await listener.onIncoming(
        MeshMessage(
          senderId: 'phone-b', senderName: 'B',
          text: encoded, type: MessageType.text,
        ),
        rawBytes: Uint8List.fromList(utf8.encode(encoded)),
      );
      await listener.onIncoming(
        MeshMessage(
          senderId: 'phone-c', senderName: 'C',
          text: encoded, type: MessageType.text,
        ),
        rawBytes: Uint8List.fromList(utf8.encode(encoded)),
      );
      expect(sent, hasLength(1));
      // Duplicate arrival is de-duped — only one emission per SOS id.
      expect(emitted, hasLength(1));
      expect(emitted[0].hopCount, 0);
    });

    test('emitted message carries the original payload hopCount', () async {
      final sent = <String>[];
      final emitted = <MeshMessage>[];
      final listener = SosRelayListener(
        engine: SosRelayEngine(localDevice: 'me'),
        sendToAll: (Uint8List bytes) async => sent.add(utf8.decode(bytes)),
        emit: emitted.add,
      );
      final encoded = encodeSos(id: 'multi', hops: 2, hopCount: 2);
      await listener.onIncoming(
        MeshMessage(
          senderId: 'phone-b', senderName: 'B',
          text: encoded, type: MessageType.text,
        ),
        rawBytes: Uint8List.fromList(utf8.encode(encoded)),
      );
      expect(emitted, hasLength(1));
      expect(emitted.first.hopCount, 2);
      expect(emitted.first.text, 'help');
    });
  });

  group('SAFE:/DANGER: reports', () {
    late List<String> sent;
    late List<MeshMessage> emitted;
    late SosRelayListener listener;

    setUp(() {
      sent = [];
      emitted = [];
      listener = SosRelayListener(
        engine: SosRelayEngine(localDevice: 'me'),
        sendToAll: (bytes) async => sent.add(utf8.decode(bytes)),
        emit: emitted.add,
      );
    });

    String danger({List<String>? hops, DateTime? at}) => 'DANGER:${jsonEncode({
              'id': 'danger-1',
              'userId': 'u-1',
              'userName': 'রহিম',
              'userPhone': '01700000000',
              'status': 'danger',
              'dangerType': 'flood',
              'lat': 23.81,
              'lon': 90.41,
              'timestamp': (at ?? DateTime.now()).toIso8601String(),
              'hopCount': 0,
              'hops': ?hops,
            })}';

    Future<void> receive(String text) => listener.onIncoming(
          MeshMessage(
            senderId: 'b', senderName: 'B',
            text: text, type: MessageType.text,
          ),
          rawBytes: Uint8List.fromList(utf8.encode(text)),
        );

    test('are relayed in the same format with every field intact', () async {
      final text = danger();
      await receive(text);

      expect(sent.single, startsWith('DANGER:'));
      final before = jsonDecode(text.substring(7)) as Map<String, dynamic>;
      final after =
          jsonDecode(sent.single.substring(7)) as Map<String, dynamic>;
      expect(after, {...before, 'hopCount': 1, 'hops': ['me']});
      expect(emitted.single.text, text);
      expect(emitted.single.hopCount, 0);
    });

    test('are relayed and shown once, however many paths they take', () async {
      final at = DateTime.now();
      await receive(danger(at: at));
      await receive(danger(at: at, hops: ['c']));
      expect(sent, hasLength(1));
      expect(emitted, hasLength(1));
    });

    test('stop at the hop limit but are still shown', () async {
      await receive(danger(hops: ['a', 'b', 'c', 'd', 'e']));
      expect(sent, isEmpty);
      expect(emitted.single.hopCount, 5);
    });

    test('are not relayed when stale or dated in the future', () async {
      final now = DateTime.now();
      await receive(danger(at: now.subtract(const Duration(hours: 2))));
      await receive(danger(at: now.add(const Duration(hours: 1))));
      expect(sent, isEmpty);
    });

    test('of our own are neither re-sent nor shown when they come back',
        () async {
      final at = DateTime.now();
      listener.markOwn(danger(at: at));
      await receive(danger(at: at, hops: ['b']));
      expect(sent, isEmpty);
      expect(emitted, isEmpty);
    });

    test('a copy with other words does not stop the real one', () async {
      final at = DateTime.now();
      final real = danger(at: at);
      await receive(real.replaceFirst('flood', 'fire'));
      await receive(real);
      expect(sent, hasLength(2));
      expect(emitted.last.text, real);
    });

    test('nor does a copy with another word in front', () async {
      final real = danger();
      await receive(real.replaceFirst('DANGER:', 'SAFE:'));
      await receive(real);
      expect(emitted.last.text, real);
    });

    test('hand-typed chat text with the prefix passes through', () async {
      listener.markOwn('DANGER: water rising');
      await receive('DANGER: water rising');
      expect(sent, isEmpty);
      expect(emitted.single.text, 'DANGER: water rising');
    });
  });
}
