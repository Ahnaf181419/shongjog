import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/rag/search_words.dart';

import '../../eval/run_eval.dart';

/// The real search over the real passages, cards and word lists.
void main() {
  final search = realSearch();
  String first(String q) => search.topK(q).firstOrNull?.chunk.id ?? 'nothing';

  test('held-out questions stay at the level reached', () {
    final r = evaluate(search, 'eval/test_set.json');
    // Never tune the search on these questions; see eval/run_eval.dart. The
    // goal was 32 and 38; this is what the search reached, not what is enough.
    // Two questions carry a topic label that no passage has.
    expect([r.asked, r.offTopic], [40, 10]);
    expect(r.first, greaterThanOrEqualTo(22));
    expect(r.topThree, greaterThanOrEqualTo(30));
    expect(r.refused, greaterThanOrEqualTo(10));
  });

  test('development questions stay at the level reached', () {
    final r = evaluate(search, 'eval/dev_set.json');
    expect(r.first / r.asked, greaterThan(0.93));
    expect(r.topThree / r.asked, greaterThan(0.96));
    expect(r.refused, r.offTopic);
  });

  test('the same question in Bangla, English and Banglish', () {
    expect(first('সাপে কামড়েছে'), startsWith('snakebite'));
    expect(first('snake bite'), startsWith('snakebite'));
    expect(first('shape kamor dise'), startsWith('snakebite'));
  });

  test('both ways to type a dotted letter find the same text', () {
    const joined = 'সাপে কাম\u09DC\u09C7\u099B\u09C7';
    const split = 'সাপে কাম\u09A1\u09BC\u09C7\u099B\u09C7';
    expect(joined, isNot(split));
    expect(nfcBangla(joined), split);
    expect(first(joined), first(split));
  });

  test('nothing is better than the least bad match', () {
    for (final q in [
      '',
      '???',
      'cricket score',
      'kidney stone',
      'দাঁতে ব্যথা',
    ]) {
      expect(first(q), 'nothing', reason: q);
    }
  });

  test('cards are found, cited as cards, and never with a source', () {
    final card = search.topK('ভূমিকম্প').first.chunk;
    expect(card.isCard, isTrue);
    expect(card.source, isEmpty);
    for (final c in search.chunks.where((c) => c.isCard)) {
      expect(c.citation, 'First-aid card, no source');
    }
  });

  test('an unknown symptom is not small talk', () {
    for (final q in [
      'মাথা ঘোরে',
      'cannot pee',
      'xyzzy hurts',
      'তার কেমন যেন লাগছে',
    ]) {
      expect(search.isSmallTalk(q), isFalse, reason: q);
    }
    expect(search.isSmallTalk('cricket score'), isTrue);
    expect(search.isSmallTalk('hello, he is not breathing'), isFalse);
  });
}
