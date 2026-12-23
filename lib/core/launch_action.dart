import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the home-screen widget or the quick-settings tile asked the app to
/// open: [imOk], [warnings], or null when nothing is waiting.
///
/// A request to show a screen, never permission to send anything.
class LaunchAction extends ValueNotifier<String?> {
  LaunchAction._() : super(null);

  static const imOk = 'im_ok';
  static const warnings = 'warnings';

  /// A `shongjog://pair` link that opened the app, or null. Kept apart from
  /// [value], whose listeners know only the two words above. Unchecked: any
  /// app or web page can send one. Whoever handles it sets it back to null.
  final ValueNotifier<String?> pairLink = ValueNotifier(null);

  static const _channel = MethodChannel('dev.hackathon.shongjog/launch');

  /// Picks up the tap that opened the app and listens for later ones. Add
  /// listeners first. Does nothing where the native side is missing.
  Future<void> start() async {
    if (kIsWeb) return;
    // The native side keeps the action until it is taken, so a tap that comes
    // before this runs is not lost, and none is handled twice.
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAction') await _fetch();
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final action = await _channel.invokeMethod<String>('takeAction');
      if (action == null) return;
      (action.startsWith('shongjog:') ? pairLink : this).value = action;
    } on MissingPluginException {
      // Tests, and platforms without the widget.
    } on PlatformException catch (e) {
      debugPrint('LaunchAction: $e');
    }
  }

  /// The waiting action, which then counts as handled.
  String? take() {
    final action = value;
    value = null;
    return action;
  }
}

final LaunchAction launchAction = LaunchAction._();
