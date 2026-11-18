import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';

void main() {
  final seed = Uint8List.fromList(List<int>.generate(32, (index) => index));

  late RequestCode requestCode;
  late LicenseSigner signer;
  late LicenseVerifier verifier;
  late ActivationKey key;

  setUpAll(() async {
    requestCode = await RequestCode.fromDeviceId('device-001');
    signer = LicenseSigner(seed);
    final publicKey = await signer.extractPublicKey();
    verifier = LicenseVerifier(publicKey.bytes);
    key = await signer.sign(requestCode);
  });

  test('une clé signée est acceptée et une clé d’un autre code refusée',
      () async {
    expect(await verifier.verify(requestCode, key), isTrue);
    final otherCode = await RequestCode.fromDeviceId('device-002');
    expect(await verifier.verify(otherCode, key), isFalse);
  });

  test('une signature modifiée et un productId différent sont refusés',
      () async {
    final characters = key.value.split('');
    characters[0] = characters[0] == '0' ? '1' : '0';
    final modified = ActivationKey.parse(characters.join());

    expect(await verifier.verify(requestCode, modified), isFalse);
    expect(
      await verifier.verify(requestCode, key, productId: 'autre-produit'),
      isFalse,
    );
  });

  test('les codes et clés tolèrent minuscules, espaces et tirets', () async {
    final parsedCode = RequestCode.parse(
      ' ${requestCode.formatted.toLowerCase().replaceAll('-', ' - ')} ',
    );
    final parsedKey = ActivationKey.parse(
      key.value.toLowerCase().replaceAll('-', ' - '),
    );

    expect(parsedCode, requestCode);
    expect(parsedKey, key);
    expect(
      ActivationKey.decode(parsedKey.value),
      hasLength(64),
    );

    final ungroupedKey = ActivationKey.parse(
      key.value.replaceAll('-', '').toLowerCase(),
    );
    final spacedKey = ActivationKey.parse(
      ' ${key.value.replaceAll('-', '   ')} ',
    );
    expect(ungroupedKey, key);
    expect(spacedKey, key);
    expect(key.value.replaceAll('-', ''), hasLength(103));
    expect(await verifier.verify(requestCode, parsedKey), isTrue);
    expect(await verifier.verify(requestCode, ungroupedKey), isTrue);
    expect(await verifier.verify(requestCode, spacedKey), isTrue);
  });

  test('les mêmes entrées produisent le même code et la même clé', () async {
    final repeatedCode = await RequestCode.fromDeviceId('device-001');

    expect(repeatedCode, requestCode);
    expect(await signer.sign(repeatedCode), key);
  });

  test('des appareils distincts ont des codes différents', () async {
    final otherCode = await RequestCode.fromDeviceId('device-002');
    expect(otherCode, isNot(requestCode));
  });

  test('les entrées invalides sont rejetées', () {
    expect(() => RequestCode.parse('123'), throwsFormatException);
    expect(() => RequestCode.parse('00000-U0000'), throwsFormatException);
    expect(
      () => ActivationKey.decode('INVALIDE'),
      throwsFormatException,
    );
    expect(
      () => ActivationKey.encode(Uint8List(63)),
      throwsArgumentError,
    );
    expect(() => LicenseSigner(Uint8List(31)), throwsArgumentError);
  });
}
