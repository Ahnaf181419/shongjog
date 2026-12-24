import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_models.dart';
import '../household/household_store.dart';
import 'family_form.dart';
import 'form_widgets.dart';
import 'planner_service.dart';
import '../chat/report_answer.dart';
import 'risk_prompt_builder.dart';
import 'risk_service.dart';
import 'risk_strings_loader.dart';
import '../../core/model_manager.dart';
import '../../core/bangla_numerals.dart';

/// Risk check of the home. The score is worked out on the phone from the
/// household, at once; a model may add an explanation below it.
class RiskScreen extends StatefulWidget {
  const RiskScreen({super.key});

  @override
  State<RiskScreen> createState() => _RiskScreenState();
}

class _RiskScreenState extends State<RiskScreen> {
  final _svc = const RiskService();

  bool _loading = true;

  /// Null when it cannot be read.
  HouseholdProfile? _home;
  bool _editing = false;
  bool _writing = false;
  String? _ai;
  String? _locale;

  @override
  void initState() {
    super.initState();
    // Loads while the form is being filled in.
    unawaited(modelManager.warmUp());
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
    cachedRisk = await loadRiskStrings(locale);
    final home = await HouseholdStore.tryLoad();
    if (!mounted || locale != _locale) return;
    setState(() {
      _home = home;
      _loading = false;
    });
  }

  static bool _answered(HouseholdProfile home) =>
      home.people > 0 &&
      home.homeType != HomeType.unknown &&
      home.floodHistory != null &&
      home.elevation != null;

  Future<void> _assess(
      HouseholdProfile Function(HouseholdProfile) change) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await HouseholdStore.update(change);
    final home = await HouseholdStore.tryLoad();
    if (!mounted) return;
    if (!saved || home == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.planNotSaved)));
      return;
    }
    setState(() {
      _home = home;
      _editing = false;
      _ai = null;
    });
    if (!await hasDeviceModel() || !mounted) return;
    setState(() => _writing = true);
    final r = await _svc.assess(RiskInputs.of(home));
    // A newer answer has started its own round.
    if (!mounted || !identical(_home, home)) return;
    setState(() {
      _writing = false;
      _ai = r.byAi ? r.summary : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final home = _home;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeToolRisk)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : home == null
              ? HomeUnreadable(onRetry: _load)
              : _editing || !_answered(home)
                  ? FamilyForm(
                      key: ValueKey(_editing),
                      home: home,
                      risk: true,
                      missingOnly: !_editing,
                      saveLabel: l10n.riskAssessButton,
                      onSave: _assess,
                    )
                  : _result(l10n, home),
    );
  }

  Widget _result(AppLocalizations l10n, HouseholdProfile home) {
    final r = RiskPromptBuilder.fallbackScore(RiskInputs.of(home),
        locale: l10n.localeName);
    final body = Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6);
    return AppList(children: [
      _RiskScore(r),
      AppCard(child: Text('${r.summary}\n\n${r.improvements}'.trim(), style: body)),
      if (_writing) const AiLabel(writing: true),
      if (_ai != null) ...[
        const AiLabel(),
        AppCard(child: Text(_ai!, style: body)),
        ReportAnswerButton(_ai!, question: l10n.homeToolRisk),
      ],
      OutlinedButton.icon(
        onPressed: () => setState(() => _editing = true),
        icon: const Icon(Icons.edit_rounded),
        label: Text(l10n.kitEditFamily),
      ),
      FilledButton.icon(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.check_rounded),
        label: Text(l10n.riskDone),
      ),
    ]);
  }
}

class _RiskScore extends StatelessWidget {
  final RiskResult result;
  const _RiskScore(this.result);

  /// Severity band for the score.
  ///
  /// Colour alone cannot carry this. Red/amber/green is the single hardest
  /// palette for a red-green colourblind reader — roughly 1 in 12 men — and
  /// this is the screen that tells someone how exposed their home is. So the
  /// band drives a colour, an icon *and* a written label, and any one of the
  /// three is enough to read the result.
  SemanticTone get _tone {
    if (result.score >= 7) return SemanticTone.danger;
    if (result.score >= 4) return SemanticTone.warning;
    return SemanticTone.success;
  }

  IconData get _icon => switch (_tone) {
        SemanticTone.danger => Icons.error_rounded,
        SemanticTone.warning => Icons.warning_amber_rounded,
        _ => Icons.check_circle_rounded,
      };

  String _label(AppLocalizations l10n) => switch (_tone) {
        SemanticTone.danger => l10n.riskLevelHigh,
        SemanticTone.warning => l10n.riskLevelMedium,
        _ => l10n.riskLevelLow,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scoreBn =
        numberForLocale(result.score, l10n.localeName);
    return Center(
            child: Column(
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        ShongjogTheme.toneFill(context, _tone).withValues(alpha: 0.15),
                    border: Border.all(
                        color: ShongjogTheme.toneFill(context, _tone), width: 4),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(scoreBn,
                          style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: ShongjogTheme.toneInk(context, _tone))),
                      Text(l10n.riskScoreDenominator,
                          style: TextStyle(
                              fontSize: 14,
                              color: ShongjogTheme.toneInk(context, _tone))),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // The written band, with an icon whose SHAPE differs per level
                // (octagon / triangle / circle). Readable in greyscale, and
                // announced by TalkBack via the Semantics label below.
                Semantics(
                  label: '${_label(l10n)}. ${l10n.riskScoreLabel} $scoreBn'
                      '${l10n.riskScoreDenominator}',
                  container: true,
                  child: ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: ShongjogTheme.toneChip(context, _tone),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_icon,
                              size: 18,
                              color: ShongjogTheme.toneInk(context, _tone)),
                          const SizedBox(width: 6),
                          Text(_label(l10n),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: ShongjogTheme.toneInk(context, _tone),
                              )),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(l10n.riskScoreLabel,
                    style: TextStyle(
                        color: ShongjogTheme.bodySecondary(context),
                        fontSize: 14)),
              ],
            ),
    );
  }
}
