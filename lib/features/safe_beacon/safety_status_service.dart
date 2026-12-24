import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/firebase_auth_service.dart';
import '../household/household_store.dart';
import '../pairing/identity.dart';
import '../privacy/online_choice.dart';

/// The type of danger a user is reporting.
enum DangerType {
  flood,
  fire,
  earthquake,
  cyclone,
  landslide,
  trapped,
  medical,
  violence,
  other;

  /// Hardcoded Bangla label — kept for unit-test compatibility.
  /// Prefer [label] in UI code (uses AppLocalizations).
  String get labelBn => switch (this) {
        DangerType.flood => 'বন্যা',
        DangerType.fire => 'আগুন',
        DangerType.earthquake => 'ভূমিকম্প',
        DangerType.cyclone => 'ঘূর্ণিঝড়',
        DangerType.landslide => 'ভূমিধস',
        DangerType.trapped => 'আটকা পড়েছি',
        DangerType.medical => 'চিকিৎসা জরুরি',
        DangerType.violence => 'সহিংসতা / অস্থিরতা',
        DangerType.other => 'অন্যান্য',
      };

  /// Localized label for the danger-type picker.
  String label(AppLocalizations l10n) => switch (this) {
        DangerType.flood => l10n.safetyDangerFlood,
        DangerType.fire => l10n.safetyDangerFire,
        DangerType.earthquake => l10n.safetyDangerEarthquake,
        DangerType.cyclone => l10n.safetyDangerCyclone,
        DangerType.landslide => l10n.safetyDangerLandslide,
        DangerType.trapped => l10n.safetyDangerTrapped,
        DangerType.medical => l10n.safetyDangerMedical,
        DangerType.violence => l10n.safetyDangerViolence,
        DangerType.other => l10n.safetyDangerOther,
      };

  String get id => name;

  static DangerType fromId(String? id) =>
      DangerType.values.firstWhere(
        (e) => e.id == id,
        orElse: () => DangerType.other,
      );
}

/// A single user's safety status report.
///
/// Wire format for mesh relay — same JSON shape whether it travels
/// over Bluetooth mesh or arrives directly. The admin's
/// [SafetyStatusService] aggregates these into live counts.
class SafetyReport {
  final String id;
  final String userId;
  final String? userName;
  final String userPhone;

  /// 'safe' or 'danger'.
  final String status;

  /// Only set when [status] == 'danger'. Null when safe.
  final DangerType? dangerType;

  /// Optional free-text note from the user.
  final String note;

  final double? lat;
  final double? lon;

  final DateTime timestamp;

  /// How many mesh hops this report has travelled.
  final int hopCount;

  /// True when this report came in over the mesh. Unless [signedBy] is set,
  /// nothing proves who wrote it. Set by the receiver only — never read from
  /// or written to the wire.
  final bool viaMesh;

  /// The key that really signed this report. It proves that reports with the
  /// same key come from the same phone, not who that is: compare it with
  /// `HouseholdMember.publicKey`. Worked out by the receiver, like [viaMesh].
  final String? signedBy;

  const SafetyReport({
    required this.id,
    required this.userId,
    this.userName,
    required this.userPhone,
    required this.status,
    this.dangerType,
    this.note = '',
    this.lat,
    this.lon,
    required this.timestamp,
    this.hopCount = 0,
    this.viaMesh = false,
    this.signedBy,
  });

  static const safeStatus = 'safe';
  static const dangerStatus = 'danger';

  bool get isDanger => status == dangerStatus;
  bool get isSafe => status == safeStatus;

