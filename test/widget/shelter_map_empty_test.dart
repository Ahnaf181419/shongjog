import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show EventChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/shelter/shelter_map_screen.dart';
import 'package:shongjog/features/shelter/widgets/no_shelter_list_notice.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('with no verified shelters the tab still shows the map, says the '
      'list is missing, and opens the place search', (tester) async {
    const connectivity =
        EventChannel('dev.fluttercommunity.plus/connectivity_status');
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        connectivity, MockStreamHandler.inline(onListen: (_, _) {}));

    await tester.pumpWidget(localizedApp(const ShelterMapScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    // Not an endless spinner: an empty list is the normal state today.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(NoShelterListNotice), findsOneWidget);
    expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);

    await tester.tap(find.descendant(
      of: find.byType(NoShelterListNotice),
      matching: find.byIcon(Icons.search_rounded),
    ));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
