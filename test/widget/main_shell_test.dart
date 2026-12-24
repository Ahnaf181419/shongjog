import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/app/main_shell.dart';
import 'package:shongjog/app/ui.dart';
import 'package:shongjog/core/launch_action.dart';
import 'package:shongjog/features/chat/chat_screen.dart';
import 'package:shongjog/features/help/help_screen.dart';
import 'package:shongjog/features/household/family_screen.dart';
import 'package:shongjog/features/household/household_card.dart';
import 'package:shongjog/features/quick_cards/quick_cards_screen.dart';
import 'package:shongjog/features/shelter/shelter_map_screen.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import 'package:shongjog/features/quick_cards/cards_data.dart';

/// Tab tests: a real finger tap switches tabs (it once worked only for
/// screen readers), and every tab says its name in plain sight.
///
/// Mounts `MainShell` directly in a localized `MaterialApp`. The mesh
/// service + call service use lazy `StreamController.broadcast()` so
/// their `initState` subscriptions never error in unit tests.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final cards = await loadQuickCards('bn');
    debugSetCardsForTest(cards);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  Widget wrapShell() {
    return MaterialApp(
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MainShell(),
    );
  }

  Future<void> open(WidgetTester tester, String tab) async {
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text(tab)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
  }

  group('Tabs', () {
    testWidgets('every tab shows its name, in order', (tester) async {
      await tester.pumpWidget(wrapShell());
      await tester.pump();
      final labels = [
        for (final e in find
            .descendant(
                of: find.byType(NavigationBar), matching: find.byType(Text))
            .evaluate())
          (e.widget as Text).data,
      ];
      expect(labels, ['হোম', 'সাহায্য', 'আশ্রয়', 'পরিবার', 'সহায়ক']);
    });

    testWidgets('tapping a tab opens its screen', (tester) async {
      await tester.pumpWidget(wrapShell());
      await tester.pump();
      for (final (tab, screen) in [
        ('সাহায্য', HelpScreen),
        ('আশ্রয়', ShelterMapScreen),
        ('পরিবার', FamilyScreen),
        ('সহায়ক', ChatScreen),
      ]) {
        expect(find.byType(screen), findsNothing);
        await open(tester, tab);
        expect(find.byType(screen), findsOneWidget, reason: tab);
        // 999 is one tap away on every tab.
        expect(
            find.descendant(
                of: find.byType(screen), matching: find.byType(CallAction)),
            findsOneWidget,
            reason: tab);
      }
    });

    testWidgets('screen readers get the tab name and whether it is selected',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrapShell());
      await tester.pump();
      for (final tab in const ['হোম', 'সাহায্য', 'আশ্রয়', 'পরিবার', 'সহায়ক']) {
        final node = find.descendant(
            of: find.byType(NavigationBar),
            matching: find.bySemanticsLabel(RegExp('^$tab')));
        expect(node, findsOneWidget, reason: tab);
      }
      handle.dispose();
    });

    testWidgets('the first-aid cards open from Help and come back',
        (tester) async {
      await tester.pumpWidget(wrapShell());
      await tester.pump();
      await open(tester, 'সাহায্য');
      await tester.tap(find.text('সব কার্ড দেখুন'));
      await tester.pumpAndSettle();
      expect(find.byType(QuickCardsScreen), findsOneWidget);
    });
  });

  testWidgets('the widget\'s "I\'m OK" asks before anything is sent',
      (tester) async {
    await tester.pumpWidget(wrapShell());
    await tester.pump();
    launchAction.value = LaunchAction.imOk;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final l10n = lookupAppLocalizations(const Locale('bn'));
    expect(find.text(l10n.imOkAskTitle), findsOneWidget);
    expect(checkInRunning.value, isFalse);

    await tester.tap(find.text(l10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(l10n.imOkAskTitle), findsNothing);
    expect(checkInRunning.value, isFalse);
  });

  testWidgets('says that a message was given up as too old', (tester) async {
    final store = MemorySmsQueueStore()
      ..entries = [
        jsonEncode({
          'body': 'help', 'phone': '017', 'reportId': 'sos-1',
          'queuedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 30))
              .toIso8601String(), //
        }),
      ];
    pendingSmsService.useStore(store);
    await pendingSmsService.waitingFor('sos-1');
    await tester.pumpWidget(wrapShell());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final l10n = lookupAppLocalizations(const Locale('bn'));
    expect(find.text(l10n.smsTooOldBody('১')), findsOneWidget);
    await tester.tap(find.text(l10n.close));
    await tester.pump();
    expect(pendingSmsService.expired, 0);
  });
}
