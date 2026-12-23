import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/locale_controller.dart';
import '../../core/local_notification_service.dart';
import '../../l10n/app_localizations.dart';
import '../pairing/member_reports.dart';
import '../safe_beacon/safety_status_service.dart';
import 'mesh_chat_store.dart';
import 'mesh_models.dart';
import 'mesh_service.dart';
import 'sos_payload.dart';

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
  void start() {
    if (_sub != null) return;
    _sub = meshService.messages.listen(handle);
    unawaited(safetyStatusService.restoreFamily());
  }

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
    if (!SosPayload.isReport(msg.text)) return;
    final read = await readReport(msg.text);
    if (read == null) return; // Chat text that merely starts with "DANGER:".
    final (:report, :member) = read;
    // The word in front is not signed: somebody could have changed it. What is
    // signed counts; without a signature either one is enough for an alarm.
    if (!report.isDanger &&
        (report.signedBy != null || !msg.text.startsWith('DANGER:'))) {
      return;
    }
    // An old report still reaches the chat, but must not raise an alarm. One
    // from the future does: that phone's clock is wrong, not its owner.
    if (DateTime.now().difference(report.timestamp) >
        const Duration(hours: 1)) {
      return;
    }

    final l10n = lookupAppLocalizations(localeController.locale);
    // For a paired person the name we saved, not the one the message gives.
    final reportedName = (member?.name ?? report.userName ?? '').trim();
    final name = reportedName.isEmpty ? report.userPhone : reportedName;
    final danger = (report.dangerType ?? DangerType.other).label(l10n);
    await localNotificationService.show(
      // One notification per person: an update replaces the last one, but an
      // unproven report never replaces a proven one.
      id: '${member?.publicKey}${report.userId}'.hashCode & 0x7fffffff,
      title: l10n.meshDangerTitle(name),
      body: member == null
          ? l10n.meshDangerBody(danger, report.userPhone)
          : l10n.pairDangerProven(danger, report.userPhone),
    );
  }
}

final meshInbox = MeshInbox();
