import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/firebase_auth_service.dart';

import '../fake_admin_auth.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('FirebaseAuthService', () {
    test('ensureSignedIn signs in when no user is present', () async {
      final auth = MockFirebaseAuth(signedIn: false);
      final svc = FirebaseAuthService(auth: auth);

      expect(svc.uid, isNull);
      await svc.ensureSignedIn();
      expect(svc.uid, isNotNull);
    });

    test('ensureSignedIn is a no-op when already signed in', () async {
      final auth = MockFirebaseAuth(signedIn: true);
      final svc = FirebaseAuthService(auth: auth);
      final before = svc.uid;

      await svc.ensureSignedIn();

      expect(svc.uid, before);
    });

    Future<bool?> savedFlag() async => (await SharedPreferences.getInstance())
        .getBool(FirebaseAuthService.prefIsAdminDevice);

    test('an account with the admin claim is signed in as admin', () async {
      final auth = FakeAdminAuth(hasClaim: true);
      final svc = FirebaseAuthService(auth: auth);

      expect(await svc.signInAdmin('a@example.org', 'pw'),
          AdminSignInResult.success);
      expect(svc.isAdminDevice, isTrue);
      expect(await savedFlag(), isTrue);
      expect(svc.uid, 'account-1');
    });

    test('an account without the claim goes back to anonymous', () async {
      final auth = FakeAdminAuth(hasClaim: false);
      final svc = FirebaseAuthService(auth: auth);

      expect(await svc.signInAdmin('a@example.org', 'pw'),
          AdminSignInResult.notAdmin);
      expect(svc.isAdminDevice, isFalse);
      expect(auth.currentUser!.isAnonymous, isTrue);
    });

    test('a wrong password keeps the device\'s anonymous identity', () async {
      final auth = FakeAdminAuth(
          hasClaim: true,
          signInError: FirebaseAuthException(code: 'invalid-credential'));
      final svc = FirebaseAuthService(auth: auth);

      expect(await svc.signInAdmin('a@example.org', 'no'),
          AdminSignInResult.badCredentials);
      expect(svc.uid, 'anon-1');
      expect(svc.isAdminDevice, isFalse);
    });

    test('no network is reported as offline, not as a wrong password',
        () async {
      final svc = FirebaseAuthService(
          auth: FakeAdminAuth(
              hasClaim: true,
              signInError:
                  FirebaseAuthException(code: 'network-request-failed')));
      expect(await svc.signInAdmin('a@example.org', 'pw'),
          AdminSignInResult.offline);
    });

    test('signOutAdmin returns to an anonymous identity', () async {
      final auth = FakeAdminAuth(hasClaim: true);
      final svc = FirebaseAuthService(auth: auth);
      await svc.signInAdmin('a@example.org', 'pw');

      await svc.signOutAdmin();

      expect(auth.currentUser!.isAnonymous, isTrue);
      expect(svc.isAdminDevice, isFalse);
      expect(await savedFlag(), isFalse);
    });

    test('signing out offline still removes the admin account', () async {
      final auth = FakeAdminAuth(hasClaim: true);
      final svc = FirebaseAuthService(auth: auth);
      await svc.signInAdmin('a@example.org', 'pw');

      auth.offline = true;
      await svc.signOutAdmin();

      expect(auth.currentUser, isNull);
      expect(svc.isAdminDevice, isFalse);
    });

    test('signOutAdmin leaves an anonymous device alone', () async {
      final svc = FirebaseAuthService(auth: FakeAdminAuth(hasClaim: true));
      await svc.signOutAdmin();
      expect(svc.uid, 'anon-1');
    });

    test('a saved admin flag from the old local login is dropped', () async {
      SharedPreferences.setMockInitialValues(
          {FirebaseAuthService.prefIsAdminDevice: true});
      final svc = FirebaseAuthService(auth: FakeAdminAuth(hasClaim: true));
      await svc.loadAdminFlag();
      expect(svc.isAdminDevice, isFalse);
      expect(await savedFlag(), isFalse);
    });

    test('a saved admin flag survives a restart while the claim holds',
        () async {
      final auth = FakeAdminAuth(hasClaim: true);
      await FirebaseAuthService(auth: auth).signInAdmin('a@example.org', 'pw');
      final restarted = FirebaseAuthService(auth: auth);
      await restarted.loadAdminFlag();
      expect(restarted.isAdminDevice, isTrue);
    });
  });
}
