import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/connectivity_provider.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/emergency/emergency_actions.dart';
import 'package:shongjog/features/emergency/sos_sms_template.dart';
import 'package:shongjog/features/household/household_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  PendingSmsService service(SendSms send) =>
      PendingSmsService(store: MemorySmsQueueStore(), sendSms: send);

  test('sends without internet: SMS needs only a cell signal', () async {
    connectivityProvider.debugSetOnline(false);
    final to = <String>[];
    final s = service((phone, body) async {
      to.add(phone);
      return true;
    });
    final r = await s.sendNow('b', ['017', '018'], reportId: 'r1');
    expect(to, ['017', '018']);
    expect(r, (sent: 2, pending: 0, handedOff: false));
  });

  test('reports only what the radio confirmed, and keeps the rest', () async {
    connectivityProvider.debugSetOnline(true);
    addTearDown(() => connectivityProvider.debugSetOnline(false));
    var up = false;
    final s = service((phone, body) async => up || phone == '017');
    final r = await s.sendNow('b', ['017', '018'], reportId: 'r1');
    expect(r, (sent: 1, pending: 1, handedOff: false));

    up = true;
    expect(await s.drain(), 1);
    expect(s.pending, 0);
  });

  test('nobody to tell is not reported as sent', () async {
    final s = service((phone, body) async => true);
    expect(await s.sendNow('b', [], reportId: 'r1'),
        (sent: 0, pending: 0, handedOff: false));
  });

  test('every body says when it was written', () {
    final at = DateTime(2026, 5, 3, 14, 5);
    for (final body in [
      sosSmsBody(name: 'র', phone: '1', at: at),
      safeSmsBody('র', '1', null, null, at: at),
      dangerSmsBody('র', '1', 'বন্যা', 22.1, 91.2, at: at),
    ]) {
      expect(body, contains('সময়: ১৪:০৫, ৩/৫'));
    }
  });

  test('an unknown name or phone is left out, never written as unknown', () {
    final body = sosSmsBody(name: '', phone: '');
    expect(body, isNot(contains('আমি')));
    expect(body, isNot(contains('ফোন')));
  });

  test('danger and safe messages reach household members and contacts, once',
      () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'pref_household_profile': HouseholdProfile.encode(
        const HouseholdProfile(members: [
          HouseholdMember(name: 'করিম', relation: 'বাবা', phone: '01711111111'),
          HouseholdMember(name: 'শিশু', relation: 'মেয়ে'),
        ]),
      ),
      'pref_custom_contacts':
          '[{"id":"c1","nameBn":"ক","phone":"01711111111",'
              '"category":"other","isCustom":true},'
              '{"id":"c2","nameBn":"খ","phone":"01822222222",'
              '"category":"other","isCustom":true}]',
    });
    expect(await EmergencyActions.familyPhones(),
        ['01711111111', '01822222222']);
  });

  test('the message is kept before Android asks for permission', () async {
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final answer = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (_) => answer.future);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = MemorySmsQueueStore();
    final s = PendingSmsService(store: store, sendSms: (_, _) async => true);
    final sending = s.sendNow('help', ['017'], reportId: 'sos-1');
    await pumpEventQueue();
    // Android may kill the app here.
    expect(await store.load(), hasLength(1));
    answer.complete({13: 1});
    expect((await sending).sent, 1);
  });
}
