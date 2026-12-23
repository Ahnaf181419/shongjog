import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/text_loader.dart';

const _kAssetPath = 'assets/data/community_report.json';

/// Copy for the community damage-report layer that the feature's own l10n
/// keys (`communityReport*`) do not cover.
///
/// The nine `communityReport*` keys and the `damageType*` family already live
/// in `app_bn.arb` / `app_en.arb` and are used directly. The strings that
/// remain — the location field, the description field, the rejected status,
/// the approve/reject confirmation copy — are feature-specific, so they live
/// in the sanctioned `assets/data/` JSON path and are loaded the same way the
/// damage scanner's strings are (see `damage_scan_strings_loader.dart`).
///
/// Loaded lazily per locale and cached in [cachedCommunityReport]; a failed
/// load leaves the cache empty rather than taking the screen down with it.
class CommunityReportStrings {
  final String locationLabel;
  final String locationHint;
  final String locationRequired;
  final String mapPrompt;
  final String mapSelected;
  final String descriptionLabel;
  final String descriptionHint;
  final String descriptionRequired;
  final String typeRequired;
  final String injuredInvalid;
  final String statusRejected;
  final String submitFailed;
  final String approveConfirmTitle;
  final String approveConfirmBody;
  final String rejectConfirmTitle;
  final String rejectConfirmBody;

  const CommunityReportStrings({
    required this.locationLabel,
    required this.locationHint,
    required this.locationRequired,
    required this.mapPrompt,
    required this.mapSelected,
    required this.descriptionLabel,
    required this.descriptionHint,
    required this.descriptionRequired,
    required this.typeRequired,
    required this.injuredInvalid,
    required this.statusRejected,
    required this.submitFailed,
    required this.approveConfirmTitle,
    required this.approveConfirmBody,
    required this.rejectConfirmTitle,
    required this.rejectConfirmBody,
  });

  CommunityReportStrings._empty()
    : locationLabel = '',
      locationHint = '',
      locationRequired = '',
      mapPrompt = '',
      mapSelected = '',
      descriptionLabel = '',
      descriptionHint = '',
      descriptionRequired = '',
      typeRequired = '',
      injuredInvalid = '',
      statusRejected = '',
      submitFailed = '',
      approveConfirmTitle = '',
      approveConfirmBody = '',
      rejectConfirmTitle = '',
      rejectConfirmBody = '';

  static CommunityReportStrings _fromMap(Map<String, dynamic> m) =>
      CommunityReportStrings(
        locationLabel: m['locationLabel'] as String? ?? '',
        locationHint: m['locationHint'] as String? ?? '',
        locationRequired: m['locationRequired'] as String? ?? '',
        mapPrompt: m['mapPrompt'] as String? ?? '',
        mapSelected: m['mapSelected'] as String? ?? '',
        descriptionLabel: m['descriptionLabel'] as String? ?? '',
        descriptionHint: m['descriptionHint'] as String? ?? '',
        descriptionRequired: m['descriptionRequired'] as String? ?? '',
        typeRequired: m['typeRequired'] as String? ?? '',
        injuredInvalid: m['injuredInvalid'] as String? ?? '',
        statusRejected: m['statusRejected'] as String? ?? '',
        submitFailed: m['submitFailed'] as String? ?? '',
        approveConfirmTitle: m['approveConfirmTitle'] as String? ?? '',
        approveConfirmBody: m['approveConfirmBody'] as String? ?? '',
        rejectConfirmTitle: m['rejectConfirmTitle'] as String? ?? '',
        rejectConfirmBody: m['rejectConfirmBody'] as String? ?? '',
      );
}

/// The most recently loaded bundle — the same shape as
/// `cachedDamageScan`, so a widget can read it without awaiting a load.
CommunityReportStrings cachedCommunityReport = CommunityReportStrings._empty();

Future<CommunityReportStrings> loadCommunityReportStrings(
  String? locale,
) async {
  return TextLoader.loadJson<CommunityReportStrings>(_kAssetPath, (
    raw,
    localeCode,
  ) {
    final outer = jsonDecode(raw) as Map<String, dynamic>;
    final block = TextLoader.pickBundle(outer, localeCode);
    return CommunityReportStrings._fromMap(block);
  }, locale: locale);
}

/// Load the bundle for [locale] into [cachedCommunityReport] and hand it back.
///
/// Never throws: an unreachable asset leaves whatever was cached in place,
/// because a missing label must not take a screen down.
Future<CommunityReportStrings> ensureCommunityReportStrings(
  String? locale,
) async {
  try {
    final strings = await loadCommunityReportStrings(locale);
    cachedCommunityReport = strings;
    return strings;
  } catch (e) {
    debugPrint('CommunityReportStrings: load failed: $e');
    return cachedCommunityReport;
  }
}
