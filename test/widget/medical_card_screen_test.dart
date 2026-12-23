import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/medical_card/medical_card_screen.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'fake_url_launcher.dart';
import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeUrlLauncher launcher;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    launcher = FakeUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
  });

  tearDown(() => UrlLauncherPlatform.instance = FakeUrlLauncher());

  void seedHousehold({bool withMedical = true}) {
    SharedPreferences.setMockInitialValues({
      'user_name': 'রহিমা',
      'user_phone': '01712345678',
      'pref_household_profile': HouseholdProfile.encode(
        HouseholdProfile(
          members: [
            HouseholdMember(
              name: 'রহিমা',
              relation: 'মা',
              age: 34,
              phone: '01712345678',
              bloodGroup: withMedical ? 'O+' : null,
              medicalNotes: withMedical ? 'ডায়াবেটিস আছে' : null,
            ),
            const HouseholdMember(name: 'সালমা', relation: 'মেয়ে', age: 6),
          ],
        ),
      ),
    });
  }

  Future<void> boot(WidgetTester tester) async {
    await tester.pumpWidget(localizedApp(const MedicalCardScreen()));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  group('MedicalCardScreen', () {
    testWidgets('shows the owner, their number, and medical details',
        (tester) async {
      seedHousehold();
      await boot(tester);

      expect(find.text('জরুরি তথ্য কার্ড'), findsWidgets);
      expect(find.textContaining('রহিমা'), findsWidgets);
      expect(find.textContaining('01712345678'), findsWidgets);
      // Blood group and medical notes — the parts a responder acts on.
      expect(find.textContaining('O+'), findsWidgets);
      expect(find.textContaining('ডায়াবেটিস আছে'), findsWidgets);
    });

    testWidgets('members without medical details are not listed',
        (tester) async {
      seedHousehold(withMedical: false);
      await boot(tester);

      // The owner's card still shows; the child has nothing to carry.
      expect(find.textContaining('রহিমা'), findsWidgets);
      expect(find.textContaining('সালমা'), findsNothing);
    });

    testWidgets('an empty household shows the add prompt', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await boot(tester);

      expect(find.text('তথ্য যোগ করুন'), findsOneWidget);
    });

    testWidgets('share sends the card over SMS', (tester) async {
      seedHousehold();
      await boot(tester);

      await tester.tap(find.byIcon(Icons.ios_share_rounded).first);
      await tester.pump();

      expect(launcher.launchedUrls.length, 1);
      final url = launcher.launchedUrls.first;
      expect(url, startsWith('sms:'));
      // The body is percent-encoded in the URL ('O+' -> 'O%2B');
      // queryParameters decodes it back.
      final body = Uri.parse(url).queryParameters['body'] ?? '';
      expect(body, contains('O+'));
      expect(body, contains('01712345678'));
    });
  });
}
