import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';

/// A rate as the card writes it ("১০০–১২০"), and the beat in the middle of it.
typedef BeatRate = ({String quote, int perMinute});

/// The rate a card step gives, or null. Only a range of three-digit numbers
/// counts, and today only the CPR card has one; a test checks every card.
BeatRate? beatRateIn(String step) {
  final latin = step.replaceAllMapped(RegExp('[\u09E6-\u09EF]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x09E6 + 0x30));
  final m = RegExp(r'(\d{3})\s*[–-]\s*(\d{3})').firstMatch(latin);
  if (m == null) return null;
  return (
    quote: step.substring(m.start, m.end),
    perMinute: (int.parse(m[1]!) + int.parse(m[2]!)) ~/ 2,
  );
}

/// Calls [onBeat] [perMinute] times a minute. Every beat is planned from the
/// start time, so a late one does not make the rest late, and beats that were
/// slept through are skipped, not played in a burst.
class Metronome {
  Metronome({
    required this.perMinute,
    required this.onBeat,
    Duration Function()? clock,
  }) : _clock = clock ?? _stopwatch();

  final int perMinute;
  final VoidCallback onBeat;
  final Duration Function() _clock;

  Timer? _timer;
  Duration _start = Duration.zero;
  int _last = 0;

  /// Not DateTime.now(): the phone may set its clock while this runs.
  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  void start() {
    stop();
    _start = _clock();
    _last = 0;
    onBeat();
    _plan();
  }

  void stop() => _timer?.cancel();

  void _plan() {
    const minute = Duration.microsecondsPerMinute;
    final passed = (_clock() - _start).inMicroseconds;
    // A timer can also fire a little early: never the same beat twice.
    _last = max(_last, passed * perMinute ~/ minute) + 1;
    _timer = Timer(
        Duration(microseconds: _last * minute ~/ perMinute - passed), () {
      _plan();
      onBeat();
    });
  }
}

/// Starts and stops the beat, and shows it. Without sound it can still be
/// felt and seen; with reduced motion it only changes colour.
class BeatBar extends StatefulWidget {
  const BeatBar({
    super.key,
    required this.rate,
    required this.sound,
    required this.onStart,
  });

  final BeatRate rate;
  final bool sound;
  final VoidCallback onStart;

  @override
  State<BeatBar> createState() => _BeatBarState();
}

class _BeatBarState extends State<BeatBar>
    with SingleTickerProviderStateMixin {
  // `preserve`: with animations turned off Flutter runs them 20 times faster,
  // and the flash would be too short to see.
  late final _flash = AnimationController(
    vsync: this,
    duration: ShongjogTheme.durBase,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _beat =
      Metronome(perMinute: widget.rate.perMinute, onBeat: _onBeat);
  bool _on = false;
  Future<AudioPlayer?>? _knock;

  @override
  void dispose() {
    _beat.stop();
    _flash.dispose();
    unawaited(_knock?.then((p) => p?.dispose()));
    super.dispose();
  }

  Future<AudioPlayer?> _load() async {
    try {
      final player = AudioPlayer()..positionUpdater = null;
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource('sound/knock.wav'));
      return player;
    } catch (e) {
      debugPrint('BeatBar: no sound: ${e.runtimeType}');
      return null;
    }
  }

  void _toggle() {
    setState(() => _on = !_on);
    if (!_on) return _beat.stop();
    widget.onStart();
    _knock ??= _load();
    _beat.start();
  }

  void _onBeat() {
    _flash.forward(from: 0);
    // Behind another app, such as a call to 999, it must not talk over it.
    final app = WidgetsBinding.instance.lifecycleState;
    if (app == AppLifecycleState.paused || app == AppLifecycleState.hidden) {
      return;
    }
    unawaited(HapticService.success());
    if (widget.sound) unawaited(_play());
  }

  Future<void> _play() async {
    final player = await _knock;
    if (!mounted || !_on) return;
    try {
      await player?.stop();
      await player?.resume();
    } catch (e) {
      debugPrint('BeatBar: no sound: ${e.runtimeType}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final calm = MediaQuery.disableAnimationsOf(context);
    return Row(
      spacing: ShongjogTheme.space3,
      children: [
        AnimatedBuilder(
          animation: _flash,
          builder: (_, _) => Transform.scale(
            scale: calm ? 1 : 1 - 0.3 * _flash.value,
            child: Icon(Icons.favorite_rounded,
                size: 48,
                color: Color.lerp(cs.error, cs.outlineVariant, _flash.value)),
          ),
        ),
        Expanded(
          child: FilledButton.tonal(
            onPressed: _toggle,
            child: Text(_on ? l10n.guideBeatStop : l10n.guideBeatStart,
                textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}
