import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/local_notification_service.dart';
import 'package:shongjog/features/warnings/warning_check.dart';
import 'package:shongjog/features/warnings/warning_settings_screen.dart';

import 'test_app.dart';

void main() {
  tearDown(() => localNotificationService.debugSinkOverride = null);

  Future<void> open(WidgetTester tester, {bool allowed = true}) async {
    mockSmsPermission(granted: allowed); // Answers for every permission.
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localizedApp(const WarningSettingsScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('says when nothing has worked yet and offers the fix',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester, allowed: false);
    expect(find.textContaining('এখনো একবারও'), findsOneWidget);
    expect(find.text('নোটিফিকেশন চালু করুন'), findsOneWidget);
    expect(find.textContaining('নিশ্চয়তা নেই'), findsOneWidget);
    expect(find.textContaining('১. '), findsNWidgets(PhoneBrand.values.length));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the last check, keeps the voice switch, sends a test',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      lastAnswerKey: DateTime.now()
          .subtract(const Duration(minutes: 5))
          .millisecondsSinceEpoch,
    });
    final titles = <String>[];
    localNotificationService.debugSinkOverride =
        (_, title, _) async => titles.add(title);
    await open(tester);
    expect(find.textContaining('৫'), findsWidgets);
    expect(find.text('নোটিফিকেশন চালু করুন'), findsNothing);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(speakDangerKey), isFalse);

    await tester.tap(find.text('পরীক্ষার বার্তা পাঠান'));
    await tester.tap(find.text('জোরে বাজা বার্তা শুনুন'));
    await tester.pumpAndSettle();
    expect(titles, hasLength(2));
    expect(titles, everyElement(contains('আসল সতর্কবার্তা নয়')));
  });

  testWidgets('fits large text on a small phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockSmsPermission(granted: false);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localizedApp(MediaQuery(
      data: const MediaQueryData(
          size: Size(320, 640), textScaler: TextScaler.linear(2)),
      child: const WarningSettingsScreen(),
    )));
    await tester.pumpAndSettle();
    await tester.fling(
        find.byType(Scrollable).first, const Offset(0, -6000), 5000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('each maker gets its own steps', () {
    expect(PhoneBrand.of('Xiaomi POCO'), PhoneBrand.xiaomi);
    expect(PhoneBrand.of('realme realme'), PhoneBrand.oppo);
    expect(PhoneBrand.of('vivo'), PhoneBrand.vivo);
    expect(PhoneBrand.of('samsung'), PhoneBrand.samsung);
    expect(PhoneBrand.of('SYMPHONY'), PhoneBrand.other);
  });
}
