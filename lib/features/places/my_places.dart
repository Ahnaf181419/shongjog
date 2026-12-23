import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../l10n/app_localizations.dart';
import '../home/home_data.dart';
import '../profile/districts_loader.dart';
import '../warnings/bmd_service.dart';
import '../warnings/cap_alert.dart';
import 'place.dart';
import 'places_store.dart';

/// How long "BMD has no warning" stays true enough to say. A warning says
/// itself when it ends, but a new one can come out within hours.
const _quietAge = Duration(hours: 12);

/// Whether BMD answered fully and recently enough to say that there is no warning.
bool get bmdAnswered => switch (homeData.bmd.fresh(_quietAge)) {
      null => false,
      final BmdAnswer a => a.complete,
      _ => true,
    };

/// The places this person cares about, and the warnings for them.
class MyPlaces {
  const MyPlaces(this.saved, {this.outdoors = false, this.districts = const {}});

  final List<Place> saved;

  /// Lightning mode, see [PlacesStore.outdoorsKey].
  final bool outdoors;

  /// English district and division names to the reader's language.
  final Map<String, String> districts;

  /// The saved places plus wherever this phone is now.
  List<Place> get all => [
        ...saved,
        if (homeData.position case final p?)
          Place(id: Place.hereId, name: '', lat: p.lat, lon: p.lon),
      ];

  WarningLoudness loudness(CapAlert a) =>
      a.loudness(outdoors: outdoors && a.affectsAny(all));

  /// Every warning in force: those for [all], loudest first, and the rest.
  ({List<CapAlert> mine, List<CapAlert> others}) warnings({DateTime? now}) {
    final live =
        liveWarnings(homeData.bmd.value ?? const [], now ?? DateTime.now());
    final places = all;
    return (
      mine: [
        for (final a in live)
          if (a.affectsAny(places)) a,
      ]..sort((a, b) {
          final byLoudness = loudness(b).index.compareTo(loudness(a).index);
          return byLoudness != 0 ? byLoudness : b.sent.compareTo(a.sent);
        }),
      others: [
        for (final a in live)
          if (!a.affectsAny(places)) a,
      ],
    );
  }

  String label(Place p, AppLocalizations l10n) {
    if (p.name.isNotEmpty) return p.name;
    if (p.id == Place.hereId) return l10n.placeHere;
    final district = districts[p.district] ?? p.district ?? '';
    return p.id.startsWith('__district_') ? district : l10n.placeNear(district);
  }

  /// The names of my places inside [a].
  String namesIn(CapAlert a, AppLocalizations l10n) =>
      {for (final p in all.where(a.affects)) label(p, l10n)}.join(', ');

  /// BMD names areas in English. Districts have a name in the reader's
  /// language; anything else, such as a sea area, stays as BMD wrote it.
  String areaName(String area) {
    for (final e in districts.entries) {
      final named =
          Place(id: '', name: '', lat: 0, lon: 0, district: e.key).isNamed(area);
      if (named && !area.toLowerCase().contains('bangladesh')) return e.value;
    }
    return area;
  }
}

/// Rebuilds when the places, the warnings or the language change, and once a
/// minute, so that a warning leaves the screen when its own time is up. The
/// builder gets null until the places are read.
class MyPlacesBuilder extends StatefulWidget {
  const MyPlacesBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, MyPlaces? mine) builder;

  @override
  State<MyPlacesBuilder> createState() => _MyPlacesBuilderState();

  static Future<MyPlaces> load(String locale) async {
    final saved = await PlacesStore.load();
    final outdoors = await PlacesStore.worksOutdoors();
    final names = <String, String>{};
    try {
      final en = (await loadDistricts('en')).entries.toList();
      final local = (await loadDistricts(locale)).entries.toList();
      for (final (i, division) in en.indexed) {
        for (final (j, district) in division.value.indexed) {
          names[district] = local[i].value[j];
        }
      }
      for (final (i, division) in en.indexed) {
        names.putIfAbsent(division.key, () => local[i].key);
      }
    } catch (e) {
      // English names are better than no warnings.
      debugPrint('[Places] names failed: ${e.runtimeType}');
    }
    return MyPlaces(saved, outdoors: outdoors, districts: names);
  }
}

class _MyPlacesBuilderState extends State<MyPlacesBuilder> {
  MyPlaces? _mine;
  String _locale = '';
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    PlacesStore.changes.addListener(_load);
    homeData.addListener(_rebuild);
    // The profile district may have changed too, which nobody announces.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => _load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = AppLocalizations.of(context).localeName;
    if (locale == _locale) return;
    _locale = locale;
    _load();
  }

  @override
  void dispose() {
    _tick.cancel();
    PlacesStore.changes.removeListener(_load);
    homeData.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final locale = _locale;
    final mine = await MyPlacesBuilder.load(locale);
    if (mounted && locale == _locale) setState(() => _mine = mine);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _mine);
}
