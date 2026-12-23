import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

import '../features/safe_beacon/sms_queue.dart';

/// File-backed [SmsQueueStore] in app-private documents storage.
///
/// The queue it backs holds emergency SMS that could not be sent because the
/// device was offline — the *expected* state in this app, not an edge case.
/// Before this existed the queue lived in a widget's `State`, so navigating
/// away or letting Android reclaim the backgrounded app silently discarded
/// messages the UI had already promised would be delivered
/// ("{count}জনকে জানানো হবে সংযোগ ফিরলে।").
///
/// Failure handling matches the repo's other JSON-list stores
/// (`mesh_chat_store.dart`, `chat_store.dart`): any read failure yields an
/// empty list, any write failure is logged and swallowed. A store that throws
/// would take down the safety screen, which is strictly worse than losing a
/// queued retry.
class FileSmsQueueStore implements SmsQueueStore {
  static const _fileName = 'pending_sms.json';

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  @override
  Future<List<String>> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return [];
      final raw = await f.readAsString();
      final list = jsonDecode(raw) as List;
      return list.cast<String>();
    } catch (e) {
      debugPrint('FileSmsQueueStore: load failed: $e');
      return [];
    }
  }

  @override
  Future<void> save(List<String> entries) async {
    try {
      final f = await _file();
      // Temp-file + rename: `writeAsString` truncates first, so a crash or a
      // dead battery mid-write would lose the whole queue rather than the one
      // entry being added. A rename is atomic within a filesystem.
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(entries), flush: true);
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('FileSmsQueueStore: save failed: $e');
    }
  }
}

/// In-memory [SmsQueueStore]. The queue logic is identical; only the
/// persistence target changes.
///
/// Used by widget tests, where the file-backed store cannot work: it resolves
/// the app documents directory through path_provider, whose Android
/// implementation is a JNI call that never returns under `flutter test`, so
/// the first persist would hang the test rather than fail it.
class MemorySmsQueueStore implements SmsQueueStore {
  List<String> entries = [];

  @override
  Future<List<String>> load() async => List.of(entries);

  @override
  Future<void> save(List<String> newEntries) async {
    entries = List.of(newEntries);
  }
}
