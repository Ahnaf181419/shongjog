import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'mesh_models.dart';

/// Persisted mesh chat message record.
class MeshChatMessage {
  final String senderId;
  final String senderName;
  final String text;
  final MessageType type;
  final String? filePath;
  final int? hopCount;
  final DateTime timestamp;

  MeshChatMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.type,
    this.filePath,
    this.hopCount,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  MeshChatMessage.fromMesh(MeshMessage m)
      : this(
          senderId: m.senderId,
          senderName: m.senderName,
          text: m.text,
          type: m.type,
          filePath: m.filePath,
          hopCount: m.hopCount,
          timestamp: m.timestamp,
        );

  /// Whether this message was sent by the local device.
  bool get isMe => senderId == kMeshSelfId;

  Map<String, dynamic> toJson() => {
        'senderId': senderId,
        'senderName': senderName,
        'text': text,
        'type': type.name,
        if (filePath != null) 'filePath': filePath,
        if (hopCount != null) 'hopCount': hopCount,
        'ts': timestamp.toIso8601String(),
      };

  factory MeshChatMessage.fromJson(Map<String, dynamic> j) =>
      MeshChatMessage(
        senderId: j['senderId'] as String,
        senderName: j['senderName'] as String,
        text: j['text'] as String,
        type: MessageType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => MessageType.text,
        ),
        filePath: j['filePath'] as String?,
        hopCount: j['hopCount'] as int?,
        timestamp:
            DateTime.tryParse(j['ts'] as String? ?? '') ?? DateTime.now(),
      );

  /// Convert to a [MeshMessage] for display in the UI.
  MeshMessage toMeshMessage() => MeshMessage(
        senderId: senderId,
        senderName: senderName,
        text: text,
        type: type,
        filePath: filePath,
        hopCount: hopCount,
        timestamp: timestamp,
      );
}

/// Persists mesh chat messages per-peer to JSON files in the app documents
/// directory. Each peer conversation gets its own file keyed by the
/// display name (not the endpoint ID, which changes on restart).
class MeshChatStore {
  static const _dirName = 'mesh_chat';

  /// Cap on persisted messages per peer: bounds file size and the full
  /// rewrite we do on every save (see ChatStore.maxPersistedMessages).
  static const int maxPersistedMessages = 200;

  /// The filename key used before names were hashed. Every Bangla letter
  /// becomes `_`, so all names of one length shared a file.
  static String _legacyKey(String id) =>
      id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  /// Filename for a name. Plain ASCII names keep their old file; any other
  /// name gets a hash of the whole name so two people never share one.
  static String _key(String id) {
    final legacy = _legacyKey(id);
    if (legacy == id) return id;
    // Two 32-bit FNV-1a passes with different seeds: 64 bits, no dependency.
    String fnv(int h) {
      for (final b in utf8.encode(id)) {
        h = ((h ^ b) * 0x01000193) & 0xffffffff;
      }
      return h.toRadixString(16).padLeft(8, '0');
    }

    return 'n_${fnv(0x811c9dc5)}${fnv(0x01234567)}';
  }

  Future<Directory> _dir() async {
    final dir = await getApplicationDocumentsDirectory();
    final meshDir = Directory('${dir.path}/$_dirName');
    if (!await meshDir.exists()) {
      await meshDir.create(recursive: true);
    }
    return meshDir;
  }

  Future<File> _fileForKey(String key) async {
    final dir = await _dir();
    return File('${dir.path}/${_key(key)}.json');
  }

  Future<File> _legacyFile(String name) async =>
      File('${(await _dir()).path}/${_legacyKey(name)}.json');