  /// Google Maps link for the admin's "in danger" list.
  String? get mapsLink =>
      (lat != null && lon != null) ? 'https://maps.google.com/?q=$lat,$lon' : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'status': status,
        if (dangerType != null) 'dangerType': dangerType!.id,
        if (note.isNotEmpty) 'note': note,
        if (lat != null) 'lat': lat,
        if (lon != null) 'lon': lon,
        'timestamp': timestamp.toIso8601String(),
        'hopCount': hopCount,
      };

  static SafetyReport fromJson(Map<String, dynamic> m,
          {bool viaMesh = false, String? signedBy}) =>
      SafetyReport(
        id: m['id'] as String? ?? '',
        userId: m['userId'] as String? ?? '',
        userName: m['userName'] as String?,
        userPhone: m['userPhone'] as String? ?? '',
        status: m['status'] as String? ?? safeStatus,
        dangerType: m['dangerType'] != null
            ? DangerType.fromId(m['dangerType'] as String?)
            : null,
        note: m['note'] as String? ?? '',
        lat: (m['lat'] as num?)?.toDouble(),
        lon: (m['lon'] as num?)?.toDouble(),
        timestamp: DateTime.tryParse(m['timestamp'] as String? ?? '') ??
            DateTime.now(),
        // Not signed, so any phone on the way can spoil it. That must not
        // lose the report.
        hopCount: m['hopCount'] is int ? m['hopCount'] as int : 0,
        viaMesh: viaMesh,
        signedBy: signedBy,
      );

  /// The same call for help with a time we can believe, and no longer proof
  /// of anything.
  SafetyReport _arrivedAt(DateTime at) =>
      fromJson({...toJson(), 'timestamp': at.toIso8601String()}, viaMesh: true);

  String encode() => Uri.encodeComponent(
        '{${toJson().entries.map((e) => '"${e.key}":${e.value is String ? '"${e.value}"' : e.value}').join(',')}}',
      );
}

/// App-wide aggregator for safety reports.
///
/// On a user's phone: tracks only the user's own last-sent report.
/// On an admin's phone: collects incoming mesh reports into live
/// counts (total / safe / danger). The admin dashboard listens to
/// this via [ChangeNotifier].
class SafetyStatusService extends ChangeNotifier {
  SafetyStatusService({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
    this.retry = const Duration(seconds: 30),
  })  : _injectedFirestore = firestore,
        _auth = auth ?? firebaseAuthService;

  final FirebaseAuthService _auth;

  /// How often a phone without an account tries again to get one, while
  /// something waits for it.
  final Duration retry;

  static const _collection = 'safety_reports';

  // Resolved lazily via [_firestore] below — see the same note in
  // CampaignRequestService for why this can't be an eager field: this
  // service is a top-level global singleton constructed before
  // `Firebase.initializeApp()` runs in `main()`.
  final FirebaseFirestore? _injectedFirestore;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSub;

  /// The newest report per user and author. The author is [_net] for our own
  /// and Firestore's reports, the key for a signed mesh report, and
  /// [_nobody] for a mesh report that proves nothing. Kept apart so that no
  /// author can replace what another one said.
  final Map<String, Map<String, SafetyReport>> _byUser = {};
  static const _net = 'net';
  static const _nobody = '';

  /// The newest unproven "I'm safe" per user. Never in [_byUser], where it
  /// would hide a call for help.
  final Map<String, SafetyReport> _claimsSafe = {};

  static const _maxClockSkew = Duration(minutes: 10);

  /// The current user's own last-sent report (null if never sent).
  SafetyReport? _myReport;
  SafetyReport? get myReport => _myReport;

  /// One report per user: a call for help that still stands, else the newest.
  List<SafetyReport> get all => [
        for (final user in {..._byUser.keys, ..._claimsSafe.keys})
          _newest(_dangersOf(user)) ??
              _newest([...?_byUser[user]?.values, ?_claimsSafe[user]])!,
      ]..sort(_newestFirst);

  /// Every report still held, for code that looks at who signed it.
  List<SafetyReport> get everyReport => [
        for (final byAuthor in _byUser.values) ...byAuthor.values,
        ..._claimsSafe.values,
      ];

  /// The same without our own: what other people's phones say.
  List<SafetyReport> get othersReports => [
        for (final r in everyReport)
          if (r.userId != _myReport?.userId) r,
      ];

  int get totalUsers => all.length;

  /// People known to be safe. [claimedSafeCount] are the ones where only an
  /// unverified mesh report says so.
  int get safeCount => all.where((r) => r.isSafe && !r.viaMesh).length;
  int get claimedSafeCount => all.where((r) => r.isSafe && r.viaMesh).length;
  int get dangerCount => all.where((r) => r.isDanger).length;

