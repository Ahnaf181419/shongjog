import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/community_report_service.dart';
import 'package:shongjog/core/firebase_auth_service.dart';
import 'package:shongjog/features/community/community_report_screen.dart';
import 'package:shongjog/features/community/community_report_strings_loader.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CommunityReportService service;

  setUp(() async {
    final fakeFs = FakeFirebaseFirestore();
    final auth = FirebaseAuthService(
      auth: MockFirebaseAuth(signedIn: true),
      firestore: fakeFs,
    );
    service = CommunityReportService(firestore: fakeFs, auth: auth);
    // Prime the asset-backed strings so the form renders its labels on the
    // first frame instead of a frame later.
    await ensureCommunityReportStrings('bn');
  });

  /// The form is taller than a phone viewport, and the submit button sits at
  /// the bottom of it — a short surface would never build it.
  void useTallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('the form renders the damage types, the flags and submit', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      localizedApp(CommunityReportScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('ক্ষতির রিপোর্ট'), findsOneWidget);
    // The damage scanner's vocabulary, offered as choices.
    expect(find.text('বন্যা'), findsOneWidget);
    expect(find.text('আগুন'), findsOneWidget);
    // Needs-help and injured count.
    expect(find.text('সাহায্য দরকার'), findsOneWidget);
    expect(find.text('আহত'), findsOneWidget);
    expect(find.text('রিপোর্ট পাঠান'), findsOneWidget);
  });

  testWidgets('validation blocks an empty submit', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      localizedApp(CommunityReportScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('রিপোর্ট পাঠান'));
    await tester.pumpAndSettle();

    // The form says what is missing, and nothing was filed.
    expect(find.text('এলাকার নাম লিখুন'), findsOneWidget);
    expect(find.text('একটি বিবরণ লিখুন'), findsOneWidget);
    expect(
      find.text('রিপোর্ট পাঠানো হয়েছে — যাচাইয়ের জন্য অপেক্ষা করুন'),
      findsNothing,
    );
    expect(service.myReports(), isEmpty);
  });

  testWidgets('a filled report is filed and the sent feedback shows', (
    tester,
  ) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      localizedApp(CommunityReportScreen(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('বন্যা'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'এলাকার নাম'),
      'মিরপুর ১০',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'বিবরণ'),
      'বাড়ির নিচে পানি ঢুকেছে',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('রিপোর্ট পাঠান'));
    await tester.pumpAndSettle();

    expect(
      find.text('রিপোর্ট পাঠানো হয়েছে — যাচাইয়ের জন্য অপেক্ষা করুন'),
      findsOneWidget,
    );
    final filed = service.myReports();
    expect(filed.length, 1);
    expect(filed.first.locationLabel, 'মিরপুর ১০');
    expect(filed.first.description, 'বাড়ির নিচে পানি ঢুকেছে');
  });
}
