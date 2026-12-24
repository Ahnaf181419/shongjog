import 'package:shongjog/features/safe_beacon/safety_status_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/core/pending_sms_service.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/emergency/emergency_actions.dart';
import 'package:shongjog/features/emergency/sos_session.dart';
import 'package:shongjog/features/emergency/sos_sms_template.dart';
import 'package:shongjog/features/household/household_models.dart';

import '../widget/test_app.dart' show mockSmsPermission;

const _dhaka = (lat: 23.81, lon: 90.41);
const _farther = (lat: 23.813, lon: 90.41); // about 330 m

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.hackathon.shongjog/sms');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<(String, String)> sent;
  late Set<String> unreachable;
  late DateTime now;
  Fix? here;
  final sessions = <SosSession>[];

  SosSession session() {
    final s = SosSession(locate: () async => here, now: () => now);
    sessions.add(s);
    return s;
  }

  List<String> to(String phone) => [
        for (final (p, body) in sent)
          if (p == phone) body,
      ];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'user_name': 'রহিম',
      'pref_household_profile': HouseholdProfile.encode(
        const HouseholdProfile(members: [
          HouseholdMember(name: 'মা', relation: 'মা', phone: '01711111111'),
          HouseholdMember(name: 'ভাই', relation: 'ভাই', phone: '01822222222'),
          // Saved by mistake, and never to be texted a position.
          HouseholdMember(name: 'পুলিশ', relation: '-', phone: '999'),
        ]),
      ),
    });
    mockSmsPermission();
    pendingSmsService.useStore(MemorySmsQueueStore());
    sent = [];
    unreachable = {};
    now = DateTime.now();
    here = _dhaka;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      if (unreachable.contains(args['to'])) return false;
      sent.add((args['to'] as String, args['body'] as String));
      return true;
    });
  });

  tearDown(() async {
    for (final s in sessions) {
      await s.finish(safe: false);
      s.dispose();
    }
    sessions.clear();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('the first message goes to 999 and the family, and is counted by what '
      'the radio confirmed', () async {
    unreachable = {'01822222222'};
    final s = session();
    await s.start(here);
    expect([for (final (p, _) in sent) p], ['999', '01711111111']);
    expect(s.record!.told, {'999', '01711111111'});
    expect(s.record!.messages, 2);
    expect(s.record!.parts, 2 * smsParts(to('999').single));

    // The queue gets the last one through later: the session hears of it.
    unreachable = {};
    await pendingSmsService.drain();
    expect(s.record!.told, contains('01822222222'));
    expect(s.record!.messages, 3);
  });

  test('a new position goes to the family only, after 200 m or 10 minutes',
      () async {
    final s = session();
    await s.start(here);
    sent.clear();

    now = now.add(const Duration(minutes: 2));
    here = (lat: 23.811, lon: 90.41); // about 110 m
    await s.check();
    expect(sent, isEmpty);

    here = _farther;
    now = now.add(const Duration(minutes: 2));
    await s.check();
    expect([for (final (p, _) in sent) p], ['01711111111', '01822222222']);
    expect(sent.first.$2, contains('23.813'));

    // Not moved again, but ten minutes later.
    now = now.add(const Duration(minutes: 9));
    await s.check();
    expect(sent, hasLength(2));
    now = now.add(const Duration(minutes: 1));
    await s.check();
    expect(sent, hasLength(4));
    expect(to('999'), isEmpty);
  });

  test('stops after six updates, and the last one says so', () async {
    final s = session();
    await s.start(here);
    sent.clear();
    for (var i = 0; i < 9; i++) {
      now = now.add(const Duration(minutes: 10));
      await s.check();
    }
    final toMother = to('01711111111');
    expect(toMother, hasLength(SosSession.maxUpdates));
    expect(toMother.last, contains('আর অবস্থান যাবে না'));
    expect(toMother[4], isNot(contains('আর অবস্থান যাবে না')));
    expect(s.watching, isFalse);
  });

  test('an update that did not leave is not counted and not queued', () async {
    final s = session();
    await s.start(here);
    unreachable = {'01711111111', '01822222222'};
    now = now.add(const Duration(minutes: 10));
    await s.check();
    expect(s.updateFailed, isTrue);
    expect(s.record!.updates, 0);
    expect(pendingSmsService.pending, 0);

    unreachable = {};
    now = now.add(const Duration(minutes: 2));
    await s.check();
    expect(s.updateFailed, isFalse);
    expect(s.record!.updates, 1);
  });

  test('the first position found after an SOS without one is sent', () async {
    here = null;
    final s = session();
    await s.start(null);
    sent.clear();
    here = _dhaka;
    now = now.add(const Duration(minutes: 2));
    await s.check();
    expect(to('01711111111').single, contains('23.81,90.41'));
  });

  test('time in which the phone held the app still is noticed', () async {
    final s = session();
    await s.start(here);
    final from = now;
    now = now.add(const Duration(minutes: 40));
    await s.check();
    expect(s.gap, (from, now));
  });

  test('after a restart nothing goes out before the person chooses', () async {
    final first = session();
    await first.start(here);
    await pumpEventQueue();
    first.dispose(); // The process is gone; what it wrote stays.
    sessions.remove(first);
    sent.clear();

    now = now.add(const Duration(minutes: 30));
    here = _farther;
    final s = session();
    expect(await s.restore(), isTrue);
    await s.check();
    expect(sent, isEmpty);
    expect(s.record!.family.first.name, 'মা');
    expect(s.record!.told, hasLength(3));

    s.resume();
    await pumpEventQueue();
    expect([for (final (p, _) in sent) p], ['01711111111', '01822222222']);
  });

  test('after a restart a call for help that never left still goes', () async {
    unreachable = {'01711111111'};
    final first = session();
    await first.start(here);
    await pumpEventQueue();
    first.dispose();
    sessions.remove(first);
    sent.clear();
    unreachable = {};
    await session().restore();
    await pendingSmsService.drain();
    expect([for (final (p, _) in sent) p], ['01711111111']);
  });

  test('after a day it is not offered any more', () async {
    final first = session();
    await first.start(here);
    await pumpEventQueue();
    now = now.add(const Duration(hours: 25));
    expect(await session().restore(), isFalse);
  });

  test('"I am safe now" tells the family once, and drops help still waiting',
      () async {
    unreachable = {'999', '01822222222'};
    final s = session();
    await s.start(here);
    expect(pendingSmsService.pending, 2);
    sent.clear();
    unreachable = {};
    await s.finish(safe: true);
    await pendingSmsService.drain();

    expect([for (final (p, _) in sent) p], ['01711111111', '01822222222']);
    expect(sent.map((m) => m.$2), everyElement(contains('আমি এখন নিরাপদ')));
    expect(await session().restore(), isFalse);
  });

  test('"I am OK" from anywhere drops help that is still waiting, and the '
      'other way round', () async {
    unreachable = {'01711111111'};
    await pendingSmsService.sendNow('help', ['01711111111'],
        reportId: 'danger-1');
    await pendingSmsService.sendNow('are you OK?', ['01711111111'],
        reportId: 'ask-1');
    await pendingSmsService.sendNow('safe', ['01711111111'],
        reportId: 'household-1');
    unreachable = {};
    await pendingSmsService.drain();
    expect(to('01711111111'), ['are you OK?', 'safe']);

    sent.clear();
    unreachable = {'01711111111'};
    await pendingSmsService.sendNow('safe', ['01711111111'],
        reportId: 'household-2');
    unreachable = {};
    await session().start(here);
    await pendingSmsService.drain();
    expect(to('01711111111').single, isNot('safe'));
  });

  test('family that was not on the list is told as soon as it is', () async {
    final prefs = await SharedPreferences.getInstance();
    final home = prefs.getString('pref_household_profile')!;
    await prefs.remove('pref_household_profile');
    final s = session();
    await s.start(here);
    expect([for (final (p, _) in sent) p], ['999']);
    expect(s.watching, isTrue);

    await prefs.setString('pref_household_profile', home);
    now = now.add(const Duration(minutes: 2));
    await s.check();
    expect(to('01711111111').first, contains('23.81,90.41'));
    expect(s.record!.told, contains('01822222222'));
    expect(to('999'), hasLength(1));
  });

  test('"stop" sends nothing', () async {
    unreachable = {'01822222222'};
    final s = session();
    await s.start(here);
    sent.clear();
    unreachable = {};
    expect(await s.finish(safe: false), isNull);
    await pendingSmsService.drain();
    expect(sent, isEmpty);
    now = now.add(const Duration(minutes: 10));
    await s.check();
    expect(sent, isEmpty);
  });

  test('999 saved as a contact is not family', () async {
    expect(await EmergencyActions.familyPhones(),
        ['01711111111', '01822222222']);
  });

  test('messages stay within two SMS and carry the time', () {
    final at = DateTime(2026, 5, 3, 14, 5);
    for (final body in [
      sosUpdateSmsBody('আব্দুর রহিম', 23.810331234567, 90.412518765432,
          at: at),
      sosOverSmsBody('আব্দুর রহিম', at: at),
      askOkSmsBody('আব্দুর রহিম', at: at),
      sosSmsBody(
          name: 'আব্দুর রহিম',
          phone: '',
          lat: 23.810331234567,
          lon: 90.412518765432,
          at: at),
    ]) {
      expect(smsParts(body), lessThanOrEqualTo(2), reason: body);
      expect(body, contains('সময়: ১৪:০৫, ৩/৫'));
    }
  });

  /// What an app that was killed right after "send" leaves behind.
  Future<SosSession> killedAtOnce(DateTime at) async {
    final r = SosRecord(
      id: 'sos-1',
      at: at,
      name: 'রহিম',
      family: [(name: 'মা', phone: '01711111111')],
      where: _dhaka,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SosSession.prefKey, r.encode());
    final s = session();
    expect(await s.restore(), isTrue);
    return s;
  }

  test('killed before anything was queued: says so, and sends on "resume"',
      () async {
    final s = await killedAtOnce(now);
    expect(s.lateWaiting, isFalse);
    expect(sent, isEmpty);
    s.resume();
    await pumpEventQueue();
    expect(to('999').single, contains('জরুরি সাহায্য দরকার'));
    expect(to('01711111111').first, contains('জরুরি সাহায্য দরকার'));
    expect(s.record!.told, containsAll(['999', '01711111111']));
  });

  test('is still offered after the clock was set right', () async {
    expect((await killedAtOnce(DateTime(2010))).interrupted, isTrue);
  });

  test('"I am safe now" also calls off an earlier "in danger"', () async {
    final s = session();
    await s.start(here);
    await s.finish(safe: true);
    await pumpEventQueue();
    expect(safetyStatusService.myReport!.isSafe, isTrue);
  });
}
