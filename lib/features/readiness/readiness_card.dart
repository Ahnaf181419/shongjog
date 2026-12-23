import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../planner/our_plan.dart';
import '../voice/tts_service.dart';
import 'readiness_models.dart';
import 'readiness_store.dart';

/// The seasonal readiness card for Home (master plan §2.4).
///
/// A ring, not a streak: research says daily streaks are wrong for an
/// emergency app (no daily payoff to lose, and losing one makes people
/// abandon the app), so nothing here decays or resets. What the user
/// gets instead is a 12-item cyclone-season checklist they tick once and
/// keep, a calm progress ring, and one short spoken tip per week.
///
/// Self-contained on purpose: it reads its own state and its own content
/// asset and is mounted by the Home orchestrator, which this file does
/// not touch.
class ReadinessCard extends StatefulWidget {
  const ReadinessCard({super.key});

  @override
  State<ReadinessCard> createState() => _ReadinessCardState();
}

class _ReadinessCardState extends State<ReadinessCard> {
  /// One TTS engine, created on the first actual announcement.
  static final TtsService _tts = TtsService();

  ReadinessContent _content = ReadinessContent.empty;
  ReadinessState _state = ReadinessState.empty;
  OurPlan _plan = OurPlan.empty;
  bool _loading = true;

  String? _locale;

  /// The saved plan shares its ticks with this list and has more of its own.
  static final _stores =
      Listenable.merge([ReadinessStore.changes, PlanStore.changes]);

  @override
  void initState() {
    super.initState();
    _stores.addListener(_refresh);
  }

  @override
  void dispose() {
    _stores.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final state = await ReadinessStore.load();
    final plan = await PlanStore.load();
    if (!mounted) return;
    setState(() {
      _state = state;
      _plan = plan;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The checklist text is loaded per language, so a language switch has to
    // load it again.
    final locale = AppLocalizations.of(context).localeName;
    if (locale == _locale) return;
    _locale = locale;
    // Post-frame, like HouseholdCard._load: first paint completes before
    // storage and asset I/O begins.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    // Locale resolved BEFORE the first await — never use context across
    // an async gap.
    final locale = AppLocalizations.of(context).localeName;
    final content = await loadReadinessContent(locale);
    final state = await ReadinessStore.load();
    if (!mounted || locale != _locale) return;
    setState(() {
      _content = content;
      _state = state;
      _loading = false;
    });
    unawaited(_speakWeeklyTip(content));
    // After the list is on screen: the plan is in the encrypted store, and
    // the list must not wait for that.
    unawaited(_refresh());
  }

  /// One spoken tip per week: the why-line of this week's item, gated on
  /// `pref_auto_read` exactly the way chat/triage/cockpit gate it (read
  /// the pref, default false, speak only when opted in). Fire-and-forget
  /// and wrapped in try/catch — a TTS failure must never surface in the
  /// UI, let alone block layout.
  ///
  /// The timestamp is only written when something was actually spoken,
  /// so turning auto-read on mid-week still gets a tip, and a failed
  /// speak retries on the next build.
  Future<void> _speakWeeklyTip(ReadinessContent content) async {
    final now = DateTime.now();
    if (!_state.isTipDue(now)) return;
    final item = _state.tipItem(_content.items, now);
    if (item == null || item.why.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('pref_auto_read') ?? false) {
        await _tts.speak(item.why);
        await ReadinessStore.markTipSpoken(now);
        if (!mounted) return;
        setState(() => _state = ReadinessState(
              checked: _state.checked,
              lastTipAt: now,
            ));
      }
    } catch (e) {
      debugPrint('[Readiness] weekly tip TTS failed: $e');
    }
  }

  /// Paint first, persist immediately after — a check is not something to
  /// hold back for a disk write.
  Future<void> _toggle(String id) async {
    setState(() => _state = _state.toggle(id));
    final (:done, :total) = readyCount(_content.items, _state, _plan);
    unawaited(done == total
        ? HapticService.checkInSent()
        : HapticService.mediumTap());
    await ReadinessStore.toggle(id);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      // Static placeholder, no spinner — the HouseholdCard skeleton.
      return Container(
        decoration: ShongjogTheme.cardDecoration(context),
        height: 88,
      );
    }
    final lang = AppLocalizations.of(context).localeName;
    final inSeason = cycloneSeasonMonths.contains(DateTime.now().month);
    // In season the card asks for attention (warning tone); out of season
    // it is a calm "do this while there is time" (info tone).
    final tone = inSeason ? SemanticTone.warning : SemanticTone.info;
    final (:done, :total) = readyCount(_content.items, _state, _plan);
    final ready = total > 0 && done == total;
    final due = _plan.due(DateTime.now()).length;

    return Container(
      decoration: ShongjogTheme.cardDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(
            horizontal: ShongjogTheme.space4,
            vertical: ShongjogTheme.space2,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            ShongjogTheme.space2,
            0,
            ShongjogTheme.space4,
            ShongjogTheme.space2,
          ),
          // The whole header — ring included — is the tile's title, so
          // tapping the ring expands the checklist inline.
          title: Row(
            children: [
              if (ready)
                SizedBox.square(
                  dimension: 56,
                  child: DoneTick(
                    size: 44,
                    color: ShongjogTheme.toneInk(context, SemanticTone.success),
                  ),
                )
              else
                _ring(context, done, total, tone, lang),
              const SizedBox(width: ShongjogTheme.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _content.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ShongjogTheme.body(context),
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: ShongjogTheme.space1),
                    Text(
                      ready
                          ? AppLocalizations.of(context)
                              .readyAll(numberForLocale(total, lang))
                          : inSeason
                              ? _content.seasonActive
                              : _content.seasonAhead,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: ShongjogTheme.toneInk(
                            context, ready ? SemanticTone.success : tone),
                        height: 1.3,
                      ),
                    ),
                    if (due > 0)
                      Text(
                        AppLocalizations.of(context)
                            .planCheckDue(numberForLocale(due, lang)),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: ShongjogTheme.toneInk(
                                context, SemanticTone.warning)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          children: [
            for (final item in _content.items) _itemRow(context, item),
          ],
        ),
      ),
    );
  }

