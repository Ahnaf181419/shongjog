import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../l10n/app_localizations.dart';
import '../places/places_screen.dart';
import '../readiness/readiness_card.dart';
import 'household_card.dart';

/// The Family tab: who is with me, how we reach each other, are we ready.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void go(String route) => pushNamedSafe(context, route);
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.navFamily), actions: const [CallAction()]),
      body: AppList(children: [
        const HouseholdCard(),
        ActionTile(
          icon: Icons.shield_rounded,
          tone: SemanticTone.success,
          title: l10n.imSafe,
          subtitle: l10n.imSafeDesc,
          onTap: () => go(AppRoutes.safeBeacon),
        ),
        ActionTile(
          icon: Icons.place_rounded,
          title: l10n.placeTitle,
          subtitle: l10n.placeDesc,
          onTap: () => openPlaces(context),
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
}
