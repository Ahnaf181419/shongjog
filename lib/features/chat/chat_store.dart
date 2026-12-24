import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Persisted chat message record.
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? path;
  final String? source;
  final String? cardId;

  ChatMessage({
    required this.text,
    required this.isUser,
    DateTime? timestamp,
    this.path,
    this.source,
    this.cardId,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'text': text,
        'isUser': isUser,
        'ts': timestamp.toIso8601String(),
        if (path != null) 'path': path,
        if (source != null) 'source': source,
        if (cardId != null) 'cardId': cardId,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        text: j['text'] as String,
        isUser: j['isUser'] as bool,
        timestamp: DateTime.tryParse(j['ts'] as String? ?? '') ?? DateTime.now(),
        path: j['path'] as String?,
        source: j['source'] as String?,
        cardId: j['cardId'] as String?,
      );
}

/// Persists chat messages to a JSON file in the app documents directory.
///
/// Messages survive app restarts. The "Clear cache" action in Settings calls
/// [clear] to wipe all stored messages.
class ChatStore {
  static const _fileName = 'chat_history.json';

  /// Cap on persisted messages: history grows without bound otherwise, and
  /// every save is a full rewrite — 200 keeps the file and RAM footprint of a
  /// life-safety app predictable on low-end devices.
  static const int maxPersistedMessages = 200;

  @visibleForTesting
  Future<File> fileForTesting() async => _file();

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// Load all persisted messages (oldest first).
  Future<List<ChatMessage>> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final raw = await f.readAsString();
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      // A corrupt file must not silently masquerade as "no history": back it
      // up for recovery, then start fresh so the user isn't blocked.
      await _backupCorrupt(e);
      return [];
    }
  }

  /// Rename the history file to `<name>.corrupt` so a crash mid-write stays
  /// recoverable and the next save can't overwrite the evidence.
  Future<void> _backupCorrupt(Object error) async {
    try {
      final f = await _file();
      if (await f.exists()) {
        await f.rename('${f.path}.corrupt');
        debugPrint(
          '[ChatStore] unreadable history preserved as ${f.path}.corrupt ($error)',
        );
      }
    } catch (_) {}
  }

  /// Append [messages] to the store. Pass the full list to persist atomically.
  ///
  /// Only the most recent [maxPersistedMessages] are kept. The write goes to
  /// a temp file first and is renamed over the target, so a crash mid-write
  /// leaves either the old complete history or the new one — never a
  /// truncated file that load() would treat as empty.
  Future<void> save(List<ChatMessage> messages) =>
      _inTurn(() => _save(messages));

  /// One at a time, for every ChatStore: they all write the same file.
  static Future<void> _last = Future.value();
  static Future<void> _inTurn(Future<void> Function() work) =>
      _last = _last.then((_) => work());

  Future<void> _save(List<ChatMessage> messages) async {
    try {
      final f = await _file();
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
        debugPrint("[Catch] chat_store rename: $e");
      }
    } catch (e) { debugPrint("[Catch] chat_store: $e"); }
  }

  /// Delete all stored messages.
  Future<void> clear() {
    cleared.value++;
    return _inTurn(_clear);
  }

  /// Ticks when the person deletes the history: an open chat still holds it,
  /// and would write it back.
  static final cleared = ValueNotifier<int>(0);

  Future<void> _clear() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (e) { debugPrint("[Catch] chat_store: $e"); }
  }
}
