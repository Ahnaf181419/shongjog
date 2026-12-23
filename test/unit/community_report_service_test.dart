import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/community_report_service.dart';
import 'package:shongjog/core/firebase_auth_service.dart';
import 'package:shongjog/features/community/community_report_models.dart';
import 'package:shongjog/features/damage_scanner/damage_scan_service.dart';

CommunityReport _report(
  String id, {
  CommunityReportStatus status = CommunityReportStatus.pending,
}) {
  return CommunityReport(
    id: id,
    damageType: DamageType.flood,
    latitude: 23.81,
    longitude: 90.41,
    locationLabel: 'Mirpur 10',
    description: 'Water entered the ground floor',
    needsHelp: true,
    injuredCount: 2,
    createdAt: DateTime.utc(2026, 9, 15, 10, 30),
    status: status,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore fakeFs;
  late FirebaseAuthService auth;

  setUp(() async {
    fakeFs = FakeFirebaseFirestore();
    auth = FirebaseAuthService(
      // Holds the claim, so tests that set the saved admin flag keep it.
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(customClaim: {'admin': true}),
      ),
    );
    SharedPreferences.setMockInitialValues({});
    await auth.loadAdminFlag();
  });

  group('CommunityReport model', () {
    test('toJson/fromJson round-trips every field', () {
      final report = _report('r1');
      final decoded = CommunityReport.fromJson(report.toJson());

      expect(decoded.id, 'r1');
      expect(decoded.damageType, DamageType.flood);
      expect(decoded.latitude, 23.81);
      expect(decoded.longitude, 90.41);
      expect(decoded.locationLabel, 'Mirpur 10');
      expect(decoded.description, 'Water entered the ground floor');
      expect(decoded.needsHelp, isTrue);
      expect(decoded.injuredCount, 2);
      expect(decoded.createdAt, report.createdAt);
      expect(decoded.status, CommunityReportStatus.pending);
    });

    test('the status travels as its name, not its index', () {
      // The campaign model stores the enum INDEX and indexes
      // `CampaignStatus.values` with it, so one document carrying an
      // out-of-range int threw a RangeError inside a stream listener and
      // broke the list on every install. A name parses back safely.
      expect(_report('r1').toJson()['status'], 'pending');
      expect(
        CommunityReport.fromJson({'status': 'approved'}).status,
        CommunityReportStatus.approved,
      );
    });

    test('an unrecognised damage type decodes as unknown', () {
      final decoded = CommunityReport.fromJson({
        ..._report('r1').toJson(),
        'damageType': 'meteor-strike',
      });
      expect(decoded.damageType, DamageType.unknown);
    });

    test('an unrecognised status decodes as pending', () {
      final decoded = CommunityReport.fromJson({
        ..._report('r1').toJson(),
        'status': 'shelved',
      });
      expect(decoded.status, CommunityReportStatus.pending);
    });

    test('wrong-typed fields fall back instead of throwing', () {
      // This runs inside a Firestore stream listener — one document with an
      // unexpected type must not take the whole list down with it.
      final decoded = CommunityReport.fromJson({
        'id': 42,
        'latitude': 'north',
        'longitude': true,
        'needsHelp': 'yes',
        'injuredCount': 'two',
        'createdAt': 'not-a-date',
        'locationLabel': 7,
      });
      expect(decoded.id, '');
      expect(decoded.latitude, 0);
      expect(decoded.longitude, 0);
      expect(decoded.needsHelp, isFalse);
      expect(decoded.injuredCount, 0);
      expect(decoded.locationLabel, '');
    });
  });

  group('CommunityReportService', () {
    test('submit writes a pending report owned by the caller', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.submit(_report('r1'));

      final snap = await fakeFs.collection('community_reports').doc('r1').get();
      expect(snap.exists, isTrue);
      expect(snap.data()!['status'], 'pending');
      expect(snap.data()!['damageType'], 'flood');
      expect(snap.data()!['needsHelp'], isTrue);
      // `ownerUid` is the field the Firestore rules can verify; both it and
      // `reporterUid` have to be the caller.
      expect(snap.data()!['ownerUid'], auth.uid);
      expect(snap.data()!['reporterUid'], auth.uid);
    });

    test('submit keeps the report visible to the citizen', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.submit(_report('r1'));
      expect(svc.myReports().map((r) => r.id), ['r1']);
    });

    test('myReports shows only the caller\'s own reports', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.submit(_report('mine'));
      await fakeFs.collection('community_reports').doc('theirs').set({
        ..._report('theirs').toJson(),
        'ownerUid': 'somebody-else',
        'reporterUid': 'somebody-else',
      });
      await svc.initialize();
      await Future<void>.delayed(Duration.zero);

      expect(svc.myReports().map((r) => r.id), ['mine']);
    });

    test('pendingReports is admin-only', () async {
      final citizen = CommunityReportService(firestore: fakeFs, auth: auth);
      await citizen.submit(_report('r1'));
      expect(citizen.pendingReports(), isEmpty);
      expect(citizen.pendingCount, 0);

      SharedPreferences.setMockInitialValues({
        FirebaseAuthService.prefIsAdminDevice: true,
      });
      await auth.loadAdminFlag();

      final admin = CommunityReportService(firestore: fakeFs, auth: auth);
      await admin.initialize();
      await Future<void>.delayed(Duration.zero);

      expect(admin.pendingReports().map((r) => r.id), ['r1']);
      expect(admin.pendingCount, 1);
    });

    test('approve moves a report out of pending', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.submit(_report('r1'));
      await svc.approve('r1');

      expect(svc.pendingReports(), isEmpty);
      expect(svc.reports.first.status, CommunityReportStatus.approved);

      final snap = await fakeFs.collection('community_reports').doc('r1').get();
      expect(snap.data()!['status'], 'approved');
    });

    test('reject marks a report rejected', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.submit(_report('r1'));
      await svc.reject('r1');

      expect(svc.pendingReports(), isEmpty);
      expect(svc.reports.first.status, CommunityReportStatus.rejected);

      final snap = await fakeFs.collection('community_reports').doc('r1').get();
      expect(snap.data()!['status'], 'rejected');
    });

    test('an unknown id is a no-op, not a crash', () async {
      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.approve('does-not-exist');
      await svc.reject('does-not-exist');
      expect(svc.reports, isEmpty);
    });

    test('one malformed document cannot poison the whole list', () async {
      // `ownerUid` is set on both: a citizen's query is scoped to it, so a
      // document without it is invisible to this device by design.
      await fakeFs.collection('community_reports').doc('poison').set({
        ..._report('poison').toJson(),
        'ownerUid': auth.uid,
        'reporterUid': auth.uid,
        'damageType': 'meteor-strike',
        'injuredCount': 'two',
      });
      await fakeFs.collection('community_reports').doc('good').set({
        ..._report('good').toJson(),
        'ownerUid': auth.uid,
        'reporterUid': auth.uid,
      });

      final svc = CommunityReportService(firestore: fakeFs, auth: auth);
      await svc.initialize();
      await Future<void>.delayed(Duration.zero);

      expect(svc.reports.map((r) => r.id), containsAll(['poison', 'good']));
      expect(
        svc.reports.firstWhere((r) => r.id == 'poison').damageType,
        DamageType.unknown,
      );
    });

    test('an unreachable Firestore never breaks the caller', () async {
      // A service with no Firestore at all: every method has to answer
      // instead of throwing, because the UI must survive an offline device.
      final svc = CommunityReportService(auth: auth);
      await svc.initialize();
      await svc.submit(_report('r1'));
      expect(svc.myReports().length, 1);
      await svc.approve('r1');
      expect(svc.reports.first.status, CommunityReportStatus.approved);
    });
  });
}