  /// Every call for help that still stands. A person can be in it twice, when
  /// two reports do not come from the same phone: an unproven one must not
  /// hide where the real one says they are.
  List<SafetyReport> get dangerReports => [
        for (final user in _byUser.keys) ..._dangersOf(user),
      ]..sort(_newestFirst);

  /// A later mesh report that says the person in [danger] is safe, which
  /// nothing proves. Worth showing next to the danger, never instead of it.
  SafetyReport? claimedSafeAfter(SafetyReport danger) => _newest([
        ...?_byUser[danger.userId]?.values,
        ?_claimsSafe[danger.userId],
      ].where((r) => r.isSafe && r.timestamp.isAfter(danger.timestamp)));

  static int _newestFirst(SafetyReport a, SafetyReport b) =>
      b.timestamp.compareTo(a.timestamp);

  static SafetyReport? _newest(Iterable<SafetyReport> reports) =>
      (reports.toList()..sort(_newestFirst)).firstOrNull;

  /// The calls for help from [user] that nobody entitled to has ended: that
  /// takes a later report by the same author, or by the signed-in user.
  Iterable<SafetyReport> _dangersOf(String user) {
    final byAuthor = _byUser[user] ?? const {};
    final net = byAuthor[_net];
    final seen = <String>{};
    return byAuthor.values.where((r) =>
        r.isDanger &&
        !(net != null && net.isSafe && net.timestamp.isAfter(r.timestamp)) &&
        // The same report over both roads is one report.
        seen.add(reportContent(r.toJson())));
  }

  bool _initialized = false;

  /// Start listening for cross-device safety reports. This service was
  /// memory-only before Firestore was added (no local file, rebuilt from
  /// zero every launch) — mesh-relayed reports still arrive via [ingest]
  /// exactly as before; this just adds a second source feeding the same
  /// dedup-by-latest-timestamp logic, so a report can arrive via mesh OR
  /// Firestore OR both without special-casing either path. Best-effort —
  /// offline devices simply keep working from mesh + local self-report.
  void initialize() {
    if (_initialized) return;
    _initialized = true;
    _subscribeFirestore();
    unawaited(_retellFromLastRun());
  }

  /// Subscribe to the aggregate feed — **admins only**.
  ///
  /// Every one of these documents carries a real name, a phone number and
  /// live GPS coordinates for someone who has just declared themselves in
  /// danger. Every device used to stream the whole collection, so any
  /// anonymous install could enumerate exactly that. Nothing outside the
  /// admin screens reads the aggregate (`all`, `dangerReports`, the counts —
  /// all admin-only consumers), so a non-admin device has no reason to hold
  /// this data at all. `firestore.rules` enforces the same restriction
  /// server-side; this just avoids issuing a query that would be rejected.
  void _subscribeFirestore() {
    final wasAdmin = _firestoreSub != null;
    _firestoreSub?.cancel();
    _firestoreSub = null;
    if (!_auth.isAdminDevice) {
      if (!wasAdmin) return;
      // After an admin signs out, strangers' names, phones and locations must
      // not stay behind on this phone.
      final own = _myReport?.userId;
      _byUser.removeWhere((user, byAuthor) {
        if (user != own) byAuthor.remove(_net);
        return byAuthor.isEmpty;
      });
      return;
    }
    try {
      _firestoreSub = _firestore
          .collection(_collection)
          .snapshots()
          .listen((snap) {
        // The person deleted their own report. An older one of theirs, if
        // there is one, comes back in the loop below.
        final gone = snap.docChanges
            .where((c) => c.type == DocumentChangeType.removed);
        for (final c in gone) {
          _byUser.removeWhere((_, byAuthor) {
            if (byAuthor[_net]?.id == c.doc.id) byAuthor.remove(_net);
            return byAuthor.isEmpty;
          });
        }
        if (gone.isNotEmpty) notifyListeners();
        for (final doc in snap.docs) {
          // Per-doc guard: `fromJson` casts `lat`/`lon`/`hopCount` without
          // checking types, so one malformed document would otherwise throw
          // inside the listener and drop the whole batch.
          try {
            ingest(SafetyReport.fromJson(doc.data()));
          } catch (e) {
            debugPrint('SafetyStatusService: skipping malformed doc '
                '${doc.id}: $e');
          }
        }
      }, onError: (e) {
        debugPrint('SafetyStatusService Firestore stream failed: $e');
      });
    } catch (e) {
      debugPrint('SafetyStatusService Firestore subscribe failed: $e');
    }
  }

