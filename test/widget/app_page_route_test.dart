import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/app/router.dart';
import 'package:shongjog/app/theme.dart';

/// Pins the fade-through page transition (design.md §5.5): animated over
/// [ShongjogTheme.durBase] when motion is allowed, an instant swap under
/// [MediaQuery.disableAnimations]. Uses a bare two-page [WidgetsApp]
/// harness — the real ShongjogApp route table needs SharedPreferences and
/// the mesh services to boot, which would test the app, not the transition.
/// (widgets.dart, not material.dart: the material import is repo-wide
/// deprecated pending the BLAST §4.5 material_ui sweep and would add a
/// new analyze info.)
void main() {
  Widget harness(AppPageRoute<void> route, {required bool disableAnimations}) {
    return WidgetsApp(
      color: const Color(0xFF0369A1),
      pageRouteBuilder: <T>(settings, builder) =>
          AppPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Builder(
        builder: (context) => Center(
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(route),
            child: const Text('go'),
          ),
        ),
      ),
    );
  }

  AppPageRoute<void> pageTwo() => AppPageRoute<void>(
        builder: (_) => const Center(child: Text('page-two')),
      );

  testWidgets('fades through over durBase when motion is allowed',
      (tester) async {
    final route = pageTwo();
    await tester.pumpWidget(harness(route, disableAnimations: false));
    await tester.tap(find.text('go'));
    await tester.pump(); // first frame of the push

    expect(route.transitionDuration, ShongjogTheme.durBase);
    expect(route.animation!.status, AnimationStatus.forward);

    // Mid-flight: the incoming page is still partially transparent inside
    // the fade/scale pair the transition builds around it. (`.last` = the
    // outer enter fade; the inner exit fade sits at 1.0 — page-two isn't
    // receding.)
    await tester.pump(const Duration(milliseconds: 125));
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
              of: find.text('page-two'), matching: find.byType(FadeTransition))
          .last,
    );
    expect(fade.opacity.value, allOf(greaterThan(0), lessThan(1)));

    await tester.pumpAndSettle();
    expect(route.animation!.status, AnimationStatus.completed);
    expect(find.text('page-two'), findsOneWidget);
  });

  testWidgets('is an instant swap when reduced motion is on', (tester) async {
    final route = pageTwo();
    await tester.pumpWidget(harness(route, disableAnimations: true));
    await tester.tap(find.text('go'));
    await tester.pump();

    expect(route.transitionDuration, Duration.zero);
    expect(route.animation!.status, AnimationStatus.completed);
    expect(route.animation!.value, 1.0);
    expect(find.text('page-two'), findsOneWidget);
    // No transition tree around the page at all — the builder passed it
    // through untouched.
    expect(
      find.ancestor(
          of: find.text('page-two'), matching: find.byType(ScaleTransition)),
      findsNothing,
    );
  });
}
