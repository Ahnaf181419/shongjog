import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/model_manager.dart';
import '../../core/pending_sms_service.dart';
import '../../l10n/app_localizations.dart';
import 'backup_file.dart';
import 'data_inventory.dart';
import 'my_data.dart';
import 'tile_card.dart';

Future<void> openMyData(BuildContext context) => Navigator.push(
    context, AppPageRoute<void>(builder: (_) => const MyDataScreen()));

/// Take a copy of what this app knows, put one back, or delete it all.
class MyDataScreen extends StatefulWidget {
  const MyDataScreen({super.key});

  @override
  State<MyDataScreen> createState() => _MyDataScreenState();
}

class _MyDataScreenState extends State<MyDataScreen> {
  bool _withChat = false;

  /// What is running, in words, or null.
  String? _busy;

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final password = await showDialog<String>(
        context: context, builder: (_) => const _PasswordDialog(isNew: true));
    if (password == null || !mounted) return;
    setState(() => _busy = l10n.myDataSaving);
    String said;
    try {
      final file =
          await sealBackup(await MyData.collect(chat: _withChat), password);
      final day = DateTime.now().toIso8601String().substring(0, 10);
      said = await MyData.saveFile('shongjog-$day.backup', file)
          ? l10n.myDataSaved
          : l10n.myDataNotSaved;
    } catch (e) {
      debugPrint('[MyData] export failed: ${e.runtimeType}');
      said = l10n.myDataSaveFailed;
    }
    if (!mounted) return;
    setState(() => _busy = null);
    _say(said);
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    try {
      final file = await MyData.pickFile();
      if (file == null) return;
      checkBackup(file);
      if (!mounted) return;
      final password = await showDialog<String>(
          context: context,
          builder: (_) => const _PasswordDialog(isNew: false));
      if (password == null || !mounted) return;
      setState(() => _busy = l10n.myDataOpening);
      final backup = Backup.fromJson(await openBackup(file, password));
      Backup? now;
      try {
        now = await MyData.current();
      } catch (_) {
        // Then the numbers for this phone are left out.
      }
      if (!mounted) return;
      setState(() => _busy = null);
      await Navigator.push(
          context,
          AppPageRoute<void>(
              builder: (_) => RestoreScreen(backup: backup, now: now)));
    } on BackupException catch (e) {
      if (mounted) {
        _say(switch (e.problem) {
          BackupProblem.notABackup => l10n.myDataNotABackup,
          BackupProblem.newerVersion => l10n.myDataNewer,
          BackupProblem.damaged => l10n.myDataDamaged,
          BackupProblem.wrongPassword => l10n.myDataWrongPassword,
        });
      }
    } catch (e) {
      debugPrint('[MyData] import failed: ${e.runtimeType}');
      if (mounted) _say(l10n.myDataOpenFailed);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final busy = _busy;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myDataTitle)),
      body: busy != null
          ? _Working(busy)
          : AppList(children: [
              Text(l10n.myDataIntro, style: text.bodyMedium),
              SectionLabel(l10n.myDataBackup),
              Text(l10n.myDataBackupDesc, style: text.bodyMedium),
              Text(l10n.myDataNotInside, style: text.bodySmall),
              TileCard(children: [
                SwitchListTile(
                  title: Text(l10n.myDataWithChat),
                  value: _withChat,
                  onChanged: (v) => setState(() => _withChat = v),
                ),
              ]),
              FilledButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.save_alt_rounded),
                label: Text(l10n.myDataBackupMake),
              ),
              SectionLabel(l10n.myDataRestore),
              Text(l10n.myDataRestoreDesc, style: text.bodyMedium),
              OutlinedButton.icon(
                onPressed: _import,
                icon: const Icon(Icons.restore_rounded),
                label: Text(l10n.myDataRestoreOpen),
              ),
              SectionLabel(l10n.myDataDelete),
              ActionTile(
                icon: Icons.delete_forever_rounded,
                tone: SemanticTone.danger,
                title: l10n.myDataDelete,
                subtitle: l10n.myDataDeleteDesc,
                onTap: () => Navigator.push(
                    context,
                    AppPageRoute<void>(
                        builder: (_) => const DeleteMyDataScreen())),
              ),
            ]),
    );
  }
}

