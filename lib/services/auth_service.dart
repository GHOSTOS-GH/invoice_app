// lib/services/auth_service.dart
// Gestion de l'authentification admin avec persistance journalière.
// Les identifiants de Constants sont la valeur par défaut ; des identifiants
// personnalisés (sel + hash SHA-256) les remplacent s'ils existent.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/edition.dart';
import '../utils/constants.dart';
import 'biometric_auth_service.dart';

/// Résultat des opérations de protection par identifiants.
enum CredentialChangeResult {
  success,
  wrongCurrentPassword,
  invalidFormat,
  passwordAlreadyEnabled,
  passwordNotEnabled,
}

class AuthService {
  AuthService({Edition? edition, BiometricAuthService? biometrics})
      : _edition = edition ?? Edition.current,
        _biometrics = biometrics ?? BiometricAuthService();

  static const String _lastLoginDateKey = Constants.lastLoginDateKey;
  static const String _usernameKey = 'auth_username';
  static const String _saltKey = 'auth_salt';
  static const String _hashKey = 'auth_hash';
  static const String _clientPasswordEnabledKey = 'client_password_enabled';

  final Edition _edition;
  final BiometricAuthService _biometrics;

  BiometricAuthService get biometrics => _biometrics;

  Future<bool> isBiometricAvailable() => _biometrics.isBiometricAvailable();

  Future<bool> isBiometricUnlockEnabled() => _biometrics.isUnlockEnabled();

  Future<bool> setBiometricUnlockEnabled(bool enabled) =>
      _biometrics.setUnlockEnabled(enabled);

  /// Débloque la session du jour par empreinte, exactement comme la saisie
  /// du code. Renvoie false (sans bloquer) si le réglage est désactivé, si le
  /// capteur est indisponible, si l'utilisateur annule ou si l'empreinte
  /// échoue : l'écran de connexion reste alors utilisable avec le code.
  Future<BiometricAuthOutcome> unlockWithBiometrics() async {
    if (!await isPasswordEnabled) return BiometricAuthOutcome.disabled;
    if (!await _biometrics.isUnlockEnabled()) {
      return BiometricAuthOutcome.disabled;
    }
    if (!await _biometrics.isBiometricAvailable()) {
      return BiometricAuthOutcome.unavailable;
    }
    final outcome = await _biometrics.authenticate();
    if (outcome != BiometricAuthOutcome.success) return outcome;
    // Le réglage ou la protection ont pu changer pendant l'invite système.
    if (!await isPasswordEnabled) return BiometricAuthOutcome.disabled;
    if (!await _biometrics.isUnlockEnabled()) {
      return BiometricAuthOutcome.disabled;
    }
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    await prefs.setString(_lastLoginDateKey, today);
    return BiometricAuthOutcome.success;
  }

