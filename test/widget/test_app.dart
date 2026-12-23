import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/l10n/app_localizations.dart';

/// Wraps [child] in a [MaterialApp] that provides the localization delegates
/// every screen now requires via [AppLocalizations.of].
/// Forces Bangla locale so tests match their hardcoded Bangla assertions.
Widget localizedApp(
  Widget child, {
  Map<String, WidgetBuilder>? routes,
  Map<String, Widget Function(RouteSettings)>? routesWithArgs,
}) {
  return MaterialApp(
    locale: const Locale('bn'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
    routes: routes ?? const {},
    onGenerateRoute: routesWithArgs == null
        ? null
        : (settings) {
            final builder = routesWithArgs[settings.name];
            if (builder == null) return null;
            return MaterialPageRoute(
              settings: settings,
              builder: (ctx) => builder(settings),
            );
          },
  );
}

/// Answers the SMS permission request. Without this the plugin channel never
/// replies under `flutter test` and a send waits for ever.
void mockSmsPermission({bool granted = true}) {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final status = granted ? 1 : 0;
  messenger.setMockMethodCallHandler(channel, (call) async {
    return switch (call.method) {
      'requestPermissions' => {
          for (final p in call.arguments as List) p as int: status,
        },
      'checkPermissionStatus' => status,
      _ => null,
    };
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

/// Location refused for good. Same reason as [mockSmsPermission]: an unmocked
/// plugin channel never replies.
void mockNoLocation() {
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const deniedForever = 1;
  messenger.setMockMethodCallHandler(
      channel, (call) async => deniedForever);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}
