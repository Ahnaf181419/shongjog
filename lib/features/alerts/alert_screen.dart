// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bangla_numerals.dart';
import '../../core/haptics.dart';
import '../../core/threat_state_service.dart';
import '../../l10n/app_localizations.dart';
import '../home/nearest_shelter_line.dart';
import '../places/my_places.dart';
import '../voice/tts_service.dart';
import '../warnings/cap_alert.dart';
import '../warnings/warning_check.dart';
import '../warnings/warning_screen.dart';

/// The app's siren (master plan PHASE 3.1): the full-screen alert that
/// takes over when the threat level RISES to warning or crisis.
///
/// Every rule here is a trust rule, not a styling rule:
///
///   * an alert without an action is noise — the three crisis-mode
///     actions are always on screen, with the same routes, tones and
///     haptics the user already knows (familiarity is the anti-panic
///     feature);
///   * provenance is never invented — the source/time line renders only
///     when a source is known, otherwise the severity label stands alone;
///   * no countdown, no auto-dismiss (design.md §2): the user leaves
///     when they are ready;
///   * 72dp action rows, not the 48dp floor — this is the wet-hands,
///     shaking-hands surface;
///   * audio is opt-in (`pref_auto_read`), never on screen open.
class AlertScreen extends StatefulWidget {
  const AlertScreen({
    super.key,
    required this.level,
    this.source,
    this.raisedAt,
    this.onNavigateToTab,
  });

  /// The level that triggered the rise. `warning` or `crisis` — anything
  /// lower renders the warning copy rather than an empty screen.
  final ThreatLevel level;

  /// Feed that caused the rise (GDACS / USGS / EONET …). When null, the
  /// screen reads the driving signal from [threatStateService].
  final String? source;

  /// Time of the report from [source].
  final DateTime? raisedAt;

