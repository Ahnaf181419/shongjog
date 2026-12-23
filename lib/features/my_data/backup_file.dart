import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

/// Why a backup file could not be opened.
enum BackupProblem { notABackup, newerVersion, damaged, wrongPassword }

class BackupException implements Exception {
  const BackupException(this.problem);

  final BackupProblem problem;

  @override
  String toString() => 'BackupException(${problem.name})';
}

// The file: "SHONGJOG", a version byte, salt, nonce, the encrypted JSON with
// its AES-GCM tag, then SHA-256 of all of that. The hash is there to tell a
// damaged file from a wrong password; it protects nothing.
final _magic = ascii.encode('SHONGJOG');
const _version = 1;
const _saltAt = 9, _nonceAt = 25, _bodyAt = 37;
const _tag = 16, _hash = 32;

/// Argon2id with OWASP's settings (19 MiB, 2 passes): each guess at the
/// password costs real time and memory, also on fast hardware. They belong to
/// version 1 of the file; new settings need a new version.
const _kdf = DartArgon2id(
    memory: 19456, iterations: 2, parallelism: 1, hashLength: 32);

@visibleForTesting
Future<List<int>> backupKey(String password, List<int> salt) async =>
    (await _kdf.deriveKey(
            secretKey: SecretKey(utf8.encode(password)), nonce: salt))
        .extractBytes();

/// Encrypt [content] with [password].
Future<Uint8List> sealBackup(
    Map<String, dynamic> content, String password) async {
  final aes = AesGcm.with256bits();
  final salt = SecretKeyData.random(length: 16).bytes;
  final nonce = aes.newNonce();
  final head = [..._magic, _version, ...salt, ...nonce];
  final box = await aes.encrypt(
    utf8.encode(jsonEncode(content)),
    secretKey: SecretKey(await backupKey(password, salt)),
    nonce: nonce,
    aad: head,
  );
  final body = [...head, ...box.cipherText, ...box.mac.bytes];
  return Uint8List.fromList(
      [...body, ...const DartSha256().hashSync(body).bytes]);
}

/// Throws unless [file] is a whole backup this version can read. Needs no
/// password, so nobody types one in for the wrong file.
void checkBackup(Uint8List file) {
  bool startsRight() {
    for (var i = 0; i < _magic.length; i++) {
      if (file[i] != _magic[i]) return false;
    }
    return true;
  }

  if (file.length <= _magic.length || !startsRight()) {
    throw const BackupException(BackupProblem.notABackup);
  }
  if (file[8] > _version) {
    throw const BackupException(BackupProblem.newerVersion);
  }
  final end = file.length - _hash;
  if (file[8] != _version ||
      end < _bodyAt + _tag ||
      const DartSha256().hashSync(Uint8List.sublistView(file, 0, end)) !=
          Hash(Uint8List.sublistView(file, end))) {
    throw const BackupException(BackupProblem.damaged);
  }
}

/// The content of [file]. Throws a [BackupException].
Future<Map<String, dynamic>> openBackup(Uint8List file, String password) async {
  checkBackup(file);
  final end = file.length - _hash - _tag;
  final List<int> plain;
  try {
    plain = await AesGcm.with256bits().decrypt(
      SecretBox(
        Uint8List.sublistView(file, _bodyAt, end),
        nonce: Uint8List.sublistView(file, _nonceAt, _bodyAt),
        mac: Mac(Uint8List.sublistView(file, end, end + _tag)),
      ),
      secretKey: SecretKey(await backupKey(
          password, Uint8List.sublistView(file, _saltAt, _nonceAt))),
      aad: Uint8List.sublistView(file, 0, _bodyAt),
    );
  } on SecretBoxAuthenticationError {
    throw const BackupException(BackupProblem.wrongPassword);
  }
  try {
    return jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
  } catch (_) {
    throw const BackupException(BackupProblem.damaged);
  }
}