class _Working extends StatelessWidget {
  const _Working(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(ShongjogTheme.space5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: ShongjogTheme.space4,
            children: [
              const CircularProgressIndicator(),
              Semantics(
                liveRegion: true,
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
            ],
          ),
        ),
      );
}

/// Asks for the backup's password; twice, and at least [_minLength] long, for
/// a new one.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.isNew});

  final bool isNew;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

const _minLength = 8;

class _PasswordDialogState extends State<_PasswordDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _done() {
    final l10n = AppLocalizations.of(context);
    final password = _first.text;
    final error = widget.isNew && password.length < _minLength
        ? l10n.myDataPasswordShort(numberForLocale(_minLength, l10n.localeName))
        : widget.isNew && password != _second.text
            ? l10n.myDataPasswordDiffers
            : null;
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, password);
  }

  TextField _field(TextEditingController c, String label) => TextField(
        controller: c,
        obscureText: !_show,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.isNew ? l10n.myDataPasswordNew : l10n.myDataPassword),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ShongjogTheme.space3,
        children: [
          if (widget.isNew)
            Text(l10n.myDataPasswordWarning, style: text.bodyMedium),
          _field(_first, l10n.myDataPassword),
          if (widget.isNew) _field(_second, l10n.myDataPasswordAgain),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.myDataPasswordShow, style: text.bodyMedium),
            value: _show,
            onChanged: (v) => setState(() => _show = v ?? false),
          ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(_error!,
                  style: text.bodyMedium?.copyWith(
                      color:
                          ShongjogTheme.toneInk(context, SemanticTone.danger))),
            ),
        ],
      ),
      actions: [
        TextButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: _done,
          child: Text(l10n.pairNext),
        ),
      ],
    );
  }
}

String _groupName(DataGroup g, AppLocalizations l10n) => switch (g) {
      DataGroup.me => l10n.myDataGroupMe,
      DataGroup.family => l10n.myDataGroupFamily,
      DataGroup.places => l10n.myDataGroupPlaces,
      DataGroup.contacts => l10n.myDataGroupContacts,
      DataGroup.plans => l10n.myDataGroupPlans,
      DataGroup.settings => l10n.myDataGroupSettings,
      DataGroup.chat => l10n.myDataGroupChat,
    };

/// What is in the backup next to what is on the phone. Only ticked parts are
/// replaced, and the button is the only way to do it.
class RestoreScreen extends StatefulWidget {
  const RestoreScreen({super.key, required this.backup, required this.now});

  final Backup backup;

  /// Null when this phone's own data could not be read.
  final Backup? now;

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  late final Set<DataGroup> _chosen = {...widget.backup.groups};
  bool _busy = false;
  bool _done = false;

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await MyData.restore(widget.backup, _chosen);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger
          .showSnackBar(SnackBar(content: Text(l10n.myDataRestoreFailed)));
      return;
    }
    if (await MyData.restartApp() || !mounted) return;
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    if (_done) return _FinishedScreen(l10n.myDataRestored);
    final made = widget.backup.made?.toLocal();
    String n(int v) => numberForLocale(v, l10n.localeName);
    String? detail(DataGroup g) {
      final there = widget.backup.count(g), here = widget.now?.count(g);
      if (there == null) return null;
      return here == null
          ? l10n.myDataCount(n(there))
          : l10n.myDataCounts(n(there), n(here));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myDataRestore)),
      body: _busy
          ? _Working(l10n.myDataRestoring)
          : AppList(children: [
              if (made != null)
                Text(
                    l10n.myDataMade(
                        '${n(made.day)}/${n(made.month)}/${n(made.year)}'),
                    style: text.titleMedium),
              Text(l10n.myDataReplaceWarning, style: text.bodyMedium),
              TileCard(children: [
                for (final g in DataGroup.values)
                  if (widget.backup.groups.contains(g))
                    CheckboxListTile(
                      title: Text(_groupName(g, l10n)),
                      subtitle: detail(g) == null ? null : Text(detail(g)!),
                      value: _chosen.contains(g),
                      onChanged: (on) => setState(() =>
                          on == true ? _chosen.add(g) : _chosen.remove(g)),
                    ),
              ]),
              Text(l10n.myDataAskAgain, style: text.bodySmall),
              FilledButton.icon(
                onPressed: _chosen.isEmpty ? null : _restore,
                icon: const Icon(Icons.restore_rounded),
                label: Text(l10n.myDataReplace),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
            ]),
    );
  }
}

