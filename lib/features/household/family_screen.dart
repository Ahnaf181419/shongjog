import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/pending_sms_service.dart';
import '../../l10n/app_localizations.dart';
import '../emergency/emergency_actions.dart';
import '../emergency/sms_feedback.dart';
import '../emergency/sos_session_screen.dart' show clockTime;
import '../emergency/sos_sms_template.dart';
import '../pairing/pairing_screen.dart';
import '../places/places_screen.dart';
import '../readiness/readiness_card.dart';
import '../safe_beacon/safety_status_service.dart';
import 'ask_ok.dart';
import 'household_card.dart';
import 'household_check_in.dart' show phoneKey;
import 'household_models.dart';
import 'household_store.dart';

/// The Family tab: how my people are, ask those who are silent, our places,
/// and then everything else.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  List<Ask> _asks = [];
  List<HouseholdMember> _members = const [];
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    HouseholdStore.changes.addListener(_loadMembers);
    safetyStatusService.addListener(_onReports);
    pendingSmsService.addListener(_onSms);
    unawaited(_load());
  }

  @override
  void dispose() {
    HouseholdStore.changes.removeListener(_loadMembers);
    safetyStatusService.removeListener(_onReports);
    pendingSmsService.removeListener(_onSms);
    super.dispose();
  }

  Future<void> _load() async {
    final asks = await AskStore.load();
    if (!mounted) return;
    setState(() => _asks = asks);
    _onSms();
    await _loadMembers();
  }

  Future<void> _loadMembers() async {
    final home = await HouseholdStore.load();
    if (!mounted) return;
    _members = home.members;
    _onReports();
  }

  void _onReports() {
    if (!mounted) return;
    final reports = safetyStatusService.othersReports;
    final asks = withAlarms(_asks, _members, reports, DateTime.now());
    final news = fillFromReports(asks, reports, keys: {
      for (final m in _members)
        if ((m.publicKey, phoneKey(m.phone ?? '')) case (final key?, final phone)
            when phone.isNotEmpty)
          phone: key,
    });
    if (news) _keep(asks);
  }

  void _onSms() {
    var changed = false;
    for (final a in _asks) {
      if (a.sent || !pendingSmsService.wasSent(a.id, a.phone)) continue;
      a.sent = changed = true;
    }
    if (changed && mounted) _keep(_asks);
  }

  void _keep(List<Ask> asks) {
    setState(() => _asks = stillKept(asks, DateTime.now()));
    unawaited(AskStore.save(_asks));
  }

  void _tell(String words) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(words)));

  Future<void> _ask() async {
    if (_asking) return;
    setState(() => _asking = true);
    final l10n = AppLocalizations.of(context);
    try {
      final people = await EmergencyActions.family();
      if (!mounted) return;
      if (people.isEmpty) {
        _tell(l10n.homeSafeNeedsFamily);
        await pushNamedSafe(context, AppRoutes.householdMemberEditor);
        return;
      }
      final picked = await showModalBottomSheet<List<Person>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _ChoosePeople(people, _asks),
      );
      if (picked == null || !mounted) return;
      final now = DateTime.now();
      // Again: minutes may have passed with the list open.
      final to = [
        for (final p in picked)
          if (canAsk(_asks, p.phone, now)) p,
      ];
      if (to.isEmpty) return _tell(l10n.askTooSoon);
      var name = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        name = prefs.getString('user_name')?.trim() ?? '';
      } catch (_) {
        // The number says who is asking.
      }
      if (!mounted) return;
      final id = 'ask-${now.microsecondsSinceEpoch}';
      for (final p in to) {
        _forgetUnsent(p.phone);
      }
      // Written down before sending, so the five minutes also hold if the app
      // dies half-way.
      _keep(withAsked(_asks, to, id, now));
      final report = await pendingSmsService.sendNow(
          askOkSmsBody(name, at: now), [for (final p in to) p.phone],
          reportId: id);
      if (!mounted) return;
      if (report.handedOff) {
        for (final a in _asks) {
          if (a.id == id) a.handedOff = true;
        }
        _keep(_asks);
      } else {
        _onSms();
      }
      _tell(smsFeedback(l10n, report));
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  /// A question that is still waiting for a signal has no use any more.
  void _forgetUnsent(String phone) {
    for (final a in _asks) {
      if (a.phone == phone && !a.sent) {
        unawaited(pendingSmsService.forget(a.id, a.phone));
      }
    }
  }

  void _answer(Ask a, AskAnswer? answer) {
    if (answer != null) _forgetUnsent(a.phone);
    a.set(answer, DateTime.now());
    _keep(_asks);
  }

  Future<void> _open(Future<bool> Function() what) async {
    var opened = false;
    try {
      opened = await what();
    } catch (e) {
      debugPrint('FamilyScreen: could not open: ${e.runtimeType}');
    }
    if (!opened && mounted) _tell(AppLocalizations.of(context).askOpenFailed);
  }

  void _call(Ask a) => unawaited(_open(() => EmergencyActions.dial(a.phone)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void go(String route) => pushNamedSafe(context, route);
    final waiting = [for (final a in _asks) if (a.answer == null) a];
    final fine = [for (final a in _asks) if (a.answer == AskAnswer.fine) a];
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.navFamily), actions: const [CallAction()]),
      body: AppList(children: [
        for (final a in _asks)
          if (a.needsHelp) _helpCard(a),
        const HouseholdCard(),
        _askCard(waiting, fine),
        ActionTile(
          icon: Icons.place_rounded,
          title: l10n.placeTitle,
          subtitle: l10n.placeDesc,
          onTap: () => openPlaces(context),
        ),
        ActionTile(
          icon: Icons.shield_rounded,
          tone: SemanticTone.success,
          title: l10n.imSafe,
          subtitle: l10n.imSafeDesc,
          onTap: () => go(AppRoutes.safeBeacon),
        ),
        ActionTile(
          icon: Icons.contacts_rounded,
          title: l10n.emergencyContacts,
          subtitle: l10n.emergencyContactsDesc,
          onTap: () => go(AppRoutes.emergencyContacts),
        ),
        ActionTile(
          icon: Icons.medical_information_rounded,
          title: l10n.medicalCardTitle,
          subtitle: l10n.medicalCardSubtitle,
          onTap: () => go(AppRoutes.medicalCard),
        ),
        ActionTile(
          icon: Icons.qr_code_rounded,
          title: l10n.pairTitle,
          subtitle: l10n.pairTileDesc,
          onTap: () => openPairing(context),
        ),
        ActionTile(
          icon: Icons.wifi_tethering_rounded,
          title: l10n.offlineMessage,
          subtitle: l10n.offlineMessageDesc,
          onTap: () => go(AppRoutes.meshRadar),
        ),
        SectionLabel(l10n.familyPrepareSection),
        const ReadinessCard(),
        ActionTile(
          icon: Icons.assignment_turned_in_rounded,
          title: l10n.homeToolPlan,
          subtitle: l10n.familyPlanDesc,
          onTap: () => go(AppRoutes.planner),
        ),
        ActionTile(
          icon: Icons.luggage_rounded,
          title: l10n.homeToolKit,
          subtitle: l10n.familyKitDesc,
          onTap: () => go(AppRoutes.kit),
        ),
        ActionTile(
          icon: Icons.house_rounded,
          title: l10n.homeToolRisk,
          subtitle: l10n.familyRiskDesc,
          onTap: () => go(AppRoutes.risk),
        ),
      ]),
    );
  }

  static String _nameOf(Ask a) => a.name.isEmpty ? a.phone : a.name;

  Widget _helpCard(Ask a) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ink = cs.onErrorContainer;
    final (lat, lon) = (a.lat, a.lon);
    final red = FilledButton.styleFrom(
      backgroundColor: cs.error,
      foregroundColor: cs.onError,
      minimumSize: const Size.fromHeight(56),
    );
    return AppCard(
      color: cs.errorContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space2,
        children: [
          Text(_nameOf(a), style: text.titleLarge?.copyWith(color: ink)),
          Text(
            [
              l10n.askHelp(clockTime(context, a.answeredAt ?? a.at)),
              if (a.answeredAt case final t? when a.at.isAfter(t))
                l10n.askAgain(clockTime(context, a.at)),
              if (a.fromApp) a.proven ? l10n.askProven : l10n.askFromApp,
              if (lat == null || lon == null) l10n.askNoPlace,
            ].join('\n'),
            style: text.bodyLarge?.copyWith(color: ink),
          ),
          if (a.phone.isNotEmpty)
            FilledButton.icon(
              style: red,
              onPressed: () => _call(a),
              icon: const Icon(Icons.phone_rounded),
              label: Text(l10n.callTooltip),
            ),
          if (lat != null && lon != null)
            FilledButton.icon(
              style: red,
              onPressed: () => _open(() => launchUrl(
                  Uri.parse(mapsLink(lat, lon)),
                  mode: LaunchMode.externalApplication)),
              icon: const Icon(Icons.map_rounded),
              label: Text(l10n.askMaps),
            ),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: ink, minimumSize: const Size(48, 48)),
            onPressed: () => _answer(a, AskAnswer.fine),
            child: Text(l10n.askNowFine),
          ),
        ],
      ),
    );
  }

  Widget _askCard(List<Ask> waiting, List<Ask> fine) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space3,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.askTitle, style: text.titleMedium),
              Text(l10n.askDesc, style: text.bodySmall),
            ],
          ),
          FilledButton.tonalIcon(
            onPressed: _asking ? null : _ask,
            icon: const Icon(Icons.sms_rounded),
            label: Text(l10n.askButton),
          ),
          for (final a in waiting) ...[const Divider(height: 1), _waiting(a)],
          for (final a in fine) ...[const Divider(height: 1), _fine(a)],
          Text(l10n.askReceived, style: text.bodySmall),
        ],
      ),
    );
  }

  Widget _waiting(Ask a) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final at = clockTime(context, a.at);
    Widget button(IconData icon, String label, VoidCallback onTap) =>
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            // The theme's buttons fill the width.
            minimumSize: const Size(48, 48),
          ),
          onPressed: onTap,
          icon: Icon(icon, size: 20),
          label: Text(label),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_nameOf(a), style: text.titleMedium),
        Text(
            a.sent
                ? l10n.askWaiting(at)
                : a.handedOff
                    ? l10n.askHandedOff(at)
                    : l10n.askNotGone(at),
            style: text.bodyMedium),
        if (a.claimedAt case final said?)
          Text(l10n.askClaimsFine(clockTime(context, said)),
              style: text.bodyMedium),
        const SizedBox(height: ShongjogTheme.space2),
        // Named as a group, so TalkBack says whose buttons these are.
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: _nameOf(a),
          child: Wrap(
            spacing: ShongjogTheme.space2,
            runSpacing: ShongjogTheme.space2,
            children: [
              button(Icons.check_rounded, l10n.askSaidFine,
                  () => _answer(a, AskAnswer.fine)),
              button(Icons.warning_rounded, l10n.askSaidHelp,
                  () => _answer(a, AskAnswer.help)),
              if (a.phone.isNotEmpty) ...[
                button(Icons.forum_rounded, l10n.askOpenMessages,
                    () => _open(() => EmergencyActions.openMessages(a.phone))),
                button(Icons.phone_rounded, l10n.callTooltip, () => _call(a)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _fine(Ask a) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      spacing: ShongjogTheme.space3,
      children: [
        Icon(Icons.check_circle_rounded,
            color: ShongjogTheme.toneInk(context, SemanticTone.success)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_nameOf(a), style: text.titleMedium),
              Text(
                  [
                    l10n.askFine(clockTime(context, a.answeredAt ?? a.at)),
                    if (a.fromApp) l10n.askProven,
                  ].join('\n'),
                  style: text.bodySmall),
            ],
          ),
        ),
        IconButton(
          tooltip: '${l10n.askChange}: ${_nameOf(a)}',
          onPressed: () => _answer(a, null),
          icon: const Icon(Icons.edit_rounded),
        ),
      ],
    );
  }
}

