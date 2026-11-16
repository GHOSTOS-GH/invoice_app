import 'package:license_core/license_core.dart';

class PublicKeyDetails {
  const PublicKeyDetails({
    required this.base32,
    required this.fingerprint,
    required this.clientKeyMatches,
    required this.clientKeyInvalid,
  });

  final String base32;
  final String fingerprint;
  final bool? clientKeyMatches;
  final bool clientKeyInvalid;
}

class PublicKeyService {
  static const String _clientPublicKey = String.fromEnvironment(
    'LICENSE_PUBLIC_KEY',
  );

  Future<PublicKeyDetails> details(List<int> seed) async {
    final signer = LicenseSigner(seed);
    final publicKey = await signer.extractPublicKey();
    final base32 = CrockfordBase32.encode(publicKey.bytes);
    final expectedKey = _normalizeClientKey();
    return PublicKeyDetails(
      base32: base32,
      fingerprint: await signer.publicKeyFingerprint(),
      clientKeyMatches: expectedKey?.isEmpty ?? true
          ? null
          : expectedKey == base32,
      clientKeyInvalid: expectedKey == null,
    );
  }

  String? _normalizeClientKey() {
    if (_clientPublicKey.trim().isEmpty) return '';
    try {
      return CrockfordBase32.encode(CrockfordBase32.decode(_clientPublicKey));
    } on FormatException {
      return null;
    }
  }
}
