import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../l10n/app_localizations.dart';
import 'emergency_actions.dart';
import 'sos_sms_template.dart';

/// Full-screen emergency action sheet with slide-to-confirm dial.
///
/// Per design.md §7.5:
/// - Always darkBody background (emergency context demands focus)
/// - Large ৯৯৯ in alertRed, 96sp
/// - Slide-to-confirm knob (≥90% track width triggers dial)
/// - SOS SMS secondary link
/// - Accessibility fallback: collapses to large button for reduced motion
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

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const Spacer(),
              const Icon(Icons.phone_in_talk_rounded,
                  size: 56, color: ShongjogTheme.alertBright),
              const SizedBox(height: 16),
              Text(
                l10n.emergencyCallNumber,
                style: const TextStyle(
                  fontSize: 96,
                  fontWeight: FontWeight.w600,
                  color: ShongjogTheme.alertBright,
                  letterSpacing: -0.02,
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
              const Spacer(),
              if (reduceMotion)
                _reducedMotionButton()
              else
                _slideToConfirm(),
              const SizedBox(height: 24),
              TextButton(
                onPressed: _sendSos,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Was oceanBright — the DARK-mode step — which measured
                    // 2.14:1 on the light sheet. cs.primary resolves per mode.
                    Icon(Icons.message_outlined,
                        color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(l10n.emergencySendSos,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 40),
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
                        color: ShongjogTheme.inkDark.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: _dragProgress == 0 || _dragProgress >= 0.9
                        ? const Duration(milliseconds: 240)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    left: 4 + (_dragProgress * maxDrag),
                    top: 4,
                    child: GestureDetector(
                      // Keyed so a widget test can drive the real drag rather
                      // than guessing at GestureDetector ordering. The slide
                      // is the control that dials 999 and had no behavioural
                      // test until plan 008.
                      key: const Key('emergencySlideKnob'),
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

  Widget _reducedMotionButton() {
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
    try {
      // The reserved strongest pattern: a confirmed 999 dial is the single
      // event in this app allowed to use it (importance-frequency rule —
      // a pattern used often stops meaning anything).
      //
      // NOT awaited: the haptic is feedback, the dial is the action. A
      // pattern that takes 120ms must never sit between a finger and a
      // rescue call — fire it and dial immediately.
      unawaited(HapticService.sosConfirm());
      await EmergencyActions.dial(EmergencyActions.police);
    } catch (e) {
      debugPrint('EmergencySheet: dial failed: $e');
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _sendSos() async {
    final l10n = AppLocalizations.of(context);
    double? lat;
    double? lon;
    String name = l10n.emergencyDefaultUser;
    String phone = l10n.emergencyDefaultPhone;
    String? gpsWarning;

    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        gpsWarning = l10n.emergencyGpsDenied;
      } else {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 5),
          ),
        );
        lat = pos.latitude;
        lon = pos.longitude;
      }
    } catch (_) {
      gpsWarning = l10n.emergencyGpsNotFound;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      name = prefs.getString('user_name') ?? name;
      phone = prefs.getString('user_phone') ?? phone;
    } catch (e) { debugPrint("[Catch] emergency_sheet: $e"); }

    final body = sosSmsBody(
      name: name,
      phone: phone,
      lat: lat,
      lon: lon,
      gpsWarning: gpsWarning,
    );

    final smsOk = await EmergencyActions.sendSos(body);

    if (!mounted) return;

    if (!smsOk) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.emergencySosFailed),
          backgroundColor: ShongjogTheme.alertBright,
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }

    if (gpsWarning != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.emergencyGpsFallbackNotice(gpsWarning, phone)),
          backgroundColor: ShongjogTheme.alertBright,
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }
    Navigator.pop(context);
  }
}