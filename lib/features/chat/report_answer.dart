import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/theme.dart';
import '../../core/answer_report_service.dart';
import '../../l10n/app_localizations.dart';

/// "This AI text is wrong or harmful", under every text a model wrote. Google
/// Play asks for it, and it is how the people who run the app hear of one.
class ReportAnswerButton extends StatefulWidget {
  const ReportAnswerButton(this.answer,
      {super.key, this.question = '', this.service});

  final String answer;
  final String question;

  /// Injectable for tests; the app uses the shared [answerReportService].
  final AnswerReportService? service;

  @override
  State<ReportAnswerButton> createState() => _ReportAnswerButtonState();
}

class _ReportAnswerButtonState extends State<ReportAnswerButton> {
  bool _reported = false;

  Future<void> _report() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.reportAnswerTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.reportAnswerNote),
            const SizedBox(height: ShongjogTheme.space2),
            for (final (reason, label) in [
              ('wrong', l10n.consoleReasonWrong),
              ('dangerous', l10n.consoleReasonDangerous),
              ('offensive', l10n.consoleReasonOffensive),
              ('other', l10n.consoleReasonOther),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                onTap: () => Navigator.pop(ctx, reason),
              ),
          ],
        ),
        actions: [
          TextButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    // Offline the answer takes seconds, so the button does not wait for it.
    setState(() => _reported = true);
    final accepted = await (widget.service ?? answerReportService).send(
        question: widget.question, answer: widget.answer, reason: reason);
    if (accepted) return;
    if (mounted) setState(() => _reported = false);
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportAnswerFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _reported
        ? Padding(
            padding: const EdgeInsets.all(ShongjogTheme.space3),
            child: Semantics(
              liveRegion: true,
              child: Text(l10n.reportAnswerDone,
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
          )
        : TextButton.icon(
            onPressed: _report,
            icon: const Icon(Icons.flag_rounded, size: 18),
            label: Text(l10n.reportAnswer),
          );
  }
}
