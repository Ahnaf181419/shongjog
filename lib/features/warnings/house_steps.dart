import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../quick_cards/cards_loader.dart';
import '../readiness/readiness_models.dart';
import 'cap_alert.dart';

/// Where a step's sentence already lives. The app never writes new advice
/// for a warning: it only picks from text that is in the app already.
enum StepBook {
  /// cards.json: `id` is the card, `line` the step.
  card,

  /// readiness.json: `line` 0 is the title, 1 the reason.
  readiness,

  /// app_*.arb: `id` is the key.
  tip,
}

typedef HouseStep = ({StepBook book, String id, int line});

HouseStep _card(String id, int line) => (book: StepBook.card, id: id, line: line);
HouseStep _ready(String id, [int line = 0]) =>
    (book: StepBook.readiness, id: id, line: line);
HouseStep _tip(String id) => (book: StepBook.tip, id: id, line: 0);

const maxHouseSteps = 5;

/// People who cannot get to safety on their own, a baby included.
List<HouseholdMember> needHelpMoving(List<HouseholdMember> members) => [
      for (final m in members)
        if (m.needsHelpMoving || (m.age ?? 99) <= 1) m,
    ];

/// What a warning asks of this household: at most five steps, moving people
/// first. Empty when the app has no sentence for it, as for fog.
List<HouseStep> houseSteps(
  WarningEvent event,
  WarningLoudness loudness,
  List<HouseholdMember> members,
) {
  final danger = loudness == WarningLoudness.danger;
  final slow = needHelpMoving(members).isNotEmpty;
  bool anyAge(bool Function(int age) test) =>
      members.any((m) => m.age != null && test(m.age!));
  final baby = anyAge((a) => a <= 1);
  final old = anyAge((a) => a >= 60);
  final medicine =
      members.any((m) => (m.medicalNotes ?? '').trim().isNotEmpty);

  final papersAndMedicine = _card('cyclone_tornado', 3);
  final knowTheRoute = _ready('shelter_route');

  // Going somewhere safe (or knowing the way), then the rest.
  final (HouseStep? move, List<HouseStep> rest) = switch (event) {
    WarningEvent.cyclone || WarningEvent.wind when danger => (
        _card('cyclone_tornado', 1),
        [papersAndMedicine, _card('shelter', 1), _card('cyclone_tornado', 5)],
      ),
    WarningEvent.cyclone => (
        knowTheRoute,
        [_card('cyclone_tornado', 0), papersAndMedicine, _ready('water')],
      ),
    WarningEvent.wind => (
        null,
        [_tip('homeTip2'), _card('shelter', 3), _card('cyclone_tornado', 4)],
      ),
    WarningEvent.flood when danger => (
        _card('flood', 0),
        [_card('flood', 4), papersAndMedicine, _card('flood', 2)],
      ),
    WarningEvent.flood => (
        knowTheRoute,
        [_card('flood', 3), _card('flood', 4), papersAndMedicine],
      ),
    // The app has no sentence on where to go in heavy rain. "Climb to a roof"
    // is for floods and could be wrong under a hill or lightning.
    WarningEvent.rain => (
        null,
        [_card('flood', 2), _card('flood', 3), _card('flood', 4)],
      ),
    WarningEvent.landslide => (
        _card('landslide', 1),
        [_card('landslide', 2), _card('landslide', 4)],
      ),
    WarningEvent.thunderstorm => (
        null,
        [for (final i in [0, 1, 4, 3]) _card('lightning_strike', i)],
      ),
    WarningEvent.heat => (
        null,
        [for (final i in [0, 1, 4, if (danger) 5]) _card('heatwave', i)],
      ),
    WarningEvent.cold => (null, [for (final i in [0, 1, 3]) _card('cold_wave', i)]),
    WarningEvent.other => (
        null,
        [_card('cyclone_tornado', 0), _card('flood', 3), _ready('phone_numbers')],
      ),
    WarningEvent.fog => (null, const []),
  };

  final forPeople = switch (event) {
    WarningEvent.cyclone ||
    WarningEvent.wind ||
    WarningEvent.flood ||
    WarningEvent.rain ||
    WarningEvent.landslide =>
      // The seven-day sentence speaks of storms only.
      baby || old
          ? _ready('medicines')
          : medicine
              ? event == WarningEvent.cyclone || event == WarningEvent.wind
                  ? _ready('medicines', 1)
                  : papersAndMedicine
              : null,
    // "Give children water first" is wrong for a baby who only has milk.
    WarningEvent.heat when !baby && anyAge((a) => a <= 12) => _tip('homeTip11'),
    WarningEvent.cold when baby || old => _card('cold_wave', 4),
    _ => null,
  };

  final moveFirst = danger || slow || event == WarningEvent.landslide;
  return {
    if (moveFirst) ?move,
    ?forPeople,
    ...rest,
    ?move,
  }.take(maxHouseSteps).toList();
}

/// The sentences behind [steps], in the reader's language. One that has since
/// been removed from the app is left out.
Future<List<String>> readHouseSteps(
    List<HouseStep> steps, AppLocalizations l10n) async {
  if (steps.isEmpty) return const [];
  final cards = {
    for (final c in await loadQuickCards(l10n.localeName)) c.id: c.steps,
  };
  final ready = {
    for (final i in (await loadReadinessContent(l10n.localeName)).items)
      i.id: [i.title, i.why],
  };
  final tips = {
    'homeTip2': [l10n.homeTip2],
    'homeTip11': [l10n.homeTip11],
  };
  return [
    for (final s in steps)
      ?switch (s.book) {
        StepBook.card => cards,
        StepBook.readiness => ready,
        StepBook.tip => tips,
      }[s.id]
          ?.elementAtOrNull(s.line),
  ];
}
