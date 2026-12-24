/// Keeps half-written AI sentences off the screen. In Bangla the "not" comes
/// last, so a sentence cut short can say the opposite of what it means.
library;

/// A sentence end that is certain: punctuation with something after it, or a
/// line break.
final _sentenceEnd = RegExp(r'[.?!\u0964][*_"\u201D)]*(?=\s)|\n');
final _endsFinished = RegExp(r'[.?!\u0964][*_"\u201D)]*\s*$');

/// "1." or "- \u09E7." opens a list item; it does not end a sentence.
final _listNumber = RegExp(r'^[\s*_-]*[0-9\u09E6-\u09EF]+\.$');

/// The part of [text], still being written, that no longer changes meaning.
String completeSentences(String text) {
  var end = 0;
  for (final m in _sentenceEnd.allMatches(text)) {
    final line = text.substring(text.lastIndexOf('\n', m.end - 1) + 1, m.end);
    if (!_listNumber.hasMatch(line)) end = m.end;
  }
  return text.substring(0, end).trimRight();
}

/// [text] without a last sentence that may have hit the on-device length
/// limit (ModelManager.kMaxOutputTokens). Bangla takes at most about three
/// tokens a letter, so anything under 80 letters cannot have reached it.
String withoutCutOff(String text) =>
    text.length < 80 || _endsFinished.hasMatch(text)
    ? text
    : completeSentences(text);
