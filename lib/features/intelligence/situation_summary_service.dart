import 'package:flutter/foundation.dart';

import '../../core/model_manager.dart';
import 'situation_summary_strings_loader.dart';
import '../../core/bangla_numerals.dart';

/// A single data point for the situation summary.
class SituationReport {
  final String query;
  final String source; // 'chat' | 'sos' | 'manual'
  final DateTime when;

  const SituationReport({
    required this.query,
    required this.source,
    required this.when,
  });

  /// Convenience for fresh reports.
  factory SituationReport.now({
    required String query,
    required String source,
  }) =>
      SituationReport(query: query, source: source, when: DateTime.now());
}

/// Build the summarization prompt. Returns null if [reports] is empty.
String? buildSituationPrompt(
  List<SituationReport> reports, {
  SituationSummaryStrings? s,
}) {
  final strings = s ?? cachedSituationSummary;
  if (reports.isEmpty) return null;
  final buf = StringBuffer();
  buf.writeln(strings.systemRole);
  buf.writeln();
  buf.writeln(strings.bulletCommon);
  buf.writeln(strings.bulletPriority);
  buf.writeln(strings.bulletAction);
  buf.writeln();
  buf.writeln(strings.reportHeader.replaceAll('{count}', '${reports.length}'));
  for (final r in reports) {
    buf.writeln(strings.reportEntry
        .replaceAll('{source}', r.source)
        .replaceAll('{query}', r.query));
  }
  buf.writeln();
  buf.write(strings.summaryLabel);
  return buf.toString();
}

/// Deterministic fallback summary that aggregates incident counts.
String fallbackSituationSummary(
  List<SituationReport> reports, {
  SituationSummaryStrings? s,
  String? locale,
}) {
  final strings = s ?? cachedSituationSummary;
  if (reports.isEmpty) {
    return strings.fallbackEmpty;
  }
  final isBn = locale != null
      ? locale.toLowerCase().startsWith('bn')
      : (!strings.fallbackTitle.toLowerCase().contains('situation summary'));
  final localeTag = isBn ? 'bn' : 'en';
  final sosCount = reports.where((r) => r.source == 'sos').length;
  final chatCount = reports.length - sosCount;
  final buf = StringBuffer();
  buf.writeln(strings.fallbackTitle);
  buf.writeln();
  buf.writeln(strings.fallbackTotal.replaceAll('{count}', numberForLocale(reports.length, localeTag)));
  if (sosCount > 0) {
    buf.writeln(strings.fallbackSos.replaceAll('{count}', numberForLocale(sosCount, localeTag)));
  }
  if (chatCount > 0) {
    buf.writeln(strings.fallbackChat.replaceAll('{count}', numberForLocale(chatCount, localeTag)));
  }
  buf.writeln();
  if (sosCount > 0) {
    buf.writeln(strings.fallbackSosPriority);
  } else {
    buf.writeln(strings.fallbackRoutine);
  }
  return buf.toString();
}

/// Generate a summary via the on-device model; fall back to the
/// deterministic summary on any failure. The UI never sees empty.
Future<String> generateSituationSummary(
  List<SituationReport> reports, {
  SituationSummaryStrings? s,
  String? locale,
}) async {
  final strings = s ?? cachedSituationSummary;
  if (reports.isEmpty) {
    return fallbackSituationSummary(const [], s: strings, locale: locale);
  }

  // Same tier discipline as the planner/kit/risk services: try the
  // on-device model when a variant is on disk, else (or on any failure)
  // the deterministic aggregation. The prompt used to be built and
  // discarded here — the model path is now actually wired.
  final prompt = buildSituationPrompt(reports, s: strings);
  if (prompt != null) {
    try {
      final shouldTryDevice =
          modelManager.isReady || await modelManager.isAnyOnDisk();
      if (shouldTryDevice) {
        final raw = await modelManager.generate(prompt);
        final cleaned = _clean(raw);
        if (cleaned.isNotEmpty) {
          debugPrint('[SitSummary] model len=${cleaned.length}');
          return cleaned;
        }
      }
    } catch (e) {
      debugPrint('[SitSummary] model failed, using fallback: $e');
    }
  }

  final summary = fallbackSituationSummary(reports, s: strings, locale: locale);
  debugPrint('[SitSummary] fallback len=${summary.length}');
  return summary;
}

/// Strip control tokens + turn markers from the model output.
/// Same cleanup the planner/kit/risk services apply to raw generations.
String _clean(String raw) {
  var s = raw;
  // Remove thinking-channel leaks.
  s = s.replaceAll(
      RegExp(r'<\|channel\|>thinking.*?(?=<\|channel\|>final|$)',
          dotAll: true),
      '');
  // Remove any remaining channel tags.
  s = s.replaceAll(RegExp(r'<\|[^|]*\|>'), '');
  return s.trim();
}
