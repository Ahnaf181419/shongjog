import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/answer_report_service.dart';
import 'package:shongjog/core/firebase_auth_service.dart';
import 'package:shongjog/features/chat/chat_repository.dart';
import 'package:shongjog/features/chat/message_bubble.dart';
import 'package:shongjog/features/chat/report_answer.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import 'package:shongjog/l10n/app_localizations_bn.dart';

import '../fake_admin_auth.dart';

void main() {
  final l10n = AppLocalizationsBn();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(
        theme: ShongjogTheme.light(),
        locale: const Locale('bn'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ));

  testWidgets('only a text that AI wrote can be reported', (tester) async {
    for (final path in GenerationPath.values) {
      await show(
          tester, MessageBubble(text: 'উত্তর', isUser: false, path: path));
      expect(
          find.text(l10n.reportAnswer),
          path == GenerationPath.cloud || path == GenerationPath.device
              ? findsOneWidget
              : findsNothing,
          reason: '$path');
    }
  });

  testWidgets('sends the question, the answer and the reason', (tester) async {
    final cloud = FakeFirebaseFirestore();
    await show(
        tester,
        ReportAnswerButton('the answer',
            question: 'the question',
            service: AnswerReportService(
                firestore: cloud,
                auth: FirebaseAuthService(auth: FakeAdminAuth(hasClaim: false)))));
    await tester.tap(find.text(l10n.reportAnswer));
    await tester.pumpAndSettle();
    // Said before anything is sent.
    expect(find.text(l10n.reportAnswerNote), findsOneWidget);
    await tester.tap(find.text(l10n.consoleReasonDangerous));
    await tester.pumpAndSettle();
    expect(find.text(l10n.reportAnswerDone), findsOneWidget);
    final QuerySnapshot<Map<String, dynamic>> sent =
        await cloud.collection(AnswerReportService.collection).get();
    final report = sent.docs.single.data();
    expect(
        (report['question'], report['answer'], report['reason']),
        ('the question', 'the answer', 'dangerous'));
  });

  testWidgets('says so when it did not work', (tester) async {
    // No Firebase app here.
    await show(tester, const ReportAnswerButton('the answer'));
    await tester.tap(find.text(l10n.reportAnswer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.consoleReasonWrong));
    await tester.pumpAndSettle();
    expect(find.text(l10n.reportAnswerFailed), findsOneWidget);
    expect(find.text(l10n.reportAnswer), findsOneWidget);
  });
}
