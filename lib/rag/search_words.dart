import 'dart:convert';
import 'dart:math';

/// Bangla letters in Unicode NFC. Dart has no normaliser, and these five
/// pairs are the only ones Bangla has: NFC splits the dotted letters and
/// joins the two-part vowel signs, while keyboards produce both forms.
String nfcBangla(String s) => s
    .replaceAll('\u09DC', '\u09A1\u09BC')
    .replaceAll('\u09DD', '\u09A2\u09BC')
    .replaceAll('\u09DF', '\u09AF\u09BC')
    .replaceAll('\u09C7\u09BE', '\u09CB')
    .replaceAll('\u09C7\u09D7', '\u09CC');

/// Letters people mix up when typing in a hurry, folded to one form. Only
/// used for comparing words, never for showing them.
const _folds = {
  '\u09A1\u09BC': '\u09B0', // rra -> ra
  '\u09A2\u09BC': '\u09B0', // rha -> ra
  '\u09BC': '', // any other dot below
  '\u09A3': '\u09A8', // retroflex na -> na
  '\u09B6': '\u09B8', // sha -> sa
  '\u09B7': '\u09B8', // ssa -> sa
  '\u09C0': '\u09BF', // long i sign -> short
  '\u09C2': '\u09C1', // long u sign -> short
  '\u0988': '\u0987', // long i -> short
  '\u098A': '\u0989', // long u -> short
  '\u09CE': '\u09A4', // khanda ta -> ta
  '\u0999': '\u0982', // nga -> anusvara
  '\u0981': '', // chandrabindu
  '\u0983': '', // visarga
  '\u200C': '', // zero-width characters
  '\u200D': '',
  '\u2019': '', // apostrophes
  "'": '',
};

String _fold(String s) {
  var out = nfcBangla(s.toLowerCase());
  _folds.forEach((from, to) => out = out.replaceAll(from, to));
  return String.fromCharCodes([
    for (final c in out.codeUnits)
      c >= 0x09E6 && c <= 0x09EF ? c - 0x09E6 + 0x30 : c, // Bangla digits
  ]);
}

final _notWord = RegExp(r'[^a-z0-9\u0980-\u09FF]+');
final _vowelSigns = RegExp(r'[\u09BE-\u09CD]');
final _endsInVowel = RegExp(r'[\u0985-\u0994\u09BE-\u09CC]$');
final _bangla = RegExp(r'[\u0980-\u09FF]');

const _typoLength = 6;

bool _oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  return endA - start <= 1 && endB - start <= 1;
}

/// Banglish has no fixed spelling: sh/s, bh/v, z/j, ee/i, oo/u and doubled
/// letters are the same sound. Bangla words pass through unchanged.
String _sound(String latin) => latin
    .replaceAll('sh', 's')
    .replaceAll('bh', 'v')
    .replaceAll('ph', 'f')
    .replaceAll('z', 'j')
    .replaceAll('ee', 'i')
    .replaceAll('oo', 'u')
    .replaceAllMapped(RegExp(r'([a-z])\1'), (m) => m[1]!);

/// The word lists behind offline search, from `assets/data/search_words.json`:
/// words to skip, endings to strip, and which words mean the same thing in
/// Bangla, English and Banglish.
class SearchWords {
  SearchWords._(this._endings);

  static final empty = SearchWords._(const []);

  final List<String> _endings; // longest first
  final _skip = <String>{};
  final _exact = <String, String>{}; // words as listed -> meaning
  final _phrases = <String, String>{}; // stemmed words -> meaning
  final _emergencyPhrases = <List<String>>[];
  final _medicalPhrases = <String>{};
  Map<String, List<String>> _implies = const {};
  List<List<String>> _emergency = const [];
  Set<String> _everyday = const {};
  Set<String> _smallTalk = const {};

  /// Meanings too general to prove a match on their own (water, child).
  Set<String> weak = const {};

  /// Where or to whom it happens (flood, child). Counts for less when the
  /// question also says what is wrong.
  Set<String> setting = const {};

  /// Meanings the passages do not cover, even where they mention the word.
  Set<String> notHere = const {};
  final _byStart = <String, List<String>>{}; // single long words, for typos
  int _longest = 1;

