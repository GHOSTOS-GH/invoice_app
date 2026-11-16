import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';

void main() {
  final seed = Uint8List.fromList(List<int>.generate(32, (index) => index));
  const passphrase = 'Test-Backup-Phrase-742!';

  test('chiffre puis restaure une graine sans la révéler dans le JSON',
      () async {
    final backup = await EncryptedSeedBackup.encrypt(
      seed,
      passphrase: passphrase,
    );

    expect(backup, isNot(contains(base64Encode(seed))));
    expect(
      await EncryptedSeedBackup.decrypt(
        backup,
        passphrase: passphrase,
      ),
      seed,
    );
  });

  test('refuse une mauvaise phrase de passe et un fichier altéré', () async {
    final backup = await EncryptedSeedBackup.encrypt(
      seed,
      passphrase: passphrase,
    );
    final document = jsonDecode(backup) as Map<String, dynamic>;
    document['ciphertext'] = base64Encode(List<int>.filled(32, 0));

    await expectLater(
      EncryptedSeedBackup.decrypt(
        backup,
        passphrase: 'Another-Test-Phrase-958!',
      ),
      throwsA(isA<SeedBackupException>()),
    );
    await expectLater(
      EncryptedSeedBackup.decrypt(
        jsonEncode(document),
        passphrase: passphrase,
      ),
      throwsA(isA<SeedBackupException>()),
    );
  });

  test('refuse les graines courtes et un PBKDF2 trop faible', () async {
    await expectLater(
      EncryptedSeedBackup.encrypt(
        Uint8List(31),
        passphrase: passphrase,
      ),
      throwsArgumentError,
    );
    await expectLater(
      EncryptedSeedBackup.encrypt(
        seed,
        passphrase: passphrase,
        iterations: EncryptedSeedBackup.minimumIterations - 1,
      ),
      throwsArgumentError,
    );
  });
}
