import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../../app/main_shell.dart';
import '../../l10n/app_localizations.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/admin_broadcast_service.dart';
import '../../core/connectivity_provider.dart';
import '../../core/device_capability.dart';
import '../../core/haptics.dart';
import '../../core/model_manager.dart';
import '../../core/threat_state_service.dart';
import '../../main.dart';
import '../alerts/alert_controller.dart';
import '../profile/profile_screen.dart';
import '../household/household_card.dart';
import '../readiness/readiness_card.dart';
import '../voice/tts_service.dart';
import '../weather/weather_card.dart';
import 'air_quality_card.dart';
import 'crisis_mode.dart';
import 'live_hazards_card.dart';
import 'marine_card.dart';
import 'threat_adapters.dart';
import 'threat_banner.dart';
import '../../core/bangla_numerals.dart';

/// Home tab — the Cockpit (master plan PHASE 1): context-first
/// dashboard at peace, banner strip at watch/warning, three giant
/// targets at crisis.
///
/// peace layout: status strip → weather card (today + 3-day strip) →
/// live hazards → marine card → air quality → 2-up emergency triad
/// (triage / safety; 999 lives in the AppBar now) → tip. In peace
/// this is exactly the pre-Cockpit home — familiarity is the
/// anti-panic feature, so peace must never visually change.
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
                      ? CrisisMode(
                          key: const ValueKey('cockpit-crisis'),
                          onNavigateToTab: onNavigateToTab,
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

// ════════════════════════════════════════════════════════════════
//  Home dashboard — the peace surface (+ banner at watch/warning)
// ════════════════════════════════════════════════════════════════

/// Today's dashboard. At peace this is byte-for-byte the familiar
/// home; at watch/warning a banner strip fades in directly under the
/// status strip. Crisis never reaches this widget — the top-level
/// switcher has already swapped the whole body.
class _HomeDashboard extends StatelessWidget {
  const _HomeDashboard({super.key, required this.level});

  final ThreatLevel level;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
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
        // ── Household card ("আমার পরিবার") sits ABOVE the environment
        //   cards: the home is organized people-first, context-second —
        //   the household graph is the app's daily-return anchor, so it
        //   earns the first scroll position after the threat banner.
        const HouseholdCard(),
        const SizedBox(height: 8),
        // ── Seasonal readiness: the seasonal/episodic retention loop.
        //   A progress ring, not a daily streak — there is no daily payoff
        //   in an emergency app, and streak death causes abandonment.
        const ReadinessCard(),
        const SizedBox(height: 8),
        // ── Weather card sits at the top: today's weather + 3-day strip.
        //   Optional network feature — degrades to a tap-to-load affordance.
        const WeatherCard(),
        const SizedBox(height: 8),
        const LiveHazardsCard(),
        const SizedBox(height: 8),
        _OfflineMessageTile(),
        const SizedBox(height: 8),
        const MarineCard(),
        const SizedBox(height: 8),
        // ── Air quality (PM2.5) — same optional-network contract as
        //   weather/marine: collapses when offline.
        const AirQualityCard(),
        const SizedBox(height: 8),
        // ── 2 emergency tiles (cards / shelter). The 999 entry point
        //   lives in the AppBar pill — always reachable while scrolling.
        _EmergencyTriad(),
        const SizedBox(height: 12),
        _TipCard(),
      ],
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
    super.dispose();
  }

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
              leading: isOnline
                  ? _LiveDot(color: cs.primary)
                  : _OfflineDot(color: cs.primary),
              label: onlineLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// Static dot used when the device is online — solid, no pulse. Keeps the
/// strip calm when nothing is wrong.
class _LiveDot extends StatelessWidget {
  final Color color;
  const _LiveDot({required this.color});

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

class _OfflineDot extends StatefulWidget {
  final Color color;
  const _OfflineDot({required this.color});

