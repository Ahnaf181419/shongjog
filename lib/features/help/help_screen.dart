import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../l10n/app_localizations.dart';
import '../quick_cards/cards_data.dart';
import '../quick_cards/quick_cards_screen.dart';

/// The Help tab: something has happened, what now. Everything on it works
/// without internet except sending a damage report.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key, required this.onRequestAiChat});

  final ValueChanged<String> onRequestAiChat;

  void _openCards(BuildContext context) => Navigator.push(
        context,
        AppPageRoute<void>(
          builder: (cards) => QuickCardsScreen(
            onRequestAiChat: (prompt) {
              Navigator.pop(cards);
              onRequestAiChat(prompt);
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void go(String route) => pushNamedSafe(context, route);
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.navHelp), actions: const [CallAction()]),
      body: AppList(children: [
        ActionTile(
          icon: Icons.medical_services_rounded,
          tone: SemanticTone.danger,
          title: l10n.helpWhatHappened,
          subtitle: l10n.helpWhatHappenedDesc,
          onTap: () => go(AppRoutes.triage),
        ),
        SectionLabel(l10n.quickCardsTitle),
        const _CommonCards(),
        ActionTile(
          icon: Icons.style_rounded,
          title: l10n.helpAllCards,
          subtitle: l10n.homePromoCardsSubtitle,
          onTap: () => _openCards(context),
        ),
        SectionLabel(l10n.helpCallSection),
        ActionTile(
          icon: Icons.contact_phone_rounded,
          title: l10n.emergencyNumbers,
          subtitle: l10n.emergencyDirectoryDesc,
          onTap: () => go(AppRoutes.directory),
        ),
        SectionLabel(l10n.helpReportSection),
        ActionTile(
          icon: Icons.report_problem_rounded,
          tone: SemanticTone.warning,
          title: l10n.communityReportTitle,
          subtitle: l10n.communityReportDesc,
          onTap: () => go(AppRoutes.communityReport),
        ),
        ActionTile(
          icon: Icons.camera_alt_rounded,
          title: l10n.homeToolDamageScan,
          subtitle: l10n.damageScanDesc,
          onTap: () => go(AppRoutes.damageScanner),
        ),
        ActionTile(
          icon: Icons.fact_check_rounded,
          title: l10n.communityMyReports,
          subtitle: l10n.communityMyReportsDesc,
          onTap: () => go(AppRoutes.communityReports),
        ),
      ]),
    );
  }
}

/// The first few first-aid cards, one tap away.
class _CommonCards extends StatelessWidget {
  const _CommonCards();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<QuickCardEntry>>(
      future: loadQuickCards(AppLocalizations.of(context).localeName),
      builder: (context, snap) => Wrap(
        spacing: ShongjogTheme.space2,
        children: [
          for (final card in (snap.data ?? const <QuickCardEntry>[]).take(6))
            ActionChip(
              label: Text(card.title),
              onPressed: () => Navigator.pushNamed(
                  context, AppRoutes.quickCardDetail,
                  arguments: card.id),
            ),
        ],
      ),
    );
  }
}
