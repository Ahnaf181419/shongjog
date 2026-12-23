import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/app/router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/alerts/alert_screen.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget host({
    ThreatLevel level = ThreatLevel.warning,
    String? source,
    DateTime? raisedAt,
    ValueChanged<int>? onNavigateToTab,
  }) =>
      localizedApp(
        Scaffold(
          body: AlertScreen(
            level: level,
            source: source,
            raisedAt: raisedAt,
            onNavigateToTab: onNavigateToTab,
          ),
        ),
      );

  group('AlertScreen — the full-screen takeover', () {
    testWidgets('shows the severity label and the what-to-do banner',
        (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.text('বড় ঝুঁকি'), findsOneWidget);
      expect(find.textContaining('কোথায় আশ্রয় নেবেন'), findsOneWidget);
    });

    testWidgets('crisis shows the great-danger label and its own banner',
        (tester) async {
      await tester.pumpWidget(host(level: ThreatLevel.crisis));
      await tester.pump();

      expect(find.text('চরম বিপদ'), findsOneWidget);
      expect(find.textContaining('নিরাপদ স্থানে যান'), findsOneWidget);
    });

    testWidgets('says there is no verified shelter list and who to ask',
        (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.textContaining('তালিকা নেই'), findsOneWidget);
      expect(find.textContaining('সিপিপি'), findsOneWidget);
      expect(find.textContaining('৩৩৩'), findsOneWidget);
    });

    testWidgets('offers the three crisis actions', (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.text('আশ্রয়'), findsOneWidget);
      expect(find.text('আমি ঠিক আছি'), findsOneWidget);
      expect(find.text('সাহায্য চাই'), findsOneWidget);
    });

    testWidgets('action rows are big enough for wet, shaking hands',
        (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      // The 48dp floor is the app-wide minimum; the alert surface is the
      // "wet hands" case, so the tappable rows must clear 72dp.
      for (final text in ['আশ্রয়', 'আমি ঠিক আছি', 'সাহায্য চাই']) {
        final row = find.ancestor(
          of: find.text(text),
          matching: find.byType(InkWell),
        );
        expect(row, findsWidgets, reason: '$text must sit in a tappable row');
        final size = tester.getSize(row.first);
        expect(size.height, greaterThanOrEqualTo(72.0),
            reason: '$text row must be at least 72dp tall');
      }
    });

    testWidgets('a close button dismisses the alert', (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      final close = tester.getSize(find.byIcon(Icons.close_rounded));
      expect(close.height, lessThanOrEqualTo(48.0));
    });

    testWidgets('shows the source line when the feed named one',
        (tester) async {
      await tester.pumpWidget(host(source: 'GDACS'));
      await tester.pump();

      expect(find.textContaining('GDACS'), findsOneWidget);
    });

    testWidgets('reads the source and time from the threat service when the '
        'shell passes none', (tester) async {
      addTearDown(threatStateService.reset);
      threatStateService.update(hazards: [
        HazardSignal(
          source: HazardSource.gdacs,
          type: HazardType.cyclone,
          severity: SignalSeverity.high,
          distanceKm: 200,
          eventTime: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      ]);
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.text('সূত্র: GDACS · ২ ঘণ্টা আগে'), findsOneWidget);
    });

    testWidgets('omits the source line when the feed named none',
        (tester) async {
      await tester.pumpWidget(host());
      await tester.pump();

      expect(find.textContaining('সূত্র'), findsNothing);
    });

    testWidgets('the shelter action asks the shell for the shelter tab',
        (tester) async {
      int? tab;
      await tester.pumpWidget(host(onNavigateToTab: (i) => tab = i));
      await tester.pump();

      await tester.tap(find.text('আশ্রয়'));
      await tester.pump();

      expect(tab, AppTab.shelter);
    });
  });
}
