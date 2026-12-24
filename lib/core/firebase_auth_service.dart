import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How an admin sign-in attempt ended.
enum AdminSignInResult { success, badCredentials, notAdmin, offline }

/// Firebase identity for the app: anonymous for everyone, email/password for
/// admins.
///
/// Every device gets a stable Firestore uid for free via
/// [FirebaseAuth.signInAnonymously]. An admin signs in with a real Firebase
/// account whose ID token carries `admin: true`, a claim only a service
/// account can set (tools/admin_access.py). `firestore.rules` checks that
/// same claim, so nothing the client does can grant the role.
///
/// Not a [ChangeNotifier] — nothing in the UI reacts to auth-state changes;
/// callers just await [ensureSignedIn] / [signInAdmin] / [signOutAdmin].
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _injectedAuth = auth;

  // Stored as nullable and resolved lazily via the getters below — NOT
  // eagerly in the constructor. This service is a top-level global
  // singleton (see bottom of file), so its constructor runs at library
  // load time, before `Firebase.initializeApp()` has executed in
  // `main()`. `FirebaseAuth.instance` calls `Firebase.app()` internally,
  // which throws synchronously if no app has been initialized yet — eagerly
  // evaluating it in the constructor would crash app boot before Firebase
  // even gets a chance to initialize.
  final FirebaseAuth? _injectedAuth;
  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  String? get uid => _auth.currentUser?.uid;

  /// Only an admin account has one.
  String? get email => _auth.currentUser?.email;

  /// SharedPreferences key mirroring whether this device holds the admin role.
  static const prefIsAdminDevice = 'pref_is_admin_device';

  bool _isAdminDevice = false;

  /// Whether an admin is signed in here, as far as the client knows.
  ///
  /// This is a *routing* signal, not a security boundary — it decides which
  /// Firestore query a service subscribes to, because a non-admin device must
  /// not issue a query the rules will reject wholesale. The actual gate is
  /// `isAdmin()` in firestore.rules; lying about this locally gets a
  /// permission-denied from the server, not data.
  bool get isAdminDevice => _isAdminDevice;

  /// Restore [isAdminDevice] across launches. Called once from `main()`.
  ///
  /// A saved flag is dropped when the signed-in account does not back it up:
  /// a device that used the old local login is still anonymous, and an
  /// account can lose its claim. Keeping the flag would make the device issue
  /// admin queries the rules reject, leaving it with no data at all. When the
  /// token cannot be read (offline), the flag stands.
  Future<void> loadAdminFlag() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isAdminDevice = prefs.getBool(prefIsAdminDevice) ?? false;
      if (!_isAdminDevice) return;
      final user = _auth.currentUser;
      if (user == null || user.isAnonymous) {
        await _setAdminFlag(false);
      } else {
        final token =
            await user.getIdTokenResult().timeout(const Duration(seconds: 5));
        if (token.claims?['admin'] != true) await signOutAdmin();
      }
    } catch (e) {
      debugPrint('FirebaseAuthService: loadAdminFlag failed: $e');
    }
  }

  Future<void> _setAdminFlag(bool value) async {
    _isAdminDevice = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefIsAdminDevice, value);
    } catch (e) {
      debugPrint('FirebaseAuthService: persisting admin flag failed: $e');
    }
  }

  /// Sign in anonymously if this device hasn't already. Swallows all
  /// failures (e.g. no network on first launch, Firebase project
  /// unreachable) — the app must still boot and work fully offline.
  Future<void> ensureSignedIn() async {
    try {
      if (_auth.currentUser != null) return;
      await _auth.signInAnonymously();
    } catch (e) {
      debugPrint('FirebaseAuthService: ensureSignedIn failed: $e');
    }
  }

  /// Whether there is an account to file things under, after one more try if
  /// the first start had no internet. Without one the server refuses every
  /// write, so nobody may be told that it will arrive by itself.
  Future<bool> signedIn() async {
    try {
      if (uid != null) return true;
    } catch (_) {
      return true; // No Firebase app: the write says so itself.
    }
    await ensureSignedIn()
        .timeout(const Duration(seconds: 8), onTimeout: () {});
    return uid != null;
  }

  /// Sign in with an admin account and confirm it carries the admin claim.
  ///
  /// The token refresh is forced so a claim granted a minute ago counts. An
  /// account without the claim is signed out again and the device goes back to
  /// its anonymous identity. Never throws.
  Future<AdminSignInResult> signInAdmin(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      final token = await cred.user!.getIdTokenResult(true);
      if (token.claims?['admin'] == true) {
        await _setAdminFlag(true);
        return AdminSignInResult.success;
      }
      await signOutAdmin();
      return AdminSignInResult.notAdmin;
    } catch (e) {
      debugPrint('FirebaseAuthService: signInAdmin failed: $e');
      await signOutAdmin();
      return e is FirebaseAuthException && e.code != 'network-request-failed'
          ? AdminSignInResult.badCredentials
          : AdminSignInResult.offline;
    }
  }

  /// Leave the admin account and go back to an anonymous identity. A device
  /// that is already anonymous is left alone. Never throws.
  Future<void> signOutAdmin() async {
    await _setAdminFlag(false);
    try {
      if (_auth.currentUser?.isAnonymous ?? true) return;
      // Straight to the anonymous user where possible: this replaces the
      // admin account without a signed-out moment in between, which would
      // make the rules cut every live listener (the broadcast feed included)
      // until the next launch.
      try {
        await _auth.signInAnonymously().timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('FirebaseAuthService: anonymous sign-in failed: $e');
      }
      if (_auth.currentUser?.isAnonymous ?? true) return;
      // Offline: the admin account must still not survive on this phone.
      await _auth.signOut();
      await ensureSignedIn();
    } catch (e) {
      debugPrint('FirebaseAuthService: signOutAdmin failed: $e');
    }
  }
}