  /// Splits an old shared file into one file per person, once.
  ///
  /// Received messages carry their sender, so they go to the right person. A
  /// sent message only does when the file held a single person's chat; from a
  /// mixed file it stays in `<file>.mixed` rather than being shown to the
  /// wrong one.
  Future<void> _splitLegacy(String displayName) async {
    if (_legacyKey(displayName) == displayName) return;
    final old = await _legacyFile(displayName);
    if (!await old.exists()) return;
    try {
      final all = (jsonDecode(await old.readAsString()) as List)
          .map((e) => MeshChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
      final names = {for (final m in all) if (!m.isMe) m.senderName};
      if (names.isEmpty || (names.length == 1 && names.first == displayName)) {
        await old.rename((await _fileForKey(displayName)).path);
        return;
      }
      for (final name in names) {
        if (_legacyKey(name) != _legacyKey(displayName)) continue;
        if (await (await _fileForKey(name)).exists()) continue;
        await save(name,
            all.where((m) => !m.isMe && m.senderName == name).toList());
      }
      await old.rename('${old.path}.mixed');
    } catch (e) {
      await _backupCorrupt(old, e);
    }
  }

  /// Load all persisted messages for a peer by display name (oldest first).
  /// Handles migration from old endpoint-ID-keyed files transparently.
  Future<List<MeshChatMessage>> load(String displayName,
      {String? oldEndpointId}) async {
    var out = <MeshChatMessage>[];
    await _enqueue(() async {
      out = await _read(displayName, oldEndpointId: oldEndpointId);
    });
    return out;
  }

  /// [load] without the queue, for jobs already running in it.
  Future<List<MeshChatMessage>> _read(String displayName,
      {String? oldEndpointId}) async {
    // Try display-name key first.
    final f = await _fileForKey(displayName);
    if (!await f.exists()) await _splitLegacy(displayName);
    if (await f.exists()) {
      try {
        final raw = await f.readAsString();
        final list = jsonDecode(raw) as List;
        return list
            .map((e) => MeshChatMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (e) {
        // A corrupt file must not silently masquerade as "no history": back
        // it up for recovery, then start fresh so the user isn't blocked.
        await _backupCorrupt(f, e);
        return [];
      }
    }

    // Migration: check for old endpoint-ID-keyed file and rename it.
    if (oldEndpointId != null && oldEndpointId.isNotEmpty) {
      final oldFile = await _fileForKey(oldEndpointId);
      if (await oldFile.exists()) {
        try {
          await oldFile.rename(f.path);
          final raw = await f.readAsString();
          final list = jsonDecode(raw) as List;
          return list
              .map((e) => MeshChatMessage.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (e) {
          // Migration can fail mid-way with the corrupt file already moved
          // to the new name: preserve it there, don't drop it silently.
          await _backupCorrupt(f, e);
          // Fall through to empty.
        }
      }
    }

    return [];
  }

  /// Rename [f] to `<name>.corrupt` so a crash mid-write stays recoverable
  /// and the next save can't overwrite the evidence. No-op if [f] is gone.
  Future<void> _backupCorrupt(File f, Object error) async {
    try {
      if (await f.exists()) {
        await f.rename('${f.path}.corrupt');
        debugPrint(
          '[MeshChatStore] unreadable history preserved as ${f.path}.corrupt ($error)',
        );
      }
    } catch (_) {}
  }

  /// Persist the full message list for a peer by display name. Only the most
  /// recent [maxPersistedMessages] are kept. The write goes to a temp file
  /// first and is renamed over the target, so a crash mid-write leaves either
  /// the old complete history or the new one — never a truncated file that
  /// load() would treat as empty.
  Future<void> save(String displayName, List<MeshChatMessage> messages) async {
    try {
      final f = await _fileForKey(displayName);
      // Oldest-first list: the newest messages are at the end.
      final kept = messages.length > maxPersistedMessages
          ? messages.sublist(messages.length - maxPersistedMessages)
          : messages;
      final raw = jsonEncode(kept.map((m) => m.toJson()).toList());
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(raw);
      try {
        await tmp.rename(f.path);
      } catch (e) {
        // Rename failed: remove the tmp debris, leave the old file intact.
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (_) {}
        debugPrint('[MeshChatStore] rename failed: $e');
      }
    } catch (e) {
      debugPrint('[MeshChatStore] save failed: $e');
    }
  }

  /// Tail of the queue that [load], [append] and [clearPeer] run in. Append reads,
  /// adds and rewrites the file, so two at once would drop a message. Static
  /// because the inbox and the chat screen each hold their own store.
  static Future<void> _queue = Future.value();

  Future<void> _enqueue(Future<void> Function() job) => _queue =
      _queue.then((_) => job()).catchError((Object e) =>
          debugPrint('[MeshChatStore] queued write failed: $e'));

  /// Append a single message to the store for a peer by display name.
  Future<void> append(String displayName, MeshChatMessage message) =>
      _enqueue(() async {
        final existing = await _read(displayName);
        existing.add(message);
        await save(displayName, existing);
      });

  /// Delete all stored messages for a peer by display name.
  Future<void> clearPeer(String displayName) => _enqueue(() async {
        try {
          final f = await _fileForKey(displayName);
          // Split first, so an old shared file can't bring this chat back.
          await _splitLegacy(displayName);
          if (await f.exists()) await f.delete();
          if (_legacyKey(displayName) != displayName) {
            final mixed = File('${(await _legacyFile(displayName)).path}.mixed');
            if (await mixed.exists()) await mixed.delete();
          }
        } catch (_) {}
      });

  /// Delete all mesh chat history.
  Future<void> clearAll() async {
    try {
      final dir = await _dir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
