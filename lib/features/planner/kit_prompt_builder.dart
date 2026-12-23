import 'family_profile.dart';
import 'kit_strings_loader.dart';
import 'our_plan.dart';
import 'planner_strings_loader.dart' show fillTemplate;
import '../../core/bangla_numerals.dart';

/// Builds the prompt for the AI Emergency Kit Generator
/// (Module B in docs/AI-FIRST-FEATURES.md).
class KitPromptBuilder {
  KitPromptBuilder._();

  /// Per-person water target (litres/day).
  static const _waterPerPerson = 3;

  /// Build the generation prompt. Returns null for an empty profile.
  static String? buildPrompt(FamilyProfile p, {KitStrings? s}) {
    final strings = s ?? cachedKit;
    if (p.isEmpty) return null;

    final buf = StringBuffer();
    buf.writeln(strings.systemRole);
    buf.writeln();
    buf.writeln(fillTemplate(strings.familyLine, {'count': '${p.familySize}'}));
    if (p.childrenCount > 0) {
      buf.writeln(fillTemplate(strings.children, {'count': '${p.childrenCount}'}));
    }
    if (p.elderlyCount > 0) {
      buf.writeln(fillTemplate(strings.elderly, {'count': '${p.elderlyCount}'}));
    }
    if (p.hasPets) {
      buf.writeln(strings.pets);
    }
    if (p.medicalConditions.isNotEmpty) {
      buf.writeln(fillTemplate(strings.medical, {'conditions': p.medicalConditions.join(", ")}));
      buf.writeln(strings.medicalFollowup);
    }
    if (p.nearbyRiver || p.nearbyCoast) {
      buf.writeln(strings.waterZone);
    }
    buf.writeln();
    buf.write(strings.kitLabel);
    return buf.toString();
  }

  /// The built-in list, with amounts for this family. An id that is also in
  /// `readiness.json` is the same thing to have, and shares its tick.
  static List<PlanItem> items(FamilyProfile p, {KitStrings? s, String? locale}) {
    final strings = s ?? cachedKit;
    final isBn = locale != null
        ? locale.toLowerCase().startsWith('bn')
        : (!strings.fallbackTitle.toLowerCase().contains('emergency'));
    String n(int v) => numberForLocale(v, isBn ? 'bn' : 'en');
    return [
      PlanItem(
          'water',
          fillTemplate(strings.fallbackWater, {
            'litres': n(p.familySize * _waterPerPerson),
            'perPerson': n(_waterPerPerson),
          }),
          expires: true),
      PlanItem('dry_food',
          fillTemplate(strings.fallbackFood, {'kg': n(p.familySize * 2)}),
          expires: true),
      PlanItem('torch', strings.fallbackFlashlight, expires: true),
      PlanItem('first_aid', strings.fallbackFirstAid),
      PlanItem('medicines', strings.fallbackMedicine, expires: true),
      PlanItem('documents', strings.fallbackDocuments),
      PlanItem('whistle', strings.fallbackWhistle),
      if (p.childrenCount > 0) ...[
        PlanItem('baby_food', strings.fallbackBabyFood, expires: true),
        PlanItem('diapers', strings.fallbackDiapers),
      ],
      if (p.elderlyCount > 0)
        PlanItem('elder_medicine', strings.fallbackElderMedicine,
            expires: true),
      if (p.hasPets)
        PlanItem('pet_food', strings.fallbackPetFood, expires: true),
      if (p.medicalConditions.isNotEmpty)
        PlanItem(
            'special',
            fillTemplate(strings.fallbackMedicalSpecial,
                {'conditions': p.medicalConditions.join(', ')}),
            health: true),
      if (p.nearbyRiver || p.nearbyCoast)
        PlanItem('life_jacket', strings.fallbackLifeJacket),
    ];
  }

  /// [items] as one text.
  static String fallbackKit(FamilyProfile p, {KitStrings? s, String? locale}) {
    final strings = s ?? cachedKit;
    return [
      strings.fallbackTitle,
      '',
      for (final item in items(p, s: strings, locale: locale)) item.text,
    ].join('\n');
  }
}
