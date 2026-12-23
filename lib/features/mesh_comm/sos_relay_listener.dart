import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'mesh_models.dart';
import 'sos_payload.dart';
import 'sos_relay.dart';

/// Bridges incoming raw mesh bytes to the SOS relay engine.
///
/// On every message, the listener:
/// 1. Tries to decode the bytes as a [SosPayload], or as a
///    `SAFE:`/`DANGER:` report (see [SosPayload.fromReport]).
/// 2. If decoding fails, emits a [MeshMessage] with no hopCount
///    (it's plain text — pass through).
/// 3. If decoding succeeds, runs the engine. If the engine says
///    relay, calls [sendToAll] with the relayed bytes. Either
///    way, emits a [MeshMessage] annotated with the payload's
///    [SosPayload.hopCount] so the chat bubble can render the
///    "↻ N hops" chip.
class SosRelayListener {
  final SosRelayEngine engine;
  final Future<void> Function(Uint8List bytes) sendToAll;
  final void Function(MeshMessage msg) emit;
  final Set<String> _emitted = {};

  SosRelayListener({
    required this.engine,
    required this.sendToAll,
    required this.emit,
  });

  /// Register a report this device is sending, so that when a neighbour
  /// relays it back it is neither re-sent nor shown as someone else's.
  void markOwn(String text) {
    try {
      final payload = SosPayload.fromReport(text);
      engine.onReceive(payload, from: engine.localDevice);
      _emitted.add(payload.contentKey);
    } catch (_) {
      // Hand-typed "SAFE: ..." chat text, not a report.
    }
  }

  Future<void> onIncoming(MeshMessage msg, {required Uint8List rawBytes}) async {
    final text = utf8.decode(rawBytes, allowMalformed: true);
    final isReport = SosPayload.isReport(text);
    SosPayload payload;
    try {
      payload =
          isReport ? SosPayload.fromReport(text) : SosPayload.decode(text);
    } catch (_) {
      // Not a SOS payload — pass through with no hopCount.
      emit(msg);
      return;
    }
    final verdict = engine.onReceive(
      payload,
      from: msg.senderName,
    );
    // Only emit once per message — duplicate arrivals from different
    // mesh paths are de-duped here to avoid cluttering the chat.
    if (_emitted.add(payload.contentKey)) {
      emit(MeshMessage(
        senderId: msg.senderId,
        senderName: msg.senderName,
        text: payload.message,
        type: MessageType.text,
        hopCount: payload.hopCount,
      ));
    }
    // Relay after emitting: a slow radio must not delay the alert here.
    final next = verdict.relayed;
    if (verdict.shouldRelay && next != null) {
      await sendToAll(Uint8List.fromList(
          utf8.encode(isReport ? next.encodeReport() : next.encode())));
    }
  }
}