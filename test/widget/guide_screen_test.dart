import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
// ignore: depend_on_referenced_packages
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/features/quick_cards/beat.dart';
import 'package:shongjog/features/quick_cards/cards_data.dart';
import 'package:shongjog/features/quick_cards/quick_card_detail_screen.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'fake_url_launcher.dart';

final _bn = lookupAppLocalizations(const Locale('bn'));

/// The phone's player: ready at once, and counts how often it plays.
class _Player extends AudioplayersPlatformInterface {
  int played = 0;
  final _events = StreamController<AudioEvent>.broadcast();

  @override
  Stream<AudioEvent> getEventStream(String playerId) => _events.stream;

  @override
  Future<void> setSourceUrl(String playerId, String url,
      {bool? isLocal, String? mimeType}) async {
    _events.add(const AudioEvent(
        eventType: AudioEventType.prepared, isPrepared: true));
  }

  @override
  Future<void> resume(String playerId) async => played++;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Audio extends GlobalAudioplayersPlatformInterface {
  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Files extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => fileName;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final cards = <String, List<QuickCardEntry>>{};
  late List<String> spoken;
  late List<Object?> language;
  late List<Object?> keptOn;
  late int haptics;
  late _Player player;

  void mock(String name, Object? Function(MethodCall) answer) {
    final channel = MethodChannel(name);
    messenger.setMockMethodCallHandler(channel, (c) async => answer(c));
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  setUpAll(() async {
    for (final lang in ['bn', 'en']) {
      cards[lang] = await loadQuickCards(lang);
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    spoken = [];
    language = [];
    keptOn = [];
    haptics = 0;
    AudioplayersPlatformInterface.instance = player = _Player();
    // New for each test: the plugin sets itself up once per platform, and what
    // it did in the last test belongs to that test's clock.
    GlobalAudioplayersPlatformInterface.instance = _Audio();
    AudioCache.instance = _Files();
    mock('flutter_tts', (c) {
      final a = c.arguments;
      if (c.method == 'speak') spoken.add('${a is Map ? a['text'] : a}');
      if (c.method == 'setLanguage') language.add(a);
      return true;
    });
    mock('dev.hackathon.shongjog/screen', (c) {
      keptOn.add(c.arguments);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') haptics++;
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  List<String> steps(String id, [String lang = 'bn']) =>
      cards[lang]!.firstWhere((c) => c.id == id).steps;

  Future<void> open(
    WidgetTester tester,
    String id, {
    String lang = 'bn',
    double scale = 1,
    bool calm = false,
    bool talkBack = false,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ShongjogTheme.light(),
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: calm,
          accessibleNavigation: talkBack,
        ),
        child: child!,
      ),
      // A key per visit: opening again must be a new page.
      home: QuickCardDetailScreen(key: UniqueKey(), cardId: id),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).hitTestable());
    await tester.pumpAndSettle();
  }

  testWidgets('one step at a time, word for word, read in the card language',
      (tester) async {
    for (final (lang, voice) in [('bn', 'bn-BD'), ('en', 'en-US')]) {
      final l10n = lookupAppLocalizations(Locale(lang));
      spoken.clear();
      await open(tester, 'bleeding', lang: lang);
      for (final step in steps('bleeding', lang)) {
        expect(find.text(step), findsOneWidget);
        await tester.tap(find.text(l10n.guideDone));
        await tester.pumpAndSettle();
      }
      expect(spoken, steps('bleeding', lang));
      expect(language.last, voice);
      expect(find.text(l10n.guideEnd), findsOneWidget);
    }
  });

  testWidgets('"I can\'t" says the same step again and offers only 999',
      (tester) async {
    final launcher = installFakeUrlLauncher();
    await open(tester, 'bleeding');
    final step = steps('bleeding').first;
    await tap(tester, _bn.guideCant);
    expect(spoken.last, '$step\n${_bn.guideStuck}');
    expect(find.text(step), findsOneWidget);
    expect(find.text(_bn.guideStuck).hitTestable(), findsOneWidget);
    await tap(tester, _bn.sosCall999Button);
    expect(launcher.launchedUrls, ['tel:999']);
  });

  testWidgets('a failed call to 999 is said', (tester) async {
    installFakeUrlLauncher().failCanLaunch = true;
    await open(tester, 'bleeding');
    await tap(tester, _bn.sosCall999Button);
    expect(find.text(_bn.emergencyDialFailed), findsOneWidget);
  });

  testWidgets('previous step, and all steps together', (tester) async {
    await open(tester, 'bleeding');
    await tap(tester, _bn.guideDone);
    await tester.ensureVisible(find.text(_bn.guidePrevious));
    await tap(tester, _bn.guidePrevious);
    expect(find.text(_bn.guideStep('১', '৪')), findsOneWidget);
    await tester.tap(find.byTooltip(_bn.guideAll));
    await tester.pumpAndSettle();
    expect(find.text(steps('bleeding').first), findsOneWidget);
    expect(find.text(steps('bleeding')[1]), findsOneWidget);
    // A step in the list opens at that step.
    await tap(tester, steps('bleeding')[1]);
    expect(find.text(_bn.guideStep('২', '৪')), findsOneWidget);
  });

  testWidgets('warnings for a baby or pregnancy come before the harm',
      (tester) async {
    await open(tester, 'choking');
    final s = steps('choking');
    expect(find.text(s[5]), findsNothing);
    await tap(tester, _bn.guideDone);
    expect(spoken.last, [s[1], s[5], s[6]].join('\n'));
    await tap(tester, _bn.guideDone);
    // On the abdominal thrusts themselves.
    expect(find.text(s[2]), findsOneWidget);
    expect(find.text(s[5]), findsOneWidget);
    expect(find.text(s[6]), findsOneWidget);
  });

  test('the early warnings still point at the right steps', () {
    final about = {
      'choking': ['শিশু', 'গর্ভবতী'],
      'cpr': ['শিশু', 'শিশু'],
      'diarrhea': ['অজ্ঞান'],
      'heatwave': ['অজ্ঞান'],
    };
    expect(earlyWarnings.keys, about.keys);
    earlyWarnings.forEach((id, early) {
      expect([for (final i in early.steps) steps(id)[i]],
          [for (final word in about[id]!) contains(word)],
          reason: id);
    });
  });

  group('the place', () {
    String saved(String id, int step, Duration ago) => '$id|$step|'
        '${DateTime.now().subtract(ago).millisecondsSinceEpoch}';
    const key = 'pref_guide_place';

    testWidgets('is written down at every step', (tester) async {
      await open(tester, 'cpr');
      await tap(tester, _bn.guideDone);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(key), startsWith('cpr|1|'));
    });

    testWidgets('is kept when the app was killed', (tester) async {
      SharedPreferences.setMockInitialValues(
          {key: saved('cpr', 3, const Duration(minutes: 5))});
      await open(tester, 'cpr');
      expect(find.text(steps('cpr')[3]), findsOneWidget);
      expect(find.text(_bn.guideContinued), findsOneWidget);
      await tap(tester, _bn.guideRestart);
      expect(find.text(steps('cpr').first), findsOneWidget);
    });

    testWidgets('is not used for another card, too late, or when broken',
        (tester) async {
      for (final value in [
        saved('burn', 3, const Duration(minutes: 5)),
        saved('cpr', 3, const Duration(hours: 2)),
        saved('cpr', 3, const Duration(hours: -2)),
        saved('cpr', 99, Duration.zero),
        'cpr|x|y',
      ]) {
        SharedPreferences.setMockInitialValues({key: value});
        await open(tester, 'cpr');
        expect(find.text(steps('cpr').first), findsOneWidget, reason: value);
      }
    });

    testWidgets('is forgotten when the page is closed', (tester) async {
      await open(tester, 'cpr');
      await tap(tester, _bn.guideDone);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(key), isNull);
    });
  });

  testWidgets('the screen is kept on only while the page is open',
      (tester) async {
    await open(tester, 'cpr');
    expect(keptOn, [true]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(keptOn, [true, false]);
  });

  testWidgets('every step of every card fits a small phone at double text',
      (tester) async {
    for (final lang in ['bn', 'en']) {
      final l10n = lookupAppLocalizations(Locale(lang));
      for (final card in cards[lang]!) {
        await open(tester, card.id, lang: lang, scale: 2);
        for (var i = 0; i <= card.steps.length; i++) {
          final where = '$lang ${card.id} $i';
          expect(tester.takeException(), isNull, reason: where);
          // By icon: one card has a step that reads "Call 999" as well.
          expect(find.byIcon(Icons.phone_rounded).hitTestable(),
              findsOneWidget,
              reason: where);
          if (i == card.steps.length) break;
          // The step has real room, not a sliver between the buttons.
          expect(tester.getSize(find.byType(SingleChildScrollView)).height,
              greaterThan(120),
              reason: where);
          await tester.tap(find.text(l10n.guideDone).hitTestable());
          await tester.pumpAndSettle();
        }
      }
    }
  });

  testWidgets('TalkBack: the step is announced once and buttons are named',
      (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, 'cpr', talkBack: true);
    expect(spoken, isEmpty, reason: 'two voices at once');
    final step = steps('cpr').first;
    expect(
        tester
            .getSemantics(find.text(step))
            .flagsCollection
            .isLiveRegion,
        isTrue);
    final at = _bn.guideStep('১', '৭');
    for (final label in [
      '${_bn.guideDone} — $at',
      '${_bn.guideCant} — $at',
      _bn.sosCall999Button,
      _bn.guideAll,
      _bn.guideSoundOff,
      _bn.cardDetailBack,
    ]) {
      final node = tester.getSemantics(find.bySemanticsLabel(label).first);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
          reason: label);
    }
    await tester.tap(find.text(_bn.guideReadAgain));
    await tester.pumpAndSettle();
    expect(spoken, [step], reason: 'asked for');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  group('the beat', () {
    test('only the CPR card has a rate, and it is the card\'s own', () {
      for (final (lang, quote) in [('bn', '১০০–১২০'), ('en', '100–120')]) {
        final rates = {
          for (final card in cards[lang]!)
            for (final (i, step) in card.steps.indexed)
              '${card.id} $i': beatRateIn(step),
        }..removeWhere((_, rate) => rate == null);
        expect(rates, {'cpr 2': (quote: quote, perMinute: 110)});
      }
    });

    testWidgets('does not drift when every beat comes late', (tester) async {
      final zero = tester.binding.clock.now();
      Duration now() => tester.binding.clock.now().difference(zero);
      var late = Duration.zero;
      final beats = <Duration>[];
      final beat = Metronome(
        perMinute: 110,
        clock: () => now() + late,
        onBeat: () {
          beats.add(now() + late);
          // Each beat costs 7 ms. Added delays would lose 23 seconds here.
          late += const Duration(milliseconds: 7);
        },
      );
      beat.start();
      while (now() + late < const Duration(minutes: 30)) {
        await tester.pump(const Duration(milliseconds: 5));
      }
      beat.stop();
      expect(beats.length, closeTo(30 * 110, 2));
      for (final (i, at) in beats.indexed) {
        expect(at.inMilliseconds, closeTo(i * 60000 / 110, 15), reason: '$i');
      }
    });

    testWidgets('skips beats it slept through', (tester) async {
      var jump = Duration.zero;
      final zero = tester.binding.clock.now();
      var beats = 0;
      final beat = Metronome(
        perMinute: 120,
        clock: () => tester.binding.clock.now().difference(zero) + jump,
        onBeat: () => beats++,
      )..start();
      jump = const Duration(minutes: 10);
      await tester.pump(const Duration(milliseconds: 600));
      expect(beats, lessThanOrEqualTo(2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(beats, lessThanOrEqualTo(3));
      beat.stop();
    });

    Future<void> toRate(WidgetTester tester, {bool calm = false}) async {
      await open(tester, 'cpr', calm: calm);
      expect(find.byType(BeatBar), findsNothing);
      await tap(tester, _bn.guideDone);
      await tap(tester, _bn.guideDone);
      expect(find.text(_bn.guideBeatRate('১০০–১২০', '১১০')), findsOneWidget);
    }

    testWidgets('can be felt and seen with sound off and reduced motion',
        (tester) async {
      await toRate(tester, calm: true);
      await tester.tap(find.byTooltip(_bn.guideSoundOff));
      await tester.pumpAndSettle();
      haptics = 0;
      await tester.tap(find.text(_bn.guideBeatStart));
      await tester.pump();
      Color? heart() =>
          tester.widget<Icon>(find.byIcon(Icons.favorite_rounded)).color;
      final bright = heart();
      await tester.pump(const Duration(milliseconds: 100));
      expect(heart(), isNot(bright));
      expect(haptics, 1);
      expect(player.played, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('sounds, goes on over the next step, stops with the page',
        (tester) async {
      await toRate(tester);
      await tester.tap(find.text(_bn.guideBeatStart));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(player.played, 1);
      await tester.tap(find.text(_bn.guideDone));
      await tester.pump();
      expect(find.text(_bn.guideBeatStop), findsOneWidget);
      haptics = 0;
      await tester.pump(const Duration(milliseconds: 700));
      expect(haptics, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
      haptics = 0;
      await tester.pump(const Duration(seconds: 5));
      expect(haptics, 0);
    });
  });
}
