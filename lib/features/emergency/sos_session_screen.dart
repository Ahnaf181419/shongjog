import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/ui.dart';
import '../../core/bangla_numerals.dart';
import '../../core/haptics.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import '../voice/tts_service.dart';
import 'emergency_actions.dart';
import 'sms_feedback.dart';
import 'sos_session.dart';

/// Go to the SOS that is on, or with [countdown] start one. True when it ended
/// there, null when there was nothing to wait for.
Future<bool?> openSosSession(BuildContext context, {bool countdown = false}) {
  final navigator = Navigator.of(context);
  // One screen per session: if it is already open below this page, go back.
  if (sosSession.record != null) {
    var open = false;
    navigator.popUntil((r) {
      open = r.settings.name == SosSessionScreen.routeName;
      return open || r.isFirst;
    });
    if (open) return Future.value();
  }
  // Two quick double-taps must not start two countdowns.
  String? top;
  navigator.popUntil((r) {
    top = r.settings.name;
    return true;
  });
  if (top == SosSessionScreen.routeName) return Future.value();
  return navigator.push(AppPageRoute<bool>(
    settings: const RouteSettings(name: SosSessionScreen.routeName),
    builder: (_) => SosSessionScreen(countdown: countdown),
  ));
}

/// Call once when the app has started: an SOS that was cut off is shown again,
/// and the person decides about new locations. A call for help that had not left
/// yet does go out: it carries its time, and holding it back could cost a life.
Future<void> offerSosSession(BuildContext context) async {
  if (await sosSession.restore() && context.mounted) {
    await openSosSession(context);
  }
}

/// Before "I'm safe" goes out some other way: an SOS that is on has to end
/// first, or the family would next hear "still need help". False when the
/// person wants to keep it on.
Future<bool> endSosFirst(BuildContext context) async {
  if (sosSession.record == null) return true;
  if (!await _sure(context, safe: true)) return false;
  await sosSession.finish(safe: false);
  return true;
}

/// Both ways out ask first: a false "I am safe" calls off the people who are
/// coming, and a silent stop leaves them looking.
Future<bool> _sure(BuildContext context, {required bool safe}) async {
  final l10n = AppLocalizations.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(safe ? l10n.sosSafeAsk : l10n.sosStopAsk),
      content: Text(safe ? l10n.sosSafeAskBody : l10n.sosStopAskBody),
      actions: [
        TextButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.sosKeepOn),
        ),
        FilledButton(
          style: ShongjogTheme.dialogAction(),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(safe ? l10n.sosSafeNow : l10n.sosStop),
        ),
      ],
    ),
  );
  return yes == true;
}

/// `3:10` in the reader's language; with the date when it was not today.
String clockTime(BuildContext context, DateTime t) {
  final time = TimeOfDay.fromDateTime(t).format(context);
  if (DateUtils.isSameDay(t, DateTime.now())) return time;
  final lang = AppLocalizations.of(context).localeName;
  return '${digitsForLocale('${t.day}/${t.month}', lang)}, $time';
}

/// The countdown, then the running SOS. "Call 999" is in the same place on all
/// of it: texts may never be read there.
class SosSessionScreen extends StatefulWidget {
  const SosSessionScreen({super.key, this.countdown = false});

  final bool countdown;

  static const routeName = '/sos-session';
  static const seconds = 5;

  /// A phone that slept through the countdown must not send the SOS when it
  /// wakes up, perhaps an hour later in someone's pocket.
  static const tooLate = Duration(minutes: 1);

  @override
  State<SosSessionScreen> createState() => _SosSessionScreenState();
}

class _SosSessionScreenState extends State<SosSessionScreen> {
  /// Seconds to go. Null when not counting (any more).
  int? _left;
  late final DateTime _begun;
  Timer? _tick;
  Future<Fix?>? _early;

  /// Between the end of the countdown and the session: too late to go back.
  bool _starting = false;
  bool _ending = false;

  /// An SOS has been on this page.
  bool _shown = false;

  final _tts = TtsService();
  int _saying = 0;

