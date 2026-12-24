import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/core/local_notification_service.dart';

/// Offline Firestore: a write is accepted locally and never answered.
class _SilentFirestore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _SilentCollection();

  @override
  WriteBatch batch() => _SilentBatch();
}

class _SilentBatch extends Fake implements WriteBatch {
  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) {}

  @override
  Future<void> commit() => Completer<void>().future;
}

// ignore: subtype_of_sealed_class
class _SilentCollection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      const Stream.empty();

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => _SilentDoc();
}

// ignore: subtype_of_sealed_class
class _SilentDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late AdminBroadcastService service;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('admin_broadcast_test_');
    AdminBroadcastService.debugFilesDirOverride = tempDir.path;
    service = AdminBroadcastService();
  });

  tearDown(() async {
    AdminBroadcastService.debugFilesDirOverride = null;
    await service.clear();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('AdminMessage', () {
    test('toJson serializes all fields', () {
      final msg = AdminMessage(
        id: '123',
        text: 'বিজ্ঞপ্তি',
        timestamp: DateTime(2026, 7, 16, 12, 0),
        isRead: false,
      );
      final json = msg.toJson();
      expect(json['id'], '123');
      expect(json['text'], 'বিজ্ঞপ্তি');
      expect(json['ts'], '2026-07-16T12:00:00.000');
      expect(json['isRead'], false);
    });

    test('fromJson deserializes correctly', () {
      final json = {
        'id': '456',
        'text': 'সতর্কতা',
        'ts': '2026-07-16T10:30:00.000',
        'isRead': true,
      };
      final msg = AdminMessage.fromJson(json);
      expect(msg.id, '456');
      expect(msg.text, 'সতর্কতা');
      expect(msg.isRead, true);
    });

    test('fromJson handles missing fields gracefully', () {
      final json = <String, dynamic>{};
      final msg = AdminMessage.fromJson(json);
      expect(msg.id, '');
      expect(msg.text, '');
      expect(msg.isRead, false);
    });

    test('toJson/fromJson round trip preserves data', () {
      final msg = AdminMessage(
        id: '789',
        text: 'পরীক্ষা',
        timestamp: DateTime(2026, 7, 16, 14, 30),
        isRead: true,
      );
      final restored = AdminMessage.fromJson(msg.toJson());
      expect(restored.id, msg.id);
      expect(restored.text, msg.text);
      expect(restored.isRead, msg.isRead);
    });
  });

  group('AdminBroadcastService', () {
    test('starts with no messages', () {
      expect(service.messages, isEmpty);
      expect(service.unreadCount, 0);
    });

    test('addMessage stores message and increments count', () async {
      await service.addMessage('টেস্ট বার্তা');
      expect(service.messages.length, 1);
      expect(service.messages.first.text, 'টেস্ট বার্তা');
      expect(service.unreadCount, 1);
    });

    test('addMessage increments unread count', () async {
      await service.addMessage('বার্তা ১');
      await service.addMessage('বার্তা ২');
      expect(service.messages.length, 2);
      expect(service.unreadCount, 2);
    });

    test('messages are sorted newest-first', () async {
      await service.addMessage('প্রথম');
      await service.addMessage('দ্বিতীয়');
      expect(service.messages.first.text, 'দ্বিতীয়');
      expect(service.messages.last.text, 'প্রথম');
    });

    test('markAllAsRead clears unread count', () async {
      await service.addMessage('বার্তা ১');
      await service.addMessage('বার্তা ২');
      expect(service.unreadCount, 2);

      await service.markAllAsRead();
      expect(service.unreadCount, 0);
      expect(service.messages.every((m) => m.isRead), true);
    });

    test('markAllAsRead is idempotent', () async {
      await service.addMessage('টেস্ট');
      await service.markAllAsRead();
      await service.markAllAsRead();
      expect(service.unreadCount, 0);
    });

    test('clear empties messages and file', () async {
      await service.addMessage('বার্তা');
      expect(service.messages.length, 1);

      await service.clear();
      expect(service.messages, isEmpty);
      expect(service.unreadCount, 0);

      final f = File('${tempDir.path}/admin_broadcasts.json');
      expect(await f.exists(), false);
    });

    test('initialize loads persisted messages', () async {
      await service.addMessage('সংরক্ষিত বার্তা');
      expect(service.messages.length, 1);

      // Create a new service instance to test loading from disk
      final newService = AdminBroadcastService();
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await newService.initialize();
      expect(newService.messages.length, 1);
      expect(newService.messages.first.text, 'সংরক্ষিত বার্তা');
    });

    test('initialize handles corrupted file gracefully', () async {
      final f = File('${tempDir.path}/admin_broadcasts.json');
      await f.writeAsString('not valid json');

      final newService = AdminBroadcastService();
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await newService.initialize();
      expect(newService.messages, isEmpty);
    });

    test('notifyListeners fires on addMessage', () async {
      var notified = false;
      service.addListener(() => notified = true);
      await service.addMessage('টেস্ট');
      expect(notified, true);
    });

    test('notifyListeners fires on markAllAsRead', () async {
      await service.addMessage('টেস্ট');
      var notified = false;
      service.addListener(() => notified = true);
      await service.markAllAsRead();
      expect(notified, true);
    });

    test('notifyListeners does not fire when markAllAsRead has nothing to mark', () async {
      // Initialize first to avoid initialize() triggering notifyListeners
      await service.initialize();
      var notified = false;
      service.addListener(() => notified = true);
      await service.markAllAsRead();
      expect(notified, false);
    });
  });

  group('AdminBroadcastService Firestore sync', () {
    test('addMessage writes the message to Firestore', () async {
      final fakeFs = FakeFirebaseFirestore();
      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;

      await svc.addMessage('জরুরি বার্তা');

      final snap = await fakeFs.collection('broadcasts').get();
      expect(snap.docs.length, 1);
      expect(snap.docs.first.data()['text'], 'জরুরি বার্তা');
    });

    test('a broadcast written by another device merges into local messages',
        () async {
      final fakeFs = FakeFirebaseFirestore();
      // Simulate another device having already written a broadcast before
      // this device ever calls initialize().
      await fakeFs.collection('broadcasts').doc('remote-1').set({
        'id': 'remote-1',
        'text': 'অন্য ডিভাইস থেকে',
        'ts': DateTime(2026, 7, 20).toIso8601String(),
        'isRead': false,
      });

      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await svc.initialize();
      // The fake Firestore stream delivers its first snapshot asynchronously.
      await Future<void>.delayed(Duration.zero);

      expect(svc.messages.any((m) => m.id == 'remote-1'), isTrue);
      expect(svc.messages.firstWhere((m) => m.id == 'remote-1').text,
          'অন্য ডিভাইস থেকে');
    });

    test('merging a remote broadcast preserves this device\'s local read state',
        () async {
      final fakeFs = FakeFirebaseFirestore();
      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await svc.addMessage('বার্তা');
      final id = svc.messages.first.id;
      await svc.markAllAsRead();
      expect(svc.messages.first.isRead, isTrue);

      // Same doc arrives again via the stream (e.g. another field changed
      // remotely) — local isRead must not be clobbered back to false.
      await fakeFs.collection('broadcasts').doc(id).set({
        'id': id,
        'text': 'বার্তা',
        'ts': svc.messages.first.timestamp.toIso8601String(),
        'isRead': false,
      });
      await Future<void>.delayed(Duration.zero);

      expect(svc.messages.first.isRead, isTrue);
    });
  });

  group('AdminBroadcastService send result', () {
    setUp(() => AdminBroadcastService.debugFilesDirOverride = tempDir.path);

    test('an accepted broadcast reports sent', () async {
      final svc = AdminBroadcastService(firestore: FakeFirebaseFirestore());
      expect(await svc.addMessage('ঠিক আছে'), BroadcastResult.sent);
    });

    test('a rejected broadcast reports failed and is not listed as sent',
        () async {
      final fs = FakeFirebaseFirestore(
          securityRules: 'service cloud.firestore {'
              ' match /databases/{database}/documents {'
              ' match /broadcasts/{id} {'
              ' allow read: if true; allow write: if false; } } }');
      final svc = AdminBroadcastService(firestore: fs);
      expect(await svc.addMessage('প্রত্যাখ্যাত'), BroadcastResult.failed);
      expect(svc.messages, isEmpty);
      final saved =
          await File('${tempDir.path}/admin_broadcasts.json').readAsString();
      expect(saved, isNot(contains('প্রত্যাখ্যাত')));
    });

    test('a write the server never answers reports queued', () async {
      final svc = AdminBroadcastService(
        firestore: _SilentFirestore(),
        sendTimeout: const Duration(milliseconds: 10),
      );
      expect(await svc.addMessage('অফলাইন'), BroadcastResult.queued);
      expect(svc.messages, hasLength(1));
    });
  });

  // The whole point of these: an admin sends a broadcast and every other
  // device is supposed to surface it. Before this, a broadcast only ever
  // updated the in-app bell, so a phone that wasn't already looking at the
  // home screen showed nothing at all.
  group('AdminBroadcastService tray notifications', () {
    late List<({int id, String title, String body})> shown;

    setUp(() {
      shown = [];
      localNotificationService.debugSinkOverride =
          (id, title, body) async => shown.add((id: id, title: title, body: body));
    });

    tearDown(() => localNotificationService.debugSinkOverride = null);

    test('a broadcast from another device raises a notification', () async {
      final fakeFs = FakeFirebaseFirestore();
      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await svc.initialize();
      await Future<void>.delayed(Duration.zero); // drain first snapshot

      await fakeFs.collection('broadcasts').doc('remote-9').set({
        'id': 'remote-9',
        'text': 'বন্যার সতর্কতা জারি করা হয়েছে',
        'ts': DateTime(2026, 7, 25).toIso8601String(),
        'isRead': false,
      });
      await Future<void>.delayed(Duration.zero);

      expect(shown, hasLength(1));
      expect(shown.single.body, 'বন্যার সতর্কতা জারি করা হয়েছে');
      expect(shown.single.title, AdminBroadcastService.notificationTitle);
    });

    test('cold start does not re-notify for broadcasts already in the feed',
        () async {
      final fakeFs = FakeFirebaseFirestore();
      for (var i = 0; i < 3; i++) {
        await fakeFs.collection('broadcasts').doc('old-$i').set({
          'id': 'old-$i',
          'text': 'পুরোনো বার্তা $i',
          'ts': DateTime(2026, 7, 20).toIso8601String(),
          'isRead': false,
        });
      }

      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await svc.initialize();
      await Future<void>.delayed(Duration.zero);

      // They must still land in the feed...
      expect(svc.messages, hasLength(3));
      // ...but the first snapshot is a replay of the whole collection, not
      // three new events. Notifying here would fire the entire broadcast
      // history at the user on every single app launch.
      expect(shown, isEmpty);
    });

    test('an admin is not notified about the broadcast they just sent',
        () async {
      final fakeFs = FakeFirebaseFirestore();
      final svc = AdminBroadcastService(firestore: fakeFs);
      AdminBroadcastService.debugFilesDirOverride = tempDir.path;
      await svc.initialize();
      await Future<void>.delayed(Duration.zero);

      await svc.addMessage('আমার নিজের বার্তা');
      await Future<void>.delayed(Duration.zero);

      // addMessage inserts locally before writing, so the echo snapshot finds
      // the id already present and produces nothing fresh.
      expect(svc.messages, hasLength(1));
      expect(shown, isEmpty);
    });

    test('redelivering the same broadcast reuses its notification id, so a '
        'stream reconnect replaces rather than stacks', () {
      final first = AdminBroadcastService.notificationId('remote-9');
      final second = AdminBroadcastService.notificationId('remote-9');
      expect(first, second);
      expect(first, isNonNegative);
      // Android notification ids are 32-bit signed; a raw microsecond
      // timestamp would overflow.
      expect(first, lessThanOrEqualTo(0x7fffffff));
      expect(AdminBroadcastService.notificationId('remote-8'), isNot(first));
    });
  });
}
