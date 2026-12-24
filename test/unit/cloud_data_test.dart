import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/privacy/cloud_data.dart';
import 'package:shongjog/features/privacy/online_choice.dart';

class _Store extends FakeFirebaseFirestore {
  bool offline = false;

  @override
  Future<void> waitForPendingWrites() =>
      offline ? Completer<void>().future : Future.value();

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    if (path == cutAt) throw FirebaseException(plugin: 'x', code: 'unavailable');
    if (strict && _hidden.contains(path)) {
      throw FirebaseException(plugin: 'x', code: 'permission-denied');
    }
    return super.collection(path);
  }

  /// The connection breaks when this collection is reached.
  String? cutAt;

  /// As the rules on the server are today: nobody deletes anything, and two
  /// collections cannot even be asked about.
  bool strict = false;
  static const _hidden = {'safety_reports', 'campaigns'};

  @override
  Future<void> maybeThrowSecurityException(String path, Object method) async {
    if (strict && '$method' == 'Method.delete') {
      throw FirebaseException(plugin: 'x', code: 'permission-denied');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(
      {OnlineChoice.coordinatorsKey: true}));

  late _Store store;
  late MockFirebaseAuth auth;
  late CloudData data;

  Future<void> fill({bool anonymous = true}) async {
    store = _Store();
    auth = MockFirebaseAuth(
        signedIn: true, mockUser: MockUser(uid: 'me', isAnonymous: anonymous));
    data = CloudData(
        firestore: store,
        auth: auth,
        patience: const Duration(milliseconds: 200));
    for (final c in [
      'safety_reports', 'community_reports', 'campaign_contacts', 'campaigns', //
      'report_photos', 'answer_reports',
    ]) {
      for (final owner in ['me', 'other']) {
        await store.collection(c).doc(owner).set({
          'ownerUid': owner,
          'status': 'pending',
          'description': 'words',
          'locationLabel': 'place',
        });
      }
    }
    await store.collection('users').doc('me').set({'uid': 'me', 'name': 'k'});
  }

  Set<String> left() => {
        for (final e in (jsonDecode(store.dump()) as Map).entries)
          for (final id in (e.value as Map).keys) '${e.key}/$id',
      };

  test('deletes all of this person’s and nothing of anybody else’s', () async {
    await fill();
    final r = await data.deleteMine();
    expect((r.deleted, r.interrupted), (8, false));
    expect(r.refused, isEmpty);
    expect(left(), {
      'safety_reports/other', 'community_reports/other', //
      'campaign_contacts/other', 'campaigns/other',
      'report_photos/other', 'answer_reports/other',
    });
    expect(auth.currentUser, isNull);
    expect((await OnlineChoice.read()).coordinators, isFalse);
  });

  test('under today’s rules it says what stayed and keeps the account',
      () async {
    await fill();
    store.strict = true;
    final r = await data.deleteMine();
    expect(r.interrupted, isFalse);
    expect(r.deleted, 0);
    expect(r.refused, CloudPart.values.toSet());
    // The own words and name are gone all the same.
    expect(r.emptied, 2);
    final dump = store.dump();
    expect(dump, isNot(contains('"name": "k"')));
    expect(
        (await store.collection('community_reports').doc('me').get())
            .data()!['description'],
        '');
    expect(
        (await store.collection('community_reports').doc('other').get())
            .data()!['description'],
        'words',
        reason: 'somebody else’s');
    expect(auth.currentUser?.uid, 'me');

    final anyway = await data.deleteMine(accountAnyway: true);
    expect(anyway.refused, isNot(contains(CloudPart.account)));
    expect(auth.currentUser, isNull);
  });

  test('cut off half-way, a second run finishes the job', () async {
    await fill();
    store.cutAt = 'campaigns';
    final first = await data.deleteMine();
    expect(first.interrupted, isTrue);
    expect((await OnlineChoice.read()).coordinators, isTrue);
    expect(first.deleted, 4);
    expect(auth.currentUser?.uid, 'me', reason: 'or the rest is orphaned');
    store.cutAt = null;
    final second = await data.deleteMine();
    expect((second.deleted, second.interrupted), (4, false));
    expect(left().where((d) => d.endsWith('/me')), isEmpty);
  });

  test('offline it gives up instead of claiming anything', () async {
    await fill();
    store.offline = true;
    final r = await data.deleteMine();
    expect((r.deleted, r.interrupted), (0, true));
    expect((await OnlineChoice.read()).coordinators, isTrue,
        reason: 'or "in danger" would silently stop reaching anybody');
    expect(left(), contains('safety_reports/me'));
  });

  test('a coordinator’s own account is left alone', () async {
    await fill(anonymous: false);
    final r = await data.deleteMine(accountAnyway: true);
    expect(r.refused, {CloudPart.account});
    expect(auth.currentUser, isNotNull);
  });
}