  /// Re-evaluate the subscription after this device gains or loses admin.
  void refreshSubscription() {
    if (!_initialized) return;
    _subscribeFirestore();
    notifyListeners();
  }

  /// Record the current user's own report.
  void setMyReport(SafetyReport r) {
    _myReport = r;
    ingest(r);
    unawaited(_tellCoordinators(r));
  }

  /// Never awaited by the caller: SMS and nearby phones do not wait for this.
  Future<void> _tellCoordinators(SafetyReport r) async {
    try {
      final json = await OnlineChoice.forCoordinators(r.toJson());
      if (json == null) return;
      _untold = json;
      await _keepUntold();
      await _retell();
    } catch (e) {
      debugPrint('SafetyStatusService: Firestore submit failed: $e');
    }
  }

  /// Closing the app must not lose a call for help.
  Future<void> _keepUntold() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = _untold;
      json == null
          ? await prefs.remove(untoldKey)
          : await prefs.setString(untoldKey, jsonEncode(json));
    } catch (e) {
      debugPrint('SafetyStatusService: not kept: ${e.runtimeType}');
    }
  }

  Future<void> _retellFromLastRun() async {
    try {
      final raw =
          (await SharedPreferences.getInstance()).getString(untoldKey);
      if (raw == null || _untold != null) return;
      _untold = jsonDecode(raw) as Map<String, dynamic>;
      await _retell();
    } catch (e) {
      debugPrint('SafetyStatusService: not read: ${e.runtimeType}');
    }
  }

  /// The last word for the coordinators while this phone has no account yet:
  /// it never had internet. Afterwards Firestore itself keeps what waits.
  Map<String, dynamic>? _untold;
  static const untoldKey = 'pref_untold_report';

  Future<void> _retell() async {
    final json = _untold;
    if (json == null) return;
    if (!await _auth.signedIn()) {
      Timer(retry, () => unawaited(_retell()));
      return;
    }
    if (!identical(json, _untold)) return; // a newer one goes on its own
    try {
      // The person may have said no while this waited.
      final allowed = await OnlineChoice.stillAllowed(json);
      if (!identical(json, _untold)) return;
      final write = allowed == null
          ? null
          : _firestore
              .collection(_collection)
              .doc(json['id'] as String)
              // Made before there was an account, it carries this phone's own
              // id, which the rules do not accept.
              .set(withOwnerUid({
                ...allowed,
                if (_uidOrNull case final uid?) 'userId': uid,
              }, auth: _auth));
      _untold = null;
      await _keepUntold();
      await write;
    } catch (e) {
      debugPrint('SafetyStatusService: Firestore submit failed: $e');
    }
  }

  String? get _uidOrNull {
    try {
      return _auth.uid;
    } catch (_) {
      return null; // no Firebase app
    }
  }

  /// Accept an incoming report (from mesh or local), unless the same author
  /// already sent a newer one.
  void ingest(SafetyReport r) {
    if (_accept(r)) notifyListeners();
  }

  static bool _ahead(SafetyReport r) =>
      r.timestamp.isAfter(DateTime.now().add(_maxClockSkew));

  /// Whether [r] is news. The rules, so that nothing forged or replayed can
  /// call somebody safe, and no call for help gets lost:
  ///
  /// - each author has a place of their own, where only newer reports count;
  /// - an unproven "safe" is kept beside a danger, never put in its place;
  /// - a mesh report dated well ahead of us would outrank every later one. A
  ///   "safe" like that is refused. A danger may come from a phone with a
  ///   wrong clock, so it stays, dated now and unproven.
  bool _accept(SafetyReport r) {
    if (r.viaMesh && _ahead(r)) {
      if (!r.isDanger) return false;
      r = r._arrivedAt(DateTime.now());
    }
    final author = !r.viaMesh ? _net : r.signedBy ?? _nobody;
    if (author == _nobody && !r.isDanger) {
      final known = _claimsSafe[r.userId];
      if (known != null && !r.timestamp.isAfter(known.timestamp)) return false;
      _claimsSafe[r.userId] = r;
      return true;
    }
    final byAuthor = _byUser[r.userId] ??= {};
    final known = byAuthor[author];
    if (known != null && !r.timestamp.isAfter(known.timestamp)) return false;
    byAuthor[author] = r;
    return true;
  }

  /// Accept a JSON payload carried over the mesh (`SAFE:`/`DANGER:` prefix
  /// already stripped by [MeshService]).
  ///
  /// **This path was dead until now.** The sender interpolated the report as
  /// `'SAFE:${report.toJson()}'`, and `toJson()` returns a `Map` — string
  /// interpolation therefore called `Map.toString()`, producing
  /// `{id: safe-1, userId: u-2, …}`, which is not JSON. Every inbound report
  /// threw inside `jsonDecode` and was swallowed by the catch below, so mesh
  /// safety relay silently never worked. The sender now sends real JSON (see
  /// `safety_status_screen.dart`).
  ///
  /// [Uri.decodeComponent] is applied only when the payload actually looks
  /// percent-encoded; running it unconditionally threw `FormatException` on
  /// any report whose free-text note contained a bare `%`.
  ///
  /// A signature that does not fit is treated like none at all: hiding a real
  /// call for help would be worse than showing one that proves nothing.
  Future<void> ingestJson(String raw) async {
    try {
      var text = raw.trim();
      if (!text.startsWith('{') && text.contains('%')) {
        try {
          text = Uri.decodeComponent(text);
        } catch (_) {
          // Not percent-encoded after all — parse what we were given.
        }
      }
      final m = jsonDecode(text) as Map<String, dynamic>;
      final signer = m['sig'] == null ? null : await reportSigner(m);
      final report =
          SafetyReport.fromJson(m, viaMesh: true, signedBy: signer);
      if (!_accept(report)) return;
      notifyListeners();
      if (signer != null && !_ahead(report)) {
        await _keepIfFamily(signer, report, m);
      }
    } catch (e) {
      debugPrint('[SafetyStatus] failed to ingest: ${e.runtimeType}');
    }
  }

  // ── The family's last signed reports, across restarts ────────────────
  //
  // Without them, restarting would forget that somebody is in danger, and an
  // older "safe" of theirs could be sent again as if it were the latest word.

  static const _familyKey = 'family_reports';
  final Map<String, (DateTime, Map<String, dynamic>)> _signed = {};
  Future<void>? _restoring;

  /// Read them back. Safe to call more than once.
  Future<void> restoreFamily() async {
    try {
      await (_restoring ??= _restoreFamily());
    } catch (e) {
      _restoring = null; // the store may answer next time
      debugPrint('[SafetyStatus] family reports not read: ${e.runtimeType}');
    }
  }

  Future<void> _restoreFamily() async {
    final raw = await Identity.storage.read(key: _familyKey);
    if (raw == null) return;
    for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
      final signer = await reportSigner(m);
      if (signer == null) continue;
      final report = SafetyReport.fromJson(m, viaMesh: true, signedBy: signer);
      _remember(signer, report, m);
      ingest(report);
    }
  }

  void _remember(String signer, SafetyReport r, Map<String, dynamic> m) {
    final known = _signed[signer];
    if (known == null || r.timestamp.isAfter(known.$1)) {
      _signed[signer] = (r.timestamp, m);
    }
  }

  Future<void> _keepIfFamily(
      String signer, SafetyReport r, Map<String, dynamic> m) async {
    final household = await HouseholdStore.load();
    final keys = {for (final h in household.members) h.publicKey};
    if (!keys.contains(signer)) return;
    await restoreFamily();
    if (_restoring == null) return; // unread, so writing could lose some
    _remember(signer, r, m);
    await Identity.storage.write(
      key: _familyKey,
      value: jsonEncode([
        for (final e in _signed.entries)
          if (keys.contains(e.key)) e.value.$2,
      ]),
    );
  }

  /// Clear all data (used by admin "reset" or tests).
  void clear() {
    _byUser.clear();
    _claimsSafe.clear();
    _signed.clear();
    _myReport = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    super.dispose();
  }
}

/// Global singleton — one per app instance.
final SafetyStatusService safetyStatusService = SafetyStatusService();
