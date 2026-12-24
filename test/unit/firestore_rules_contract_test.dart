import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/core/answer_report_service.dart';
import 'package:shongjog/core/audit_log.dart';
import 'package:shongjog/features/admin/campaign_request.dart';
import 'package:shongjog/features/community/community_report_models.dart';
import 'package:shongjog/features/community/report_photo.dart';
import 'package:shongjog/features/damage_scanner/damage_scan_service.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';

/// The rules accept only the keys they list. A field added to a model but not
/// to `firestore.rules` would make every write of it fail, and the services
/// swallow that error. This does not evaluate the rules; it only compares the
/// key lists.
void main() {
  final rules = File('firestore.rules').readAsStringSync();

  Set<String> allowedKeys(String collection) {
    final block = rules.substring(rules.indexOf('match /$collection/'));
    final list = RegExp(r'onlyKeys\(\[([^\]]*)\]').firstMatch(block)!.group(1)!;
    return RegExp("'(\\w+)'").allMatches(list).map((m) => m.group(1)!).toSet();
  }

  final now = DateTime(2026);

  test('every key the app writes is one the rules accept', () {
    final writes = <String, Map<String, dynamic>>{
      'campaigns': CampaignRequest(
        id: '1',
        userId: 'u',
        userName: 'n',
        userPhone: '1',
        type: CampaignType.foodDonation,
        latitude: 1,
        longitude: 1,
        address: '',
        description: '',
        timestamp: now,
      ).toPublicJson(),
      'broadcasts': AdminMessage(id: '1', text: 't', timestamp: now, areas: ['Khulna'], oneIn: 2)
              .toJson(),
      'safety_reports': SafetyReport(
        id: '1',
        userId: 'u',
        userPhone: '',
        status: SafetyReport.dangerStatus,
        dangerType: DangerType.fire,
        note: 'n',
        lat: 1,
        lon: 1,
        timestamp: now,
      ).toJson(),
      'community_reports': CommunityReport(
        id: '1',
        damageType: DamageType.flood,
        createdAt: now,
      ).toJson(),
    };
    writes.forEach((collection, json) {
      final keys = {
        ...json.keys,
        if (collection != 'broadcasts') 'ownerUid',
      };
      expect(allowedKeys(collection), keys, reason: collection);
    });
  });

  test('the rules and the app agree on names and sizes', () {
    for (final a in AuditAction.values) {
      expect(rules.contains("'${a.wire}'"),
          // Those two are written by the owner's tool only.
          !a.name.startsWith('role'),
          reason: a.wire);
    }
    for (final r in AnswerReportService.reasons) {
      expect(rules, contains("'$r'"));
    }
    expect(rules, contains('jpeg.size() <= $maxPhotoBytes'));
  });

  test('admin comes from the token claim, and role is not writable', () {
    expect(rules, contains('request.auth.token.admin == true'));
    expect(rules, isNot(contains(".data.role")));
    expect(allowedKeys('users'), {'uid', 'name', 'lastSeen'});
  });
}
