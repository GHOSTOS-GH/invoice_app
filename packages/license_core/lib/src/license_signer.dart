import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'activation_key.dart';
import 'license_message.dart';
import 'request_code.dart';

class LicenseSigner {
  LicenseSigner(List<int> seed32)
      : _seed = Uint8List.fromList(seed32),
        _algorithm = Ed25519() {
    if (seed32.length != 32) {
      throw ArgumentError.value(
        seed32.length,
        'seed32.length',
        'la graine Ed25519 doit faire 32 octets',
      );
    }
  }

  final Uint8List _seed;
  final Ed25519 _algorithm;

  Future<SimplePublicKey> extractPublicKey() async {
    final pair = await _algorithm.newKeyPairFromSeed(_seed);
    return await pair.extractPublicKey();
  }

  Future<String> publicKeyFingerprint() async {
    final publicKey = await extractPublicKey();
    final digest = await Sha256().hash(publicKey.bytes);
    return digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  Future<ActivationKey> sign(
    RequestCode requestCode, {
    String productId = LicenseMessage.defaultProductId,
  }) async {
    final pair = await _algorithm.newKeyPairFromSeed(_seed);
    final signature = await _algorithm.sign(
      LicenseMessage.build(requestCode, productId: productId),
      keyPair: pair,
    );
    return ActivationKey.encode(Uint8List.fromList(signature.bytes));
  }
}

class LicenseVerifier {
  LicenseVerifier(List<int> publicKey)
      : _publicKey = Uint8List.fromList(publicKey),
        _algorithm = Ed25519() {
    if (publicKey.length != 32) {
      throw ArgumentError.value(
        publicKey.length,
        'publicKey.length',
        'une clé publique Ed25519 doit faire 32 octets',
      );
    }
  }

  final Uint8List _publicKey;
  final Ed25519 _algorithm;

  Future<bool> verify(
    RequestCode requestCode,
    ActivationKey activationKey, {
    String productId = LicenseMessage.defaultProductId,
  }) async {
    final publicKey = SimplePublicKey(
      _publicKey,
      type: KeyPairType.ed25519,
    );
    return _algorithm.verify(
      LicenseMessage.build(requestCode, productId: productId),
      signature: Signature(
        ActivationKey.decode(activationKey.value),
        publicKey: publicKey,
      ),
    );
  }
}
