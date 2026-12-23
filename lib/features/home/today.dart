import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/connectivity_provider.dart';
import '../../l10n/app_localizations.dart';
import '../environment/air_quality_service.dart';
import '../environment/marine_service.dart';
import '../hazards/eonet_service.dart';
import '../hazards/gdacs_service.dart';
import '../hazards/usgs_earthquake_service.dart';
import '../places/my_places.dart';
import '../places/places_screen.dart';
import '../warnings/cap_alert.dart';
import '../warnings/warning_screen.dart';
import '../weather/weather_service.dart';
import 'hazards_item.dart';
import 'home_data.dart';
import 'threat_adapters.dart';

/// Every known hazard, those inside Bangladesh first, then by severity.
List<HazardsItem> currentHazards() => [
      for (final e in homeData.eonet.value ?? const <EonetEvent>[])
        HazardsItem.fromEonet(e),
      for (final q in homeData.quakes.value ?? const <EarthquakeEvent>[])
        HazardsItem.fromQuake(q),
      for (final g in homeData.gdacs.value ?? const <GdacsAlert>[])
        HazardsItem.fromGdacs(g),
    ]..sort((a, b) => a.isNearby != b.isNearby
        ? (a.isNearby ? 1 : -1)
        : b.weight.compareTo(a.weight));

Future<void> _refresh() =>
    updateThreatState(isOnline: connectivityProvider.isOnline);

/// Weather, hazards, sea and air in one card. Shows the last good answers
/// with their age, so it still says something without internet. Tap for all
/// of it.
class TodayCard extends StatelessWidget {
  const TodayCard({super.key});

  @override
  Widget build(BuildContext context) => MyPlacesBuilder(
        builder: (context, mine) {
          final l10n = AppLocalizations.of(context);
          final weather = homeData.weather.value;
          return DecoratedBox(
            decoration: ShongjogTheme.cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(),
                // Outside the big button below: each opens its own page.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: ShongjogTheme.space2,
                    children: _officialForMe(context, mine),
                  ),
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(ShongjogTheme.radius)),
                    onTap: () => Navigator.push(
                        context,
                        AppPageRoute<void>(
                            builder: (_) => const TodayScreen())),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: ShongjogTheme.space2,
                        children: [
                          ..._officialElsewhere(context, mine),
                          if (weather != null) _WeatherNow(weather),
                          if (weather != null && !homeData.located)
                            Text(l10n.weatherFallbackLabel,
                                style: Theme.of(context).textTheme.bodySmall),
                          ..._hazardLines(context, limit: 2),
                          ..._seaAndAir(context),
                          if (weather != null)
                            Text(l10n.weatherCredit,
                                style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
}

/// Title, age of the data, and refresh.
class _Header extends StatelessWidget {
  // Not const: a const child is skipped when the feeds arrive, and the card
  // would go on saying "no information yet" above today's weather.
  // ignore: prefer_const_constructors_in_immutables
  _Header();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final at = homeData.updatedAt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: ShongjogTheme.space2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.todayTitle, style: text.titleMedium),
                ),
                Text(
                  homeData.loading
                      ? l10n.fetchingData
                      : at == null
                          ? l10n.todayNoData
                          : l10n.lastUpdated(timeAgo(l10n, at)),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.chatRetry,
            onPressed: homeData.loading ? null : _refresh,
            icon: Icon(Icons.refresh_rounded, semanticLabel: l10n.chatRetry),
          ),
        ],
      ),
    );
  }
}

class _WeatherNow extends StatelessWidget {
  const _WeatherNow(this.weather);

