import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/features/admin/campaign_request.dart';
import 'package:shongjog/features/community/community_report_models.dart';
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
      'broadcasts': AdminMessage(id: '1', text: 't', timestamp: now).toJson(),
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

  test('admin comes from the token claim, and role is not writable', () {
    expect(rules, contains('request.auth.token.admin == true'));
    expect(rules, isNot(contains(".data.role")));
    expect(allowedKeys('users'), {'uid', 'name', 'lastSeen'});
  });
}
