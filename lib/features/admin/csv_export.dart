import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../core/audit_log.dart';
import '../../core/bangla_numerals.dart';
import '../../core/cloud_write.dart';
import '../../l10n/app_localizations.dart';
import '../community/community_report_models.dart';
import '../my_data/my_data.dart';
import '../safe_beacon/safety_status_service.dart';
import 'admin_widgets.dart';

final _phone = RegExp(r'^0\d{6,}$');

/// A CSV file that Excel opens as UTF-8.
///
/// People typed much of this, and a spreadsheet runs a cell that starts with
/// one of these characters as a formula. The apostrophe makes it text. Real
/// numbers are left alone.
Uint8List csvBytes(List<List<Object?>> rows) {
  final risky = RegExp('^[=+\\-@\t\r\n\uFF1D\uFF0B\uFF0D\uFF20]');
  String cell(Object? value) {
    if (value is num) return '$value';
    var text = '${value ?? ''}';
    // Excel would read a phone number as a number and drop its first 0.
    if (_phone.hasMatch(text)) {
      text = '${text.substring(0, 5)}-${text.substring(5)}';
    }
    if (risky.hasMatch(text)) text = "'$text";
    return '"${text.replaceAll('"', '""')}"';
  }

  final text = [for (final row in rows) row.map(cell).join(',')].join('\r\n');
  return utf8.encode('\uFEFF$text\r\n');
}

/// Every safety report this phone holds. A mesh report that nothing proves is
/// marked, as it is on the screen: "says safe" must not turn into "safe".
List<List<Object?>> safetyRows(List<SafetyReport> reports) => [
      [
        'time', 'status', 'verified', 'danger_type', 'name', 'phone', 'note',
        'latitude', 'longitude', //
      ],
      for (final r in [...reports]
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp)))
        [
          r.timestamp.toIso8601String(),
          r.isDanger
              ? 'danger'
              : r.viaMesh
                  ? 'says safe'
                  : 'safe',
          r.viaMesh ? 'not verified' : 'sent online',
          r.isDanger ? r.dangerType?.id : null,
          r.userName,
          r.userPhone,
          r.note,
          r.lat,
          r.lon,
        ],
    ];

List<List<Object?>> damageRows(List<CommunityReport> reports) => [
      [
        'time', 'status', 'reviewed', 'damage', 'place', 'description',
        'needs_help', 'injured', 'latitude', 'longitude', 'id', //
      ],
      for (final r in reports)
        [
          r.createdAt.toIso8601String(),
          r.status.wire,
          r.reviewedAt?.toIso8601String(),
          r.damageType.name,
          r.locationLabel,
          r.description,
          r.needsHelp ? 'yes' : 'no',
          r.injuredCount,
          r.hasPin ? r.latitude : null,
          r.hasPin ? r.longitude : null,
          r.id,
        ],
    ];

/// Warns, writes the log entry, then lets the admin choose where the file
/// goes. [name] is what the log and the file are called.
class ExportButton extends StatefulWidget {
  const ExportButton({super.key, required this.name, required this.rows});

  final String name;

  /// With the heading row.
  final List<List<Object?>> Function() rows;

  @override
  State<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<ExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final rows = widget.rows();
    final count = rows.length - 1;
    final ok = await confirmAdminAction(
      context,
      title: l10n.consoleExportTitle,
      body: l10n.consoleExportBody(numberForLocale(count, l10n.localeName)),
      confirmLabel: l10n.consoleExportSave,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    String said;
    // The entry first: no file without a trace. Offline it is queued.
    if (await auditLog.record(AuditAction.export, widget.name,
            detail: '$count') ==
        WriteResult.failed) {
      said = l10n.consoleExportRefused;
    } else {
      try {
        final day = DateTime.now().toIso8601String().substring(0, 10);
        said = await MyData.saveFile(
                'shongjog-${widget.name}-$day.csv', csvBytes(rows))
            ? l10n.consoleExportSaved
            : l10n.consoleExportNot;
      } catch (e) {
        debugPrint('[Export] not saved: ${e.runtimeType}');
        said = l10n.consoleExportNot;
      }
    }
    if (mounted) setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(said)));
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: AppLocalizations.of(context).consoleExport,
        onPressed: _busy ? null : _export,
        icon: const Icon(Icons.download_rounded),
      );
}
