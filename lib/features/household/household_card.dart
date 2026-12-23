import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/firebase_auth_service.dart';
import '../../core/haptics.dart';
import '../../core/pending_sms_service.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import '../contacts/contacts_repository.dart';
import '../emergency/emergency_actions.dart';
import '../emergency/sms_feedback.dart';
import '../emergency/sos_session_screen.dart' show endSosFirst;
import '../emergency/sos_sms_template.dart';
import '../pairing/member_reports.dart';
import '../mesh_comm/mesh_service.dart';
import '../safe_beacon/safety_status_service.dart';
import 'household_check_in.dart';
import 'household_models.dart';
import 'household_store.dart';

/// True while a check-in is being sent, from whichever button.
final ValueNotifier<bool> checkInRunning = ValueNotifier(false);

/// "I'm OK" to everyone who matters: recorded here, passed to nearby phones,
/// and texted to the family and the saved contacts.
///
/// With [setUpIfNobody], a person who has nobody saved is taken to add
/// someone instead of being told that nothing was sent.
Future<void> checkInFamily(BuildContext context,
    {bool setUpIfNobody = false}) async {
  if (checkInRunning.value) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final sentColor = ShongjogTheme.toneFill(context, SemanticTone.success);
  final onSent = ShongjogTheme.onToneFill(context, SemanticTone.success);
  checkInRunning.value = true;
  try {
    if (!await endSosFirst(context)) return;
    final phones = await EmergencyActions.familyPhones();
    if (phones.isEmpty && setUpIfNobody) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.homeSafeNeedsFamily)));
      unawaited(navigator.pushNamed(AppRoutes.householdMemberEditor));
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_name')?.trim() ?? '';
    final phone = prefs.getString('user_phone') ?? '';
    final gps = await quickLocation();
    final report = SafetyReport(
      id: checkInReportId(DateTime.now()),
      userId: await stableUserId(prefs),
      userName: name.isEmpty ? null : name,
      userPhone: phone,
      status: SafetyReport.safeStatus,
      lat: gps?.lat,
      lon: gps?.lon,
      timestamp: DateTime.now(),
    );

    // Record locally + broadcast over mesh: the beacon's send, jsonEncode and
    // all (a Map.toString() payload decodes nowhere).
    safetyStatusService.setMyReport(report);
    meshService.ensureRelayEngine();
    meshService.sendMessage('SAFE:${jsonEncode(report.toJson())}',
        echoSelf: false);

    // One SMS per number, sent now over the cell network and retried until it
    // goes.
    final sms = await pendingSmsService.sendNow(
      safeSmsBody(name, phone, gps?.lat, gps?.lon),
      phones,
      reportId: report.id,
    );
    // A soft double-tick, only when something really went out.
    final sent = sms.sent > 0;
    if (sent) unawaited(HapticService.checkInSent());
    messenger.showSnackBar(SnackBar(
      content: Row(
        spacing: ShongjogTheme.space3,
        children: [
          if (sent) DoneTick(color: onSent),
          Expanded(
            child: Text(smsFeedback(l10n, sms),
                style: sent ? TextStyle(color: onSent) : null),
          ),
        ],
      ),
      backgroundColor: sent ? sentColor : null,
    ));
  } finally {
    checkInRunning.value = false;
  }
}

/// The "বাড়ি" card for Home (plan §PHASE 2 — the retention core).
///
/// Three states: loading skeleton → setup invitation (empty profile) →
/// the populated card with member counts and the one-tap "আমি ঠিক আছি"
/// check-in, which composes the proven safe-beacon machinery rather than
/// inventing new plumbing:
///
/// 1. a quick location, or none;
/// 2. a safe `SafetyReport` recorded locally + broadcast over the mesh;
/// 3. one SMS per household phone and saved emergency contact, sent over the
///    cell network whether or not there is internet, retried until it goes;
/// 4. feedback from what the radio confirmed.
///
/// Members' own check-ins arriving over mesh/Firestore
/// (`safetyStatusService`) are recorded in the household store and shown
/// as per-member last-check-in lines.
class HouseholdCard extends StatefulWidget {
  const HouseholdCard({super.key, this.showCheckIn = true});

  /// Home has its own, bigger check-in button.
  final bool showCheckIn;

  @override
  State<HouseholdCard> createState() => _HouseholdCardState();
}

