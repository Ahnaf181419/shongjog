import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../chat/chat_store.dart';
import '../safe_beacon/safety_status_service.dart';
import 'situation_summary_service.dart';

/// AI Situation Summary screen (Module E in docs/AI-FIRST-FEATURES.md).
///
/// Aggregates reports from the live chat history + the safety status
/// service. With nothing to summarize it says so: no sample reports are ever
/// shown, because "SOS, trapped" on this screen must mean a real person.
class SituationSummaryScreen extends StatefulWidget {
  const SituationSummaryScreen({super.key});

  @override
  State<SituationSummaryScreen> createState() => _SituationSummaryScreenState();
}

class _SituationSummaryScreenState extends State<SituationSummaryScreen> {
  String? _summary;
  bool _loading = false;

  /// Cached count future so build() doesn't allocate a fresh Future
  /// every frame (independent-review suggestion 1, 2026-09-09). The
  /// State lives for the lifetime of the screen; _collectReports is
  /// pure-Dart aside from SharedPreferences + safetyStatusService
  /// reads, both of which are deterministic within a single session.
  late final Future<int> _reportCountFuture;

  /// Aggregate the live data sources into a single report list for the
  /// summarizer. Empty in a fresh install; filled when there is chat
  /// history or a safety report.
  Future<List<SituationReport>> _collectReports() async {
    final out = <SituationReport>[];

    // 1. Safety reports: my own + every report seen this session.
    for (final r in safetyStatusService.all) {
      out.add(SituationReport(
        query: r.status == SafetyReport.dangerStatus
            ? 'জরুরি: ${r.note.isNotEmpty ? r.note : r.userName}'
            : 'নিরাপদ: ${r.userName}',
        source: 'safety',
        when: r.timestamp,
      ));
    }

    // 2. Recent chat history (user queries only — model answers would
    // just duplicate the user query).
    try {
      final messages = await ChatStore().load();
      for (final m in messages.reversed.take(10)) {
        if (m.isUser) {
          out.add(SituationReport(
            query: m.text,
            source: 'chat',
            when: DateTime.now(),
          ));
        }
      }
    } catch (_) {
      // ChatStore failure (no FS, corrupt file, etc.) — keep the safety
      // reports. Don't fail the whole summary for a chat-history glitch.
    }

    return out;
  }

  Future<void> _generate() async {
    setState(() => _loading = true);
    final reports = await _collectReports();
    final s = await generateSituationSummary(reports);
    if (!mounted) return;
    setState(() {
      _summary = s;
      _loading = false;
    });
  }

  @override
  void initState() {
    super.initState();
    _reportCountFuture = _collectReports().then((r) => r.length);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).situationTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _summary != null
              ? _ResultView(
                  summary: _summary!,
                  onReset: () => setState(() => _summary = null),
                )
              : _buildIntro(),
    );
  }

  Widget _buildIntro() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FutureBuilder<int>(
          future: _reportCountFuture,
          builder: (context, snap) {
            final n = snap.data;
            if (n == null) return const SizedBox.shrink();
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.summarize_outlined,
                    size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  n == 0
                      ? l10n.summaryEmpty
                      : l10n.situationIntro(
                          numberForLocale(n, l10n.localeName)),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
                if (n > 0) ...[
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _generate,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(l10n.situationGenerate),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  final String summary;
  final VoidCallback onReset;
  const _ResultView({required this.summary, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(ShongjogTheme.radiusSm),
            ),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded,
                    color: Theme.of(context).colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context).situationResultHeading,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(summary, style: const TextStyle(fontSize: 15, height: 1.6)),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onReset,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(AppLocalizations.of(context).situationRetry),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(AppLocalizations.of(context).situationDone),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}