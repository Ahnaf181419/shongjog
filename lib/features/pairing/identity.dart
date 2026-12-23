import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// This phone's signing key. The public half goes to the family by pairing, so
/// that they can tell our reports from ones that only use our name.
///
/// Nothing here may stop a call for help: whatever fails, a report still goes
/// out, unsigned.
abstract final class Identity {
  // Own namespace, and no resetOnError: one failed read must not cost this
  // phone the key its family knows.
  static const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      resetOnError: false,
      storageNamespace: 'shongjog_identity',
    ),
  );
  static const _seedKey = 'identity_seed';

  static Future<SimpleKeyPair>? _pair;

  static Future<SimpleKeyPair?> _keyPair() async {
    final loading = _pair ??= _load();
    try {
      return await loading;
    } catch (e) {
      debugPrint('[Identity] no signing key: ${e.runtimeType}');
      if (identical(_pair, loading)) _pair = null; // try again next time
      return null;
    }
  }

  static Future<SimpleKeyPair> _load() async {
    // A failed read throws. Only a clean "nothing there" makes a new key.
    var seed = await storage.read(key: _seedKey);
    if (seed == null) {
      final fresh = await Ed25519().newKeyPair();
      seed = base64Url.encode(await fresh.extractPrivateKeyBytes());
      await storage.write(key: _seedKey, value: seed);
      // A key that did not stick would make us a stranger after a restart.
      if (await storage.read(key: _seedKey) != seed) {
        throw StateError('key not saved');
      }
    }
    return Ed25519().newKeyPairFromSeed(base64Url.decode(seed));
  }

  /// Our public key as text, or null when the encrypted store fails.
  static Future<String?> publicKey() async {
    final pair = await _keyPair();
    if (pair == null) return null;
    return encodeKey((await pair.extractPublicKey()).bytes);
  }

  @visibleForTesting
  static void debugForget() => _pair = null;
}

/// 32 bytes as 43 characters.
String encodeKey(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

/// The bytes of a public key, or null for anything that is not exactly one.
/// Every key has a single spelling, so keys can be compared as text.
List<int>? decodeKey(String text) {
  if (text.length != 43) return null;
  try {
    final bytes = base64Url.decode('$text=');
    return bytes.length == 32 && encodeKey(bytes) == text ? bytes : null;
  } on FormatException {
    return null;
  }
}

/// What a signature covers: every field of a report that no phone changes when
/// passing it on. The hop count and path are rewritten at each hop, so they
/// are left out, and nothing may be decided from them. JSON keeps the fields
/// apart, whatever they contain. Changing this list needs a new version name.
String reportContent(Map<String, dynamic> m) => jsonEncode([
      'shongjog-report-v1',
      for (final k in const [
        'id', 'userId', 'userName', 'userPhone', 'status', 'dangerType',
        'note', 'lat', 'lon', 'timestamp', //
      ])
        m[k] is num ? (m[k] as num).toDouble() : m[k],
    ]);

/// [text] (`SAFE:{json}` or `DANGER:{json}`) with our key and signature added.
/// Older versions ignore the two extra keys. Unchanged if signing fails or
/// takes too long.
Future<String> signReport(String text) async {
  Future<String> sign() async {
    final pair = await Identity._keyPair();
    if (pair == null) return text;
    final colon = text.indexOf(':') + 1;
    final m = jsonDecode(text.substring(colon)) as Map<String, dynamic>;
    final signature =
        await Ed25519().sign(utf8.encode(reportContent(m)), keyPair: pair);
    return text.substring(0, colon) +
        jsonEncode({
          ...m,
          'pk': encodeKey((await pair.extractPublicKey()).bytes),
          'sig': base64Url.encode(signature.bytes),
        });
  }

  try {
    return await sign().timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('[Identity] sent unsigned: ${e.runtimeType}');
    return text;
  }
}

/// The key that really signed this report, or null: unsigned, changed on the
/// way, or signed by somebody else than it says. Whose key it is, is a
/// separate question.
Future<String?> reportSigner(Map<String, dynamic> m) async {
  final pk = m['pk'], sig = m['sig'];
  if (pk is! String || sig is! String) return null;
  // Without a readable time it could be replayed for ever.
  if (DateTime.tryParse('${m['timestamp']}') == null) return null;
  final key = decodeKey(pk);
  if (key == null) return null;
  try {
    final good = await Ed25519().verify(
      utf8.encode(reportContent(m)),
      signature: Signature(
        base64Url.decode(base64Url.normalize(sig)),
        publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
      ),
    );
    return good ? pk : null;
  } catch (_) {
    return null;
  }
}