class _HouseholdCardState extends State<HouseholdCard> {
  HouseholdProfile? _profile;
  bool _loading = true;
  Map<String, DateTime> _checkIns = {};

  /// Saved contacts can be told "I'm OK" before there is a household.
  bool _hasContacts = false;

  @override
  void initState() {
    super.initState();
    // Post-frame, like WeatherCard._load: first paint completes before
    // storage I/O begins.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    // Members' check-ins live in the safety-report feed (mesh relay
    // offline, Firestore for admins). Read-only listener — no changes to
    // the safe_beacon layer.
    safetyStatusService.addListener(_syncCheckIns);
    HouseholdStore.changes.addListener(_load);
  }

  @override
  void dispose() {
    safetyStatusService.removeListener(_syncCheckIns);
    HouseholdStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await HouseholdStore.load();
    final checkIns = await HouseholdStore.loadCheckIns();
    var hasContacts = false;
    if (profile.isEmpty) {
      try {
        hasContacts = (await ContactsRepository.loadCustom()).isNotEmpty;
      } catch (_) {
        // Unreadable contacts count as none, as they do for sending.
      }
    }
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _checkIns = checkIns;
      _hasContacts = hasContacts;
      _loading = false;
    });
    // Late-arriving reports may already be sitting in the service (mesh
    // history restored before this card mounted) — reconcile once.
    unawaited(_syncCheckIns());
  }

  /// Record check-ins for members whose SAFE reports are in the feed,
  /// then repaint. Fire-and-forget from the listener; guarded by
  /// [mounted] and by "nothing actually changed" so notifyListeners
  /// storms from the beacon screen never touch storage.
  Future<void> _syncCheckIns() async {
    final profile = _profile;
    if (profile == null || profile.isEmpty) return;
    if (mounted) setState(() {}); // the lines below read the reports directly
    final fresh =
        provenCheckIns(profile.members, safetyStatusService.othersReports);
    var changed = false;
    fresh.forEach((name, at) {
      final known = _checkIns[name];
      if (known == null || at.isAfter(known)) changed = true;
    });
    if (!changed) return;
    await HouseholdStore.recordCheckIns(fresh);
    final merged = await HouseholdStore.loadCheckIns();
    if (!mounted) return;
    setState(() => _checkIns = merged);
  }

  /// Push the member editor (add mode, or edit by index) with the
  /// double-tap guard of `pushNamedSafe` — the shared helper takes no
  /// arguments, and editing passes the member index — then refresh on
  /// return (audit F9's pattern).
  Future<void> _openEditor([int? memberIndex]) async {
    final current = ModalRoute.of(context)?.settings.name;
    if (current == AppRoutes.householdMemberEditor) return;
    await Navigator.pushNamed(context, AppRoutes.householdMemberEditor,
        arguments: memberIndex);
    await _load();
  }

  // ── Build ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: ShongjogTheme.cardDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: _loading
          ? _buildSkeleton(context)
          : (_profile == null || _profile!.isEmpty)
              ? _buildEmpty(context)
              : _buildPopulated(context, _profile!),
    );
  }

  /// Static placeholder, no spinner — the WeatherCard skeleton pattern.
  Widget _buildSkeleton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
            ),
          ),
          const SizedBox(width: ShongjogTheme.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _bar(cs.surfaceContainerHighest, width: 120, height: 16),
                const SizedBox(height: ShongjogTheme.space2),
                _bar(cs.surfaceContainerHighest, width: 160, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(Color color, {required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }

  /// Compact invitation — the empty household.
  Widget _buildEmpty(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: ShongjogTheme.iconBadge(context),
                child: Icon(Icons.groups_rounded, color: cs.primary, size: 28),
              ),
              const SizedBox(width: ShongjogTheme.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.householdSetupTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: ShongjogTheme.space1),
                    Text(
                      l10n.householdSetupDesc,
                      style: TextStyle(
                        fontSize: 14,
                        color: cs.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ShongjogTheme.space4),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.person_add_rounded),
              label: Text(l10n.householdMemberAdd),
            ),
          ),
          if (widget.showCheckIn && _hasContacts) ...[
            const SizedBox(height: ShongjogTheme.space3),
            const _CheckInButton(),
          ],
        ],
      ),
    );
  }

  Widget _buildPopulated(BuildContext context, HouseholdProfile profile) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final needsHelp =
        profile.members.where((m) => m.needsHelpMoving).length;
    return Padding(
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: ShongjogTheme.iconBadge(context),
                child: Icon(Icons.groups_rounded, color: cs.primary, size: 28),
              ),
              const SizedBox(width: ShongjogTheme.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.householdCardTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: ShongjogTheme.space1),
                    Text(
                      l10n.householdMembersCount(
                          numberForLocale(profile.people, lang)),
                      style: TextStyle(
                        fontSize: 14,
                        color: cs.onSurfaceVariant,
                        height: 1.2,
                      ),
                    ),
                    if (needsHelp > 0)
                      Text(
                        l10n.householdNeedsHelpCount(
                            numberForLocale(needsHelp, lang)),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: ShongjogTheme.toneInk(
                              context, SemanticTone.warning),
                          height: 1.2,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.householdMemberAdd,
                icon: const Icon(Icons.add_rounded),
                onPressed: () => _openEditor(),
              ),
            ],
          ),
          // Above the names, so that a big family cannot push it off the screen.
          if (widget.showCheckIn) ...[
            const SizedBox(height: ShongjogTheme.space4),
            const _CheckInButton(),
          ],
          // What each member's phone last said. Tap a line to edit them.
          for (final (i, m) in profile.members.indexed) ..._newsLines(i, m),
        ],
      ),
    );
  }

  /// A danger takes the place of an older "OK". What nothing proves is said to
  /// be so, and is never recorded.
  List<Widget> _newsLines(int i, HouseholdMember m) {
    final l10n = AppLocalizations.of(context);
    final (:proven, :claimed) =
        newsAbout(m, safetyStatusService.othersReports);
    final okAt = _checkIns[m.publicKey];
    String line(String words, DateTime at) => '$words, ${timeAgo(l10n, at)}';
    return [
      if (proven != null && proven.isDanger)
        _checkInLine(i, Icons.warning_rounded, SemanticTone.danger,
            line(l10n.meshDangerTitle(m.name), proven.timestamp))
      else if (okAt != null)
        _checkInLine(i, Icons.check_circle_rounded, SemanticTone.success,
            l10n.householdLastCheckIn(m.name, timeAgo(l10n, okAt))),
      if (claimed != null)
        _checkInLine(
            i,
            claimed.isDanger
                ? Icons.warning_rounded
                : Icons.help_outline_rounded,
            claimed.isDanger ? SemanticTone.danger : SemanticTone.warning,
            '${line(claimed.isDanger ? l10n.meshDangerTitle(m.name) : l10n.pairSafeClaimed(m.name), claimed.timestamp)}. '
            '${l10n.pairNotVerified}'),
    ];
  }

  Widget _checkInLine(
          int member, IconData icon, SemanticTone tone, String words) =>
      Padding(
        padding: const EdgeInsets.only(top: ShongjogTheme.space2),
        child: InkWell(
          borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
          onTap: () => _openEditor(member),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: ShongjogTheme.space1),
            child: Row(
              children: [
                Icon(icon, size: 16, color: ShongjogTheme.toneInk(context, tone)),
                const SizedBox(width: ShongjogTheme.space2),
                Expanded(
                  child:
                      Text(words, style: Theme.of(context).textTheme.bodyMedium),
                ),
              ],
            ),
          ),
        ),
      );
}

/// THE check-in: full width, success fill.
class _CheckInButton extends StatelessWidget {
  const _CheckInButton();

  @override
  Widget build(BuildContext context) {
    final fg = ShongjogTheme.onToneFill(context, SemanticTone.success);
    return ValueListenableBuilder<bool>(
      valueListenable: checkInRunning,
      builder: (context, sending, _) => FilledButton.icon(
        onPressed: sending ? null : () => checkInFamily(context),
        style: FilledButton.styleFrom(
          backgroundColor:
              ShongjogTheme.toneFill(context, SemanticTone.success),
          foregroundColor: fg,
          minimumSize: const Size.fromHeight(56),
        ),
        icon: sending
            ? SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
              )
            : const Icon(Icons.check_circle_rounded, size: 28),
        label: Text(AppLocalizations.of(context).householdCheckIn),
      ),
    );
  }
}