/// Whom to ask. Everyone is ticked, except those asked a moment ago.
class _ChoosePeople extends StatefulWidget {
  const _ChoosePeople(this.people, this.asks);

  final List<Person> people;
  final List<Ask> asks;

  @override
  State<_ChoosePeople> createState() => _ChoosePeopleState();
}

class _ChoosePeopleState extends State<_ChoosePeople> {
  late final _free = {
    for (final p in widget.people)
      if (canAsk(widget.asks, p.phone, DateTime.now())) p.phone,
  };
  late final _picked = {..._free};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space3,
        children: [
          Text(l10n.askChoose, style: text.titleLarge),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final p in widget.people)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _picked.contains(p.phone),
                    onChanged: _free.contains(p.phone)
                        ? (on) => setState(() => on!
                            ? _picked.add(p.phone)
                            : _picked.remove(p.phone))
                        : null,
                    title: Text(p.name.isEmpty ? p.phone : p.name,
                        style: text.titleMedium),
                    subtitle: _free.contains(p.phone)
                        ? null
                        : Text(l10n.askTooSoon, style: text.bodySmall),
                  ),
              ],
            ),
          ),
          Text(l10n.askCost, style: text.bodySmall),
          FilledButton.icon(
            onPressed: _picked.isEmpty
                ? null
                : () => Navigator.pop(context, [
                      for (final p in widget.people)
                        if (_picked.contains(p.phone)) p,
                    ]),
            icon: const Icon(Icons.send_rounded),
            label: Text(l10n.askSend(
                numberForLocale(_picked.length, l10n.localeName))),
          ),
        ],
      ),
    );
  }
}
