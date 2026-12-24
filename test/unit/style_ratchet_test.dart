import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Hand-set sizes and colours are how the app drifted into looking like
/// several apps. The theme and `lib/app/ui.dart` have a value for each of
/// these, so the counts below may only go down. When yours is lower, lower
/// the number too.
void main() {
  const limits = <String, int>{
    r'Color\(0x': 18,
    r'fontSize:\s*\d': 160,
    r'BoxDecoration\(': 87,
  };

  test('hand-set styling only ever goes down', () {
    final source = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.contains('l10n') &&
            !f.path.endsWith('app/theme.dart'))
          f.readAsStringSync(),
    ].join('\n');
    final counts = {
      for (final pattern in limits.keys)
        pattern: RegExp(pattern).allMatches(source).length,
    };
    expect(counts, limits,
        reason: 'Higher: use the text theme, a tone or a card from '
            'lib/app/ui.dart instead. Lower: well done, lower the limit.');
  });
}
