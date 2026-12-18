import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shongjog/features/readiness/readiness_models.dart';
import 'package:shongjog/features/readiness/readiness_store.dart';

const _items = [
  ReadinessItem(id: 'water', title: 'water', why: 'why water'),
  ReadinessItem(id: 'dry_food', title: 'food', why: 'why food'),
  ReadinessItem(id: 'torch', title: 'torch', why: 'why torch'),
  ReadinessItem(id: 'radio', title: 'radio', why: 'why radio'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ReadinessState — encode/decode', () {
    test('round-trip preserves checked ids and the tip timestamp', () {
      final original = ReadinessState(
        checked: {'water', 'torch'},
        lastTipAt: DateTime.utc(2026, 12, 1, 9, 30),
      );
      final restored = ReadinessState.decode(ReadinessState.encode(original));
      expect(restored.checked, {'water', 'torch'});
      expect(restored.lastTipAt, DateTime.utc(2026, 12, 1, 9, 30));
    });

    test('empty state round-trips to empty', () {
      final restored = ReadinessState.decode(ReadinessState.encode(
        ReadinessState.empty,
      ));
      expect(restored.checked, isEmpty);
      expect(restored.lastTipAt, isNull);
    });
  });

  group('ReadinessState — tolerant decode', () {
    test('null / empty / corrupt input degrade to empty, never throw', () {
      for (final raw in <String?>[null, '', 'not json', '[1,2,3]', '{"x":1}']) {
        final s = ReadinessState.decode(raw);
        expect(s.checked, isEmpty, reason: 'raw: $raw');
        expect(s.lastTipAt, isNull, reason: 'raw: $raw');
      }
    });

    test('wrong-typed fields are dropped, valid siblings survive', () {
      final s = ReadinessState.decode(
        '{"checked":[1,"water",null,{"a":1}],"lastTipAt":42}',
      );
      expect(s.checked, {'water'});
      expect(s.lastTipAt, isNull);
    });

    test('an unparseable timestamp is dropped, checks survive', () {
      final s = ReadinessState.decode(
        '{"checked":["water"],"lastTipAt":"yesterday"}',
      );
      expect(s.checked, {'water'});
      expect(s.lastTipAt, isNull);
    });
  });

  group('ReadinessState — progress math', () {
    test('0 of N', () {
      const s = ReadinessState.empty;
      expect(s.doneCount(_items), 0);
      expect(s.progress(_items), 0);
    });

    test('checked/total, and 1.0 when everything is done', () {
      final s = ReadinessState(checked: {'water', 'torch'});
      expect(s.doneCount(_items), 2);
      expect(s.progress(_items), 0.5);

      final all = ReadinessState(checked: _items.map((i) => i.id).toSet());
      expect(all.progress(_items), 1.0);
    });

    test('a stale id from a removed item cannot inflate the ring', () {
      final s = ReadinessState(checked: {'water', 'item_removed_long_ago'});
      expect(s.doneCount(_items), 1);
      expect(s.progress(_items), 0.25);
    });

    test('an empty checklist is 0, not NaN', () {
      const s = ReadinessState(checked: {'water'});
      expect(s.doneCount(const []), 0);
      expect(s.progress(const []), 0);
    });
  });

  group('ReadinessState — toggle', () {
    test('toggles on and off without mutating the original', () {
      const base = ReadinessState.empty;
      final on = base.toggle('water');
      expect(on.isChecked('water'), isTrue);
      expect(base.checked, isEmpty, reason: 'original must stay untouched');

      final off = on.toggle('water');
      expect(off.isChecked('water'), isFalse);
      expect(on.isChecked('water'), isTrue, reason: 'original must stay untouched');
    });

    test('keeps the tip timestamp', () {
      final at = DateTime.utc(2026, 12, 1);
      final s = ReadinessState(lastTipAt: at).toggle('water');
      expect(s.lastTipAt, at);
    });
  });

  group('ReadinessState — weekly tip gate', () {
    final now = DateTime.utc(2026, 12, 22, 12);

    test('never spoken → due', () {
      expect(ReadinessState.empty.isTipDue(now), isTrue);
    });

    test('spoken 6 days ago → not due', () {
      final s = ReadinessState(lastTipAt: now.subtract(const Duration(days: 6)));
      expect(s.isTipDue(now), isFalse);
    });

    test('spoken exactly 7 days ago → due', () {
      final s = ReadinessState(lastTipAt: now.subtract(const Duration(days: 7)));
      expect(s.isTipDue(now), isTrue);
    });

    test('spoken 8 days ago → due', () {
      final s = ReadinessState(lastTipAt: now.subtract(const Duration(days: 8)));
      expect(s.isTipDue(now), isTrue);
    });

    test('a future timestamp (clock moved back) is due, not permanently silent', () {
      final s = ReadinessState(lastTipAt: now.add(const Duration(days: 30)));
      expect(s.isTipDue(now), isTrue);
    });

    test('the tip rotates deterministically by week and never leaves the list', () {
      const s = ReadinessState.empty;
      final a = s.tipItem(_items, now);
      expect(a, isNotNull);
      expect(s.tipItem(_items, now), same(a), reason: 'same week → same item');
      expect(_items, contains(a));

      // A week later it must move on, and stay in range.
      final b = s.tipItem(_items, now.add(const Duration(days: 7)));
      expect(b, isNotNull);
      expect(_items, contains(b));
      expect(b, isNot(same(a)));
    });

    test('no items → no tip', () {
      expect(ReadinessState.empty.tipItem(const [], DateTime.utc(2026)),
          isNull);
    });
  });

  group('ReadinessStore', () {
    test('save → load round-trips through SharedPreferences', () async {
      final state = ReadinessState(
        checked: {'water', 'radio'},
        lastTipAt: DateTime.utc(2026, 12, 20, 8),
      );
      await ReadinessStore.save(state);
      final loaded = await ReadinessStore.load();
      expect(loaded.checked, {'water', 'radio'});
      expect(loaded.lastTipAt, DateTime.utc(2026, 12, 20, 8));
    });

    test('load with nothing stored returns empty', () async {
      final loaded = await ReadinessStore.load();
      expect(loaded.checked, isEmpty);
      expect(loaded.lastTipAt, isNull);
    });

    test('load of a corrupt blob returns empty and does not throw', () async {
      SharedPreferences.setMockInitialValues(
        {'pref_readiness_state': '{oops'},
      );
      final loaded = await ReadinessStore.load();
      expect(loaded.checked, isEmpty);
      expect(loaded.lastTipAt, isNull);
    });

    test('toggle persists and is idempotent per id', () async {
      await ReadinessStore.toggle('water');
      expect((await ReadinessStore.load()).checked, {'water'});

      await ReadinessStore.toggle('torch');
      expect((await ReadinessStore.load()).checked, {'water', 'torch'});

      await ReadinessStore.toggle('water');
      expect((await ReadinessStore.load()).checked, {'torch'});
    });

    test('markTipSpoken moves only the timestamp, keeping the checks', () async {
      await ReadinessStore.save(ReadinessState(checked: {'water'}));
      await ReadinessStore.markTipSpoken(DateTime.utc(2026, 12, 22, 10));

      final loaded = await ReadinessStore.load();
      expect(loaded.checked, {'water'});
      expect(loaded.lastTipAt, DateTime.utc(2026, 12, 22, 10));
    });
  });

  group('readiness.json content', () {
    test('ships 12 items per locale, with matching stable ids', () async {
      final bn = await loadReadinessContent('bn');
      final en = await loadReadinessContent('en');

      expect(bn.items.length, 12);
      expect(en.items.length, 12);
      expect(bn.items.map((i) => i.id).toList(),
          en.items.map((i) => i.id).toList());
      expect(bn.items.map((i) => i.id).toSet().length, 12,
          reason: 'ids must be unique');
    });

    test('every item and label has text in both locales', () async {
      for (final locale in ['bn', 'en']) {
        final c = await loadReadinessContent(locale);
        expect(c.title, isNotEmpty, reason: '$locale title');
        expect(c.seasonActive, isNotEmpty, reason: '$locale seasonActive');
        expect(c.seasonAhead, isNotEmpty, reason: '$locale seasonAhead');
        for (final item in c.items) {
          expect(item.title, isNotEmpty, reason: '$locale ${item.id} title');
          expect(item.why, isNotEmpty, reason: '$locale ${item.id} why');
        }
      }
    });

    test('an unknown locale falls back to Bangla, never throws', () async {
      final fallback = await loadReadinessContent('fr');
      expect(fallback.items.length, 12);
      expect(fallback.title, (await loadReadinessContent('bn')).title);
    });
  });
}
