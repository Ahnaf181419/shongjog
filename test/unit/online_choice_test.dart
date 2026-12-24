import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/device_registry_service.dart';
import 'package:shongjog/features/cloud_ai/cloud_ai_service.dart';
import 'package:shongjog/features/privacy/online_choice.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';
import 'package:shongjog/features/weather/weather_service.dart';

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
    await registry.removeName();
    expect((await row.get()).exists, isFalse, reason: 'a no lists nobody');
    await OnlineChoice.save(coordinators: true);
    await registry.registerSelf();
    expect((await row.get())['name'], 'করিম');
    await registry.removeName();
    expect((await row.get())['name'], '');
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
