// material.dart is the repo-wide import; the material_ui sweep is a
// deferred mechanical migration (master plan PHASE 4.5), not something
// new files should start piecemeal.
//
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/emergency/sos_session.dart';
import 'package:shongjog/features/household/household_card.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/household/household_store.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';
import 'package:shongjog/l10n/app_localizations.dart';

import 'test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The profile lives in SharedPreferences (mocked); the SMS queue would
  // otherwise persist through path_provider, which never returns under
  // `flutter test` — the in-memory store keeps the queue logic identical
  // (same pattern as safety_status_gps_test.dart).
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    pendingSmsService.useStore(MemorySmsQueueStore());
    mockSmsPermission();
    connectivityProvider.debugSetOnline(false);
  });

  tearDown(() {
    GeolocatorPlatform.instance = _restoreGeolocator();
    // Leave the singletons clean for other suites.
    connectivityProvider.debugSetOnline(false);
    safetyStatusService.clear();
  });

  const populatedProfile = HouseholdProfile(members: [
    HouseholdMember(
        name: 'আয়েশা বেগম',
        relation: 'মা',
        age: 62,
        phone: '01712345678',
        needsHelpMoving: true),
    HouseholdMember(name: 'নূর', relation: 'ছেলে', age: 3),
  ]);

  testWidgets('empty profile shows the setup invitation, no check-in button',
      (tester) async {
    await tester.pumpWidget(
        localizedApp(const Scaffold(body: HouseholdCard())));
    // Post-frame load + async read + repaint.
    await tester.pump();
    await tester.pump();

    expect(find.text('পরিবারের তথ্য দিন'), findsOneWidget);
    expect(find.text('জরুরি সময়ে এক চাপে সবাইকে খবর দিন'), findsOneWidget);
    expect(find.text('সদস্য যোগ করুন'), findsOneWidget);
    expect(find.text('সবাইকে জানান: আমি ঠিক আছি'), findsNothing);
  });

  testWidgets('populated profile shows counts and the check-in button',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(populatedProfile),
    });
    await tester.pumpWidget(
        localizedApp(const Scaffold(body: HouseholdCard())));
    await tester.pump();
    await tester.pump();

    expect(find.text('আমার পরিবার'), findsOneWidget);
    expect(find.text('২ জন সদস্য'), findsOneWidget);
    expect(find.text('১ জনকে সাহায্য নিয়ে যেতে হবে'), findsOneWidget);
    expect(find.text('সবাইকে জানান: আমি ঠিক আছি'), findsOneWidget);
  });

  testWidgets('a member SAFE report records their last check-in line',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(HouseholdProfile(
          members: [
            for (final m in populatedProfile.members)
              m.name == 'আয়েশা বেগম' ? m.copyWith(publicKey: 'her-key') : m,
          ])),
    });
    await tester.pumpWidget(
        localizedApp(const Scaffold(body: HouseholdCard())));
    await tester.pump();
    await tester.pump();

    Future<void> arrives(String id, {String? signedBy}) async {
      safetyStatusService.ingest(SafetyReport(
        id: id,
        userId: 'u-1',
        userName: 'আয়েশা বেগম',
        userPhone: '',
        status: SafetyReport.safeStatus,
        timestamp: DateTime.now(),
        viaMesh: true,
        signedBy: signedBy,
      ));
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
    }

    // Only her name: shown as what somebody says, and not recorded.
    await arrives('r-0');
    expect(find.textContaining('যাচাই করা হয়নি'), findsOneWidget);
    expect(find.textContaining('ঠিক আছে'), findsNothing);
    expect(await HouseholdStore.loadCheckIns(), isEmpty);

    // Signed by her own phone: recorded, and the line says so.
    await arrives('r-1', signedBy: 'her-key');

    expect(find.textContaining('ঠিক আছে'), findsOneWidget);
    expect(find.textContaining('আয়েশা বেগম —'), findsOneWidget);
  });

  testWidgets('check-in tap while offline queues the SMS and says so',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(populatedProfile),
    });
    // No cell signal: the radio refuses the message.
    const sms = MethodChannel('dev.hackathon.shongjog/sms');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(sms, (_) async => false);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(sms, null));
    // GPS denied — the fix must fail quietly, not block the check-in.
    GeolocatorPlatform.instance = _FakeGeolocator(
      permission: LocationPermission.deniedForever,
      position: null,
    );

    await tester.pumpWidget(
        localizedApp(const Scaffold(body: HouseholdCard())));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('সবাইকে জানান: আমি ঠিক আছি'));
    // Fixed pumps, not pumpAndSettle — the _sending spinner never settles
    // (same as the safety status tests).
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    // One member has a phone (no emergency contacts saved) and the radio
    // did not take it → one queued SMS, and the card says it has NOT gone.
    expect(pendingSmsService.pending, 1);
    expect(find.textContaining('এখনো জানানো যায়নি'), findsOneWidget);
  });

  testWidgets('"I am OK" during an SOS ends it first, or sends nothing',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(populatedProfile),
    });
    mockSmsPermission();
    pendingSmsService.useStore(MemorySmsQueueStore());
    const sms = MethodChannel('dev.hackathon.shongjog/sms');
    final sent = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(sms,
        (call) async {
      sent.add((call.arguments as Map)['body'] as String);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(sms, null));
    GeolocatorPlatform.instance = _FakeGeolocator(
      permission: LocationPermission.deniedForever,
      position: null,
    );
    await tester.pumpWidget(
        localizedApp(const Scaffold(body: HouseholdCard())));
    await tester.pump();
    await tester.pump();
    await tester.runAsync(() => sosSession.start(null));
    sent.clear();

    final l10n = lookupAppLocalizations(const Locale('bn'));
    Future<void> press(String label) async {
      await tester.tap(find.text(label));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(pumpEventQueue); // the queue began out there
      }
    }

    await press('সবাইকে জানান: আমি ঠিক আছি');
    await press(l10n.sosKeepOn);
    expect(sent, isEmpty);
    expect(sosSession.record, isNotNull);

    await press('সবাইকে জানান: আমি ঠিক আছি');
    await press(l10n.sosSafeNow);
    expect(sosSession.record, isNull);
    expect(sent.single, contains('নিরাপদ'));
  });
}

GeolocatorPlatform _restoreGeolocator() => _OriginalGeolocatorHolder.instance;

class _OriginalGeolocatorHolder {
  // Captured once at first use; restoring the original method-channel
  // instance keeps these tests from leaking the fake into other suites.
  static final GeolocatorPlatform instance = GeolocatorPlatform.instance;
}

class _FakeGeolocator extends GeolocatorPlatform {
  final LocationPermission permission;
  final Position? position;

  _FakeGeolocator({required this.permission, required this.position});

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    if (position == null) throw Exception('no fix');
    return position!;
  }
}
