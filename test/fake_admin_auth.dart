import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

/// Firebase auth with one email account and real identity changes: signing in
/// switches to [account], signing in anonymously switches to a fresh user.
class FakeAdminAuth extends MockFirebaseAuth {
  FakeAdminAuth({required bool hasClaim, this.signInError, this.offline = false})
      : account = MockUser(
          uid: 'account-1',
          email: 'a@example.org',
          customClaim: hasClaim ? {'admin': true} : {},
        ),
        super(signedIn: true, mockUser: MockUser(uid: 'anon-1', isAnonymous: true));

  final MockUser account;
  final FirebaseAuthException? signInError;
  bool offline;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (signInError != null) throw signInError!;
    mockUser = account;
    return super.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<UserCredential> signInAnonymously() async {
    if (offline) throw FirebaseAuthException(code: 'network-request-failed');
    if (currentUser?.isAnonymous == false) {
      mockUser = MockUser(uid: 'anon-2', isAnonymous: true);
    }
    return super.signInAnonymously();
  }
}
