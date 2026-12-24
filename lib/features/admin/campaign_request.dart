import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import '../../core/audit_log.dart';
import '../../core/cloud_write.dart';
import '../../core/firebase_auth_service.dart';

enum CampaignType {
  foodDonation,
  rescueOperation,
  medicalCamp,
  shelterSupport,
  clothingDonation,
  waterSupply;

  String label(BuildContext context) => switch (this) {
    CampaignType.foodDonation => AppLocalizations.of(context).campaignTypeFoodDonation,
    CampaignType.rescueOperation => AppLocalizations.of(context).campaignTypeRescue,
    CampaignType.medicalCamp => AppLocalizations.of(context).campaignTypeMedical,
    CampaignType.shelterSupport => AppLocalizations.of(context).campaignTypeShelter,
    CampaignType.clothingDonation => AppLocalizations.of(context).campaignTypeClothing,
    CampaignType.waterSupply => AppLocalizations.of(context).campaignTypeWater,
  };
}

enum CampaignStatus {
  pending,
  approved,
  rejected;

  String label(BuildContext context) => switch (this) {
    CampaignStatus.pending => AppLocalizations.of(context).campaignStatusPending,
    CampaignStatus.approved => AppLocalizations.of(context).campaignStatusApproved,
    CampaignStatus.rejected => AppLocalizations.of(context).campaignStatusRejected,
  };
}

class CampaignRequest {
  final String id;
  final String userId;
  final String userName;
  final String userPhone;
  final CampaignType type;
  final double latitude;
  final double longitude;
  final String address;
  final String landmark;
  final String description;
  final DateTime timestamp;
  CampaignStatus status;
  String? adminNotes;
  DateTime? reviewedAt;

  CampaignRequest({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhone,
    required this.type,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.landmark = '',
    required this.description,
    required this.timestamp,
    this.status = CampaignStatus.pending,
    this.adminNotes,
    this.reviewedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'userPhone': userPhone,
        'type': type.index,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        'landmark': landmark,
        'description': description,
        'timestamp': timestamp.toIso8601String(),
        'status': status.index,
        // Emitted ONLY when set. `firestore.rules` rejects a create carrying
        // an `adminNotes` or `reviewedAt` key at all — and Firestore counts a
        // key explicitly set to null as present, not absent. Writing them
        // unconditionally denied every single submission, and the
        // PERMISSION_DENIED was swallowed below, so the submitter saw a
        // success snackbar while no admin ever received the request.
        // Same conditional shape as SafetyReport.toJson.
        if (adminNotes != null) 'adminNotes': adminNotes,
        if (reviewedAt != null) 'reviewedAt': reviewedAt!.toIso8601String(),
      };

  /// What goes into the `campaigns` document. An approved campaign is readable
  /// by every signed-in device, so the submitter's name and phone never go in
  /// it: they live in `campaign_contacts/{id}`, which only an admin and the
  /// submitter can read. [toJson] is the on-device cache format.
  Map<String, dynamic> toPublicJson() => toJson()
    ..remove('userName')
    ..remove('userPhone');

  factory CampaignRequest.fromJson(Map<String, dynamic> json) => CampaignRequest(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        userName: json['userName'] as String? ?? '',
        userPhone: json['userPhone'] as String? ?? '',
        type: CampaignType.values[json['type'] as int? ?? 0],
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
        address: json['address'] as String? ?? '',
        landmark: json['landmark'] as String? ?? '',
        description: json['description'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
        status: CampaignStatus.values[json['status'] as int? ?? 0],
        adminNotes: json['adminNotes'] as String?,
        reviewedAt: json['reviewedAt'] != null
            ? DateTime.tryParse(json['reviewedAt'] as String)
            : null,
      );

  CampaignRequest copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userPhone,
    CampaignType? type,
    double? latitude,
    double? longitude,
    String? address,
    String? landmark,
    String? description,
    DateTime? timestamp,
    CampaignStatus? status,
    String? adminNotes,
    DateTime? reviewedAt,
  }) =>
      CampaignRequest(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        userName: userName ?? this.userName,
        userPhone: userPhone ?? this.userPhone,
        type: type ?? this.type,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        address: address ?? this.address,
        landmark: landmark ?? this.landmark,
        description: description ?? this.description,
        timestamp: timestamp ?? this.timestamp,
        status: status ?? this.status,
        adminNotes: adminNotes ?? this.adminNotes,
        reviewedAt: reviewedAt ?? this.reviewedAt,
      );
}

