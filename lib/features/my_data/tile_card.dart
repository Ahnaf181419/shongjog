import 'package:flutter/material.dart';

import '../../app/ui.dart';

/// A card around switches, checkboxes and other list tiles.
class TileCard extends StatelessWidget {
  const TileCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        // List tiles paint their ink on the nearest Material.
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: children),
        ),
      );
}
