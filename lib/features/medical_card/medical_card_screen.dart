import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../features/household/household_models.dart';
import '../../features/household/household_store.dart';
import '../../l10n/app_localizations.dart';
import 'lock_card_screen.dart';

/// The emergency medical card.
///
/// The research finding behind it: the highest-leverage personalization in
/// the emergency space is a medical profile a responder can read **while
/// the phone is locked**. A lock-screen widget would be the native version
/// of this; this screen is the portable one — the card can be read aloud,
/// shared over SMS to whoever is helping, and shown to a paramedic.
///
/// Everything on it comes from data the user already entered (household
/// members + their blood group and medical notes), so there is nothing to
/// set up beyond what the household editor already collects.
class MedicalCardScreen extends StatefulWidget {
  const MedicalCardScreen({super.key});

  @override
  State<MedicalCardScreen> createState() => _MedicalCardScreenState();
}

class _MedicalCardScreenState extends State<MedicalCardScreen> {
  HouseholdProfile _profile = HouseholdProfile.empty;
  String _ownerName = '';
  String _ownerPhone = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await HouseholdStore.load();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _ownerName = prefs.getString('user_name') ?? '';
      _ownerPhone = prefs.getString('user_phone') ?? '';
      _loading = false;
    });
  }

  /// Members whose card carries something a responder would act on.
  List<HouseholdMember> get _cardMembers => _profile.members
      .where((m) =>
          (m.bloodGroup?.isNotEmpty ?? false) ||
          (m.medicalNotes?.isNotEmpty ?? false))
      .toList();

  /// The plain-text card, shared over SMS to whoever is helping.
  String _shareText(String lang) {
    final l10n = AppLocalizations.of(context);
    final buf = StringBuffer()
      ..writeln('${l10n.medicalCardTitle} — ${l10n.appTitle}')
      ..writeln('${l10n.householdCardTitle}: '
          '${l10n.householdMembersCount(numberForLocale(_profile.members.length, lang))}');
    if (_ownerName.isNotEmpty) buf.writeln('$_ownerName');
    if (_ownerPhone.isNotEmpty) {
      buf.writeln('${l10n.medicalCardEmergencyContact}: $_ownerPhone');
    }
    for (final m in _cardMembers) {
      buf.writeln('— ${m.name} (${m.relation})');
      if ((m.bloodGroup?.isNotEmpty ?? false)) {
        buf.writeln('  ${l10n.medicalCardBloodGroup}: ${m.bloodGroup}');
      }
      if ((m.medicalNotes?.isNotEmpty ?? false)) {
        buf.writeln('  ${l10n.medicalCardMedications}: ${m.medicalNotes}');
      }
    }
    return buf.toString();
  }

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final body = _shareText(l10n.localeName);
    final uri = Uri(
      scheme: 'sms',
      // Not queryParameters: that writes spaces as '+', which the SMS app
      // shows literally.
      query: 'body=${Uri.encodeComponent(body)}',
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (e) {
      if (!mounted) return;
      debugPrint('[MedicalCard] share failed: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.failedToFetchTryAgain)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.medicalCardTitle),
        actions: [
          IconButton(
            tooltip: l10n.answerShare,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: _loading ? null : _share,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // The owner is always on the card — their name and number
                // are what a responder calls. Only a household with no
                // members at all shows the empty state.
                if (_profile.isEmpty)
                  _emptyState(cs)
                else ...[
                  _ownerCard(cs),
                  if (_cardMembers.isNotEmpty) const SizedBox(height: 12),
                  for (final m in _cardMembers) ...[
                    _memberCard(cs, m),
                    const SizedBox(height: 8),
                  ],
                ],
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _share,
                  icon: const Icon(Icons.ios_share_rounded, size: 20),
                  label: Text(l10n.answerShare),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
                if (!_profile.isEmpty) ...[
                  const SizedBox(height: 12),
                  ActionTile(
                    icon: Icons.screen_lock_portrait_rounded,
                    title: l10n.pairLockTitle,
                    subtitle: l10n.pairLockDesc,
                    onTap: () => Navigator.push(
                        context,
                        AppPageRoute<void>(
                            builder: (_) => const LockCardScreen())),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _emptyState(ColorScheme cs) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: ShongjogTheme.cardDecoration(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(Icons.medical_information_rounded,
              size: 44, color: cs.primary),
          const SizedBox(height: 12),
          Text(
            l10n.medicalCardAddPrompt,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.householdSetupDesc,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await pushNamedSafe(context, AppRoutes.householdMemberEditor);
              if (mounted) _load();
            },
            icon: const Icon(Icons.group_add_rounded),
            label: Text(l10n.householdMemberAdd),
          ),
        ],
      ),
    );
  }

  Widget _ownerCard(ColorScheme cs) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: ShongjogTheme.cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(Icons.person_rounded, size: 28, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ownerName.isEmpty ? l10n.householdCardTitle : _ownerName,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600),
                ),
                if (_ownerPhone.isNotEmpty)
                  Text(
                    '${l10n.medicalCardEmergencyContact}: $_ownerPhone',
                    style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberCard(ColorScheme cs, HouseholdMember m) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: _memberSurface(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${m.name} · ${m.relation}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          if ((m.bloodGroup?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            _tag(cs, Icons.bloodtype_rounded, l10n.medicalCardBloodGroup,
                m.bloodGroup!),
          ],
          if ((m.medicalNotes?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            _tag(cs, Icons.medical_information_rounded,
                l10n.medicalCardMedications, m.medicalNotes!),
          ],
        ],
      ),
    );
  }

  Widget _tag(ColorScheme cs, IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: cs.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 14, color: cs.onSurfaceVariant)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Card surface without the border — the member cards sit inside the
/// owner's card, and a second border would read as nesting noise.
BoxDecoration _memberSurface(BuildContext context) {
  return BoxDecoration(
    color: ShongjogTheme.cardSurface(context),
    borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
    border: Border.all(color: ShongjogTheme.hairline(context)),
  );
}
