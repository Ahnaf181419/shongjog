// material.dart is the repo-wide import; see crisis_mode.dart.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../l10n/app_localizations.dart';
import 'threat_adapters.dart';

/// The shelter line under every danger surface (banner, crisis mode, alert).
///
/// With a verified list and a GPS fix it is the distance to the nearest
/// shelter. With no verified list it says so and names who to ask — silence
/// here would leave a frightened person guessing. With a list but no fix it
/// renders nothing, because there is no distance to state.
class NearestShelterLine extends StatelessWidget {
  const NearestShelterLine({
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
  });

  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([nearestShelterKm, hasShelterList]),
      builder: (context, _) {
        final km = nearestShelterKm.value;
        if (km == null && hasShelterList.value) return const SizedBox.shrink();
        return Text(
          km != null
              ? l10n.crisisNearestShelter(formatShelterDistance(l10n, km))
              : '${l10n.shelterNoData} ${l10n.shelterAskLocal}',
          textAlign: textAlign,
          style: style,
        );
      },
    );
  }
}
