import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/crash_log.dart';
import '../../l10n/app_localizations.dart';
import 'cloud_delete_screen.dart';
import 'online_choice_screen.dart';

Future<void> openPrivacy(BuildContext context) => _open(context, const PrivacyScreen());

Future<void> _open(BuildContext context, Widget screen) =>
    Navigator.push(context, AppPageRoute<void>(builder: (_) => screen));

/// Everything about who sees what, in one place in Settings.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trustTitle)),
      body: AppList(children: [
        ActionTile(
          icon: Icons.tune_rounded,
          title: l10n.trustOnlineTitle,
          subtitle: l10n.trustOnlineTileDesc,
          onTap: () => openOnlineChoice(context),
        ),
        ActionTile(
          icon: Icons.policy_rounded,
          title: l10n.trustPolicyTitle,
          subtitle: l10n.trustPolicyTileDesc,
          onTap: () => _open(context, const PrivacyPolicyScreen()),
        ),
        ActionTile(
          icon: Icons.bug_report_rounded,
          title: l10n.trustCrashTitle,
          subtitle: l10n.trustCrashTileDesc,
          onTap: () => _open(context, const CrashLogScreen()),
        ),
        ActionTile(
          icon: Icons.cloud_off_rounded,
          tone: SemanticTone.danger,
          title: l10n.trustCloudTitle,
          subtitle: l10n.trustCloudTileDesc,
          onTap: () => _open(context, const CloudDeleteScreen()),
        ),
      ]),
    );
  }
}

/// Holds both languages; `docs/privacy/privacy-policy.md` is a copy that a
/// test keeps equal.
const policyAsset = 'assets/data/privacy-policy.md';
const _languageBreak = '<!-- English -->';

/// The part of the policy in the reader's language, line by line.
@visibleForTesting
List<String> policyLines(String source, String languageCode) {
  final parts = source.split(_languageBreak);
  return [
    for (final line in (languageCode == 'en' ? parts.last : parts.first)
        .split('\n')
        .map((l) => l.trim()))
      if (line.isNotEmpty) line,
  ];
}

class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  final Future<String> _source = rootBundle.loadString(policyAsset);

  Widget _line(String line, TextTheme text) {
    // Only what the file uses: headings, list items and plain paragraphs.
    if (line.startsWith('#')) {
      return Semantics(
        header: true,
        child: Text(line.replaceFirst(RegExp(r'^#+ '), ''),
            style: line.startsWith('# ') ? text.titleLarge : text.titleMedium),
      );
    }
    return Text(line.replaceFirst(RegExp('^- '), '• '), style: text.bodyMedium);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trustPolicyTitle)),
      body: FutureBuilder(
        future: _source,
        builder: (context, snap) => AppList(children: [
          if (snap.hasError) Text(l10n.trustPolicyMissing),
          if (snap.data case final String source)
            for (final line in policyLines(source, l10n.localeName))
              _line(line, text),
        ]),
      ),
    );
  }
}

class CrashLogScreen extends StatefulWidget {
  const CrashLogScreen({super.key, this.log});

  /// Injected in tests.
  final CrashLog? log;

  @override
  State<CrashLogScreen> createState() => _CrashLogScreenState();
}

class _CrashLogScreenState extends State<CrashLogScreen> {
  late final _log = widget.log ?? crashLog;

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _log.clear();
    } catch (_) {
      messenger
          .showSnackBar(SnackBar(content: Text(l10n.trustCrashDeleteFailed)));
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final notes = _log.notes;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trustCrashTitle)),
      body: AppList(children: [
        Text(l10n.trustCrashIntro, style: text.bodyMedium),
        if (notes.isEmpty)
          Text(l10n.trustCrashNone, style: text.titleMedium)
        else ...[
          OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: notes.join('\n\n')));
              messenger
                  .showSnackBar(SnackBar(content: Text(l10n.trustCloudCopied)));
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(l10n.trustCrashCopy),
          ),
          OutlinedButton.icon(
            onPressed: _clear,
            icon: const Icon(Icons.delete_rounded),
            label: Text(l10n.trustCrashDelete),
          ),
          for (final note in notes)
            AppCard(child: SelectableText('$note', style: text.bodySmall)),
        ],
      ]),
    );
  }
}
