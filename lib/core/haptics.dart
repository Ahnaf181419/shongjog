import 'package:flutter/services.dart';

/// Codified haptic vocabulary per `docs/design.md` §13.1.
///
/// | Event | Method | Flutter API |
/// |---|---|---|
/// | Mic press | [lightTap] | `HapticFeedback.lightImpact()` |
/// | Card open / selection | [mediumTap] | `HapticFeedback.selectionClick()` |
/// | Answer rendered | [success] | `HapticFeedback.mediumImpact()` |
/// | Low-confidence answer | [warn] | `HapticFeedback.heavyImpact()` |
/// | Emergency confirmed (legacy) | [strong] | `heavyImpact()` + `vibrate()` |
/// | Slide knob at 50% / 90% | [tick] | `HapticFeedback.selectionClick()` |
/// | SOS dispatch confirmed | [sosConfirm] | heavy · 120ms · heavy |
/// | Incoming alert / call | [alertIncoming] | medium · 90ms · medium · 90ms · medium |
/// | Check-in sent | [checkInSent] | light · 60ms · light |
///
/// Design rules:
/// * Clear > rich > buzzy. Every signature is a few crisp, discrete impacts —
///   never a long rumble. Buzzy is worse than silent.
/// * Strength tracks importance: [lightTap] < [success] < [warn] < [sosConfirm].
/// * **Importance-frequency rule:** the strongest pattern must stay rare or it
///   stops meaning anything. [sosConfirm] is reserved for the user confirming an
///   SOS / emergency dispatch (999 dial, SOS broadcast) — the only event allowed
///   to use it. Incoming alerts, calls, check-ins and answers use weaker
///   signatures. [strong] is kept for existing call sites; new emergency code
///   should use [sosConfirm].
/// * Sequences differ in pulse *count* and *gap*, not only in strength, so they
///   stay distinguishable on cheap rural actuators that flatten every impact to
///   the same weak buzz.
/// * Degradation: every method swallows platform errors, so a device with no
///   actuator (or an unsupported API level) is a silent no-op, never a throw.
///
/// Reduced motion: this service holds no [BuildContext] and never reads
/// `MediaQuery.disableAnimations` — [setEnabled] is its only gate, applied
/// uniformly to every method. The §13.1 claim that haptics follow reduced motion
/// is therefore a call-site responsibility (wire the OS setting to
/// [setEnabled]); it is not enforced here.
class HapticService {
  static bool _enabled = true;

  /// Bumped by every sequence and by [setEnabled] `false`; a sequence whose token
  /// has gone stale stops before its next pulse instead of stacking.
  static int _sequence = 0;

  static void setEnabled(bool enabled) {
    _enabled = enabled;
    if (!enabled) _sequence++; // cancel a pattern that is already playing
  }

  /// Mic press.
  static Future<void> lightTap() => _fire(HapticFeedback.lightImpact);

  /// Card open, selection.
  static Future<void> mediumTap() => _fire(HapticFeedback.selectionClick);

  /// Answer rendered.
  static Future<void> success() => _fire(HapticFeedback.mediumImpact);

  /// Low-confidence answer.
  static Future<void> warn() => _fire(HapticFeedback.heavyImpact);

  /// Legacy emergency confirmation, kept for existing call sites. Prefer
  /// [sosConfirm] in new code.
  static Future<void> strong() async {
    await _fire(HapticFeedback.heavyImpact);
    await _fire(HapticFeedback.vibrate);
  }

  /// Tick at 50% and 90% of slide-to-confirm knob drag.
  static Future<void> tick() => _fire(HapticFeedback.selectionClick);

  /// Reserved strongest pattern: SOS / emergency dispatch confirmed.
  ///
  /// The only event allowed to use this — see the importance-frequency rule.
  /// Fire-and-forget: the returned future never completes with an error, so
  /// callers may ignore it.
  static Future<void> sosConfirm() => _play(const [
    (HapticFeedback.heavyImpact, 120),
    (HapticFeedback.heavyImpact, 0),
  ]);

  /// Incoming alert / incoming call. Distinct from [sosConfirm] by pulse count
  /// and deliberately weaker.
  static Future<void> alertIncoming() => _play(const [
    (HapticFeedback.mediumImpact, 90),
    (HapticFeedback.mediumImpact, 90),
    (HapticFeedback.mediumImpact, 0),
  ]);

  /// Check-in sent: a soft double-tick, richer than plain [success].
  static Future<void> checkInSent() => _play(const [
    (HapticFeedback.lightImpact, 60),
    (HapticFeedback.lightImpact, 0),
  ]);

  static Future<void> _fire(Future<void> Function() pulse) async {
    if (!_enabled) return;
    try {
      await pulse();
    } catch (_) {
      // No actuator / unsupported API level: degrade to silence.
    }
  }

  /// Plays `(pulse, gapAfterMs)` in order. Stops early when disabled or
  /// superseded mid-pattern, and never throws.
  static Future<void> _play(
    List<(Future<void> Function(), int)> pattern,
  ) async {
    if (!_enabled) return;
    final token = ++_sequence;
    try {
      for (final (pulse, gapMs) in pattern) {
        if (!_enabled || token != _sequence) return;
        await pulse();
        if (gapMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: gapMs));
        }
      }
    } catch (_) {
      // No actuator / unsupported API level: drop the rest of the pattern.
    }
  }
}

/// Bangla label registry for haptic events (debug overlay only).
/// Per `docs/design.md` §15.2 implementation handoff.
class HapticEventLabels {
  static const lightTap = 'lightTap';
  static const mediumTap = 'mediumTap';
  static const success = 'success';
  static const warn = 'warn';
  static const strong = 'strong';
  static const tick = 'tick';
  static const sosConfirm = 'sosConfirm';
  static const alertIncoming = 'alertIncoming';
  static const checkInSent = 'checkInSent';
}
