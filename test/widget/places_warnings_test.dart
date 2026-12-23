import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/app.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/alerts/alert_screen.dart';
import 'package:shongjog/features/home/home_data.dart';
import 'package:shongjog/features/home/home_screen.dart';
import 'package:shongjog/features/home/threat_adapters.dart';
import 'package:shongjog/features/home/today.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/places/places_screen.dart';
import 'package:shongjog/features/places/places_store.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';
import 'package:shongjog/features/warnings/warning_screen.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import '../fixtures/bmd_alert.dart';
import 'fake_url_launcher.dart';
import 'test_app.dart';

// Canonical ids, see districts.json.
const _dhaka = '__district_0_0';
const _coxsBazar = '__district_1_1';

const _quiet = 'আপনার জায়গায় এখন আবহাওয়া অফিসের কোনো সতর্কতা নেই';
const _unknown = 'আবহাওয়া অফিসের সতর্কতা এখনো জানা যায়নি';
const _prompt = 'কোন জায়গার সতর্কতা চান?';

Future<void> _show(WidgetTester tester, Widget child,
    {String lang = 'bn', double scale = 1, Size size = const Size(360, 2400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: Locale(lang),
    theme: ShongjogTheme.light(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: inner!,
    ),
    home: child,
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _live(String district, List<CapAlert>? alerts, {Duration age = Duration.zero}) {
  SharedPreferences.setMockInitialValues({'user_district': district});
  if (alerts != null) {
    homeData.debugSet(homeData.bmd, alerts, at: DateTime.now().subtract(age));
  }
}

/// Answers the encrypted store, where the family's details are kept.
void _secureStore(Future<Object?> Function(MethodCall) answer) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            answer);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    homeData.debugReset();
    threatStateService.reset();
    mockNoLocation();
    _secureStore((_) async => null);
  });

  group('Places', () {
    Future<void> addDistrict(WidgetTester tester, String division,
        String district, String name) async {
      await tester.tap(find.text('জেলা বেছে যোগ করুন'));
      await _settle(tester);
      await tester.tap(find.text(division));
      await _settle(tester);
      await tester.tap(find.widgetWithText(ListTile, district).last);
      await _settle(tester);
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text('সংরক্ষণ করুন'));
      await _settle(tester);
    }

    testWidgets('adding a place keeps the district from the profile',
        (tester) async {
      _live(_dhaka, null);
      await _show(tester, const PlacesScreen());
      expect(find.text('ঢাকা'), findsOneWidget);

      await addDistrict(tester, 'চট্টগ্রাম', 'কক্সবাজার', 'মায়ের বাড়ি');
      final places = await PlacesStore.load();
      expect(places.map((p) => p.district), ['Dhaka', "Cox's Bazar"]);
      expect(find.text('মায়ের বাড়ি'), findsOneWidget);
    });

    testWidgets('the same district twice is refused with a word',
        (tester) async {
      _live(_coxsBazar, null);
      await _show(tester, const PlacesScreen());
      await addDistrict(tester, 'চট্টগ্রাম', 'কক্সবাজার', '');
      expect(find.text('এই জায়গা আগে থেকেই আছে'), findsOneWidget);
      expect(await PlacesStore.load(), hasLength(1));
    });

    testWidgets('removing can be undone, renaming keeps the place',
        (tester) async {
      _live(_dhaka, null);
      await _show(tester, const PlacesScreen());
      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await _settle(tester);
      expect(await PlacesStore.load(), isEmpty);

      await tester.tap(find.text('ফিরিয়ে আনুন'));
      await _settle(tester);
      expect((await PlacesStore.load()).single.district, 'Dhaka');

      await tester.tap(find.byIcon(Icons.edit_rounded));
      await _settle(tester);
      await tester.enterText(find.byType(TextField), 'বাড়ি');
      await tester.tap(find.text('সংরক্ষণ করুন'));
      await _settle(tester);
      final place = (await PlacesStore.load()).single;
      expect((place.name, place.district), ('বাড়ি', 'Dhaka'));
    });

    testWidgets('five places is the limit', (tester) async {
      for (var i = 0; i < 5; i++) {
        final p = await PlacesStore.placeForDistrict('__district_2_$i');
        await PlacesStore.save([...await PlacesStore.load(), p!]);
      }
      await _show(tester, const PlacesScreen());
      expect(find.text('জেলা বেছে যোগ করুন'), findsNothing);
      expect(find.textContaining('সবচেয়ে বেশি ৫টি'), findsOneWidget);
    });

    test('where I am is kept to about 1 km, with its district', () async {
      final p = await placeAt(23.77234, 90.35467);
      expect((p.lat, p.lon), (23.77, 90.35));
      expect((p.district, p.division), ('Dhaka', 'Dhaka'));
    });

    testWidgets('a place is never called safe before BMD answered',
        (tester) async {
      _live(_dhaka, null);
      await _show(tester, const PlacesScreen());
      expect(find.text('এখনো জানা যায়নি'), findsOneWidget);
      expect(find.textContaining('কোনো সতর্কতা নেই'), findsNothing);

      homeData.debugSet(homeData.bmd, [bmdAlert(hillRain)]);
      await _settle(tester);
      expect(find.textContaining('কোনো সতর্কতা নেই'), findsOneWidget);
    });

    testWidgets('lightning mode is saved and announced', (tester) async {
      _live(_dhaka, null);
      await _show(tester, const PlacesScreen());
      final before = PlacesStore.changes.value;
      await tester.tap(find.byType(Switch));
      await _settle(tester);
      expect(await PlacesStore.worksOutdoors(), isTrue);
      expect(PlacesStore.changes.value, before + 1);
    });
  });

  group('Today', () {
    testWidgets('my warning first in full, the others after it',
        (tester) async {
      final mine = bmdAlert(hillRain), other = bmdAlert(bayOnly);
      _live(_coxsBazar, [other, mine]);
      await _show(tester, const TodayScreen());

      final first = find.text(mine.bn!.headline);
      expect(first, findsOneWidget);
      expect(find.descendant(of: find.byType(WarningTile), matching: first),
          findsOneWidget);
      expect(find.textContaining('BMD · কক্সবাজার · '), findsOneWidget);
      // Loudness is a word, not only a colour.
      expect(find.text('প্রস্তুত হোন'), findsOneWidget);
      final second = find.textContaining(other.bn!.headline);
      expect(tester.getTopLeft(first).dy,
          lessThan(tester.getTopLeft(second).dy));
      expect(tester.getTopLeft(second).dy,
          lessThan(tester.getTopLeft(find.text('আন্তর্জাতিক সূত্রের খবর')).dy));
      expect(find.textContaining(_quiet), findsNothing);
    });

    testWidgets('the card says "no warning" only when that is known',
        (tester) async {
      Future<void> card() => _show(tester,
          const Scaffold(body: SingleChildScrollView(child: TodayCard())));

      _live(_dhaka, null);
      await card();
      expect(find.text(_unknown), findsOneWidget);
      expect(find.textContaining(_quiet), findsNothing);

      homeData.debugSet(homeData.bmd, [bmdAlert(hillRain)]);
      await _settle(tester);
      expect(find.textContaining(_quiet), findsOneWidget);
      expect(find.text('দেশের অন্য জায়গায়: ১'), findsOneWidget);
      expect(find.text(_unknown), findsNothing);

      // Two days without an answer is not "now".
      homeData.debugSet(homeData.bmd, <CapAlert>[],
          at: DateTime.now().subtract(const Duration(days: 2)));
      await _settle(tester);
      expect(find.textContaining(_quiet), findsNothing);
      expect(find.text(_unknown), findsOneWidget);
    });

    testWidgets('with no place it asks for one and claims nothing',
        (tester) async {
      homeData.debugSet(homeData.bmd, <CapAlert>[]);
      await _show(tester, const TodayScreen());
      expect(find.textContaining(_quiet), findsNothing);
      await tester.tap(find.text(_prompt));
      await _settle(tester);
      expect(find.byType(PlacesScreen), findsOneWidget);
    });

    testWidgets('a warning leaves the screen when its own time is up',
        (tester) async {
      final a = bmdAlert(hillRain, lasts: const Duration(seconds: 2));
      _live(_coxsBazar, [a]);
      await _show(tester, const TodayScreen());
      expect(find.text(a.bn!.headline), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(
          a.expires.difference(DateTime.now()) +
              const Duration(milliseconds: 50)));
      await tester.pump(const Duration(minutes: 1));
      await _settle(tester);
      expect(find.text(a.bn!.headline), findsNothing);
    });
  });

  group('Warning page', () {
    for (final lang in ['bn', 'en']) {
      for (final id in [
        depressionSignal3, akvanRain, hillRain, bayOnly, moderateRain,
      ]) {
        testWidgets('$id in $lang, large text on a small phone',
            (tester) async {
          final a = bmdAlert(id);
          _live(_coxsBazar, [a]);
          await _show(tester, WarningScreen(id),
              lang: lang,
              scale: ShongjogApp.maxTextScale,
              size: const Size(360, 9000));
          for (final said in [
            headlineOf(a, lang).text,
            wordsOf(a, lang, (t) => t.instruction).text,
            wordsOf(a, lang, (t) => t.description).text,
          ]) {
            expect(find.text(said), findsWidgets);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('says which place, what to do at home, and reads it aloud',
        (tester) async {
      final spoken = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('flutter_tts'), (call) async {
        if (call.method == 'speak') {
          final a = call.arguments;
          spoken.add('${a is Map ? a['text'] : a}');
        }
        return call.method == 'isLanguageAvailable' ? true : 1;
      });
      final a = bmdAlert(hillRain,
          change: {'severity': 'extreme', 'event': 'flood'});
      _live(_coxsBazar, [a]);
      SharedPreferences.setMockInitialValues({
        'user_district': _coxsBazar,
        'pref_household_profile':
            HouseholdProfile.encode(const HouseholdProfile(members: [
          HouseholdMember(
              name: 'রহিমা', relation: 'দাদি', age: 75, needsHelpMoving: true),
        ])),
      });
      await _show(tester, const WarningScreen(hillRain),
          size: const Size(360, 5000));

      expect(find.text('বিপদ'), findsOneWidget);
      expect(find.text('আপনার জায়গা: কক্সবাজার'), findsOneWidget);
      expect(find.text('চলাচলে সাহায্য লাগে: রহিমা'), findsOneWidget);
      const climb = 'উঁচু স্থানে আশ্রয় নিন যেমন ছাদ বা উঁচু মাঠ';
      expect(find.text(climb), findsOneWidget);

      await tester.tap(find.text('পড়ে শোনান'));
      await _settle(tester);
      expect(spoken.single, startsWith(a.bn!.headline));
      expect(spoken.single, contains(climb));
      // A name stays on the screen.
      expect(spoken.single, isNot(contains('রহিমা')));
    });

    testWidgets('a stuck household store delays only the steps',
        (tester) async {
      _secureStore((_) => Completer<Object?>().future);
      final a = bmdAlert(hillRain);
      _live(_coxsBazar, [a]);
      await _show(tester, const WarningScreen(hillRain),
          size: const Size(360, 5000));
      expect(find.text(a.bn!.instruction), findsOneWidget);
      expect(find.text('আমার বাড়ির জন্য এর মানে'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await _settle(tester);
      expect(find.text('আমার বাড়ির জন্য এর মানে'), findsOneWidget);
      expect(find.text('পরিবারের তথ্য দিন'), findsOneWidget);
    });

    testWidgets('a home outside the area is not told to do anything',
        (tester) async {
      _live(_dhaka, [bmdAlert(hillRain, change: {'severity': 'extreme'})]);
      await _show(tester, const WarningScreen(hillRain),
          size: const Size(360, 5000));
      expect(find.text('আপনার কোনো জায়গা এই সতর্কতার মধ্যে নেই'),
          findsOneWidget);
      expect(find.text('আমার বাড়ির জন্য এর মানে'), findsNothing);
    });

    testWidgets('words in the other language are shown and labelled',
        (tester) async {
      final a = bmdAlert(hillRain, change: {'bn': null});
      _live(_coxsBazar, [a]);
      await _show(tester, const WarningScreen(hillRain),
          size: const Size(360, 5000));
      expect(find.text(a.en!.headline), findsOneWidget);
      expect(find.text('আবহাওয়া অফিস এটুকু শুধু ইংরেজিতে জানিয়েছে'),
          findsNWidgets(3));
    });

    testWidgets('sharing sends the official words and nothing about me',
        (tester) async {
      final launcher = installFakeUrlLauncher();
      final a = bmdAlert(hillRain);
      _live(_coxsBazar, [a]);
      await _show(tester, const WarningScreen(hillRain),
          size: const Size(360, 5000));
      await tester.tap(find.text('শেয়ার করুন'));
      await _settle(tester);
      final body = Uri.decodeComponent(launcher.launchedUrls.single);
      expect(body, startsWith('sms:?body=${a.bn!.headline}'));
      expect(body, contains(a.web!));
      expect(body, isNot(contains('আপনার জায়গা')));
    });

    testWidgets('an ended warning says so', (tester) async {
      _live(_dhaka, [bmdAlert(hillRain, lasts: const Duration(minutes: -5))]);
      await _show(tester, const WarningScreen(hillRain));
      expect(find.text('এই সতর্কতা শেষ হয়ে গেছে'), findsOneWidget);
    });

    testWidgets('a warning it cannot look up is not called over',
        (tester) async {
      _live(_dhaka, <CapAlert>[]);
      // Every request fails under flutter_test, as without internet.
      await _show(tester, const WarningScreen('unknown'));
      await _settle(tester);
      expect(find.text('এই সতর্কতা শেষ হয়ে গেছে'), findsNothing);
      expect(find.text('এই সতর্কতা এখন আনা যাচ্ছে না'), findsOneWidget);
    });

    test('an old notification opens the update that took its place', () {
      final old = bmdAlert(hillRain);
      final update = bmdAlert(hillRain, change: {
        'id': 'u',
        'replaces': [hillRain],
        'sent': DateTime.now().toIso8601String(),
      });
      final now = DateTime.now();
      expect(warningNow([update, old], hillRain, now)!.id, 'u');
      final cancel = bmdAlert(hillRain, change: {
        'id': 'c',
        'replaces': [hillRain],
        'cancel': true,
      });
      expect(warningNow([old, cancel], hillRain, now), isNull);
    });

    testWidgets('times are in the reader\'s words and digits', (tester) async {
      late BuildContext at;
      final now = DateTime(2026, 9, 29, 10);
      for (final (lang, evening, midnight) in [
        ('bn', 'আগামীকাল, সন্ধ্যা ৬:০৫', 'আজ, রাত ১২:০০'),
        ('en', 'Tomorrow, 6:05 pm', 'Today, 12:00 am'),
      ]) {
        await _show(tester, Builder(builder: (c) {
          at = c;
          return const SizedBox();
        }), lang: lang);
        expect(warningTime(at, DateTime(2026, 9, 30, 18, 5), now: now), evening);
        expect(warningTime(at, DateTime(2026, 9, 29), now: now), midnight);
      }
    });
  });

  testWidgets('the alert shows the official words when BMD raised it',
      (tester) async {
    final a = bmdAlert(hillRain, change: {'severity': 'extreme'});
    _live(_coxsBazar, [a]);
    await _show(
        tester, const AlertScreen(level: ThreatLevel.crisis, source: 'BMD'),
        scale: ShongjogApp.maxTextScale);
    expect(find.text(a.bn!.headline), findsOneWidget);
    expect(find.text(a.bn!.instruction), findsOneWidget);
    expect(find.text('আমি ঠিক আছি'), findsOneWidget);
    await tester.ensureVisible(find.text('পুরো সতর্কতা দেখুন'));
    await tester.tap(find.text('পুরো সতর্কতা দেখুন'));
    await _settle(tester);
    expect(find.byType(WarningScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a crisis at Home shows BMD\'s headline and keeps "help" in reach',
      (tester) async {
    debugClearFeeds();
    addTearDown(debugClearFeeds);
    final a = bmdAlert(hillRain, change: {'severity': 'extreme'});
    _live(_coxsBazar, [a]);
    await _show(tester, const HomeScreen(), size: const Size(360, 640));
    expect(threatStateService.level, ThreatLevel.crisis);
    expect(find.text(a.bn!.headline), findsOneWidget);
    expect(tester.getRect(find.text('সাহায্য চাই')).bottom, lessThan(640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Today and places survive large text on a small phone',
      (tester) async {
    _live(_coxsBazar, [bmdAlert(hillRain), bmdAlert(bayOnly)]);
    for (final screen in [const TodayScreen(), const PlacesScreen()]) {
      await _show(tester, screen, scale: ShongjogApp.maxTextScale);
      expect(tester.takeException(), isNull);
    }
  });
}
