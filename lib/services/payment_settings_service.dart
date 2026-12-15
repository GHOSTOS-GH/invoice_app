// lib/services/payment_settings_service.dart
// Réglages des paiements (clé `payment_settings`), mis en cache et notifiés.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/payment.dart';
import '../utils/constants.dart';

class PaymentSettings {
  final bool trackNewInvoices;
  final Set<PaymentMethod> enabledMethods;
  final PaymentMethod defaultMethod;
  final String reminderTemplate;

  static const String defaultReminderTemplate =
      'Bonjour {client}, petit rappel : il reste {montant} FCFA à régler pour '
      '{nombre} facture(s) ({refs}). Merci de votre compréhension.';

  PaymentSettings({
    this.trackNewInvoices = true,
    Set<PaymentMethod>? enabledMethods,
    this.defaultMethod = PaymentMethod.especes,
    this.reminderTemplate = defaultReminderTemplate,
  }) : enabledMethods = Set<PaymentMethod>.unmodifiable(
          enabledMethods ?? PaymentMethod.values,
        );

  factory PaymentSettings.defaults() => PaymentSettings();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'trackNewInvoices': trackNewInvoices,
        'enabledMethods': enabledMethods.map((m) => m.name).toList(),
        'defaultMethod': defaultMethod.name,
        'reminderTemplate': reminderTemplate,
      };

  factory PaymentSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return PaymentSettings.defaults();
    final enabled = <PaymentMethod>{};
    final rawMethods = json['enabledMethods'];
    if (rawMethods is List) {
      for (final raw in rawMethods) {
        if (raw is! String) continue;
        for (final method in PaymentMethod.values) {
          if (method.name == raw) enabled.add(method);
        }
      }
    } else {
      enabled.addAll(PaymentMethod.values);
    }
    if (enabled.isEmpty) enabled.addAll(PaymentMethod.values);
    final rawDefault = json['defaultMethod'];
    var defaultMethod = rawDefault is String
        ? PaymentMethod.fromName(rawDefault)
        : PaymentMethod.especes;
    if (!enabled.contains(defaultMethod)) {
      defaultMethod = enabled.first;
    }
    final rawTemplate = json['reminderTemplate'];
    return PaymentSettings(
      trackNewInvoices: json['trackNewInvoices'] is bool
          ? json['trackNewInvoices'] as bool
          : true,
      enabledMethods: enabled,
      defaultMethod: defaultMethod,
      reminderTemplate: rawTemplate is String && rawTemplate.trim().isNotEmpty
          ? rawTemplate
          : defaultReminderTemplate,
    );
  }

  PaymentSettings copyWith({
    bool? trackNewInvoices,
    Set<PaymentMethod>? enabledMethods,
    PaymentMethod? defaultMethod,
    String? reminderTemplate,
  }) =>
      PaymentSettings(
        trackNewInvoices: trackNewInvoices ?? this.trackNewInvoices,
        enabledMethods: enabledMethods ?? this.enabledMethods,
        defaultMethod: defaultMethod ?? this.defaultMethod,
        reminderTemplate: reminderTemplate ?? this.reminderTemplate,
      );

  @override
  bool operator ==(Object other) =>
      other is PaymentSettings &&
      other.trackNewInvoices == trackNewInvoices &&
      setEquals(other.enabledMethods, enabledMethods) &&
      other.defaultMethod == defaultMethod &&
      other.reminderTemplate == reminderTemplate;

  @override
  int get hashCode => Object.hash(
        trackNewInvoices,
        Object.hashAllUnordered(enabledMethods),
        defaultMethod,
        reminderTemplate,
      );
}

class PaymentSettingsService extends ChangeNotifier {
  PaymentSettingsService._();

  static final PaymentSettingsService instance = PaymentSettingsService._();

  PaymentSettings _settings = PaymentSettings.defaults();
  bool _loaded = false;

  PaymentSettings get settings => _settings;

  Future<PaymentSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Constants.paymentSettingsKey);
    PaymentSettings parsed;
    try {
      final decoded = raw == null ? null : jsonDecode(raw);
      parsed = PaymentSettings.fromJson(
        decoded is Map<String, dynamic> ? decoded : null,
      );
    } catch (error) {
      debugPrint('PaymentSettingsService : JSON illisible ($error)');
      parsed = PaymentSettings.defaults();
    }
    _settings = parsed;
    _loaded = true;
    notifyListeners();
    return parsed;
  }

  Future<void> saveSettings(PaymentSettings settings) async {
    _settings = settings;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      Constants.paymentSettingsKey,
      jsonEncode(settings.toJson()),
    );
    notifyListeners();
  }

  bool get isLoaded => _loaded;

  @visibleForTesting
  void resetForTests() {
    _settings = PaymentSettings.defaults();
    _loaded = false;
  }
}
