import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/warnings/cap_alert.dart';
import 'package:shongjog/features/warnings/house_steps.dart';
import 'package:shongjog/l10n/app_localizations.dart';

HouseholdMember _m({int? age, bool help = false, String? notes}) =>
    HouseholdMember(
        name: 'x',
        relation: '',
        age: age,
        needsHelpMoving: help,
        medicalNotes: notes);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const danger = WarningLoudness.danger;
  const prepare = WarningLoudness.prepare;
  final grandmother = _m(age: 72, help: true);

  // What a household hears first, by the sentence's home.
  for (final (event, loud, family, first) in [
    (WarningEvent.cyclone, danger, [grandmother], 'cyclone_tornado 1'),
    (WarningEvent.cyclone, danger, <HouseholdMember>[], 'cyclone_tornado 1'),
    (WarningEvent.cyclone, prepare, [grandmother], 'shelter_route 0'),
    (WarningEvent.cyclone, prepare, [_m(age: 0)], 'shelter_route 0'),
    (WarningEvent.cyclone, prepare, [_m(age: 30)], 'cyclone_tornado 0'),
    (WarningEvent.cyclone, prepare, [_m(notes: 'insulin')], 'medicines 1'),
    (WarningEvent.flood, danger, [grandmother], 'flood 0'),
    (WarningEvent.rain, prepare, [_m(age: 61)], 'medicines 0'),
    (WarningEvent.rain, prepare, <HouseholdMember>[], 'flood 2'),
    (WarningEvent.rain, danger, <HouseholdMember>[], 'flood 2'),
    (WarningEvent.cold, prepare, [_m(age: 1)], 'cold_wave 4'),
    (WarningEvent.heat, prepare, [_m(age: 5)], 'homeTip11 0'),
    // "Water first" must never be said about a baby.
    (WarningEvent.heat, prepare, [_m(age: 5), _m(age: 0)], 'heatwave 0'),
    (WarningEvent.thunderstorm, danger, [grandmother], 'lightning_strike 0'),
  ]) {
    test('${event.name} ${loud.name} for ${family.map((m) => m.toJson())}', () {
      final s = houseSteps(event, loud, family).first;
      expect('${s.id} ${s.line}', first);
    });
  }

  test('nobody is told to leave home before there is danger', () {
    for (final event in [
      WarningEvent.cyclone, WarningEvent.wind, WarningEvent.flood,
      WarningEvent.rain, WarningEvent.other,
    ]) {
      final ids = houseSteps(event, prepare, [grandmother])
          .map((s) => '${s.id} ${s.line}');
      expect(ids, isNot(contains('cyclone_tornado 1')), reason: event.name);
      expect(ids, isNot(contains('flood 0')), reason: event.name);
    }
  });

  for (final lang in ['bn', 'en']) {
    test('every step is a sentence the app already has, in $lang', () async {
      final l10n = await AppLocalizations.delegate.load(Locale(lang));
      for (final event in WarningEvent.values) {
        for (final loud in WarningLoudness.values) {
          for (final family in [
            <HouseholdMember>[],
            [grandmother],
            [_m(age: 0), _m(age: 5), _m(age: 70, notes: 'asthma')],
            [_m(age: 30, notes: 'asthma')],
          ]) {
            final steps = houseSteps(event, loud, family);
            final sentences = await readHouseSteps(steps, l10n);
            final what = '${event.name} ${loud.name}';
            expect(sentences, hasLength(steps.length), reason: what);
            expect(sentences.toSet(), hasLength(steps.length), reason: what);
            expect(sentences.every((s) => s.isNotEmpty), isTrue, reason: what);
            // There is no advice about fog in the app.
            expect(steps.length,
                event == WarningEvent.fog ? 0 : inInclusiveRange(3, 5),
                reason: what);
          }
        }
      }
    });
  }
}