/// Says exactly what goes and what stays, then deletes on a long press.
class DeleteMyDataScreen extends StatefulWidget {
  const DeleteMyDataScreen({super.key});

  @override
  State<DeleteMyDataScreen> createState() => _DeleteMyDataScreenState();
}

class _DeleteMyDataScreenState extends State<DeleteMyDataScreen> {
  bool _model = false;
  bool _hasModel = false;
  bool _understood = false;
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _look();
  }

  Future<void> _look() async {
    try {
      final any = (await modelManager.getDownloadedVariants()).isNotEmpty ||
          modelManager.isAnyVariantDownloading;
      if (mounted) setState(() => _hasModel = any);
    } catch (_) {
      // Then there is no model to ask about.
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final clean = await MyData.deleteAll(model: _model);
    if (!clean) {
      // Not restarting, so that the person sees it and can try again.
      if (!mounted) return;
      setState(() => _busy = false);
      _say(l10n.myDataDeleteFailed);
      return;
    }
    if (await MyData.restartApp() || !mounted) return;
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    if (_done) return _FinishedScreen(l10n.myDataDeleted);
    final waiting = pendingSmsService.pending;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myDataDelete)),
      body: _busy
          ? _Working(l10n.myDataDeleting)
          : AppList(children: [
              if (waiting > 0)
                Container(
                  decoration:
                      ShongjogTheme.toneChip(context, SemanticTone.danger),
                  padding: const EdgeInsets.all(ShongjogTheme.space4),
                  child: Text(
                    l10n.myDataSmsWaiting(
                        numberForLocale(waiting, l10n.localeName)),
                    style: text.titleMedium?.copyWith(
                        color: ShongjogTheme.toneInk(
                            context, SemanticTone.danger)),
                  ),
                ),
              SectionLabel(l10n.myDataGoes),
              AppCard(
                  child: Text(l10n.myDataGoesList, style: text.bodyMedium)),
              SectionLabel(l10n.myDataStays),
              AppCard(
                  child: Text(l10n.myDataStaysList, style: text.bodyMedium)),
              TileCard(children: [
                if (_hasModel)
                  CheckboxListTile(
                    title: Text(l10n.myDataModel),
                    subtitle: Text(l10n.myDataModelDesc),
                    value: _model,
                    onChanged: (v) => setState(() => _model = v ?? false),
                  ),
                CheckboxListTile(
                  title: Text(l10n.myDataUnderstood),
                  value: _understood,
                  onChanged: (v) => setState(() => _understood = v ?? false),
                ),
              ]),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      ShongjogTheme.toneFill(context, SemanticTone.danger),
                  foregroundColor:
                      ShongjogTheme.onToneFill(context, SemanticTone.danger),
                ),
                onPressed:
                    _understood ? () => _say(l10n.myDataHoldHint) : null,
                onLongPress: _understood ? _delete : null,
                icon: const Icon(Icons.delete_forever_rounded),
                label: Text(l10n.myDataHold),
              ),
            ]),
    );
  }
}

/// Shown when the app cannot start itself again. There is no way back from
/// here: the screens behind still hold the old data.
class _FinishedScreen extends StatelessWidget {
  const _FinishedScreen(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: AppList(children: [
            Text(message, style: text.titleLarge),
            Text(l10n.myDataReopen, style: text.bodyMedium),
            FilledButton(
              onPressed: SystemNavigator.pop,
              child: Text(l10n.close),
            ),
          ]),
        ),
      ),
    );
  }
}
