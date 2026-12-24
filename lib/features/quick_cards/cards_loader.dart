import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/text_loader.dart';

const _kAssetPath = 'assets/data/cards.json';

class QuickCardEntry {
  final String id;
  final String title;
  final List<String> steps;
  final IconData icon;
  final Color color;

  const QuickCardEntry({
    required this.id,
    required this.title,
    required this.steps,
    required this.icon,
    required this.color,
  });
}

const Map<String, IconData> _iconRegistry = {
  'water_drop': Icons.water_drop_rounded,
  'local_drink': Icons.local_drink_rounded,
  'shield': Icons.shield_rounded,
  'pool': Icons.pool_rounded,
  'dangerous': Icons.dangerous_rounded,
  'medical_information': Icons.medical_information_rounded,
  'healing': Icons.healing_rounded,
  'thermostat': Icons.thermostat_rounded,
  'flood': Icons.flood_rounded,
  'cyclone': Icons.cyclone_rounded,
  'warning': Icons.warning_rounded,
  'local_fire_department': Icons.local_fire_department_rounded,
  'landslide': Icons.landslide_rounded,
  'bolt': Icons.bolt_rounded,
  'waves': Icons.waves_rounded,
  'wb_sunny': Icons.wb_sunny_rounded,
  'ac_unit': Icons.ac_unit_rounded,
  'tsunami': Icons.tsunami_rounded,
  'science': Icons.science_rounded,
  'favorite': Icons.favorite_rounded,
  'phone_in_talk': Icons.phone_in_talk_rounded,
  'air': Icons.air_rounded,
  'accessibility_new': Icons.accessibility_new_rounded,
  'help': Icons.help_outline_rounded,
};

Color _colorFromHex(String hex) {
  final stripped = hex.replaceFirst('#', '');
  return Color(int.parse('FF$stripped', radix: 16));
}

QuickCardEntry _parse(Map<String, dynamic> j) => QuickCardEntry(
      id: j['id'] as String,
      title: j['title'] as String,
      steps: (j['steps'] as List<dynamic>).cast<String>(),
      icon: _iconRegistry[j['iconName'] as String] ?? Icons.help_outline_rounded,
      color: _colorFromHex(j['colorHex'] as String),
    );

Future<List<QuickCardEntry>> loadQuickCards(String? locale) {
  return TextLoader.loadJson<List<QuickCardEntry>>(
    _kAssetPath,
    (raw, localeCode) {
      final outer = jsonDecode(raw) as Map<String, dynamic>;
      // pickBundle returns the bn block or en block; the chosen block IS
      // the array of cards (it has shape [{...}, {...}, ...] directly).
      final block = TextLoader.pickBundle(outer, localeCode);
      final list = block['cards'] as List<dynamic>;
      return list
          .map((e) => _parse(e as Map<String, dynamic>))
          .toList(growable: false);
    },
    locale: locale,
  );
}

/// The card's picture, in the list and on its own page. Opening the card moves
/// the same picture there, so it is clear which card opened.
class CardPicture extends StatelessWidget {
  const CardPicture(this.card, {super.key});

  final QuickCardEntry card;

  /// The picture of a card that is already loaded, for the page's first frame.
  static Widget ifLoaded(String cardId, String? locale, {Key? key}) {
    for (final card
        in TextLoader.cached<List<QuickCardEntry>>(_kAssetPath, locale) ??
            const <QuickCardEntry>[]) {
      if (card.id == cardId) return CardPicture(card, key: key);
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) => Hero(
        tag: 'card-${card.id}',
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: card.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
          ),
          child: Icon(card.icon, color: card.color, size: 24),
        ),
      );
}
