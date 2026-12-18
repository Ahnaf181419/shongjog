import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bangla_numerals.dart';
import '../../core/connectivity_provider.dart';
import '../../core/firebase_auth_service.dart';
import '../../core/haptics.dart';
import '../../core/pending_sms_service.dart';
import '../../l10n/app_localizations.dart';
import '../contacts/contacts_repository.dart';
import '../mesh_comm/mesh_service.dart';
import '../safe_beacon/safety_status_service.dart';
import 'household_check_in.dart';
import 'household_models.dart';
import 'household_store.dart';

/// The "বাড়ি" card for Home (plan §PHASE 2 — the retention core).
///
/// Three states: loading skeleton → setup invitation (empty profile) →
/// the populated card with member counts and the 2-tap "আমি ঠিক আছি"
/// check-in, which composes the proven safe-beacon machinery rather than
/// inventing new plumbing:
///
/// 1. GPS fix, failing quietly (the beacon's `_getGps` pattern);
/// 2. a safe `SafetyReport` recorded locally + broadcast over the mesh
///    (real JSON, `echoSelf: false` — exactly `_sendSafe`'s send);
/// 3. one SMS per household phone and saved emergency contact through
///    the persistent offline queue, deduped and expired by `reportId`;
/// 4. feedback: online → "notified N" (success tone), offline →
///    "queued" (info tone). The queue drains itself when the network
///    returns — `pendingSmsService` owns that listener for the app's
///    lifetime.
///
/// Members' own check-ins arriving over mesh/Firestore
/// (`safetyStatusService`) are recorded in the household store and shown
/// as per-member last-check-in lines.
class HouseholdCard extends StatefulWidget {
  const HouseholdCard({super.key});

  @override
  State<HouseholdCard> createState() => _HouseholdCardState();
}

