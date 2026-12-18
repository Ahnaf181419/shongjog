import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/threat_state_service.dart';
import 'package:shongjog/features/alerts/alert_controller.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 22, 12);

  group('AlertController — what deserves the full-screen takeover', () {
    test('a rise to warning presents the alert', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isTrue);
    });

    test('a rise straight to crisis presents the alert', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.crisis, t0), isTrue);
    });

    test('watch never presents — the home banner is its job', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.watch, t0), isFalse);
    });

    test('peace never presents', () {
      final c = AlertController(initialLevel: ThreatLevel.watch);
      expect(c.shouldAlert(ThreatLevel.peace, t0), isFalse);
    });

    test('de-escalation stays silent', () {
      final c = AlertController(initialLevel: ThreatLevel.crisis);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isFalse);
      expect(c.shouldAlert(ThreatLevel.peace, t0), isFalse);
    });

    test('the level standing at attach time never re-alerts', () {
      // The shell seeds the controller with the current level, so a level
      // carried over from a previous session cannot re-alarm on launch.
      final c = AlertController(initialLevel: ThreatLevel.warning);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isFalse);
    });

    test('the same level inside the dedupe window does not alert twice', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isTrue);
      // warning -> peace -> warning is a flapping feed; the second warning
      // inside the window must not machine-gun the user.
      c.shouldAlert(ThreatLevel.peace, t0.add(const Duration(seconds: 5)));
      expect(
        c.shouldAlert(ThreatLevel.warning, t0.add(const Duration(seconds: 10))),
        isFalse,
      );
    });

    test('the same level after the dedupe window alerts again', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isTrue);
      c.shouldAlert(ThreatLevel.peace, t0.add(const Duration(seconds: 5)));
      expect(
        c.shouldAlert(
            ThreatLevel.warning, t0.add(const Duration(seconds: 5 + 61))),
        isTrue,
      );
    });

    test('a rise to a HIGHER level always presents, dedupe notwithstanding', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      expect(c.shouldAlert(ThreatLevel.warning, t0), isTrue);
      // Same family, one step up — the dedupe rule only suppresses a
      // repeat of the SAME level.
      expect(c.shouldAlert(ThreatLevel.crisis, t0.add(const Duration(seconds: 2))),
          isTrue);
    });

    test('the controller tracks the level it last saw', () {
      final c = AlertController(initialLevel: ThreatLevel.peace);
      c.shouldAlert(ThreatLevel.watch, t0);
      // A later rise from watch to warning must present: watch did not
      // consume the "previous" slot for an alert, but it IS the level
      // we are rising from now.
      expect(c.shouldAlert(ThreatLevel.warning, t0.add(const Duration(seconds: 1))),
          isTrue);
    });
  });
}