/// The identity every safety report and campaign is attributed to.
///
/// Prefers the Firebase auth uid, because that is the ONLY id a security rule
/// can verify: `firestore.rules` requires `userId == request.auth.uid`, which
/// is what stops a device from filing a report in someone else's name. The
/// same value goes out over the mesh, so a report arriving by Bluetooth and
/// by Firestore dedupes to one person instead of two.
///
/// **This also fixes a silent data bug.** The previous fallback was
/// `'u-${DateTime.now().millisecondsSinceEpoch}'`, and nothing ever wrote
/// `user_id` to preferences — so the fallback fired on *every* press and each
/// report carried a brand-new id. `SafetyStatusService.ingest()` dedupes on
/// `userId`, so it never deduped anything: one person tapping SAFE three
/// times became three people in the admin's totals.
///
/// The local fallback (no Firebase, offline first run) is now generated once
/// and persisted, so it is at least stable per install.
Future<String> stableUserId(SharedPreferences prefs) async {
  try {
    final id = firebaseAuthService.uid;
    if (id != null) return id;
  } catch (_) {
    // No Firebase app yet — fall through to the local id.
  }
  final cached = prefs.getString('user_id');
  if (cached != null && cached.isNotEmpty) return cached;
  final generated = 'u-${DateTime.now().millisecondsSinceEpoch}';
  await prefs.setString('user_id', generated);
  return generated;
}

/// Stamp the calling device's auth uid onto a document about to be written
/// to Firestore.
///
/// `SafetyReport.userId` and `CampaignRequest.userId` are a *local* id read
/// from SharedPreferences (`user_id`) — they travel over the mesh, they are
/// freely chosen, and they have no relationship to Firebase auth. Security
/// rules therefore cannot trust them for ownership. `ownerUid` is the one
/// field a rule can verify against `request.auth.uid`, which is what stops
/// any signed-in device from creating a report in someone else's name or
/// rewriting theirs.
///
/// Applied at the Firestore write site rather than inside `toJson()` on
/// purpose: `toJson()` is also the mesh wire format and the on-disk cache
/// format, and the uid belongs in neither.
Map<String, dynamic> withOwnerUid(Map<String, dynamic> json,
    {FirebaseAuthService? auth}) {
  try {
    // `uid` reaches FirebaseAuth.instance, which throws SYNCHRONOUSLY when
    // no Firebase app has been initialized (offline first boot, or a unit
    // test with no Firebase at all). Returning the map untouched is correct
    // there: with no auth there is no Firestore write to authorize either.
    final id = (auth ?? firebaseAuthService).uid;
    if (id == null) return json;
    return {...json, 'ownerUid': id};
  } catch (_) {
    return json;
  }
}

/// App-wide singleton — one per app instance.
final FirebaseAuthService firebaseAuthService = FirebaseAuthService();
