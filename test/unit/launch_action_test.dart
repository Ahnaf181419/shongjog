import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/launch_action.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.hackathon.shongjog/launch');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    launchAction.take();
  });

  test('without the native side it stays empty and does not throw', () async {
    await launchAction.start();
    expect(launchAction.value, isNull);
  });

  test('a tap is delivered once, at start and while running', () async {
    String? pending = LaunchAction.imOk;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'takeAction');
      final action = pending;
      pending = null;
      return action;
    });
    final seen = <String>[];
    void listener() {
      final action = launchAction.take();
      if (action != null) seen.add(action);
    }

    launchAction.addListener(listener);
    addTearDown(() => launchAction.removeListener(listener));

    await launchAction.start();
    expect(seen, [LaunchAction.imOk]);

    // The same button again must work again.
    for (final next in [LaunchAction.imOk, LaunchAction.warnings]) {
      pending = next;
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('onAction', next)),
        (_) {},
      );
    }
    expect(seen,
        [LaunchAction.imOk, LaunchAction.imOk, LaunchAction.warnings]);
    expect(launchAction.value, isNull);
  });

  test('a pairing link goes to its own listeners', () async {
    messenger.setMockMethodCallHandler(
        channel, (call) async => 'shongjog://pair?v=1');
    addTearDown(() => launchAction.pairLink.value = null);
    await launchAction.start();
    expect(launchAction.value, isNull);
    expect(launchAction.pairLink.value, 'shongjog://pair?v=1');
  });
}
