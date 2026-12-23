import 'dart:async';

// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:shongjog/app/theme.dart';
import 'package:shongjog/core/community_report_service.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'community_report_models.dart';
import 'community_report_strings_loader.dart';

/// What the citizen has filed, and where each report stands.
///
/// The retention loop's citizen half: a report is filed from
/// `CommunityReportScreen`, lands as `pending`, and moves to `approved` when
/// a coordinator accepts it — so the person who filed it can come back and
/// see what happened to it.
class CommunityReportsList extends StatefulWidget {
  /// Injected in tests; the app-wide singleton otherwise.
  final CommunityReportService? service;

  const CommunityReportsList({super.key, this.service});

  @override
  State<CommunityReportsList> createState() => _CommunityReportsListState();
}

class _CommunityReportsListState extends State<CommunityReportsList> {
  CommunityReportStrings _strings = cachedCommunityReport;
  bool _stringsLoaded = false;

  CommunityReportService get _service =>
      widget.service ?? communityReportService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stringsLoaded) return;
    _stringsLoaded = true;
    unawaited(_loadStrings(Localizations.localeOf(context).languageCode));
  }

  Future<void> _loadStrings(String locale) async {
    final strings = await ensureCommunityReportStrings(locale);
    if (!mounted) return;
    setState(() => _strings = strings);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.communityMyReports)),
      body: ListenableBuilder(
        listenable: _service,
        builder: (context, _) {
          final reports = _service.myReports();
          if (reports.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.communityNoReports,
                  textAlign: TextAlign.center,
                  style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: reports.length,
            itemBuilder: (context, i) =>
                _CommunityReportCard(report: reports[i], strings: _strings),
          );
        },
      ),
    );
  }
}

class _CommunityReportCard extends StatelessWidget {
  final CommunityReport report;
  final CommunityReportStrings strings;

  const _CommunityReportCard({required this.report, required this.strings});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    // Pending = still in progress (brand colour); approved = a genuinely
    // positive state (success); rejected = closed, not alarming — it takes
    // the muted outline, because red in this app means emergency.
    final (tint, statusIcon) = switch (report.status) {
      CommunityReportStatus.pending => (
        cs.primary,
        Icons.hourglass_top_rounded,
      ),
      CommunityReportStatus.approved => (
        ShongjogTheme.toneFill(context, SemanticTone.success),
        Icons.check_rounded,
      ),
      CommunityReportStatus.rejected => (cs.outline, Icons.block_rounded),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: ShongjogTheme.iconBadge(context, tint: tint),
                  child: Icon(statusIcon, color: tint, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    report.damageType.label(l10n),
                    style: tt.titleMedium,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
                  ),
                  child: Text(
                    report.status.label(l10n, strings),
                    style: tt.labelMedium?.copyWith(color: tint),
                  ),
                ),
              ],
            ),
            if (report.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(report.description, style: tt.bodyMedium),
            ],
            if (report.locationLabel.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                report.locationLabel,
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
            if (report.needsHelp) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.priority_high_rounded, size: 16, color: cs.error),
                  const SizedBox(width: 4),
                  Text(
                    l10n.communityNeedHelp,
                    style: tt.labelMedium?.copyWith(color: cs.error),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
