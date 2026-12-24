import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../features/community/community_report_models.dart';
import 'audit_log.dart';
import 'cloud_write.dart';
import 'firebase_auth_service.dart';

/// Firestore-backed store for citizen-submitted damage reports.
///
/// The community layer's data half: a citizen files a report from the app, it
/// is written to Firestore as `pending`, and an admin approves or rejects it
/// from the coordinator panel. Same lifecycle as the campaign request flow
/// (see `features/admin/campaign_request.dart`), and the same Firestore
/// patterns — a flat collection, a `status` field, a `where` clause for the
/// reader's own slice, and an admin-only write for the decision.
///
/// Every method fails soft. A device that is offline, signed out, or pointed
/// at an unreachable project still gets an answer — an empty list, a `false`,
/// a swallowed exception — because the UI must never break on a network
/// problem.
class CommunityReportService extends ChangeNotifier {
  CommunityReportService({
    FirebaseFirestore? firestore,
    FirebaseAuthService? auth,
  }) : _injectedFirestore = firestore,
       _injectedAuth = auth,
       _log = AuditLog(firestore: firestore, auth: auth);

  final AuditLog _log;

  /// The collection every damage report lives in.
  static const collection = 'community_reports';

  /// The photo of a report, under the report's own id. Only the reporter and
  /// admins can read it.
  static const photos = 'report_photos';

  // Resolved lazily, NOT eagerly in the constructor — this service is a
  // top-level global singleton constructed at library load time, before
  // `Firebase.initializeApp()` runs in `main()`. Touching
  // `FirebaseFirestore.instance` here would throw synchronously and crash
  // app boot. Same note as CampaignRequestService.
  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuthService? _injectedAuth;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  FirebaseAuthService get _auth => _injectedAuth ?? firebaseAuthService;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSub;

  final List<CommunityReport> _reports = [];

