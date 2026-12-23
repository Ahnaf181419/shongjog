import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
// Resolved transitively via flutter_secure_storage, like the one below.
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/chat/chat_store.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/my_data/backup_file.dart';
import 'package:shongjog/features/my_data/data_inventory.dart';
import 'package:shongjog/features/my_data/my_data.dart';

class _FakePaths extends PathProviderPlatform {
  _FakePaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => '$path/docs';
  @override
  Future<String?> getTemporaryPath() async => '$path/tmp';
}

Matcher _problem(BackupProblem p) => throwsA(
    isA<BackupException>().having((e) => e.problem, 'problem', p));

class _BrokenStore extends TestFlutterSecureStoragePlatform {
  _BrokenStore() : super({});
  @override
  Future<String?> read(
          {required String key, required Map<String, String> options}) =>
      throw PlatformException(code: 'broken');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('my_data_test_');
    Directory('${dir.path}/docs').createSync();
    Directory('${dir.path}/tmp').createSync();
    PathProviderPlatform.instance = _FakePaths(dir.path);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('the backup file', () {
    late Uint8List file;
    setUp(() async => file = await sealBackup({'a': 'রহিমা'}, 'পাসওয়ার্ড১'));

    test('opens with its password and shows nothing without it', () async {
      expect(await openBackup(file, 'পাসওয়ার্ড১'), {'a': 'রহিমা'});
      await expectLater(openBackup(file, 'পাসওয়ার্ড২'),
          _problem(BackupProblem.wrongPassword));
      expect(utf8.decode(file, allowMalformed: true), isNot(contains('রহিমা')));
      expect(await sealBackup({'a': 'রহিমা'}, 'পাসওয়ার্ড১'), isNot(file),
          reason: 'fresh salt and nonce');
    });

    test('says what is wrong with it', () {
      expect(() => checkBackup(Uint8List(0)),
          _problem(BackupProblem.notABackup));
      expect(() => checkBackup(Uint8List.fromList(utf8.encode('a photo' * 9))),
          _problem(BackupProblem.notABackup));
      expect(() => checkBackup(Uint8List.fromList(file)..[8] = 2),
          _problem(BackupProblem.newerVersion));
      expect(() => checkBackup(Uint8List.sublistView(file, 0, 20)),
          _problem(BackupProblem.damaged));
      expect(
          () => checkBackup(Uint8List.sublistView(file, 0, file.length - 1)),
          _problem(BackupProblem.damaged));
      for (final at in [9, 25, 40, file.length - 40, file.length - 1]) {
        final broken = Uint8List.fromList(file);
        broken[at] ^= 1;
        expect(() => checkBackup(broken), _problem(BackupProblem.damaged),
            reason: 'byte $at');
      }
    });

    test('version 1 keeps its key settings', () async {
      // Argon2id v19, m=19456, t=2, p=1. A change makes every backup unreadable.
      final key = await backupKey('password', List.filled(16, 1));
      expect(key, hasLength(32));
      expect(base64.encode(key), _argonVector);
    });
  });

