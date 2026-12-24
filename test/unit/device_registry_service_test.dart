import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/device_registry_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Listing needs the person's yes (online_choice_test.dart covers the no).
  const agreed = {'pref_online_coordinators': true};
  setUp(() => SharedPreferences.setMockInitialValues(agreed));

  group('RegisteredDevice', () {
    test('is online while its heartbeat is inside the online window', () {
      final d = RegisteredDevice(
        uid: 'u1',
        name: 'রহিম',
        lastSeen: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
      );
      expect(d.isOnline, isTrue);
    });

    test('ages out to offline once the heartbeat goes stale — a backgrounded '
        'phone stops heartbeating, so this needs no explicit sign-out', () {
      final d = RegisteredDevice(
        uid: 'u1',
        name: 'রহিম',
        lastSeen: DateTime.now()
            .toUtc()
            .subtract(DeviceRegistryService.onlineWindow +
                const Duration(minutes: 1)),
      );
      expect(d.isOnline, isFalse);
    });

    test('the online window is longer than the heartbeat interval, so one '
        'dropped write does not flip a live device to offline', () {
      expect(DeviceRegistryService.onlineWindow,
          greaterThan(DeviceRegistryService.heartbeatInterval * 2));
    });

    test('a device that never checked in is offline, not online-by-default',
        () {
      const d = RegisteredDevice(uid: 'u1', name: '');
      expect(d.isOnline, isFalse);
    });

    test('fromJson falls back to the doc id when the uid field is absent', () {
      final d = RegisteredDevice.fromJson('doc-abc', const {});
      expect(d.uid, 'doc-abc');
      expect(d.name, '');
      expect(d.lastSeen, isNull);
    });
  });

  group('DeviceRegistryService', () {
    test('registerSelf writes this device into the users collection',
        () async {
      SharedPreferences.setMockInitialValues({...agreed, 'user_name': 'করিম'});
      final fs = FakeFirebaseFirestore();
      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => 'u1');

      await svc.registerSelf();

      final doc = await fs.collection('users').doc('u1').get();
      expect(doc.exists, isTrue);
      expect(doc.data()!['name'], 'করিম');
      expect(doc.data()!['lastSeen'], isA<String>());
    });

    test('registerSelf writes only the keys firestore.rules allows', () async {
      final fs = FakeFirebaseFirestore();
      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => 'u1');

      await svc.registerSelf();

      final doc = await fs.collection('users').doc('u1').get();
      expect(doc.data()!.keys, unorderedEquals(['uid', 'name', 'lastSeen']));
    });

    test('registerSelf is a no-op before anonymous sign-in lands', () async {
      final fs = FakeFirebaseFirestore();
      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => null);

      await svc.registerSelf();

      final snap = await fs.collection('users').get();
      expect(snap.docs, isEmpty);
    });

    test('registerSelf swallows a throwing uid lookup — FirebaseAuth.instance '
        'throws synchronously when no Firebase app exists, and that must not '
        'take down app boot', () async {
      final fs = FakeFirebaseFirestore();
      final svc = DeviceRegistryService(
        firestore: fs,
        uidProvider: () => throw StateError('[core/no-app]'),
      );

      await expectLater(svc.registerSelf(), completes);
    });

    test('devices registered by other phones appear in the roster', () async {
      final fs = FakeFirebaseFirestore();
      final now = DateTime.now().toUtc();
      await fs.collection('users').doc('other-1').set({
        'uid': 'other-1',
        'name': 'ফাতেমা',
        'lastSeen': now.toIso8601String(),
      });
      await fs.collection('users').doc('other-2').set({
        'uid': 'other-2',
        'name': 'সাকিব',
        'lastSeen': now.subtract(const Duration(hours: 3)).toIso8601String(),
      });

      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => 'u1');
      await svc.initialize();
      // The roster stream is no longer opened by initialize() — every install
      // calls that at boot, and firestore.rules now restricts reading the
      // users collection to self-or-admin. The admin panel calls
      // refreshSubscription() on login; these tests stand in for it.
      svc.refreshSubscription();
      await Future<void>.delayed(Duration.zero);
      addTearDown(svc.dispose);

      // 2 remote + this device's own registration.
      expect(svc.totalDevices, 3);
      expect(svc.onlineCount, 2); // other-1 and self
      expect(svc.offlineCount, 1); // other-2, last seen 3h ago
    });

    test('the roster puts online devices first — an admin scanning it during '
        'an incident cares who is reachable now', () async {
      final fs = FakeFirebaseFirestore();
      final now = DateTime.now().toUtc();
      await fs.collection('users').doc('stale').set({
        'name': 'পুরোনো',
        'lastSeen': now.subtract(const Duration(days: 2)).toIso8601String(),
      });
      await fs.collection('users').doc('live').set({
        'name': 'সক্রিয়',
        'lastSeen': now.toIso8601String(),
      });

      final svc =
          DeviceRegistryService(firestore: fs, uidProvider: () => null);
      await svc.initialize();
      // The roster stream is no longer opened by initialize() — every install
      // calls that at boot, and firestore.rules now restricts reading the
      // users collection to self-or-admin. The admin panel calls
      // refreshSubscription() on login; these tests stand in for it.
      svc.refreshSubscription();
      await Future<void>.delayed(Duration.zero);
      addTearDown(svc.dispose);

      expect(svc.devices.first.name, 'সক্রিয়');
      expect(svc.devices.last.name, 'পুরোনো');
    });

    test('notifies listeners when a new device joins', () async {
      final fs = FakeFirebaseFirestore();
      final svc =
          DeviceRegistryService(firestore: fs, uidProvider: () => null);
      await svc.initialize();
      // The roster stream is no longer opened by initialize() — every install
      // calls that at boot, and firestore.rules now restricts reading the
      // users collection to self-or-admin. The admin panel calls
      // refreshSubscription() on login; these tests stand in for it.
      svc.refreshSubscription();
      await Future<void>.delayed(Duration.zero);
      addTearDown(svc.dispose);

      var notified = false;
      svc.addListener(() => notified = true);

      await fs.collection('users').doc('newcomer').set({
        'name': 'নতুন',
        'lastSeen': DateTime.now().toUtc().toIso8601String(),
      });
      await Future<void>.delayed(Duration.zero);

      expect(notified, isTrue);
      expect(svc.totalDevices, 1);
    });

    test('initialize is idempotent', () async {
      final fs = FakeFirebaseFirestore();
      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => 'u1');
      await svc.initialize();
      await svc.initialize();
      addTearDown(svc.dispose);
      expect(svc.isInitialized, isTrue);
    });
  });

  group('roster is admin-gated', () {
    // The users collection carries every user's real name and the role flag
    // identifying the current admin. firestore.rules now allows reading it
    // only for self-or-admin, so initialize() — which EVERY install runs at
    // boot — must not open the roster stream.
    test('initialize registers this device but does not read the roster',
        () async {
      final fs = FakeFirebaseFirestore();
      await fs.collection('users').doc('other-1').set({
        'uid': 'other-1',
        'name': 'করিম',
        'lastSeen': DateTime.now().toUtc().toIso8601String(),
      });

      final svc = DeviceRegistryService(firestore: fs, uidProvider: () => 'u1');
      await svc.initialize();
      await Future<void>.delayed(Duration.zero);
      addTearDown(svc.dispose);

      expect(svc.totalDevices, 0,
          reason: 'no roster should be held before the admin role is claimed');

      // Claiming admin opens it.
      svc.refreshSubscription();
      await Future<void>.delayed(Duration.zero);
      expect(svc.totalDevices, greaterThan(0));
    });
  });
}
