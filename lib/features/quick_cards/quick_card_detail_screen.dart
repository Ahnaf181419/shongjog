import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../emergency/emergency_actions.dart';
import '../voice/tts_service.dart';
import 'beat.dart';
import 'cards_data.dart';

/// Steps that say who the steps before them are wrong for: a baby, a pregnant
/// woman, someone unconscious. One step at a time, they would be read after
/// the harm is done, so they are also shown from step [from] on. Positions in
/// cards.json, counted from 0; a test checks that they still fit.
@visibleForTesting
const earlyWarnings = <String, ({int from, List<int> steps})>{
  'choking': (from: 1, steps: [5, 6]),
  'cpr': (from: 2, steps: [4, 5]),
  'diarrhea': (from: 0, steps: [5]),
  'heatwave': (from: 1, steps: [5]),
};

/// Walks through one card: a single large step, read aloud, word for word as
/// the card has it. Someone who cannot do a step hears it again and is offered
/// 999; the app never makes up another way.
class QuickCardDetailScreen extends StatefulWidget {
  const QuickCardDetailScreen({super.key, required this.cardId});

  final String cardId;

  /// After this long it is probably about someone else: start at step one.
  static const placeKept = Duration(hours: 1);

  @override
  State<QuickCardDetailScreen> createState() => _QuickCardDetailScreenState();
}

class _QuickCardDetailScreenState extends State<QuickCardDetailScreen> {
  static const _placeKey = 'pref_guide_place';
  static const _screen = MethodChannel('dev.hackathon.shongjog/screen');

  final _tts = TtsService();

  /// The picture may still be flying in when the card has loaded.
  final _picture = GlobalKey();
  int _saying = 0;

  String? _lang;
  bool _loaded = false;
  QuickCardEntry? _card;

  /// The step on screen, from 0. One past the last means the card is finished.
  int _at = 0;
  bool _all = false;
  bool _stuck = false;
  bool _continued = false;
  bool _sound = true;

  List<String> get _steps => _card?.steps ?? const [];
  bool get _finished => _at >= _steps.length;

  @override
  void initState() {
    super.initState();
    unawaited(_keepScreenOn(true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = AppLocalizations.of(context).localeName;
    if (lang == _lang) return;
    _lang = lang;
    unawaited(_load(lang));
  }

  @override
  void dispose() {
    unawaited(_keepScreenOn(false));
    _hush();
    // Leaving on purpose forgets the place. When Android kills the app this
    // does not run, and the place is still there next time.
    unawaited(_savePlace(null));
    super.dispose();
  }

  Future<void> _load(String lang) async {
    QuickCardEntry? card;
    try {
      for (final c in await loadQuickCards(lang)) {
        if (c.id == widget.cardId) card = c;
      }
    } catch (e) {
      debugPrint('Guide: cards not loaded: ${e.runtimeType}');
    }
    final place = _loaded || card == null ? null : await _savedPlace(card);
    if (!mounted || lang != _lang) return;
    setState(() {
      _loaded = true;
      _card = card;
      if (place != null) {
        _at = place;
        _continued = true;
      }
    });
    _read();
  }

  Future<int?> _savedPlace(QuickCardEntry card) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final parts = (prefs.getString(_placeKey) ?? '').split('|');
      if (parts.length != 3 || parts[0] != card.id) return null;
      final step = int.parse(parts[1]);
      final age = DateTime.now().difference(
          DateTime.fromMillisecondsSinceEpoch(int.parse(parts[2])));
      final fits = step > 0 && step < card.steps.length;
      return fits && !age.isNegative && age < QuickCardDetailScreen.placeKept
          ? step
          : null;
    } catch (e) {
      debugPrint('Guide: place not read: ${e.runtimeType}');
      return null;
    }
  }

