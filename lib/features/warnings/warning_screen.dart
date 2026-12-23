import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_data.dart';
import '../home/today.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../places/my_places.dart';
import '../places/places_screen.dart';
import '../voice/tts_service.dart';
import 'cap_alert.dart';
import 'house_steps.dart';

SemanticTone loudnessTone(WarningLoudness l) => switch (l) {
      WarningLoudness.danger => SemanticTone.danger,
      WarningLoudness.prepare => SemanticTone.warning,
      WarningLoudness.info => SemanticTone.info,
    };

IconData loudnessIcon(WarningLoudness l) => switch (l) {
      WarningLoudness.danger => Icons.dangerous_rounded,
      WarningLoudness.prepare => Icons.warning_amber_rounded,
      WarningLoudness.info => Icons.info_rounded,
    };

String loudnessWord(WarningLoudness l, AppLocalizations l10n) => switch (l) {
      WarningLoudness.danger => l10n.warnDanger,
      WarningLoudness.prepare => l10n.warnPrepare,
      WarningLoudness.info => l10n.warnInfo,
    };

/// The sender's own words for one part of a warning, and whether they had to
/// come from the other language. Each part is looked up by itself, because a
/// bulletin may have, say, a Bangla headline and no Bangla instruction.
({String text, bool other}) wordsOf(
    CapAlert a, String locale, String Function(CapText) part) {
  final (own, other) = locale.startsWith('en') ? (a.en, a.bn) : (a.bn, a.en);
  final mine = own == null ? '' : part(own);
  if (mine.isNotEmpty) return (text: mine, other: false);
  final theirs = other == null ? '' : part(other);
  return (text: theirs, other: theirs.isNotEmpty);
}

/// The headline word for word; a bulletin without one opens with its text.
({String text, bool other}) headlineOf(CapAlert a, String locale) {
  final h = wordsOf(a, locale, (t) => t.headline);
  return h.text.isEmpty ? wordsOf(a, locale, (t) => t.description) : h;
}

/// "Tomorrow, 6:00 pm" in this phone's time and the reader's digits. Bangla
/// names the part of the day, because AM and PM mean little to many readers.
String warningTime(BuildContext context, DateTime time, {DateTime? now}) {
  final l10n = AppLocalizations.of(context);
  final t = time.toLocal();
  final n = now ?? DateTime.now();
  final days = DateTime.utc(t.year, t.month, t.day)
      .difference(DateTime.utc(n.year, n.month, n.day))
      .inDays;
  final day = switch (days) {
    0 => l10n.todayTitle,
    1 => l10n.warnTomorrow,
    _ => MaterialLocalizations.of(context).formatMediumDate(t),
  };
  final part = switch (t.hour) {
    < 4 => 'late',
    < 6 => 'dawn',
    < 12 => 'morning',
    < 15 => 'noon',
    < 18 => 'afternoon',
    < 20 => 'evening',
    _ => 'night',
  };
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final clock = l10n.warnClock('$hour:${'${t.minute}'.padLeft(2, '0')}', part);
  return digitsForLocale('$day, $clock', l10n.localeName);
}

/// "From … Until …", the start only while it still lies ahead.
String warningPeriod(BuildContext context, CapAlert a) {
  final l10n = AppLocalizations.of(context);
  return [
    if (a.effective.isAfter(DateTime.now()))
      l10n.warnFrom(warningTime(context, a.effective)),
    l10n.warnUntil(warningTime(context, a.expires)),
  ].join(' · ');
}

/// Opens [url] in the browser. Null when it is not a web page: the link comes
/// from a feed.
VoidCallback? webLink(String? url) {
  final uri = url == null ? null : Uri.tryParse(url);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  return () => launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<void> openWarning(BuildContext context, String id) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => WarningScreen(id)));

/// How loud a warning is, as an icon and a word, never by colour alone.
class LoudnessLabel extends StatelessWidget {
  const LoudnessLabel(this.loudness, {super.key});

  final WarningLoudness loudness;

  @override
  Widget build(BuildContext context) {
    final ink = ShongjogTheme.toneInk(context, loudnessTone(loudness));
    return Row(
      spacing: ShongjogTheme.space2,
      children: [
        Icon(loudnessIcon(loudness), color: ink),
        Expanded(
          child: Text(
            loudnessWord(loudness, AppLocalizations.of(context)),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: ink),
          ),
        ),
      ],
    );
  }
}

/// One warning for this person's places, in short. Opens its page.
class WarningTile extends StatelessWidget {
  const WarningTile(this.alert, this.mine, {super.key, this.brief = false});

  final CapAlert alert;
  final MyPlaces mine;

