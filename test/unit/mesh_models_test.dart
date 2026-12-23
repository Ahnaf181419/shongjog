import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/mesh_comm/mesh_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('MessageType', () {
    test('has text and voice types', () {
      expect(MessageType.text.index, 0);
      expect(MessageType.voice.index, 1);
    });
  });

  group('PeerStatus', () {
    test('has connected, reconnecting, disconnected', () {
      expect(PeerStatus.values.length, 3);
    });
  });

  group('MeshMessage', () {
    test('text message stores fields', () {
      final msg = MeshMessage(
        senderId: 'peer-1',
        senderName: 'Shongjog-1234',
        text: 'হ্যালো',
        type: MessageType.text,
        timestamp: DateTime(2026),
      );
      expect(msg.senderId, 'peer-1');
      expect(msg.senderName, 'Shongjog-1234');
      expect(msg.text, 'হ্যালো');
      expect(msg.type, MessageType.text);
      expect(msg.isMe, isFalse);
    });

    test('voice message stores filePath', () {
      final msg = MeshMessage(
        senderId: 'me',
        senderName: 'Me',
        text: '',
        type: MessageType.voice,
        filePath: '/tmp/voice.m4a',
        timestamp: DateTime(2026),
      );
      expect(msg.type, MessageType.voice);
      expect(msg.filePath, '/tmp/voice.m4a');
      expect(msg.isMe, isTrue);
    });

    test('isMe returns true when senderId is "me"', () {
      final msg = MeshMessage(
        senderId: 'me',
        senderName: 'Me',
        text: 'test',
        type: MessageType.text,
        timestamp: null,
      );
      expect(msg.isMe, isTrue);
    });

    test('belongsToChatWith keeps own and that peer\'s messages only', () {
      final mine = MeshMessage(
        senderId: kMeshSelfId,
        senderName: 'Me',
        text: 'hi',
        type: MessageType.text,
      );
      final fromPeerA = MeshMessage(
        senderId: 'ep-A',
        senderName: 'Shongjog-1111',
        text: 'hello',
        type: MessageType.text,
      );
      final fromPeerB = MeshMessage(
        senderId: 'ep-B',
        senderName: 'Shongjog-2222',
        text: 'noise',
        type: MessageType.text,
      );
      expect(mine.belongsToChatWith('ep-A'), isTrue);
      expect(fromPeerA.belongsToChatWith('ep-A'), isTrue);
      expect(fromPeerB.belongsToChatWith('ep-A'), isFalse);
    });

    test('defaults timestamp to now when null', () {
      final before = DateTime.now();
      final msg = MeshMessage(
        senderId: 'me',
        senderName: 'Me',
        text: 'test',
        type: MessageType.text,
      );
      final after = DateTime.now();
      expect(msg.timestamp!.isAfter(before) || msg.timestamp!.isAtSameMomentAs(before), isTrue);
      expect(msg.timestamp!.isBefore(after) || msg.timestamp!.isAtSameMomentAs(after), isTrue);
    });
  });

  group('MeshPeer', () {
    test('initial state is connected', () {
      final peer = MeshPeer(
        endpointId: 'ep-1',
        name: 'Shongjog-5678',
      );
      expect(peer.status, PeerStatus.connected);
      expect(peer.lastSeen, isNotNull);
      expect(peer.reconnectAttempts, 0);
    });

    test('copyWith updates status', () {
      final peer = MeshPeer(
        endpointId: 'ep-1',
        name: 'Shongjog-5678',
      );
      final reconnecting = peer.copyWith(status: PeerStatus.reconnecting);
      expect(reconnecting.status, PeerStatus.reconnecting);
      expect(reconnecting.endpointId, 'ep-1');
      expect(reconnecting.name, 'Shongjog-5678');
    });

    test('copyWith updates reconnectAttempts', () {
      final peer = MeshPeer(
        endpointId: 'ep-1',
        name: 'Shongjog-5678',
      );
      final updated = peer.copyWith(reconnectAttempts: 3);
      expect(updated.reconnectAttempts, 3);
    });

    test('displayName strips Shongjog- prefix', () {
      final peer = MeshPeer(endpointId: 'ep-1', name: 'Shongjog-5678');
      expect(peer.displayName, '5678');
    });

    test('displayName keeps full name if no prefix', () {
      final peer = MeshPeer(endpointId: 'ep-1', name: 'SomeOther-1234');
      expect(peer.displayName, 'SomeOther-1234');
    });
  });

  group('belongsToChatWith — per-peer scoping', () {
    MeshMessage sent({String? to}) => MeshMessage(
          senderId: kMeshSelfId,
          senderName: 'me',
          text: 'hi',
          type: MessageType.text,
          recipientId: to,
        );

    test('a message sent to one peer does not appear in another peer chat', () {
      // Before recipientId existed this matched on isMe alone, so a private
      // message to peer A also showed — marked as sent — in peer B's chat.
      final m = sent(to: 'peer-A');
      expect(m.belongsToChatWith('peer-A'), isTrue);
      expect(m.belongsToChatWith('peer-B'), isFalse);
    });

    test('a broadcast (no recipient) still shows in every chat', () {
      // SOS and safe-beacon traffic is addressed to everyone, and history
      // persisted before this field existed decodes with a null recipient.
      final m = sent();
      expect(m.belongsToChatWith('peer-A'), isTrue);
      expect(m.belongsToChatWith('peer-B'), isTrue);
    });

    test('an incoming message is scoped by its sender, not its recipient', () {
      final m = MeshMessage(
        senderId: 'peer-A',
        senderName: 'A',
        text: 'hello',
        type: MessageType.text,
      );
      expect(m.belongsToChatWith('peer-A'), isTrue);
      expect(m.belongsToChatWith('peer-B'), isFalse);
    });
  });
}
