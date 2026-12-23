import 'package:flutter/material.dart';

import 'theme.dart';

/// The bottom tabs, in order.
abstract final class AppTab {
  static const home = 0;
  static const help = 1;
  static const shelter = 2;
  static const family = 3;
  static const assistant = 4;
}

/// Route constants — push destinations. Top-level tabs live in [MainShell]
/// and do not use named routes.
class AppRoutes {
  static const settings = '/settings';
  static const emergencyContacts = '/emergency-contacts';
  static const about = '/about';
  static const meshRadar = '/mesh-radar';
  static const triage = '/triage';
  static const safeBeacon = '/safe-beacon';
  static const directory = '/directory';
  static const adminLogin = '/admin-login';
  static const adminPanel = '/admin-panel';
  static const notifications = '/notifications';
  static const sosComposer = '/sos-composer';
  static const profile = '/profile';
  static const adminDashboard = '/admin-dashboard';
  static const adminUsers = '/admin-users';
  static const adminCampaigns = '/admin-campaigns';
  static const adminBroadcast = '/admin-broadcast';
  static const adminDangerList = '/admin-danger-list';
  static const planner = '/planner';
  static const kit = '/kit';
  static const risk = '/risk';
  static const damageScanner = '/damage-scanner';
  static const situationSummary = '/situation-summary';
  static const quickCardDetail = '/quick-card-detail';
  static const householdMemberEditor = '/household-member-editor';

  /// The emergency medical card — household blood groups and medical
  /// notes a responder can read or receive over SMS.
  static const medicalCard = '/medical-card';

  /// Community layer (Phase 5) — file a damage report, and see the
  /// reports you filed.
  static const communityReport = '/community-report';
  static const communityReports = '/community-reports';
}

/// Push a named route only if the current route is not already that route.
/// Prevents duplicate stack entries from rapid double-taps.
/// Returns the future from the underlying Navigator.pushNamed so
/// callers can await the route popping (audit F9, 2026-09-08 — every
/// raw Navigator.pushNamed site was a double-tap re-stack hazard AND
/// lost the route's future, breaking refresh-on-return patterns).
Future<void> pushNamedSafe(BuildContext context, String routeName) {
  final current = ModalRoute.of(context)?.settings.name;
  if (current == routeName) return Future<void>.value();
  return Navigator.pushNamed(context, routeName);
}

/// The app's shared page route — Material fade-through, per design.md §5.5
/// ("fadeThrough … never slide-from-right"). The outgoing page fades to
/// transparent while scaling down to 92% over the first 30% of the
/// timeline; the incoming page fades in from 92% scale over the remaining
/// 70% — sequential halves, so the pages never visibly overlap. Runs on
/// [ShongjogTheme.durBase] / [ShongjogTheme.curveEmphasis].
///
/// Every named route in app.dart goes through this class, so the whole app
/// reads as one motion system. Anything with its own bespoke transition
/// (the emergency sheet, the splash crossfade, mesh call screens) keeps it.
///
/// Reduced motion is mandatory (design.md §5.5): with
/// [MediaQuery.disableAnimations] the durations collapse to zero and the
/// pages swap instantly. The durations are getters, not constructor fields,
/// because disableAnimations can only be read from a context below
/// MaterialApp — and [Route.navigator] is assigned before the animation
/// controller is created, so the values resolve in time to matter.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, super.settings})
      : super(
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: _fadeThrough,
        );

  @override
  Duration get transitionDuration =>
      _reduceMotion ? Duration.zero : ShongjogTheme.durBase;

  @override
  Duration get reverseTransitionDuration =>
      _reduceMotion ? Duration.zero : ShongjogTheme.durBase;

  bool get _reduceMotion =>
      navigator != null &&
      (MediaQuery.maybeOf(navigator!.context)?.disableAnimations ?? false);

  // The incoming half of the timeline, after the outgoing page has left.
  // The outgoing half: this page receding under whatever lands on top.
  static final Animatable<double> _enter = CurveTween(
    curve: const Interval(0.30, 1.0, curve: ShongjogTheme.curveEmphasis),
  );
  static final Animatable<double> _exit = CurveTween(
    curve: const Interval(0.0, 0.30, curve: ShongjogTheme.curveEmphasis),
  );
  static final Animatable<double> _scaleUp =
      Tween<double>(begin: 0.92, end: 1.0).chain(_enter);
  static final Animatable<double> _scaleDown =
      Tween<double>(begin: 1.0, end: 0.92).chain(_exit);

  /// Each route owns its own half: `animation` when this page is incoming,
  /// `secondaryAnimation` when the next page pushes on top of this one.
  /// Pops replay the same halves in reverse, so back navigation mirrors
  /// forward navigation.
  static Widget _fadeThrough(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Same check the emergency sheet uses — pass the page through untouched.
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return child;
    }
    return FadeTransition(
      // Fade in from transparent (this page entering).
      opacity: animation.drive(_enter),
      child: FadeTransition(
        // Fade toward transparent (a page landing on top of this one).
        opacity: ReverseAnimation(secondaryAnimation.drive(_exit)),
        child: ScaleTransition(
          // Scale up from 92% (entering)…
          scale: animation.drive(_scaleUp),
          child: ScaleTransition(
            // …while shrinking toward 92% when superseded.
            scale: secondaryAnimation.drive(_scaleDown),
            child: child,
          ),
        ),
      ),
    );
  }
}

