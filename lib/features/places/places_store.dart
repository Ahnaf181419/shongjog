import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/text_loader.dart';
import '../profile/districts_loader.dart';
import 'place.dart';

/// The places this phone watches. Plain preferences, so the background check
/// can read them without opening the app.
abstract final class PlacesStore {
  static const maxPlaces = 5;
  static const _key = 'pref_places';

  /// Fires after every [save].
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// The saved places. Before anyone saves one, the district from the profile
  /// stands in, so warnings work for people who never open the places screen.
  static Future<List<Place>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        return [
          for (final j in jsonDecode(raw) as List)
            Place.fromJson(j as Map<String, dynamic>),
        ];
      }
      final home = await placeForDistrict(prefs.getString('user_district'));
      return [?home];
    } catch (e) {
      debugPrint('[Places] load failed: ${e.runtimeType}');
      return const [];
    }
  }

  static Future<void> save(List<Place> places) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode([for (final p in places.take(maxPlaces)) p.toJson()]));
    changes.value++;
  }

  /// Lightning mode: this person works under open sky.
  static const outdoorsKey = 'pref_works_outdoors';

  static Future<bool> worksOutdoors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(outdoorsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// A place in the middle of a district, from its canonical id (or a plain
  /// district name, as older versions saved).
  static Future<Place?> placeForDistrict(String? saved,
      {String name = ''}) async {
    if (saved == null || saved.isEmpty) return null;
    final en = await loadDistricts('en');
    var id = saved;
    if (!saved.startsWith('__district_')) {
      final bn = await loadDistricts('bn');
      id = [en, bn]
          .expand((b) => [
                for (final e in b.entries)
                  if (e.value.contains(saved)) districtCanonicalId(b, e.key, saved),
              ])
          .firstOrNull ??
          '';
    }
    final at = districtFromCanonicalId(en, id);
    if (at == null) return null;
    // One interior point per district, computed from geoBoundaries BGD ADM2
    // (Bangladesh Bureau of Statistics, OCHA ROAP), CC BY 3.0 IGO.
    final points = await TextLoader.loadJson<List<dynamic>>(
      'assets/data/district_points.json',
      (raw, _) => jsonDecode(raw) as List<dynamic>,
    );
    final [_, num lat, num lon] =
        points.cast<List<dynamic>>().firstWhere((p) => p[0] == at.district);
    return Place(
      id: id,
      name: name,
      lat: lat.toDouble(),
      lon: lon.toDouble(),
      district: at.district,
      division: at.division,
    );
  }
}