class _HouseholdCardState extends State<HouseholdCard> {
  HouseholdProfile? _profile;
  bool _loading = true;
  bool _sending = false;
  Map<String, DateTime> _checkIns = {};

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
  }

  @override
  void dispose() {
    safetyStatusService.removeListener(_syncCheckIns);
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await HouseholdStore.load();
    final checkIns = await HouseholdStore.loadCheckIns();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _checkIns = checkIns;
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
    final fresh = checkInsFromReports(profile.members, safetyStatusService.all);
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

  // ── 2-tap check-in ──────────────────────────────────────────────

  Future<({String name, String phone, String userId})> _readProfile(
      AppLocalizations l10n) async {
    final prefs = await SharedPreferences.getInstance();
    return (
      name: prefs.getString('user_name') ?? l10n.profileDefaultName,
      phone: prefs.getString('user_phone') ?? '',
      userId: await stableUserId(prefs),
    );
  }

  /// GPS fix, quiet on any failure — the beacon's `_getGps`, verbatim
  /// (it is private there; this copy keeps the card self-contained).
  Future<({double? lat, double? lon})> _getGps() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return (lat: null, lon: null);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return (lat: pos.latitude, lon: pos.longitude);
    } catch (_) {
      return (lat: null, lon: null);
    }
  }

  Future<void> _checkIn() async {
    if (_sending) return;
    final profile = _profile;
    if (profile == null || profile.isEmpty) return;
    // Locale captured BEFORE the first await (use_build_context_synchronously).
    final l10n = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      final me = await _readProfile(l10n);
      final gps = await _getGps();
      if (!mounted) return;

      final report = SafetyReport(
        id: checkInReportId(DateTime.now()),
        userId: me.userId,
        userName: me.name,
        userPhone: me.phone,
        status: SafetyReport.safeStatus,
        lat: gps.lat,
        lon: gps.lon,
        timestamp: DateTime.now(),
      );

      // 1. Record locally + broadcast over mesh — the beacon's send,
      //    jsonEncode and all (a Map.toString() payload decodes nowhere).
      safetyStatusService.setMyReport(report);
      meshService.ensureRelayEngine();
      meshService.sendMessage('SAFE:${jsonEncode(report.toJson())}',
          echoSelf: false);

      // 2. One SMS per household phone + emergency contact. `enqueue`
      //    itself drains when the provider reports online (the service
      //    owns the connectivity listener), and the queue's reportId
      //    dedupe + 24h expiry carry over from the beacon.
      final contacts = await ContactsRepository.loadCustom();
      final phones = checkInPhones(profile.members, contacts);
      final body = checkInSmsBody(me.name, me.phone, gps.lat, gps.lon);
      for (final phone in phones) {
        await pendingSmsService.enqueue(body, phone, reportId: report.id);
      }
      // shortcut: online assumes the whole batch delivered; a failed
      // send stays queued and retries — count-per-send isn't observable
      // through PendingSmsService. Revisit if it ever exposes sent counts.
      final sent =
          connectivityProvider.isOnline ? phones.length : 0;

      if (!mounted) return;
      final outcome =
          checkInOutcome(sent: sent, pending: phones.length - sent);
      final content = switch (outcome) {
        CheckInOutcome.sent => l10n.householdCheckInSent(
            numberForLocale(sent, l10n.localeName)),
        CheckInOutcome.queued => l10n.householdCheckInQueued,
        CheckInOutcome.noRecipients => l10n.safetyNoContacts,
      };
      // A soft double-tick: the check-in is a confirmation, not an alarm.
      unawaited(HapticService.checkInSent());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(content),
          backgroundColor: ShongjogTheme.toneFill(
              context,
              outcome == CheckInOutcome.sent
                  ? SemanticTone.success
                  : SemanticTone.info),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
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
                          numberForLocale(profile.members.length, lang)),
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
          // Per-member last check-ins, when the store records one. Tap
          // a line to edit that member (the editor's edit-by-index mode).
          for (final m in profile.members)
            if (_checkIns.containsKey(m.name))
              Padding(
                padding: const EdgeInsets.only(top: ShongjogTheme.space2),
                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(ShongjogTheme.radiusSm),
                  onTap: () => _openEditor(profile.members.indexOf(m)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: ShongjogTheme.space1),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: ShongjogTheme.toneInk(
                              context, SemanticTone.success),
                        ),
                        const SizedBox(width: ShongjogTheme.space2),
                        Expanded(
                          child: Text(
                            l10n.householdLastCheckIn(m.name,
                                _formatCheckInTime(context, _checkIns[m.name]!)),
                            style: TextStyle(
                              fontSize: 14,
                              color: cs.onSurfaceVariant,
                              height: 1.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: ShongjogTheme.space4),
          // THE check-in — full-width, success fill, 48dp+ floor.
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _sending ? null : _checkIn,
              style: FilledButton.styleFrom(
                backgroundColor:
                    ShongjogTheme.toneFill(context, SemanticTone.success),
                foregroundColor:
                    ShongjogTheme.onToneFill(context, SemanticTone.success),
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShongjogTheme.radiusLg),
                ),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: _sending
                  ? SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: ShongjogTheme.onToneFill(
                            context, SemanticTone.success),
                      ),
                    )
                  : const Icon(Icons.check_circle_rounded, size: 28),
              label: Text(l10n.householdCheckIn),
            ),
          ),
        ],
      ),
    );
  }

  /// Relative time, Bangla numerals — the notifications screen's
  /// `_formatTimestamp` precedent, copied.
  String _formatCheckInTime(BuildContext context, DateTime ts) {
    final l10n = AppLocalizations.of(context);
    String bn(int n) => numberForLocale(n, l10n.localeName);
    final diff = DateTime.now().difference(ts);
    if (diff.inMinutes < 1) return l10n.justNow;
    if (diff.inMinutes < 60) return l10n.minutesAgo(bn(diff.inMinutes));
    if (diff.inHours < 24) return l10n.hoursAgo(bn(diff.inHours));
    return '${bn(ts.day)}/${bn(ts.month)}/${bn(ts.year)}';
  }
}
