import 'dart:convert';
import 'dart:math';

import 'package:license_core/license_core.dart';

import 'secure_store.dart';

typedef PinHashFunction =
    Future<List<int>> Function({required String pin, required List<int> salt});

enum PinAttemptStatus { unlocked, incorrect, locked }

class PinAttemptResult {
  const PinAttemptResult(this.status, {this.wait = Duration.zero});

  final PinAttemptStatus status;
  final Duration wait;
}

class PinLockService {
  PinLockService({
    required this.secureStore,
    DateTime Function()? clock,
    Random? random,
    PinHashFunction? hashPin,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure(),
       _hashPin = hashPin ?? PinHasher.hash;

  static const String pinHashKey = 'keygen_pin_hash_v1';
  static const String _saltKey = 'keygen_pin_salt_v1';
  static const String _failedAttemptsKey = 'keygen_pin_failed_attempts_v1';
  static const String _lockLevelKey = 'keygen_pin_lock_level_v1';
  static const String _lockedUntilKey = 'keygen_pin_locked_until_v1';
  static const int _attemptsBeforeLock = 5;
  static const int _initialLockSeconds = 30;
  static const int _maximumLockSeconds = 1800;

  final SecureStore secureStore;
  final DateTime Function() _clock;
  final Random _random;
  final PinHashFunction _hashPin;

  Future<bool> get isConfigured async =>
      await secureStore.read(pinHashKey) != null &&
      await secureStore.read(_saltKey) != null;

  Future<void> configure(String pin) async {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      throw const FormatException('Le PIN doit contenir 4 à 6 chiffres.');
    }
    final salt = List<int>.generate(16, (_) => _random.nextInt(256));
    final hash = await _hashPin(pin: pin, salt: salt);
    await secureStore.write(_saltKey, base64Encode(salt));
    await secureStore.write(pinHashKey, base64Encode(hash));
    await _resetLockout();
  }

  Future<PinAttemptResult> verify(String pin) async {
    final lockedUntil = await _readInt(_lockedUntilKey);
    final now = _clock();
    if (lockedUntil != null && lockedUntil > now.millisecondsSinceEpoch) {
      return PinAttemptResult(
        PinAttemptStatus.locked,
        wait: Duration(milliseconds: lockedUntil - now.millisecondsSinceEpoch),
      );
    }

    final encodedHash = await secureStore.read(pinHashKey);
    final encodedSalt = await secureStore.read(_saltKey);
    if (encodedHash == null || encodedSalt == null) {
      throw const PinLockException('Le verrou PIN n’est pas configuré.');
    }

    final List<int> salt;
    final List<int> expectedHash;
    try {
      salt = base64Decode(encodedSalt);
      expectedHash = base64Decode(encodedHash);
    } on FormatException {
      throw const PinLockException('Les données du verrou PIN sont invalides.');
    }
    if (salt.length != 16 || expectedHash.length != 32) {
      throw const PinLockException('Les données du verrou PIN sont invalides.');
    }

    if (RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      final actualHash = await _hashPin(pin: pin, salt: salt);
      if (PinHasher.matches(expectedHash, actualHash)) {
        await _resetLockout();
        return const PinAttemptResult(PinAttemptStatus.unlocked);
      }
    }

    final failures = (await _readInt(_failedAttemptsKey) ?? 0) + 1;
    if (failures < _attemptsBeforeLock) {
      await secureStore.write(_failedAttemptsKey, failures.toString());
      return const PinAttemptResult(PinAttemptStatus.incorrect);
    }

    final level = (await _readInt(_lockLevelKey) ?? 0) + 1;
    final shift = level > 8 ? 7 : level - 1;
    final exponentialSeconds = _initialLockSeconds * (1 << shift);
    final seconds = exponentialSeconds > _maximumLockSeconds
        ? _maximumLockSeconds
        : exponentialSeconds;
    final until = now.add(Duration(seconds: seconds)).millisecondsSinceEpoch;
    await secureStore.write(_failedAttemptsKey, '0');
    await secureStore.write(_lockLevelKey, level.toString());
    await secureStore.write(_lockedUntilKey, until.toString());
    return PinAttemptResult(
      PinAttemptStatus.locked,
      wait: Duration(seconds: seconds),
    );
  }

  Future<void> _resetLockout() async {
    await secureStore.write(_failedAttemptsKey, '0');
    await secureStore.write(_lockLevelKey, '0');
    await secureStore.delete(_lockedUntilKey);
  }

  Future<int?> _readInt(String key) async {
    final value = await secureStore.read(key);
    if (value == null) return null;
    final parsed = int.tryParse(value);
    if (parsed == null) {
      throw const PinLockException('Les données du verrou PIN sont invalides.');
    }
    return parsed;
  }
}

class PinLockException implements Exception {
  const PinLockException(this.message);

  final String message;
}
