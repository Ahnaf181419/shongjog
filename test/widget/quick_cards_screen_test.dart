import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/router.dart';
import 'package:shongjog/features/quick_cards/cards_data.dart';
import 'package:shongjog/features/quick_cards/cards_loader.dart';
import 'package:shongjog/features/quick_cards/quick_card_detail_screen.dart';
import 'package:shongjog/features/quick_cards/quick_cards_screen.dart';
import 'package:shongjog/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final cards = await loadQuickCards('bn');
    debugSetCardsForTest(cards);
  });

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('bn'),
      home: QuickCardsScreen(onRequestAiChat: (_) {}),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('renders all quick cards', (tester) async {
    await boot(tester);
    expect(find.byType(ExpansionTile), findsWidgets);
    expect(find.text('ORS তৈরি'), findsOneWidget);
    expect(find.text('পানি শুদ্ধ করা'), findsOneWidget);
    expect(find.text('সাপের কামড়'), findsOneWidget);
  });

  testWidgets('expanding a card shows steps', (tester) async {
    await boot(tester);
    await tester.tap(find.text('ORS তৈরি'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('পানি'), findsWidgets);
  });

  testWidgets('has app bar with bangla title', (tester) async {
    await boot(tester);
    expect(find.text('জরুরি সহায়তা কার্ড'), findsOneWidget);
  });

  testWidgets('AI pill button appears in expanded card and triggers callback with title + first step',
      (tester) async {
    String? capturedPrompt;

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('bn'),
      home: QuickCardsScreen(
        onRequestAiChat: (prompt) => capturedPrompt = prompt,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('সাপের কামড়'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('এআই-তে জিজ্ঞাসা করুন'), findsOneWidget);

    final chip = find.byType(ActionChip).first;
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(chip, warnIfMissed: false);
    await tester.pump();

    expect(capturedPrompt, isNotNull);
    expect(capturedPrompt!.startsWith('সাপের কামড়। '), isTrue,
        reason: 'prompt should be "<title>। <first step>"');
    expect(capturedPrompt!.contains('কাটবেন না'), isTrue,
        reason: 'prompt should include the snakebite card first step');
  });

  testWidgets('the picture of the card moves to its own page and back',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final first = (await loadQuickCards('bn')).first;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('bn'),
      home: Material(child: CardPicture(first)),
      onGenerateRoute: (_) => AppPageRoute<void>(
          builder: (_) => QuickCardDetailScreen(cardId: first.id)),
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final start = tester.getTopLeft(find.byIcon(first.icon));
    unawaited(navigator.pushNamed('card'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // In flight there is one picture, between its two places.
    expect(find.byIcon(first.icon), findsOneWidget);
    expect(tester.getTopLeft(find.byIcon(first.icon)), isNot(start));
    await tester.pumpAndSettle();
    expect(find.byIcon(first.icon), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byIcon(first.icon)), start);
  });
}
