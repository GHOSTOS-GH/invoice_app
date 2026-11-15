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
    final snapshot = await service.load();
    expect(snapshot.isLicensed, isTrue);
    expect(snapshot.activatedAt, isNotNull);
    expect(snapshot.deviceBound, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LicenseService.activationKeyPreference),
        activationKey.value);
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

  test('signale les clés mal formées et une configuration absente', () async {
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

  test('refuse la clé de test et signale une clé absente en release', () async {
    final testKey = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: ' TEST_ONLY_NOT_FOR_SALE ',
      isReleaseBuild: false,
    );
    final testSnapshot = await testKey.load();
    expect(testSnapshot.isConfigured, isFalse);
    expect(testSnapshot.configurationError, contains('clé de test'));
    expect(
      await testKey.activate('INVALID'),
      LicenseActivationResult.configurationMissing,
    );

    final releaseWithoutKey = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: '',
      isReleaseBuild: true,
    );
    final releaseSnapshot = await releaseWithoutKey.load();
    expect(releaseSnapshot.isConfigured, isFalse);
    expect(releaseSnapshot.configurationError, contains('LICENSE_PUBLIC_KEY'));
    expect(
        releaseSnapshot.configurationError, contains('build de publication'));
    expect(
      await releaseWithoutKey.activate('INVALID'),
      LicenseActivationResult.configurationMissing,
    );
  });

  test('un identifiant Android défectueux utilise un repli persistant',
      () async {
    final service = LicenseService(
      deviceIdentifierProvider: () async => '9774d56d682e549c',
      publicKey: '',
    );

    final first = await service.load();
    final prefs = await SharedPreferences.getInstance();
    final storedIdentifier =
        prefs.getString(LicenseService.fallbackDeviceIdPreference);
    expect(storedIdentifier, isNotNull);
    expect(storedIdentifier!.length, 22);
    expect(first.deviceBound, isFalse);

    final second = await service.load();
    expect(second.requestCode.formatted, first.requestCode.formatted);
    expect(second.deviceBound, isFalse);
  });

  test('une clé stockée sans signature valide ne licencie pas l’appareil',
      () async {
    final signer = LicenseSigner(List<int>.generate(32, (index) => index + 1));
    final publicKey = await signer.extractPublicKey();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(LicenseService.activationKeyPreference, 'INVALIDE');
    final service = LicenseService(
      deviceIdentifierProvider: () async => 'device-001',
      publicKey: CrockfordBase32.encode(publicKey.bytes),
    );

    expect((await service.load()).isLicensed, isFalse);
  });
}
