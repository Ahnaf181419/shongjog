import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/admin_broadcast_service.dart';
import '../../core/connectivity_provider.dart';
import '../../core/device_capability.dart';
import '../../core/model_manager.dart';
import '../../core/threat_state_service.dart';
import '../../main.dart';
import '../alerts/alert_controller.dart';
import '../emergency/emergency_sheet.dart';
import '../profile/profile_screen.dart';
import '../household/household_card.dart';
import '../places/my_places.dart';
import '../places/places_store.dart';
import '../privacy/online_choice_screen.dart';
import '../voice/tts_service.dart';
import '../warnings/warning_screen.dart';
import 'crisis_mode.dart';
import 'threat_adapters.dart';
import 'threat_banner.dart';
import 'today.dart';
import '../../core/bangla_numerals.dart';

/// Home tab: status, three big actions, the family, today.
///
/// At watch and warning a banner joins the status; at crisis the whole body
/// becomes [CrisisMode]. In peace it must stay familiar: that is what keeps
/// people from hunting around under stress.
///
/// Per AGENTS.md, the 999 entry point is always reachable via the
/// persistent AppBar pill, even when the body content scrolls past.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.onNavigateToTab});

  /// Lets Home switch the bottom-nav tab (e.g. hero → AI tab).
  final ValueChanged<int>? onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const _ProfileTitle(),
        actions: [
          _EmergencyCallPill(),
          const SizedBox(width: 4),
          const _NotificationBell(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: AppLocalizations.of(context).settingsTitle,
            // Icon-only button: the tooltip is a tooltip, not a name —
            // the semantic label is what TalkBack reads.
            icon: Icon(
              Icons.settings_rounded,
              semanticLabel: AppLocalizations.of(context).settingsTitle,
            ),
            onPressed: () => pushNamedSafe(context, AppRoutes.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          _ModelDownloadBanner(),
          _DownloadCompletionListener(),
          // Invisible driver: feeds the Cockpit and announces rises.
          const _ThreatCockpitListener(),
          Expanded(
            // The whole home surface reorganises around the threat
            // level: dashboard at peace/watch/warning, crisis targets
            // at crisis. Fade only, durBase, interruptible — never
            // slide-in-your-face (design.md §1).
            child: ListenableBuilder(
              listenable: threatStateService,
              builder: (context, _) {
                final level = threatStateService.level;
                return AnimatedSwitcher(
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : ShongjogTheme.durBase,
                  child: level == ThreatLevel.crisis
                      ? Column(
                          key: const ValueKey('cockpit-crisis'),
                          children: [
                            const _CrisisWarning(),
                            Expanded(
                              child:
                                  CrisisMode(onNavigateToTab: onNavigateToTab),
                            ),
                          ],
                        )
                      : _HomeDashboard(
                          key: const ValueKey('cockpit-dashboard'),
                          level: level,
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The official words behind a crisis, kept to two lines so that the three
/// big targets stay in reach. Nothing when BMD has no warning for this person.
class _CrisisWarning extends StatelessWidget {
  const _CrisisWarning();

  @override
  Widget build(BuildContext context) => MyPlacesBuilder(
        builder: (context, mine) {
          final worst = mine?.warnings().mine.firstOrNull;
          if (worst == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: WarningTile(worst, mine!, brief: true),
          );
        },
      );
}

// ════════════════════════════════════════════════════════════════
//  Home dashboard — the peace surface (+ banner at watch/warning)
// ════════════════════════════════════════════════════════════════

/// The dashboard. At watch/warning a banner strip fades in directly under the
/// status strip. Crisis never reaches this widget — the top-level
/// switcher has already swapped the whole body.
class _HomeDashboard extends StatelessWidget {
  const _HomeDashboard({super.key, required this.level});

  final ThreatLevel level;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _StatusStrip(),
        const SizedBox(height: 10),
        // ── Threat banner (watch/warning only). Peace renders nothing
        //   here — the zero-size child keeps the layout identical.
        AnimatedSwitcher(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : ShongjogTheme.durBase,
          child: level == ThreatLevel.peace
              ? const SizedBox.shrink(key: ValueKey('no-threat-banner'))
              : ThreatBanner(
                  key: ValueKey('threat-banner-$level'),
                  level: level,
                ),
        ),
        if (level != ThreatLevel.peace) const SizedBox(height: 8),
        const _MainActions(),
        const SizedBox(height: ShongjogTheme.space3),
        const HouseholdCard(showCheckIn: false),
        const SizedBox(height: ShongjogTheme.space3),
        // Not while there is a warning to read.
        if (level == ThreatLevel.peace) const OnlineChoiceCard(),
        const TodayCard(),
      ],
    );
  }
}

/// The three things a frightened person needs, big and first.
class _MainActions extends StatelessWidget {
  const _MainActions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space2,
        children: [
          _BigAction(
            icon: Icons.phone_in_talk_rounded,
            label: l10n.homeCall999,
            tone: SemanticTone.danger,
            onTap: () => EmergencySheet.show(context),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: checkInRunning,
            builder: (context, sending, _) => _BigAction(
              icon: Icons.check_circle_rounded,
              label: l10n.crisisActionImSafe,
              hint: l10n.householdSetupDesc,
              tone: SemanticTone.success,
              busy: sending,
              onTap: () => checkInFamily(context, setUpIfNobody: true),
            ),
          ),
          _BigAction(
            icon: Icons.medical_services_rounded,
            label: l10n.homeWhatToDo,
            hint: l10n.helpWhatHappenedDesc,
            tone: SemanticTone.info,
            onTap: () => pushNamedSafe(context, AppRoutes.triage),
          ),
        ],
      ),
    );
  }
}

class _BigAction extends StatelessWidget {
  const _BigAction({
    required this.icon,
    required this.label,
    required this.tone,
    required this.onTap,
    this.hint,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final SemanticTone tone;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = ShongjogTheme.onToneFill(context, tone);
    return Expanded(
      child: AppCard(
        color: ShongjogTheme.toneFill(context, tone),
        padding: const EdgeInsets.symmetric(
            horizontal: ShongjogTheme.space2, vertical: ShongjogTheme.space3),
        semanticsLabel: hint == null ? label : '$label — $hint',
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: ShongjogTheme.space2,
            children: [
              SizedBox.square(
                dimension: 32,
                child: busy
                    ? CircularProgressIndicator(strokeWidth: 3, color: fg)
                    : Icon(icon, size: 32, color: fg),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: fg, height: 1.25),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Threat cockpit listener — feed wiring + voice announce
// ════════════════════════════════════════════════════════════════

/// Invisible widget that keeps the Cockpit alive while Home is
/// mounted:
///
///  - on mount (post-frame), whenever the network returns, every 15
///    minutes in the foreground, and on resume, it runs one fetch pass
///    through [updateThreatState], so `threatStateService` reflects
///    real feeds and weather.
///  - when the level RISES, it speaks the banner text over TTS, gated
///    on `pref_auto_read` exactly the way chat/triage gate it
///    (app.dart's TriageTtsBridge: read the pref, default false,
///    speak only when opted in). Fire-and-forget and wrapped in
///    try/catch — a TTS failure must never surface in the UI, let
///    alone block layout. De-escalation stays silent: a calmer screen
///    needs no alarm.
class _ThreatCockpitListener extends StatefulWidget {
  const _ThreatCockpitListener();

  @override
  State<_ThreatCockpitListener> createState() =>
      _ThreatCockpitListenerState();
}

class _ThreatCockpitListenerState extends State<_ThreatCockpitListener> {
  /// One TTS engine for the cockpit voice, configured lazily on the
  /// first actual announcement.
  static final TtsService _tts = TtsService();

  ThreatLevel _previous = ThreatLevel.peace;
  bool _wasOnline = false;

  static const _refreshEvery = Duration(minutes: 15);

  /// Hopping between apps must not refetch every time on a paid data plan.
  static const _resumeGap = Duration(minutes: 2);

  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;
  bool _refreshing = false;
  DateTime? _lastRefresh;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_refreshEvery, (_) {
      // Null until the platform reports a state, i.e. just launched.
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) {
        _refreshThreat();
      }
    });
    _lifecycle = AppLifecycleListener(onResume: () {
      final last = _lastRefresh;
      if (last == null || DateTime.now().difference(last) > _resumeGap) {
        _refreshThreat();
      }
    });
    _previous = threatStateService.level;
    _wasOnline = connectivityProvider.isOnline;
    threatStateService.addListener(_onThreatChanged);
    connectivityProvider.addListener(_onConnectivityChanged);
    PlacesStore.changes.addListener(_onPlacesChanged);
    // Defer the fetch pass so the first paint completes before I/O —
    // same pattern as the weather card.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshThreat());
  }

  @override
  void dispose() {
    _timer.cancel();
    _lifecycle.dispose();
    threatStateService.removeListener(_onThreatChanged);
    connectivityProvider.removeListener(_onConnectivityChanged);
    PlacesStore.changes.removeListener(_onPlacesChanged);
    super.dispose();
  }

  /// A new place may lie inside a warning this phone already holds. Judge the
  /// kept answers again; no need to download them.
  void _onPlacesChanged() => unawaited(updateThreatState(isOnline: false));

  /// Auto-refresh when the network returns — the cards' trigger.
  void _onConnectivityChanged() {
    final now = connectivityProvider.isOnline;
    if (now && !_wasOnline) _refreshThreat();
    _wasOnline = now;
  }

  Future<void> _refreshThreat() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final isOnline = connectivityProvider.isOnline;
      if (isOnline) _lastRefresh = DateTime.now();
      await updateThreatState(isOnline: isOnline);
    } finally {
      _refreshing = false;
    }
  }

  void _onThreatChanged() {
    if (!mounted) return;
    final level = threatStateService.level;
    final rose = level.index > _previous.index;
    _previous = level;
    if (!rose) return;
    // Already announced before the app was restarted.
    if (AlertController.seenInEarlierRun(level, DateTime.now())) return;
    // Resolve the announcement text BEFORE any await — never use
    // context across an async gap.
    final l10n = AppLocalizations.of(context);
    final text = switch (level) {
      ThreatLevel.watch => l10n.threatBannerWatch,
      ThreatLevel.warning => l10n.threatBannerWarning,
      ThreatLevel.crisis => l10n.threatBannerCrisis,
      ThreatLevel.peace => '',
    };
    if (text.isEmpty) return;
    unawaited(_speakIfAutoRead(text));
  }

  Future<void> _speakIfAutoRead(String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('pref_auto_read') ?? false) {
        await _tts.speak(text);
      }
    } catch (e) {
      debugPrint('[Cockpit] TTS announce failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// ════════════════════════════════════════════════════════════════
//  AppBar title — profile avatar + name, tap to edit
// ════════════════════════════════════════════════════════════════

class _ProfileTitle extends StatefulWidget {
  const _ProfileTitle();

  @override
  State<_ProfileTitle> createState() => _ProfileTitleState();
}

class _ProfileTitleState extends State<_ProfileTitle> {
  UserProfileData _profile = UserProfileData.empty;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await UserProfileData.load();
    if (mounted) setState(() => _profile = profile);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPhoto = _profile.hasPhoto;
    final l10n = AppLocalizations.of(context);
    // The AppBar title is a tap target that opens the profile screen.
    // Without a name set it renders only an avatar icon — an unlabelled
    // button. The label names it and says where it goes.
    final label = _profile.name.isNotEmpty
        ? '${_profile.name} — ${l10n.profileTitle}'
        : l10n.profileTitle;

    return Semantics(
      button: true,
      enabled: true,
      label: label,
      onTap: () async {
        await pushNamedSafe(context, AppRoutes.profile);
        if (mounted) {
          final updated = await UserProfileData.load();
          if (mounted) setState(() => _profile = updated);
        }
      },
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: () async {
            await pushNamedSafe(context, AppRoutes.profile);
            if (mounted) {
              final updated = await UserProfileData.load();
              if (mounted) setState(() => _profile = updated);
            }
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cs.primary.withValues(alpha: 0.12),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: ClipOval(
                  child: hasPhoto
                      ? Image.file(
                          File(_profile.photoPath!),
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                        )
                      : Center(
                          child: _profile.initial.isNotEmpty
                              ? Text(
                                  _profile.initial,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                                )
                              : Icon(
                                  Icons.person_rounded,
                                  size: 18,
                                  color: cs.primary.withValues(alpha: 0.6),
                                ),
                        ),
                ),
              ),
              if (_profile.name.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _profile.name,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFamily: ShongjogTheme.fontFamily,
                      fontFamilyFallback: ShongjogTheme.fontFallback,
                      color: cs.onSurface,
                    ),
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

// ════════════════════════════════════════════════════════════════
//  AppBar pill — persistent 999 shortcut
// ════════════════════════════════════════════════════════════════

/// Compact red pill that sits in the AppBar left of the settings icon.
/// Routes to [AppRoutes.emergencyContacts] (not a direct dial — the
/// contacts screen surfaces 999, 16163, and named personal contacts).
class _EmergencyCallPill extends StatelessWidget {
  const _EmergencyCallPill();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // main_shell pattern (audit F13): [Semantics.onTap] alone is
    // accessibility-only, so the inner [InkWell] keeps handling sighted
    // taps. [ExcludeSemantics] stops TalkBack reading the visible word
    // twice — the label below replaces it and adds the destination.
    return Semantics(
      button: true,
      enabled: true,
      label: '${l10n.emergencyCall} — ${l10n.emergencyContacts}: '
          '${l10n.emergencyContactsDesc}',
      onTap: () => pushNamedSafe(context, AppRoutes.emergencyContacts),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => pushNamedSafe(context, AppRoutes.emergencyContacts),
              borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: ShongjogTheme.emergencyPill(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.phone_in_talk_rounded,
                      size: 16,
                      color: cs.onError,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l10n.emergencyCall,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: cs.onError,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  AppBar notification bell — unread badge
// ════════════════════════════════════════════════════════════════

class _NotificationBell extends StatefulWidget {
  const _NotificationBell();

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell> {

  @override
  void initState() {
    super.initState();
    adminBroadcastService.addListener(_onChange);
  }

  @override
  void dispose() {
    adminBroadcastService.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }


  @override
  Widget build(BuildContext context) {
    final count = adminBroadcastService.unreadCount;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: AppLocalizations.of(context).notificationsTooltip,
          // Icon-only button — the semantic label is the name TalkBack
          // reads (a tooltip is not).
          icon: Icon(
            Icons.notifications_rounded,
            semanticLabel: AppLocalizations.of(context).notificationsTooltip,
          ),
          onPressed: () => pushNamedSafe(context, AppRoutes.notifications),
        ),
        if (count > 0)
          Positioned(
            right: 4,
            top: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                numberForLocale(
                    count, AppLocalizations.of(context).localeName),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onError,
                  height: 1.2,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Status strip — chip row
// ════════════════════════════════════════════════════════════════

class _StatusStrip extends StatefulWidget {
  const _StatusStrip();

  @override
  State<_StatusStrip> createState() => _StatusStripState();
}

class _StatusStripState extends State<_StatusStrip> {
  @override
  void initState() {
    super.initState();
    connectivityProvider.addListener(_onChange);
  }

  @override
  void dispose() {
    connectivityProvider.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isOnline = connectivityProvider.isOnline;
    final onlineLabel = isOnline
        ? AppLocalizations.of(context).statusOnline
        : AppLocalizations.of(context).statusOffline;
    // [ExcludeSemantics] keeps the visible words from being read a second
    // time.
    return Semantics(
      container: true,
      label: onlineLabel,
      child: ExcludeSemantics(
        child: Row(
          children: [
            _StatusChip(
              leading: _Dot(
                  color: isOnline
                      ? cs.primary
                      : ShongjogTheme.bodySecondary(context)),
              label: onlineLabel,
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  const _Dot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final Widget leading;
  final String label;
  const _StatusChip({required this.leading, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShongjogTheme.statusChip(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: cs.onSurface,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Model download banner — thin strip under the AppBar
// ════════════════════════════════════════════════════════════════

/// Visible only while [modelManager] reports a variant downloading.
/// Shows a [LinearProgressIndicator] + Bangla percentage label so the
/// user can track the ~1.87 GB download after leaving Settings.
class _ModelDownloadBanner extends StatelessWidget {
  const _ModelDownloadBanner();


  String _bnPct(BuildContext context, double? progress) {
    if (progress == null) return '';
    return '${numberForLocale((progress * 100).round(), AppLocalizations.of(context).localeName)}%';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: modelManager,
      builder: (context, _) {
        if (!modelManager.isAnyVariantDownloading) {
          return const SizedBox.shrink();
        }
        final progress = modelManager.activeDownloadProgress;
        final cs = Theme.of(context).colorScheme;
        return Material(
          color: cs.primary.withValues(alpha: 0.08),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress ?? 0.0,
                  minHeight: 4,
                  backgroundColor: cs.primary.withValues(alpha: 0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.download_rounded, size: 14, color: cs.primary),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).modelDownloadProgress(
                          _bnPct(context, progress)),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: cs.primary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      AppLocalizations.of(context).modelDownloading,
                      style: TextStyle(
                        fontSize: 14,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Download completion listener — fires snackbar on transition
// ════════════════════════════════════════════════════════════════

/// Invisible widget that watches [modelManager] for the
/// `downloading → not-downloading` transition and fires a snackbar via
/// the global [scaffoldMessengerKey]. Lives in the Home tree so it's
/// mounted whenever the user is on the Home tab.
class _DownloadCompletionListener extends StatefulWidget {
  const _DownloadCompletionListener();

  @override
  State<_DownloadCompletionListener> createState() =>
      _DownloadCompletionListenerState();
}

class _DownloadCompletionListenerState
    extends State<_DownloadCompletionListener> {
  bool _wasDownloading = false;

  @override
  void initState() {
    super.initState();
    modelManager.addListener(_onChange);
    _wasDownloading = modelManager.isAnyVariantDownloading;
  }

  @override
  void dispose() {
    modelManager.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final isDownloading = modelManager.isAnyVariantDownloading;
    if (_wasDownloading && !isDownloading) {
      final messenger = scaffoldMessengerKey.currentState;
      if (messenger != null) {
        final anyReady = ModelVariant.values.any(
          (v) => modelManager.getState(v) == ModelState.ready,
        );
        if (anyReady) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).modelReady),
              duration: Duration(seconds: 4),
            ),
          );
        } else {
          messenger.showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).downloadFailed),
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
    }
    _wasDownloading = isDownloading;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}


