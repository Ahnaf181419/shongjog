import 'dart:io';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/crash_log.dart';
import 'package:shongjog/features/privacy/cloud_data.dart';
import 'package:shongjog/features/privacy/cloud_delete_screen.dart';
import 'package:shongjog/features/privacy/online_choice.dart';
import 'package:shongjog/features/privacy/online_choice_screen.dart';
import 'package:shongjog/features/privacy/privacy_screen.dart';
import 'package:shongjog/l10n/app_localizations_bn.dart';

import 'test_app.dart';

final l10n = AppLocalizationsBn();

class _Answers extends CloudData {
  _Answers(this.answers);
  final List<CloudDeletion> answers;

  @override
  String? get reference => 'uid-123';

  @override
  Future<CloudDeletion> deleteMine({bool accountAnyway = false}) async =>
      answers.removeAt(0);
}

void main() {
  Future<void> tapOn(WidgetTester tester, Finder f, {bool hold = false}) async {
    await tester.scrollUntilVisible(f, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(f);
    await tester.pump();
    hold ? await tester.longPress(f) : await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('both switches start off; saving that is a real no',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(localizedApp(
        const Scaffold(body: SingleChildScrollView(child: OnlineChoiceCard()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.trustAskTitle));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<SwitchListTile>(find.byType(SwitchListTile))
            .map((s) => s.value),
        [false, false]);

    // Going back is not an answer.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect((await OnlineChoice.read()).coordinators, isNull);
    expect(find.text(l10n.trustAskTitle), findsOneWidget);

    await tester.tap(find.text(l10n.trustAskTitle));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text(l10n.trustSave));
    final now = await OnlineChoice.read();
    expect((now.coordinators, now.ai), (false, false));
    expect(find.text(l10n.trustAskTitle), findsNothing, reason: 'answered');
  });

  testWidgets('turning the AI off also takes the family details back',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      OnlineChoice.aiKey: true,
      'pref_cloud_household': true,
    });
    await tester.pumpWidget(localizedApp(const OnlineChoiceScreen()));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text(l10n.trustAiTitle));
    await tapOn(tester, find.text(l10n.trustSave));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('pref_cloud_household'), isFalse);
    expect(prefs.getBool(OnlineChoice.aiKey), isFalse);
  });

  testWidgets('deleting: interrupted, then says what stayed and the number',
      (tester) async {
    await tester.pumpWidget(localizedApp(CloudDeleteScreen(
      data: _Answers([
        (deleted: 1, emptied: 0, refused: {}, interrupted: true),
        (
          deleted: 2,
          emptied: 1,
          refused: {CloudPart.statuses, CloudPart.account},
          interrupted: false,
        ),
      ]),
    )));
    expect(find.text(l10n.trustCloudDanger), findsOneWidget);
    await tapOn(tester, find.text(l10n.myDataUnderstood));
    await tapOn(tester, find.text(l10n.myDataHold), hold: true);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text(l10n.trustCloudInterrupted), findsOneWidget);

    await tapOn(tester, find.text(l10n.myDataHold), hold: true);
    expect(find.text(l10n.trustCloudCount('২')), findsOneWidget);
    expect(find.textContaining(l10n.trustCloudPartStatuses), findsOneWidget);
    expect(find.text(l10n.trustCloudAllGone), findsNothing);
    expect(find.text('uid-123'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.text(l10n.trustCloudAccountAnyway), 200,
        scrollable: find.byType(Scrollable).first);
  });

  testWidgets('error notes can be read, copied and deleted', (tester) async {
    final log = CrashLog()
      ..add(StateError('secret'),
          StackTrace.fromString('#0      A.b (package:shongjog/a.dart:1:1)'));
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(localizedApp(CrashLogScreen(log: log)));
    await tester.tap(find.text(l10n.trustCrashCopy));
    await tester.pump();
    expect(copied, contains('a.dart:1:1'));
    expect(copied, isNot(contains('secret')));
    await tester.tap(find.text(l10n.trustCrashDelete));
    await tester.pumpAndSettle();
    expect(find.text(l10n.trustCrashNone), findsOneWidget);
  });

  testWidgets('every page fits a small phone with double-size text',
      (tester) async {
    SharedPreferences.setMockInitialValues({OnlineChoice.aiKey: true});
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final page in [
      const PrivacyScreen(),
      const OnlineChoiceScreen(),
      const PrivacyPolicyScreen(),
      CloudDeleteScreen(data: _Answers([])),
      CrashLogScreen(log: CrashLog()),
    ]) {
      await tester.pumpWidget(localizedApp(KeyedSubtree(
          key: ValueKey(page.runtimeType), child: page)));
      await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 50))); // the policy is read from disk
      await tester.pumpAndSettle();
      if (page is PrivacyPolicyScreen) {
        expect(find.textContaining('সংযোগ অ্যাপের'), findsOneWidget);
      }
      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, -3000), 5000);
      await tester.pumpAndSettle();
    }
  });

  test('app and docs carry the same policy, in both languages', () {
    final source = File(policyAsset).readAsStringSync();
    expect(File('docs/privacy/privacy-policy.md').readAsStringSync(), source,
        reason: 'cp $policyAsset docs/privacy/privacy-policy.md');
    final bn = policyLines(source, 'bn'), en = policyLines(source, 'en');
    expect(bn.first, startsWith('# সংযোগ'));
    expect(en.first, '# Shongjog privacy policy');
    // Same shape line by line, so neither language says less.
    String shape(String l) => RegExp(r'^(#+|-)? ?').stringMatch(l)!;
    expect(bn.map(shape), en.map(shape));
    int blanks(List<String> l) => '[TO FILL'.allMatches(l.join()).length;
    expect(blanks(bn), blanks(en));
  });
}
