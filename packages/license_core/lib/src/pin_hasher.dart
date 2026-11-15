import 'package:cryptography/cryptography.dart';

class PinHasher {
  PinHasher._();

  static const int iterations = 200000;

  static Future<List<int>> hash({
    required String pin,
    required List<int> salt,
  }) async {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      throw const FormatException('Le PIN doit contenir 4 à 6 chiffres.');
    }
    if (salt.length < 16) {
      throw ArgumentError.value(
        salt.length,
        'salt.length',
        'le sel doit faire au moins 16 octets',
      );
    }
    final key = await Pbkdf2.hmacSha256(
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(
      password: pin,
      nonce: salt,
    );
    return key.extractBytes();
  }

  static bool matches(List<int> expected, List<int> actual) {
    if (expected.length != actual.length) return false;
    var difference = 0;
    for (var index = 0; index < expected.length; index++) {
      difference |= expected[index] ^ actual[index];
    }
    return difference == 0;
  }
}
