// lib/services/biometric_auth_service.dart
// Déverrouillage biométrique : disponibilité réelle du capteur, réglage
// persistant et authentification. Ne remplace jamais le hachage du code :
// il ne fait qu'ouvrir la session du jour.

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';

enum BiometricAuthOutcome {
  success,
  failed,
  cancelled,
  unavailable,
  disabled,
  error,
}

/// Abstraction du plugin pour rendre les tests déterministes.
abstract class BiometricAuthenticator {
  Future<bool> isAvailable();
  Future<BiometricAuthOutcome> authenticate();
}

class LocalAuthBiometricAuthenticator implements BiometricAuthenticator {
  LocalAuthBiometricAuthenticator({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      if (!await _auth.canCheckBiometrics) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<BiometricAuthOutcome> authenticate() async {
    try {
      if (!await isAvailable()) return BiometricAuthOutcome.unavailable;
      final ok = await _auth.authenticate(
        localizedReason: 'Déverrouillez pour accéder à votre application',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      return ok
          ? BiometricAuthOutcome.success
          : BiometricAuthOutcome.failed;
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.userRequestedFallback =>
          BiometricAuthOutcome.cancelled,
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable ||
        LocalAuthExceptionCode.uiUnavailable =>
          BiometricAuthOutcome.unavailable,
        _ => BiometricAuthOutcome.error,
      };
    } on PlatformException {
      return BiometricAuthOutcome.error;
    } on MissingPluginException {
      return BiometricAuthOutcome.unavailable;
    }
  }
}

class BiometricAuthService {
  BiometricAuthService({BiometricAuthenticator? authenticator})
      : _authenticator = authenticator ?? LocalAuthBiometricAuthenticator();

  static const String unlockEnabledKey = Constants.biometricUnlockKey;

  final BiometricAuthenticator _authenticator;

  /// Vrai uniquement si le capteur existe ET qu'une empreinte est activée.
  Future<bool> isBiometricAvailable() => _authenticator.isAvailable();

  Future<bool> isUnlockEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(unlockEnabledKey) ?? false;
  }

  /// Active ou désactive le réglage. Refuse l'activation si le capteur
  /// n'est pas disponible ; la désactivation reste toujours possible.
  Future<bool> setUnlockEnabled(bool enabled) async {
    if (enabled && !await isBiometricAvailable()) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(unlockEnabledKey, enabled);
    return true;
  }

  Future<BiometricAuthOutcome> authenticate() => _authenticator.authenticate();
}