  /// Two lines at most, where room is needed for something more urgent.
  final bool brief;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final loudness = mine.loudness(alert);
    return AppCard(
      color: ShongjogTheme.toneFill(context, loudnessTone(loudness))
          .withValues(alpha: 0.15),
      padding: const EdgeInsets.all(ShongjogTheme.space3),
      onTap: () => openWarning(context, alert.id),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ShongjogTheme.space1,
              children: [
                LoudnessLabel(loudness),
                Text(
                  headlineOf(alert, l10n.localeName).text,
                  maxLines: brief ? 2 : null,
                  overflow: brief ? TextOverflow.ellipsis : null,
                  style: text.bodyMedium?.copyWith(
                      color: ShongjogTheme.body(context),
                      fontWeight: FontWeight.w600),
                ),
                if (!brief)
                  Text(
                    [
                      'BMD',
                      mine.namesIn(alert, l10n),
                      warningPeriod(context, alert),
                    ].join(' · '),
                    style: text.bodySmall
                        ?.copyWith(color: ShongjogTheme.body(context)),
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: ShongjogTheme.bodySecondary(context)),
        ],
      ),
    );
  }
}

/// The warning [id] as it stands among [all]: itself, or the message that has
/// since updated it. Null when it is over.
CapAlert? warningNow(List<CapAlert> all, String id, DateTime now) {
  final ids = {id};
  for (final a in [...all]..sort((a, b) => a.sent.compareTo(b.sent))) {
    if (a.replaces.any(ids.contains)) ids.add(a.id);
  }
  return liveWarnings(all, now).where((a) => ids.contains(a.id)).firstOrNull;
}

/// Everything BMD said in one warning, and what it means for this home.
class WarningScreen extends StatefulWidget {
  const WarningScreen(this.warningId, {super.key});

  final String warningId;

  @override
  State<WarningScreen> createState() => _WarningScreenState();
}

class _WarningScreenState extends State<WarningScreen> {
  final _tts = TtsService();
  List<HouseholdMember>? _members;

  /// Whether the search for a warning this phone does not hold is over.
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    HouseholdStore.changes.addListener(_loadHousehold);
    _loadHousehold();
    _search();
  }

  @override
  void dispose() {
    HouseholdStore.changes.removeListener(_loadHousehold);
    _tts.stop().catchError((Object _) {});
    super.dispose();
  }

  /// The encrypted store can be slow or stuck on some phones. The official
  /// words never wait for it, and the steps for any home not for long.
  Future<void> _loadHousehold() async {
    final home = await HouseholdStore.load().timeout(
        const Duration(seconds: 3),
        onTimeout: () => HouseholdProfile.empty);
    if (mounted) setState(() => _members = home.members);
  }

  bool get _known =>
      homeData.bmd.value?.any((a) => a.id == widget.warningId) ?? false;

  /// A tapped notification can be newer than what the open app holds, so ask
  /// BMD before calling a warning over.
  Future<void> _search() async {
    if (_searched) setState(() => _searched = false);
    await homeData.restore();
    if (!_known) await homeData.refresh();
    if (mounted) setState(() => _searched = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.warnTitle), actions: const [CallAction()]),
      body: MyPlacesBuilder(builder: (context, mine) {
        final alert = warningNow(homeData.bmd.value ?? const [],
            widget.warningId, DateTime.now());
        if (alert != null) {
          return mine == null
              ? const Center(child: CircularProgressIndicator())
              : _WarningPage(alert, mine, _members, _tts);
        }
        final over =
            _known || homeData.bmd.value != null && !homeData.bmd.failed;
        if (!_known && !_searched) {
          return const Center(child: CircularProgressIndicator());
        }
        return AppList(children: [
          Icon(over ? Icons.event_available_rounded : Icons.cloud_off_rounded,
              size: 48, color: ShongjogTheme.bodySecondary(context)),
          Text(over ? l10n.warnEnded : l10n.warnMissing,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          if (over)
            ActionTile(
              icon: Icons.today_rounded,
              title: l10n.todayTitle,
              subtitle: l10n.warnEndedDesc,
              onTap: () => Navigator.pushReplacement(context,
                  AppPageRoute<void>(builder: (_) => const TodayScreen())),
            )
          else ...[
            Text(l10n.warnMissingDesc,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
            FilledButton.icon(
              onPressed: _search,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.chatRetry),
            ),
          ],
        ]);
      }),
    );
  }
}

class _WarningPage extends StatelessWidget {
  const _WarningPage(this.alert, this.mine, this.members, this.tts);

  final CapAlert alert;
  final MyPlaces mine;

  /// Null until read.
  final List<HouseholdMember>? members;
  final TtsService tts;

  /// The page as a text message: what, where, until when, what to do, and the
  /// link for the rest. Nothing about this household or its places.
  Future<void> _share(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.localeName;
    final body = [
      headlineOf(alert, lang).text,
      warningPeriod(context, alert),
      wordsOf(alert, lang, (t) => t.instruction).text,
      l10n.answerSourceWith('BMD'),
      ?alert.web,
    ].where((s) => s.isNotEmpty).join('\n');
    // Percent-encoded by hand: queryParameters would turn spaces into "+",
    // which the SMS app shows as they are.
    final uri =
        Uri(scheme: 'sms', query: 'body=${Uri.encodeComponent(body)}');
    try {
      await launchUrl(uri);
    } catch (e) {
      debugPrint('[Warning] share failed: $e');
    }
  }

