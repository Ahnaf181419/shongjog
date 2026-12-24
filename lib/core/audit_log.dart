import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'cloud_write.dart';
import 'firebase_auth_service.dart';

/// What an admin can do that is written down.
enum AuditAction {
  broadcast('broadcast'),
  campaignApproved('campaign_approved'),
  campaignRejected('campaign_rejected'),
  reportApproved('report_approved'),
  reportRejected('report_rejected'),
  answerReviewed('answer_reviewed'),
  export('export'),

  /// Written by tools/admin_access.py. The rules refuse them from the app.
  roleGranted('role_granted'),
  roleRevoked('role_revoked');

  const AuditAction(this.wire);
  final String wire;
}

typedef AuditEntry = ({
  String actor,

  /// Null for one that a newer version wrote.
  AuditAction? action,
  String target,
  String detail,

  /// Null until the server has set it.
  DateTime? at,
});

/// Who did what in the admin console, and when. The rules let admins add and
/// read, and nobody change or delete. A broadcast or a decision is only
/// accepted in the same batch as its entry, see `logged` in firestore.rules.
class AuditLog {
  AuditLog({FirebaseFirestore? firestore, FirebaseAuthService? auth})
      : _injectedFirestore = firestore,
        _injectedAuth = auth;

  static const collection = 'audit_log';

  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuthService? _injectedAuth;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// The entry id the rules expect for a decision on document [id].
  static String reviewId(String id, String reviewedAt) => '${id}_$reviewedAt';

  Map<String, dynamic> _entry(
      AuditAction action, String target, String? detail) {
    var uid = '', email = '';
    try {
      final auth = _injectedAuth ?? firebaseAuthService;
      uid = auth.uid ?? '';
      email = auth.email ?? '';
    } catch (_) {
      // No Firebase app. The server would refuse the write anyway.
    }
    return {
      'actorUid': uid,
      'actor': email,
      'action': action.wire,
      'target': target,
      'detail': ?detail,
      'at': FieldValue.serverTimestamp(),
    };
  }

  /// Put an entry into [batch], next to the action itself.
  void add(WriteBatch batch, String id, AuditAction action, String target,
          {String? detail}) =>
      batch.set(_firestore.collection(collection).doc(id),
          _entry(action, target, detail));

  /// For something that is not a write of its own, such as an export.
  Future<WriteResult> record(AuditAction action, String target,
          {String? detail}) =>
      cloudWrite(() => _firestore
          .collection(collection)
          .doc()
          .set(_entry(action, target, detail)));

  Stream<List<AuditEntry>> latest() => _firestore
      .collection(collection)
      .orderBy('at', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => [for (final d in s.docs) _read(d.data())]);

  /// Who made the decision at [reviewedAt], or null when that is not known.
  Future<String?> reviewer(String id, DateTime reviewedAt) async {
    try {
      final entry = await _firestore
          .collection(collection)
          .doc(reviewId(id, reviewedAt.toIso8601String()))
          .get();
      final data = entry.data();
      if (data == null) return null;
      final actor = _read(data).actor;
      return actor.isEmpty ? null : actor;
    } catch (e) {
      debugPrint('[AuditLog] reviewer not read: $e');
      return null;
    }
  }

  static AuditEntry _read(Map<String, dynamic> m) {
    String text(String key) => m[key] is String ? m[key] as String : '';
    return (
      actor: text('actor'),
      action: AuditAction.values
          .where((a) => a.wire == m['action'])
          .firstOrNull,
      target: text('target'),
      detail: text('detail'),
      at: m['at'] is Timestamp ? (m['at'] as Timestamp).toDate() : null,
    );
  }
}

final auditLog = AuditLog();
