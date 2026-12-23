// material.dart is the repo-wide import; see crisis_mode.dart.
import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import 'form_widgets.dart';
import 'risk_prompt_builder.dart';

/// The questions the planner, the kit and the risk check share, filled in from
/// the household. What is answered here goes back into it.
class FamilyForm extends StatefulWidget {
  const FamilyForm({
    super.key,
    required this.home,
    required this.onSave,
    required this.saveLabel,
    this.missingOnly = false,
    this.risk = false,
  });

  final HouseholdProfile home;

  /// Gets the change to make, not the result: the household may have gained a
  /// member while the form was open.
  final Future<void> Function(HouseholdProfile Function(HouseholdProfile))
      onSave;
  final String saveLabel;

  /// Leave out the questions [home] already answers.
  final bool missingOnly;

  /// Ask what the risk check needs instead of health and pets.
  final bool risk;

  @override
  State<FamilyForm> createState() => _FamilyFormState();
}

class _FamilyFormState extends State<FamilyForm> {
  late final HouseholdProfile _home = widget.home;
  late final bool _askPeople = !widget.missingOnly || _home.people == 0;
  late final bool _askType =
      !widget.missingOnly || _home.homeType == HomeType.unknown;

  late final _total = TextEditingController(text: '${_home.people}');
  late final _children = TextEditingController(text: '${_home.children}');
  late final _elderly = TextEditingController(text: '${_home.elderly}');
  late final _floor = TextEditingController(text: '${_home.floor ?? 0}');
  late final _health =
      TextEditingController(text: _home.healthNotes.join(', '));

  late HomeType _type = _home.homeType;
  late bool _pets = _home.hasPets;
  late bool _river = _home.nearRiver;
  late bool _coast = _home.nearCoast;
  late FloodHistory _floods = RiskInputs.of(_home).previousFloods;
  late Elevation _elevation = RiskInputs.of(_home).elevation;

  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_total, _children, _elderly, _floor, _health]) {
      c.dispose();
    }
    super.dispose();
  }

  int _n(TextEditingController c) => int.tryParse(c.text) ?? 0;

  HouseholdProfile _apply(HouseholdProfile now) {
    final counted = _askPeople
        ? now.withCounts(
            total: _n(_total), children: _n(_children), elderly: _n(_elderly))
        : now;
    return counted.copyWith(
      homeType: _askType ? _type : null,
      floor: _askType && _type == HomeType.apartment ? _n(_floor) : null,
      nearRiver: _river,
      nearCoast: _coast,
      hasPets: widget.risk ? null : _pets,
      healthNotes: widget.risk
          ? null
          : [
              for (final s in _health.text.split(','))
                if (s.trim().isNotEmpty) s.trim(),
            ],
      floodHistory: widget.risk ? _floods.name : null,
      elevation: widget.risk ? _elevation.name : null,
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final missing = _askPeople &&
            _n(_total) + _n(_children) + _n(_elderly) == 0
        ? l10n.kitFamilySizeHint
        : widget.risk && _askType && _type == HomeType.unknown
            ? l10n.planChooseHome
            : null;
    if (missing != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(missing)));
      return;
    }
    setState(() => _saving = true);
    await widget.onSave(_apply);
    if (mounted) setState(() => _saving = false);
  }

  Widget _chips<T>(List<T> values, T selected, String Function(T) label,
          ValueChanged<T> onPick) =>
      Wrap(
        spacing: 8,
        children: [
          for (final v in values)
            ChoiceChip(
              label: Text(label(v)),
              selected: selected == v,
              onSelected: (_) => setState(() => onPick(v)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final members = _home.members;
    const gap = SizedBox(height: 16);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_askPeople) ...[
            SectionLabel(l10n.plannerFamilyInfo),
            StepperRow(
                label: l10n.plannerTotalMembers,
                controller: _total,
                min: members.length,
                max: 20),
            StepperRow(
                label: l10n.plannerChildren,
                controller: _children,
                min: members.where((m) => m.isChild).length,
                max: 15),
            StepperRow(
                label: l10n.plannerElderly,
                controller: _elderly,
                min: members.where((m) => m.isElderly).length,
                max: 15),
            if (members.isNotEmpty)
              Text(
                  l10n.planNamedCounted(
                      members.map((m) => m.name).join(', ')),
                  style: Theme.of(context).textTheme.bodySmall),
            gap,
          ],
          if (_askType) ...[
            SectionLabel(l10n.plannerHomeType),
            _chips([...HomeType.values]..remove(HomeType.unknown), _type,
                (t) => t.label(l10n), (t) => _type = t),
            if (_type == HomeType.apartment) ...[
              const SizedBox(height: 12),
              StepperRow(
                  label: l10n.plannerFloorNumber, controller: _floor, max: 30),
            ],
            gap,
          ],
          if (widget.risk) ...[
            SectionLabel(l10n.riskFloodHistory),
            _chips(FloodHistory.values, _floods, (f) => f.label(l10n),
                (f) => _floods = f),
            gap,
            SectionLabel(l10n.riskElevation),
            _chips(Elevation.values, _elevation, (e) => e.label(l10n),
                (e) => _elevation = e),
            gap,
          ] else ...[
            SectionLabel(l10n.plannerMedicalConditions),
            TextField(
              controller: _health,
              decoration: InputDecoration(
                hintText: l10n.plannerMedicalHint,
                border: const OutlineInputBorder(),
              ),
            ),
            gap,
          ],
          SectionLabel(l10n.plannerOther),
          if (!widget.risk)
            ToggleRow(
                label: l10n.plannerHasPets,
                value: _pets,
                onChanged: (v) => setState(() => _pets = v)),
          ToggleRow(
              label: l10n.plannerNearbyRiver,
              value: _river,
              onChanged: (v) => setState(() => _river = v)),
          ToggleRow(
              label: l10n.plannerNearCoast,
              value: _coast,
              onChanged: (v) => setState(() => _coast = v)),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(widget.saveLabel),
            ),
          ),
        ],
      ),
    );
  }
}