  /// Small calm ring — a thin stroke and a count, not a badge. The fill
  /// eases over [ShongjogTheme.durBase] because a jump reads as a score
  /// change; reduced motion collapses it to an instant set.
  Widget _ring(
    BuildContext context,
    int done,
    int total,
    SemanticTone tone,
    String lang,
  ) {
    return SizedBox(
      width: 56,
      height: 56,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: total == 0 ? 0 : done / total),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ShongjogTheme.durBase,
        curve: ShongjogTheme.curveStandard,
        builder: (context, value, _) => Stack(
          alignment: Alignment.center,
          children: [
            // The count below already says it.
            ExcludeSemantics(
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                backgroundColor: ShongjogTheme.hairline(context),
                color: ShongjogTheme.toneFill(context, tone),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(ShongjogTheme.space2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${numberForLocale(done, lang)}/${numberForLocale(total, lang)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ShongjogTheme.body(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One checklist row. CheckboxListTile rather than a hand-rolled row:
  /// it merges the checkbox with its title + why into a single semantics
  /// node and keeps the whole line one tap target.
  Widget _itemRow(BuildContext context, ReadinessItem item) {
    return CheckboxListTile(
      value: _state.isChecked(item.id),
      onChanged: (_) => _toggle(item.id),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: ShongjogTheme.space2,
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w500,
          color: ShongjogTheme.body(context),
          height: 1.3,
        ),
      ),
      subtitle: Text(
        item.why,
        style: TextStyle(
          fontSize: 14,
          color: ShongjogTheme.bodySecondary(context),
          height: 1.35,
        ),
      ),
    );
  }
}
