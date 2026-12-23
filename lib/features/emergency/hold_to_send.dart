import 'dart:async';

import 'package:flutter/material.dart'; // ignore: deprecated_member_use

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';

/// The way into an SOS: hold for two seconds and the bar fills. A brush in a
/// pocket or a wet thumb lets go long before that.
///
/// A screen reader cannot hold, so there a double-tap does the same. It is as
/// safe: the countdown that follows can be cancelled.
class HoldToSend extends StatefulWidget {
  const HoldToSend({super.key, required this.title, required this.onDone});

  final String title;
  final VoidCallback onDone;

  static const hold = Duration(seconds: 2);

  @override
  State<HoldToSend> createState() => _HoldToSendState();
}

class _HoldToSendState extends State<HoldToSend>
    with SingleTickerProviderStateMixin {
  // `preserve`: with animations turned off Flutter runs them 20 times faster,
  // and two seconds would become a tenth of one.
  late final _held = AnimationController(
    vsync: this,
    duration: HoldToSend.hold,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onStatus);

  int? _finger;
  bool _letGoEarly = false;

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _finger = null;
    _held.reset();
    unawaited(HapticService.warn());
    widget.onDone();
  }

  void _down(PointerDownEvent e) {
    if (_finger != null) return;
    _finger = e.pointer;
    setState(() => _letGoEarly = false);
    unawaited(HapticService.lightTap());
    _held.forward(from: 0);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    _held.reset();
    setState(() => _letGoEarly = true);
  }

  /// A shaking hand may slide a little; one that leaves has let go.
  void _move(PointerMoveEvent e) {
    final area = (Offset.zero & context.size!).inflate(ShongjogTheme.space5);
    if (!area.contains(e.localPosition)) _up(e);
  }

  @override
  void dispose() {
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final calm = MediaQuery.of(context).disableAnimations;
    return Semantics(
      container: true,
      button: true,
      label: '${widget.title}. ${l10n.sosDoubleTapHint}',
      onTap: widget.onDone,
      child: ExcludeSemantics(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          // The sheet is dark in both themes, so these colours are fixed.
          child: Material(
            color: ShongjogTheme.surfaceDark,
            borderRadius: BorderRadius.circular(ShongjogTheme.radius),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _held,
                    builder: (_, _) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      // Still visible with reduced motion, but in four steps.
                      widthFactor: calm
                          ? (_held.value * 4).ceil() / 4
                          : _held.value,
                      child: const ColoredBox(color: ShongjogTheme.dangerInk),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: ShongjogTheme.space4,
                      vertical: ShongjogTheme.space3),
                  child: Row(
                    children: [
                      const Icon(Icons.sms_rounded,
                          color: ShongjogTheme.inkDark),
                      const SizedBox(width: ShongjogTheme.space3),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.title,
                                style: text.titleMedium
                                    ?.copyWith(color: ShongjogTheme.inkDark)),
                            Text(
                                _letGoEarly
                                    ? l10n.sosHoldMore
                                    : l10n.sosHoldHint,
                                style: text.bodySmall?.copyWith(
                                    color: ShongjogTheme.inkSecondaryDark)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
