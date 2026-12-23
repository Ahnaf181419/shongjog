import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/model_manager.dart';
import '../chat/chat_store.dart';
import '../contacts/contact_model.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../mesh_comm/mesh_service.dart';
import '../pairing/identity.dart';
import '../places/place.dart';
import 'backup_file.dart';
import 'data_inventory.dart';

/// HouseholdStore's own namespace, read directly: its `load` gives an empty
/// household when the store fails, and a backup must not.
const _household = FlutterSecureStorage(
  aOptions: AndroidOptions(
    resetOnError: false,
    storageNamespace: 'shongjog_household',
  ),
);

/// What a backup holds, checked and ready to show before it is restored.
class Backup {
  Backup._(this.made, this.values, this.chat);

  final DateTime? made;
  final Map<String, Object> values;
  final List<ChatMessage>? chat;

  Set<DataGroup> get groups => {
        for (final k in values.keys) dataKeys[k]!.group!,
        if (chat != null) DataGroup.chat,
      };

  /// How many entries of [group], or null where a number says nothing.
  int? count(DataGroup group) =>
      group == DataGroup.chat ? chat?.length : _count(group, values);

  /// Throws a [BackupException] when a part cannot be read, so that a half
  /// readable file replaces nothing.
  factory Backup.fromJson(Map<String, dynamic> j) {
    try {
      final values = <String, Object>{};
      (j['values'] as Map<String, dynamic>).forEach((k, v) {
        final known = dataKeys[k];
        // A key from a newer version, or one that no longer travels.
        if (known?.group == null || v == null) return;
        final type = known!.type;
        final value = v is List ? List<String>.from(v) : v as Object;
        final fits = type == String
            ? value is String
            : type == int
                ? value is int
                : type == bool
                    ? value is bool
                    : value is List<String>;
        if (!fits) throw const FormatException('type');
        values[k] = value;
      });
      for (final g in DataGroup.values) {
        _count(g, values); // reads every list
      }
      return Backup._(
        DateTime.tryParse('${j['made']}'),
        values,
        (j['chat'] as List?)
            ?.map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
            .toList(),
      );
    } catch (_) {
      throw const BackupException(BackupProblem.damaged);
    }
  }

  static int? _count(DataGroup group, Map<String, Object> values) {
    int size(String key, int Function(String) read) {
      final raw = values[key];
      return raw == null ? 0 : read(raw as String);
    }

    return switch (group) {
      DataGroup.family => size('pref_household_profile', (raw) {
          // `decode` turns broken text into an empty household.
          jsonDecode(raw) as Map<String, dynamic>;
          return HouseholdProfile.decode(raw).members.length;
        }),
      DataGroup.places => size(
          'pref_places',
          (raw) => [
                for (final p in jsonDecode(raw) as List)
                  Place.fromJson(p as Map<String, dynamic>),
              ].length),
      DataGroup.contacts => size(
          'pref_custom_contacts', (raw) => Contact.decodeList(raw).length),
      _ => null,
    };
  }
}

abstract final class MyData {
  static const _channel = MethodChannel('dev.hackathon.shongjog/files');

  // ── Reading and writing one key ──────────────────────────────────────

  /// Throws when the encrypted store cannot be read.
  static Future<Object?> _read(SharedPreferences prefs, String key) async {
    final plain = prefs.get(key);
    if (plain != null || !dataKeys[key]!.secret) {
      return plain is List ? List<String>.from(plain) : plain;
    }
    try {
      return await _household.read(key: key);
    } on MissingPluginException {
      return null;
    }
  }

  /// Puts [value] in place, or removes the key for null. Throws if it is not
  /// there afterwards.
  static Future<void> _write(
      SharedPreferences prefs, String key, Object? value) async {
    final secret = dataKeys[key]!.secret;
    if (secret) {
      try {
        value == null
            ? await _household.delete(key: key)
            : await _household.write(key: key, value: value as String);
        // Only now: a crash before this leaves the older plain copy or none.
        if (await _household.read(key: key) == value) {
          await prefs.remove(key);
          return;
        }
      } catch (_) {
        // Below: HouseholdStore reads a plain copy first and moves it over
        // when the encrypted store works again.
      }
      if (value == null) throw StateError('not removed');
    }
    final done = switch (value) {
      null => await prefs.remove(key),
      final String v => await prefs.setString(key, v),
      final int v => await prefs.setInt(key, v),
      final bool v => await prefs.setBool(key, v),
      final List<String> v => await prefs.setStringList(key, v),
      _ => false,
    };
    if (!done) throw StateError('not saved');
  }

  // ── Backup ───────────────────────────────────────────────────────────

  /// Everything the person entered. Throws rather than leave something out.
  static Future<Map<String, dynamic>> collect({required bool chat}) async {
    // Moves the planner's old family into the household, if that is still due.
    await HouseholdStore.load();
    final prefs = await SharedPreferences.getInstance();
    final values = <String, Object>{};
    for (final e in dataKeys.entries) {
      if (e.value.group == null) continue;
      final value = await _read(prefs, e.key);
      if (value == null) continue;
      try {
        Backup._count(e.value.group!, {e.key: value});
      } catch (_) {
        // Broken here already, and the app shows it as empty. In the backup it
        // would make the whole file unreadable.
        debugPrint('[MyData] ${e.key} is broken, left out');
        continue;
      }
      values[e.key] = value;
    }
    return {
      'made': DateTime.now().toUtc().toIso8601String(),
      'values': values,
      if (chat)
        'chat': [for (final m in await ChatStore().load()) m.toJson()],
    };
  }