  Future<void> _read(BuildContext context, List<String> steps) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final lang = l10n.localeName;
    // A sentence end between the parts, so that the voice pauses.
    var text = [
      headlineOf(alert, lang).text,
      ...steps,
      wordsOf(alert, lang, (t) => t.instruction).text,
    ].where((s) => s.isNotEmpty).join('.\n');
    // Android refuses to read more than 4000 characters at once.
    if (text.length > 3900) text = text.substring(0, 3900);
    try {
      // The Bangla voice also reads English; the English one skips Bangla.
      await tts.speak(text,
          locale: RegExp(r'[\u0980-\u09FF]').hasMatch(text) ? 'bn' : 'en');
    } catch (e) {
      debugPrint('[Warning] reading failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l10n.warnReadFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final lang = l10n.localeName;
    final headline = headlineOf(alert, lang);
    final instruction = wordsOf(alert, lang, (t) => t.instruction);
    final details = wordsOf(alert, lang, (t) => t.description);
    final names = mine.namesIn(alert, l10n);
    final loudness = mine.loudness(alert);
    // Telling a home outside the warned area to move would be a false alarm.
    final family = members;
    final steps = names.isEmpty || family == null
        ? const <HouseStep>[]
        : houseSteps(alert.event, loudness, family);
    final original = webLink(alert.web);

    List<Widget> words(({String text, bool other}) w, TextStyle? style) => [
          if (w.other) Text(l10n.warnOtherLanguage, style: text.bodySmall),
          Text(w.text, style: style),
        ];
    Widget section(List<Widget> children) => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShongjogTheme.space2,
            children: children,
          ),
        );

    return FutureBuilder<List<String>>(
      // The loaders cache, so asking again on a rebuild costs nothing.
      future: readHouseSteps(steps, l10n),
      builder: (context, snapshot) {
        final sentences = snapshot.data ?? const <String>[];
        return AppList(children: [
          section([
            LoudnessLabel(loudness),
            ...words(headline, text.titleLarge),
            Text(
              names.isNotEmpty
                  ? l10n.warnYourPlaces(names)
                  : mine.all.isEmpty
                      ? l10n.placePrompt
                      : l10n.warnOutside,
              style: text.titleMedium,
            ),
            Text(warningPeriod(context, alert), style: text.titleMedium),
            Text(
              '${l10n.warnIssued(warningTime(context, alert.sent))}\n'
              '${l10n.answerSourceWith(l10n.warnSource)}',
              style: text.bodySmall,
            ),
          ]),
          if (mine.all.isEmpty)
            ActionTile(
              icon: Icons.add_location_alt_rounded,
              title: l10n.placePrompt,
              subtitle: l10n.placePromptDesc,
              onTap: () => openPlaces(context),
            ),
          FilledButton.icon(
            onPressed: () => _read(context, sentences),
            icon: const Icon(Icons.volume_up_rounded),
            label: Text(l10n.warnReadAloud),
          ),
          if (instruction.text.isNotEmpty) ...[
            SectionLabel(l10n.warnInstruction),
            section(words(instruction, text.bodyLarge)),
          ],
          if (sentences.isNotEmpty && family != null) ...[
            SectionLabel(l10n.warnHouse),
            _HouseCard(sentences, needHelpMoving(family)),
            if (family.isEmpty)
              ActionTile(
                icon: Icons.group_add_rounded,
                title: l10n.householdSetupTitle,
                subtitle: l10n.householdSetupDesc,
                onTap: () =>
                    pushNamedSafe(context, AppRoutes.householdMemberEditor),
              ),
          ],
          if (details.text.isNotEmpty && details.text != headline.text) ...[
            SectionLabel(l10n.warnDetails),
            section(words(details, text.bodyMedium)),
          ],
          if (alert.areas.isNotEmpty) ...[
            SectionLabel(l10n.warnAreas),
            section([
              Text(
                [for (final a in alert.areas) mine.areaName(a.name)].join(', '),
                style: text.bodyMedium,
              ),
            ]),
          ],
          OutlinedButton.icon(
            onPressed: () => _share(context),
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.answerShare),
          ),
          if (original != null)
            OutlinedButton.icon(
              onPressed: original,
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(l10n.warnOriginal),
            ),
        ]);
      },
    );
  }
}

class _HouseCard extends StatelessWidget {
  const _HouseCard(this.steps, this.slow);

  final List<String> steps;
  final List<HouseholdMember> slow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final names = [
      for (final m in slow)
        if (m.name.isNotEmpty) m.name else m.relation,
    ].where((n) => n.isNotEmpty).join(', ');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space3,
        children: [
          // Who to think of before anything else.
          if (names.isNotEmpty)
            Text('${l10n.householdMemberNeedsHelp}: $names',
                style: text.titleMedium),
          for (final (i, step) in steps.indexed)
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: ShongjogTheme.space3,
                children: [
                  Text(numberForLocale(i + 1, l10n.localeName),
                      style: text.titleLarge),
                  Expanded(child: Text(step, style: text.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
