import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/core/sms_queue_store.dart';
import 'package:shongjog/features/safe_beacon/sms_queue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('enqueue increases pending', () {
    final q = SmsQueue((b, p) async => true);
    expect(q.pending, 0);
    q.enqueue('hi', '017');
    expect(q.pending, 1);
    q.enqueue('hi2', '018');
    expect(q.pending, 2);
  });

  test('drain happy path sends everything and returns count', () async {
    int calls = 0;
    final q = SmsQueue((b, p) async {
      calls++;
      return true;
    });
    q.enqueue('m1', 'p1');
    q.enqueue('m2', 'p2');
    q.enqueue('m3', 'p3');
    final sent = await q.drain();
    expect(sent, 3);
    expect(calls, 3);
    expect(q.pending, 0);
  });

  test('drain skips failed entries and retries them at the end', () async {
    final q = SmsQueue((b, p) async => b != 'fail');
    q.enqueue('ok1', 'p1');
    q.enqueue('fail', 'p2');
    q.enqueue('ok2', 'p3');
    final sent = await q.drain();
    expect(sent, 2); // ok1 + ok2 succeeded; fail was skipped.
    // 'fail' is re-queued at the head for retry.
    expect(q.pending, 1);
    // Resuming: the failed entry is retried first.
    final sent2 = await q.drain();
    expect(sent2, 0); // still fails
    expect(q.pending, 1); // stays queued
  });

  test('drain empty queue returns 0 without calling sendOne', () async {
    int calls = 0;
    final q = SmsQueue((b, p) async {
      calls++;
      return true;
    });
    final sent = await q.drain();
    expect(sent, 0);
    expect(calls, 0);
  });

  test('overlapping drains never send the same message twice', () async {
    final gate = Completer<bool>();
    var calls = 0;
    final q = SmsQueue((b, p) {
      calls++;
      return gate.future;
    });
    q.enqueue('m', 'p1', reportId: 'r');
    final first = q.drain();
    final second = q.drain();
    gate.complete(true);
    expect(await first + await second, 1);
    expect(calls, 1);
    expect(q.wasSent('r', 'p1'), isTrue);
  });

  test('a message queued before restore does not erase the saved ones',
      () async {
    final store = MemorySmsQueueStore();
    final before = SmsQueue((b, p) async => false, store: store);
    before.enqueue('old', 'p1', reportId: 'a');
    await before.flushed;

    final after = SmsQueue((b, p) async => false, store: store);
    after.enqueue('new', 'p2', reportId: 'b');
    await after.restore();
    await after.flushed;
    expect(after.pending, 2);
    expect(store.entries, hasLength(2));
  });

  test('a message still waiting after a day is dropped, not sent late',
      () async {
    final store = MemorySmsQueueStore()
      ..entries = [
        jsonEncode({
          'body': 'danger',
          'phone': 'p1',
          'queuedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(hours: 25))
              .toIso8601String(),
        }),
      ];
    var calls = 0;
    final q = SmsQueue((b, p) async {
      calls++;
      return true;
    }, store: store);
    expect(await q.restore(), 1);
    await q.drain();
    expect(calls, 0);
  });

  test('forget also drops what the previous launch left behind', () async {
    final store = MemorySmsQueueStore();
    final before = SmsQueue((b, p) async => false, store: store);
    before.enqueue('help', 'p1', reportId: 'sos');
    before.enqueue('help', 'p2', reportId: 'sos');
    before.enqueue('other', 'p1', reportId: 'x');
    await before.flushed;

    final to = <String>[];
    final after = SmsQueue((b, p) async {
      to.add('$b $p');
      return true;
    }, store: store);
    await after.forget('sos', 'p2');
    expect(after.pending, 2);
    await after.forget('sos');
    await after.drain();
    expect(to, ['other p1']);
  });

  /// As the previous run left it, on a phone whose clock said [at].
  SmsQueue leftFrom(DateTime at, List<String> sent) => SmsQueue((b, p) async {
        sent.add(b);
        return true;
      }, store: MemorySmsQueueStore()
        ..entries = [
        jsonEncode({
          'body': 'help', 'phone': '017', 'reportId': 'sos-1',
          'queuedAt': at.toUtc().toIso8601String(), //
        }),
      ]);

  test('a call for help survives the clock being set right', () async {
    // Empty battery: the phone started in 2010 and knew no better.
    final sent = <String>[];
    final q = leftFrom(DateTime(2010, 1, 1, 0, 5), sent);
    expect(await q.waitingFor('sos-1'), {'017'});
    await q.drain();
    expect(sent, ['help']);
    expect(q.expired, 0);
  });

  test('a message that waited more than a day is counted, not sent', () async {
    final sent = <String>[];
    final q = leftFrom(
        DateTime.now().subtract(const Duration(hours: 25)), sent);
    await q.restore();
    await q.drain();
    expect(sent, isEmpty);
    expect(q.expired, 1);
  });

  test('who asks during a running drain hears how it ended', () async {
    final radio = Completer<bool>();
    final q = SmsQueue((b, p) => radio.future);
    q.enqueue('m', '017', reportId: 'r');
    unawaited(q.drain());
    final second = q.drain().then((_) => q.wasSent('r', '017'));
    radio.complete(true);
    expect(await second, isTrue);
  });
}
