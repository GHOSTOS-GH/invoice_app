import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class EncryptedSeedBackup {
  EncryptedSeedBackup._();

  static const int minimumIterations = 600000;
  static const String _cipherName = 'AES-256-GCM';
  static const String _kdfName = 'PBKDF2-HMAC-SHA256';
  static const int _version = 1;
  static final _random = Random.secure();
  static final _cipher = AesGcm.with256bits();

  static Future<String> encrypt(
    List<int> seed, {
    required String passphrase,
    int iterations = minimumIterations,
  }) async {
    if (seed.length != 32) {
      throw ArgumentError.value(
        seed.length,
        'seed.length',
        'la graine doit faire 32 octets',
      );
    }
    if (passphrase.length < 12) {
      throw ArgumentError.value(
        passphrase.length,
        'passphrase.length',
        'la phrase de passe doit faire au moins 12 caractères',
      );
    }
    if (iterations < minimumIterations) {
      throw ArgumentError.value(
        iterations,
        'iterations',
        'PBKDF2 doit utiliser au moins $minimumIterations itérations',
      );
    }

    final salt = _randomBytes(16);
    final nonce = _cipher.newNonce();
    final secretKey = await _deriveKey(passphrase, salt, iterations);
    final box = await _cipher.encrypt(
      seed,
      secretKey: secretKey,
      nonce: nonce,
    );

    return jsonEncode({
      'version': _version,
      'cipher': _cipherName,
      'kdf': _kdfName,
      'iterations': iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  static Future<Uint8List> decrypt(
    String json, {
    required String passphrase,
  }) async {
    final Map<String, dynamic> document;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException();
      }
      document = decoded;
    } on FormatException {
      throw const SeedBackupException('Le fichier de sauvegarde est invalide.');
    }

    if (document['version'] != _version ||
        document['cipher'] != _cipherName ||
        document['kdf'] != _kdfName) {
      throw const SeedBackupException(
        'Le format de sauvegarde n’est pas pris en charge.',
      );
    }
    final iterations = document['iterations'];
    if (iterations is! int || iterations < minimumIterations) {
      throw const SeedBackupException(
        'Le fichier de sauvegarde utilise un paramètre PBKDF2 invalide.',
      );
    }

    final Uint8List salt;
    final Uint8List nonce;
    final Uint8List ciphertext;
    final Uint8List mac;
    try {
      salt = _decodeBase64(document['salt'], expectedLength: 16);
      nonce = _decodeBase64(document['nonce'], expectedLength: 12);
      ciphertext = _decodeBase64(document['ciphertext']);
      mac = _decodeBase64(document['mac'], expectedLength: 16);
    } on FormatException {
      throw const SeedBackupException('Le fichier de sauvegarde est invalide.');
    }
    if (ciphertext.length != 32) {
      throw const SeedBackupException('Le fichier de sauvegarde est invalide.');
    }
    if (passphrase.length < 12) {
      throw const SeedBackupException(
        'La phrase de passe est incorrecte ou le fichier a été altéré.',
      );
    }

    try {
      final secretKey = await _deriveKey(passphrase, salt, iterations);
      final cleartext = await _cipher.decrypt(
        SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
        secretKey: secretKey,
      );
      if (cleartext.length != 32) {
        throw const SeedBackupException(
          'Le fichier de sauvegarde est invalide.',
        );
      }
      return Uint8List.fromList(cleartext);
    } on SecretBoxAuthenticationError {
      throw const SeedBackupException(
        'La phrase de passe est incorrecte ou le fichier a été altéré.',
      );
    }
  }

  static Future<SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) {
    return Pbkdf2.hmacSha256(
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  static Uint8List _decodeBase64(
    Object? value, {
    int? expectedLength,
  }) {
    if (value is! String) throw const FormatException();
    final bytes = base64Decode(value);
    if (expectedLength != null && bytes.length != expectedLength) {
      throw const FormatException();
    }
    return Uint8List.fromList(bytes);
  }

  static Uint8List _randomBytes(int length) {
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _random.nextInt(256)),
    );
  }
}

class SeedBackupException implements Exception {
  const SeedBackupException(this.message);

  final String message;
}
