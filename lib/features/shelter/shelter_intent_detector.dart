/// Pure-Dart detector for shelter-search intent in a chat query.
///
/// Used by [ChatRepository] to decide whether a user message is asking
/// for nearby shelters — if so, the repository routes through the
/// function-calling tool path instead of (or in addition to) the
/// generic RAG prompt. This is a fast keyword gate; the model still
/// does the final structured extraction via the tool call.
class ShelterIntentDetector {
  ShelterIntentDetector._();

  // A query must name a safe place AND ask where it is. One word is not
  // enough: "বন্যা" or "কোথায়" alone used to match, so "how do I clean flood
  // water?" was answered with shelters instead of the water instructions.
  static const _places = [
    'শেল্টার', 'আশ্রয়', 'নিরাপদ জায়গা', 'নিরাপদ স্থান',
    'shelter', 'safe place',
    // Bangla in English letters.
    'ashroy', 'asroy', 'ashray', 'asray', 'ashroi', 'nirapod jayga',
  ];
  static const _where = [
    'কোথায়', 'কোনটা', 'কোনটি', 'কোন শেল্টার', 'কোন আশ্রয়', 'নিকটস্থ',
    'নিকটতম', 'কাছে', 'কাছাকাছি', 'আশেপাশে', 'আশপাশে', 'খুঁজ',
    'where', 'which', 'near', 'closest', 'find',
    'kothay', 'kothai', 'kotay', 'kache', 'kase', 'nikot', 'konta', 'khuj',
  ];

  /// Returns true if [query] asks where a shelter is.
  static bool isShelterQuery(String query) {
    // Some keyboards type the letter as one code point, others as two.
    final q = query.toLowerCase().replaceAll('\u09DF', '\u09AF\u09BC');
    return _places.any(q.contains) && _where.any(q.contains);
  }
}