  Future<void> fill() async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'Rahima',
      'pref_places': '[]',
      'pref_auto_read': true,
      'family_medical': <String>['diabetes'],
      'user_id': 'u-1',
      'pref_cloud_household': true,
      'pref_lock_card': '{}',
      'installed_models': 'x',
      'active_model_variant': 'e2b',
    });
    FlutterSecureStorage.setMockInitialValues(
        {'gemini_api_key': 'SECRET', 'identity_seed': 'SEED'});
    await HouseholdStore.addMember(
        const HouseholdMember(name: 'Salma', relation: '', bloodGroup: 'O+'));
    await HouseholdStore.updatePlan((_) => '{"done": ["water"]}');
  }

  Future<void> writeChat(String text) => File('${dir.path}/docs/chat_history.json')
      .writeAsString(jsonEncode([
        ChatMessage(text: text, isUser: true).toJson(),
      ]));

  test('a backup has what was entered, and no secrets', () async {
    await fill();
    final all = await MyData.collect(chat: false);
    expect((all['values'] as Map).keys.toSet(), {
      'user_name', 'pref_places', 'pref_auto_read',
      'pref_household_profile', 'pref_our_plan', //
    });
    expect(all.containsKey('chat'), isFalse);
    expect(jsonEncode(all), allOf(contains('Salma'), isNot(contains('SE'))));
    // Typed in the old planner, so by now part of the household.
    expect((all['values'] as Map)['pref_household_profile'],
        contains('diabetes'));
  });

  test('a backup fails rather than leave the family out', () async {
    await fill();
    FlutterSecureStoragePlatform.instance = _BrokenStore();
    await expectLater(MyData.collect(chat: false), throwsA(anything));
  });

  group('restoring', () {
    Backup backupOf(Map<String, dynamic> content) =>
        Backup.fromJson(jsonDecode(jsonEncode(content)) as Map<String, dynamic>);

    test('brings back only the chosen parts, and removes nothing else',
        () async {
      await fill();
      await writeChat('old question');
      final backup = backupOf(await MyData.collect(chat: true));
      expect(backup.count(DataGroup.family), 1);
      expect(backup.count(DataGroup.chat), 1);

      SharedPreferences.setMockInitialValues(
          {'user_name': 'New', 'user_phone': '017', 'pref_auto_read': false});
      FlutterSecureStorage.setMockInitialValues({});
      await writeChat('new question');
      await MyData.restore(backup, {DataGroup.me, DataGroup.family});

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'Rahima');
      expect(prefs.getString('user_phone'), '017', reason: 'not in the file');
      expect(prefs.getBool('pref_auto_read'), isFalse, reason: 'not chosen');
      expect((await HouseholdStore.load()).members.single.bloodGroup, 'O+');
      expect((await ChatStore().load()).single.text, 'new question');

      await MyData.restore(backup, {DataGroup.chat});
      expect((await ChatStore().load()).single.text, 'old question');
    });

    test('puts everything back when one part fails', () async {
      await fill();
      final backup = backupOf(await MyData.collect(chat: false))
        ..values['user_name'] = 'Changed';
      final withChat = backupOf({
        ...await MyData.collect(chat: false),
        'values': {...backup.values},
        'chat': <Object>[],
      });
      // The chat comes last, and cannot be written here.
      Directory('${dir.path}/docs').deleteSync(recursive: true);
      await expectLater(
          MyData.restore(withChat, DataGroup.values.toSet()), throwsA(anything));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'Rahima');
      expect((await HouseholdStore.load()).members.single.name, 'Salma');
      Directory('${dir.path}/docs').createSync();
    });

    test('refuses a file with anything unreadable in it', () {
      for (final values in [
        {'user_name': 5},
        {'pref_places': 'not json'},
        {'pref_household_profile': 'not json'},
        {'pref_custom_contacts': '{'},
        {'pref_auto_read': 'x'},
      ]) {
        expect(() => Backup.fromJson({'values': values}),
            _problem(BackupProblem.damaged),
            reason: '$values');
      }
      expect(() => Backup.fromJson({}), _problem(BackupProblem.damaged));
      // From a newer version, or something that must not come from a file.
      final other = Backup.fromJson({
        'values': {'pref_new': 1, 'identity_seed': 'x', 'user_id': 'u-9'},
      });
      expect(other.values, isEmpty);
    });
  });

  test('deleting leaves only the model, and that too if asked', () async {
    await fill();
    final docs = '${dir.path}/docs';
    await writeChat('question');
    Directory('$docs/mesh_chat').createSync();
    File('$docs/mesh_chat/a.json').writeAsStringSync('[]');
    File('$docs/pending_sms.json').writeAsStringSync('[]');
    File('$docs/model_e2b.litertlm').writeAsStringSync('model');
    File('${dir.path}/tmp/mesh_voice_1.m4a').writeAsStringSync('voice');
    List<String> left() => [
          for (final f in dir.listSync(recursive: true))
            if (f is File) f.uri.pathSegments.last,
        ];

    await MyData.deleteAll(model: false);
    final prefs = await SharedPreferences.getInstance();
    expect(left(), ['model_e2b.litertlm']);
    expect(prefs.getKeys(), {'installed_models', 'active_model_variant'});
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    expect((await HouseholdStore.load()).isEmpty, isTrue);

    await MyData.deleteAll(model: true);
    expect(left(), isEmpty);
    expect(prefs.getKeys(), isEmpty);
  });
}

/// From the reference implementation, libargon2.
const _argonVector = 'FGlXh8itGiEPkJl4VLoHXFF7l5JO1RPiRKoFjEigPqM=';
