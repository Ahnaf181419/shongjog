import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/haptics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Every `HapticFeedback.*` call lands on `SystemChannels.platform` as
  /// `HapticFeedback.vibrate` with a `HapticFeedbackType.*` argument (legacy
  /// `vibrate()` passes none). Recorded as (type, timestamp).
  final calls = <(String, DateTime)>[];
  List<String> types() => calls.map((c) => c.$1).toList();
  int gapMs(int i) => calls[i + 1].$2.difference(calls[i].$2).inMilliseconds;

  void mockHaptics({bool noActuator = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(('${call.arguments}', DateTime.now()));
        if (noActuator) throw MissingPluginException('no actuator');
      }
      return null;
    });
  }

  setUp(() {
    calls.clear();
    mockHaptics();
    HapticService.setEnabled(true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    HapticService.setEnabled(true);
  });

  group('HapticService one-shots', () {
    test('lightTap issues exactly one light impact', () async {
      await HapticService.lightTap();
      expect(types(), ['HapticFeedbackType.lightImpact']);
    });

    test('mediumTap issues exactly one selection click', () async {
      await HapticService.mediumTap();
      expect(types(), ['HapticFeedbackType.selectionClick']);
    });

    test('success issues exactly one medium impact', () async {
      await HapticService.success();
      expect(types(), ['HapticFeedbackType.mediumImpact']);
    });

    test('warn issues exactly one heavy impact', () async {
      await HapticService.warn();
      expect(types(), ['HapticFeedbackType.heavyImpact']);
    });

    test('tick issues exactly one selection click', () async {
      await HapticService.tick();
      expect(types(), ['HapticFeedbackType.selectionClick']);
    });

    test('strong keeps its heavy impact + legacy vibrate', () async {
      await HapticService.strong();
      expect(types(), hasLength(2));
      expect(types().first, 'HapticFeedbackType.heavyImpact');
      expect(types().last, 'null'); // HapticFeedback.vibrate() passes no argument
    });
  });

  group('HapticService sequences', () {
    test('sosConfirm issues two heavy impacts with a gap', () async {
      await HapticService.sosConfirm();
      expect(types(), [
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.heavyImpact',
      ]);
      expect(gapMs(0), greaterThanOrEqualTo(100));
    });

    test('alertIncoming is three medium impacts, weaker than sosConfirm',
        () async {
      await HapticService.alertIncoming();
      expect(types(), [
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.mediumImpact',
      ]);
      expect(gapMs(0), greaterThanOrEqualTo(80));
      expect(gapMs(1), greaterThanOrEqualTo(80));
    });

    test('checkInSent is a soft double tick', () async {
      await HapticService.checkInSent();
      expect(types(), [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.lightImpact',
      ]);
      expect(gapMs(0), greaterThanOrEqualTo(50));
    });

    test('disabling mid-pattern stops the remaining pulses', () async {
      HapticService.sosConfirm(); // fire-and-forget, as call sites do
      await Future<void>.delayed(const Duration(milliseconds: 10));
      HapticService.setEnabled(false);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(calls.length, lessThanOrEqualTo(1));
    });

    test('a new pattern supersedes an in-flight one instead of stacking',
        () async {
      HapticService.sosConfirm();
      await HapticService.alertIncoming();
      expect(
        types().where((t) => t == 'HapticFeedbackType.heavyImpact').length,
        lessThanOrEqualTo(1),
      );
      expect(
        types().where((t) => t == 'HapticFeedbackType.mediumImpact').length,
        3,
      );
    });
  });

  group('HapticService degradation', () {
    test('every method is a no-op when disabled', () async {
      HapticService.setEnabled(false);
      await HapticService.lightTap();
      await HapticService.mediumTap();
      await HapticService.success();
      await HapticService.warn();
      await HapticService.strong();
      await HapticService.tick();
      await HapticService.sosConfirm();
      await HapticService.alertIncoming();
      await HapticService.checkInSent();
      expect(calls, isEmpty);
    });

    test('a device without an actuator never throws', () async {
      mockHaptics(noActuator: true);
      await HapticService.lightTap();
      await HapticService.mediumTap();
      await HapticService.success();
      await HapticService.warn();
      await HapticService.strong();
      await HapticService.tick();
      await HapticService.sosConfirm();
      await HapticService.alertIncoming();
      await HapticService.checkInSent();
      // The platform was still asked — it just failed, and the failure is
      // swallowed rather than surfacing as an unhandled async error.
      expect(calls, isNotEmpty);
    });

    test('fire-and-forget sequences produce no unhandled error', () async {
      mockHaptics(noActuator: true);
      HapticService.sosConfirm();
      HapticService.alertIncoming();
      HapticService.checkInSent();
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
  });

  test('all haptic event labels are defined', () {
    expect(HapticEventLabels.lightTap, 'lightTap');
    expect(HapticEventLabels.mediumTap, 'mediumTap');
    expect(HapticEventLabels.success, 'success');
    expect(HapticEventLabels.warn, 'warn');
    expect(HapticEventLabels.strong, 'strong');
    expect(HapticEventLabels.tick, 'tick');
    expect(HapticEventLabels.sosConfirm, 'sosConfirm');
    expect(HapticEventLabels.alertIncoming, 'alertIncoming');
    expect(HapticEventLabels.checkInSent, 'checkInSent');
  });
}
