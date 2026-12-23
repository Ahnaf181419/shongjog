import 'package:flutter/material.dart';
import 'package:shongjog/l10n/app_localizations.dart';
import '../../../core/bangla_numerals.dart';

import '../../../app/theme.dart';
import '../nearest_shelter.dart';
import 'no_shelter_list_notice.dart';

/// List view (when the map/list SegmentedButton is in list mode)
/// showing all [shelters] ranked by distance. Tapping a row calls
/// [onTap] with the underlying Shelter.
class ShelterListView extends StatelessWidget {
  final List<RankedShelter> shelters;
  final ValueChanged<dynamic /* Shelter */ > onTap;

  /// Opens the online place search from the empty state.
  final VoidCallback? onSearchMap;

  const ShelterListView({
    super.key,
    required this.shelters,
    required this.onTap,
    this.onSearchMap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (shelters.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: NoShelterListNotice(onSearch: onSearchMap),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: shelters.length,
      itemBuilder: (_, i) {
        final r = shelters[i];
        final s = r.shelter;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: ShongjogTheme.iconBadge(context),
              child: const Icon(Icons.shield_outlined, size: 22),
            ),
            title: Text(
              s.displayName(l10n.localeName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                if (r.km > 0) '${digitsForLocale(r.km.toStringAsFixed(1), l10n.localeName)} ${l10n.shelterKm}',
                if (s.capacity != null) l10n.shelterCapacityCount(numberForLocale(s.capacity!, l10n.localeName)),
                if (r.km == 0 && s.capacity == null) s.source,
              ].join(' • '),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => onTap(s),
          ),
        );
      },
    );
  }
}
