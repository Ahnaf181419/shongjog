import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/locale_controller.dart';
import '../../core/local_notification_service.dart';
import '../../l10n/app_localizations.dart';
import '../safe_beacon/safety_status_service.dart';
import 'mesh_chat_store.dart';
import 'mesh_models.dart';
import 'mesh_service.dart';
import 'sos_relay.dart';

/// App-level listener that keeps every mesh message, whichever screen is open.
///
/// Messages used to be saved by the chat screen itself, so anything arriving
/// while that exact chat was closed was lost — including a DANGER report.
/// This is now the ONLY writer of mesh chat history (the chat screen just
/// displays it), which is what rules out duplicates when a chat is open.
class MeshInbox {
  final MeshChatStore _store = MeshChatStore();
  StreamSubscription<MeshMessage>? _sub;

  /// Start listening. Idempotent.
  void start() => _sub ??= meshService.messages.listen(handle);

  @visibleForTesting
  Future<void> handle(MeshMessage msg) async {
    if (!msg.isMe) unawaited(_notifyDanger(msg));
    for (final name in _conversations(msg)) {
      await _store.append(name, MeshChatMessage.fromMesh(msg));
    }
  }

  /// Display names of the chats [msg] belongs to — the same rule the chat
  /// screen shows it by (see [MeshMessage.belongsToChatWith]).
  List<String> _conversations(MeshMessage msg) {
    if (!msg.isMe) {
      return [
        MeshPeer(endpointId: msg.senderId, name: msg.senderName).displayName,
      ];
    }
    return [
      for (final p in meshService.peerList)
        if (p.status != PeerStatus.disconnected &&
            msg.belongsToChatWith(p.endpointId))
          p.displayName,
    ];
  }

  Future<void> _notifyDanger(MeshMessage msg) async {
    const prefix = 'DANGER:';
    if (!msg.text.startsWith(prefix)) return;
    final SafetyReport report;
    try {
      report = SafetyReport.fromJson(
        jsonDecode(msg.text.substring(prefix.length)) as Map<String, dynamic>,
        viaMesh: true,
      );
    } catch (_) {
      return; // Chat text that merely starts with "DANGER:".
    }
    // An old report still reaches the chat, but must not raise an alarm.
    if (!SosRelayEngine.isFresh(report.timestamp)) return;

    final l10n = lookupAppLocalizations(localeController.locale);
    final reportedName = report.userName?.trim() ?? '';
    final name = reportedName.isEmpty ? report.userPhone : reportedName;
    final danger = (report.dangerType ?? DangerType.other).label(l10n);
    await localNotificationService.show(
      // One notification per person: an update replaces the last one.
      id: report.userId.hashCode & 0x7fffffff,
      title: l10n.meshDangerTitle(name),
      body: l10n.meshDangerBody(danger, report.userPhone),
    );
  }
}

final meshInbox = MeshInbox();
