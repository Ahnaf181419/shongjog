// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/bangla_numerals.dart';
import '../../l10n/app_localizations.dart';
import '../planner/form_widgets.dart';
import 'household_models.dart';
import 'household_store.dart';

/// Full-screen form for ONE household member — add mode, or edit mode
/// when [memberIndex] addresses an existing member.
///
/// Save is gated (not message-validated): the button stays disabled until
/// name + relation are non-empty and age is numeric or empty. The
/// generated l10n set has no household validator strings, and a disabled
/// save is its own explanation for a form whose two required fields are
/// on screen at once.
///
/// Save always builds a FRESH [HouseholdMember] rather than `copyWith` —
/// that is the model's documented way to clear an optional field.
class HouseholdMemberEditorScreen extends StatefulWidget {
  const HouseholdMemberEditorScreen({super.key, this.memberIndex});

  /// Which member this form edits, or null to append a new one.
  final int? memberIndex;

  @override
  State<HouseholdMemberEditorScreen> createState() =>
      _HouseholdMemberEditorScreenState();
}

class _HouseholdMemberEditorScreenState
    extends State<HouseholdMemberEditorScreen> {
  final _nameController = TextEditingController();
  final _relationController = TextEditingController();
  final _ageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();

  bool _needsHelp = false;

  /// null = no blood group; '' is the dropdown's explicit "none" pick.
  String? _bloodGroup;

  /// How many people are known only as a number, and whether the new member
  /// is one of them.
  int _extra = 0;
  bool _counted = true;

  /// What is not on this form, kept through an edit.
  HouseholdMember? _original;

  bool _loaded = false;
  String? _title;

  static const _bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _relationController.dispose();
    _ageController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await HouseholdStore.load();
    if (!mounted) return;
    final i = widget.memberIndex;
    final m =
        (i != null && i >= 0 && i < profile.members.length)
            ? profile.members[i]
            : null;
    setState(() {
      _original = m;
      _extra = m == null ? profile.extraPeople.people : 0;
      if (m != null) {
        _nameController.text = m.name;
        _relationController.text = m.relation;
        _ageController.text = m.age?.toString() ?? '';
        _phoneController.text = m.phone ?? '';
        _notesController.text = m.medicalNotes ?? '';
        _needsHelp = m.needsHelpMoving;
        _bloodGroup = m.bloodGroup;
        _title = m.name.isNotEmpty ? m.name : null;
      }
      _loaded = true;
    });
  }

  bool get _ageValid {
    final t = _ageController.text.trim();
    return t.isEmpty || int.tryParse(t) != null;
  }

  bool get _canSave =>
      _nameController.text.trim().isNotEmpty &&
      _relationController.text.trim().isNotEmpty &&
      _ageValid;

  Future<void> _save() async {
    if (!_canSave) return;
    final member = HouseholdMember(
      name: _nameController.text.trim(),
      relation: _relationController.text.trim(),
      age: int.tryParse(_ageController.text.trim()),
      phone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      needsHelpMoving: _needsHelp,
      // '' is the dropdown's "none" — stored as a true null.
      bloodGroup:
          (_bloodGroup == null || _bloodGroup!.isEmpty) ? null : _bloodGroup,
      medicalNotes:
          _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      publicKey: _original?.publicKey,
      other: _original?.other ?? const {},
    );
    final i = widget.memberIndex;
    final saved = i == null
        ? await HouseholdStore.addMember(member, counted: _counted)
        : await HouseholdStore.updateMemberAt(i, member);
    if (!mounted) return;
    if (!saved) {
      // Stay: leaving would look like it had been saved.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).planNotSaved)));
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _confirmRemove() async {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.householdMemberRemove),
        content: Text(_nameController.text.trim()),
        actions: [
          TextButton(
            style: ShongjogTheme.dialogAction(),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.error,
              foregroundColor: cs.onError,
            ).merge(ShongjogTheme.dialogAction()),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final i = widget.memberIndex;
    if (i != null) await HouseholdStore.removeMemberAt(i);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_title ?? l10n.householdMemberAdd),
      ),
      body: _loaded
          ? ListView(
              padding: const EdgeInsets.all(ShongjogTheme.space4),
              children: [
                if (_extra > 0) ...[
                  ToggleRow(
                    label: l10n.planOneOfCounted(
                        numberForLocale(_extra, l10n.localeName)),
                    value: _counted,
                    onChanged: (v) => setState(() => _counted = v),
                  ),
                  const SizedBox(height: ShongjogTheme.space4),
                ],
                TextField(
                  controller: _nameController,
                  maxLength: 50,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.householdMemberName,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space4),
                TextField(
                  controller: _relationController,
                  maxLength: 30,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.householdMemberRelation,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space4),
                TextField(
                  controller: _ageController,
                  keyboardType: TextInputType.number,
                  maxLength: 3,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.householdMemberAge,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space4),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 14,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    // No household-specific phone key in the generated
                    // set — the profile screen's label is the same field.
                    labelText: l10n.phoneLabel,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space2),
                ToggleRow(
                  label: l10n.householdMemberNeedsHelp,
                  value: _needsHelp,
                  onChanged: (v) => setState(() => _needsHelp = v),
                ),
                const SizedBox(height: ShongjogTheme.space4),
                DropdownButtonFormField<String>(
                  initialValue: _bloodGroup,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.householdMemberBloodGroup,
                  ),
                  // '—' is the "none" pick: the generated l10n set has no
                  // household key for it, and an em dash is script-neutral.
                  items: [
                    // Plus one an older build let them type.
                    for (final g in {..._bloodGroups, ?_original?.bloodGroup})
                      DropdownMenuItem(value: g, child: Text(g)),
                    const DropdownMenuItem(value: '', child: Text('—')),
                  ],
                  onChanged: (v) => setState(() => _bloodGroup = v),
                ),
                const SizedBox(height: ShongjogTheme.space4),
                TextField(
                  controller: _notesController,
                  maxLines: 4,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    labelText: l10n.householdMemberMedicalNotes,
                  ),
                ),
                const SizedBox(height: ShongjogTheme.space5),
                // Gated save: controllers are ValueNotifiers, so the
                // button repaints as the form becomes valid (the same
                // listener the planner's StepperRow relies on).
                ListenableBuilder(
                  listenable: Listenable.merge([
                    _nameController,
                    _relationController,
                    _ageController,
                  ]),
                  builder: (context, _) => FilledButton(
                    onPressed: _canSave ? _save : null,
                    child: Text(l10n.householdMemberSave),
                  ),
                ),
                if (widget.memberIndex != null) ...[
                  const SizedBox(height: ShongjogTheme.space4),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: _confirmRemove,
                    icon: const Icon(Icons.delete_rounded),
                    label: Text(l10n.householdMemberRemove),
                  ),
                ],
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
