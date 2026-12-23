import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/features/onboarding/onboarding_screen.dart';
import 'package:shongjog/features/settings/settings_screen.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget wrapOnboarding({
    VoidCallback? onComplete,
    Map<String, WidgetBuilder>? routes,
  }) {
    return localizedApp(
      OnboardingScreen(onComplete: onComplete ?? () {}),
      routes: routes,
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  group('OnboardingScreen', () {
    testWidgets('renders welcome page on first show', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      expect(find.text('সংযোগে স্বাগতম'), findsOneWidget);
    });

    testWidgets('the speak button reads the page aloud, then guidance '
        'continues on the next page', (tester) async {
      // Capture what actually reaches the speech engine.
      final spoken = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter_tts'),
        (call) async {
          if (call.method == 'speak') {
            spoken.add('${call.arguments}');
          }
          return true;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          null,
        );
      });

      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      // Nothing is spoken before the user asks for it — no auto-playing
      // audio without consent.
      expect(spoken, isEmpty);

      await tester.tap(find.text('কথা বলুন'));
      await settle(tester);
      expect(spoken.length, 1);
      expect(spoken.first, contains('সংযোগে স্বাগতম'));

      // Having opted in, the next page reads itself aloud.
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      expect(spoken.length, 2);
      expect(spoken.last, isNot(contains('সংযোগে স্বাগতম')));
    });

    testWidgets('shows skip button on first page', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      expect(find.text('স্কিপ'), findsOneWidget);
    });

    testWidgets('shows forward arrow and three page dots on first page',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    });

    testWidgets('navigates to profile page on next', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);

      expect(find.text('আপনার নাম'), findsOneWidget);
    });

    testWidgets('navigates to permissions page on second next', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);

      expect(find.text('অনুমতি প্রয়োজন'), findsOneWidget);
      expect(find.text('মাইক্রোফোন'), findsOneWidget);
      expect(find.text('অবস্থান (GPS)'), findsOneWidget);
    });

    testWidgets('each permission has a visible Allow button on a small phone',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The real theme: its buttons are full-width unless told otherwise.
      await tester.pumpWidget(localizedApp(Theme(
        data: ShongjogTheme.light(),
        child: OnboardingScreen(onComplete: () {}),
      )));
      await settle(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
        await settle(tester);
      }
      final allow = find.text('অনুমতি দিন', skipOffstage: false);
      expect(allow, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        final r = tester.getRect(allow.at(i));
        expect(r.left >= 0 && r.right <= 360, isTrue, reason: '$r');
      }
    });

    testWidgets('navigates back from permissions page via back arrow',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      expect(find.text('অনুমতি প্রয়োজন'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await settle(tester);

      expect(find.text('আপনার নাম'), findsOneWidget);
    });

    testWidgets('navigates to model page on third next', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);

      expect(find.text('AI মডেল ডাউনলোড'), findsOneWidget);
    });

    testWidgets('last page shows settings and home buttons, no forward arrow',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);

      expect(find.text('সেটিংস'), findsOneWidget);
      expect(find.text('হোমে যান'), findsOneWidget);
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget);
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    });

    testWidgets('home button completes onboarding', (tester) async {
      var completed = false;
      await tester.pumpWidget(wrapOnboarding(onComplete: () => completed = true));
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.text('হোমে যান'));
      await settle(tester);

      expect(completed, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('pref_has_onboarded'), isTrue);
    });

    testWidgets('settings button completes onboarding and pushes /settings',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding(
        routes: {'/settings': (_) => const SettingsScreen()},
      ));
      await settle(tester);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);

      await tester.tap(find.text('সেটিংস'));
      await settle(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('pref_has_onboarded'), isTrue);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('skip button completes onboarding', (tester) async {
      var completed = false;
      await tester.pumpWidget(wrapOnboarding(onComplete: () => completed = true));
      await settle(tester);

      await tester.tap(find.text('স্কিপ'));
      await settle(tester);

      expect(completed, isTrue);
    });
  });
}