  factory SearchWords.parse(String json) {
    final all = jsonDecode(json) as Map<String, dynamic>;
    final sides = [all['bn'], all['en']].cast<Map<String, dynamic>>();
    List<String> list(Map<String, dynamic> m, String key) =>
        (m[key] as List).cast<String>();
    final words = SearchWords._([
      for (final s in sides) ...list(s, 'suffixes').map(_fold),
    ]..sort((a, b) => b.length.compareTo(a.length)));
    String key(String phrase) {
      final parts = words._stems(phrase);
      if (parts.length > words._longest) words._longest = parts.length;
      return parts.join(' ');
    }

    for (final s in sides) {
      for (final w in list(s, 'stopwords').expand(_words)) {
        words._skip
          ..add(w)
          ..add(words._stem(w));
      }
      words._emergencyPhrases.addAll(list(s, 'emergency').map(words._stems));
      words._medicalPhrases.addAll(list(s, 'medical').map(key));
      (s['concepts'] as Map<String, dynamic>).forEach((meaning, variants) {
        for (final v in (variants as List).cast<String>()) {
          final k = key(v);
          words._exact[_words(v).join(' ')] = '#$meaning';
          words._phrases[k] = '#$meaning';
          // The exact spelling wins over another word that only sounds alike.
          words._phrases.putIfAbsent(_sound(k), () => '#$meaning');
          if (!k.contains(' ') && k.length >= _typoLength) {
            (words._byStart[k[0]] ??= []).add(k);
          }
        }
      });
    }
    words._implies = {
      for (final e in (all['implies'] as Map<String, dynamic>).entries)
        '#${e.key}': [for (final v in e.value as List) '#$v'],
    };
    words._emergency = [
      for (final group in all['emergency'] as List)
        [for (final v in group as List) '#$v'],
    ];
    Set<String> meanings(String key) =>
        {for (final v in all[key] as List) '#$v'};
    words._everyday = meanings('everyday');
    words._smallTalk = meanings('small_talk');
    words.weak = meanings('weak');
    words.setting = meanings('setting');
    words.notHere = meanings('not_here');
    return words;
  }

  static List<String> _words(String text) =>
      _fold(text).split(_notWord).where((w) => w.isNotEmpty).toList();

  List<String> _stems(String text) => _words(text).map(_stem).toList();

  String _stem(String word) {
    final minimum = _bangla.hasMatch(word) ? 2 : 3;
    var w = word;
    for (var again = true; again;) {
      again = false;
      for (final e in _endings) {
        if (!w.endsWith(e)) continue;
        final rest = w.substring(0, w.length - e.length);
        // -r and -y are endings only after a vowel; elsewhere they belong to
        // the word, or "cloth" (kapor) turns into "shiver" (kap).
        if (e.length == 1 &&
            (e == '\u09B0' || e == '\u09AF') &&
            !_endsInVowel.hasMatch(rest)) {
          continue;
        }
        if (rest.replaceAll(_vowelSigns, '').length < minimum) continue;
        w = rest;
        again = true;
        break;
      }
    }
    return w;
  }

  /// The meaning of a listed word one wrong, missing or extra letter away.
  /// Long words only: "store" must not become "storm".
  String? _typo(String word) {
    if (word.length < _typoLength) return null;
    for (final w in _byStart[word[0]] ?? const <String>[]) {
      if (_oneEditApart(word, w)) return _phrases[w];
    }
    return null;
  }

  /// The searchable terms of [text]: `#meaning` for words in the lists, the
  /// stem for the rest, nothing for words that carry no subject.
  List<String> terms(String text) {
    final words = _words(text);
    final stems = words.map(_stem).toList();
    final out = <String>[];
    for (var i = 0; i < words.length;) {
      var used = 1;
      String? meaning;
      for (var n = min(_longest, words.length - i); n > 0; n--) {
        meaning = _exact[words.sublist(i, i + n).join(' ')];
        // A word to skip stays skipped even if its stem looks like another
        // word: "dad" is not a skin disease.
        if (meaning == null && !(n == 1 && _skip.contains(words[i]))) {
          final stem = stems.sublist(i, i + n).join(' ');
          meaning = _phrases[stem] ?? _phrases[_sound(stem)];
        }
        if (meaning != null) {
          used = n;
          break;
        }
      }
      meaning ??= _skip.contains(words[i]) || _skip.contains(stems[i])
          ? null
          : _typo(stems[i]) ?? stems[i];
      if (meaning != null) {
        out
          ..add(meaning)
          ..addAll(_implies[meaning] ?? const []);
      }
      i += used;
    }
    return out;
  }

  bool _hasPhrase(String text, Set<String> phrases) {
    final padded = ' ${_stems(text).join(' ')} ';
    return phrases.any((p) => padded.contains(' $p '));
  }

  /// [phrase] in this order, with at most two other words between each: the
  /// bleeding "does not stop", "still does not stop", "of the hand does not".
  static bool _inOrder(List<String> text, List<String> phrase) {
    bool from(int at, int next) =>
        next == phrase.length ||
        [for (var i = at; i < min(at + 3, text.length); i++) i]
            .any((i) => text[i] == phrase[next] && from(i + 1, next + 1));
    return [for (var i = 0; i < text.length; i++) i]
        .any((i) => text[i] == phrase.first && from(i + 1, 1));
  }

  /// Words that mean seconds count: the 999 button comes first. A false alarm
  /// only moves a button, so doubt counts as yes.
  bool isEmergency(String text) {
    final found = terms(text).toSet();
    if (_emergency.any(found.containsAll)) return true;
    final stems = _stems(text);
    return _emergencyPhrases.any((p) => _inOrder(stems, p));
  }

  /// Any sign that the question is about health or safety.
  bool isMedical(String text) =>
      isEmergency(text) ||
      terms(text).any((t) => t.startsWith('#') && !_everyday.contains(t)) ||
      _hasPhrase(text, _medicalPhrases);

  /// True only when the question is clearly about something else (cricket, a
  /// recipe, hello). A symptom we do not know must not look like small talk,
  /// so anything unclear is false.
  bool isSmallTalk(String text) =>
      terms(text).any(_smallTalk.contains) && !isMedical(text);
}