  final WeatherSnapshot weather;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    String n(num v) => digitsForLocale('${v.round()}', l10n.localeName);
    return Row(
      children: [
        Icon(_weatherIcon(weather.weatherCode),
            size: 40, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: ShongjogTheme.space3),
        Text('${n(weather.tempC)}°',
            style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(width: ShongjogTheme.space3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(weather.conditionLabel(l10n), style: text.titleMedium),
              Text(
                '↑ ${n(weather.tempMaxC)}°  ↓ ${n(weather.tempMinC)}°  ·  '
                '${l10n.rainChance(n(weather.precipProbabilityPct))}',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One fact: what it is about, how bad, in words as well as colour.
class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label,
      {this.tone, this.onTap, this.inApp = false});

  final IconData icon;
  final String label;
  final SemanticTone? tone;
  final VoidCallback? onTap;

  /// Whether [onTap] stays in the app rather than opening a web page.
  final bool inApp;

  @override
  Widget build(BuildContext context) {
    final color = tone == null
        ? ShongjogTheme.bodySecondary(context)
        : ShongjogTheme.toneInk(context, tone!);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: onTap == null ? 0 : 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: ShongjogTheme.space2),
            Expanded(
              child: Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: ShongjogTheme.body(context))),
            ),
            if (onTap != null)
              Icon(
                  inApp
                      ? Icons.chevron_right_rounded
                      : Icons.open_in_new_rounded,
                  size: inApp ? 24 : 16,
                  color: ShongjogTheme.bodySecondary(context)),
          ],
        ),
      ),
    );
  }
}

/// BMD's warnings for this person's places, or an honest word about why there
/// are none: "no warning" only when BMD answered lately and a place is known.
List<Widget> _officialForMe(BuildContext context, MyPlaces? mine) {
  if (mine == null) return const [];
  final l10n = AppLocalizations.of(context);
  final warnings = mine.warnings().mine;
  return [
    for (final a in warnings) WarningTile(a, mine),
    if (!bmdAnswered)
      _Fact(Icons.cloud_off_rounded, l10n.warnUnknown)
    else if (warnings.isEmpty && mine.all.isNotEmpty)
      _Fact(
        Icons.check_circle_rounded,
        '${l10n.warnQuiet} · '
        '${l10n.lastUpdated(timeAgo(l10n, homeData.bmd.at!))}',
        tone: SemanticTone.success,
      ),
    if (mine.saved.isEmpty)
      ActionTile(
        icon: Icons.add_location_alt_rounded,
        title: l10n.placePrompt,
        subtitle: l10n.placePromptDesc,
        onTap: () => openPlaces(context),
      ),
  ];
}

/// BMD's other warnings: a count on the card, one line each with [links].
List<Widget> _officialElsewhere(BuildContext context, MyPlaces? mine,
    {bool links = false}) {
  if (mine == null) return const [];
  final others = mine.warnings().others;
  if (others.isEmpty) return const [];
  final l10n = AppLocalizations.of(context);
  // Without a place nobody can say that these are somewhere else.
  final title = mine.all.isEmpty ? l10n.warnOfficial : l10n.warnElsewhere;
  if (!links) {
    return [
      _Fact(Icons.campaign_rounded,
          '$title: ${numberForLocale(others.length, l10n.localeName)}'),
    ];
  }
  return [
    if (mine.all.isNotEmpty) SectionLabel(title),
    AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final a in others)
            _Fact(
              loudnessIcon(a.loudness()),
              [
                loudnessWord(a.loudness(), l10n),
                headlineOf(a, l10n.localeName).text,
                warningPeriod(context, a),
              ].join(' · '),
              onTap: () => openWarning(context, a.id),
              inApp: true,
            ),
        ],
      ),
    ),
  ];
}

/// "No alerts" only when GDACS, the feed that carries cyclones and floods,
/// really answered.
List<Widget> _hazardLines(BuildContext context,
    {int? limit, bool links = false}) {
  final l10n = AppLocalizations.of(context);
  final items = currentHazards();
  final shown = limit == null ? items : items.take(limit).toList();
  return [
    for (final item in shown)
      _Fact(
        item.icon,
        [
          item.titleFor(l10n),
          if (item.subtitleFor(l10n).isNotEmpty) item.subtitleFor(l10n),
          if (item.isNearby) l10n.hazardsNearbyBadge,
        ].join(' · '),
        tone: item.isNearby ? null : SemanticTone.warning,
        onTap: links ? _sourceOf(item) : null,
      ),
    if (items.length > shown.length)
      Text(
          l10n.hazardsShowMore(
              numberForLocale(items.length - shown.length, l10n.localeName)),
          style: Theme.of(context).textTheme.labelMedium),
    if (homeData.gdacs.value == null)
      _Fact(Icons.cloud_off_rounded, l10n.todayHazardsUnknown)
    else if (items.isEmpty)
      // Green would read as "all is well", which only BMD can say.
      _Fact(Icons.public_rounded, l10n.hazardsNoAlerts),
  ];
}

