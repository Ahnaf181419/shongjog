import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/launch_action.dart';
import '../core/local_notification_service.dart';
import '../core/bangla_numerals.dart';
import '../core/pending_chat_prompt.dart';
import '../core/pending_sms_service.dart';
import '../core/threat_state_service.dart';
import '../features/alerts/alert_controller.dart';
import '../features/alerts/alert_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/emergency/sos_session_screen.dart';
import '../features/home/home_screen.dart';
import '../features/help/help_screen.dart';
import '../features/home/today.dart';
import '../features/household/family_screen.dart';
import '../features/household/household_card.dart';
import '../features/medical_card/lock_card.dart';
import '../features/pairing/pairing_screen.dart';
import '../features/warnings/warning_check.dart';
import '../features/warnings/warning_screen.dart';
import 'dart:async';
import '../features/shelter/shelter_map_screen.dart';
import '../l10n/app_localizations.dart';
import '../features/mesh_comm/mesh_call_screen.dart';
import '../features/mesh_comm/mesh_call_service.dart';
import '../features/mesh_comm/mesh_models.dart';
import '../features/mesh_comm/mesh_service.dart';
import 'router.dart';
import 'theme.dart';

/// Root app shell — a [NavigationBar] with 5 tabs. Tabs are lazily built
/// on first selection and kept alive via [Offstage] to preserve state.
/// Settings and Emergency are reached from the Home tab (push routes),
/// not as tabs.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  /// Switch the bottom-nav tab from outside the shell (e.g. a CTA on the
  /// chat empty state wanting to jump to the Help tab). The shell key is
  /// stashed on the topmost [ScaffoldMessenger] ancestor; we look it up by
  /// state type to keep this cheap and explicit.
  static void goToTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_MainShellState>();
    state?._goToTab(index);
  }

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  /// Audit F7 (2026-09-08): a single incoming-call signal triggered
  /// BOTH a heads-up notification AND a direct route push, and tapping
  /// the notification pushed another copy. This flag tracks whether a
  /// call screen is already presenting for a given caller — the second
  /// arrival (or the notification tap) is a no-op.
  String? _activeIncomingCallFromId;

  /// Phase 3.1 — the alert takeover. Same shape as the call guard above:
  /// one alert at a time, cleared when it pops.
  late final AlertController _alerts;
  bool _alertPresented = false;

  StreamSubscription? _connectionSub;
  StreamSubscription? _incomingCallSub;

  @override
  void initState() {
    super.initState();
    // Seed with the level standing right now: a level carried over from a
    // previous session must never re-alarm on launch — only changes
    // while running do.
    _alerts = AlertController(initialLevel: threatStateService.level);
    threatStateService.addListener(_onThreatChanged);
    _connectionSub = meshService.connectionRequests.listen((event) {
      if (!mounted) return;
      _showConnectionDialog(event);
    });
    _incomingCallSub = meshCallService.incomingCallStream.listen((sig) {
      if (!mounted) return;
      _showIncomingCall(sig);
    });
    unawaited(localNotificationService.askPermission());
    unawaited(scheduleWarningCheck());
    pendingSmsService.addListener(_onSmsChange);
    launchAction.addListener(_onLaunchAction);
    launchAction.pairLink.addListener(_onPairLink);
    unawaited(launchAction.start());
    localNotificationService.tappedWarningId.addListener(_openTappedWarning);
    unawaited(localNotificationService.initialize());
    unawaited(LockCard.start());
    // The tap that started the app may already be waiting.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openTappedWarning();
      _onPairLink();
      _onSmsChange();
      unawaited(offerSosSession(context));
    });
  }

  @override
  void dispose() {
    threatStateService.removeListener(_onThreatChanged);
    pendingSmsService.removeListener(_onSmsChange);
    launchAction.removeListener(_onLaunchAction);
    launchAction.pairLink.removeListener(_onPairLink);
    localNotificationService.tappedWarningId.removeListener(_openTappedWarning);
    _connectionSub?.cancel();
    _incomingCallSub?.cancel();
    super.dispose();
  }

  /// A message that waited too long is thrown away. Whoever was promised that
  /// it would go must hear that it did not.
  void _onSmsChange() {
    if (!mounted || pendingSmsService.expired == 0) return;
    final l10n = AppLocalizations.of(context);
    final count =
        numberForLocale(pendingSmsService.takeExpired(), l10n.localeName);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.smsTooOldTitle),
        content: Text(l10n.smsTooOldBody(count)),
        actions: [
          TextButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> _openTappedWarning() async {
    final tapped = localNotificationService.tappedWarningId;
    final id = tapped.value;
    if (id == null || !mounted) return;
    tapped.value = null;
    // Home may only now learn of this same warning. Its alert must not cover
    // the page the person is already reading.
    final was = _alertPresented;
    _alertPresented = true;
    await openWarning(context, id);
    _alertPresented = was;
  }

  /// A family member's code. The page only asks; it checks the link itself.
  void _onPairLink() {
    final link = launchAction.pairLink.value;
    if (link == null || !mounted) return;
    launchAction.pairLink.value = null;
    openPairLink(context, link);
  }

  /// A tap on the home-screen widget or the quick-settings tile.
  Future<void> _onLaunchAction() async {
    final action = launchAction.take();
    if (action == null || !mounted) return;
    if (action == LaunchAction.warnings) {
      await Navigator.push(
          context, AppPageRoute<void>(builder: (_) => const TodayScreen()));
      return;
    }
    // A pocket can press a widget, so nothing goes out without a yes.
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.imOkAskTitle),
        content: Text(l10n.imOkAskBody),
        actions: [
          TextButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.imOkAskSend),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await checkInFamily(context, setUpIfNobody: true);
    }
  }

  void _onThreatChanged() {
    if (!mounted) return;
    final level = threatStateService.level;
    if (!_alerts.shouldAlert(level, DateTime.now())) return;
    // A rise while an alert is already up is recorded but not
    // re-presented — that screen already shows the three actions.
    if (_alertPresented) return;
    _alertPresented = true;

    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        // Reduced motion is mandatory (design.md §5.5): the alert lands
        // instantly instead of sliding in.
        transitionDuration:
            reduceMotion ? Duration.zero : ShongjogTheme.durSlow,
        pageBuilder: (_, _, _) => AlertScreen(
          level: level,
          onNavigateToTab: _goToTab,
        ),
        transitionsBuilder: (_, anim, _, child) =>
            reduceMotion ? child : FadeTransition(opacity: anim, child: child),
      ),
    ).then((_) {
      if (!mounted) return;
      _alertPresented = false;
    });
  }

  void _showConnectionDialog(ConnectionRequestEvent event) {
    final displayName = event.endpointName.startsWith(kMeshPeerPrefix) 
        ? event.endpointName.substring(kMeshPeerPrefix.length) 
        : event.endpointName;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          title: Text(l10n.meshConnectionRequest),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 30,
                child: Icon(Icons.person_rounded, size: 30),
              ),
              SizedBox(height: 16),
              Text(
                l10n.meshWantsToConnect(displayName),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
          actions: [
            TextButton(
              style: ShongjogTheme.dialogAction(),
              onPressed: () {
                meshService.rejectConnection(event.endpointId);
                Navigator.pop(ctx);
              },
              child: Text(l10n.meshReject),
            ),
            FilledButton(
              style: ShongjogTheme.dialogAction(),
              onPressed: () {
                meshService.acceptConnection(event.endpointId);
                Navigator.pop(ctx);
              },
              child: Text(l10n.meshAccept),
            ),
          ],
        );
      },
    );
  }

  void _showIncomingCall(CallSignalMessage sig) {
    final displayName = sig.fromName.startsWith(kMeshPeerPrefix)
        ? sig.fromName.substring(kMeshPeerPrefix.length)
        : sig.fromName;

    // Audit F7 (2026-09-08): dedup. A signal that arrives while we're
    // already showing its call screen should not push another copy,
    // nor should a notification-tap re-stack the route. The flag
    // clears when the call screen pops (disposed lifecycle hook).
    if (_activeIncomingCallFromId == sig.fromId) return;

    // Tactile feedback for the incoming call. The legacy one-shot
    // HapticFeedback.vibrate() was a long buzzy rumble — Android's haptics
    // guidance says a long buzz reads worse than no buzz at all, and it
    // flattens to the same weak thud on cheap actuators. A short
    // medium-tap sequence is distinguishable and respects the
    // importance-frequency rule (the strongest pattern is reserved for a
    // confirmed SOS, not for a ring).
    unawaited(HapticService.alertIncoming());

    _activeIncomingCallFromId = sig.fromId;

    // Show a heads-up notification (visible even when on another page).
    // The notification's onTap is a no-op while the call is active —
    // the screen is already up. We still show the notification so a
    // user who backgrounded the app gets a heads-up.
    final callL10n = AppLocalizations.of(context);
    localNotificationService.showCallNotification(
      callerName: displayName,
      titleOverride: callL10n.meshCallTitle,
      bodyOverride: callL10n.meshCallIncoming(displayName),
      onTap: () {
        // No-op when the call screen is already presenting.
        if (_activeIncomingCallFromId == sig.fromId) return;
        if (!mounted) return;
        _pushCallScreen(sig);
      },
    );

    // Also navigate directly if the app is in the foreground.
    if (mounted) _pushCallScreen(sig);
  }

  void _pushCallScreen(CallSignalMessage sig) {
    final peer = MeshPeer(
      endpointId: sig.fromId,
      name: sig.fromName,
      status: PeerStatus.connected,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MeshCallScreen(peer: peer, isIncoming: true),
      ),
    ).then((_) {
      // Clear the guard when the call screen pops — the next signal
      // for this caller (or a fresh caller) must present again.
      if (!mounted) return;
      _activeIncomingCallFromId = null;
    });
  }

  int _index = 0;
  final Map<int, Widget> _tabCache = {};

  /// Tabs mount on first VISIT, not on first shell frame. Eager mounting
  /// made ChatScreen's bootstrap (Keystore, STT IPC, KB load) and
  /// ShelterMapScreen's GPS permission dialog fire from an invisible tab
  /// while the user looked at Home.
  final Set<int> _visited = {0};

  void _goToTab(int i) => setState(() {
        _visited.add(i);
        _index = i;
      });

  void _handleTabTap(int i) {
    unawaited(HapticService.lightTap());
    _goToTab(i);
  }

  /// Reduced motion silences haptics too — the OS setting covers sensory
  /// sensitivity, not just animation. The service cannot see a
  /// BuildContext, so the shell (the app's root) hands it the flag.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    HapticService.setEnabled(!MediaQuery.of(context).disableAnimations);
  }

  void _onRequestAiChat(String prompt) {
    PendingChatPrompt.of(context)?.requestPrompt(prompt);
    _goToTab(AppTab.assistant);
  }

  Widget _buildTab(int index) => _tabCache.putIfAbsent(
        index,
        () => switch (index) {
          AppTab.home => HomeScreen(onNavigateToTab: _goToTab),
          AppTab.help => HelpScreen(onRequestAiChat: _onRequestAiChat),
          AppTab.shelter => const ShelterMapScreen(),
          AppTab.family => const FamilyScreen(),
          _ => const ChatScreen(),
        },
      );

  /// In [AppTab] order. The label always shows: an icon alone made people
  /// guess.
  List<NavigationDestination> _destinations(BuildContext context) => [
    NavigationDestination(
      selectedIcon: Icon(Icons.home_rounded),
      icon: Icon(Icons.home_outlined),
      label: AppLocalizations.of(context).navHome,
    ),
    NavigationDestination(
      selectedIcon: Icon(Icons.medical_services_rounded),
      icon: Icon(Icons.medical_services_outlined),
      label: AppLocalizations.of(context).navHelp,
    ),
    NavigationDestination(
      selectedIcon: Icon(Icons.night_shelter_rounded),
      icon: Icon(Icons.night_shelter_outlined),
      label: AppLocalizations.of(context).navShelter,
    ),
    NavigationDestination(
      selectedIcon: Icon(Icons.groups_rounded),
      icon: Icon(Icons.groups_outlined),
      label: AppLocalizations.of(context).navFamily,
    ),
    NavigationDestination(
      selectedIcon: Icon(Icons.auto_awesome_rounded),
      icon: Icon(Icons.auto_awesome_outlined),
      label: AppLocalizations.of(context).navAssistant,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) setState(() => _index = 0);
      },
      child: Scaffold(
        body: Stack(
          children: [
            for (int i = 0; i < 5; i++)
              if (_visited.contains(i))
                Offstage(
                  offstage: _index != i,
                  // WHY: Offstage skips paint but NOT tickers — the
                  // AnimationControllers inside hidden tabs (map
                  // pulse) kept scheduling frames forever.
                  // TickerMode mutes them so a backgrounded tab costs
                  // nothing per frame.
                  child: TickerMode(
                    enabled: _index == i,
                    child: _buildTab(i),
                  ),
                ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: ShongjogTheme.hairline(context))),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _handleTabTap,
            destinations: _destinations(context),
          ),
        ),
      ),
    );
  }
}
