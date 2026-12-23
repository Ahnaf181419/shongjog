import 'dart:convert';
import 'package:flutter/widgets.dart';
import '../../l10n/app_localizations.dart';

/// Open-Meteo Marine client — wave height + direction for the coast.
///
/// Free, no key, CC-BY 4.0. Returns wave height, wave direction, and
/// wind wave height for a point in the ocean.
/// Docs: https://open-meteo.com/en/docs/marine-weather-api
///
/// Cyclone-relevant for Bangladesh's southern coast (Cox's Bazar,
/// Chittagong, Bhola, Patuakhali, Sundarbans). Fishing communities
/// and coastal shelter managers use wave height to decide whether to
/// stay ashore. Degrades to null when offline.
class MarineService {
  /// 3-day marine forecast for a point.
  static Uri uri({required double lat, required double lon}) =>
      Uri.parse(
      'https://marine-api.open-meteo.com/v1/marine'
      '?latitude=$lat'
      '&longitude=$lon'
      '&daily=wave_height_max,wave_direction_dominant,wind_wave_height_max'
      '&timezone=Asia/Dhaka'
      '&forecast_days=3',
    );

  /// Null when [body] is not a usable answer.
  static MarineSnapshot? parse(String body) {
    try {
      return MarineSnapshot.fromOpenMeteo(
          (jsonDecode(body) as Map<String, dynamic>)['daily']
              as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

/// 3-day marine forecast, focused on wave height (the single most
/// actionable number for a coastal user deciding whether to fish or
/// evacuate).
class MarineSnapshot {
  final List<MarineDay> days;

  const MarineSnapshot({required this.days});

  factory MarineSnapshot.fromOpenMeteo(Map<String, dynamic> daily) {
    final times = (daily['time'] as List?)?.cast<String>() ?? const <String>[];
    final heights =
        (daily['wave_height_max'] as List?) ?? const [];
    final dirs =
        (daily['wave_direction_dominant'] as List?) ?? const [];
    final windHeights =
        (daily['wind_wave_height_max'] as List?) ?? const [];

    final List<MarineDay> out = [];
    for (var i = 0; i < times.length && i < 3; i++) {
      // No height is not a calm sea.
      if (i >= heights.length || heights[i] is! num) continue;
      out.add(
        MarineDay(
          date: DateTime.tryParse(times[i]) ?? DateTime.now(),
          waveHeightMaxM: (heights[i] as num).toDouble(),
          waveDirectionDeg:
              i < dirs.length ? (dirs[i] as num?)?.toDouble() ?? 0 : 0,
          windWaveHeightMaxM: i < windHeights.length
              ? (windHeights[i] as num?)?.toDouble() ?? 0
              : 0,
        ),
      );
    }
    return MarineSnapshot(days: out);
  }

  /// Today's entry, if present.
  MarineDay? get today => days.isNotEmpty ? days.first : null;
}

/// A single day of the marine forecast.
class MarineDay {
  final DateTime date;
  final double waveHeightMaxM;
  final double waveDirectionDeg;
  final double windWaveHeightMaxM;

  const MarineDay({
    required this.date,
    required this.waveHeightMaxM,
    required this.waveDirectionDeg,
    required this.windWaveHeightMaxM,
  });

  /// Wave-severity bucket based on WMO / Beaufort-adjacent thresholds
  /// (wave height in metres). For coastal fishing + evacuation context:
  ///   < 1.2 m    calm
  ///   1.2–2.5 m  moderate
  ///   2.5–4.0 m  rough
  ///   > 4.0 m    very rough (cyclone territory)
  WaveSeverity get severity {
    if (waveHeightMaxM < 1.2) return WaveSeverity.calm;
    if (waveHeightMaxM <= 2.5) return WaveSeverity.moderate;
    if (waveHeightMaxM <= 4.0) return WaveSeverity.rough;
    return WaveSeverity.veryRough;
  }
}

enum WaveSeverity { calm, moderate, rough, veryRough }

extension WaveSeverityL10n on WaveSeverity {
  String label(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      WaveSeverity.calm => l10n.waveCalm,
      WaveSeverity.moderate => l10n.waveModerate,
      WaveSeverity.rough => l10n.waveRough,
      WaveSeverity.veryRough => l10n.waveVeryRough,
    };
  }
}
