import 'dart:math';

import 'package:bip39_mnemonic/bip39_mnemonic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keygen/services/mnemonic_identity_service.dart';
import 'package:keygen/services/secure_store.dart';
import 'package:license_core/license_core.dart';

void main() {
  test(
    'une phrase générée puis restaurée produit la même clé publique',
    () async {
      final generatedStore = _MemorySecureStore();
      final generatedService = MnemonicIdentityService(
        secureStore: generatedStore,
        random: Random(42),
      );
      final startup = await generatedService.initialize();
      expect(startup.stage, IdentityStage.recoveryPhrase);
      expect(startup.words, hasLength(12));
      expect(startup.words.every(Language.english.isValid), isTrue);

      final challenge = await generatedService.createChallenge();
      final answers = challenge.words;
      expect(
        await generatedService.verifyRecoveryWords(challenge, answers),
        isTrue,
      );
      await generatedStore.write('keygen_pin_hash_v1', 'test-pin-hash');
      await generatedService.finishSetup();

      final originalPublicKey = await LicenseSigner(
        await generatedService.loadSeed(),
      ).extractPublicKey();
      final phraseForTest = startup.words.join(' ');
      final restoredService = MnemonicIdentityService(
        secureStore: _MemorySecureStore(),
      );
      await restoredService.restoreFromPhrase(phraseForTest);
      final restoredPublicKey = await LicenseSigner(
        await restoredService.loadSeed(),
      ).extractPublicKey();

      expect(restoredPublicKey.bytes, originalPublicKey.bytes);
    },
  );

  test(
    'les trois mots demandés sont obligatoires et insensibles à la casse',
    () async {
      final service = MnemonicIdentityService(
        secureStore: _MemorySecureStore(),
        random: Random(7),
      );
      await service.initialize();
      final challenge = await service.createChallenge();

      expect(
        await service.verifyRecoveryWords(
          challenge,
          List<String>.filled(3, 'incorrect'),
        ),
        isFalse,
      );
      expect(
        await service.verifyRecoveryWords(
          challenge,
          challenge.words.map((word) => word.toUpperCase()).toList(),
        ),
        isTrue,
      );
    },
  );

  test(
    'refuse une phrase invalide sans exposer la saisie dans l’erreur',
    () async {
      final service = MnemonicIdentityService(
        secureStore: _MemorySecureStore(),
      );

      await expectLater(
        service.restoreFromPhrase('phrase-invalide'),
        throwsA(
          isA<IdentityException>().having(
            (error) => error.message,
            'message',
            isNot(contains('phrase-invalide')),
          ),
        ),
      );
    },
  );
}

class _MemorySecureStore implements SecureStore {
  final Map<String, String> _values = {};

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}
