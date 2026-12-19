// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'threat_adapters.dart';

/// THE moment (master plan PHASE 1.2, design.md section 1: calm in
/// crisis). The whole home surface collapses to three giant targets —
/// help / I'm safe / shelter — plus one distance line and nothing
/// else. Complex and unfamiliar tasks collapse first under arousal
/// (Yerkes-Dodson), so the crisis UI only REMOVES: no weather, no
/// feeds, no marine, no tips. Familiarity is the anti-panic feature —
/// the targets reuse routes and tabs the user already knows.
///
/// Targets are the app's largest tap surfaces (min height 96 dp,
/// double the 48 dp floor) because the user may be wet, cold, or
/// shaking; text is the largest type in the app. Haptics are distinct
/// per target and drawn from the documented vocabulary only.
class CrisisMode extends StatelessWidget {
  const CrisisMode({super.key, this.onNavigateToTab});

  /// The MainShell tab-jump handle Home was given; target 4 is the
  /// shelter tab. Null in tests / when Home is hosted without a shell.
  final ValueChanged<int>? onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.crisisModeTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color:
                        ShongjogTheme.toneInk(context, SemanticTone.danger),
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space2),
                Text(
                  l10n.crisisTapToAct,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: ShongjogTheme.bodySecondary(context),
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space5),
                _CrisisTarget(
                  label: l10n.crisisActionHelp,
                  // WHAT it is + WHERE it goes — the visible word alone
                  // ("সাহায্য চাই") tells a screen reader nothing about
                  // the destination.
                  semanticsLabel: '${l10n.crisisActionHelp} — '
                      '${l10n.emergencyContacts}: ${l10n.emergencyContactsDesc}',
                  icon: Icons.phone_in_talk_rounded,
                  tone: SemanticTone.danger,
                  onTap: () {
                    // The strongest reserved signature in the vocabulary:
                    // asking for help IS the emergency-confirmed event.
                    HapticService.strong();
                    pushNamedSafe(context, AppRoutes.emergencyContacts);
                  },
                ),
                const SizedBox(height: ShongjogTheme.space3),
                _CrisisTarget(
                  label: l10n.crisisActionImSafe,
                  semanticsLabel: '${l10n.crisisActionImSafe} — '
                      '${l10n.safetyStatusTitle}: ${l10n.imSafeDesc}',
                  icon: Icons.shield_rounded,
                  tone: SemanticTone.success,
                  onTap: () {
                    HapticService.success();
                    pushNamedSafe(context, AppRoutes.safeBeacon);
                  },
                ),
                const SizedBox(height: ShongjogTheme.space3),
                _CrisisTarget(
                  label: l10n.crisisActionShelter,
                  semanticsLabel: '${l10n.crisisActionShelter} — ${l10n.shelterTitle}',
                  icon: Icons.night_shelter_rounded,
                  tone: SemanticTone.info,
                  onTap: () {
                    HapticService.mediumTap();
                    onNavigateToTab?.call(4);
                  },
                ),
                const SizedBox(height: ShongjogTheme.space5),
                ListenableBuilder(
                  listenable: nearestShelterKm,
                  builder: (context, _) {
                    final km = nearestShelterKm.value;
                    if (km == null) return const SizedBox.shrink();
                    return Text(
                      l10n.crisisNearestShelter(
                        formatShelterDistance(l10n, km),
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ShongjogTheme.bodySecondary(context),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One giant stacked target: solid semantic fill, contrast-correct
/// foreground, icon + the largest type in the app.
class _CrisisTarget extends StatelessWidget {
  const _CrisisTarget({
    required this.label,
    required this.semanticsLabel,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  final String label;

  /// What the target does and where it leads. Announced in place of the
  /// visible word — see the [Semantics] wrapper in [build].
  final String semanticsLabel;
  final IconData icon;
  final SemanticTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // onToneFill picks the measured foreground for a solid fill (ink
    // on green, white on red) instead of defaulting to white.
    final fg = ShongjogTheme.onToneFill(context, tone);
    // The main_shell pattern (audit F13): [Semantics.onTap] alone is
    // accessibility-only (TalkBack double-tap), so the inner [InkWell]
    // keeps handling sighted taps — both surfaces run the same callback.
    // [ExcludeSemantics] drops the visible word so TalkBack announces the
    // richer label once, not twice.
    return Semantics(
      button: true,
      enabled: true,
      label: semanticsLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: ShongjogTheme.toneFill(context, tone),
          borderRadius: BorderRadius.circular(ShongjogTheme.radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 96),
              alignment: Alignment.center,
              padding:
                  const EdgeInsets.symmetric(horizontal: ShongjogTheme.space4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 36, color: fg),
                  const SizedBox(width: ShongjogTheme.space3),
                  // No maxLines/ellipsis: at accessibility text scales the
                  // target grows taller, it never truncates the one word
                  // a frightened user must be able to read.
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
