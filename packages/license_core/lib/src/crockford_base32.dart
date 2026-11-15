import 'dart:typed_data';

class CrockfordBase32 {
  CrockfordBase32._();

  static const String alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
  static const Map<String, String> _aliases = {
    'O': '0',
    'I': '1',
    'L': '1',
  };

  static String encode(List<int> bytes) {
    final output = StringBuffer();
    var buffer = 0;
    var bitCount = 0;

    for (final byte in bytes) {
      if (byte < 0 || byte > 255) {
        throw RangeError.range(byte, 0, 255, 'byte');
      }
      buffer = (buffer << 8) | byte;
      bitCount += 8;
      while (bitCount >= 5) {
        bitCount -= 5;
        output.write(alphabet[(buffer >> bitCount) & 31]);
        buffer &= (1 << bitCount) - 1;
      }
    }

    if (bitCount > 0) {
      output.write(alphabet[(buffer << (5 - bitCount)) & 31]);
    }
    return output.toString();
  }

  static Uint8List decode(String encoded) {
    final normalized = normalize(encoded);
    if (normalized.isEmpty) {
      throw const FormatException('Le code Base32 est vide.');
    }

    final bytes = <int>[];
    var buffer = 0;
    var bitCount = 0;
    for (final character in normalized.split('')) {
      final index = alphabet.indexOf(character);
      if (index < 0) {
        throw FormatException('Caractère Base32 invalide : $character');
      }
      buffer = (buffer << 5) | index;
      bitCount += 5;
      if (bitCount >= 8) {
        bitCount -= 8;
        bytes.add((buffer >> bitCount) & 255);
        buffer &= (1 << bitCount) - 1;
      }
    }

    if (buffer != 0) {
      throw const FormatException('Bits de remplissage Base32 invalides.');
    }
    return Uint8List.fromList(bytes);
  }

  static String normalize(String encoded) {
    final compact = encoded.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    return compact.split('').map((character) {
      if (character == 'U') {
        throw const FormatException('Le caractère U est interdit en Crockford.');
      }
      return _aliases[character] ?? character;
    }).join();
  }
}
