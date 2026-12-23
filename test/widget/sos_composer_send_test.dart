import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/emergency/hold_to_send.dart';
import 'package:shongjog/features/emergency/sos_composer_screen.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    pendingSmsService.useStore(MemorySmsQueueStore());
    mockSmsPermission();
    mockNoLocation();
  });
  // Audit F2 (2026-09-08): the composer's big red "৯৯৯ কল" button was
  // `Navigator.pop(_smsPreview)` — nothing was sent anywhere, and the only
  // caller (triage) dropped the popped value. These tests pin the contract:
  // tapping send MUST attempt an SMS to 999 via the SmsChannel method
  // channel, and MUST tell the user when it fails.
  testWidgets(
      'send button sends the composed report as SMS to 999 (audit F2)',
      (tester) async {
    final sent = <Map<String, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.hackathon.shongjog/sms'),
      (call) async {
        if (call.method == 'sendSms') {
          sent.add(Map<String, dynamic>.from(call.arguments as Map));
          return true;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.hackathon.shongjog/sms'),
        null,
      );
    });

    await tester.pumpWidget(localizedApp(const SosComposerScreen()));
    await tester.enterText(find.byType(TextField).first, 'দুর্ঘটনা: ঢাকায় সড়ক দুর্ঘটনা');
    await tester.pump();
    await tester.enterText(
      find.byType(TextField).at(1), // location field
      'ঢাকা, বাংলাদেশ',
    );
    await tester.pump();

    final sendButton = find.text('SOS পাঠান');
    expect(sendButton, findsOneWidget);
    // A brush sends nothing.
    await tester.tap(sendButton, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await _hold(tester, sendButton);

    expect(sent, hasLength(1));
    expect(sent.first['to'], '999');
    expect(sent.first['body'] as String, isNotEmpty);
    // Confirm the attempt carries the structured location forward.
    expect(sent.first['body'] as String, contains('ঢাকা, বাংলাদেশ'));
    // And the free-text description, which is all a triage hand-off has.
    expect(sent.first['body'] as String, contains('সড়ক দুর্ঘটনা'));
  });

  testWidgets(
      'send button surfaces a failure message when the SMS channel fails',
      (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.hackathon.shongjog/sms'),
      (call) async => false, // platform reports failure
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.hackathon.shongjog/sms'),
        null,
      );
    });

    await tester.pumpWidget(localizedApp(const SosComposerScreen()));
    await tester.enterText(find.byType(TextField).first, 'অগ্নিকাণ্ড');
    await tester.pump();

    await _hold(tester, find.text('SOS পাঠান'));

    // The user must be told the report did NOT go out.
    expect(find.text('SOS পাঠানো যায়নি — এখনই ৯৯৯ কল করুন।'), findsOneWidget);
  });
}

Future<void> _hold(WidgetTester tester, Finder button) async {
  final finger = await tester.startGesture(tester.getCenter(button));
  await tester.pump();
  await tester.pump(HoldToSend.hold + const Duration(milliseconds: 50));
  await finger.up();
  await tester.pumpAndSettle();
}
