import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/mesh_comm/mesh_chat_screen.dart';
import 'package:shongjog/features/pairing/identity.dart';
import 'package:shongjog/features/pairing/pair_link.dart';
import 'package:shongjog/features/pairing/pairing_screen.dart';
import 'package:shongjog/l10n/app_localizations_bn.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = AppLocalizationsBn();
  final theirs = PairLink.own(
      name: 'করিম', phone: '01712345678', key: encodeKey(List.filled(32, 7)))!;

  setUp(() {
    SharedPreferences.setMockInitialValues({'user_name': 'রহিমা'});
    FlutterSecureStorage.setMockInitialValues({});
    Identity.debugForget();
  });

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localizedApp(screen));
    await settle(tester);
  }

  testWidgets('shows a code the other phone can read', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await show(tester, const PairingScreen());
    expect(find.byType(QrImageView), findsOneWidget);
    await tester.tap(find.text(l10n.pairCopy));
    await settle(tester);
    final link = PairLink.parse(copied!)!;
    expect(link.name, 'রহিমা');
    expect(link.key, await Identity.publicKey());
  });

  testWidgets('asks for a name first', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await show(tester, const PairingScreen());
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text(l10n.pairNeedsName), findsOneWidget);
  });

  testWidgets('a link adds nobody before the person agrees', (tester) async {
    await show(tester, PairRequestScreen('$theirs'));
    expect(find.text('করিম'), findsOneWidget);
    expect(find.text('০১৭১২৩৪৫৬৭৮'), findsOneWidget);
    expect((await HouseholdStore.load()).isEmpty, isTrue);

    await tester.tap(find.text(l10n.pairAdd));
    await settle(tester);
    final m = (await HouseholdStore.load()).members.single;
    expect((m.name, m.phone, m.publicKey),
        ('করিম', '01712345678', theirs.key));
    expect(find.byType(PairingScreen), findsOneWidget);
  });

  testWidgets('joins the member with the same number, keeping their details',
      (tester) async {
    await HouseholdStore.addMember(const HouseholdMember(
        name: 'আব্বা', relation: 'বাবা', phone: '+8801712345678',
        bloodGroup: 'O+')); //
    await show(tester, PairRequestScreen('$theirs'));
    expect(find.text(l10n.pairReplaceWarning('আব্বা')), findsNothing);
    await tester.tap(find.text(l10n.pairAdd));
    await settle(tester);
    final m = (await HouseholdStore.load()).members.single;
    expect((m.name, m.phone, m.bloodGroup, m.publicKey),
        ('আব্বা', '+8801712345678', 'O+', theirs.key));
  });

  testWidgets('warns before another phone takes a paired place',
      (tester) async {
    final old = encodeKey(List.filled(32, 9));
    await HouseholdStore.addMember(HouseholdMember(
        name: 'করিম', relation: '', phone: '01712345678', publicKey: old));
    await show(tester, PairRequestScreen('$theirs'));
    expect(find.text(l10n.pairReplaceWarning('করিম')), findsOneWidget);
    expect(find.text(l10n.pairAdd), findsNothing);
    expect((await HouseholdStore.load()).members.single.publicKey, old);
    await tester.tap(find.text(l10n.pairReplace));
    await settle(tester);
    expect((await HouseholdStore.load()).members.single.publicKey, theirs.key);
  });

  testWidgets('a broken link, our own, and a known one offer nothing to add',
      (tester) async {
    await show(tester, const PairRequestScreen('shongjog://pair?v=1&n=x'));
    expect(find.text(l10n.pairBadLink), findsOneWidget);
    expect(find.text(l10n.pairAdd), findsNothing);

    final own = PairLink.own(
        name: 'x', phone: '', key: (await Identity.publicKey())!)!;
    await tester.pumpWidget(const SizedBox());
    await show(tester, PairRequestScreen('$own'));
    expect(find.text(l10n.pairOwnLink), findsOneWidget);
    expect(find.text(l10n.pairAdd), findsNothing);

    await HouseholdStore.addMember(HouseholdMember(
        name: 'করিম', relation: '', publicKey: theirs.key));
    await tester.pumpWidget(const SizedBox());
    await show(tester, PairRequestScreen('$theirs'));
    expect(find.text(l10n.pairAlready('করিম')), findsOneWidget);
    expect(find.text(l10n.pairAdd), findsNothing);
  });

  testWidgets('a report in a chat says whether it is verified',
      (tester) async {
    await HouseholdStore.addMember(HouseholdMember(
        name: 'আব্বা', relation: '', publicKey: await Identity.publicKey()));
    final plain = 'SAFE:${jsonEncode({
          'id': '1', 'userId': 'u', 'userName': 'করিম', 'userPhone': '',
          'status': 'safe', 'timestamp': DateTime.now().toIso8601String(), //
        })}';
    final signed = await tester.runAsync(() => signReport(plain));
    Future<void> showText(String text) => show(
        tester,
        Material(
            child: MeshReportText(text,
                key: ValueKey(text), color: Colors.black, isMe: false)));

    await showText(plain);
    expect(find.textContaining(l10n.pairSafeClaimed('করিম')), findsOneWidget);
    expect(find.textContaining(l10n.pairNotVerified), findsOneWidget);
    await showText(signed!);
    expect(find.textContaining(l10n.pairSafeProven('আব্বা')), findsOneWidget);
    expect(find.textContaining(l10n.pairVerified), findsOneWidget);
    await showText(signed.replaceFirst('করিম', 'রহিম'));
    expect(find.textContaining(l10n.pairNotVerified), findsOneWidget);
    await showText('SAFE: we are home');
    expect(find.text('SAFE: we are home'), findsOneWidget);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    await HouseholdStore.addMember(HouseholdMember(
        name: 'করিম', relation: 'ভাই', publicKey: encodeKey(List.filled(32, 9))));
    for (final screen in [
      const PairingScreen(),
      PairRequestScreen('$theirs'),
    ]) {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(localizedApp(screen));
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    }
  });
}

/// The key pair is made in pure Dart, outside the test's fake time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}
