import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_data.dart';
import '../profile/districts_loader.dart';
import '../shelter/nearest_shelter.dart' show haversineKm;
import '../warnings/warning_screen.dart';
import 'my_places.dart';
import 'place.dart';
import 'places_store.dart';

Future<void> openPlaces(BuildContext context) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => const PlacesScreen()));

/// How far from a district's middle its farthest corner can be. St Martin's
/// Island is 136 km from the middle of Cox's Bazar.
const _districtReachKm = 150;

/// A place for where this phone is, to about 1 km: enough for any warning,
/// and it does not record which house. It carries the closest district for
/// its name, and every district it may be in, so that a warning that only
/// names districts reaches it.
///
/// ponytail: by the districts' middles, so it also gets warnings for the
/// neighbours. Needs district outlines to be exact. Drawn warnings, which all
/// of BMD's are so far, use the position and are not affected.
Future<Place> placeAt(double lat, double lon, {String name = ''}) async {
  double round(double v) => (v * 100).roundToDouble() / 100;
  final en = await loadDistricts('en');
  Place? near;
  double? nearKm;
  final around = <String>[];
  for (final e in en.entries) {
    for (final d in e.value) {
      final p = await PlacesStore.placeForDistrict(
          districtCanonicalId(en, e.key, d));
      if (p == null) continue;
      final km = haversineKm(lat, lon, p.lat, p.lon);
      if (nearKm == null || km < nearKm) (near, nearKm) = (p, km);
      if (km <= _districtReachKm) around.add(p.district!);
    }
  }
  return Place(
    id: 'gps_${DateTime.now().millisecondsSinceEpoch}',
    name: name,
    lat: round(lat),
    lon: round(lon),
    district: near?.district,
    division: near?.division,
    near: around,
  );
}