class CampaignRequestService extends ChangeNotifier {
  CampaignRequestService({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore,
        _log = AuditLog(firestore: firestore);

  final AuditLog _log;

  static const _fileName = 'campaign_requests.json';
  static const _collection = 'campaigns';
  static const _contactsCollection = 'campaign_contacts';

  @visibleForTesting
  static String? debugFilesDirOverride;

  // Resolved lazily via [_firestore] below, NOT eagerly in the constructor.
  // This service is a top-level global singleton constructed at library
  // load time, before `Firebase.initializeApp()` runs in `main()` —
  // eagerly touching `FirebaseFirestore.instance` here would throw
  // synchronously (no Firebase app yet) and crash app boot.
  final FirebaseFirestore? _injectedFirestore;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _contactsSub;

  /// Submitter contacts by campaign id. Filled on an admin device only.
  final Map<String, ({String name, String phone})> _contacts = {};

  List<CampaignRequest> _requests = [];
  List<CampaignRequest> get requests => List.unmodifiable(_requests);

  List<CampaignRequest> get pendingRequests =>
      _requests.where((r) => r.status == CampaignStatus.pending).toList();

  List<CampaignRequest> get approvedRequests =>
      _requests.where((r) => r.status == CampaignStatus.approved).toList();

  /// Everything an admin has already decided on, approved or rejected.
  ///
  /// The admin list used to append [approvedRequests] alone, so a rejected
  /// request vanished from the panel entirely the moment it was rejected —
  /// no record that a decision had been made, and no way to see it had not
  /// simply been missed.
  List<CampaignRequest> get reviewedRequests =>
      _requests.where((r) => r.status != CampaignStatus.pending).toList();

  int get pendingCount => pendingRequests.length;

  bool _initialized = false;
  bool get isInitialized => _initialized;

  Future<File> _file() async {
    final dir = debugFilesDirOverride ??
        (await getApplicationDocumentsDirectory()).path;
    return File('$dir/$_fileName');
  }

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final f = await _file();
      if (await f.exists()) {
        final raw = await f.readAsString();
        final list = jsonDecode(raw) as List;
        _requests = list
            .map((e) => CampaignRequest.fromJson(e as Map<String, dynamic>))
            // A cache left by an earlier admin session, or by a version that
            // stored everyone's contact, is not carried forward.
            .map((r) => firebaseAuthService.isAdminDevice
                ? r
                : r.copyWith(userName: '', userPhone: ''))
            .toList();
        _requests.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      }
    } catch (e) {
      debugPrint('CampaignRequestService init failed: $e');
    }
    _initialized = true;
    notifyListeners();
    _subscribeFirestore();
  }

  /// Listen for cross-device campaign requests. The local JSON cache
  /// (loaded above) paints instantly on cold start; this stream keeps it
  /// live and in sync with what other devices submitted or an admin
  /// approved elsewhere. Best-effort — a failure here (offline, no
  /// Firebase project reachable) leaves the app on local-only data.
  /// Subscribe to the slice of the collection this device is allowed to read.
  ///
  /// A campaign request carries the submitter's name, phone and coordinates.
  /// Every device used to stream the *whole* collection, so any signed-in
  /// (anonymous) install could enumerate that for every pending request.
  /// `firestore.rules` now restricts the unfiltered read to admins, and a
  /// Firestore query is rejected outright unless the rules can prove every
  /// document it could return is readable — so a non-admin device must ask
  /// only for approved campaigns, which is all it ever displays (the map
  /// markers in `shelter_map_screen.dart`).
  void _subscribeFirestore() {
    _firestoreSub?.cancel();
    _contactsSub?.cancel();
    try {
      if (firebaseAuthService.isAdminDevice) {
        _contactsSub = _firestore
            .collection(_contactsCollection)
            .snapshots()
            .listen(_mergeContacts, onError: (e) {
          debugPrint('CampaignRequestService contacts stream failed: $e');
        });
      }
      final Query<Map<String, dynamic>> query =
          firebaseAuthService.isAdminDevice
              ? _firestore.collection(_collection)
              : _firestore.collection(_collection).where('status',
                  isEqualTo: CampaignStatus.approved.index);
      _firestoreSub = query.snapshots().listen(_mergeFirestoreSnapshot,
          onError: (e) {
        debugPrint('CampaignRequestService Firestore stream failed: $e');
      });
    } catch (e) {
      debugPrint('CampaignRequestService Firestore subscribe failed: $e');
    }
  }

  /// Re-subscribe after this device gains or loses the admin role, so the
  /// panel starts seeing pending requests the moment an admin signs in —
  /// and stops seeing them on sign-out. Signing out also drops what the admin
  /// session downloaded: other people's contacts must not stay on the phone.
  void refreshSubscription() {
    if (!_initialized) return;
    if (!firebaseAuthService.isAdminDevice) {
      _contacts.clear();
      unawaited(clear());
    }
    _subscribeFirestore();
  }

  /// The server cuts off a phone without an account. Call when it has one.
  void resubscribe() {
    if (_initialized) _subscribeFirestore();
  }

  void _mergeContacts(QuerySnapshot<Map<String, dynamic>> snap) {
    for (final doc in snap.docs) {
      final name = doc.data()['userName'];
      final phone = doc.data()['userPhone'];
      _contacts[doc.id] = (
        name: name is String ? name : '',
        phone: phone is String ? phone : '',
      );
    }
    _requests = _requests.map(_withContact).toList();
    unawaited(_save());
    notifyListeners();
  }

  CampaignRequest _withContact(CampaignRequest r) {
    final c = _contacts[r.id];
    return c == null ? r : r.copyWith(userName: c.name, userPhone: c.phone);
  }

