import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/readiness/readiness_card.dart';
import 'package:shongjog/features/readiness/readiness_models.dart';
import 'package:shongjog/features/readiness/readiness_store.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'test_app.dart';

/// The card is mounted the way Home mounts it — but WITHOUT a scroll view:
/// a Scaffold body gets loose constraints, so a SingleChildScrollView
/// shrink-wraps to the card's collapsed height and the expanded rows lay
/// out ABOVE the viewport (negative y), where a tap cannot reach them.
/// The viewport is sized to fit the whole expanded card instead.
Widget _host() => localizedApp(
      const Scaffold(body: ReadinessCard()),
    );

/// Post-frame load + asset read + SharedPreferences read + the ring's
/// 250 ms fill. Fixed pumps, not pumpAndSettle — nothing here settles on
/// its own schedule (the household card tests pump the same way).
Future<void> _boot(WidgetTester tester) async {
  // The expanded checklist is taller than the default 800x600 test
  // viewport: the rows lay out above the viewport (negative y) and a tap
  // on them lands outside the render tree. Size the test viewport to fit
  // the whole card instead of scrolling around the symptom.
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_host());
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('renders the ring at 0/12 with the title and a season line',
      (tester) async {
    await _boot(tester);

    expect(find.text('ঘূর্ণিঝড় মৌসুমের প্রস্তুতি'), findsOneWidget);
    expect(find.text('০/১২'), findsOneWidget);
    // In-season and out-of-season both name the season; which one shows
    // depends on the month this test runs in.
    expect(find.textContaining('মৌসুম'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('switching the language switches the checklist too',
      (tester) async {
    Widget app(String lang) => MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ReadinessCard()),
        );
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(app('en'));
    await settle();
    expect(find.text('Cyclone-season readiness'), findsOneWidget);
    await tester.pumpWidget(app('bn'));
    await settle();
    expect(find.text('ঘূর্ণিঝড় মৌসুমের প্রস্তুতি'), findsOneWidget);
  });

  testWidgets('the checklist is collapsed until the header is tapped',
      (tester) async {
    await _boot(tester);
    expect(find.text('৩ দিনের পানি জমা রাখুন'), findsNothing);

    await tester.tap(find.text('ঘূর্ণিঝড় মৌসুমের প্রস্তুতি'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('৩ দিনের পানি জমা রাখুন'), findsOneWidget);
    expect(find.text('শুকনো খাবার মজুত রাখুন'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(12));
  });

  testWidgets('checking an item advances the ring and persists immediately',
      (tester) async {
    await _boot(tester);
    await tester.tap(find.text('ঘূর্ণিঝড় মৌসুমের প্রস্তুতি'));
    // Two pumps: the first starts the ExpansionTile animation, the second
    // advances it to the end. One pump leaves the tile collapsed, with the
    // rows laid out above the viewport.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final first = find.byType(Checkbox).first;
    await tester.tap(first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('১/১২'), findsOneWidget);
    expect(
      (await ReadinessStore.load()).isChecked('water'),
      isTrue,
      reason: 'the check must be on disk before any later repaint',
    );
  });

  testWidgets('a stored checklist renders at its saved progress',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_readiness_state': ReadinessState.encode(
        ReadinessState(checked: {'water', 'dry_food', 'documents', 'cash', 'ors'}),
      ),
    });
    await _boot(tester);

    expect(find.text('৫/১২'), findsOneWidget);
  });

  testWidgets('un-checking an item moves the ring back and persists',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_readiness_state': ReadinessState.encode(
        ReadinessState(checked: {'water'}),
      ),
    });
    await _boot(tester);
    expect(find.text('১/১২'), findsOneWidget);

    await tester.tap(find.text('ঘূর্ণিঝড় মৌসুমের প্রস্তুতি'));
    // Same two-pump expansion as the check test.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final first = find.byType(Checkbox).first;
    await tester.tap(first);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('০/১২'), findsOneWidget);
    expect((await ReadinessStore.load()).checked, isEmpty);
  });

  testWidgets('says so when everything is done', (tester) async {
    final all = await tester.runAsync(() => loadReadinessContent('bn'));
    SharedPreferences.setMockInitialValues({
      'pref_readiness_state': ReadinessState.encode(
        ReadinessState(checked: {for (final i in all!.items) i.id}),
      ),
    });
    await _boot(tester);
    expect(find.text('১২টি কাজের সবই শেষ।'), findsOneWidget);
    expect(find.text('১২/১২'), findsNothing);
  });
}
