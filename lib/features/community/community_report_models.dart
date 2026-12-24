import 'package:shongjog/l10n/app_localizations.dart';

import '../damage_scanner/damage_scan_service.dart';
import 'community_report_strings_loader.dart';

/// Review state of a citizen damage report.
///
/// The community layer's own lifecycle: a report is filed as [pending], and
/// an admin moves it to [approved] or [rejected]. Same shape as the campaign
/// request flow — the coordinator reviews what citizens submit.
enum CommunityReportStatus {
  pending,
  approved,
  rejected;

  /// The status label in the caller's language.
  ///
  /// Pending and approved come from the feature's own l10n keys. Rejected has
  /// no `communityReport*` key, so it comes from the asset-backed bundle.
  String label(AppLocalizations l10n, CommunityReportStrings strings) =>
      switch (this) {
        CommunityReportStatus.pending => l10n.communityReportPending,
        CommunityReportStatus.approved => l10n.communityReportApproved,
        CommunityReportStatus.rejected => strings.statusRejected,
      };

  /// The wire value — the enum NAME, not its index.
  ///
  /// The campaign model stores the index and indexes `CampaignStatus.values`
  /// with it, so one document carrying an out-of-range int threw a RangeError
  /// inside a stream listener and broke the list on every install. A name is
  /// self-describing and parses back without an index lookup.
  String get wire => name;

  /// Tolerant parse: anything unrecognised reads as [pending].
  static CommunityReportStatus fromWire(String? raw) => switch (raw) {
    'approved' => CommunityReportStatus.approved,
    'rejected' => CommunityReportStatus.rejected,
    _ => CommunityReportStatus.pending,
  };
}

/// One citizen-submitted damage report.
///
/// The record a volunteer files from the app and a coordinator reviews in the
/// admin panel: what kind of damage, where, what happened, and whether
/// somebody needs help.
class CommunityReport {
  final String id;

  /// Damage category — the damage scanner's vocabulary, so a report filed by
  /// hand and one detected by the scanner describe the same thing.
  final DamageType damageType;

  /// Coordinates, when the citizen pinned a point on the map. `0` means "no
  /// pin" — the human [locationLabel] carries the report on its own.
  final double latitude;
  final double longitude;

  /// The human location — an area name the citizen typed ("Mirpur 10").
  final String locationLabel;

  /// A short free-text description of what happened.
  final String description;

  /// The citizen is asking for help.
  final bool needsHelp;

  /// How many people are injured at the spot.
  final int injuredCount;

  final DateTime createdAt;

  final CommunityReportStatus status;

  /// The reporter's auth uid — the identity a Firestore rule can verify.
  final String reporterUid;

  /// When an admin decided. Who did is only in the admins' log.
  final DateTime? reviewedAt;

  const CommunityReport({
    required this.id,
    required this.damageType,
    this.latitude = 0,
    this.longitude = 0,
    this.locationLabel = '',
    this.description = '',
    this.needsHelp = false,
    this.injuredCount = 0,
    required this.createdAt,
    this.status = CommunityReportStatus.pending,
    this.reporterUid = '',
    this.reviewedAt,
  });

  /// Whether the citizen pinned an exact point.
  bool get hasPin => latitude != 0 || longitude != 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'damageType': damageType.name,
    'latitude': latitude,
    'longitude': longitude,
    'locationLabel': locationLabel,
    'description': description,
    'needsHelp': needsHelp,
    'injuredCount': injuredCount,
    'createdAt': createdAt.toIso8601String(),
    'status': status.wire,
    'reporterUid': reporterUid,
    'reviewedAt': ?reviewedAt?.toIso8601String(),
  };

  /// Tolerant decode — every field falls back rather than throwing.
  ///
  /// This runs inside a Firestore stream listener, so one document with an
  /// unexpected type would otherwise take the whole list down with it (the
  /// campaign service hit exactly that: a raw int indexing an enum list).
  factory CommunityReport.fromJson(Map<String, dynamic> json) =>
      CommunityReport(
        id: _str(json['id']),
        damageType: _damageType(json['damageType']),
        latitude: _num(json['latitude']),
        longitude: _num(json['longitude']),
        locationLabel: _str(json['locationLabel']),
        description: _str(json['description']),
        needsHelp: json['needsHelp'] == true,
        injuredCount: json['injuredCount'] is num
            ? (json['injuredCount'] as num).toInt()
            : 0,
        createdAt: DateTime.tryParse(_str(json['createdAt'])) ?? DateTime.now(),
        status: CommunityReportStatus.fromWire(_str(json['status'])),
        reporterUid: _str(json['reporterUid']),
        reviewedAt: DateTime.tryParse(_str(json['reviewedAt'])),
      );

  CommunityReport copyWith({
    String? id,
    DamageType? damageType,
    double? latitude,
    double? longitude,
    String? locationLabel,
    String? description,
    bool? needsHelp,
    int? injuredCount,
    DateTime? createdAt,
    CommunityReportStatus? status,
    String? reporterUid,
    DateTime? reviewedAt,
  }) => CommunityReport(
    id: id ?? this.id,
    damageType: damageType ?? this.damageType,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    locationLabel: locationLabel ?? this.locationLabel,
    description: description ?? this.description,
    needsHelp: needsHelp ?? this.needsHelp,
    injuredCount: injuredCount ?? this.injuredCount,
    createdAt: createdAt ?? this.createdAt,
    status: status ?? this.status,
    reporterUid: reporterUid ?? this.reporterUid,
    reviewedAt: reviewedAt ?? this.reviewedAt,
  );

  static String _str(Object? value) => value is String ? value : '';

  static double _num(Object? value) => value is num ? value.toDouble() : 0;

  /// Parse the damage type by name, falling back to
  /// [DamageType.unknown] for anything unrecognised.
  static DamageType _damageType(Object? value) {
    final name = _str(value);
    for (final type in DamageType.values) {
      if (type.name == name) return type;
    }
    return DamageType.unknown;
  }
}
