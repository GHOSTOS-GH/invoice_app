import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:keygen/services/pin_lock_service.dart';
import 'package:keygen/services/secure_store.dart';

void main() {
  test('configure et vérifie un PIN avec un sel aléatoire', () async {
    final store = _MemorySecureStore();
    final service = PinLockService(
      secureStore: store,
      random: Random(3),
      hashPin: _fastHash,
    );

    await service.configure('0482');

    expect(await service.isConfigured, isTrue);
    expect(store.values['keygen_pin_salt_v1'], isNotNull);
    expect(store.values[PinLockService.pinHashKey], isNot('0482'));
    expect((await service.verify('0482')).status, PinAttemptStatus.unlocked);
    expect((await service.verify('0483')).status, PinAttemptStatus.incorrect);
  });

  test('après cinq échecs impose un délai croissant', () async {
    final store = _MemorySecureStore();
    var now = DateTime.utc(2026, 1, 1);
    final service = PinLockService(
      secureStore: store,
      clock: () => now,
      random: Random(9),
      hashPin: _fastHash,
    );
    await service.configure('7612');

    for (var attempt = 0; attempt < 4; attempt++) {
      expect((await service.verify('0000')).status, PinAttemptStatus.incorrect);
    }
    final firstLock = await service.verify('0000');
    expect(firstLock.status, PinAttemptStatus.locked);
    expect(firstLock.wait, const Duration(seconds: 30));
    expect((await service.verify('7612')).status, PinAttemptStatus.locked);

    now = now.add(const Duration(seconds: 30));
    for (var attempt = 0; attempt < 4; attempt++) {
      await service.verify('0000');
    }
    final secondLock = await service.verify('0000');
    expect(secondLock.status, PinAttemptStatus.locked);
    expect(secondLock.wait, const Duration(seconds: 60));
  });

  test('refuse un PIN en dehors de 4 à 6 chiffres', () async {
    final service = PinLockService(secureStore: _MemorySecureStore());

    await expectLater(service.configure('123'), throwsFormatException);
    await expectLater(service.configure('1234567'), throwsFormatException);
  });
}

class _MemorySecureStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

Future<List<int>> _fastHash({
  required String pin,
  required List<int> salt,
}) async {
  return List<int>.generate(
    32,
    (index) => salt[index % salt.length] ^ pin.codeUnitAt(index % pin.length),
  );
}