  Future<bool> get isPasswordEnabled async {
    if (!_edition.isClient) return true;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_clientPasswordEnabledKey) ?? false;
  }

  // Vérifie si l'utilisateur est déjà authentifié aujourd'hui
  Future<bool> isAuthenticatedToday() async {
    if (_edition.isClient && !await isPasswordEnabled) return true;
    final prefs = await SharedPreferences.getInstance();
    final lastLogin = prefs.getString(_lastLoginDateKey);
    if (lastLogin == null) return false;

    final today = DateTime.now().toIso8601String().split('T')[0]; // YYYY-MM-DD
    return lastLogin == today;
  }

  // Tente de se connecter avec les identifiants admin (personnalisés ou
  // ceux de Constants).
  Future<bool> login(String username, String password) async {
    if (_edition.isClient && !await isPasswordEnabled) return false;
    final valid = await _verify(username, password);
    if (!valid) return false;

    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T')[0];
    await prefs.setString(_lastLoginDateKey, today);
    return true;
  }

  /// Change l'identifiant et le code admin après vérification du code actuel.
  ///
  /// L'identifiant doit faire 3 à 20 caractères sans espace de bord, le code
  /// 4 à 12 caractères. Le code n'est jamais stocké en clair.
  Future<CredentialChangeResult> changeCredentials({
    required String currentPassword,
    required String newUsername,
    required String newPassword,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (_edition.isClient &&
        !(prefs.getBool(_clientPasswordEnabledKey) ?? false)) {
      return CredentialChangeResult.passwordNotEnabled;
    }
    final currentUsername =
        prefs.getString(_usernameKey) ?? Constants.adminUsername;

    if (!await _verify(currentUsername, currentPassword)) {
      return CredentialChangeResult.wrongCurrentPassword;
    }

    final username = newUsername.trim();
    final usernameValid = username == newUsername &&
        username.length >= 3 &&
        username.length <= 20;
    final passwordValid = newPassword.length >= 4 && newPassword.length <= 12;
    if (!usernameValid || !passwordValid) {
      return CredentialChangeResult.invalidFormat;
    }

    final salt = _generateSalt();
    await prefs.setString(_usernameKey, username);
    await prefs.setString(_saltKey, salt);
    await prefs.setString(_hashKey, _hash(salt, newPassword));
    return CredentialChangeResult.success;
  }

  /// Active une protection quotidienne dans l'édition client.
  Future<CredentialChangeResult> enablePassword(
    String username,
    String code,
  ) async {
    if (!_edition.isClient) {
      return CredentialChangeResult.passwordAlreadyEnabled;
    }

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_clientPasswordEnabledKey) ?? false) {
      return CredentialChangeResult.passwordAlreadyEnabled;
    }

    final normalizedUsername = username.trim();
    if (!_validCredentials(normalizedUsername, username, code)) {
      return CredentialChangeResult.invalidFormat;
    }

    final salt = _generateSalt();
    await prefs.setString(_usernameKey, normalizedUsername);
    await prefs.setString(_saltKey, salt);
    await prefs.setString(_hashKey, _hash(salt, code));
    await prefs.setBool(_clientPasswordEnabledKey, true);
    await prefs.remove(_lastLoginDateKey);
    return CredentialChangeResult.success;
  }

  /// Désactive la protection client uniquement après validation du code actuel.
  Future<CredentialChangeResult> disablePassword(String currentCode) async {
    if (!_edition.isClient) {
      return CredentialChangeResult.passwordNotEnabled;
    }

    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_clientPasswordEnabledKey) ?? false)) {
      return CredentialChangeResult.passwordNotEnabled;
    }

    final currentUsername = prefs.getString(_usernameKey);
    if (currentUsername == null ||
        !await _verify(currentUsername, currentCode)) {
      return CredentialChangeResult.wrongCurrentPassword;
    }

    await prefs.remove(_clientPasswordEnabledKey);
    await prefs.remove(_usernameKey);
    await prefs.remove(_saltKey);
    await prefs.remove(_hashKey);
    await prefs.remove(_lastLoginDateKey);
    return CredentialChangeResult.success;
  }

  // Déconnexion manuelle (optionnelle)
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastLoginDateKey);
  }

  Future<bool> _verify(String username, String password) async {
    final prefs = await SharedPreferences.getInstance();
    if (_edition.isClient &&
        !(prefs.getBool(_clientPasswordEnabledKey) ?? false)) {
      return false;
    }
    final storedUsername = prefs.getString(_usernameKey);
    final salt = prefs.getString(_saltKey);
    final hash = prefs.getString(_hashKey);

    // L'édition admin conserve ses identifiants historiques par défaut.
    if (storedUsername == null || salt == null || hash == null) {
      return !_edition.isClient &&
          username == Constants.adminUsername &&
          password == Constants.adminPassword;
    }

    if (username != storedUsername) return false;
    return _hash(salt, password) == hash;
  }

  static bool _validCredentials(
    String normalizedUsername,
    String username,
    String password,
  ) {
    final usernameValid = normalizedUsername == username &&
        normalizedUsername.length >= 3 &&
        normalizedUsername.length <= 20;
    final passwordValid = password.length >= 4 && password.length <= 12;
    return usernameValid && passwordValid;
  }

  static String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt$password')).toString();

  static String _generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }
}
