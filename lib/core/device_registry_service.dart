import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/privacy/online_choice.dart';
import 'firebase_auth_service.dart';

/// One device that has run Shongjog and signed in anonymously.
///
/// Written to `users/{uid}` by the device itself. It says nothing about admin
/// rights: those live only in the signed-in account's token.
class RegisteredDevice {
  final String uid;
  final String name;

  /// Last time this device wrote its heartbeat. Drives [isOnline].
  final DateTime? lastSeen;

  const RegisteredDevice({
    required this.uid,
    required this.name,
    this.lastSeen,
  });

  /// A device is "online" if its heartbeat is fresher than
  /// [DeviceRegistryService.onlineWindow]. The heartbeat is written when the
  /// app is opened, so a phone that has been put away stops
  /// heartbeating and ages out on its own — no explicit sign-out needed.
  bool get isOnline {
    final seen = lastSeen;
    if (seen == null) return false;
    return DateTime.now().toUtc().difference(seen) <
        DeviceRegistryService.onlineWindow;
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'name': name,
        'lastSeen': lastSeen?.toIso8601String(),
      };

  static RegisteredDevice fromJson(String uid, Map<String, dynamic> m) =>
      RegisteredDevice(
        uid: m['uid'] as String? ?? uid,
        name: m['name'] as String? ?? '',
        lastSeen: DateTime.tryParse(m['lastSeen'] as String? ?? '')?.toUtc(),
      );
}

/// Cross-device presence for the admin panel's Users page and stat row.
///
/// Before this existed, "Users" listed only [MeshService] peers — devices
/// within Bluetooth range of the admin's phone — and the dashboard's user
/// and offline-session counts were hardcoded literals. Neither told an
/// admin anything about the people actually running the app. This service
/// is the shared registry those two surfaces read instead.
///
/// Mesh is not replaced by this, it is complemented: mesh answers "who is
/// physically near me right now, with no network", this answers "who is
/// running the app at all". The Users page shows both.
class DeviceRegistryService extends ChangeNotifier {
  DeviceRegistryService({
    FirebaseFirestore? firestore,
    String? Function()? uidProvider,
  })  : _injectedFirestore = firestore,
        // The field is private and the parameter is not — Dart has no
        // private named parameter, so an initializing formal can't say this.
        // ignore: prefer_initializing_formals
        _uidProvider = uidProvider;

  static const _collection = 'users';

  /// How recently a device must have opened the app to count as active.
  static const Duration onlineWindow = Duration(minutes: 8);

  /// At most how often opening the app rewrites `lastSeen`.
  static const Duration heartbeatInterval = Duration(minutes: 3);

  // Resolved lazily — this is a top-level singleton whose constructor runs
  // at library load, before `Firebase.initializeApp()` in `main()`, and
  // `FirebaseFirestore.instance` throws synchronously until then. Same
  // reasoning as CampaignRequestService.
  final FirebaseFirestore? _injectedFirestore;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// Where this device's uid comes from. Injectable because the default —
  /// [firebaseAuthService] — reads `FirebaseAuth.instance`, which throws
  /// `[core/no-app]` under `flutter test` where no Firebase app exists.
  final String? Function()? _uidProvider;
  String? get _uid => (_uidProvider ?? () => firebaseAuthService.uid)();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  AppLifecycleListener? _lifecycle;
  DateTime? _lastBeat;

  final Map<String, RegisteredDevice> _byUid = {};

  List<RegisteredDevice> get devices => _byUid.values.toList()
    ..sort((a, b) {
      // Online first, then most-recently-seen — an admin scanning this list
      // during an incident cares about who is reachable now.
      if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
      final at = a.lastSeen, bt = b.lastSeen;
      if (at == null || bt == null) return 0;
      return bt.compareTo(at);
    });

