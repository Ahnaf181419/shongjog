import 'package:flutter/foundation.dart';

/// Sender id used for messages authored on this device.
const String kMeshSelfId = 'me';

/// Advertised-name prefix that scopes discovery to Shongjog peers.
const String kMeshPeerPrefix = 'Shongjog-';

enum MessageType { text, voice, image, video }

enum PeerStatus { connected, reconnecting, disconnected }

@immutable
class ConnectionRequestEvent {
  final String endpointId;
  final String endpointName;
  const ConnectionRequestEvent(this.endpointId, this.endpointName);
}

@immutable
class MeshMessage {
  final String senderId;
  final String senderName;
  final String text;
  final MessageType type;
  final String? filePath;
  final DateTime? timestamp;
  final int? hopCount;

  /// Endpoint this message was addressed to, or null for a broadcast.
  ///
  /// Only meaningful on self-authored messages: an incoming message is
  /// already scoped by its [senderId]. Without it, [belongsToChatWith]
  /// matched every self-authored message on `isMe` alone, so a message sent
  /// privately to one peer also appeared — marked as sent — in every other
  /// peer's conversation.
  final String? recipientId;

  MeshMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.type,
    this.filePath,
    this.hopCount,
    this.recipientId,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  bool get isMe => senderId == kMeshSelfId;

  /// Whether this message belongs in a 1-on-1 chat with [endpointId]:
  /// received from that peer, or sent by this device to it.
  ///
  /// A self-authored message with a null [recipientId] is treated as a
  /// broadcast and shown in every conversation — which is both correct for
  /// SOS/beacon traffic and what keeps history persisted before this field
  /// existed rendering exactly as it did before.
  bool belongsToChatWith(String endpointId) {
    if (isMe) return recipientId == null || recipientId == endpointId;
    return senderId == endpointId;
  }
}

@immutable
class MeshPeer {
  final String endpointId;
  final String name;
  final PeerStatus status;
  final DateTime lastSeen;
  final int reconnectAttempts;

  MeshPeer({
    required this.endpointId,
    required this.name,
    this.status = PeerStatus.connected,
    DateTime? lastSeen,
    this.reconnectAttempts = 0,
  }) : lastSeen = lastSeen ?? DateTime.now();

  /// [lastSeen] defaults to now — every observed state change counts as
  /// seeing the peer. Pass it explicitly to preserve the old timestamp.
  MeshPeer copyWith({
    PeerStatus? status,
    int? reconnectAttempts,
    DateTime? lastSeen,
  }) {
    return MeshPeer(
      endpointId: endpointId,
      name: name,
      status: status ?? this.status,
      lastSeen: lastSeen ?? DateTime.now(),
      reconnectAttempts: reconnectAttempts ?? this.reconnectAttempts,
    );
  }

  String get displayName {
    if (name.startsWith(kMeshPeerPrefix)) {
      return name.substring(kMeshPeerPrefix.length);
    }
    return name;
  }
}
