import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/emergency/emergency_actions.dart';
import 'package:shongjog/features/household/ask_ok.dart';
import 'package:shongjog/features/household/household_check_in.dart';
import 'package:shongjog/features/household/household_models.dart';
import 'package:shongjog/features/safe_beacon/safety_status_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 5, 3, 15, 10);
  const mother = (name: 'মা', phone: '01711111111');
  const brother = (name: 'ভাই', phone: '01822222222');

  DateTime later(int minutes) => now.add(Duration(minutes: minutes));

  SafetyReport report(String status,
          {String id = 'r',
          String name = '',
          String phone = '',
          int at = 1,
          bool viaMesh = true,
          String? key}) =>
      SafetyReport(
        id: id,
        userId: 'u',
        userName: name,
        userPhone: phone,
        status: status,
        lat: 23.8,
        lon: 90.4,
        timestamp: later(at),
        viaMesh: viaMesh,
        signedBy: key,
      );
  const safe = SafetyReport.safeStatus, danger = SafetyReport.dangerStatus;

  test('one number written three ways is one number', () {
    expect({
      phoneKey('01711111111'),
      phoneKey('+880 1711-111111'),
      phoneKey('০১৭১১১১১১১১'),
    }, hasLength(1));
    expect(cleanPhone('০১৭১১-১১১ ১১১'), '01711111111');
  });

  test('nobody is asked twice within five minutes', () {
    final asks = withAsked([], [mother], 'a', now);
    expect(canAsk(asks, '+8801711111111', later(4)), isFalse);
    expect(canAsk(asks, brother.phone, later(4)), isTrue);
    expect(canAsk(asks, mother.phone, later(5)), isTrue);
  });

  test('asking again clears "fine" but never hides "needs help"', () {
    final asks = withAsked([], const <Person>[mother, brother], 'a', now);
    asks[0].set(AskAnswer.fine, later(1));
    asks[1].set(AskAnswer.help, later(1));
    final again = withAsked(asks, const <Person>[mother, brother], 'b', later(9));
    expect(again, hasLength(2));
    expect(again[0].answer, isNull);
    expect(again[1].needsHelp, isTrue);
    expect(again[1].answeredAt, later(1));
  });

  test('survives a restart, and is gone after two days', () async {
    SharedPreferences.setMockInitialValues({});
    final asks = withAsked([], [mother], 'a', now);
    fillFromReports(asks, [report(danger, phone: mother.phone)]);
    await AskStore.save(asks);
    final back = (await AskStore.load(now: later(60))).single;
    expect(back.toJson(), asks.single.toJson());
    expect(await AskStore.load(now: later(49 * 60)), isEmpty);
  });

  test('a status from the app fills in the answer, by number or by name', () {
    final asks = withAsked([], const <Person>[mother, brother], 'a', now);
    expect(
        fillFromReports(asks, [
          report(danger, phone: '+8801711111111'),
          report(safe, id: 'r2', name: 'ভাই', key: 'B'),
        ], keys: {
          phoneKey(brother.phone): 'B',
        }),
        isTrue);
    expect(asks[0].needsHelp, isTrue);
    expect(asks[0].lat, 23.8);
    expect(asks[1].answer, AskAnswer.fine);
    expect(asks[1].fromApp, isTrue);
  });

  test('a status from before the question is not an answer', () {
    final asks = withAsked([], [mother], 'a', now);
    expect(fillFromReports(asks, [report(safe, phone: mother.phone, at: -1)]),
        isFalse);
  });

  test('an unproven "safe" cannot call off "needs help"', () {
    final asks = withAsked([], [mother], 'a', now);
    asks.single.set(AskAnswer.help, later(1));
    fillFromReports(asks, [report(safe, phone: mother.phone, at: 5)]);
    expect(asks.single.needsHelp, isTrue);
    fillFromReports(asks,
        [report(safe, id: 'v', phone: mother.phone, at: 6, viaMesh: false)]);
    expect(asks.single.needsHelp, isTrue);
  });

  test('an unproven "safe" is a note, and the person still has not answered',
      () {
    final asks = withAsked([], [mother], 'a', now);
    expect(fillFromReports(asks, [report(safe, phone: mother.phone, at: 5)]),
        isTrue);
    expect(asks.single.answer, isNull);
    expect(asks.single.claimedAt, later(5));
  });

  test('danger from just before the question counts, unless they were fine '
      'since', () {
    final asks = withAsked([], [mother, brother], 'a', now);
    asks[1].set(AskAnswer.fine, later(-3));
    final again = withAsked(asks, [mother, brother], 'b', later(6));
    final held = [
      report(danger, phone: mother.phone, at: -5),
      report(danger, id: 'b', phone: brother.phone, at: -5),
    ];
    fillFromReports(again, held);
    expect(again[0].needsHelp, isTrue);
    expect(again[1].answer, isNull);
    // Dismissed by hand: asking once more does not bring it back.
    again[0].set(AskAnswer.fine, later(7));
    final third = withAsked(again, [mother], 'c', later(13));
    expect(fillFromReports(third, held), isFalse);
  });

  test('their own newer "safe" ends an older danger, without answering a '
      'newer question', () {
    final asks = withAsked([], [mother], 'a', now);
    fillFromReports(asks, [
      report(safe, id: 's', phone: mother.phone, at: -2, key: 'M'),
      report(danger, id: 'd', phone: mother.phone, at: -9),
    ], keys: {phoneKey(mother.phone): 'M'});
    expect(asks.single.answer, isNull);
    expect(asks.single.fineAt, later(-2));
  });

  test('a forged copy does not use up the id of a real danger', () {
    final keys = {phoneKey(mother.phone): 'M'};
    final asks = withAsked([], [mother], 'a', now);
    fillFromReports(asks, [report(safe, phone: mother.phone, at: 5)],
        keys: keys);
    fillFromReports(asks, [report(danger, phone: mother.phone, at: 5, key: 'M')],
        keys: keys);
    expect(asks.single.needsHelp, isTrue);
    expect(asks.single.proven, isTrue);
    // Nor does a forged danger replace what their phone said.
    fillFromReports(asks, [report(danger, id: 'x', phone: mother.phone, at: 6)],
        keys: keys);
    expect(asks.single.proven, isTrue);
  });

  test('a paired person without a number gets the red card too', () {
    const home = [
      HouseholdMember(name: 'মা', relation: '', publicKey: 'M'),
      HouseholdMember(name: 'ভাই', relation: ''),
    ];
    final reports = [
      report(danger, name: 'Amma', key: 'M'),
      report(danger, id: 'b', name: 'ভাই'),
    ];
    final asks = withAlarms([], home, reports, later(2));
    expect(fillFromReports(asks, reports), isTrue);
    expect([for (final a in asks) (a.name, a.needsHelp, a.proven)],
        [('মা', true, true), ('ভাই', true, false)]);
    expect(withAlarms(asks, home, reports, later(3)), hasLength(2));
  });

  test('only their own phone can call off "needs help"', () {
    const people = <Person>[mother, brother];
    final keys = {phoneKey(mother.phone): 'M', phoneKey(brother.phone): 'B'};
    final asks = withAsked([], people, 'a', now);
    for (final a in asks) {
      a.set(AskAnswer.help, later(1));
    }
    // The brother's phone, giving the mother's number.
    final trick = report(safe, phone: mother.phone, at: 5, key: 'B');
    fillFromReports(asks, [trick], keys: keys);
    expect(asks[0].needsHelp, isTrue);
    expect(asks[1].answer, AskAnswer.fine);
    fillFromReports(asks,
        [report(safe, id: 'm', phone: mother.phone, at: 6, key: 'M')],
        keys: keys);
    expect(asks[0].answer, AskAnswer.fine);
  });

  test('a family member in danger gets a card without being asked', () {
    final home = [
      HouseholdMember(name: mother.name, relation: '', phone: mother.phone),
      HouseholdMember(name: brother.name, relation: '', phone: brother.phone),
    ];
    final reports = [
      report(danger, phone: mother.phone),
      report(safe, id: 's', phone: brother.phone),
    ];
    final asks = withAlarms([], home, reports, later(2));
    expect(fillFromReports(asks, reports), isTrue);
    expect(asks.single.name, mother.name);
    expect(asks.single.needsHelp, isTrue);
    // Marked fine by hand: the same report raises no second alarm.
    asks.single.set(AskAnswer.fine, later(3));
    final again = withAlarms(asks, home, reports, later(4));
    expect(fillFromReports(again, reports), isFalse);
    expect(withAlarms([], home, reports, later(49 * 60)), isEmpty);
  });

  test('danger that was held up on the way still counts, once', () {
    final asks = withAsked([], [mother], 'a', now);
    asks.single.set(AskAnswer.fine, later(10));
    final held = report(danger, phone: mother.phone, at: 5);
    fillFromReports(asks, [held]);
    expect(asks.single.needsHelp, isTrue);
    // Corrected by hand: the same old report must not undo it.
    asks.single.set(AskAnswer.fine, later(12));
    expect(fillFromReports(asks, [held]), isFalse);
  });

  test('two people with one name: warned about both, cleared for neither', () {
    final asks = withAsked([], const <Person>[
      (name: 'রহিম', phone: '01711111111'),
      (name: 'রহিম', phone: '01822222222'),
    ], 'a', now);
    expect(fillFromReports(asks, [report(safe, name: 'রহিম')]), isFalse);
    fillFromReports(asks, [report(danger, id: 'd', name: 'রহিম')]);
    expect(asks.every((a) => a.needsHelp), isTrue);
  });
}