  @override
  void initState() {
    super.initState();
    sosSession.addListener(_changed);
    _shown = sosSession.record != null;
    if (!widget.countdown || sosSession.record != null) return;
    _left = SosSessionScreen.seconds;
    _begun = DateTime.now();
    // Use the wait to find the place. No permission dialog may cover "cancel".
    _early = quickLocation(ask: false);
    // The first read of the encrypted store is slow on some phones.
    unawaited(EmergencyActions.family());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _count());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_left != null) _sayNumber();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    sosSession.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final on = sosSession.record != null;
    // Ended somewhere else, by "I'm OK" on the widget for example.
    if (_shown && !on && !_ending) return _leave(true);
    setState(() => _shown = on);
  }

  /// Only the newest words matter: a slow voice must not say "3" after
  /// "cancelled".
  Future<void> _say(String words) async {
    final mine = ++_saying;
    try {
      await _tts.init();
      if (mine == _saying) await _tts.speak(words);
    } catch (e) {
      debugPrint('SosSessionScreen: no voice: ${e.runtimeType}');
    }
  }

  void _sayNumber() {
    final l10n = AppLocalizations.of(context);
    final n = numberForLocale(_left!, l10n.localeName);
    unawaited(_say(_left == SosSessionScreen.seconds
        ? '${l10n.sosGoing}. $n'
        : n));
  }

  bool get _isLate =>
      DateTime.now().difference(_begun) > SosSessionScreen.tooLate;

  void _count() {
    if (_isLate) return _cancel(late: true);
    setState(() => _left = _left! - 1);
    unawaited(HapticService.warn());
    if (_left! > 0) return _sayNumber();
    _tick?.cancel();
    unawaited(_send());
  }

  Future<void> _send() async {
    // The second try may ask for permission, as it always did.
    final here = await _early ?? await quickLocation();
    if (!mounted || _left == null) return;
    if (_isLate) return _cancel(late: true);
    final l10n = AppLocalizations.of(context);
    setState(() {
      _left = null;
      _starting = true;
    });
    unawaited(HapticService.sosConfirm());
    try {
      final report = await sosSession.start(here);
      if (report != null) unawaited(_say(sosFeedback(l10n, report)));
    } catch (e) {
      debugPrint('SosSessionScreen: send failed: ${e.runtimeType}');
      if (mounted) _tell(l10n.sosSendFailed);
      unawaited(_say(l10n.sosSendFailed));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _cancel({bool late = false}) {
    _tick?.cancel();
    _left = null;
    final l10n = AppLocalizations.of(context);
    final words = late ? l10n.sosTooLate : l10n.sosCancelled;
    unawaited(_say(words));
    _tell(words);
    _leave(false);
  }

  /// An alert or a call may lie on top of this page by now.
  void _leave(bool ended) {
    final route = ModalRoute.of(context)!;
    final navigator = Navigator.of(context);
    route.isCurrent ? navigator.pop(ended) : navigator.removeRoute(route);
  }

  void _tell(String words) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(words), duration: const Duration(seconds: 8)));

  Future<void> _call() async {
    var opened = false;
    try {
      opened = await EmergencyActions.dial(EmergencyActions.police);
    } catch (e) {
      debugPrint('SosSessionScreen: dial failed: ${e.runtimeType}');
    }
    if (!opened && mounted) {
      _tell(AppLocalizations.of(context).emergencyDialFailed);
    }
  }

  Future<void> _end({required bool safe}) async {
    final l10n = AppLocalizations.of(context);
    if (!await _sure(context, safe: safe) || !mounted || _ending) return;
    setState(() => _ending = true);
    final report = await sosSession.finish(safe: safe);
    if (!mounted) return;
    _tell(!safe
        ? l10n.sosStopped
        : report == null
            ? l10n.sosOverNobody
            : smsFeedback(l10n, report));
    _leave(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final counting = _left != null;
    final record = sosSession.record;
    return PopScope(
      canPop: !counting && !_starting && !_ending && record == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        counting ? _cancel() : _tell(l10n.sosStayHint);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: cs.errorContainer,
          foregroundColor: cs.onErrorContainer,
          title: Text(counting
              ? l10n.sosGoing
              : sosSession.interrupted
                  ? l10n.sosWasStopped
                  : l10n.sosIsOn),
        ),
        body: counting
            ? _countdown(context, l10n)
            : record == null
                ? const Center(child: CircularProgressIndicator())
                : _running(context, l10n, record),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ShongjogTheme.space4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ShongjogTheme.space3,
              children: [
                if (counting)
                  FilledButton(
                    key: const Key('sosCancel'),
                    onPressed: _cancel,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(120),
                      textStyle: Theme.of(context).textTheme.headlineMedium,
                    ),
                    child: Text(l10n.sosCancelBig, textAlign: TextAlign.center),
                  ),
                FilledButton.icon(
                  onPressed: _call,
                  style: FilledButton.styleFrom(
                    backgroundColor: cs.error,
                    foregroundColor: cs.onError,
                    minimumSize: const Size.fromHeight(64),
                  ),
                  icon: const Icon(Icons.phone_rounded),
                  label: Text(l10n.sosCall999Button),
                ),
                if (!counting)
                  Row(
                    spacing: ShongjogTheme.space3,
                    children: [
                      Expanded(
                        flex: 2,
                        child: FilledButton.tonal(
                          onPressed: _ending || record == null
                              ? null
                              : () => _end(safe: true),
                          child: Text(l10n.sosSafeNow,
                              textAlign: TextAlign.center),
                        ),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _ending || record == null
                              ? null
                              : () => _end(safe: false),
                          child: Text(l10n.sosStop),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _countdown(BuildContext context, AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final n = numberForLocale(_left!, l10n.localeName);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShongjogTheme.space4),
        child: Column(
          children: [
            if (_left! > 0)
              Text(n,
                  semanticsLabel: l10n.sosGoingIn(n),
                  style: text.displayLarge?.copyWith(
                      color: ShongjogTheme.toneInk(
                          context, SemanticTone.danger))),
            Text(_left! > 0 ? l10n.sosGoingTo : l10n.sosLocating,
                textAlign: TextAlign.center, style: text.titleMedium),
          ],
        ),
      ),
    );
  }

  Widget _running(BuildContext context, AppLocalizations l10n, SosRecord r) {
    final text = Theme.of(context).textTheme;
    final stopped = sosSession.interrupted;
    String n(int v) => numberForLocale(v, l10n.localeName);
    return AppList(children: [
      if (stopped)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShongjogTheme.space3,
            children: [
              Text(l10n.sosWasStoppedDesc(clockTime(context, r.at)),
                  style: text.bodyLarge),
              if (!r.handedOff && sosSession.lateWaiting)
                Text(l10n.sosLateMessages, style: text.bodyLarge),
              FilledButton.icon(
                onPressed: sosSession.resume,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(l10n.sosResume),
              ),
            ],
          ),
        ),
      Semantics(
        liveRegion: true,
        child: Text(l10n.sosCallFirst, style: text.titleMedium),
      ),
      // First: until they press Send in the other app, nobody knows anything.
      if (r.handedOff)
        Semantics(
          liveRegion: true,
          child: Text(l10n.sosHandedOff, style: text.titleMedium),
        ),
      SectionLabel(l10n.sosWho),
      for (final p in [
        (name: l10n.emergencyCallNumber, phone: EmergencyActions.police),
        ...r.family,
      ])
        _person(context, l10n, r, p),
      if (r.messages > 0)
        Text(l10n.sosCount(n(r.messages), n(r.parts)), style: text.bodyMedium),
      if (!stopped && !r.handedOff) ...[
        SectionLabel(l10n.sosWhere),
        for (final line in _updateLines(context, l10n, r))
          Semantics(
              liveRegion: true, child: Text(line, style: text.bodyMedium)),
      ],
      ActionTile(
        icon: Icons.checklist_rounded,
        title: l10n.homeWhatToDo,
        subtitle: l10n.sosSteps,
        onTap: () => pushNamedSafe(context, AppRoutes.triage),
      ),
    ]);
  }

  Widget _person(BuildContext context, AppLocalizations l10n, SosRecord r,
      Person p) {
    final text = Theme.of(context).textTheme;
    final sent = r.told.contains(p.phone);
    final (icon, tone, words) = sent
        ? (Icons.check_circle_rounded, SemanticTone.success, l10n.sosPersonSent)
        : r.handedOff
            ? (
                Icons.help_rounded,
                SemanticTone.warning,
                l10n.sosPersonUnknown,
              )
            : sosSession.sending
                ? (
                    Icons.schedule_send_rounded,
                    SemanticTone.info,
                    l10n.sosPersonSending,
                  )
                : (
                    Icons.error_rounded,
                    SemanticTone.danger,
                    sosSession.interrupted && !sosSession.lateWaiting
                        ? l10n.sosPersonNotSent
                        : l10n.sosPersonWaiting,
                  );
    return MergeSemantics(
      child: AppCard(
        padding: const EdgeInsets.all(ShongjogTheme.space3),
        child: Row(
          spacing: ShongjogTheme.space3,
          children: [
            Icon(icon, color: ShongjogTheme.toneInk(context, tone)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name.isEmpty ? p.phone : p.name,
                      style: text.titleMedium),
                  Text(words, style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What the family is and is not hearing about the place. Every way in which
  /// updates have stopped has its own sentence.
  List<String> _updateLines(
      BuildContext context, AppLocalizations l10n, SosRecord r) {
    String n(int v) => numberForLocale(v, l10n.localeName);
    String at(DateTime t) => clockTime(context, t);
    if (r.family.isEmpty) {
      return [
        sosSession.familyUnread ? l10n.sosFamilyUnread : l10n.sosNoFamily,
      ];
    }
    return [
      if (sosSession.gap case (final from, final to))
        l10n.sosUpdateGap(at(from), at(to)),
      if (r.lastUpdate case final t?) l10n.sosUpdateLast(at(t)),
      if (r.updates >= SosSession.maxUpdates)
        l10n.sosUpdatesDone(n(SosSession.maxUpdates))
      else ...[
        if (sosSession.updateFailed) l10n.sosUpdateFailed,
        if (sosSession.noLocation) l10n.sosNoLocation,
        l10n.sosUpdatesOn(n(SosSession.maxUpdates - r.updates)),
      ],
    ];
  }
}