  /// The MainShell tab-jump handle, same one [CrisisMode] gets — target 4
  /// is the shelter tab. Null in tests / when hosted without a shell.
  final ValueChanged<int>? onNavigateToTab;

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> {
  /// One TTS engine for the alert voice, configured lazily on the first
  /// actual announcement — the cockpit listener's pattern.
  static final TtsService _tts = TtsService();

  // Read once: the line must keep naming what raised THIS alert, even if a
  // refresh behind the screen changes the driving signal.
  late final String? _source = widget.source ?? threatStateService.source;
  late final DateTime? _raisedAt = widget.source != null
      ? widget.raisedAt
      : threatStateService.sourceTime;

  @override
  void initState() {
    super.initState();
    // An incoming danger signal gets the reserved ALERT pattern — not the
    // strongest one: the strongest is reserved for a confirmed SOS, so it
    // keeps its meaning (importance-frequency rule).
    unawaited(HapticService.alertIncoming());
    // Announce after the first frame — an inherited widget must never be
    // read from initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_announce(AppLocalizations.of(context)));
    });
  }

  bool get _official => _source == HazardSource.bmd.label;

  Future<void> _announce(AppLocalizations l10n) async {
    String? headline;
    if (_official) {
      final mine = await MyPlacesBuilder.load(l10n.localeName);
      final alert = mine.warnings().mine.firstOrNull;
      if (alert != null) headline = headlineOf(alert, l10n.localeName).text;
      if (!mounted) return;
    }
    await _speakIfAutoRead([
      _banner(l10n),
      ?headline,
      l10n.crisisActionShelter,
      l10n.crisisActionImSafe,
      l10n.crisisActionHelp,
    ].join('. '));
  }

  @override
  void dispose() {
    // A dismissed alert must stop talking.
    _tts.stop().catchError((Object _) {});
    super.dispose();
  }

  /// Auto-read is opt-in and never fires on screen open (design.md §2).
  /// The gate is copied from the cockpit listener: read the pref, default
  /// false, speak only when opted in — fire-and-forget, never surfaces.
  Future<void> _speakIfAutoRead(String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // The warning check reads an official danger itself; two voices at once
      // would cut each other off.
      final alreadyRead = _official &&
          widget.level == ThreatLevel.crisis &&
          (prefs.getBool(speakDangerKey) ?? true);
      if (!alreadyRead && (prefs.getBool('pref_auto_read') ?? false)) {
        await _tts.speak(text);
      }
    } catch (e) {
      debugPrint('[Alert] TTS announce failed: $e');
    }
  }

  String _banner(AppLocalizations l10n) =>
      widget.level == ThreatLevel.crisis
          ? l10n.threatBannerCrisis
          : l10n.threatBannerWarning;

  /// Source + time. Never fabricated: with no source there is no line at
  /// all, and the severity label carries the whole message.
  String _provenance(AppLocalizations l10n) {
    final line = l10n.answerSourceWith(_source!);
    final at = _raisedAt;
    if (at == null) return line;
    final age = DateTime.now().difference(at);
    if (age.inMinutes < 1) return '$line · ${l10n.justNow}';
    if (age.inHours < 1) {
      return '$line · ${l10n.minutesAgo(numberForLocale(age.inMinutes, l10n.localeName))}';
    }
    return '$line · ${l10n.hoursAgo(numberForLocale(age.inHours, l10n.localeName))}';
  }

  /// The sender's own headline, under the app's one-line summary.
  List<Widget> _officialHeadline(CapAlert alert) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final headline = headlineOf(alert, l10n.localeName);
    return [
      const SizedBox(height: ShongjogTheme.space3),
      if (headline.other)
        Text(l10n.warnOtherLanguage, style: text.bodySmall),
      Text(headline.text, style: text.titleLarge),
    ];
  }

  /// What the sender says to do, and the way to the whole warning. Below the
  /// three actions: it can be long, and they must not leave the screen.
  List<Widget> _officialInstruction(CapAlert alert) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final instruction =
        wordsOf(alert, l10n.localeName, (t) => t.instruction);
    return [
      const SizedBox(height: ShongjogTheme.space4),
      if (instruction.text.isNotEmpty) ...[
        Text(l10n.warnInstruction, style: text.titleMedium),
        if (instruction.other)
          Text(l10n.warnOtherLanguage, style: text.bodySmall),
        Text(instruction.text, style: text.bodyLarge),
        const SizedBox(height: ShongjogTheme.space3),
      ],
      OutlinedButton.icon(
        onPressed: () => openWarning(context, alert.id),
        icon: const Icon(Icons.campaign_rounded),
        label: Text(l10n.warnOpen),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => _official
      ? MyPlacesBuilder(
          builder: (context, mine) =>
              _screen(context, mine?.warnings().mine.firstOrNull))
      : _screen(context, null);

  Widget _screen(BuildContext context, CapAlert? alert) {
    final l10n = AppLocalizations.of(context);
    final isCrisis = widget.level == ThreatLevel.crisis;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: l10n.emergencyCloseTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isCrisis ? l10n.threatLevelCrisis : l10n.threatLevelWarning,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ShongjogTheme.toneInk(context, SemanticTone.danger),
                ),
              ),
              const SizedBox(height: ShongjogTheme.space2),
              Text(
                _banner(l10n),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: ShongjogTheme.body(context),
                ),
              ),
              if (alert != null) ..._officialHeadline(alert),
              const SizedBox(height: ShongjogTheme.space5),
              Text(
                l10n.crisisTapToAct,
                style: TextStyle(
                  fontSize: 14,
                  color: ShongjogTheme.bodySecondary(context),
                ),
              ),
              const SizedBox(height: ShongjogTheme.space3),
              _AlertAction(
                number: 1,
                label: l10n.crisisActionShelter,
                icon: Icons.night_shelter_rounded,
                tone: SemanticTone.info,
                onTap: () {
                  HapticService.mediumTap();
                  // The shelter map is a shell TAB, not a route — the
                  // alert has to come down before the shell can show it.
                  Navigator.of(context).pop();
                  widget.onNavigateToTab?.call(AppTab.shelter);
                },
              ),
              const SizedBox(height: ShongjogTheme.space3),
              _AlertAction(
                number: 2,
                label: l10n.crisisActionImSafe,
                icon: Icons.shield_rounded,
                tone: SemanticTone.success,
                onTap: () {
                  HapticService.success();
                  pushNamedSafe(context, AppRoutes.safeBeacon);
                },
              ),
              const SizedBox(height: ShongjogTheme.space3),
              _AlertAction(
                number: 3,
                label: l10n.crisisActionHelp,
                icon: Icons.phone_in_talk_rounded,
                tone: SemanticTone.danger,
                onTap: () {
                  // Asking for help IS the emergency-confirmed event.
                  HapticService.strong();
                  pushNamedSafe(context, AppRoutes.emergencyContacts);
                },
              ),
              if (alert != null) ..._officialInstruction(alert),
              const SizedBox(height: ShongjogTheme.space4),
              // The same shelter line CrisisMode shows.
              NearestShelterLine(
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: ShongjogTheme.bodySecondary(context),
                ),
              ),
              if (_source != null) ...[
                const SizedBox(height: ShongjogTheme.space3),
                Text(
                  _provenance(l10n),
                  style: TextStyle(
                    fontSize: 14,
                    color: ShongjogTheme.bodySecondary(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One numbered "what to do now" row. Minimum height 72dp — half again
/// the 48dp floor — because the user may be wet, cold, or shaking. No
/// maxLines: at accessibility text scales the row grows, it never
/// truncates the one word a frightened user must be able to read.
class _AlertAction extends StatelessWidget {
  const _AlertAction({
    required this.number,
    required this.label,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  final int number;
  final String label;
  final IconData icon;
  final SemanticTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: ShongjogTheme.cardSurface(context),
      borderRadius: BorderRadius.circular(ShongjogTheme.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(
            horizontal: ShongjogTheme.space4,
            vertical: ShongjogTheme.space3,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: ShongjogTheme.toneChip(context, tone),
                child: Text(
                  numberForLocale(number, l10n.localeName),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: ShongjogTheme.toneInk(context, tone),
                  ),
                ),
              ),
              const SizedBox(width: ShongjogTheme.space3),
              Icon(icon, size: 28, color: ShongjogTheme.toneFill(context, tone)),
              const SizedBox(width: ShongjogTheme.space3),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: ShongjogTheme.body(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
