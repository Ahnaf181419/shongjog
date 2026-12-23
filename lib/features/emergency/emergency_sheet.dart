import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/quick_location.dart';
import '../../l10n/app_localizations.dart';
import 'emergency_actions.dart';
import 'sms_feedback.dart';
import 'sos_sms_template.dart';

/// Full-screen emergency action sheet with slide-to-confirm dial.
///
/// Per design.md §7.5:
/// - Always darkBody background (emergency context demands focus)
/// - Large ৯৯৯ in alertRed, 96sp
/// - Slide-to-confirm knob (≥90% track width triggers dial)
/// - SOS SMS secondary link
/// - Accessibility fallback: a plain button for reduced motion and TalkBack
class EmergencySheet extends StatefulWidget {
  const EmergencySheet({super.key});

  /// Show the sheet as a full-screen modal route.
  static Future<void> show(BuildContext context) {
    return Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => const EmergencySheet(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  State<EmergencySheet> createState() => _EmergencySheetState();
}

class _EmergencySheetState extends State<EmergencySheet> {
  double _dragProgress = 0.0;
  bool _dragging = false;
  bool _sending = false;

  @override
  Widget build(BuildContext context) {
    // A drag cannot be performed with a screen reader.
    final mq = MediaQuery.of(context);
    final tapInstead = mq.disableAnimations || mq.accessibleNavigation;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: ShongjogTheme.scaffoldDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: ShongjogTheme.inkDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: l10n.emergencyCloseTooltip,
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(l10n.emergencyCallTitle),
      ),
      // Scrolls when text is large; the controls that get help are pinned
      // below it, so no font size can push them off the screen.
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: Column(
            children: [
              const Icon(Icons.phone_in_talk_rounded,
                  size: 56, color: ShongjogTheme.alertBright),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l10n.emergencyCallNumber,
                  style: const TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w600,
                    color: ShongjogTheme.alertBright,
                    letterSpacing: -0.02,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.emergencySlideInstruction,
                style: TextStyle(
                  fontSize: ShongjogTheme.bodyFloor,
                  color: ShongjogTheme.inkDark.withValues(alpha: 0.7),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 8, 32, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tapInstead) _callButton() else _slideToConfirm(),
              const SizedBox(height: 16),
              // This sheet is dark in both themes, so the theme's primary
              // would be unreadable here in light mode.
              TextButton.icon(
                onPressed: _sending ? null : _sendSos,
                style: TextButton.styleFrom(
                  foregroundColor: ShongjogTheme.inkDark,
                  minimumSize: const Size(0, 48),
                ),
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.message_outlined),
                label: Text(l10n.emergencySendSos),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slideToConfirm() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackWidth = constraints.maxWidth;
        final knobSize = 56.0;
        final maxDrag = trackWidth - knobSize - 8;

        return StatefulBuilder(
          builder: (context, setLocalState) {
            final l10n = AppLocalizations.of(context);
            return Container(
              height: knobSize + 8,
              decoration: BoxDecoration(
                color: ShongjogTheme.surfaceDark,
                borderRadius: BorderRadius.circular(knobSize),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      _dragProgress >= 0.9
                          ? l10n.emergencySlideRelease
                          : l10n.emergencySlideHint,
                      style: TextStyle(
                        fontSize: ShongjogTheme.bodyFloor,
                        color: ShongjogTheme.inkDark.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    // Under the finger the knob tracks exactly; it only
                    // animates on the way back.
                    duration: _dragging
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    left: 4 + (_dragProgress * maxDrag),
                    top: 4,
                    child: GestureDetector(
                      // Keyed so a widget test can drive the real drag rather
                      // than guessing at GestureDetector ordering. The slide
                      // is the control that dials 999 and had no behavioural
                      // test until plan 008.
                      key: const Key('emergencySlideKnob'),
                      onHorizontalDragStart: (_) => _dragging = true,
                      onHorizontalDragUpdate: (d) {
                        final prev = _dragProgress;
                        setLocalState(() {
                          _dragProgress =
                              (_dragProgress + d.delta.dx / maxDrag)
                                  .clamp(0.0, 1.0);
                        });
                        // Haptic tick when crossing the 50% and 90% thresholds,
                        // so a shaking-hand user gets positional feedback.
                        if ((prev < 0.5 && _dragProgress >= 0.5) ||
                            (prev < 0.9 && _dragProgress >= 0.9)) {
                          HapticFeedback.selectionClick();
                        }
                      },
                      onHorizontalDragEnd: (_) {
                        _dragging = false;
                        if (_dragProgress >= 0.9) {
                          _confirmDial();
                        } else {
                          setLocalState(() => _dragProgress = 0);
                        }
                      },
                      child: Container(
                        width: knobSize,
                        height: knobSize,
                        decoration: BoxDecoration(
                          color: ShongjogTheme.alertBright,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: ShongjogTheme.alertBright
                                  .withValues(alpha: 0.4),
                              blurRadius: 12,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Icon(
                          _dragProgress >= 0.9
                              ? Icons.phone_rounded
                              : Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _callButton() {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton.icon(
        onPressed: _confirmDial,
        icon: const Icon(Icons.phone_rounded),
        label: Text(l10n.emergencyCallButton),
      ),
    );
  }

  Future<void> _confirmDial() async {
    // The reserved strongest pattern: a confirmed 999 dial is the single
    // event in this app allowed to use it (importance-frequency rule —
    // a pattern used often stops meaning anything).
    //
    // NOT awaited: the haptic is feedback, the dial is the action.
    unawaited(HapticService.sosConfirm());
    var opened = false;
    try {
      opened = await EmergencyActions.dial(EmergencyActions.police);
    } catch (e) {
      debugPrint('EmergencySheet: dial failed: $e');
    }
    if (!mounted) return;
    if (opened) {
      Navigator.pop(context);
    } else {
      setState(() => _dragProgress = 0);
      _tell(AppLocalizations.of(context).emergencyDialFailed);
    }
  }

  Future<void> _sendSos() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _sending = true);
    try {
      final gps = await quickLocation();
      var name = '';
      var phone = '';
      try {
        final prefs = await SharedPreferences.getInstance();
        name = prefs.getString('user_name') ?? '';
        phone = prefs.getString('user_phone') ?? '';
      } catch (e) {
        debugPrint('EmergencySheet: profile unavailable: $e');
      }
      final report = await EmergencyActions.sendSos(sosSmsBody(
        name: name,
        phone: phone,
        lat: gps?.lat,
        lon: gps?.lon,
      ));
      if (!mounted) return;
      // The sheet stays open whatever happened: calling 999 is still the
      // next step, and the slider is right there.
      _tell(sosFeedback(l10n, report));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _tell(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ShongjogTheme.toneFill(context, SemanticTone.danger),
        duration: const Duration(seconds: 8),
      ),
    );
  }
}
