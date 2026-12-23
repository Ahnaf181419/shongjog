import 'package:flutter/material.dart';

import '../../app/ui.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../my_data/tile_card.dart';
import 'lock_card.dart';

/// Turns the lock-screen card on and off, after saying plainly who can read
/// it. The person sees the exact text before it goes up.
class LockCardScreen extends StatefulWidget {
  const LockCardScreen({super.key});

  @override
  State<LockCardScreen> createState() => _LockCardScreenState();
}

class _LockCardScreenState extends State<LockCardScreen> {
  List<HouseholdMember>? _members;
  String? _person;
  String? _call;
  Set<LockCardField> _fields = {LockCardField.blood, LockCardField.notes};
  bool _on = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final members = (await HouseholdStore.load()).members;
    // What is really showing, not what was once chosen. This also follows a
    // changed name.
    final on = await LockCard.refresh();
    final saved = await LockCard.choice();
    if (!mounted) return;
    String? id(String? who) => switch (LockCardChoice.find(members, who)) {
          final m? => LockCardChoice.idOf(m),
          null => null,
        };
    setState(() {
      _members = members;
      _on = on;
      _person = id(saved?.person) ??
          (members.isEmpty ? null : LockCardChoice.idOf(members.first));
      _call = id(saved?.callName);
      if (saved != null) _fields = saved.fields;
    });
  }

  LockCardChoice get _choice => LockCardChoice(
      person: _person ?? '', fields: _fields, callName: _call);

  Future<void> _set(bool on) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final ok = await LockCard.set(on ? _choice : null);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _on = on && ok;
    });
    messenger.showSnackBar(SnackBar(
        content: Text(!ok
            ? l10n.pairLockFailed
            : on
                ? l10n.pairLockDone
                : l10n.pairLockRemoved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final members = _members;
    if (members == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.pairLockTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final card = lockCardText(l10n, _choice, members);
    final callable = members.where((m) =>
        LockCardChoice.idOf(m) != _person && (m.phone?.trim().isNotEmpty ?? false));
    String field(LockCardField f) => switch (f) {
          LockCardField.age => l10n.householdMemberAge,
          LockCardField.blood => l10n.householdMemberBloodGroup,
          LockCardField.notes => l10n.householdMemberMedicalNotes,
        };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pairLockTitle)),
      body: AppList(children: [
        Text(l10n.pairLockWarning, style: text.titleMedium),
        Text(l10n.pairLockLimits, style: text.bodyMedium),
        if (members.isEmpty)
          Text(l10n.pairLockNobody, style: text.bodyMedium)
        else ...[
          SectionLabel(l10n.pairLockPerson),
          TileCard(children: [
            RadioGroup<String>(
              groupValue: _person,
              onChanged: (v) => setState(() {
                _person = v;
                if (_call == v) _call = null;
              }),
              child: Column(children: [
                for (final m in members)
                  RadioListTile<String>(
                      value: LockCardChoice.idOf(m), title: Text(m.name)),
              ]),
            ),
          ]),
          SectionLabel(l10n.pairLockFields),
          TileCard(children: [
            for (final f in LockCardField.values)
              CheckboxListTile(
                title: Text(field(f)),
                value: _fields.contains(f),
                onChanged: (on) => setState(() => _fields =
                    on == true ? {..._fields, f} : ({..._fields}..remove(f))),
              ),
          ]),
          if (callable.isNotEmpty) ...[
            SectionLabel(l10n.pairLockCall),
            TileCard(children: [
              RadioGroup<String>(
                groupValue: _call ?? '',
                onChanged: (v) =>
                    setState(() => _call = v == '' ? null : v),
                child: Column(children: [
                  for (final m in callable)
                    RadioListTile<String>(
                      value: LockCardChoice.idOf(m),
                      title: Text(m.name),
                      subtitle: Text(m.phone!),
                    ),
                  RadioListTile<String>(
                      value: '', title: Text(l10n.pairLockNoCall)),
                ]),
              ),
            ]),
          ],
          SectionLabel(l10n.pairLockPreview),
          AppCard(
            child: Text(
                card == null ? l10n.pairLockEmpty : '${card.$1}\n${card.$2}',
                style: text.bodyMedium),
          ),
          FilledButton.icon(
            onPressed: _busy || card == null ? null : () => _set(true),
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(_on ? l10n.pairLockUpdate : l10n.pairLockOn),
          ),
        ],
        if (_on)
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _set(false),
            icon: const Icon(Icons.visibility_off_rounded),
            label: Text(l10n.pairLockOff),
          ),
      ]),
    );
  }
}
