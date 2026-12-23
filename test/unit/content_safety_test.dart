import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the first-aid text people act on in an emergency: the chat
/// corpus, the quick cards, the home tips and the triage strings.
///
/// Part 1 bans phrases that shipped once and could hurt someone. Part 2
/// asserts the facts that replaced them. Changing a fact here needs a
/// clinician: see docs/guides/medical-review-checklist.md.
void main() {
  final corpus = (jsonDecode(File('assets/data/corpus.json').readAsStringSync())
          as List)
      .cast<Map<String, dynamic>>();
  final cards = jsonDecode(File('assets/data/cards.json').readAsStringSync())
      as Map<String, dynamic>;
  Map<String, dynamic> arb(String l) =>
      jsonDecode(File('lib/l10n/app_$l.arb').readAsStringSync())
          as Map<String, dynamic>;
  final arbs = {'bn': arb('bn'), 'en': arb('en')};

  String chunk(String id, String locale) => corpus
      .firstWhere((c) => c['id'] == id)[locale == 'bn' ? 'text' : 'text_en']
      as String;
  List<String> steps(String id, String locale) =>
      ((cards[locale]['cards'] as List).firstWhere((c) => c['id'] == id)['steps']
              as List)
          .cast<String>();
  String card(String id, String locale) => steps(id, locale).join('\n');
  String str(String key, String locale) => arbs[locale]![key] as String;

  /// Every piece of guidance in one locale, keyed by where it lives.
  Map<String, String> all(String locale) => {
        for (final c in corpus)
          'corpus ${c['id']}': chunk(c['id'] as String, locale),
        for (final c in cards[locale]['cards'] as List)
          'card ${c['id']}': card(c['id'] as String, locale),
        for (final e in arbs[locale]!.entries)
          if (!e.key.startsWith('@') &&
              (e.key.startsWith('homeTip') || e.key.startsWith('triage')))
            'arb ${e.key}': e.value as String,
      };

  void has(String text, List<String> facts) {
    for (final f in facts) {
      expect(text, contains(f));
    }
  }

  void inOrder(String text, String first, String second) {
    has(text, [first, second]);
    expect(text.indexOf(first), lessThan(text.indexOf(second)),
        reason: '"$first" must come before "$second" in: $text');
  }

  group('known-bad guidance never comes back', () {
    final banned = <String, List<Pattern>>{
      'bn': [
        'গ্যাস নিরাপদ',
        'তলানি',
        'ইড কিট',
        'জরুরি বাগান',
        'হিথলিক',
        'নিষ্কাশন',
        'ট্রায়াজ উইজার্ড',
        'অতি সামান্য পরিমাণ ব্লিচ',
        'একটু বেশি দিন',
        'গায়ের ওপর চাপ',
        '৩০ সেকেন্ড CPR',
        'আটকে থাকা জিনিস সরিয়ে',
        'কুসুম-গরম',
        '১০-২০ মিনিট',
        'আলতো চাপ',
        'পিঠে ৫ বার চাপ',
        'পিঠে ৫ বার জোরে চাপ',
        'ওষুধ পানির বোতলে ভরে',
        'পর্যাপ্ত না হলে ORS',
        'দাঁড়ি-ঝাড়া',
        RegExp(r'(^|[^০-৯])১ চা[- ]চামচ চিনি'),
        RegExp('নিচু জায়গায়[^।]*শুয়ে পড়ুন'),
        RegExp('১১০(-১২০)? ?বার'),
      ],
      'en': [
        RegExp('gas lights? (are|is) safe', caseSensitive: false),
        RegExp('gas is safe', caseSensitive: false),
        RegExp('tiny amount of bleach', caseSensitive: false),
        RegExp('add a little more', caseSensitive: false),
        RegExp('press on the (back|chest)', caseSensitive: false),
        RegExp('CPR for 30 seconds', caseSensitive: false),
        RegExp('remove jewelry or clothing stuck', caseSensitive: false),
        RegExp('lukewarm', caseSensitive: false),
        RegExp(r'10\s*[-–]\s*20 minutes'),
        RegExp('press gently', caseSensitive: false),
        RegExp('medicines in water bottles', caseSensitive: false),
        RegExp('insufficient, give ORS', caseSensitive: false),
        RegExp(r'(^|\D)1 teaspoon (of )?sugar', caseSensitive: false),
        RegExp('lie flat on low ground', caseSensitive: false),
        RegExp(r'\b110(-120)? (per|times)', caseSensitive: false),
        RegExp('at 110/min', caseSensitive: false),
      ],
    };
    for (final locale in banned.keys) {
      test(locale, () {
        final texts = all(locale);
        expect(texts.length, greaterThan(100));
        for (final t in texts.entries) {
          for (final bad in banned[locale]!) {
            expect(t.value.contains(bad), isFalse,
                reason: '${t.key} ($locale) matches banned "$bad"');
          }
        }
      });
    }
  });

  group('key facts', () {
    test('ORS is 6 level teaspoons sugar + half salt per litre, everywhere',
        () {
      for (final t in [
        chunk('ors_recipe_basic', 'bn'),
        card('ors', 'bn'),
        str('homeTip6', 'bn'),
      ]) {
        has(t, ['১ লিটার', '৬ চা-চামচ চিনি', 'আধা চা-চামচ লবণ', 'সমান করে']);
      }
      for (final t in [
        chunk('ors_recipe_basic', 'en'),
        card('ors', 'en'),
        str('homeTip6', 'en'),
      ]) {
        has(t, ['6 level teaspoons of sugar', 'half a level teaspoon of salt']);
        expect(t, matches(RegExp('1 lit(er|re)')));
      }
    });

    test('bleach has a dose, a wait and a boil fallback', () {
      has(chunk('water_chemical', 'bn'),
          ['৫-৬%', '১ লিটার', '২ ফোঁটা', '৪ ফোঁটা', '৩০ মিনিট', 'ফুটিয়ে নিন']);
      has(chunk('water_chemical', 'en'),
          ['5-6%', '1 litre', '2 drops', '4 drops', '30 minutes', 'boil']);
    });

    test('cholera goes to hospital first, ORS on the way, no 24 h wait', () {
      final bn = chunk('diarrhea_cholera', 'bn');
      final en = chunk('diarrhea_cholera', 'en');
      inOrder(bn, 'এখনই হাসপাতালে', 'পথে বারবার ORS');
      inOrder(en, 'go to hospital immediately', 'on the way');
      expect(bn, isNot(contains('২৪ ঘণ্টা')));
      expect(en, isNot(contains('24 hours')));
    });

    test('snakebite: still, loose splint, no tight tie, no cutting', () {
      has(chunk('snakebite_first_aid', 'bn'),
          ['নড়াবেন না', 'ঢিলা করে', 'শক্ত করে বাঁধবেন না', 'কাটবেন না']);
      has(chunk('snakebite_first_aid', 'en'),
          ['still', 'loosely', 'No tight tie', 'no cutting']);
      has(card('snakebite', 'bn'), ['কাটবেন না', 'শক্ত করে বাঁধবেন না']);
      has(card('snakebite', 'en'), ['Do not cut', 'tie it tightly']);
    });

    test('burns: 20 min cool running water, never pull off what is stuck', () {
      for (final t in [chunk('bleeding_burn', 'bn'), card('burn', 'bn')]) {
        has(t, ['চলমান ঠাণ্ডা পানি', '২০ মিনিট', 'টেনে তুলবেন না']);
      }
      for (final t in [chunk('bleeding_burn', 'en'), card('burn', 'en')]) {
        has(t, ['cool running water', '20 minutes', 'Never pull off']);
      }
      has(card('fire_incident', 'bn'), ['২০ মিনিট']);
      has(card('fire_incident', 'en'), ['20 minutes']);
      has(str('triageStepBurn', 'bn'), ['ঠাণ্ডা পানি', '২০ মিনিট']);
      has(str('triageStepBurn', 'en'), ['cool running water', '20 minutes']);
    });

    test('cyclone: torch, no candles, gas off, never low ground', () {
      has(chunk('cyclone_during', 'bn'),
          ['টর্চ', 'মোমবাতি বা আগুন জ্বালাবেন না', 'সিলিন্ডার বন্ধ']);
      has(chunk('cyclone_during', 'en'),
          ['torch', 'Do not light candles', 'cylinder off']);
      has(str('homeTip12', 'bn'), ['আশ্রয়কেন্দ্রে', 'নিচু জায়গায় থাকবেন না']);
      has(str('homeTip12', 'en'), ['shelter', 'Do not stay on low ground']);
    });

    test('drowning: 5 breaths, then 30:2, never drain, never stop early', () {
      for (final t in [
        chunk('drowning_rescue', 'bn'),
        chunk('drowning_child', 'bn'),
        card('drowning', 'bn'),
      ]) {
        inOrder(t, '৫ বার ফুঁ', '৩০ বার');
        has(t, ['২ বার ফুঁ', 'সাহায্য আসা পর্যন্ত']);
        expect(t, matches(RegExp('পানি বের (করবেন না|করার চেষ্টা করবেন না)')));
      }
      for (final t in [
        chunk('drowning_rescue', 'en'),
        chunk('drowning_child', 'en'),
        card('drowning', 'en'),
      ]) {
        inOrder(t, '5 rescue breaths', '30');
        has(t, ['2 breaths', 'help arrives', 'drain water']);
      }
      has(str('triageStepDrowning', 'bn'), ['৫ বার ফুঁ']);
      has(str('triageStepDrowning', 'en'), ['5 rescue breaths']);
    });

    test('child CPR: firm, one third deep, two fingers only under 1 year', () {
      for (final t in [chunk('drowning_child', 'bn'), card('cpr', 'bn')]) {
        has(t, ['জোরে চাপ', 'তিন ভাগের এক ভাগ', '১ বছরের কম হলে দুই আঙুল', 'এক হাত']);
      }
      for (final t in [chunk('drowning_child', 'en'), card('cpr', 'en')]) {
        has(t, ['one third', 'wo fingers', 'one hand']);
        expect(t, matches(RegExp('under 1 year')));
      }
    });

    test('adult CPR: 100-120 a minute, 5-6 cm, 30:2', () {
      for (final t in [chunk('cpr_adult', 'bn'), card('cpr', 'bn')]) {
        expect(t, matches(RegExp('১০০[-–]১২০ বার')));
        expect(t, matches(RegExp('৫[-–]৬ সেমি')));
        has(t, ['৩০']);
      }
      for (final t in [chunk('cpr_adult', 'en'), card('cpr', 'en')]) {
        expect(t, matches(RegExp('100[-–]120 per minute')));
        expect(t, matches(RegExp('5[-–]6 cm')));
        has(t, ['30']);
      }
      expect(str('triageStepCpr', 'bn'), contains('১০০–১২০ বার'));
      expect(str('triageStepCpr', 'en'), contains('100–120 per minute'));
    });

    test('choking: back blows first, CPR if out, chest thrusts under 1', () {
      for (final t in [chunk('choking_adult', 'bn'), card('choking', 'bn')]) {
        inOrder(t, 'দুই কাঁধের মাঝে', 'নাভির একটু উপরে');
        has(t, ['৫ বার জোরে আঘাত', 'CPR শুরু করুন', '১ বছরের কম শিশু']);
        expect(t, matches(RegExp('পেটে (কখনো )?ধাক্কা দেবেন না')));
        has(t, ['বুকের মাঝখানে দুই আঙুলে ৫ বার চাপ']);
      }
      for (final t in [chunk('choking_adult', 'en'), card('choking', 'en')]) {
        inOrder(t, '5 firm back blows', '5 sharp abdominal thrusts');
        has(t, ['start CPR at once', 'under 1 year', '5 chest thrusts']);
      }
      inOrder(str('triageStepChoking', 'bn'), 'আঘাত', 'পেটে');
      inOrder(str('triageStepChoking', 'en'), 'back blows', 'abdominal');
    });

    test('fever: paracetamol only while dengue is possible', () {
      for (final t in [
        chunk('fever_management', 'bn'),
        card('fever', 'bn'),
        str('homeTip17', 'bn'),
      ]) {
        has(t, ['শুধু প্যারাসিটামল', 'ডেঙ্গু', 'আইবুপ্রোফেন', 'অ্যাসপিরিন']);
      }
      for (final t in [
        chunk('fever_management', 'en'),
        card('fever', 'en'),
        str('homeTip17', 'en'),
      ]) {
        has(t, ['only paracetamol', 'dengue', 'do not', 'ibuprofen', 'aspirin']);
      }
    });

    test('drinks are only for people who are fully conscious', () {
      for (final id in ['heat_exhaustion', 'cold_hypothermia']) {
        has(chunk(id, 'bn'), ['পুরো সজাগ থাকলে']);
        has(chunk(id, 'en'), ['fully conscious']);
      }
      for (final id in [
        'ors_infant', 'ors_warning_signs', 'diarrhea_cholera',
        'heat_exhaustion', 'fever_management', 'food_poisoning',
      ]) {
        has(chunk(id, 'bn'), ['মুখে কিছু দেবেন না']);
        has(chunk(id, 'en'), ['nothing by mouth']);
      }
      for (final id in ['fever', 'diarrhea', 'heatwave']) {
        has(card(id, 'bn'), ['মুখে কিছু দেবেন না']);
        has(card(id, 'en'), ['nothing by mouth']);
      }
    });

    test('ORS is not baby food; medicines stay dry and labelled', () {
      has(chunk('infant_feeding', 'bn'), ['ORS খাবার নয়', 'ঘন ঘন খাওয়ান']);
      has(chunk('infant_feeding', 'en'), ['ORS is not food', 'feed more often']);
      has(chunk('elderly_medication', 'bn'),
          ['শুকনো', 'মুখবন্ধ', 'নাম লিখুন', 'কখনো পানির বোতলে রাখবেন না']);
      has(chunk('elderly_medication', 'en'),
          ['dry', 'labelled, sealed', 'Never keep them in water bottles']);
    });
  });

  test('tools/corpus.json is an exact mirror, so a KB rebuild keeps the fixes',
      () {
    // tools/build_kb.py copies tools/corpus.json over the app's corpus.
    expect(File('tools/corpus.json').readAsStringSync(),
        File('assets/data/corpus.json').readAsStringSync());
  });

  test('cards carry the same number of steps in both locales', () {
    final bn = cards['bn']['cards'] as List;
    for (final c in bn) {
      final id = c['id'] as String;
      expect(steps(id, 'en'), hasLength(steps(id, 'bn').length), reason: id);
    }
  });
}
