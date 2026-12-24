import 'package:cloud_firestore/cloud_firestore.dart';

import 'audit_log.dart';
import 'cloud_write.dart';
import 'firebase_auth_service.dart';

typedef AnswerReport = ({
  String id,
  String question,
  String answer,
  String reason,
  DateTime? at,
  DateTime? reviewedAt,
});

/// "This AI answer is wrong or harmful." Only the sender and admins can read
/// a report.
class AnswerReportService {
  AnswerReportService({FirebaseFirestore? firestore, FirebaseAuthService? auth})
      : _injectedFirestore = firestore,
        _auth = auth ?? firebaseAuthService,
        _log = AuditLog(firestore: firestore, auth: auth);

  static const collection = 'answer_reports';

  /// The reasons the rules accept.
  static const reasons = ['wrong', 'dangerous', 'offensive', 'other'];

  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuthService _auth;
  final AuditLog _log;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// True when the server has it, or when it waits on this phone for the
  /// internet. Text past what the rules accept is cut off.
  Future<bool> send({
    required String question,
    required String answer,
    required String reason,
  }) async {
    // The rules count code points.
    String cut(String s, int max) => String.fromCharCodes(s.runes.take(max));
    if (answer.isEmpty || !reasons.contains(reason)) return false;
    if (!await _auth.signedIn()) return false;
    final result = await cloudWrite(() {
      final uid = _auth.uid;
      if (uid == null) throw StateError('not signed in');
      return _firestore.collection(collection).doc().set({
        'ownerUid': uid,
        'question': cut(question, 500),
        'answer': cut(answer, 4000),
        'reason': reason,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    return result != WriteResult.failed;
  }

  /// The newest ones. Admins only.
  Stream<List<AnswerReport>> latest() => _firestore
      .collection(collection)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => [
            for (final d in s.docs)
              (
                id: d.id,
                question: '${d.data()['question'] ?? ''}',
                answer: '${d.data()['answer'] ?? ''}',
                reason: '${d.data()['reason'] ?? ''}',
                at: (d.data()['createdAt'] as Timestamp?)?.toDate(),
                reviewedAt: DateTime.tryParse('${d.data()['reviewedAt']}'),
              ),
          ]);

  Future<WriteResult> markReviewed(String id) => cloudWrite(() {
        final at = DateTime.now().toUtc().toIso8601String();
        final batch = _firestore.batch();
        _log.add(batch, AuditLog.reviewId(id, at), AuditAction.answerReviewed,
            id);
        batch.update(
            _firestore.collection(collection).doc(id), {'reviewedAt': at});
        return batch.commit();
      });
}

final answerReportService = AnswerReportService();
