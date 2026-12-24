import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The version in pubspec.yaml; `test/unit/crash_log_test.dart` compares them.
const appVersion = '0.0.1+1';

/// One error: when, in which version, what kind, and where in the code.
class CrashNote {
  const CrashNote(this.at, this.version, this.type, this.frames);

  final DateTime at;
  final String version;
  final String type;
  final List<String> frames;

  Map<String, dynamic> toJson() => {
        'at': at.toUtc().toIso8601String(),
        'version': version,
        'type': type,
        'frames': frames,
      };

  static CrashNote fromJson(Map<String, dynamic> j) => CrashNote(
        DateTime.parse(j['at'] as String),
        j['version'] as String,
        j['type'] as String,
        List<String>.from(j['frames'] as List),
      );

  @override
  String toString() =>
      [at.toUtc().toIso8601String(), 'v$version', type, ...frames].join('\n');
}

/// The last few errors, on this phone only. Never sent by the app.
///
/// The error's own message is left out on purpose: it can quote a name, a
/// number or an answer from a server. The stack is reduced to lines that name
/// a place in the code.
class CrashLog {
  static const fileName = 'crash_log.json';
  static const maxNotes = 10;
  static const maxFrames = 12;
  static const _maxLine = 200;
  static final _frame = RegExp(r'^#\d+\s+[^\n]*\((?:package|dart):[^()\s]+\)$');

  final List<CrashNote> _notes = [];
  File? _file;

  /// Newest first.
  List<CrashNote> get notes => List.unmodifiable(_notes);

  /// Read what earlier runs left. Errors from before this answers are kept in
  /// memory and written then.
  Future<void> start({Directory? directory}) async {
    try {
      final dir = directory ?? await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      if (await file.exists()) {
        try {
          _notes.addAll([
            for (final n in jsonDecode(await file.readAsString()) as List)
              CrashNote.fromJson(n as Map<String, dynamic>),
          ]);
        } catch (_) {
          // Cut off by the crash itself: start a new list.
        }
      }
      _file = file;
      _save();
    } catch (_) {
      // No folder, no log. Nothing else may suffer from that.
    }
  }

  /// Called from the global error handlers, so it must never throw.
  void add(Object error, StackTrace? stack) {
    try {
      final note = CrashNote(DateTime.now(), appVersion,
          _short('${error.runtimeType}'), framesOf('${stack ?? ''}'));
      // A widget that fails to build does so on every frame.
      final last = _notes.firstOrNull;
      if (last != null &&
          last.type == note.type &&
          listEquals(last.frames, note.frames)) {
        return;
      }
      _notes.insert(0, note);
      _save();
    } catch (_) {
      // Better no note than an error about an error.
    }
  }

  @visibleForTesting
  static List<String> framesOf(String stack) => [
        for (final line in stack.split('\n').map((l) => l.trim()))
          if (_frame.hasMatch(line)) _short(line),
      ].take(maxFrames).toList();

  static String _short(String s) =>
      s.length > _maxLine ? s.substring(0, _maxLine) : s;

  void _save() {
    if (_notes.length > maxNotes) _notes.removeRange(maxNotes, _notes.length);
    // At once, not in the background: the app may be about to die.
    if (_notes.isNotEmpty) {
      _file?.writeAsStringSync(
          jsonEncode([for (final n in _notes) n.toJson()]),
          flush: true);
    }
  }

  /// Throws when the file cannot be removed.
  Future<void> clear() async {
    final file = _file;
    if (file != null && await file.exists()) await file.delete();
    _notes.clear();
  }
}

final CrashLog crashLog = CrashLog();