  Future<void> _savePlace(int? step) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      await (step == null
          ? prefs.remove(_placeKey)
          : prefs.setString(_placeKey, '${widget.cardId}|$step|$now'));
    } catch (e) {
      debugPrint('Guide: place not saved: ${e.runtimeType}');
    }
  }

  Future<void> _keepScreenOn(bool on) async {
    try {
      await _screen.invokeMethod<void>('keepOn', on);
    } catch (e) {
      debugPrint('Guide: screen may turn off: ${e.runtimeType}');
    }
  }

  /// The card's own steps that belong with the one on screen.
  List<String> get _warnings {
    final early = earlyWarnings[_card?.id];
    if (early == null || _at < early.from || early.steps.contains(_at)) {
      return const [];
    }
    return [
      for (final i in early.steps)
        if (i < _steps.length) _steps[i],
    ];
  }

  /// Reads the step. With a screen reader on, the step is a live region and
  /// is announced anyway, so only an [asked] reading is spoken here.
  void _read({bool asked = false}) {
    if (!_sound || _all || _finished) return;
    if (!asked && MediaQuery.accessibleNavigationOf(context)) return;
    final early = earlyWarnings[_card!.id];
    unawaited(_say([
      _steps[_at],
      // Read out once, with the first step they change.
      if (_at == early?.from) ..._warnings,
      if (_stuck) AppLocalizations.of(context).guideStuck,
    ].join('\n')));
  }

  /// Only the newest words matter: a slow voice must not read an old step.
  Future<void> _say(String words) async {
    final mine = ++_saying;
    try {
      await _tts.init();
      if (mine == _saying) await _tts.speak(words, locale: _lang);
    } catch (e) {
      debugPrint('Guide: no voice: ${e.runtimeType}');
    }
  }

  void _hush() {
    _saying++;
    unawaited(_tts.stop().catchError(
        (Object e) => debugPrint('Guide: no voice: ${e.runtimeType}')));
  }

  void _go(int step) {
    unawaited(HapticService.lightTap());
    setState(() {
      _at = step;
      _all = _stuck = _continued = false;
    });
    unawaited(_savePlace(_finished ? null : step));
    _finished ? _hush() : _read();
  }

  void _cannot() {
    unawaited(HapticService.warn());
    setState(() => _stuck = true);
    _read(asked: true);
  }

  void _toggleSound() {
    setState(() => _sound = !_sound);
    _sound ? _read(asked: true) : _hush();
  }

  void _toggleAll() {
    setState(() => _all = !_all);
    _all ? _hush() : _read();
  }

  Future<void> _call() async {
    _hush();
    var opened = false;
    try {
      opened = await EmergencyActions.dial(EmergencyActions.police);
    } catch (e) {
      debugPrint('Guide: dial failed: ${e.runtimeType}');
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).emergencyDialFailed)));
  }

  String _number(int n) =>
      numberForLocale(n, AppLocalizations.of(context).localeName);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final has = _steps.isNotEmpty;
    final rateAt = _steps.indexWhere((s) => beatRateIn(s) != null);
    final rate = rateAt >= 0 && _at >= rateAt ? beatRateIn(_steps[rateAt]) : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_card?.title ?? (_loaded ? l10n.cardDetailNotFound : '')),
        leading: _icon(Icons.arrow_back_rounded, l10n.cardDetailBack,
            () => Navigator.of(context).maybePop()),
        actions: [
          if (has && !_finished)
            _icon(_all ? Icons.looks_one_rounded : Icons.list_rounded,
                _all ? l10n.guideStart : l10n.guideAll, _toggleAll),
          if (has)
            _icon(_sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                _sound ? l10n.guideSoundOff : l10n.guideSoundOn, _toggleSound),
        ],
      ),
      body: !_loaded
          ? Padding(
              padding: const EdgeInsets.all(ShongjogTheme.space4),
              child: CardPicture.ifLoaded(widget.cardId, _lang, key: _picture),
            )
          : !has
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(ShongjogTheme.space5),
                    child: Text(l10n.cardDetailNoSteps,
                        textAlign: TextAlign.center),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                        child:
                            _all || _finished
                            ? _list(l10n)
                            : _oneStep(l10n, rate)),
                    // Outside the scroll view, so that a running beat can
                    // always be stopped. It keeps going on later steps.
                    if (rate != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: ShongjogTheme.space4),
                        child: BeatBar(
                          rate: rate,
                          sound: _sound,
                          onStart: _hush,
                        ),
                      ),
                  ],
                ),
      bottomNavigationBar: _buttons(l10n, has),
    );
  }

  Widget _icon(IconData icon, String label, VoidCallback onPressed) =>
      IconButton(
        tooltip: label,
        icon: Icon(icon, semanticLabel: label),
        onPressed: onPressed,
      );

  Widget _oneStep(AppLocalizations l10n, BeatRate? rate) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      // A new step, or the offer to call 999, starts at the top.
      key: ValueKey((_at, _stuck)),
      padding: const EdgeInsets.all(ShongjogTheme.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ShongjogTheme.space3,
        children: [
          Row(
            spacing: ShongjogTheme.space3,
            children: [
              // With a beat, the only heart on the page is the one that beats.
              if (rate == null) CardPicture(_card!, key: _picture),
              Expanded(
                child: Text(
                    l10n.guideStep(_number(_at + 1), _number(_steps.length)),
                    style: text.titleMedium),
              ),
            ],
          ),
          if (_continued) ...[
            Text(l10n.guideContinued, style: text.bodyMedium),
            OutlinedButton(
                onPressed: () => _go(0), child: Text(l10n.guideRestart)),
          ],
          if (_stuck)
            _notice(Icons.phone_rounded, SemanticTone.danger,
                [l10n.guideStuck]),
          Semantics(
            liveRegion: true,
            child: Text(_steps[_at], style: text.headlineMedium),
          ),
          if (_warnings.isNotEmpty)
            _notice(Icons.warning_rounded, SemanticTone.warning, _warnings),
          if (rate != null)
            Text(l10n.guideBeatRate(rate.quote, _number(rate.perMinute)),
                style: text.bodyMedium),
          Wrap(
            spacing: ShongjogTheme.space2,
            children: [
              TextButton.icon(
                onPressed: _sound ? () => _read(asked: true) : _toggleSound,
                icon: const Icon(Icons.replay_rounded),
                label: Text(l10n.guideReadAgain),
              ),
              if (_at > 0)
                TextButton.icon(
                  onPressed: () => _go(_at - 1),
                  icon: const Icon(Icons.undo_rounded),
                  label: Text(l10n.guidePrevious),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _notice(IconData icon, SemanticTone tone, List<String> lines) =>
      AppCard(
        padding: const EdgeInsets.all(ShongjogTheme.space3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: ShongjogTheme.space3,
          children: [
            Icon(icon, color: ShongjogTheme.toneInk(context, tone)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: ShongjogTheme.space2,
                children: [
                  for (final line in lines)
                    Text(line, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _list(AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    return AppList(children: [
      if (_finished)
        Semantics(
          liveRegion: true,
          child: Text(l10n.guideEnd, style: text.titleMedium),
        ),
      for (final (i, step) in _steps.indexed)
        AppCard(
          onTap: () => _go(i),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: ShongjogTheme.space3,
            children: [
              Text(_number(i + 1), style: text.titleMedium),
              Expanded(child: Text(step, style: text.bodyMedium)),
            ],
          ),
        ),
    ]);
  }

  /// 999 stays in the same place whatever else is on the page.
  Widget _buttons(AppLocalizations l10n, bool has) {
    final cs = Theme.of(context).colorScheme;
    final step = l10n.guideStep(_number(_at + 1), _number(_steps.length));
    const tall = Size.fromHeight(ShongjogTheme.space8);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(ShongjogTheme.space3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShongjogTheme.space2,
          children: [
            if (has && _finished)
              FilledButton.tonal(
                onPressed: () => _go(0),
                style: FilledButton.styleFrom(minimumSize: tall),
                child: Text(l10n.guideRestart, textAlign: TextAlign.center),
              )
            else if (has && _all)
              FilledButton.tonal(
                onPressed: _toggleAll,
                style: FilledButton.styleFrom(minimumSize: tall),
                child: Text(l10n.guideStart, textAlign: TextAlign.center),
              )
            else if (has)
              Row(
                spacing: ShongjogTheme.space3,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _cannot,
                      style: OutlinedButton.styleFrom(minimumSize: tall),
                      child: Text(l10n.guideCant,
                          semanticsLabel: '${l10n.guideCant} — $step',
                          textAlign: TextAlign.center),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _go(_at + 1),
                      style: FilledButton.styleFrom(minimumSize: tall),
                      child: Text(l10n.guideDone,
                          semanticsLabel: '${l10n.guideDone} — $step',
                          textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            FilledButton.icon(
              onPressed: _call,
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                minimumSize: tall,
              ),
              icon: const Icon(Icons.phone_rounded),
              label: Text(l10n.sosCall999Button),
            ),
          ],
        ),
      ),
    );
  }
}
