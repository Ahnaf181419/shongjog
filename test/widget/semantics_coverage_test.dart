import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/emergency/sos_composer_screen.dart';
import 'package:shongjog/features/home/home_screen.dart';
import 'package:shongjog/features/quick_cards/cards_data.dart';
import 'package:shongjog/features/quick_cards/quick_cards_screen.dart';
import 'package:shongjog/features/safe_beacon/safety_status_screen.dart';
import 'package:shongjog/features/shelter/nearest_shelter.dart';
import 'package:shongjog/features/shelter/shelter_map_screen.dart';
import 'package:shongjog/features/shelter/shelter_model.dart';
import 'package:shongjog/features/shelter/widgets/shelter_list_view.dart';
import 'package:shongjog/features/shelter/widgets/shelter_marker.dart';
import 'package:shongjog/features/triage/triage_wizard_screen.dart';
import 'package:shongjog/features/help/help_screen.dart';

import 'test_app.dart';

/// Screen-reader semantics coverage for the core user-facing screens.
///
/// Advisor plan 006 — the product claims low-literacy AND
/// visually-impaired users, so every action must be *named* and must
/// say where it goes. These tests pin that contract:
///
///  - an action exposes exactly ONE semantics node (no "button" with no
///    name, no label read twice),
///  - the node carries a tap action (TalkBack can activate it),
///  - the name says WHAT the action is and WHERE it leads.
///
/// The screens that carry the most weight in an emergency (crisis
/// targets, triage answers, shelter markers) are covered first.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ════════════════════════════════════════════════════════════════
  //  Home — crisis mode + the emergency tiles
  // ════════════════════════════════════════════════════════════════
  group('Home semantics', () {
    setUp(() {
      // Mocked prefs so the cockpit's auto-read gate resolves
      // deterministically instead of hitting a missing plugin channel.
      SharedPreferences.setMockInitialValues({});
      connectivityProvider.debugSetOnline(false);
    });
    tearDown(() {
      threatStateService.reset();
      connectivityProvider.debugSetOnline(false);
    });

    testWidgets('crisis mode: the three giant targets announce what they '
        'do and where they go', (tester) async {
      await tester.pumpWidget(localizedApp(const HomeScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      // Force crisis through the real evaluator (the same path the feed
      // adapters take) — not a test-only back door.
      threatStateService.update(
        broadcast: const BroadcastSignal(isCrisis: true),
      );
      await tester.pump();
      // Pump past the AnimatedSwitcher fade (durBase 250ms) so the
      // dashboard is gone.
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // 1. Help → the emergency-contacts screen.
      final help = find.bySemanticsLabel(
        'সাহায্য চাই — জরুরি পরিচিতি: জাতীয় নম্বর ও নিজের পরিচিতি',
      );
      expect(help, findsOneWidget);
      expect(tester.getSemantics(help).getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      // 2. I'm safe → the safe-beacon screen.
      expect(
        find.bySemanticsLabel('আমি ঠিক আছি — আমার অবস্থা: নিরাপদ বা বিপদে'),
        findsOneWidget,
      );

      // 3. Shelter → the shelter tab.
      final shelter = find.bySemanticsLabel('আশ্রয় — আশ্রয় ও মানচিত্র');
      expect(shelter, findsOneWidget);
      expect(
        tester.getSemantics(shelter)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );

      // The visible word must NOT be announced a second time on its own
      // (TalkBack would read "সাহায্য চাই" twice).
      expect(find.bySemanticsLabel('সাহায্য চাই'), findsNothing);
    });

    testWidgets('peace mode: the big actions, the 999 pill and the '
        'status strip are named', (tester) async {
      await tester.pumpWidget(localizedApp(const HomeScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      // The status strip is one merged node — the app's state in one
      // announcement.
      expect(
        find.bySemanticsLabel('অফলাইনে চলে'),
        findsOneWidget,
      );

      // The AppBar 999 pill says where it leads.
      expect(
        find.bySemanticsLabel(
          'জরুরি কল — জরুরি পরিচিতি: জাতীয় নম্বর ও নিজের পরিচিতি',
        ),
        findsOneWidget,
      );

      // The three big actions say what they do.
      for (final label in [
        '৯৯৯ কল',
        'আমি ঠিক আছি — জরুরি সময়ে এক চাপে সবাইকে খবর দিন',
        'কী করব? — কয়েকটি প্রশ্নের উত্তর দিন, ধাপে ধাপে দেখুন কী করবেন',
      ]) {
        final node = find.bySemanticsLabel(label);
        expect(node, findsOneWidget, reason: label);
        expect(
          tester
              .getSemantics(node)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
      }
    });

    testWidgets('Help: every row names itself and what it is for',
        (tester) async {
      await tester.pumpWidget(
          localizedApp(HelpScreen(onRequestAiChat: (_) {})));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('কী হয়েছে? — কয়েকটি প্রশ্নের উত্তর দিন, '
            'ধাপে ধাপে দেখুন কী করবেন'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'জরুরি নম্বর — অফলাইন ডিরেক্টরি — জাতীয় ও বিভাগীয় হটলাইন',
        ),
        findsOneWidget,
      );
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  Triage — the yes/no answers and the terminal CTAs
  // ════════════════════════════════════════════════════════════════
  group('Triage semantics', () {
    testWidgets('the yes/no buttons name the question they answer',
        (tester) async {
      await tester.pumpWidget(localizedApp(const TriageWizardScreen()));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('হ্যাঁ — ব্যক্তি কি সচেতন?'), findsOneWidget);
      expect(find.bySemanticsLabel('না — ব্যক্তি কি সচেতন?'), findsOneWidget);

      // The question must not also be announced as its own node — the
      // same sentence twice is noise for a frightened user.
      expect(find.bySemanticsLabel('ব্যক্তি কি সচেতন?'), findsNothing);
    });

    testWidgets('the terminal CTAs say where they lead', (tester) async {
      await tester.pumpWidget(localizedApp(const TriageWizardScreen()));
      await tester.pumpAndSettle();
      // Unconscious + not breathing → the CPR terminal route.
      await tester.tap(find.text('না'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('না'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('কার্ড দেখুন — জরুরি সহায়তা কার্ড'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('৯৯৯ কে জানান — SOS রিপোর্ট'),
        findsOneWidget,
      );
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  Shelter — list rows + map markers
  // ════════════════════════════════════════════════════════════════
  group('Shelter semantics', () {
    const shelters = [
      Shelter(
        name: 'Khulna Shelter A',
        nameBn: 'খুলনা শেল্টার এ',
        lat: 22.85,
        lon: 89.55,
        capacity: 1200,
        source: 'MoDMR',
      ),
    ];

    testWidgets('the list rows announce the shelter name and its distance',
        (tester) async {
      final ranked = nearestShelters(
        lat: 22.60,
        lon: 89.40,
        all: shelters,
        k: shelters.length,
      );
      await tester.pumpWidget(
        localizedApp(ShelterListView(shelters: ranked, onTap: (_) {})),
      );
      await tester.pumpAndSettle();

      final row = find.bySemanticsLabel(RegExp('খুলনা শেল্টার এ'));
      expect(row, findsOneWidget);
      // Name AND distance in the same announcement.
      expect(tester.getSemantics(row).label, contains('কিমি'));
    });

    testWidgets('a map marker announces the shelter name and its distance',
        (tester) async {
      final marker = buildShelterMarker(
        shelters.first,
        false,
        () {},
        semanticsLabel: 'খুলনা শেল্টার এ — দূরত্ব ১২.৩ কিমি',
      );
      await tester.pumpWidget(
        localizedApp(
          Center(child: SizedBox(width: 44, height: 44, child: marker.child)),
        ),
      );
      await tester.pumpAndSettle();

      final node =
          find.bySemanticsLabel('খুলনা শেল্টার এ — দূরত্ব ১২.৩ কিমি');
      expect(node, findsOneWidget);
      expect(
        tester.getSemantics(node).getSemanticsData().hasAction(
          SemanticsAction.tap,
        ),
        isTrue,
      );
    });

    testWidgets('the map screen names its view toggle and the search '
        'button', (tester) async {
      await tester.pumpWidget(localizedApp(const ShelterMapScreen()));
      await tester.pump();

      // The map/list toggle — both views are named, so a screen-reader
      // user knows what the switch does.
      expect(find.bySemanticsLabel('মানচিত্র'), findsOneWidget);
      expect(find.bySemanticsLabel('তালিকা'), findsOneWidget);

      // The icon-only search button is named too (a tooltip is not a
      // name on Android).
      expect(find.bySemanticsLabel('মানচিত্রে খুঁজুন'), findsOneWidget);

      // Tear the screen down so its GPS/pulse work does not outlive the
      // test.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  Quick cards — each card row names what the card covers
  // ════════════════════════════════════════════════════════════════
  group('Quick cards semantics', () {
    setUpAll(() async {
      final cards = await loadQuickCards('bn');
      debugSetCardsForTest(cards);
    });

    testWidgets('a collapsed card announces its title and what it covers',
        (tester) async {
      await tester.pumpWidget(
        localizedApp(QuickCardsScreen(onRequestAiChat: (_) {})),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('ORS তৈরি — ১ লিটার পরিষ্কার পানি নিন'),
        findsOneWidget,
      );
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  Safe beacon — the two big buttons
  // ════════════════════════════════════════════════════════════════
  group('Safe beacon semantics', () {
    testWidgets('the safe and danger buttons say what they do', (tester) async {
      await tester.pumpWidget(localizedApp(const SafetyStatusScreen()));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('আমি বিপদে আছি — আপনার অবস্থা নির্বাচন করুন'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'আমি নিরাপদ — আপনার অবস্থা পরিবার ও জরুরি পরিচিতিদের SMS-এ জানান। '
          'জরুরি সেবার জন্য ৯৯৯ নম্বরে কল করুন।',
        ),
        findsOneWidget,
      );
    });
  });

  // ════════════════════════════════════════════════════════════════
  //  SOS composer — the send button
  // ════════════════════════════════════════════════════════════════
  group('SOS composer semantics', () {
    testWidgets('the send button names what it sends', (tester) async {
      mockNoLocation();
      await tester.pumpWidget(localizedApp(const SosComposerScreen()));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('SOS পাঠান — SOS রিপোর্ট'),
        findsOneWidget,
      );
    });
  });
}
