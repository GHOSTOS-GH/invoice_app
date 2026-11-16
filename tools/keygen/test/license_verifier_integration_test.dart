import 'package:flutter_test/flutter_test.dart';
import 'package:keygen/services/activation_generation_service.dart';
import 'package:keygen/services/history_service.dart';
import 'package:keygen/services/public_key_service.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'une clé du keygen est acceptée avec la bonne clé publique seulement',
    () async {
      final seed = List<int>.generate(32, (index) => 255 - index);
      final history = HistoryService();
      final generator = ActivationGenerationService(
        historyService: history,
        seedProvider: () async => seed,
      );
      final details = await PublicKeyService().details(seed);
      final requestCode = await RequestCode.fromDeviceId(
        'fake-device-for-test',
      );
      final generated = await generator.generate(
        requestCode: requestCode.formatted,
      );
      final publicKey = CrockfordBase32.decode(details.base32);

      expect(
        await LicenseVerifier(
          publicKey,
        ).verify(requestCode, generated.record.activationKey),
        isTrue,
      );

      final otherSigner = LicenseSigner(
        List<int>.generate(32, (index) => index + 100),
      );
      final otherPublicKey = await otherSigner.extractPublicKey();
      expect(
        await LicenseVerifier(
          otherPublicKey.bytes,
        ).verify(requestCode, generated.record.activationKey),
        isFalse,
      );
    },
  );
}
