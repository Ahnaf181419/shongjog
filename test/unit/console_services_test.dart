import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/core/answer_report_service.dart';
import 'package:shongjog/core/cloud_write.dart';
import 'package:shongjog/core/community_report_service.dart';
import 'package:shongjog/core/firebase_auth_service.dart';
import 'package:shongjog/core/local_notification_service.dart';
import 'package:shongjog/features/community/community_report_models.dart';
import 'package:shongjog/features/damage_scanner/damage_scan_service.dart';
import 'package:shongjog/features/places/places_screen.dart';
import 'package:shongjog/features/places/places_store.dart';

import '../fake_admin_auth.dart';

/// An open store in which only the admin log refuses writes.
const _noLog = 'service cloud.firestore {'
    ' match /databases/{database}/documents {'
    ' match /audit_log/{id} { allow read: if true; allow write: if false; }'
    ' match /community_reports/{id} { allow read, write: if true; }'
    ' match /report_photos/{id} { allow read: if true; allow write: if false; }'
    ' } }';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late FakeFirebaseFirestore cloud;
  late FirebaseAuthService citizen;
  final shown = <String>[];

  Future<FirebaseAuthService> admin() async {
    final auth = FirebaseAuthService(auth: FakeAdminAuth(hasClaim: true));
    expect(await auth.signInAdmin('a@example.org', 'x'),
        AdminSignInResult.success);
    return auth;
  }

  /// Lives in [district], or has chosen no place.
  Future<void> live(String? district) async {
    SharedPreferences.setMockInitialValues({});
    if (district == null) return;
    await PlacesStore.save([(await PlacesStore.placeForDistrict(district))!]);
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('console_test_');
    AdminBroadcastService.debugFilesDirOverride = dir.path;
    cloud = FakeFirebaseFirestore();
    citizen = FirebaseAuthService(auth: FakeAdminAuth(hasClaim: false));
    shown.clear();
    localNotificationService.debugSinkOverride =
        (id, title, body) async => shown.add(body);
  });
  tearDown(() {
    localNotificationService.debugSinkOverride = null;
    AdminBroadcastService.debugFilesDirOverride = null;
    dir.deleteSync(recursive: true);
  });

  Future<void> broadcast(String id, {Object? areas, DateTime? at}) =>
      cloud.doc('broadcasts/$id').set({
        'id': id,
        'text': 'পানি বাড়ছে',
        'ts': (at ?? DateTime.now()).toIso8601String(),
        'isRead': false,
        'areas': ?areas,
      });

  group('areas', () {
    test('only a phone with a place there shows it and is notified', () async {
      await live('Khulna');
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await settle();
      await broadcast('here', areas: ['Satkhira', 'Khulna']);
      await broadcast('elsewhere', areas: ['Sylhet']);
      await broadcast('all');
      await broadcast('broken', areas: 'Sylhet');
      await settle();

      expect(phone.messages.map((m) => m.id),
          unorderedEquals(['here', 'all', 'broken']));
      expect(phone.unreadCount, 3);
      expect(shown, hasLength(3));
      expect(shown, contains('সাতক্ষীরা, খুলনা: পানি বাড়ছে'));

      // Another place, and the one for it appears.
      await live('Sylhet');
      await settle();
      expect(phone.messages.map((m) => m.id),
          unorderedEquals(['elsewhere', 'all', 'broken']));
    });

    test('a phone with no place chosen sees every broadcast', () async {
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await settle();
      await broadcast('b', areas: ['Sylhet']);
      await settle();
      expect(phone.messages, hasLength(1));
      expect(shown.single, startsWith('সিলেট'));
    });

    // These towns are closer to the middle of a neighbouring district.
    for (final (town, lat, lon, district) in [
      ('Teknaf', 20.86, 92.30, "Cox's Bazar"),
      ('St Martin', 20.62, 92.32, "Cox's Bazar"),
      ('Kuakata', 21.82, 90.12, 'Patuakhali'),
      ('Hatiya', 22.29, 91.10, 'Noakhali'),
      ('Banshkhali', 22.03, 91.95, 'Chattogram'),
      ('Mathbaria', 22.29, 89.96, 'Pirojpur'),
    ]) {
      test('a phone that found itself in $town gets the one for $district',
          () async {
        await PlacesStore.save([await placeAt(lat, lon)]);
        final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
        await phone.initialize();
        await settle();
        await broadcast('here', areas: [district]);
        await broadcast('far', areas: ['Rangpur']);
        await settle();
        expect(phone.messages.map((m) => m.id), ['here']);
        expect(shown, hasLength(1));
      });
    }

    test('cleared messages do not ring again with the next one', () async {
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await settle();
      await broadcast('old');
      await settle();
      await phone.clear();
      shown.clear();
      await broadcast('new');
      await settle();
      expect(shown, hasLength(1));
    });

    test('one that was refused while the app was closed is not listed',
        () async {
      final auth = await admin();
      File('${dir.path}/admin_broadcasts.json').writeAsStringSync(jsonEncode([
        AdminMessage(id: 'lost', text: 'x', timestamp: DateTime.now()).toJson()
      ]));
      await broadcast('sent');
      final console = AdminBroadcastService(firestore: cloud, auth: auth);
      await console.initialize();
      await settle();
      expect(console.messages.map((m) => m.id), ['sent']);
    });

    test('a broadcast goes out with its areas and a log entry', () async {
      final console =
          AdminBroadcastService(firestore: cloud, auth: await admin());
      expect(await console.addMessage('বন্যা', areas: ['Khulna']),
          BroadcastResult.sent);
      final sent = (await cloud.collection('broadcasts').get()).docs.single;
      expect(sent.data()['areas'], ['Khulna']);
      final entry = (await cloud.doc('audit_log/${sent.id}').get()).data()!;
      expect(entry['action'], 'broadcast');
      expect(entry['target'], sent.id);
      expect(entry['actor'], 'a@example.org');
      expect(entry['actorUid'], 'account-1');

      await console.addMessage('সবার জন্য');
      final all = (await cloud.collection('broadcasts').get())
          .docs
          .firstWhere((d) => d.id != sent.id);
      expect(all.data().containsKey('areas'), isFalse,
          reason: 'older rules refuse the key');
    });
  });

  group('receipts', () {
    Future<List<Map<String, dynamic>>> receipts(String id) async =>
        (await cloud.collection('broadcasts/$id/receipts').get())
            .docs
            .map((d) => {'id': d.id, ...d.data()})
            .toList();

    test('the id is the hash firestore.rules works out', () {
      // printf 'b1:ana' | sha256sum
      expect(AdminBroadcastService.receiptId('b1', 'ana'),
          Process.runSync('sh', ['-c', "printf 'b1:ana' | sha256sum"])
              .stdout
              .toString()
              .split(' ')
              .first);
    });

    test('one per phone, first delivered, then seen, without a name', () async {
      await broadcast('b1');
      await broadcast('old', at: DateTime.now().subtract(const Duration(days: 8)));
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await settle();
      final id = AdminBroadcastService.receiptId('b1', 'anon-1');
      expect(await receipts('b1'), [
        {'id': id, 'seen': false}
      ]);
      expect(await receipts('old'), isEmpty);

      await phone.markRead('b1');
      await settle();
      expect(await receipts('b1'), [
        {'id': id, 'seen': true}
      ]);
      final console =
          AdminBroadcastService(firestore: cloud, auth: await admin());
      expect(await console.reach('b1'), (delivered: 1, seen: 1));
    });

    test('nothing for a broadcast that is not shown, nor from an admin',
        () async {
      await live('Khulna');
      await broadcast('b1', areas: ['Sylhet']);
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await phone.markAllAsRead();
      await settle();
      final console =
          AdminBroadcastService(firestore: cloud, auth: await admin());
      await console.initialize();
      await settle();
      expect(console.messages, hasLength(1), reason: 'an admin sees them all');
      expect(await receipts('b1'), isEmpty);
    });

    test('of many phones only a few answer, and the count allows for it',
        () async {
      final console =
          AdminBroadcastService(firestore: cloud, auth: await admin());
      await console.addMessage('Flood', phones: 1000);
      final sent = (await cloud.collection('broadcasts').get()).docs.single;
      expect(sent.data()['oneIn'], 40);
      final receipts = sent.reference.collection('receipts');
      await receipts.doc('a').set({'seen': true});
      await receipts.doc('b').set({'seen': false});
      expect(await console.reach(sent.id), (delivered: 80, seen: 40));

      // A phone that is not one in a million stays silent.
      await broadcast('b1');
      await cloud.doc('broadcasts/b1').update({'oneIn': 1 << 27});
      final phone = AdminBroadcastService(firestore: cloud, auth: citizen);
      await phone.initialize();
      await settle();
      expect(await cloud.collection('broadcasts/b1/receipts').get()
          .then((s) => s.docs), isEmpty);
    });

    test('unknown is not zero', () async {
      expect(await AdminBroadcastService(auth: citizen).reach('b1'), isNull);
    });
  });

  group('damage reports', () {
    final report = CommunityReport(
        id: 'r1', damageType: DamageType.flood, createdAt: DateTime(2026));
    final photo = Uint8List.fromList([1, 2, 3]);

    test('the photo is a document of its own', () async {
      final mine = CommunityReportService(firestore: cloud, auth: citizen);
      expect(await mine.submit(report, photo: photo),
          (report: WriteResult.sent, photo: WriteResult.sent));
      final doc = (await cloud.doc('report_photos/r1').get()).data()!;
      expect(doc.keys, unorderedEquals(['ownerUid', 'jpeg']));
      expect(doc['ownerUid'], 'anon-1');
      expect(await mine.photo('r1'), photo);
      expect(await mine.photo('none'), isNull);
    });

    test('without an account nothing is promised', () async {
      final account = FakeAdminAuth(hasClaim: false)..offline = true;
      await account.signOut();
      final mine = CommunityReportService(
          firestore: cloud, auth: FirebaseAuthService(auth: account));
      expect(await mine.submit(report, photo: photo),
          (report: WriteResult.failed, photo: null));
      expect(mine.reports, isEmpty, reason: 'the form still holds it');
      account.offline = false;
      expect((await mine.submit(report)).report, WriteResult.sent);
    });

    test('a refused photo does not take the report with it', () async {
      final store = FakeFirebaseFirestore(securityRules: _noLog);
      final mine = CommunityReportService(firestore: store, auth: citizen);
      expect(await mine.submit(report, photo: photo),
          (report: WriteResult.sent, photo: WriteResult.failed));
      expect((await store.doc('community_reports/r1').get()).exists, isTrue);
    });

    test('a decision is logged and says when', () async {
      final console =
          CommunityReportService(firestore: cloud, auth: await admin());
      await cloud.doc('community_reports/r1').set(report.toJson());
      await console.initialize();
      await settle();
      expect(await console.approve('r1'), WriteResult.sent);
      final doc = (await cloud.doc('community_reports/r1').get()).data()!;
      final entry =
          await cloud.doc('audit_log/r1_${doc['reviewedAt']}').get();
      expect(entry.data()!['action'], 'report_approved');
      expect(doc.toString(), isNot(contains('example.org')),
          reason: 'the reporter can read this document');
      await settle();
      expect(console.reviewedReports().single.reviewedAt!.toIso8601String(),
          doc['reviewedAt']);
    });

    test('a refused decision goes back to waiting', () async {
      final store = FakeFirebaseFirestore(securityRules: _noLog);
      await store.doc('community_reports/r1').set(report.toJson());
      final console =
          CommunityReportService(firestore: store, auth: await admin());
      await console.initialize();
      await settle();
      expect(await console.approve('r1'), WriteResult.failed);
      expect(console.pendingReports(), hasLength(1));
    });

    test('a deleted report leaves the console', () async {
      await cloud.doc('community_reports/r1').set(report.toJson());
      final console =
          CommunityReportService(firestore: cloud, auth: await admin());
      await console.initialize();
      await settle();
      expect(console.reports, hasLength(1));
      await cloud.doc('community_reports/r1').delete();
      await settle();
      expect(console.reports, isEmpty);
    });
  });

  test('offline is queued, a late refusal still undoes', () async {
    final answer = Completer<void>();
    var undone = false;
    final result = await cloudWrite(() => answer.future,
        wait: const Duration(milliseconds: 5),
        onRefused: () async => undone = true);
    expect(result, WriteResult.queued);
    answer.completeError(StateError('refused'));
    await settle();
    expect(undone, isTrue);
  });

  group('AI answer reports', () {
    test('sends what the rules accept, cut to size', () async {
      final service = AnswerReportService(firestore: cloud, auth: citizen);
      expect(
          await service.send(
              question: 'প' * 600, answer: 'x' * 5000, reason: 'dangerous'),
          isTrue);
      final doc = (await cloud.collection('answer_reports').get()).docs.single;
      expect(
          doc.data().keys,
          unorderedEquals(
              ['ownerUid', 'question', 'answer', 'reason', 'createdAt']));
      expect((doc['question'] as String).runes, hasLength(500));
      expect(doc['answer'], hasLength(4000));
      expect(doc['ownerUid'], 'anon-1');
      expect(doc['createdAt'], isA<Timestamp>());
    });

    test('says no when it cannot go out', () async {
      final service = AnswerReportService(firestore: cloud, auth: citizen);
      expect(await service.send(question: 'q', answer: 'a', reason: 'huh'),
          isFalse);
      expect(
          await AnswerReportService(auth: citizen)
              .send(question: 'q', answer: 'a', reason: 'wrong'),
          isFalse,
          reason: 'no Firebase at all');
    });

    test('an admin marks one reviewed, with a log entry', () async {
      final service = AnswerReportService(firestore: cloud, auth: await admin());
      await service.send(question: 'q', answer: 'a', reason: 'wrong');
      final id = (await service.latest().first).single.id;
      expect(await service.markReviewed(id), WriteResult.sent);
      final after = (await service.latest().first).single;
      final at = after.reviewedAt!.toIso8601String();
      expect((await cloud.doc('audit_log/${id}_$at').get())['action'],
          'answer_reviewed');
    });
  });
}
