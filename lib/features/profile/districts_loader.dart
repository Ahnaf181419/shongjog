import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/text_loader.dart';

const _kAssetPath = 'assets/data/districts.json';

/// Saved ids are positional (`__district_<div>_<dist>`), so correcting the
/// list changed what six of them mean. Old id -> same district's new id.
/// Tongi is a town in Gazipur, not a district. The bare names are values
/// saved before ids existed.
///
/// ponytail: only append to a division in districts.json. Reordering or
/// removing needs another one-time map here (or name-based ids).
const _kMovedDistricts = <String, String>{
  '__district_0_11': '__district_7_3', // Netrokona -> Mymensingh
  '__district_0_12': '__district_0_1', // Tongi -> Gazipur
  '__district_0_13': '__district_1_8', // Cumilla -> Chattogram
  '__district_0_14': '__district_1_9', // Chandpur -> Chattogram
  '__district_0_15': '__district_1_7', // Lakshmipur -> Chattogram
  '__district_7_4': '__district_0_12', // Tangail -> Dhaka
  'টঙ্গী': '__district_0_1',
  'Tongi': '__district_0_1',
};

/// Runs once per install, before any screen can save a new id: after the
/// correction `__district_0_12` is Tangail, so a second pass would be wrong.
Future<void> _migrateSavedDistrict() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('pref_districts_64') ?? false) return;
    final moved = _kMovedDistricts[prefs.getString('user_district')];
    // No await between the check and the writes, so concurrent loads
    // cannot both migrate (the prefs cache updates synchronously).
    await Future.wait([
      if (moved != null) prefs.setString('user_district', moved),
      prefs.setBool('pref_districts_64', true),
    ]);
  } catch (_) {
    // Never block the district list on a storage failure.
  }
}

Future<Map<String, List<String>>> loadDistricts(String? activeLocale) async {
  await _migrateSavedDistrict();
  // We always load BOTH blocks so callers can resolve a canonical id to
  // the display name in any locale. TextLoader caches the raw asset
  // string per-locale; the bundle is small (<5 KB).
  final bn = await TextLoader.loadJson<Map<String, List<String>>>(
    _kAssetPath,
    (raw, _) {
      final outer = jsonDecode(raw) as Map<String, dynamic>;
      final block = outer['bn'] as Map<String, dynamic>;
      return block.map(
        (k, v) => MapEntry(k, (v as List<dynamic>).cast<String>()),
      );
    },
    locale: 'bn',
  );
  final en = await TextLoader.loadJson<Map<String, List<String>>>(
    _kAssetPath,
    (raw, _) {
      final outer = jsonDecode(raw) as Map<String, dynamic>;
      final block = outer['en'] as Map<String, dynamic>;
      return block.map(
        (k, v) => MapEntry(k, (v as List<dynamic>).cast<String>()),
      );
    },
    locale: 'en',
  );
  // Also touch the cache with the user's active locale so screen reads
  // are instant on the next getBundle() call.
  if (activeLocale != null && activeLocale != 'bn' && activeLocale != 'en') {
    await TextLoader.loadJson<Map<String, List<String>>>(
      _kAssetPath,
      (raw, _) {
        final outer = jsonDecode(raw) as Map<String, dynamic>;
        final block = TextLoader.pickBundle(outer, activeLocale);
        return block.map(
          (k, v) => MapEntry(k, (v as List<dynamic>).cast<String>()),
        );
      },
      locale: activeLocale,
    );
  }
  // Return the active locale's bundle for back-compat callers.
  final code = (activeLocale ?? 'bn').toLowerCase();
  if (code.startsWith('en')) return en;
  return bn;
}

/// English district names, as places and broadcasts store them, to the
/// reader's language.
Future<Map<String, String>> districtNames(String locale) async {
  final en = (await loadDistricts('en')).values.toList();
  final local = (await loadDistricts(locale)).values.toList();
  return {
    for (final (i, division) in en.indexed)
      for (final (j, district) in division.indexed) district: local[i][j],
  };
}

/// Build a canonical, locale-independent id for a division/district pair.
/// Format: `__district_<divIndex>_<distIndex>`. The bn and en blocks have
/// the same number of divisions and matching district counts per index, so
/// the position pair resolves identically in both locales.
String districtCanonicalId(Map<String, List<String>> bnBlock, String division, String district) {
  final divisions = bnBlock.keys.toList();
  final divIdx = divisions.indexOf(division);
  if (divIdx < 0) return '';
  final distIdx = bnBlock[division]!.indexOf(district);
  if (distIdx < 0) return '';
  return '__district_${divIdx}_$distIdx';
}

/// Reverse a canonical id back to (bnDivisionName, bnDistrictName). Returns
/// null if the id is malformed or the block shape has changed.
({String division, String district})? districtFromCanonicalId(
    Map<String, List<String>> bnBlock, String id) {
  if (!id.startsWith('__district_')) return null;
  final rest = id.substring('__district_'.length);
  final parts = rest.split('_');
  if (parts.length != 2) return null;
  final divIdx = int.tryParse(parts[0]);
  final distIdx = int.tryParse(parts[1]);
  if (divIdx == null || distIdx == null) return null;
  final divisions = bnBlock.keys.toList();
  if (divIdx < 0 || divIdx >= divisions.length) return null;
  final division = divisions[divIdx];
  final districts = bnBlock[division]!;
  if (distIdx < 0 || distIdx >= districts.length) return null;
  return (division: division, district: districts[distIdx]);
}
