import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/device_registry_service.dart';
import 'package:shongjog/core/firebase_auth_service.dart';
import 'package:shongjog/features/cloud_ai/cloud_ai_service.dart';
import 'package:shongjog/features/privacy/online_choice.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';
import 'package:shongjog/features/weather/weather_service.dart';

import '../fake_admin_auth.dart';

/// As the rules were before: nobody deletes a row.
class _NoDelete extends FakeFirebaseFirestore {
  @override
  Future<void> maybeThrowSecurityException(String path, Object method) async {
    if ('$method' == 'Method.delete') {
      throw FirebaseException(plugin: 'x', code: 'permission-denied');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore store;
  late SafetyStatusService service;
  var n = 0;

  void choose(bool? coordinators) {
    SharedPreferences.setMockInitialValues(
        {OnlineChoice.coordinatorsKey: ?coordinators});
    store = FakeFirebaseFirestore();
    service = SafetyStatusService(firestore: store);
  }

  /// Presses the button and gives back what the coordinators got for it.
  Future<Map<String, dynamic>?> press(String status) async {
    final id = 'r${n++}';
    service.setMyReport(SafetyReport(
      id: id,
      userId: 'me',
      userName: 'করিম',
      userPhone: '01700000000',
      status: status,
      lat: 23.8,
      lon: 90.4,
      timestamp: DateTime.now(),
    ));
    await pumpEventQueue();
    return (await store.collection('safety_reports').doc(id).get()).data();
  }

  test('yes: coordinators get both statuses in full', () async {
    choose(true);
    expect((await press('safe'))?['userPhone'], '01700000000');
    expect((await press('danger'))?['lat'], 23.8);
  });

  test('not asked yet: danger goes out in full, "safe" stays here', () async {
    choose(null);
    expect(await press('safe'), isNull);
    expect((await press('danger'))?['userName'], 'করিম');
  });

  test('no: nothing goes to coordinators, not even danger', () async {
    choose(false);
    expect(await press('danger'), isNull);
    expect(await press('safe'), isNull);
  });

  test('"safe" after a known danger calls it off, once and with nothing else',
      () async {
    choose(null);
    await press('danger');
    await OnlineChoice.save(coordinators: false);
    final off = await press('safe');
    expect(off?['status'], 'safe');
    expect(off?['userId'], 'me');
    expect(off?['userName'], isNull);
    expect(off?['userPhone'], '');
    expect(off?.keys, isNot(contains('lat')));
    expect(await press('safe'), isNull);
  });

  test('the name is listed only after a yes, and a no takes it out', () async {
    choose(null);
    final registry =
        DeviceRegistryService(firestore: store, uidProvider: () => 'u1');
    final row = store.collection('users').doc('u1');
    SharedPreferences.setMockInitialValues({'user_name': 'করিম'});
    await registry.registerSelf();
    expect((await row.get()).exists, isFalse);
    await registry.unlist();
    expect((await row.get()).exists, isFalse, reason: 'a no lists nobody');
    await OnlineChoice.save(coordinators: true);
    await registry.registerSelf();
    expect((await row.get())['name'], 'করিম');
    await registry.unlist();
    expect((await row.get()).exists, isFalse);
  });

  test('where nothing can be deleted yet, at least the name goes', () async {
    SharedPreferences.setMockInitialValues({});
    final old = _NoDelete();
    final row = old.collection('users').doc('u1');
    await row.set({'uid': 'u1', 'name': 'করিম'});
    await DeviceRegistryService(firestore: old, uidProvider: () => 'u1')
        .unlist();
    expect((await row.get())['name'], '');
  });

  test('after an update: off the list, and "safe" calls off an old danger',
      () async {
    choose(null);
    SharedPreferences.setMockInitialValues(
        {'pref_has_onboarded': true, 'user_name': 'করিম'});
    final row = store.collection('users').doc('u1');
    await row.set({'uid': 'u1', 'name': 'করিম'});
    final registry =
        DeviceRegistryService(firestore: store, uidProvider: () => 'u1');
    addTearDown(registry.dispose);
    await registry.initialize();
    await pumpEventQueue();
    expect((await row.get()).exists, isFalse);
    expect((await press('safe'))?['userPhone'], '');
    expect(await press('safe'), isNull);
    expect(await OnlineChoice.takeOver(), isFalse, reason: 'only once');
  });

  test('a new install starts with nothing to call off', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await OnlineChoice.takeOver(), isFalse);
    choose(null);
    expect(await press('safe'), isNull);
  });

  test('danger pressed before there ever was internet arrives later',
      () async {
    choose(null);
    final cloudAuth = FakeAdminAuth(hasClaim: false)..offline = true;
    await cloudAuth.signOut();
    service = SafetyStatusService(
        firestore: store,
        auth: FirebaseAuthService(auth: cloudAuth),
        retry: const Duration(milliseconds: 20));
    expect(await press('danger'), isNull);
    cloudAuth.offline = false;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final sent = (await store.collection('safety_reports').get()).docs.single;
    expect(sent['status'], 'danger');
    expect(sent['ownerUid'], isNotEmpty);
    // The rules accept a report only under the account's own id.
    expect(sent['userId'], sent['ownerUid']);
  });

  group('danger that waits for an account', () {
    late FakeAdminAuth account;
    SafetyStatusService start() => SafetyStatusService(
        firestore: store,
        auth: FirebaseAuthService(auth: account),
        retry: const Duration(milliseconds: 20));
    Future<int> sent() async =>
        (await store.collection('safety_reports').get()).docs.length;

    setUp(() async {
      choose(null);
      account = FakeAdminAuth(hasClaim: false)..offline = true;
      await account.signOut();
      service = SafetyStatusService(
          firestore: store,
          auth: FirebaseAuthService(auth: account),
          retry: const Duration(days: 1));
      expect(await press('danger'), isNull);
    });

    test('goes at the next start', () async {
      account.offline = false;
      start().initialize();
      await pumpEventQueue();
      expect(await sent(), 1);
      start().initialize();
      await pumpEventQueue();
      expect(await sent(), 1);
      expect((await SharedPreferences.getInstance())
          .getString(SafetyStatusService.untoldKey), isNull);
    });

    test('does not go after a no', () async {
      await OnlineChoice.save(coordinators: false);
      account.offline = false;
      start().initialize();
      await pumpEventQueue();
      expect(await sent(), 0);
    });
  });

  test('no question leaves the phone before a yes', () async {
    SharedPreferences.setMockInitialValues({});
    connectivityProvider.debugSetOnline(true);
    addTearDown(() => connectivityProvider.debugSetOnline(false));
    final ai = CloudAiService.singleKey('k');
    expect(await ai.isOnline, isFalse);
    await expectLater(ai.generate('q'), throwsA(isA<Exception>()));
    await OnlineChoice.save(ai: true);
    expect(await ai.isOnline, isTrue);
  });

  test('the weather service gets the area, not the house', () {
    final q = WeatherService.uri(lat: 23.812345, lon: 90.412345).queryParameters;
    expect((q['latitude'], q['longitude']), ('23.81', '90.41'));
  });
}
