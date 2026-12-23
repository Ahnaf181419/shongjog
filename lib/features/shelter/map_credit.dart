import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';

/// The credit OpenStreetMap asks for on every map that shows its tiles.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key, this.alignment = Alignment.topLeft});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
        alignment: alignment,
        child: Material(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
          child: InkWell(
            onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
                mode: LaunchMode.externalApplication),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: ShongjogTheme.space2,
                  vertical: ShongjogTheme.space1),
              child: Text('© OpenStreetMap contributors',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ),
        ),
      );
}