  /// The same view of what is on this phone now, to show beside a backup.
  static Future<Backup> current() async =>
      Backup.fromJson(await collect(chat: true));

  /// Replace [groups] on this phone by what is in [backup]. Keys that the
  /// backup lacks stay. Everything is put back if any part fails; then this
  /// throws.
  static Future<void> restore(Backup backup, Set<DataGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    final incoming = {
      for (final e in backup.values.entries)
        if (groups.contains(dataKeys[e.key]!.group)) e.key: e.value,
    };
    // Read all of it before touching any of it.
    final before = {
      for (final key in incoming.keys) key: await _read(prefs, key),
    };
    final touched = <String>[];
    try {
      for (final e in incoming.entries) {
        touched.add(e.key);
        await _write(prefs, e.key, e.value);
      }
      final chat = backup.chat;
      if (chat != null && groups.contains(DataGroup.chat)) {
        await _replaceChat(chat);
      }
    } catch (e) {
      debugPrint('[MyData] restore failed: ${e.runtimeType}');
      for (final key in touched) {
        try {
          await _write(prefs, key, before[key]);
        } catch (_) {
          // Go on: the others can still be put back.
        }
      }
      rethrow;
    }
  }

  static Future<void> _replaceChat(List<ChatMessage> chat) async {
    final file = File(
        '${(await getApplicationDocumentsDirectory()).path}/chat_history.json');
    // ChatStore hides a failed write. This does not.
    final next = File('${file.path}.restore');
    await next.writeAsString(
        jsonEncode([for (final m in chat) m.toJson()]), flush: true);
    await next.rename(file.path);
  }

  // ── Delete ───────────────────────────────────────────────────────────

  /// Delete everything this app keeps on the phone, and the AI model too if
  /// [model]. Goes through every part even when one fails. False when
  /// something is left.
  static Future<bool> deleteAll({required bool model}) async {
    var clean = true;
    Future<void> part(String name, Future<void> Function() work) async {
      try {
        await work().timeout(const Duration(seconds: 20));
      } on MissingPluginException {
        // Nothing of the kind on this platform.
      } catch (e) {
        clean = false;
        debugPrint('[MyData] $name not deleted: ${e.runtimeType}');
      }
    }

    // First whatever could write something new.
    await part('mesh', () async {
      if (meshService.isRunning) await meshService.stop();
    });
    await part('schedule', () async {
      if (!Platform.isAndroid) return;
      await Workmanager().cancelByUniqueName(warningCheckTask);
    });
    await part('notifications', () async {
      if (!Platform.isAndroid) return;
      await FlutterLocalNotificationsPlugin().cancelAll();
    });
    if (model) {
      await part('download', () async {
        if (Platform.isAndroid) await FileDownloader().cancelAll();
      });
      await part('model', modelManager.resetSession);
    }
    await part('household', _household.deleteAll);
    await part('identity', Identity.storage.deleteAll);
    await part('keys', const FlutterSecureStorage().deleteAll);
    // Reports waiting to be sent, and copies of the ones that were.
    await part('cloud cache', () async {
      if (Firebase.apps.isEmpty) return;
      final store = FirebaseFirestore.instance;
      await store.terminate();
      await store.clearPersistence();
    });
    await part('files', () async {
      final ok = await _empty(await getApplicationDocumentsDirectory(), model);
      if (!ok) throw const FileSystemException();
    });
    await part('cache', () async {
      if (!await _empty(await getTemporaryDirectory(), model)) {
        throw const FileSystemException();
      }
    });
    await part('preferences', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      for (final key in prefs.getKeys()) {
        if (model || !isModelKey(key)) await prefs.remove(key);
      }
    });
    return clean;
  }

  static Future<bool> _empty(Directory dir, bool model) async {
    var ok = true;
    if (!await dir.exists()) return true;
    await for (final f in dir.list()) {
      if (!model && isModelFile(f.uri.pathSegments.lastWhere((s) => s != ''))) {
        continue;
      }
      try {
        await f.delete(recursive: true);
      } on PathNotFoundException {
        // Gone by itself.
      } catch (_) {
        ok = false;
      }
    }
    return ok;
  }

  // ── The phone's side ─────────────────────────────────────────────────

  /// Android's "save as" page. True once the file was read back whole, false
  /// if the person went back. Throws when it could not be written.
  static Future<bool> saveFile(String name, Uint8List bytes) async =>
      await _channel
          .invokeMethod<bool>('save', {'name': name, 'bytes': bytes}) ??
      false;

  /// The chosen file, or null if the person went back.
  static Future<Uint8List?> pickFile() =>
      _channel.invokeMethod<Uint8List>('open');

  /// Start again from the splash screen. Several parts of the app keep their
  /// data in memory and would write the old state back. False where that is
  /// not possible: then the person has to do it.
  static Future<bool> restartApp() async {
    try {
      await _channel.invokeMethod<void>('restart');
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// The name `scheduleWarningCheck` gives its job.
@visibleForTesting
const warningCheckTask = 'shongjog_warning_check';
