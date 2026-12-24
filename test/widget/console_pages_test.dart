import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/admin_broadcast_service.dart';
import 'package:shongjog/core/answer_report_service.dart';
import 'package:shongjog/core/audit_log.dart';
import 'package:shongjog/features/admin/admin_pages.dart';
import 'package:shongjog/features/admin/console_pages.dart';
import 'package:shongjog/features/admin/csv_export.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import 'package:shongjog/l10n/app_localizations_en.dart';

class _Broadcasts extends AdminBroadcastService {
  List<String>? sentTo;

  @override
  Future<BroadcastResult> addMessage(String text,
      {List<String> areas = const [], int phones = 0}) async {
    sentTo = areas;
    return BroadcastResult.sent;
  }
}

void main() {
  final l10n = AppLocalizationsEn();

  Future<void> show(WidgetTester tester, Widget page,
      {Size size = const Size(400, 1600),
      double scale = 1,
      String language = 'en'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Real file reads do not finish in a test's fake time.
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        theme: ShongjogTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: page,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a broadcast to chosen districts says so before it goes',
      (tester) async {
    final service = _Broadcasts();
    await show(tester, AdminBroadcastPage(service: service));
    await tester.enterText(find.byType(TextField), 'Flood');
    await tester.tap(find.text(l10n.consoleAreasPick));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    // Nothing chosen must not mean "everyone" by accident.
    expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, l10n.save))
            .onPressed,
        isNull);
    await tester.tap(find.byType(Checkbox).at(3)); // all of Khulna division
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect(find.textContaining('Satkhira'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, l10n.adminBroadcastSend));
    await tester.pumpAndSettle();
    expect(find.text(l10n.consoleAreasSendTitle), findsOneWidget);
    expect(find.text(l10n.adminBroadcastConfirmTitle), findsNothing);
    await tester.tap(find.text(l10n.adminBroadcastConfirmAction));
    await tester.pumpAndSettle();
    expect(service.sentTo, hasLength(10));
    expect(service.sentTo, contains('Khulna'));
  });

  testWidgets('the log says who did what', (tester) async {
    final cloud = FakeFirebaseFirestore();
    await cloud.doc('audit_log/1').set({
      'actor': 'a@example.org', 'action': 'export', 'target': 'safety-reports',
      'detail': '12', 'at': Timestamp.now(), //
    });
    await cloud.doc('audit_log/2').set({'action': 'new', 'at': Timestamp.now()});
    await show(tester, AdminAuditPage(log: AuditLog(firestore: cloud)));
    expect(find.text(l10n.consoleDidExport), findsOneWidget);
    expect(find.textContaining('a@example.org'), findsOneWidget);
    expect(find.text(l10n.consoleLogUnknown), findsOneWidget);
  });

  // An overflow fails the test by itself.
  for (final language in ['en', 'bn']) {
    testWidgets('long entries fit a small phone at large text ($language)',
        (tester) async {
      final long = 'দীর্ঘ লেখা ' * 60;
      final cloud = FakeFirebaseFirestore();
      await cloud.doc('audit_log/1').set({
        'actor': 'a.very.long.coordinator.address@example.org',
        'action': 'broadcast', 'target': '1767225600000000', 'detail': long,
        'at': Timestamp.now(), //
      });
      await cloud.doc('answer_reports/1').set({
        'ownerUid': 'u', 'question': long, 'answer': long,
        'reason': 'dangerous', 'createdAt': Timestamp.now(), //
      });
      for (final (page, content) in [
        (AdminAuditPage(log: AuditLog(firestore: cloud)),
            find.textContaining('দীর্ঘ লেখা')),
        (AdminAnswerReportsPage(service: AnswerReportService(firestore: cloud)),
            find.textContaining('দীর্ঘ লেখা')),
        (const AreaPickerPage([]), find.byType(ExpansionTile)),
      ]) {
        await show(tester, page,
            size: const Size(360, 640), scale: 1.5, language: language);
        expect(content, findsWidgets);
      }
      await tester.tap(find.byType(ExpansionTile).first);
      await tester.pumpAndSettle();
      expect(find.byType(CheckboxListTile), findsWidgets);
    });
  }

  testWidgets('no server is not an empty log', (tester) async {
    await show(tester, const AdminAuditPage());
    expect(find.text(l10n.consoleLoadFailed), findsOneWidget);
  });

  testWidgets('a reported AI answer can be marked reviewed', (tester) async {
    final cloud = FakeFirebaseFirestore();
    await cloud.doc('answer_reports/1').set({
      'ownerUid': 'u', 'question': 'Q', 'answer': 'A', 'reason': 'dangerous',
      'createdAt': Timestamp.now(), //
    });
    await show(tester,
        AdminAnswerReportsPage(service: AnswerReportService(firestore: cloud)));
    expect(find.text(l10n.consoleReasonDangerous), findsOneWidget);
    expect(find.text(l10n.consoleAnswerText('A')), findsOneWidget);
    await tester.tap(find.text(l10n.consoleAnswerReviewed));
    await tester.pumpAndSettle();
    expect(find.text(l10n.consoleAnswerReviewed), findsNothing);
  });

  testWidgets('an export warns first, and is not made without a log entry',
      (tester) async {
    await show(
        tester,
        Scaffold(
            body: ExportButton(
                name: 'x', rows: () => [['a'], ['b']])));
    await tester.tap(find.byTooltip(l10n.consoleExport));
    await tester.pumpAndSettle();
    expect(find.text(l10n.consoleExportBody('1')), findsOneWidget);
    await tester.tap(find.text(l10n.consoleExportSave));
    await tester.pumpAndSettle();
    expect(find.text(l10n.consoleExportRefused), findsOneWidget);
  });
}
