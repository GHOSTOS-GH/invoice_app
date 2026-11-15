import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'crockford_base32.dart';

class RequestCode {
  const RequestCode._(this.value);

  final String value;

  String get formatted => '${value.substring(0, 5)}-${value.substring(5)}';

  static Future<RequestCode> fromDeviceId(String deviceId) async {
    if (deviceId.trim().isEmpty) {
      throw ArgumentError.value(deviceId, 'deviceId', 'ne peut pas être vide');
    }
    final digest = await Sha256().hash(
      utf8.encode('facturier-client-v1|$deviceId'),
    );
    return RequestCode._(CrockfordBase32.encode(digest.bytes).substring(0, 10));
  }

  static RequestCode parse(String input) {
    final normalized = CrockfordBase32.normalize(input);
    if (normalized.length != 10 ||
        normalized.split('').any((character) =>
            !CrockfordBase32.alphabet.contains(character))) {
      throw const FormatException(
        'Le code de demande doit contenir 10 caractères Crockford.',
      );
    }
    return RequestCode._(normalized);
  }

  @override
  String toString() => formatted;

  @override
  bool operator ==(Object other) =>
      other is RequestCode && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