  void _mergeFirestoreSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    if (!snap.metadata.isFromCache && !snap.metadata.hasPendingWrites) {
      // Withdrawn. Nobody should walk to a camp that is not there. Only an
      // admin is sent requests that are not approved.
      final there = {for (final d in snap.docs) d.id};
      _requests.removeWhere((r) =>
          !there.contains(r.id) &&
          (firebaseAuthService.isAdminDevice ||
              r.status == CampaignStatus.approved));
    }
    for (final doc in snap.docs) {
      // Per-doc try/catch, NOT one around the loop.
      //
      // `fromJson` indexes `CampaignType.values[...]` and
      // `CampaignStatus.values[...]` with a raw int from the document, so a
      // single doc carrying `type: 99` throws RangeError. This runs inside a
      // stream listener, so before this guard one such document — writable by
      // any signed-in device, and undeletable because the rules deny delete
      // to every client — permanently broke the campaign list on EVERY
      // install, recoverable only by hand-editing Firestore in the console.
      // The rules now range-check these fields; this is the second line of
      // defence, and it also covers docs written before that rule landed.
      CampaignRequest incoming;
      try {
        incoming = _withContact(CampaignRequest.fromJson(doc.data()));
      } catch (e) {
        debugPrint('CampaignRequestService: skipping malformed doc '
            '${doc.id}: $e');
        continue;
      }
      // Documents from before the contact split still carry it inline.
      if (!firebaseAuthService.isAdminDevice) {
        incoming = incoming.copyWith(userName: '', userPhone: '');
      }
      final index = _requests.indexWhere((r) => r.id == incoming.id);
      if (index == -1) {
        _requests.add(incoming);
      } else {
        _requests[index] = incoming;
      }
    }
    _requests.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    unawaited(_save());
    notifyListeners();
  }

  Future<WriteResult> submitRequest(CampaignRequest request) async {
    await initialize();
    if (!await firebaseAuthService.signedIn()) return WriteResult.failed;
    try {
      // Filled in before there was an account, it names this phone's own id,
      // which the rules do not accept.
      request = request.copyWith(userId: firebaseAuthService.uid);
    } catch (_) {
      // No Firebase app.
    }
    _requests.insert(0, request);
    await _save();
    notifyListeners();
    return cloudWrite(() {
      // One batch: the contact is only accepted next to its own campaign.
      final batch = _firestore.batch()
        ..set(_firestore.collection(_collection).doc(request.id),
            withOwnerUid(request.toPublicJson()))
        ..set(
            _firestore.collection(_contactsCollection).doc(request.id),
            withOwnerUid({
              'userName': request.userName,
              'userPhone': request.userPhone,
            }));
      return batch.commit();
    });
  }

  Future<WriteResult> updateRequestStatus(
    String requestId,
    CampaignStatus status, {
    String? adminNotes,
  }) async {
    await initialize();
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return WriteResult.failed;
    final before = _requests[index];
    final updated = before.copyWith(
      status: status,
      adminNotes: adminNotes,
      reviewedAt: DateTime.now(),
    );
    _requests[index] = updated;
    await _save();
    notifyListeners();
    return cloudWrite(() {
      final batch = _firestore.batch();
      final at = updated.reviewedAt!.toIso8601String();
      // The rules accept a decision only together with its log entry.
      _log.add(
          batch,
          AuditLog.reviewId(requestId, at),
          status == CampaignStatus.approved
              ? AuditAction.campaignApproved
              : AuditAction.campaignRejected,
          requestId);
      // An old document still has the contact inline, and approving it would
      // publish it. Move it out in the same write.
      if (updated.userName.isNotEmpty || updated.userPhone.isNotEmpty) {
        batch.set(_firestore.collection(_contactsCollection).doc(requestId), {
          'ownerUid': updated.userId,
          'userName': updated.userName,
          'userPhone': updated.userPhone,
        });
      }
      batch.update(_firestore.collection(_collection).doc(requestId), {
        'status': updated.status.index,
        // Only when set: the rules reject a null note.
        if (updated.adminNotes != null) 'adminNotes': updated.adminNotes,
        'reviewedAt': at,
        'userName': FieldValue.delete(),
        'userPhone': FieldValue.delete(),
      });
      return batch.commit();
    }, onRefused: () async {
      // Still waiting for a decision, so it must show up as that.
      final i = _requests.indexWhere((r) => r.id == requestId);
      if (i != -1) _requests[i] = before;
      await _save();
      notifyListeners();
    });
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      final raw = jsonEncode(_requests.map((r) => r.toJson()).toList());
      // In one go: two writes at once can leave half a file.
      f.writeAsStringSync(raw);
    } catch (e) {
      debugPrint('CampaignRequestService save failed: $e');
    }
  }

  Future<void> clear() async {
    _requests.clear();
    try {
      final f = await _file();
      if (await f.exists()) {
        await f.delete();
      }
    } catch (e) {
      debugPrint('CampaignRequestService clear failed: $e');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    _contactsSub?.cancel();
    super.dispose();
  }
}

final campaignRequestService = CampaignRequestService();