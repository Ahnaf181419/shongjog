// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/theme.dart';
import '../../core/threat_state_service.dart';
import '../../l10n/app_localizations.dart';
import 'threat_adapters.dart';

/// The watch/warning strip that sits directly under the status strip.
///
/// Deliberately NOT a red alarm (design.md section 2: red is
/// emergency-only) — watch is the amber "prepare" tone, warning is the
/// danger ink on a tint. Both are one calm persistent line: a banner
/// the user flinches at is a banner they quickly learn to ignore. The
/// crisis level never renders this widget; CrisisMode takes the whole
/// screen instead.
class ThreatBanner extends StatelessWidget {
  const ThreatBanner({super.key, required this.level});

  final ThreatLevel level;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isWarning = level == ThreatLevel.warning;
    final tone = isWarning ? SemanticTone.danger : SemanticTone.warning;

    return Container(
      decoration: ShongjogTheme.toneChip(context, tone),
      padding: const EdgeInsets.symmetric(
        horizontal: ShongjogTheme.space3,
        vertical: ShongjogTheme.space2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                isWarning
                    ? Icons.warning_amber_rounded
                    : Icons.campaign_rounded,
                size: 18,
                color: ShongjogTheme.toneFill(context, tone),
              ),
              const SizedBox(width: ShongjogTheme.space2),
              Expanded(
                child: Text(
                  isWarning
                      ? l10n.threatBannerWarning
                      : l10n.threatBannerWatch,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: ShongjogTheme.toneInk(context, tone),
                  ),
                ),
              ),
            ],
          ),
          // Shelter distance only at warning — the moment the plan
          // turns from "prepare" into "know where you would go". Omits
          // itself entirely when no fix is available.
          if (isWarning)
            ListenableBuilder(
              listenable: nearestShelterKm,
              builder: (context, _) {
                final km = nearestShelterKm.value;
                if (km == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(
                    top: ShongjogTheme.space1,
                    left: 26, // icon (18) + gap: aligns under the label
                  ),
                  child: Text(
                    l10n.crisisNearestShelter(
                      formatShelterDistance(l10n, km),
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: ShongjogTheme.toneInk(context, tone),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
