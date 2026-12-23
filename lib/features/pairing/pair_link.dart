import 'dart:convert';

import 'package:cryptography/dart.dart';

import 'identity.dart';

/// `shongjog://pair?v=1&n=<name>&p=<phone>&k=<public key>&h=<check>`: how one
/// phone hands its public key to another, as a QR code or as text.
///
/// A link can come from anywhere. It only ever leads to a question.
class PairLink {
  const PairLink._(this.name, this.phone, this.key);

  final String name;

  /// Empty when the sender saved no number.
  final String phone;
  final String key;

  static const _maxName = 60;

  // Control characters, and the ones that turn text around or hide in it. The
  // joiners U+200C and U+200D are normal in Bangla.
  static final _hidden = RegExp(
      '[\u0000-\u001f\u007f-\u009f\u061c\u200b\u200e\u200f\u2028-\u202e'
      '\u2060-\u206f\ufeff]');

  /// A Bangladeshi mobile number, or an international one.
  static final _phone =
      RegExp(r'^(?:(?:\+?88)?01[3-9]\d{8}|\+[1-9]\d{7,14})$');

  /// Our own link, from whatever the profile holds. Null without a name.
  static PairLink? own(
      {required String name, required String phone, required String key}) {
    final runes = name.replaceAll(_hidden, ' ').trim().runes.toList();
    var clean = String.fromCharCodes(runes);
    while (clean.length > _maxName) {
      runes.removeLast();
      clean = String.fromCharCodes(runes).trim();
    }
    if (clean.isEmpty) return null;
    final digits = String.fromCharCodes([
      for (final r in phone.runes)
        if (r >= 0x9e6 && r <= 0x9ef) r - 0x9e6 + 0x30 else r,
    ]).replaceAll(RegExp(r'[\s()-]'), '');
    return PairLink._(clean, _phone.hasMatch(digits) ? digits : '', key);
  }

  /// The first pairing link in [text], or null unless every part of it is
  /// exactly as [toString] writes it.
  static PairLink? parse(String text) {
    final raw = RegExp(r'shongjog://pair\?\S+').stringMatch(text);
    if (raw == null || raw.length > 1200) return null;
    try {
      final uri = Uri.parse(raw);
      if (uri.scheme != 'shongjog' || uri.authority != 'pair') return null;
      if (uri.hasFragment || uri.path.isNotEmpty) return null;
      final q = uri.queryParametersAll;
      if (q.length != 5 || q.values.any((v) => v.length != 1)) return null;
      final v = uri.queryParameters;
      final name = v['n'] ?? '', phone = v['p'] ?? '', key = v['k'] ?? '';
      if (v['v'] != '1' || decodeKey(key) == null) return null;
      if (name.isEmpty || name.length > _maxName || name.trim() != name) {
        return null;
      }
      if (_hidden.hasMatch(name)) return null;
      if (phone.isNotEmpty && !_phone.hasMatch(phone)) return null;
      final link = PairLink._(name, phone, key);
      return v['h'] == link.number ? link : null;
    } catch (_) {
      return null;
    }
  }

  /// Six digits both people can read out. Each phone works them out from what
  /// it holds, so a link that was swapped on the way gives another number.
  ///
  /// ponytail: a million possibilities catch mix-ups and a careless swap, not
  /// somebody who makes keys until the number fits. Scanning the code from the
  /// other phone's screen is the safe way.
  String get number {
    final hash = const DartSha256()
        .hashSync(utf8.encode(jsonEncode(['shongjog-pair-v1', name, phone, key])))
        .bytes;
    final n = hash[0] << 24 | hash[1] << 16 | hash[2] << 8 | hash[3];
    return (n % 1000000).toString().padLeft(6, '0');
  }

  @override
  String toString() => 'shongjog://pair?v=1&n=${Uri.encodeQueryComponent(name)}'
      '&p=${Uri.encodeQueryComponent(phone)}&k=$key&h=$number';
}

/// The digits that tell two numbers apart, however the country code is written.
String phoneTail(String? phone) {
  final digits = String.fromCharCodes([
    for (final r in (phone ?? '').runes)
      if (r >= 0x30 && r <= 0x39)
        r
      else if (r >= 0x9e6 && r <= 0x9ef)
        r - 0x9e6 + 0x30,
  ]);
  return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
}
