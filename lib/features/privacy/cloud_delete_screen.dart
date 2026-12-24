import 'package:flutter/material.dart'; // ignore: deprecated_member_use
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../my_data/my_data.dart';
import '../my_data/tile_card.dart';
import 'cloud_data.dart';

/// Deletes what this phone sent to the app's server, then says plainly what is
/// gone and what is not.
class CloudDeleteScreen extends StatefulWidget {
  const CloudDeleteScreen({super.key, this.data});

  /// Injected in tests.
  final CloudData? data;

  @override
  State<CloudDeleteScreen> createState() => _CloudDeleteScreenState();
}

class _CloudDeleteScreenState extends State<CloudDeleteScreen> {
  late final _data = widget.data ?? CloudData();

  /// Read before deleting: afterwards nobody is signed in.
  late final String? _reference = _data.reference;

  CloudDeletion? _result;
  bool _understood = false;
  bool _busy = false;

  bool get _accountGone {
    final r = _result;
    return r != null &&
        !r.interrupted &&
        !r.refused.contains(CloudPart.account);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _delete({bool accountAnyway = false}) async {
    _reference; // reads it now
    setState(() => _busy = true);
    final result = await _data.deleteMine(accountAnyway: accountAnyway);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
  }

  /// Without its account the app hears no announcements. Starting again gives
  /// it a new, empty one.
  Future<void> _restart() async {
    if (!await MyData.restartApp()) await SystemNavigator.pop();
  }

  String _name(CloudPart p, AppLocalizations l10n) => switch (p) {
        CloudPart.statuses => l10n.trustCloudPartStatuses,
        CloudPart.photos => l10n.trustCloudPartPhotos,
        CloudPart.damage => l10n.trustCloudPartDamage,
        CloudPart.contacts => l10n.trustCloudPartContacts,
        CloudPart.campaigns => l10n.trustCloudPartCampaigns,
        CloudPart.answers => l10n.trustCloudPartAnswers,
        CloudPart.listing => l10n.trustCloudPartListing,
        CloudPart.account => l10n.trustCloudPartAccount,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    return PopScope(
      canPop: !_busy && !_accountGone,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _accountGone) _restart();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.trustCloudTitle)),
        body: _busy
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: ShongjogTheme.space4,
                  children: [
                    const CircularProgressIndicator(),
                    Semantics(
                        liveRegion: true, child: Text(l10n.trustCloudWorking)),
                  ],
                ),
              )
            : AppList(
                // A new answer is read from its top.
                key: ValueKey(result),
                children: result == null || result.interrupted
                    ? _before(l10n, stopped: result != null)
                    : _after(l10n, result)),
      ),
    );
  }

  Widget _alert(String message) => Container(
        decoration: ShongjogTheme.toneChip(context, SemanticTone.danger),
        padding: const EdgeInsets.all(ShongjogTheme.space4),
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: ShongjogTheme.toneInk(context, SemanticTone.danger)),
          ),
        ),
      );

  List<Widget> _before(AppLocalizations l10n, {required bool stopped}) {
    final text = Theme.of(context).textTheme;
    return [
      _alert(stopped ? l10n.trustCloudInterrupted : l10n.trustCloudDanger),
      Text(l10n.trustCloudIntro, style: text.bodyMedium),
      SectionLabel(l10n.myDataGoes),
      AppCard(child: Text(l10n.trustCloudGoesList, style: text.bodyMedium)),
      SectionLabel(l10n.myDataStays),
      AppCard(child: Text(l10n.trustCloudStaysList, style: text.bodyMedium)),
      Text(l10n.trustCloudReportsOff, style: text.bodyMedium),
      TileCard(children: [
        CheckboxListTile(
          title: Text(l10n.myDataUnderstood),
          value: _understood,
          onChanged: (v) => setState(() => _understood = v ?? false),
        ),
      ]),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: ShongjogTheme.toneFill(context, SemanticTone.danger),
          foregroundColor:
              ShongjogTheme.onToneFill(context, SemanticTone.danger),
        ),
        onPressed: _understood ? () => _say(l10n.myDataHoldHint) : null,
        onLongPress: _understood ? _delete : null,
        icon: const Icon(Icons.delete_forever_rounded),
        label: Text(l10n.myDataHold),
      ),
    ];
  }

  List<Widget> _after(AppLocalizations l10n, CloudDeletion result) {
    final text = Theme.of(context).textTheme;
    String n(int v) => numberForLocale(v, l10n.localeName);
    final onlyAccountLeft = result.refused.length == 1 &&
        result.refused.contains(CloudPart.account);
    return [
      Text(l10n.trustCloudCount(n(result.deleted)), style: text.titleLarge),
      if (result.emptied > 0)
        Text(l10n.trustCloudEmptied(n(result.emptied)), style: text.bodyMedium),
      Text(l10n.trustCloudReportsOff, style: text.bodyMedium),
      if (result.refused.isEmpty)
        Text(l10n.trustCloudAllGone, style: text.bodyMedium)
      else ...[
        SectionLabel(l10n.trustCloudRefused),
        AppCard(
          child: Text(
            [
              for (final p in CloudPart.values)
                if (result.refused.contains(p)) '• ${_name(p, l10n)}',
            ].join('\n'),
            style: text.bodyMedium,
          ),
        ),
        Text(l10n.trustCloudRefusedWhy, style: text.bodyMedium),
        if (_reference case final String number) ...[
          SelectableText(number, style: text.titleMedium),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: number));
              if (mounted) _say(l10n.trustCloudCopied);
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(l10n.trustCloudCopy),
          ),
        ],
        if (!_accountGone && !onlyAccountLeft) ...[
          Text(l10n.trustCloudAccountKept, style: text.bodyMedium),
          OutlinedButton.icon(
            onPressed: () => _say(l10n.myDataHoldHint),
            onLongPress: () => _delete(accountAnyway: true),
            icon: const Icon(Icons.no_accounts_rounded),
            label: Text(l10n.trustCloudAccountAnyway),
          ),
        ],
      ],
      FilledButton(
        onPressed: _accountGone ? _restart : () => Navigator.pop(context),
        child: Text(_accountGone ? l10n.trustCloudRestart : l10n.close),
      ),
    ];
  }
}
