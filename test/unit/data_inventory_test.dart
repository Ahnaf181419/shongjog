import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/my_data/data_inventory.dart';
import 'package:shongjog/features/my_data/my_data.dart';

/// Every key the code stores something under must be in the inventory, with a
/// decision: in the backup, or not and why. Otherwise something a person typed
/// is silently missing from their backup.
void main() {
  final sources = {
    for (final f in Directory('lib').listSync(recursive: true))
      if (f is File &&
          f.path.endsWith('.dart') &&
          !f.path.contains('/l10n/') &&
          !f.path.endsWith('data_inventory.dart'))
        f.path: f.readAsStringSync(),
  };

  Iterable<String> keysIn(String source) sync* {
    for (final pattern in [
      // Anything named like a preference.
      r"'(pref_[a-z0-9_]+)'",
      // prefs.setString('user_name', ...), storage.write(key: 'hf_token', ...)
      r"\b[sg]et(?:String|Int|Bool|Double|StringList)\(\s*'([^'$]+)'",
      r"\.(?:write|read)\(\s*key:\s*'([^'$]+)'",
      // static const _familyKey = 'family_reports';
      r"const (?:String )?_?\w*(?:[kK]ey|Label)\w* =\s*'([a-z0-9_]+)'",
      r"const (?:String )?_k[A-Z]\w* =\s*'([a-z0-9_]+)'",
    ]) {
      yield* RegExp(pattern).allMatches(source).map((m) => m[1]!);
    }
  }

  test('every stored key is in the inventory', () {
    final found = <String, String>{};
    sources.forEach((path, source) {
      for (final key in keysIn(source)) {
        found[key] = path;
      }
    });
    expect(found.keys, containsAll(['user_name', 'pref_places', 'hf_token']),
        reason: 'the patterns still find something');
    // Named like a key in the code, but never stored under.
    const notStored = <String>{};
    final missing = {...found}
      ..removeWhere((k, _) => dataKeys.containsKey(k) || notStored.contains(k));
    expect(missing, isEmpty,
        reason: 'add each to lib/features/my_data/data_inventory.dart');
  });

  test('no secret key is ever in a backup', () {
    for (final key in [
      'identity_seed', 'gemini_api_key', 'gemini_api_keys', 'hf_token', //
    ]) {
      expect(dataKeys[key]!.group, isNull, reason: key);
    }
  });

  test('the model is told apart from personal files', () {
    for (final f in [
      'model_e2b.litertlm', 'kb_vectors_256.bin', 'gecko.tflite',
      'model_e2b.litertlm.xnnpack_cache', 'tokenizer.model',
      'com.bbflight.background_downloader123', //
    ]) {
      expect(isModelFile(f), isTrue, reason: f);
    }
    for (final f in [
      ...dataFiles.keys, 'mesh_voice_1.m4a', 'mesh_image_1.jpg',
      'chat_history.json.corrupt', 'IMG.task.jpg', 'map_tiles', //
    ]) {
      expect(isModelFile(f), isFalse, reason: f);
    }
    expect(isModelKey('installed_models'), isTrue);
    expect(dataKeys.keys.where(isModelKey), ['active_model_variant']);
  });

  test('deleting cancels the job under the name it was scheduled with', () {
    expect(sources['lib/features/warnings/warning_check.dart'],
        contains("const _task = '$warningCheckTask';"));
  });
}
