import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
// Resolved transitively via path_provider; pubspec is frozen for this phase.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/medical_card/lock_card.dart';
import 'package:shongjog/features/medical_card/lock_card_screen.dart';
import 'package:shongjog/features/my_data/backup_file.dart';
import 'package:shongjog/features/my_data/my_data.dart';
import 'package:shongjog/features/my_data/my_data_screen.dart';
import 'package:shongjog/l10n/app_localizations_bn.dart';

import 'test_app.dart';

class _FakePaths extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async => '/nowhere';
  @override
  Future<String?> getTemporaryPath() async => '/nowhere';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = AppLocalizationsBn();
  const channel = MethodChannel('dev.hackathon.shongjog/files');
  late List<MethodCall> calls;
  Object? opened;

  setUp(() {
    SharedPreferences.setMockInitialValues({'user_name': 'রহিমা'});
    FlutterSecureStorage.setMockInitialValues({});
    PathProviderPlatform.instance = _FakePaths();
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'save' => true,
        'open' => opened,
        _ => null,
      };
    });
  });

  Future<void> settle(WidgetTester tester, [int rounds = 5]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  /// Making a key from a password takes real time.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await settle(tester, 1);
    }
    expect(done(), isTrue);
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localizedApp(screen));
    await settle(tester);
  }

  testWidgets('a backup needs a good password, typed twice, and then opens',
      (tester) async {
    await show(tester, const MyDataScreen());
    await tester.tap(find.text(l10n.myDataBackupMake));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, 'short');
    await tester.tap(find.text(l10n.pairNext));
    await tester.pump();
    expect(find.text(l10n.myDataPasswordShort('৮')), findsOneWidget);
    await tester.enterText(fields.first, 'long enough');
    await tester.enterText(fields.last, 'long enougj');
    await tester.tap(find.text(l10n.pairNext));
    await tester.pump();
    expect(find.text(l10n.myDataPasswordDiffers), findsOneWidget);
    expect(calls, isEmpty);

    await tester.enterText(fields.last, 'long enough');
    await tester.tap(find.text(l10n.pairNext));
    await until(tester, () => calls.isNotEmpty);
    await settle(tester);
    expect(find.text(l10n.myDataSaved), findsOneWidget);
    final file = (calls.single.arguments as Map)['bytes'] as Uint8List;
    final content =
        await tester.runAsync(() => openBackup(file, 'long enough'));
    expect((content!['values'] as Map)['user_name'], 'রহিমা');
  });

  testWidgets('a wrong password or file says so and changes nothing',
      (tester) async {
    opened = await tester.runAsync(() => sealBackup({
          'made': '2026-12-01T00:00:00.000Z',
          'values': {'user_name': 'করিম'},
        }, 'right password'));
    await show(tester, const MyDataScreen());
    Future<void> tryWith(String password) async {
      await tester.tap(find.text(l10n.myDataRestoreOpen));
      await settle(tester);
      await tester.enterText(find.byType(TextField), password);
      await tester.tap(find.text(l10n.pairNext));
    }

    await tryWith('wrong password');
    await until(tester,
        () => find.text(l10n.myDataWrongPassword).evaluate().isNotEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_name'), 'রহিমা');

    await tryWith('right password');
    await until(
        tester, () => find.byType(RestoreScreen).evaluate().isNotEmpty);
    await settle(tester);
    expect(find.text(l10n.myDataGroupMe), findsOneWidget);
    expect(find.text(l10n.myDataGroupFamily), findsNothing);
    expect(prefs.getString('user_name'), 'রহিমা', reason: 'only shown so far');
    expect(calls.map((c) => c.method), isNot(contains('restart')));

    await tester.tap(find.text(l10n.myDataReplace));
    await until(tester, () => calls.last.method == 'restart');
    expect(prefs.getString('user_name'), 'করিম');

    opened = Uint8List.fromList(List.filled(100, 65));
    await tester.pumpWidget(const SizedBox());
    await show(tester, const MyDataScreen());
    await tester.tap(find.text(l10n.myDataRestoreOpen));
    await settle(tester);
    expect(find.text(l10n.myDataNotABackup), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('nothing is replaced when every part is unticked',
      (tester) async {
    final backup = Backup.fromJson({
      'values': {'user_name': 'করিম'},
    });
    await show(tester, RestoreScreen(backup: backup, now: null));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text(l10n.myDataReplace));
    await settle(tester);
    expect(calls, isEmpty);
  });

  testWidgets('deleting takes a tick and a long press', (tester) async {
    await show(tester, const DeleteMyDataScreen());
    final prefs = await SharedPreferences.getInstance();
    await tester.longPress(find.text(l10n.myDataHold));
    await settle(tester);
    expect(prefs.getKeys(), isNotEmpty);

    await tester.tap(find.text(l10n.myDataUnderstood));
    await tester.pump();
    await tester.tap(find.text(l10n.myDataHold));
    await settle(tester);
    expect(prefs.getKeys(), isNotEmpty);
    expect(find.text(l10n.myDataHoldHint), findsOneWidget);

    await tester.longPress(find.text(l10n.myDataHold));
    await until(tester, () => calls.isNotEmpty);
    expect(calls.single.method, 'restart');
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('the lock card shows its text before it goes up', (tester) async {
    String? shown;
    LockCard.debugShow = (title, body) async {
      shown = body;
      return body != null;
    };
    addTearDown(() => LockCard.debugShow = null);
    await HouseholdStore.addMember(const HouseholdMember(
        name: 'সালমা', relation: '', bloodGroup: 'O+', medicalNotes: 'হাঁপানি'));
    await show(tester, const LockCardScreen());
    expect(find.text(l10n.pairLockWarning), findsOneWidget);
    expect(shown, isNull);
    await tester.tap(find.text(l10n.householdMemberMedicalNotes));
    await tester.pump();
    expect(find.textContaining('হাঁপানি'), findsNothing);
    await tester.tap(find.text(l10n.pairLockOn));
    await settle(tester);
    expect(shown, allOf(contains('O+'), isNot(contains('হাঁপানি'))));
    await tester.tap(find.text(l10n.pairLockOff));
    await settle(tester);
    expect(shown, isNull);
    expect(await LockCard.choice(), isNull);
  });

  testWidgets('fits a small phone with very large text', (tester) async {
    await HouseholdStore.addMember(const HouseholdMember(
        name: 'সালমা', relation: '', phone: '01712345678', bloodGroup: 'O+'));
    final backup = await tester.runAsync(MyData.current);
    for (final screen in [
      const MyDataScreen(),
      const DeleteMyDataScreen(),
      RestoreScreen(backup: backup!, now: backup),
      const LockCardScreen(),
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