  int get totalDevices => _byUid.length;
  int get onlineCount => _byUid.values.where((d) => d.isOnline).length;
  int get offlineCount => totalDevices - onlineCount;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Register this device, then keep the roster live. Best-effort in every
  /// direction: with no network the app simply shows an empty roster and
  /// Firestore's own write cache flushes the heartbeat when it reconnects.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    // Not awaited: offline, a Firestore write completes only when the server
    // answers, which would stall everything that boots after this.
    unawaited(OnlineChoice.takeOver()
        .catchError((_) => false)
        .then((updated) => updated ? unlist() : registerSelf()));
    // NOTE: the roster stream is deliberately NOT started here. Every install
    // calls initialize() at boot, and this collection carries every user's
    // real name — subscribing unconditionally meant
    // each device downloaded and held the entire roster. `firestore.rules`
    // now allows read only for self-or-admin, so the roster is fetched by
    // [refreshSubscription], which the admin panel calls on login, exactly
    // like campaignRequestService and safetyStatusService already do.
    // On return to the app, not on a timer: a write every 3 minutes kept the
    // radio awake for as long as the screen was on.
    _lifecycle = AppLifecycleListener(onResume: () {
      final last = _lastBeat;
      if (last == null || DateTime.now().difference(last) > heartbeatInterval) {
        unawaited(registerSelf());
      }
    });
  }

  /// (Re)subscribe to the roster. Called when this device claims or releases
  /// the admin role; a non-admin device holds only its own heartbeat.
  ///
  /// Safe to call repeatedly — the previous subscription is cancelled first.
  void refreshSubscription() {
    if (!_initialized) return;
    _sub?.cancel();
    _sub = null;
    try {
      _sub = _firestore.collection(_collection).snapshots().listen((snap) {
        _byUid.clear(); // or a deleted name would stay on the list
        for (final doc in snap.docs) {
          _byUid[doc.id] = RegisteredDevice.fromJson(doc.id, doc.data());
        }
        notifyListeners();
      }, onError: (e) {
        // A non-admin device is expected to be denied here; that is the rule
        // working, not a failure. Drop whatever roster we may still hold.
        debugPrint('DeviceRegistryService: roster stream closed: $e');
        _byUid.clear();
        notifyListeners();
      });
    } catch (e) {
      debugPrint('DeviceRegistryService: subscribe failed: $e');
    }
  }

  /// Write this device's row, if the person agreed to be listed. Exactly these
  /// three keys: `firestore.rules` refuses any other.
  ///
  /// Everything is inside the try: reading the uid goes through
  /// `FirebaseAuth.instance`, which *throws synchronously* when no Firebase
  /// app has been initialized — so a bare guard outside the catch would take
  /// the whole init path down on a device with no Firebase config.
  Future<void> registerSelf() async {
    try {
      final uid = _uid;
      if (uid == null) return; // anonymous sign-in hasn't landed yet
      if (!await OnlineChoice.mayListName()) return;
      _lastBeat = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('user_name') ?? '';
      await _firestore.collection(_collection).doc(uid).set({
        'uid': uid,
        'name': name,
        'lastSeen': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('DeviceRegistryService: registerSelf failed: $e');
    }
  }

  /// Take this device off the list. The name first, by an `update`, which
  /// also works where the rules do not let anybody delete yet, and which gives
  /// no row to a device that was never listed.
  Future<void> unlist() async {
    try {
      final uid = _uid;
      if (uid == null) return;
      final row = _firestore.collection(_collection).doc(uid);
      // Not awaited one after the other: offline neither answers, and both
      // have to be waiting for the internet.
      await Future.wait([
        for (final write in [row.update({'name': ''}), row.delete()])
          write.catchError((Object e) => debugPrint(
              'DeviceRegistryService: unlist refused: ${e.runtimeType}')),
      ]);
    } catch (e) {
      debugPrint('DeviceRegistryService: unlist failed: ${e.runtimeType}');
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _sub?.cancel();
    super.dispose();
  }
}

/// App-wide singleton — one per app instance.
final DeviceRegistryService deviceRegistryService = DeviceRegistryService();
