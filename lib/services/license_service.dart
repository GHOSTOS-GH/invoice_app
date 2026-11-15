import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef DeviceIdentifierProvider = Future<String> Function();

enum LicenseActivationResult {
  activated,
  configurationMissing,
  invalidFormat,
  invalidSignature,
}

class LicenseIdentityException implements Exception {
  const LicenseIdentityException(this.message);

  final String message;
}

class LicenseSnapshot {
  const LicenseSnapshot({
    required this.requestCode,
    required this.isLicensed,
    required this.isConfigured,
    this.configurationError,
  });

  final RequestCode requestCode;
  final bool isLicensed;
  final bool isConfigured;
  final String? configurationError;
}

class LicenseService {
  LicenseService({
    DeviceIdentifierProvider? deviceIdentifierProvider,
    String publicKey = _configuredPublicKey,
  })  : _deviceIdentifierProvider = deviceIdentifierProvider,
        _publicKey = publicKey;

  static const String _configuredPublicKey =
      String.fromEnvironment('LICENSE_PUBLIC_KEY');
  static const MethodChannel _channel = MethodChannel('invoice_app/license');
  static const String _activationKey = 'license_activation_key';
  static const String _fallbackDeviceIdKey = 'license_device_identifier';

  final DeviceIdentifierProvider? _deviceIdentifierProvider;
  final String _publicKey;

  Future<LicenseSnapshot> load() async {
    final deviceId = await _deviceIdentifier();
    final requestCode = await RequestCode.fromDeviceId(deviceId);
    final publicKey = _decodePublicKey();
    final prefs = await SharedPreferences.getInstance();
    final savedKey = prefs.getString(_activationKey);

    var isLicensed = false;
    if (publicKey.key != null && savedKey != null) {
      try {
        isLicensed = await LicenseVerifier(publicKey.key!).verify(
          requestCode,
          ActivationKey.parse(savedKey),
        );
      } on FormatException {
        isLicensed = false;
      }
    }

    return LicenseSnapshot(
      requestCode: requestCode,
      isLicensed: isLicensed,
      isConfigured: publicKey.key != null,
      configurationError: publicKey.error,
    );
  }

  Future<LicenseActivationResult> activate(String input) async {
    final publicKey = _decodePublicKey();
    if (publicKey.key == null) {
      return LicenseActivationResult.configurationMissing;
    }

    final ActivationKey activationKey;
    try {
      activationKey = ActivationKey.parse(input);
    } on FormatException {
      return LicenseActivationResult.invalidFormat;
    }

    final snapshot = await load();
    final isValid = await LicenseVerifier(publicKey.key!).verify(
      snapshot.requestCode,
      activationKey,
    );
    if (!isValid) return LicenseActivationResult.invalidSignature;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activationKey, activationKey.value);
    return LicenseActivationResult.activated;
  }

  Future<String> _deviceIdentifier() async {
    final injectedProvider = _deviceIdentifierProvider;
    if (injectedProvider != null) return injectedProvider();

    if (Platform.isAndroid) {
      final String? identifier;
      try {
        identifier = await _channel.invokeMethod<String>('getDeviceId');
      } on PlatformException catch (error) {
        throw LicenseIdentityException(
          'Impossible de lire l’identifiant Android : ${error.message}',
        );
      } on MissingPluginException {
        throw const LicenseIdentityException(
          'Le canal d’identification Android est indisponible.',
        );
      }
      if (identifier == null || identifier.trim().isEmpty) {
        throw const LicenseIdentityException(
          'Android n’a pas fourni d’identifiant d’appareil.',
        );
      }
      return identifier;
    }

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_fallbackDeviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final identifier = base64UrlEncode(bytes);
    await prefs.setString(_fallbackDeviceIdKey, identifier);
    return identifier;
  }

  ({List<int>? key, String? error}) _decodePublicKey() {
    if (_publicKey.trim().isEmpty) {
      return (
        key: null,
        error: 'Cette édition client n’est pas configurée pour l’activation.',
      );
    }

    try {
      final bytes = CrockfordBase32.decode(_publicKey);
      if (bytes.length != 32) {
        return (
          key: null,
          error: 'La clé publique doit contenir 32 octets.',
        );
      }
      return (key: bytes, error: null);
    } on FormatException catch (error) {
      return (
        key: null,
        error: 'La clé publique de licence est invalide : ${error.message}',
      );
    }
  }
}