/// The places whose warnings this person wants, and what is in force there.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  bool _locating = false;

  void _say(String message, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(message),
          action: action,
          persist: false,
          duration: Duration(seconds: action == null ? 4 : 8),
        ));

  /// Always built on what is stored, so that the district from the profile,
  /// which stands in until the first save, is kept.
  Future<void> _add(Place place) async {
    final l10n = AppLocalizations.of(context);
    final places = await PlacesStore.load();
    if (places.length >= PlacesStore.maxPlaces) return;
    if (places.any((p) => p.id == place.id)) {
      if (mounted) _say(l10n.placeExists);
      return;
    }
    await PlacesStore.save([...places, place]);
  }

  Future<void> _addDistrict() async {
    final id = await Navigator.push(
        context, AppPageRoute<String>(builder: (_) => const _DistrictPage()));
    if (id == null || !mounted) return;
    final name = await _askName('');
    if (name == null) return;
    final place = await PlacesStore.placeForDistrict(id, name: name);
    if (place != null && mounted) await _add(place);
  }

  Future<void> _addHere() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _locating = true);
    final at = await quickLocation(precise: false);
    if (!mounted) return;
    setState(() => _locating = false);
    if (at == null) return _say(l10n.shelterLocationUnavailable);
    final name = await _askName('');
    if (name == null) return;
    final place = await placeAt(at.lat, at.lon, name: name);
    if (mounted) await _add(place);
  }

  Future<void> _rename(Place place) async {
    final name = await _askName(place.name);
    if (name == null) return;
    final places = await PlacesStore.load();
    await PlacesStore.save([
      for (final p in places)
        p.id == place.id ? Place.fromJson({...p.toJson(), 'name': name}) : p,
    ]);
  }

  Future<void> _remove(Place place, String label) async {
    final l10n = AppLocalizations.of(context);
    final places = await PlacesStore.load();
    final at = places.indexWhere((p) => p.id == place.id);
    if (at < 0) return;
    await PlacesStore.save([...places]..removeAt(at));
    if (!mounted) return;
    _say(
      l10n.placeRemoved(label),
      action: SnackBarAction(
        label: l10n.placeUndo,
        onPressed: () async {
          final now = await PlacesStore.load();
          if (now.length >= PlacesStore.maxPlaces ||
              now.any((p) => p.id == place.id)) {
            return;
          }
          await PlacesStore.save(
              [...now]..insert(at.clamp(0, now.length), place));
        },
      ),
    );
  }

  /// Null when the person backs out; empty means the district's own name.
  Future<String?> _askName(String current) => showDialog<String>(
      context: context, builder: (_) => _NameDialog(current));

  Future<void> _setOutdoors(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PlacesStore.outdoorsKey, on);
    PlacesStore.changes.value++;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.placeTitle), actions: const [CallAction()]),
      body: MyPlacesBuilder(builder: (context, mine) {
        if (mine == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return AppList(children: [
          Text(mine.saved.isEmpty ? l10n.placePromptDesc : l10n.placeDesc,
              style: text.bodyMedium),
          for (final p in mine.saved)
            _PlaceCard(
              place: p,
              mine: mine,
              onRename: () => _rename(p),
              onRemove: () => _remove(p, mine.label(p, l10n)),
            ),
          if (mine.saved.length >= PlacesStore.maxPlaces)
            Text(
                l10n.placeFull(numberForLocale(
                    PlacesStore.maxPlaces, l10n.localeName)),
                style: text.bodyMedium)
          else ...[
            FilledButton.icon(
              onPressed: _addDistrict,
              icon: const Icon(Icons.add_location_alt_rounded),
              label: Text(l10n.placeAddDistrict),
            ),
            OutlinedButton.icon(
              onPressed: _locating ? null : _addHere,
              icon: const Icon(Icons.my_location_rounded),
              label: Text(_locating ? l10n.placeLocating : l10n.placeAddHere),
            ),
            Text(l10n.placeHereNote, style: text.bodySmall),
          ],
          AppCard(
            padding: EdgeInsets.zero,
            // The switch paints its ink on the nearest Material.
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                secondary: const Icon(Icons.bolt_rounded),
                title: Text(l10n.placeOutdoors, style: text.titleMedium),
                subtitle: Text(l10n.placeOutdoorsDesc, style: text.bodySmall),
                value: mine.outdoors,
                onChanged: _setOutdoors,
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.mine,
    required this.onRename,
    required this.onRemove,
  });

  final Place place;
  final MyPlaces mine;
  final VoidCallback onRename;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final label = mine.label(place, l10n);
    final district = mine.districts[place.district] ?? place.district;
    // Already loudest first.
    final worst = mine.warnings().mine.where((a) => a.affects(place)).firstOrNull;
    final at = homeData.bmd.at;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space2,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.titleMedium),
                    if (district != null && place.name.isNotEmpty)
                      Text(district, style: text.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: '${l10n.placeRename}: $label',
                onPressed: onRename,
                icon: const Icon(Icons.edit_rounded),
              ),
              IconButton(
                tooltip: '${l10n.placeRemove}: $label',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          if (worst != null)
            WarningTile(worst, mine, brief: true)
          else
            Row(
              spacing: ShongjogTheme.space2,
              children: [
                Icon(
                    bmdAnswered
                        ? Icons.check_circle_rounded
                        : Icons.help_outline_rounded,
                    size: 20,
                    color: ShongjogTheme.bodySecondary(context)),
                Expanded(
                  child: Text(
                    bmdAnswered
                        ? '${l10n.placeStatusQuiet} · '
                            '${l10n.lastUpdated(timeAgo(l10n, at!))}'
                        : l10n.placeStatusUnknown,
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.current);

  final String current;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(context, _name.text.trim());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      content: TextField(
        controller: _name,
        maxLength: 40,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _done(),
        decoration: InputDecoration(
          labelText: l10n.placeNameLabel,
          hintText: l10n.placeNameHint,
          counterText: '',
        ),
      ),
      actions: [
        TextButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: _done,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Division first, then its districts. Returns the district's canonical id.
class _DistrictPage extends StatelessWidget {
  const _DistrictPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.placeAddDistrict)),
      body: FutureBuilder(
        future: loadDistricts(l10n.localeName),
        builder: (context, snapshot) {
          final districts = snapshot.data;
          if (districts == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(children: [
            for (final e in districts.entries)
              ExpansionTile(
                title: Text(e.key,
                    style: Theme.of(context).textTheme.titleMedium),
                children: [
                  for (final d in e.value)
                    ListTile(
                      title: Text(d),
                      // The id is by position, so either language gives it.
                      onTap: () => Navigator.pop(
                          context, districtCanonicalId(districts, e.key, d)),
                    ),
                ],
              ),
          ]);
        },
      ),
    );
  }
}
