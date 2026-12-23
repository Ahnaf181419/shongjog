import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/contacts/contact_model.dart';
import 'package:shongjog/features/emergency/sos_sms_template.dart';
import 'package:shongjog/features/household/household_check_in.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/pairing/member_reports.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';

/// Who only "says" they are safe, as the household card shows it.
Map<String, DateTime> claimedCheckIns(
        List<HouseholdMember> members, Iterable<SafetyReport> reports) =>
    {
      for (final m in members)
        if (newsAbout(m, reports).claimed case final r? when r.isSafe)
          m.name: r.timestamp,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('checkInPhones', () {
    test('collects member phones then contact phones, in order', () {
      final members = [
        const HouseholdMember(name: 'মা', relation: 'মা', phone: '0171'),
        const HouseholdMember(name: 'বাবা', relation: 'বাবা', phone: '0172'),
      ];
      const contacts = [
        Contact(
            id: 'c1',
            nameBn: 'করিম',
            phone: '0173',
            category: ContactCategory.other),
      ];
      expect(checkInPhones(members, contacts), ['0171', '0172', '0173']);
    });

    test('skips members without a phone and empty numbers', () {
      final members = [
        const HouseholdMember(name: 'শিশু', relation: 'মেয়ে'),
        const HouseholdMember(name: 'মা', relation: 'মা', phone: ' '),
        const HouseholdMember(name: 'বাবা', relation: 'বাবা', phone: '0171'),
      ];
      expect(checkInPhones(members, const []), ['0171']);
    });

    test('de-duplicates a phone shared by member and contact', () {
      final members = [
        const HouseholdMember(name: 'মা', relation: 'মা', phone: '0171'),
      ];
      const contacts = [
        Contact(
            id: 'c1',
            nameBn: 'করিম',
            phone: '0171',
            category: ContactCategory.other),
        Contact(
            id: 'c2',
            nameBn: 'রফিক',
            phone: '0172',
            category: ContactCategory.other),
      ];
      expect(checkInPhones(members, contacts), ['0171', '0172']);
    });
  });

  group('checkInReportId / dedupe key', () {
    test('report id carries the household prefix like the beacon ids', () {
      final id = checkInReportId(DateTime.fromMicrosecondsSinceEpoch(42));
      expect(id, 'household-42');
    });

    test('dedupe key is the reportId|phone shape SmsQueue records', () {
      expect(checkInDedupeKey('household-42', '0171'), 'household-42|0171');
    });
  });

  group('safeSmsBody', () {
    test('carries the safe message and the maps link when GPS exists', () {
      final body =
          safeSmsBody('রফিক', '0171', 23.8103, 90.4125);
      expect(body, contains('আমি নিরাপদ আছি'));
      expect(body, contains('রফিক'));
      expect(body, contains('0171'));
      expect(body, contains('https://maps.google.com/?q=23.8103,90.4125'));
    });

    test('omits the location line when GPS failed quietly', () {
      final body = safeSmsBody('রফিক', '0171', null, null);
      expect(body, isNot(contains('maps.google.com')));
    });
  });

  group('checkInOutcome', () {
    test('sent when anything was delivered now', () {
      expect(
          checkInOutcome(sent: 2, pending: 0), CheckInOutcome.sent);
    });

    test('queued when everything waits for connectivity', () {
      expect(
          checkInOutcome(sent: 0, pending: 3), CheckInOutcome.queued);
    });

    test('noRecipients when there is nobody configured to reach', () {
      expect(checkInOutcome(sent: 0, pending: 0),
          CheckInOutcome.noRecipients);
    });
  });

  group('claimedCheckIns', () {
    final members = [
      const HouseholdMember(name: 'আয়েশা বেগম', relation: 'মা'),
      const HouseholdMember(name: 'নূর', relation: 'ছেলে'),
    ];

    SafetyReport report(
            {required String name,
            required String status,
            required DateTime at}) =>
        SafetyReport(
          id: 'r-$name-$at',
          userId: 'u-$name',
          userName: name,
          userPhone: '',
          status: status,
          timestamp: at,
        );

    test('a SAFE report matching a member name records their time', () {
      final at = DateTime(2026, 12, 22, 10, 30);
      final out = claimedCheckIns(members, [
        report(name: 'আয়েশা বেগম', status: SafetyReport.safeStatus, at: at),
      ]);
      expect(out, {'আয়েশা বেগম': at});
    });

    test('danger reports and unknown names are ignored', () {
      final at = DateTime(2026, 12, 22, 10, 30);
      final out = claimedCheckIns(members, [
        report(name: 'নূর', status: SafetyReport.dangerStatus, at: at),
        report(name: 'অচেনা লোক', status: SafetyReport.safeStatus, at: at),
      ]);
      expect(out, isEmpty);
    });

    test('the latest of several matching reports wins', () {
      final older = DateTime(2026, 12, 22, 9);
      final newer = DateTime(2026, 12, 22, 11);
      final out = claimedCheckIns(members, [
        report(name: 'নূর', status: SafetyReport.safeStatus, at: newer),
        report(name: 'নূর', status: SafetyReport.safeStatus, at: older),
      ]);
      expect(out, {'নূর': newer});
    });
  });

  group('mergeCheckIns', () {
    test('a newer incoming time replaces the known one', () {
      final known = {'মা': DateTime(2026, 12, 22, 9)};
      final incoming = {'মা': DateTime(2026, 12, 22, 11)};
      expect(mergeCheckIns(known, incoming), incoming);
    });

    test('a stale incoming time cannot regress a newer known one', () {
      final known = {'মা': DateTime(2026, 12, 22, 11)};
      final incoming = {'মা': DateTime(2026, 12, 22, 9)};
      expect(mergeCheckIns(known, incoming), known);
    });

    test('keeps untouched entries and adds new members', () {
      final known = {'মা': DateTime(2026, 12, 22, 9)};
      final incoming = {'নূর': DateTime(2026, 12, 22, 10)};
      final merged = mergeCheckIns(known, incoming);
      expect(merged.keys, containsAll(['মা', 'নূর']));
    });
  });

  group('HouseholdStore check-in persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('recordCheckIns persists and loadCheckIns round-trips', () async {
      final at = DateTime(2026, 12, 22, 10, 30);
      await HouseholdStore.recordCheckIns({'আয়েশা বেগম': at});
      final loaded = await HouseholdStore.loadCheckIns();
      expect(loaded, {'আয়েশা বেগম': at});
    });

    test('recordCheckIns only moves timestamps forward', () async {
      final newer = DateTime(2026, 12, 22, 11);
      final older = DateTime(2026, 12, 22, 9);
      await HouseholdStore.recordCheckIns({'মা': newer});
      await HouseholdStore.recordCheckIns({'মা': older});
      final loaded = await HouseholdStore.loadCheckIns();
      expect(loaded, {'মা': newer});
    });

    test('loadCheckIns degrades corrupt JSON to an empty map', () async {
      SharedPreferences.setMockInitialValues(
          {'pref_household_checkins': '{{{corrupt'});
      final loaded = await HouseholdStore.loadCheckIns();
      expect(loaded, isEmpty);
    });

    test('loadCheckIns with nothing saved returns an empty map', () async {
      expect(await HouseholdStore.loadCheckIns(), isEmpty);
    });
  });
}