VoidCallback? _sourceOf(HazardsItem item) {
  final url = switch (item.rawEvent) {
    EarthquakeEvent(:final id) =>
      'https://earthquake.usgs.gov/earthquakes/eventpage/$id',
    EonetEvent(:final id) => 'https://eonet.gsfc.nasa.gov/events/$id',
    GdacsAlert(:final link) => link,
    _ => null,
  };
  return webLink(url);
}

List<Widget> _seaAndAir(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final sea = homeData.coast == null ? null : homeData.marine.value?.today;
  final air = homeData.air.value;
  return [
    if (sea != null)
      _Fact(
        Icons.waves_rounded,
        '${l10n.marineTitle}: ${sea.severity.label(context)} · '
        '${_metres(l10n, sea)}',
        tone: _seaTone(sea.severity),
      ),
    if (air != null)
      _Fact(Icons.air_rounded,
          '${l10n.airQualityTitle}: ${air.severity.label(context)}',
          tone: _airTone(air.severity)),
  ];
}

String _metres(AppLocalizations l10n, MarineDay d) =>
    '${digitsForLocale(d.waveHeightMaxM.toStringAsFixed(1), l10n.localeName)}'
    ' ${l10n.meter}';

SemanticTone _seaTone(WaveSeverity s) => switch (s) {
      WaveSeverity.calm => SemanticTone.success,
      WaveSeverity.moderate || WaveSeverity.rough => SemanticTone.warning,
      WaveSeverity.veryRough => SemanticTone.danger,
    };

SemanticTone _airTone(AirQualitySeverity s) => switch (s) {
      AirQualitySeverity.good => SemanticTone.success,
      AirQualitySeverity.moderate ||
      AirQualitySeverity.unhealthySensitive =>
        SemanticTone.warning,
      AirQualitySeverity.unhealthy ||
      AirQualitySeverity.veryUnhealthy =>
        SemanticTone.danger,
    };

/// WMO weather code to glyph. `Icons.foggy` has no rounded variant.
IconData _weatherIcon(int code) => switch (code) {
      0 => Icons.wb_sunny_rounded,
      <= 2 => Icons.cloud_queue_rounded,
      3 => Icons.cloud_rounded,
      <= 48 => Icons.foggy,
      <= 57 => Icons.grain_rounded,
      <= 67 => Icons.umbrella_rounded,
      <= 77 => Icons.ac_unit_rounded,
      <= 82 => Icons.thunderstorm_rounded,
      >= 95 => Icons.flash_on_rounded,
      _ => Icons.help_outline_rounded,
    };

String _weekday(AppLocalizations l10n, DateTime d) => [
      l10n.dayMon, l10n.dayTue, l10n.dayWed, l10n.dayThu, l10n.dayFri,
      l10n.daySat, l10n.daySun,
    ][d.weekday - 1];

