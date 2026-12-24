import 'package:flutter_test/flutter_test.dart';
import 'package:shongjog/rag/answer_text.dart';

void main() {
  test('completeSentences never shows half a sentence', () {
    expect(completeSentences('ঢেকে রাখুন। বরফ দে'), 'ঢেকে রাখুন।');
    expect(completeSentences('Cover it. Do not use ic'), 'Cover it.');
    expect(completeSentences('বরফ দে'), '');
    // Could still become "1.5 litres".
    expect(completeSentences('Boil it. Take 1.'), 'Boil it.');
    // A list number is not a sentence.
    expect(completeSentences('ধুয়ে নিন।\n২. ঢেকে'), 'ধুয়ে নিন।');
    expect(completeSentences('- Wash\n- Cov'), '- Wash');
  });

  test('withoutCutOff only touches text that may have hit the limit', () {
    final long = 'পরিষ্কার কাপড় দিয়ে চেপে ধরুন। ' * 4;
    expect(withoutCutOff('হ্যালো'), 'হ্যালো');
    expect(withoutCutOff(long), long);
    expect(withoutCutOff('$longকখনো বরফ দে'), long.trimRight());
  });
}
