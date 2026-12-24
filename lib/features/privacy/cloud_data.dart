import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'online_choice.dart';

/// What this phone may have online, in the order it is deleted. The account
/// comes last: it is the only proof that the rest belongs to this person.
enum CloudPart {
  statuses('safety_reports'),
  // Before its report: what is most personal goes first.
  photos('report_photos'),
  damage('community_reports'),
  contacts('campaign_contacts'),
  campaigns('campaigns'),
  answers('answer_reports'),
  listing('users'),
  account(null);

  const CloudPart(this.collection);
  final String? collection;
}

/// What came of a run. [refused] is what the server would not delete, or would
/// not even show. [interrupted] means that the connection or the server failed
/// on the way, and the same run can be started again.
typedef CloudDeletion = ({
  int deleted,
  int emptied,
  Set<CloudPart> refused,
  bool interrupted,
});

class CloudData {
  CloudData({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    this.patience = const Duration(seconds: 20),
  })  : _givenStore = firestore,
        _givenAuth = auth;

  final FirebaseFirestore? _givenStore;
  final FirebaseAuth? _givenAuth;
  FirebaseFirestore get _store => _givenStore ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _givenAuth ?? FirebaseAuth.instance;

  /// How long one step may take. Offline, a write never answers at all.
  final Duration patience;

  /// The number the online records are filed under, or null without one.
  String? get reference {
    try {
      return _auth.currentUser?.uid;
    } catch (_) {
      return null; // Firebase did not start
    }
  }

  /// Delete everything of this phone's that the server lets it delete.
  ///
  /// The account is kept while anything else was refused, because without it
  /// nobody can delete the rest from the app later. [accountAnyway] skips that.
  Future<CloudDeletion> deleteMine({bool accountAnyway = false}) async {
    var deleted = 0, emptied = 0;
    final refused = <CloudPart>{};
    CloudDeletion result({bool interrupted = false}) => (
          deleted: deleted,
          emptied: emptied,
          refused: refused,
          interrupted: interrupted,
        );
    bool? before;
    var off = false;
    try {
      final user = _auth.currentUser;
      if (user == null) return result(interrupted: true);
      // A report still waiting on this phone would arrive after its deletion.
      await _store.waitForPendingWrites().timeout(patience);

      for (final part in CloudPart.values) {
        final name = part.collection;
        if (name == null || part == CloudPart.listing) continue;
        try {
          final mine = await _store
              .collection(name)
              .where('ownerUid', isEqualTo: user.uid)
              .get(const GetOptions(source: Source.server))
              .timeout(patience);
          for (final doc in mine.docs) {
            if (await _allowed(doc.reference.delete)) {
              deleted++;
              continue;
            }
            refused.add(part);
            // A damage report nobody has handled yet may still be corrected by
            // its owner, so at least its words and place can go.
            if (part == CloudPart.damage &&
                doc.data()['status'] == 'pending' &&
                await _allowed(() => doc.reference.update(const {
                      'locationLabel': '',
                      'description': '',
                      'latitude': 0,
                      'longitude': 0,
                      'injuredCount': 0,
                      'needsHelp': false,
                    }))) {
              emptied++;
            }
          }
          if (part == CloudPart.statuses && !refused.contains(part)) {
            await OnlineChoice.dangerDeleted();
          }
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          refused.add(part);
        }
      }

      // Or the next start of the app would list the name again. Not earlier: a
      // run that fails must not leave "in danger" switched off.
      before = (await OnlineChoice.read()).coordinators;
      await OnlineChoice.setCoordinators(false);
      off = true;
      final row = _store.collection('users').doc(user.uid);
      if ((await row
              .get(const GetOptions(source: Source.server))
              .timeout(patience))
          .exists) {
        if (await _allowed(row.delete)) {
          deleted++;
        } else {
          refused.add(CloudPart.listing);
          if (await _allowed(() => row.update({'name': ''}))) emptied++;
        }
      }

      // A coordinator's account is not this app's to delete.
      if (!user.isAnonymous || (refused.isNotEmpty && !accountAnyway)) {
        refused.add(CloudPart.account);
        return result();
      }
      try {
        await user.delete().timeout(patience);
        deleted++;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'network-request-failed') rethrow;
        // Gone already, by an earlier run whose answer got lost.
        if (e.code != 'user-not-found' && e.code != 'user-token-expired') {
          refused.add(CloudPart.account);
          return result();
        }
      }
      await _auth.signOut();
      return result();
    } catch (e) {
      debugPrint('[CloudData] stopped: ${e.runtimeType}');
      if (off) await OnlineChoice.setCoordinators(before);
      return result(interrupted: true);
    }
  }

  /// False when the server's rules say no. Anything else is thrown.
  Future<bool> _allowed(Future<void> Function() write) async {
    try {
      await write().timeout(patience);
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return false;
      rethrow;
    }
  }
}
