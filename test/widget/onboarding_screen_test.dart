import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/local_notification_service.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/onboarding/onboarding_screen.dart';
import 'package:shongjog/features/places/places_store.dart';
import 'package:shongjog/features/settings/settings_screen.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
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
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> next(WidgetTester tester, [int pages = 1]) async {
    for (var i = 0; i < pages; i++) {
      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await settle(tester);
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
      await next(tester);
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

    testWidgets('place first, then the person to tell and my own name',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await next(tester);
      expect(find.text('কোন জায়গার সতর্কতা চান?'), findsOneWidget);
      await next(tester);

      expect(find.text('বিপদে কাকে খবর দেব?'), findsOneWidget);
      expect(find.textContaining('আপনার নাম'), findsOneWidget);
    });

    testWidgets('permissions come after the person, each with its reason', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await next(tester, 3);

      expect(find.text('কোন অনুমতি কেন লাগে'), findsOneWidget);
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
      await next(tester, 3);
      final allow = find.text('অনুমতি দিন', skipOffstage: false);
      expect(allow, findsNWidgets(4));
      for (var i = 0; i < 4; i++) {
        final r = tester.getRect(allow.at(i));
        expect(r.left >= 0 && r.right <= 360, isTrue, reason: '$r');
      }
    });

    testWidgets('navigates back from permissions page via back arrow',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await next(tester, 3);
      expect(find.text('কোন অনুমতি কেন লাগে'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await settle(tester);

      expect(find.textContaining('আপনার নাম'), findsOneWidget);
    });

    testWidgets('the last page still mentions the optional AI model', (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await next(tester, 4);

      expect(find.text('AI মডেল ডাউনলোড'), findsOneWidget);
    });

    testWidgets('last page shows settings and home buttons, no forward arrow',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);

      await next(tester, 4);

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

      await next(tester, 4);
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

      await next(tester, 4);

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

    testWidgets('the chosen district becomes my place', (tester) async {
      tester.view.physicalSize = const Size(400, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrapOnboarding());
      await tester.runAsync(() => PlacesStore.placeForDistrict('__district_0_0'));
      await settle(tester);
      await next(tester);
      await tester.tap(find.byType(ExpansionTile).first);
      await settle(tester);
      await tester.tap(find.byType(ListTile).at(1));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(tester);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final place = (await PlacesStore.load()).single;
      expect(place.district, isNotEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_district'), place.id);
    });

    testWidgets('one person is saved once, Bangla digits and all',
        (tester) async {
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      await next(tester, 2);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'মা');
      await tester.enterText(fields.at(1), '১২৩');
      await next(tester);
      // Not a phone number: stay, and say so.
      expect(find.text('ফোন নম্বরটি ঠিক করে দিন'), findsOneWidget);
      expect((await HouseholdStore.load()).members, isEmpty);

      await tester.enterText(fields.at(1), '০১৭১১-১১১১১১');
      await tester.enterText(fields.at(2), 'রহিম');
      await next(tester);
      expect(find.text('কোন অনুমতি কেন লাগে'), findsOneWidget);

      // Back, a correction, and on: still one person.
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await settle(tester);
      await tester.enterText(fields.at(1), '01822222222');
      await next(tester);
      final m = (await HouseholdStore.load()).members.single;
      expect((m.name, m.phone), ('মা', '01822222222'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('user_name'), 'রহিম');
    });

    testWidgets('"one by one" asks in the order shown', (tester) async {
      final asked = <int>[];
      const channel =
          MethodChannel('flutter.baseflow.com/permissions/methods');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
          (call) async {
        final p = (call.arguments as List).cast<int>();
        asked.addAll(p);
        return {for (final v in p) v: 0}; // Refused: the next still comes.
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      await next(tester, 3);
      expect(asked, isEmpty);
      await tester.tap(find.text('একে একে সব চালু করুন'));
      await settle(tester);
      expect(asked, [
        Permission.notification.value,
        Permission.sms.value,
        Permission.locationWhenInUse.value,
        Permission.microphone.value,
      ]);
    });

    testWidgets('the last page sends a test warning', (tester) async {
      final titles = <String>[];
      localNotificationService.debugSinkOverride =
          (_, title, _) async => titles.add(title);
      addTearDown(() => localNotificationService.debugSinkOverride = null);
      await tester.pumpWidget(wrapOnboarding());
      await settle(tester);
      await next(tester, 4);
      await tester.ensureVisible(find.text('পরীক্ষার বার্তা পাঠান'));
      await tester.tap(find.text('পরীক্ষার বার্তা পাঠান'));
      await settle(tester);
      expect(titles.single, contains('আসল সতর্কবার্তা নয়'));
      expect(find.text('পরীক্ষার বার্তা পাঠানো হয়েছে'), findsOneWidget);
    });

    testWidgets('every page fits a small phone with large text',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MediaQuery.withClampedTextScaling(
        minScaleFactor: 1.5,
        maxScaleFactor: 1.5,
        child: localizedApp(Theme(
          data: ShongjogTheme.light(),
          child: OnboardingScreen(onComplete: () {}),
        )),
      ));
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 4; i++) {
        await next(tester);
        expect(tester.takeException(), isNull, reason: 'page ${i + 2}');
      }
    });
  });
}