/// Everything behind [TodayCard], and the tip of the day.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) => MyPlacesBuilder(
        builder: (context, mine) {
          final l10n = AppLocalizations.of(context);
          final text = Theme.of(context).textTheme;
          final weather = homeData.weather.value;
          final air = homeData.air.value;
          final coast = homeData.coast;
          final sea = coast == null ? null : homeData.marine.value;
          String n(num v) => digitsForLocale('${v.round()}', l10n.localeName);

          Widget days(Iterable<(DateTime, Widget)> cells) => Row(
                children: [
                  for (final (date, cell) in cells)
                    Expanded(
                      child: Column(
                        spacing: ShongjogTheme.space1,
                        children: [
                          Text(_weekday(l10n, date), style: text.labelMedium),
                          cell,
                        ],
                      ),
                    ),
                ],
              );

          return Scaffold(
            appBar: AppBar(title: Text(l10n.todayTitle)),
            body: RefreshIndicator(
              onRefresh: _refresh,
              child: AppList(children: [
                Text(
                  homeData.updatedAt == null
                      ? l10n.todayNoData
                      : l10n.lastUpdated(timeAgo(l10n, homeData.updatedAt!)),
                  style: text.bodySmall,
                ),
                SectionLabel(l10n.warnOfficial),
                ..._officialForMe(context, mine),
                ..._officialElsewhere(context, mine, links: true),
                if (!homeData.located)
                  ActionTile(
                    icon: Icons.location_off_rounded,
                    title: l10n.weatherLocationRetry,
                    subtitle: l10n.weatherNoLocation,
                    onTap: homeData.askForLocation,
                  ),
                if (weather != null)
                  AppCard(
                    child: Column(
                      spacing: ShongjogTheme.space4,
                      children: [
                        _WeatherNow(weather),
                        days([
                          for (final d in weather.daily.skip(1).take(3))
                            (
                              d.date,
                              Column(children: [
                                Icon(_weatherIcon(d.weatherCode),
                                    color:
                                        Theme.of(context).colorScheme.primary),
                                Text('${n(d.maxC)}° ${n(d.minC)}°',
                                    style: text.bodySmall),
                              ]),
                            ),
                        ]),
                      ],
                    ),
                  ),
                if (weather != null)
                  _Fact(Icons.cloud_rounded, l10n.weatherCredit,
                      onTap: webLink('https://open-meteo.com/')),
                SectionLabel(l10n.warnInternational),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _hazardLines(context, links: true),
                  ),
                ),
                if (sea != null && sea.days.isNotEmpty) ...[
                  SectionLabel('${l10n.marineTitle} · '
                      '${_coastName(l10n, coast!.name)}'),
                  AppCard(
                    child: days([
                      for (final d in sea.days)
                        (
                          d.date,
                          Column(children: [
                            Text(_metres(l10n, d), style: text.titleMedium),
                            Text(d.severity.label(context),
                                style: text.bodySmall?.copyWith(
                                    color: ShongjogTheme.toneInk(
                                        context, _seaTone(d.severity)))),
                          ]),
                        ),
                    ]),
                  ),
                ],
                if (air != null) ...[
                  SectionLabel(l10n.airQualityTitle),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(air.severity.label(context),
                            style: text.titleMedium?.copyWith(
                                color: ShongjogTheme.toneInk(
                                    context, _airTone(air.severity)))),
                        Text(
                            'PM2.5 ${n(air.pm25)}  ·  PM10 ${n(air.pm10)} '
                            'µg/m³',
                            style: text.bodySmall),
                      ],
                    ),
                  ),
                ],
                SectionLabel(l10n.todaysTip),
                AppCard(child: Text(_tip(l10n), style: text.bodyMedium)),
              ]),
            ),
          );
        },
      );
}

String _coastName(AppLocalizations l10n, String name) => switch (name) {
      'CoxsBazar' => l10n.locCoxsBazar,
      'Chattogram' => l10n.locChattogram,
      'Bhola' => l10n.locBhola,
      'Patuakhali' => l10n.locPatuakhali,
      'Sundarbans' => l10n.locSundarbans,
      _ => l10n.locTeknaf,
    };

String _tip(AppLocalizations l10n) {
  final tips = [
    l10n.homeTip1, l10n.homeTip2, l10n.homeTip3, l10n.homeTip4,
    l10n.homeTip5, l10n.homeTip6, l10n.homeTip7, l10n.homeTip8,
    l10n.homeTip9, l10n.homeTip10, l10n.homeTip11, l10n.homeTip12,
    l10n.homeTip13, l10n.homeTip14, l10n.homeTip15, l10n.homeTip16,
    l10n.homeTip17, l10n.homeTip18, l10n.homeTip19,
  ];
  return tips[DateTime.now().day % tips.length];
}
