import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/features/pairing/identity.dart';
import 'package:shongjog/features/pairing/pair_link.dart';

void main() {
  final key = encodeKey(List.filled(32, 7));
  final link =
      PairLink.own(name: 'রহিমা & খান', phone: '০১৭১২-৩৪৫৬৭৮', key: key)!;

  test('a link round-trips, alone or inside a message', () {
    for (final text in ['$link', 'Open this:\n$link\nThanks']) {
      final back = PairLink.parse(text)!;
      expect(back.name, 'রহিমা & খান');
      expect(back.phone, '01712345678');
      expect(back.key, key);
      expect(back.number, link.number);
    }
    expect(link.number, matches(RegExp(r'^\d{6}$')));
  });

  test('the six digits follow the name, the phone and the key', () {
    final numbers = {
      link.number,
      PairLink.own(name: 'রহিমা', phone: '01712345678', key: key)!.number,
      PairLink.own(name: 'রহিমা & খান', phone: '01712345679', key: key)!.number,
      PairLink.own(
              name: 'রহিমা & খান',
              phone: '01712345678',
              key: encodeKey(List.filled(32, 8)))!
          .number,
    };
    expect(numbers, hasLength(4));
  });

  test('our own profile is made fit to send', () {
    expect(PairLink.own(name: ' \n ', phone: '', key: key), isNull);
    final odd = PairLink.own(
        name: 'A\u202eB${'x' * 100}', phone: 'call me', key: key)!;
    expect(odd.phone, '');
    expect(PairLink.parse('$odd')!.name, startsWith('A B'));
  });

  test('anything else is refused', () {
    final good = '$link';
    expect(PairLink.parse(good), isNotNull);
    String with_(String from, String to) {
      expect(good, contains(from));
      return good.replaceFirst(from, to);
    }

    for (final bad in [
      '',
      'hello',
      'https://pair?v=1',
      with_('shongjog://pair', 'shongjog://other'),
      with_('v=1', 'v=2'),
      with_(key, key.substring(1)),
      with_(key, '${key.substring(0, 42)}!'),
      with_('p=01712345678', 'p=01712345679'),
      with_('p=01712345678', 'p=999'),
      with_('&h=${link.number}', ''),
      with_('n=', 'n=x'),
      '$good&x=1',
      '$good&v=1',
      '$good#x',
      '$good${'a' * 2000}',
      'shongjog://pair?v=1&n=%FF&p=&k=$key&h=000000',
      'shongjog://pair?v=1&n=A%0AB&p=&k=$key&h=000000',
    ]) {
      expect(PairLink.parse(bad), isNull, reason: bad);
    }
  });

  test('phone numbers are compared by their last ten digits', () {
    expect(phoneTail('+880 1712-345678'), phoneTail('০১৭১২৩৪৫৬৭৮'));
    expect(phoneTail(null), '');
  });
}
