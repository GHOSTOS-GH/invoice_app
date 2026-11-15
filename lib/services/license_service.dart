import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/services.dart';
import 'package:license_core/license_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef DeviceIdentifierProvider = Future<String> Function();
typedef DeviceIdentityProvider = Future<DeviceIdentity> Function();
typedef PreferencesProvider = Future<SharedPreferences> Function();

class DeviceIdentity {
  const DeviceIdentity({
    required this.identifier,
    required this.deviceBound,
  });

  final String identifier;
  final bool deviceBound;
}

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
    this.activatedAt,
    this.deviceBound = true,
  });

  final RequestCode requestCode;
  final bool isLicensed;
  final bool isConfigured;
  final String? configurationError;
  final DateTime? activatedAt;
  final bool deviceBound;
}

class LicenseService {
  LicenseService({
    DeviceIdentifierProvider? deviceIdentifierProvider,
    DeviceIdentityProvider? deviceIdentityProvider,
    PreferencesProvider? preferencesProvider,
    String publicKey = _configuredPublicKey,
    bool? isReleaseBuild,
    DateTime Function()? clock,
  })  : _deviceIdentifierProvider = deviceIdentifierProvider,
        _deviceIdentityProvider = deviceIdentityProvider,
        _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance,
        _publicKey = publicKey,
        _isReleaseBuild = isReleaseBuild ?? kReleaseMode,
        _clock = clock ?? DateTime.now;

  static const String _configuredPublicKey =
      String.fromEnvironment('LICENSE_PUBLIC_KEY');
  static const MethodChannel _channel = MethodChannel('invoice_app/license');
  static const String activationKeyPreference = 'license_key';
  static const String activationDatePreference = 'license_activated_at_ms';
  static const String fallbackDeviceIdPreference = 'license_device_identifier';
  static const String _legacyActivationKey = 'license_activation_key';
  static const String _invalidAndroidId = '9774d56d682e549c';

  final DeviceIdentifierProvider? _deviceIdentifierProvider;
  final DeviceIdentityProvider? _deviceIdentityProvider;
  final PreferencesProvider _preferencesProvider;
  final String _publicKey;
  final bool _isReleaseBuild;
  final DateTime Function() _clock;

  Future<LicenseSnapshot> load() async {
    final identity = await _deviceIdentity();
    final requestCode = await RequestCode.fromDeviceId(identity.identifier);
    final publicKey = _decodePublicKey();
    final prefs = await _preferencesProvider();
    final savedKey = prefs.getString(activationKeyPreference) ??
        prefs.getString(_legacyActivationKey);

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

    final activatedAtMillis = prefs.getInt(activationDatePreference);
    return LicenseSnapshot(
      requestCode: requestCode,
      isLicensed: isLicensed,
      isConfigured: publicKey.key != null,
      configurationError: publicKey.error,
      activatedAt: activatedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(activatedAtMillis),
      deviceBound: identity.deviceBound,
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

    final prefs = await _preferencesProvider();
    await prefs.setString(activationKeyPreference, activationKey.value);
    await prefs.setInt(
      activationDatePreference,
      _clock().millisecondsSinceEpoch,
    );
    return LicenseActivationResult.activated;
  }

  Future<DeviceIdentity> _deviceIdentity() async {
    final injectedIdentityProvider = _deviceIdentityProvider;
    if (injectedIdentityProvider != null) {
      return injectedIdentityProvider();
    }

    final injectedIdentifierProvider = _deviceIdentifierProvider;
    if (injectedIdentifierProvider != null) {
      final identifier = await injectedIdentifierProvider();
      if (identifier.trim().isNotEmpty && identifier != _invalidAndroidId) {
        return DeviceIdentity(identifier: identifier, deviceBound: true);
      }
    }

    if (injectedIdentifierProvider == null && Platform.isAndroid) {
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
      if (identifier != null &&
          identifier.trim().isNotEmpty &&
          identifier != _invalidAndroidId) {
        return DeviceIdentity(identifier: identifier, deviceBound: true);
      }
    }

    final prefs = await _preferencesProvider();
    final existing = prefs.getString(fallbackDeviceIdPreference);
    if (existing != null && existing.isNotEmpty) {
      return DeviceIdentity(identifier: existing, deviceBound: false);
    }

    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final identifier = base64UrlEncode(bytes).replaceAll('=', '');
    await prefs.setString(fallbackDeviceIdPreference, identifier);
    return DeviceIdentity(identifier: identifier, deviceBound: false);
  }

  ({List<int>? key, String? error}) _decodePublicKey() {
    final configuredKey = _publicKey.trim();
    if (configuredKey.toUpperCase() == 'TEST_ONLY_NOT_FOR_SALE') {
      return (
        key: null,
        error:
            'Cette édition utilise une clé de test et ne peut pas être vendue.',
      );
    }

    if (configuredKey.isEmpty) {
      return (
        key: null,
        error: _isReleaseBuild
            ? 'LICENSE_PUBLIC_KEY est vide dans ce build de publication. '
                'Cette édition ne peut pas être vendue.'
            : 'Cette édition client n’est pas configurée pour l’activation.',
      );
    }

    try {
      final bytes = CrockfordBase32.decode(configuredKey);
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
