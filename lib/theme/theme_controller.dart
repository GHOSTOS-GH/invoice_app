// lib/theme/theme_controller.dart
// Choix du thème (Système / Clair / Sombre), de l'accent et de la variante
// sombre. Clés persistées : theme_mode, theme_accent, theme_dark_variant.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);

  static final ThemeController instance = ThemeController._();

  /// Clés de persistance : ne jamais les renommer.
  static const String storageKey = 'theme_mode';
  static const String accentKey = 'theme_accent';
  static const String darkVariantKey = 'theme_dark_variant';

  Accent _accent = Accent.blue;
  DarkVariant _darkVariant = DarkVariant.normal;

  Accent get accent => _accent;
  DarkVariant get darkVariant => _darkVariant;

  static const Map<ThemeMode, String> _values = {
    ThemeMode.system: 'system',
    ThemeMode.light: 'light',
    ThemeMode.dark: 'dark',
  };

  /// Charge les choix enregistrés ; Système / Bleu / normal par défaut.
  Future<ThemeMode> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(storageKey);
    final mode = _values.entries
        .firstWhere(
          (entry) => entry.value == stored,
          orElse: () => const MapEntry(ThemeMode.system, 'system'),
        )
        .key;
    _accent = Accent.fromStorage(prefs.getString(accentKey));
    _darkVariant = DarkVariant.fromStorage(prefs.getString(darkVariantKey));
    value = mode;
    notifyListeners();
    return mode;
  }

  /// Enregistre puis applique le mode choisi.
  Future<void> setMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, _values[mode] ?? 'system');
    value = mode;
  }

  /// Enregistre puis applique l'accent choisi.
  Future<void> setAccent(Accent accent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(accentKey, accent.storageValue);
    _accent = accent;
    notifyListeners();
  }

  /// Enregistre puis applique la variante sombre.
  Future<void> setDarkVariant(DarkVariant variant) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(darkVariantKey, variant.storageValue);
    _darkVariant = variant;
    notifyListeners();
  }

  /// Libellé français du mode.
  static String labelOf(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Système';
      case ThemeMode.light:
        return 'Clair';
      case ThemeMode.dark:
        return 'Sombre';
    }
  }
}
