import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/haptics.dart';
import '../../core/model_manager.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import '../readiness/readiness_card.dart';
import '../readiness/readiness_models.dart';
import '../readiness/readiness_store.dart';
import 'family_form.dart';
import 'family_profile.dart';
import 'form_widgets.dart';
import 'kit_prompt_builder.dart';
import 'kit_strings_loader.dart';
import 'our_plan.dart';
import 'planner_prompt_builder.dart';
import 'planner_service.dart';
import '../chat/report_answer.dart';
import 'planner_strings_loader.dart';

/// Our plan: what the family does and what is in the bag.
///
/// The built-in plan is there at once and needs no network. If a model is on
/// the phone, its text is added below, labelled.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, this.kitFirst = false});

  /// Show the bag above the steps.
  final bool kitFirst;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  static final _stores = Listenable.merge(
      [HouseholdStore.changes, PlanStore.changes, ReadinessStore.changes]);

  bool _loading = true;

  /// Null when it cannot be read.
  HouseholdProfile? _home;
  OurPlan _plan = OurPlan.empty;
  ReadinessState _ticks = ReadinessState.empty;
  Set<String> _listed = const {};
  PlannerStrings _planText = cachedPlanner;
  KitStrings _kitText = cachedKit;

  bool _editing = false;
  bool _writing = false;
  bool _hasModel = false;
  String? _locale;

  FamilyProfile get _family =>
      FamilyProfile.of(_home ?? HouseholdProfile.empty);
  List<PlanItem> get _steps =>
      PlannerPromptBuilder.steps(_family, s: _planText);
  List<PlanItem> get _kit =>
      KitPromptBuilder.items(_family, s: _kitText, locale: _locale);

  @override
  void initState() {
    super.initState();
    // Loads while the form is being filled in.
    unawaited(modelManager.warmUp());
    unawaited(hasDeviceModel().then((has) {
      if (mounted) setState(() => _hasModel = has);
    }));
    _stores.addListener(_load);
  }

  @override
  void dispose() {
    _stores.removeListener(_load);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = AppLocalizations.of(context).localeName;
    if (locale == _locale) return;
    _locale = locale;
    _load();
  }

  Future<void> _load() async {
    final locale = _locale;
    final home = await HouseholdStore.tryLoad();
    final plan = await PlanStore.load();
    final ticks = await ReadinessStore.load();
    final planText = await loadPlannerStrings(locale);
    final kitText = await loadKitStrings(locale);
    final list = await loadReadinessContent(locale);
    if (!mounted || locale != _locale) return;
    setState(() {
      _home = home;
      _plan = plan;
      _ticks = ticks;
      _planText = planText;
      _kitText = kitText;
      _listed = {for (final i in list.items) i.id};
      _loading = false;
    });
    // The family changed somewhere else, so the plan is for other people now.
    if (home != null && home.people > 0 && plan.madeAt != null) {
      final ids = _ids;
      if (plan.people != home.people ||
          plan.items.length != ids.length ||
          !plan.items.containsAll(ids)) {
        await PlanStore.make(home.people, ids);
      }
    }
  }

  Set<String> get _ids => {for (final i in _steps) i.id, for (final i in _kit) i.id};

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save(
      HouseholdProfile Function(HouseholdProfile) change) async {
    final saved = await HouseholdStore.update(change);
    if (!mounted) return;
    if (!saved) return _say(AppLocalizations.of(context).planNotSaved);
    final home = await HouseholdStore.tryLoad();
    if (!mounted || home == null) return;
    setState(() {
      _home = home;
      _editing = false;
    });
    await _create();
  }

  Future<void> _create() async {
    final saved = await PlanStore.make(_family.familySize, _ids);
    if (!mounted) return;
    if (!saved) return _say(AppLocalizations.of(context).planNotSaved);
    await _askAi();
  }

  /// Adds the model's own text under the built-in lines. Saved as soon as it
  /// is there, also when the person has left the screen.
  Future<void> _askAi() async {
    if (_writing || !await hasDeviceModel()) return;
    if (!mounted) return;
    setState(() => _writing = true);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final family = _family;
    final steps = PlannerPromptBuilder.buildPlan(family, s: _planText);
    final kit = KitPromptBuilder.buildPrompt(family, s: _kitText);
    var wrote = false;
    for (final forKit in [widget.kitFirst, !widget.kitFirst]) {
      final raw = await askDeviceModel(forKit ? kit : steps);
      if (raw == null) continue;
      wrote = true;
      await PlanStore.update((p) => forKit
          ? p.copyWith(aiKit: AiLine.parse(raw, p.aiKit))
          : p.copyWith(aiSteps: AiLine.parse(raw, p.aiSteps)));
    }
    if (!mounted) return;
    setState(() => _writing = false);
    if (!wrote) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.planAiFailed)));
    }
  }

  bool _isDone(String id) =>
      _listed.contains(id) ? _ticks.isChecked(id) : _plan.done.contains(id);

  /// Painted first, saved right after.
  void _toggle(String id) {
    unawaited(HapticService.mediumTap());
    if (_listed.contains(id)) {
      setState(() => _ticks = _ticks.toggle(id));
      unawaited(ReadinessStore.toggle(id));
    } else {
      _change((p) => p.toggled(id));
    }
  }

  void _change(OurPlan Function(OurPlan) change) {
    final l10n = AppLocalizations.of(context);
    setState(() => _plan = change(_plan));
    unawaited(PlanStore.update(change).then((saved) {
      if (mounted && !saved) _say(l10n.planNotSaved);
    }));
  }

  void _toggleAi(int i, {required bool kit}) {
    unawaited(HapticService.mediumTap());
    final text = (kit ? _plan.aiKit : _plan.aiSteps)[i].text;
    List<AiLine> flip(List<AiLine> lines) => [
          for (final l in lines)
            l.text == text ? AiLine(text, tick: l.tick, done: !l.done) : l,
        ];
    _change((p) => kit
        ? p.copyWith(aiKit: flip(p.aiKit))
        : p.copyWith(aiSteps: flip(p.aiSteps)));
  }

  Future<void> _pickDate(String id) async {
    final now = DateTime.now();
    final old = _plan.checkAgain[id];
    final picked = await showDatePicker(
      context: context,
      helpText: AppLocalizations.of(context).planCheckAgain,
      firstDate: now,
      lastDate: DateTime(now.year + 5, now.month, now.day),
      // Only where the calendar opens; the date on the pack is theirs to pick.
      initialDate: old != null && old.isAfter(now)
          ? old
          : now.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) _change((p) => p.checking(id, picked));
  }

  /// The built-in lines as a text message. The model's text stays out: nobody
  /// has checked it for illnesses, and it would arrive without its label.
  String _message(AppLocalizations l10n, {required bool health}) {
    List<String> rows(List<PlanItem> items) => [
          for (final i in items)
            if (health || !i.health)
              '${_isDone(i.id) ? '✓' : '-'} ${bareLine(i.text)}',
        ];
    return [
      l10n.planTitle,
      ...rows(_steps),
      '',
      l10n.planKit,
      ...rows(_kit),
      '',
      _planText.fallbackHelp,
    ].join('\n');
  }

  Future<void> _share() async {
    final l10n = AppLocalizations.of(context);
    final asksHealth = _kit.any((i) => i.health);
    var health = false;
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          scrollable: true,
          title: Text(l10n.planShare),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (asksHealth)
                CheckboxListTile(
                  value: health,
                  onChanged: (v) => setState(() => health = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.planShareHealth),
                ),
              Text(_message(l10n, health: health)),
            ],
          ),
          actions: [
            TextButton(
              style: ShongjogTheme.dialogAction(),
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: ShongjogTheme.dialogAction(),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.planShareSms),
            ),
          ],
        ),
      ),
    );
    if (send != true || !mounted) return;
    // Percent-encoded by hand: queryParameters would turn spaces into "+",
    // which the SMS app shows as they are.
    final body = Uri.encodeComponent(_message(l10n, health: health));
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'sms', query: 'body=$body'));
    } catch (_) {
      // No SMS app.
    }
    if (!opened && mounted) _say(l10n.planShareFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canCancel =
        _editing && (_plan.madeAt != null || (_home?.people ?? 0) > 0);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.planTitle),
        actions: [
          if (canCancel)
            IconButton(
              onPressed: () => setState(() => _editing = false),
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.cancel,
            ),
        ],
      ),
      body: _body(l10n),
    );
  }

  Widget _body(AppLocalizations l10n) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final home = _home;
    if (home == null) return HomeUnreadable(onRetry: _load);
    final known = home.people > 0 && home.homeType != HomeType.unknown;
    final made = _plan.madeAt != null && home.people > 0;
    if (_editing || (!made && !known)) {
      return FamilyForm(
        key: ValueKey(_editing),
        home: home,
        missingOnly: !_editing,
        saveLabel: l10n.plannerGenerate,
        onSave: _save,
      );
    }
    return made ? _planView(l10n) : _summary(l10n);
  }

  /// Everything is known, no plan yet.
  Widget _summary(AppLocalizations l10n) {
    final p = _family;
    String n(int v) => numberForLocale(v, l10n.localeName);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.luggage_rounded,
                size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                Chip(label: Text(l10n.kitSummaryMembers(n(p.familySize)))),
                if (p.childrenCount > 0)
                  Chip(
                      label:
                          Text(l10n.kitSummaryChildren(n(p.childrenCount)))),
                if (p.elderlyCount > 0)
                  Chip(
                      label: Text(l10n.kitSummaryElderly(n(p.elderlyCount)))),
              ],
            ),
            const SizedBox(height: 16),
            _editButton(l10n),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(l10n.plannerGenerate),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editButton(AppLocalizations l10n) => TextButton.icon(
        onPressed: () => setState(() => _editing = true),
        icon: const Icon(Icons.edit_rounded, size: 18),
        label: Text(l10n.kitEditFamily),
      );

  Widget _planView(AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final due = _plan.due(DateTime.now());
    List<Widget> section(
            String title, List<PlanItem> items, List<AiLine> ai, bool kit) =>
        [
          SectionLabel(title),
          _rows([for (final i in items) _itemRow(l10n, i, due.contains(i.id))]),
          if (ai.isNotEmpty) ...[
            const AiLabel(),
            _rows([
              for (final (n, l) in ai.indexed)
                l.tick
                    ? _tick(l.text, l.done, () => _toggleAi(n, kit: kit))
                    : ListTile(title: Text(l.text, style: text.titleSmall)),
            ]),
            Text(l10n.planAiNotCounted, style: text.bodySmall),
            ReportAnswerButton(ai.map((l) => l.text).join('\n'),
                question: title),
          ],
        ];
    final steps = section(l10n.planSteps, _steps, _plan.aiSteps, false);
    final kit = section(l10n.planKit, _kit, _plan.aiKit, true);
    return AppList(children: [
      const ReadinessCard(),
      if (widget.kitFirst) ...[...kit, ...steps] else ...[...steps, ...kit],
      Text(_planText.fallbackHelp, style: text.titleMedium),
      if (_writing) const AiLabel(writing: true),
      FilledButton.icon(
        onPressed: _share,
        icon: const Icon(Icons.share_rounded),
        label: Text(l10n.planShare),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          _editButton(l10n),
          if (_hasModel && !_writing)
            TextButton.icon(
              onPressed: _askAi,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(l10n.planAskAi),
            ),
        ],
      ),
      Text(l10n.planMadeAt(timeAgo(l10n, _plan.madeAt!)),
          textAlign: TextAlign.center, style: text.bodySmall),
    ]);
  }

  /// A card of rows that can be tapped; their ripple needs its own Material.
  Widget _rows(List<Widget> rows) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: ShongjogTheme.space2),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: rows),
        ),
      );

  Widget _tick(String label, bool done, VoidCallback onTap) => CheckboxListTile(
        value: done,
        onChanged: (_) => onTap(),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      );

  Widget _itemRow(AppLocalizations l10n, PlanItem item, bool due) {
    final row =
        _tick(bareLine(item.text), _isDone(item.id), () => _toggle(item.id));
    if (!item.expires) return row;
    final date = _plan.checkAgain[item.id];
    final ink = due ? ShongjogTheme.toneInk(context, SemanticTone.warning) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 56),
          child: Row(
            children: [
              Flexible(
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: ink),
                  onPressed: () => _pickDate(item.id),
                  icon: Icon(
                      due ? Icons.warning_amber_rounded : Icons.event_rounded,
                      size: 18),
                  label: Text(due
                      ? l10n.planCheckNow
                      : date == null
                          ? l10n.planCheckAgain
                          : l10n.planCheckOn(digitsForLocale(
                              '${date.day}/${date.month}/${date.year}',
                              l10n.localeName))),
                ),
              ),
              if (date != null)
                IconButton(
                  onPressed: () => _change((p) => p.checking(item.id, null)),
                  icon: const Icon(Icons.event_busy_rounded),
                  tooltip: l10n.planCheckClear,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