  @override
  State<_OfflineDot> createState() => _OfflineDotState();
}

class _OfflineDotState extends State<_OfflineDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      // Respect the system reduced-motion preference. The dot rests at
      // the dim end of its breathing range — only the pulsing stops.
      if (!MediaQuery.of(context).disableAnimations) {
        _c.repeat(reverse: true);
      }
      _started = true;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      // WHY: without this boundary the pulse repaints the whole status
      // strip — the ListView only isolates the strip as one child.
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          return Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: 0.5 + 0.5 * _c.value),
              shape: BoxShape.circle,
            ),
          );
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Emergency triad — 2-up tiles (999 moved to AppBar pill)
// ════════════════════════════════════════════════════════════════

class _EmergencyTriad extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _TriageTile(
                  onTap: () => pushNamedSafe(context, AppRoutes.triage),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SafeBeaconTile(
                  onTap: () => pushNamedSafe(context, AppRoutes.safeBeacon),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DirectoryTile(
          onTap: () => pushNamedSafe(context, AppRoutes.directory),
        ),
      ],
    );
  }
}

class _DirectoryTile extends StatelessWidget {
  final VoidCallback onTap;
  const _DirectoryTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // main_shell pattern (audit F13): the label names the tile AND its
    // destination; [ExcludeSemantics] keeps TalkBack from reading the
    // visible title + subtitle twice. The [InkWell] still handles sighted
    // taps — [Semantics.onTap] alone would not.
    return Semantics(
      button: true,
      enabled: true,
      label: '${l10n.emergencyNumbers} — ${l10n.emergencyDirectoryDesc}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
            child: Container(
              decoration: ShongjogTheme.cardDecoration(context),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.contact_phone_rounded,
                      color: cs.primary, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.emergencyNumbers,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.emergencyDirectoryDesc,
                          style: TextStyle(
                            fontSize: 14,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SafeBeaconTile extends StatelessWidget {
  final VoidCallback onTap;
  const _SafeBeaconTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      enabled: true,
      label: '${l10n.imSafe} — ${l10n.imSafeDesc}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              decoration: BoxDecoration(
                color: cs.tertiaryContainer,
                borderRadius: BorderRadius.circular(ShongjogTheme.radius),
                border: Border.all(color: cs.tertiary, width: 1),
              ),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded,
                      color: cs.onTertiaryContainer, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.imSafe,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: cs.onTertiaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.imSafeDesc,
                          style: TextStyle(
                            fontSize: 14,
                            color:
                                cs.onTertiaryContainer.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: cs.onTertiaryContainer),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  Tip card — daily rotating disaster-preparedness tip
// ══════════════════════════════════════════════════════════════

class _TipCard extends StatelessWidget {
  const _TipCard();

  /// The rotating tips, in the user's own language.
  ///
  /// These were a `static const` list of Bangla literals, rendered under a
  /// *localized* "Today's tip" heading — so an English-locale user got an
  /// English title above a Bangla paragraph, on the most-viewed card of the
  /// most-viewed screen. Reading them from [AppLocalizations] is what makes
  /// the card actually bilingual.
  ///
  /// Built per-call rather than cached: it is 19 string lookups against an
  /// already-loaded table, once per build of one small card.
  static List<String> _tipsFor(AppLocalizations l10n) => [
        l10n.homeTip1, l10n.homeTip2, l10n.homeTip3, l10n.homeTip4,
        l10n.homeTip5, l10n.homeTip6, l10n.homeTip7, l10n.homeTip8,
        l10n.homeTip9, l10n.homeTip10, l10n.homeTip11, l10n.homeTip12,
        l10n.homeTip13, l10n.homeTip14, l10n.homeTip15, l10n.homeTip16,
        l10n.homeTip17, l10n.homeTip18, l10n.homeTip19,
      ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final tips = _tipsFor(l10n);
    final tipIndex = DateTime.now().day % tips.length;
    // One named node for the card ("আজকের পরামর্শ") with the tip body
    // merged into it. The heading text itself is excluded so TalkBack
    // does not read the same words twice.
    return Semantics(
      container: true,
      label: l10n.todaysTip,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(ShongjogTheme.radius),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.14),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
              ),
              child: Icon(Icons.lightbulb_rounded,
                  color: cs.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      l10n.todaysTip,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tips[tipIndex],
                    style: TextStyle(
                      fontSize: ShongjogTheme.bodyFloor,
                      height: 1.5,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TriageTile extends StatelessWidget {
  final VoidCallback onTap;
  const _TriageTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      enabled: true,
      label: '${l10n.triageWizard} — ${l10n.homePromoCardsSubtitle}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              decoration: BoxDecoration(
                color: cs.errorContainer,
                borderRadius: BorderRadius.circular(ShongjogTheme.radius),
                border: Border.all(color: cs.error, width: 1),
              ),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.medical_services_rounded,
                      color: cs.onErrorContainer, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.triageWizard,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: cs.onErrorContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.homePromoCardsSubtitle,
                          style: TextStyle(
                            fontSize: 14,
                            color: cs.onErrorContainer.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: cs.onErrorContainer),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


// ════════════════════════════════════════════════════════════════
//  Offline message tile — Bluetooth mesh P2P
// ════════════════════════════════════════════════════════════════

class _OfflineMessageTile extends StatefulWidget {
  @override
  State<_OfflineMessageTile> createState() => _OfflineMessageTileState();
}

class _OfflineMessageTileState extends State<_OfflineMessageTile> with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;
  late final Animation<double> _glowAnimation;
  bool _glowStarted = false;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _glowAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_glowStarted) {
      // Respect the system reduced-motion preference (design.md §5.5:
      // reduced motion is mandatory — ambient glow becomes static
      // fill). With animations disabled the tile renders its resting
      // state — plain card border, no glow — and the controller never
      // ticks. Same pattern as _OfflineDot above.
      if (!MediaQuery.of(context).disableAnimations) {
        _glowController.repeat(reverse: true);
      }
      _glowStarted = true;
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // main_shell pattern (audit F13): named + destination label, and the
    // inner [InkWell] keeps handling sighted taps.
    return Semantics(
      button: true,
      enabled: true,
      label: '${l10n.offlineMessage} — ${l10n.offlineMessageDesc}',
      onTap: () {
        HapticService.lightTap();
        pushNamedSafe(context, AppRoutes.meshRadar);
      },
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _glowAnimation,
          builder: (context, child) {
            final baseDecoration = ShongjogTheme.cardDecoration(context);
            return Container(
              decoration: BoxDecoration(
                color: baseDecoration.color,
                borderRadius: BorderRadius.circular(ShongjogTheme.radius),
                boxShadow: [
                  if (baseDecoration.boxShadow != null)
                    ...baseDecoration.boxShadow!,
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.3 * _glowAnimation.value),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
                border: Border.all(
                  color: cs.primary
                      .withValues(alpha: 0.2 + 0.4 * _glowAnimation.value),
                  width: 1.5,
                ),
              ),
              // The static content rides in its own layer, so each glow
              // frame re-records only the border/shadow decoration — not the
              // tile's text and icons. (The ListView's per-child boundary
              // already keeps that repaint off the rest of the screen.)
              child: RepaintBoundary(child: child),
            );
          },
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HapticService.lightTap();
                pushNamedSafe(context, AppRoutes.meshRadar);
              },
              borderRadius: BorderRadius.circular(ShongjogTheme.radius),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: ShongjogTheme.iconBadge(context),
                      child: Icon(Icons.wifi_tethering_rounded,
                          color: cs.primary, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.offlineMessage,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.offlineMessageDesc,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded,
                        color: cs.onSurfaceVariant, size: 22),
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

/// Tiny helper: re-export the [MainShell] tab-jump API under a stable
/// name so feature screens don't have to import the shell widget directly.
abstract class MainShellRoute {
  static void goTo(BuildContext context, int tab) =>
      MainShell.goToTab(context, tab);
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