  /// Every report this device can see.
  List<CommunityReport> get reports => List.unmodifiable(_reports);

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Start listening. Safe to call more than once.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _subscribeFirestore();
  }

  /// Re-scope the Firestore subscription to the caller's current role.
  ///
  /// The admin flag is a routing signal, not a security boundary (see
  /// `firebase_auth_service.dart`): it decides which query this device is
  /// allowed to issue. Call it after the device gains or loses the admin
  /// role, so the panel starts seeing pending reports — and stops — at once.
  void refreshSubscription() {
    _initialized = true;
    // After an admin signs out, other people's reports must not stay behind.
    final uid = _currentUid();
    if (!_auth.isAdminDevice && uid != null) {
      _reports.removeWhere(
        (r) => r.reporterUid.isNotEmpty && r.reporterUid != uid,
      );
    }
    _subscribeFirestore();
  }

  /// The reports this device may read.
  ///
  /// Admins read the whole collection (the rules allow it) and filter to
  /// pending in [pendingReports]. Everyone else reads only their own
  /// reports, and Firestore rejects a query the rules cannot prove is fully
  /// readable — so the query is scoped to `ownerUid` rather than left
  /// unfiltered.
  void _subscribeFirestore() {
    _firestoreSub?.cancel();
    _firestoreSub = null;
    try {
      final uid = _currentUid();
      final Query<Map<String, dynamic>> query;
      if (_auth.isAdminDevice) {
        query = _firestore.collection(collection);
      } else if (uid != null) {
        query = _firestore
            .collection(collection)
            .where('ownerUid', isEqualTo: uid);
      } else {
        // No identity yet (first launch, offline): nothing to subscribe to.
        return;
      }
      _firestoreSub = query.snapshots().listen(
        _mergeSnapshot,
        onError: (e) {
          debugPrint('CommunityReportService Firestore stream failed: $e');
        },
      );
    } catch (e) {
      debugPrint('CommunityReportService Firestore subscribe failed: $e');
    }
  }

  void _mergeSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    // Its owner deleted it.
    for (final change in snap.docChanges) {
      if (change.type != DocumentChangeType.removed) continue;
      _reports.removeWhere((r) => r.id == change.doc.id);
    }
    for (final doc in snap.docs) {
      final CommunityReport incoming;
      try {
        incoming = CommunityReport.fromJson(doc.data());
      } catch (e) {
        // Per-doc guard, NOT one around the loop: a single malformed
        // document must not take the whole list down with it.
        debugPrint(
          'CommunityReportService: skipping malformed doc '
          '${doc.id}: $e',
        );
        continue;
      }
      // Fall back to the document id when the payload carries none.
      final report = incoming.id.isEmpty
          ? incoming.copyWith(id: doc.id)
          : incoming;
      final index = _reports.indexWhere((r) => r.id == report.id);
      if (index == -1) {
        _reports.add(report);
      } else {
        _reports[index] = report;
      }
    }
    _sort();
    notifyListeners();
  }

  void _sort() {
    _reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// File a report, with at most one [photo] (see `cleanJpeg`), and say what
  /// became of each.
  ///
  /// The report is stamped with the caller's uid — the only identity a
  /// Firestore rule can verify — and written as `pending`, so a client
  /// cannot file a report that is already approved.
  ///
  /// The two are separate writes, the report first: a photo that is too slow
  /// or refused never takes the words with it. The report stays in the local
  /// list either way, so the citizen still sees what they filed.
  Future<({WriteResult report, WriteResult? photo})> submit(
    CommunityReport report, {
    Uint8List? photo,
  }) async {
    await initialize();
    if (!await _auth.signedIn()) {
      return (report: WriteResult.failed, photo: null);
    }
    final uid = _currentUid();
    final stamped = report.copyWith(reporterUid: uid ?? report.reporterUid);
    _reports.removeWhere((r) => r.id == stamped.id);
    _reports.add(stamped);
    _sort();
    notifyListeners();
    // Not awaited one after the other: Firestore sends them in this order.
    final words = cloudWrite(
      () => _firestore
          .collection(collection)
          .doc(stamped.id)
          .set(withOwnerUid(stamped.toJson(), auth: _auth)),
    );
    final picture = photo == null
        ? null
        : cloudWrite(
            () => _firestore
                .collection(photos)
                .doc(stamped.id)
                .set(withOwnerUid({'jpeg': Blob(photo)}, auth: _auth)),
          );
    return (report: await words, photo: await picture);
  }

  /// The photo of a report, or null if it has none. Throws when that cannot
  /// be found out now.
  Future<Uint8List?> photo(String id) async {
    final doc = await _firestore
        .collection(photos)
        .doc(id)
        .get()
        .timeout(const Duration(seconds: 30));
    final jpeg = doc.data()?['jpeg'];
    return jpeg is Blob ? jpeg.bytes : null;
  }

  /// The caller's own reports — the "my reports" list.
  ///
  /// Without an identity (first launch, offline) the locally filed reports
  /// are the only ones this device can attribute to the citizen, so those
  /// are what it shows.
  List<CommunityReport> myReports() {
    final uid = _currentUid();
    return _reports
        .where(
          (r) => uid == null ? r.reporterUid.isEmpty : r.reporterUid == uid,
        )
        .toList();
  }

  /// Reports waiting for a coordinator's decision — admins only.
  ///
  /// Client-side admin check, mirroring the campaign service's read scoping:
  /// a citizen's device must not even ask for the pending pile.
  List<CommunityReport> pendingReports() {
    if (!_auth.isAdminDevice) return const [];
    return _reports
        .where((r) => r.status == CommunityReportStatus.pending)
        .toList();
  }

  /// Reports already decided on, the latest decision first — admins only.
  List<CommunityReport> reviewedReports() {
    if (!_auth.isAdminDevice) return const [];
    return _reports
        .where((r) => r.status != CommunityReportStatus.pending)
        .toList()
      ..sort(
        (a, b) => (b.reviewedAt ?? b.createdAt).compareTo(
          a.reviewedAt ?? a.createdAt,
        ),
      );
  }

  /// How many reports are waiting for review.
  int get pendingCount => pendingReports().length;

  /// Mark a report as reviewed and accepted.
  Future<WriteResult> approve(String id) =>
      _setStatus(id, CommunityReportStatus.approved);

  /// Mark a report as reviewed and declined.
  Future<WriteResult> reject(String id) =>
      _setStatus(id, CommunityReportStatus.rejected);

  Future<WriteResult> _setStatus(
    String id,
    CommunityReportStatus status,
  ) async {
    await initialize();
    final index = _reports.indexWhere((r) => r.id == id);
    if (index == -1) return WriteResult.failed;
    final before = _reports[index];
    final now = DateTime.now().toUtc();
    _reports[index] = before.copyWith(status: status, reviewedAt: now);
    notifyListeners();
    // The rules are the real gate: an admin, one of the two decisions, and
    // its log entry in the same batch.
    return cloudWrite(
      () {
        final at = now.toIso8601String();
        final batch = _firestore.batch();
        _log.add(
          batch,
          AuditLog.reviewId(id, at),
          status == CommunityReportStatus.approved
              ? AuditAction.reportApproved
              : AuditAction.reportRejected,
          id,
        );
        batch.update(_firestore.collection(collection).doc(id), {
          'status': status.wire,
          'reviewedAt': at,
        });
        return batch.commit();
      },
      onRefused: () async {
        // Still waiting for a decision, so it must show up as that.
        final i = _reports.indexWhere((r) => r.id == id);
        if (i != -1) _reports[i] = before;
        notifyListeners();
      },
    );
  }

  /// The caller's auth uid, or null when there is no Firebase app yet.
  ///
  /// `FirebaseAuth.instance` throws SYNCHRONOUSLY when the app has not been
  /// initialized (offline first boot, or a unit test with no Firebase at
  /// all), so this cannot be a plain getter.
  String? _currentUid() {
    try {
      return _auth.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    super.dispose();
  }
}

/// Global singleton — one per app instance.
final communityReportService = CommunityReportService();
