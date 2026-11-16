import 'dart:typed_data';

import 'crockford_base32.dart';

class ActivationKey {
  const ActivationKey._(this.value);

  final String value;

  static ActivationKey encode(Uint8List signature) {
    if (signature.length != 64) {
      throw ArgumentError.value(
        signature.length,
        'signature.length',
        'une signature Ed25519 doit faire 64 octets',
      );
    }
    final encoded = CrockfordBase32.encode(signature);
    final groups = <String>[];
    for (var start = 0; start < encoded.length; start += 8) {
      final end = (start + 8).clamp(0, encoded.length);
      groups.add(encoded.substring(start, end));
    }
    return ActivationKey._(groups.join('-'));
  }

  static ActivationKey parse(String input) {
    final signature = decode(input);
    return encode(signature);
  }

  static Uint8List decode(String input) {
    final signature = CrockfordBase32.decode(input);
    if (signature.length != 64) {
      throw const FormatException(
        'La clé d’activation ne contient pas une signature Ed25519 valide.',
      );
    }
    return signature;
  }

  @override
  String toString() => value;

  @override
  bool operator ==(Object other) =>
      other is ActivationKey && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
