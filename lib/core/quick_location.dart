import 'package:flutter/foundation.dart' show debugPrint;
import 'package:geolocator/geolocator.dart';

/// Best location available within a few seconds, for messages that must
/// leave now: SOS, danger and "I'm safe".
///
/// Uses Android's own LocationManager rather than Google Play services. The
/// Play services client answers "location accuracy is off" with a full-screen
/// consent dialog, which used to cover the SOS button mid-send.
///
/// Null means no location: the caller must still send.
///
/// The overall limit covers a permission dialog nobody answers. Pass
/// [ask] = false where a dialog would come out of nowhere, and [precise] =
/// false where the nearest town is enough: that also works indoors.
Future<({double lat, double lon})?> quickLocation({
  bool ask = true,
  bool precise = true,
}) =>
    _locate(ask, precise)
        .timeout(const Duration(seconds: 15), onTimeout: () => null);

Future<({double lat, double lon})?> _locate(bool ask, bool precise) async {
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && ask) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          forceLocationManager: true,
          accuracy: precise ? LocationAccuracy.high : LocationAccuracy.low,
          timeLimit: const Duration(seconds: 5),
        ),
        // A platform that ignores timeLimit must not hold an SOS either.
      ).timeout(const Duration(seconds: 6));
      return (lat: p.latitude, lon: p.longitude);
    } catch (_) {
      // Indoors or GPS off. A recent fix still tells the family which area to
      // search; an old one could send help to the wrong town.
      final last = await Geolocator.getLastKnownPosition(
        forceAndroidLocationManager: true,
      ).timeout(const Duration(seconds: 1));
      if (last == null ||
          DateTime.now().difference(last.timestamp) > _maxFixAge) {
        return null;
      }
      return (lat: last.latitude, lon: last.longitude);
    }
  } catch (e) {
    debugPrint('quickLocation: $e');
    return null;
  }
}

const _maxFixAge = Duration(minutes: 30);
