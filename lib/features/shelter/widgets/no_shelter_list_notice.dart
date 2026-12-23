import 'package:flutter/material.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import '../../../app/router.dart';

/// Shown wherever a shelter would be listed while the phone has no verified
/// list: what is missing, who to ask, and the emergency numbers one tap away.
class NoShelterListNotice extends StatelessWidget {
  const NoShelterListNotice({super.key, this.onSearch});

  /// Opens the online place search. Null hides the button (already searching).
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.shelterNoData,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.35,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.shelterAskLocal,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => pushNamedSafe(context, AppRoutes.emergencyContacts),
          icon: const Icon(Icons.phone_in_talk_rounded),
          label: Text(l10n.emergencyNumbers),
        ),
        if (onSearch != null)
          TextButton.icon(
            onPressed: onSearch,
            icon: const Icon(Icons.search_rounded),
            label: Text(l10n.shelterSearchMap),
          ),
      ],
    );
  }
}
