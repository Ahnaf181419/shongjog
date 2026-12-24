import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Unreviewed first-aid drafts live in docs/review and must stay out of the
/// app until a clinician signs them. See docs/review/README.md.
void main() {
  Object? read(String path) => jsonDecode(File(path).readAsStringSync());

  // One line of plain words, so spacing cannot hide a copied draft.
  String flat(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  Iterable<String> strings(Object? node) sync* {
    if (node is String) yield flat(node);
    if (node is List) yield* node.expand(strings);
    if (node is Map) yield* node.values.expand(strings);
  }

  bool signed(Map<String, dynamic> d) =>
      d['status'] == 'approved' &&
      '${d['reviewer'] ?? ''}'.trim().isNotEmpty &&
      DateTime.tryParse('${d['review_date']}') != null;

  final drafts = (read('docs/review/drafts.json') as List)
      .cast<Map<String, dynamic>>();
  final live = [
    ...strings(read('assets/data/corpus.json')),
    ...strings(read('assets/data/cards.json')),
  ];

  test('no unsigned draft is in the corpus or the cards', () {
    expect(drafts, isNotEmpty);
    expect(live, isNotEmpty);
    final leaked = [
      for (final d in drafts.where((d) => !signed(d)))
        if (live.any((s) =>
            s == d['id'] ||
            s.contains(flat(d['bn'] as String)) ||
            s.contains(flat(d['en'] as String))))
          d['id'],
    ];
    expect(leaked, isEmpty, reason: 'A clinician must sign these first');
  });

  // Update this only when a named clinician has really signed a draft.
  test('no draft is marked approved today', () {
    expect(
      [for (final d in drafts) if (d['status'] != 'unreviewed') d['id']],
      isEmpty,
    );
  });
}
