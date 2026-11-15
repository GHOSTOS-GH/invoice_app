import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:invoice_app/services/license_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('active une licence valide pour le bon appareil et la conserve',
      () async {
    final seed = List<int>.generate(32, (index) => index + 1);
    final signer = LicenseSigner(seed);
    final publicKey = await signer.extractPublicKey();
    const deviceId = 'device-001';
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final activationKey = await signer.sign(requestCode);
    final service = LicenseService(
      deviceIdentifierProvider: () async => deviceId,
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );

    expect(
      await service.activate(activationKey.value),
      LicenseActivationResult.activated,
    );
    expect((await service.load()).isLicensed, isTrue);
  });

  test('refuse une clé générée pour un autre appareil', () async {
    final signer = LicenseSigner(List<int>.generate(32, (index) => index + 1));
    final publicKey = await signer.extractPublicKey();
    final otherRequestCode = await RequestCode.fromDeviceId('device-002');
    final activationKey = await signer.sign(otherRequestCode);
    final service = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );

    expect(
      await service.activate(activationKey.value),
      LicenseActivationResult.invalidSignature,
    );
    expect((await service.load()).isLicensed, isFalse);
  });

  test('signale les clés mal formées et une configuration absente',
      () async {
    final signer = LicenseSigner(List<int>.generate(32, (index) => index + 1));
    final publicKey = await signer.extractPublicKey();
    final service = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );

    expect(
      await service.activate('INVALIDE'),
      LicenseActivationResult.invalidFormat,
    );

    final unconfigured = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: '',
    );
    final snapshot = await unconfigured.load();
    expect(snapshot.isConfigured, isFalse);
    expect(snapshot.configurationError, isNotNull);
    expect(
      await unconfigured.activate('INVALIDE'),
      LicenseActivationResult.configurationMissing,
    );
  });
}
