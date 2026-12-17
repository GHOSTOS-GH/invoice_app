// lib/theme/app_colors.dart
// Palette unique de l'application. Aucune couleur en dur ne doit exister
// ailleurs que dans lib/theme/.

import 'package:flutter/material.dart';

import '../models/invoice.dart';

/// Accent choisi par l'utilisateur (clé `theme_accent`).
enum Accent {
  blue('blue', 'Bleu'),
  green('green', 'Vert'),
  violet('violet', 'Violet'),
  orange('orange', 'Orange'),
  rose('rose', 'Rose'),
  slate('slate', 'Ardoise');

  final String storageValue;
  final String label;
  const Accent(this.storageValue, this.label);

  static Accent fromStorage(String? value) => Accent.values.firstWhere(
        (accent) => accent.storageValue == value,
        orElse: () => Accent.blue,
      );

  /// Couleur de la pastille de sélection (clair ou sombre).
  Color swatch(Brightness brightness) =>
      brightness == Brightness.light ? _light.primary : _dark.primary;

  _AccentColors get _light {
    switch (this) {
      case Accent.blue:
        return const _AccentColors(
          Color(0xFF2563EB),
          Color(0xFF1D4ED8),
          Color(0xFFFFFFFF),
        );
      case Accent.green:
        return const _AccentColors(
          Color(0xFF15803D),
          Color(0xFF166534),
          Color(0xFFFFFFFF),
        );
      case Accent.violet:
        return const _AccentColors(
          Color(0xFF6D28D9),
          Color(0xFF5B21B6),
          Color(0xFFFFFFFF),
        );
      case Accent.orange:
        return const _AccentColors(
          Color(0xFFC2410C),
          Color(0xFF9A3412),
          Color(0xFFFFFFFF),
        );
      case Accent.rose:
        return const _AccentColors(
          Color(0xFFBE185D),
          Color(0xFF9D174D),
          Color(0xFFFFFFFF),
        );
      case Accent.slate:
        return const _AccentColors(
          Color(0xFF334155),
          Color(0xFF1E293B),
          Color(0xFFFFFFFF),
        );
    }
  }

  _AccentColors get _dark {
    switch (this) {
      case Accent.blue:
        return const _AccentColors(
          Color(0xFF60A5FA),
          Color(0xFF3B82F6),
          Color(0xFF0B1220),
        );
      case Accent.green:
        return const _AccentColors(
          Color(0xFF4ADE80),
          Color(0xFF22C55E),
          Color(0xFF052E16),
        );
      case Accent.violet:
        return const _AccentColors(
          Color(0xFFA78BFA),
          Color(0xFF8B5CF6),
          Color(0xFF0B0820),
        );
      case Accent.orange:
        return const _AccentColors(
          Color(0xFFFB923C),
          Color(0xFFF97316),
          Color(0xFF3B1300),
        );
      case Accent.rose:
        return const _AccentColors(
          Color(0xFFF9A8D4),
          Color(0xFFF472B6),
          Color(0xFF2D0A19),
        );
      case Accent.slate:
        return const _AccentColors(
          Color(0xFFCBD5E1),
          Color(0xFF94A3B8),
          Color(0xFF0F172A),
        );
    }
  }
}

class _AccentColors {
  final Color primary;
  final Color primaryStrong;
  final Color onPrimary;
  const _AccentColors(this.primary, this.primaryStrong, this.onPrimary);
}

/// Variante du thème sombre (clé `theme_dark_variant`).
enum DarkVariant {
  normal('normal', 'Sombre'),
  deep('profond', 'Sombre profond');

  final String storageValue;
  final String label;
  const DarkVariant(this.storageValue, this.label);

  static DarkVariant fromStorage(String? value) =>
      DarkVariant.values.firstWhere(
        (variant) => variant.storageValue == value,
        orElse: () => DarkVariant.normal,
      );
}

/// Couleurs d'un statut : texte lisible sur son fond (contraste AA garanti).
@immutable
class StatusPalette {
  final Color foreground;
  final Color background;

  const StatusPalette({required this.foreground, required this.background});
}

/// Extension de thème exposant tous les jetons de couleur de l'application.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color primary;
  final Color onPrimary;

  /// Variante foncée du primaire, utilisée pour les dégradés.
  final Color primaryStrong;

  /// Dégradé des cartes héros.
  final Color heroStart;
  final Color heroEnd;

  /// Fond général des écrans (sous les cartes).
  final Color canvas;

  /// Fond des cartes, barres et feuilles.
  final Color surface;

  /// Fond surélevé (barre flottante, feuilles).
  final Color surfaceRaised;

  /// Fond alternatif discret (champs, encarts, puces inactives).
  final Color surfaceAlt;

  /// Voile sombre (barrières des feuilles et dialogues).
  final Color overlay;

  final Color border;
  final Color textStrong;
  final Color textBody;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color shadow;

  /// Fonds doux des badges de paiement.
  final Color successSoft;
  final Color warningSoft;
  final Color dangerSoft;

  final StatusPalette statusEnCours;
  final StatusPalette statusEnLivraison;
  final StatusPalette statusLivree;
  final StatusPalette statusArchivee;

  const AppColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryStrong,
    required this.heroStart,
    required this.heroEnd,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceAlt,
    required this.overlay,
    required this.border,
    required this.textStrong,
    required this.textBody,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.shadow,
    required this.successSoft,
    required this.warningSoft,
    required this.dangerSoft,
    required this.statusEnCours,
    required this.statusEnLivraison,
    required this.statusLivree,
    required this.statusArchivee,
  });

  /// Palette claire à partir d'un accent.
  static AppColors lightFor(Accent accent) {
    final a = accent._light;
    return AppColors(
      primary: a.primary,
      onPrimary: a.onPrimary,
      primaryStrong: a.primaryStrong,
      heroStart: a.primary,
      heroEnd: a.primaryStrong,
      canvas: const Color(0xFFF8FAFC),
      surface: const Color(0xFFFFFFFF),
      surfaceRaised: const Color(0xFFFFFFFF),
      surfaceAlt: const Color(0xFFF1F5F9),
      overlay: const Color(0x1F0F172A),
      border: const Color(0xFFE2E8F0),
      textStrong: const Color(0xFF0F172A),
      textBody: const Color(0xFF475569),
      textMuted: const Color(0xFF64748B),
      success: const Color(0xFF15803D),
      warning: const Color(0xFFB45309),
      danger: const Color(0xFFB91C1C),
      info: a.primaryStrong,
      shadow: const Color(0x140F172A),
      successSoft: const Color(0xFFDCFCE7),
      warningSoft: const Color(0xFFFEF3C7),
      dangerSoft: const Color(0xFFFEE2E2),
      statusEnCours: StatusPalette(
        foreground: a.primaryStrong,
        background: Color.lerp(a.primary, const Color(0xFFFFFFFF), 0.88)!,
      ),
      statusEnLivraison: const StatusPalette(
        foreground: Color(0xFF92400E),
        background: Color(0xFFFEF3C7),
      ),
      statusLivree: const StatusPalette(
        foreground: Color(0xFF166534),
        background: Color(0xFFDCFCE7),
      ),
      statusArchivee: const StatusPalette(
        foreground: Color(0xFF475569),
        background: Color(0xFFE2E8F0),
      ),
    );
  }

  /// Palette sombre (normale ou profonde) à partir d'un accent.
  static AppColors darkFor(Accent accent, {DarkVariant variant = DarkVariant.normal}) {
    final a = accent._dark;
    final deep = variant == DarkVariant.deep;
    return AppColors(
      primary: a.primary,
      onPrimary: a.onPrimary,
      primaryStrong: a.primaryStrong,
      heroStart: a.primary,
      heroEnd: a.primaryStrong,
      canvas: deep ? const Color(0xFF04060B) : const Color(0xFF0B1220),
      surface: deep ? const Color(0xFF0B101A) : const Color(0xFF141C2B),
      surfaceRaised: deep ? const Color(0xFF141D2C) : const Color(0xFF1E2A3C),
      surfaceAlt: deep ? const Color(0xFF141C2B) : const Color(0xFF1E293B),
      overlay: deep ? const Color(0xB3000000) : const Color(0x99000000),
      border: deep ? const Color(0xFF232F42) : const Color(0xFF2A3646),
      textStrong: const Color(0xFFF1F5F9),
      textBody: const Color(0xFFCBD5E1),
      textMuted: const Color(0xFF94A3B8),
      success: const Color(0xFF4ADE80),
      warning: const Color(0xFFFBBF24),
      danger: const Color(0xFFF87171),
      info: a.primary,
      shadow: deep ? const Color(0xCC000000) : const Color(0x66000000),
      successSoft: deep ? const Color(0xFF0F3D26) : const Color(0xFF14532D),
      warningSoft: deep ? const Color(0xFF4A2A08) : const Color(0xFF78350F),
      dangerSoft: deep ? const Color(0xFF3B1212) : const Color(0xFF4C1717),
      statusEnCours: StatusPalette(
        foreground: a.primary,
        background: Color.lerp(a.primaryStrong, const Color(0xFF0B1220), 0.72)!,
      ),
      statusEnLivraison: const StatusPalette(
        foreground: Color(0xFFFDE68A),
        background: Color(0xFF78350F),
      ),
      statusLivree: const StatusPalette(
        foreground: Color(0xFFBBF7D0),
        background: Color(0xFF14532D),
      ),
      statusArchivee: const StatusPalette(
        foreground: Color(0xFFE2E8F0),
        background: Color(0xFF334155),
      ),
    );
  }

  /// Palette claire (contrastes ≥ AA sur fond blanc).
  static const AppColors light = AppColors(
    primary: Color(0xFF2563EB),
    onPrimary: Color(0xFFFFFFFF),
    primaryStrong: Color(0xFF1D4ED8),
    heroStart: Color(0xFF2563EB),
    heroEnd: Color(0xFF1D4ED8),
    canvas: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F5F9),
    overlay: Color(0x1F0F172A),
    border: Color(0xFFE2E8F0),
    textStrong: Color(0xFF0F172A),
    textBody: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    info: Color(0xFF1D4ED8),
    shadow: Color(0x140F172A),
    successSoft: Color(0xFFDCFCE7),
    warningSoft: Color(0xFFFEF3C7),
    dangerSoft: Color(0xFFFEE2E2),
    statusEnCours: StatusPalette(
      foreground: Color(0xFF1D4ED8),
      background: Color(0xFFDBEAFE),
    ),
    statusEnLivraison: StatusPalette(
      foreground: Color(0xFF92400E),
      background: Color(0xFFFEF3C7),
    ),
    statusLivree: StatusPalette(
      foreground: Color(0xFF166534),
      background: Color(0xFFDCFCE7),
    ),
    statusArchivee: StatusPalette(
      foreground: Color(0xFF475569),
      background: Color(0xFFE2E8F0),
    ),
  );

  /// Palette sombre (textes clairs sur surfaces profondes).
  static const AppColors dark = AppColors(
    primary: Color(0xFF60A5FA),
    onPrimary: Color(0xFF0B1220),
    primaryStrong: Color(0xFF3B82F6),
    heroStart: Color(0xFF60A5FA),
    heroEnd: Color(0xFF3B82F6),
    canvas: Color(0xFF0B1220),
    surface: Color(0xFF141C2B),
    surfaceRaised: Color(0xFF1E2A3C),
    surfaceAlt: Color(0xFF1E293B),
    overlay: Color(0x99000000),
    border: Color(0xFF2A3646),
    textStrong: Color(0xFFF1F5F9),
    textBody: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF93C5FD),
    shadow: Color(0x66000000),
    successSoft: Color(0xFF14532D),
    warningSoft: Color(0xFF78350F),
    dangerSoft: Color(0xFF4C1717),
    statusEnCours: StatusPalette(
      foreground: Color(0xFFBFDBFE),
      background: Color(0xFF1E3A8A),
    ),
    statusEnLivraison: StatusPalette(
      foreground: Color(0xFFFDE68A),
      background: Color(0xFF78350F),
    ),
    statusLivree: StatusPalette(
      foreground: Color(0xFFBBF7D0),
      background: Color(0xFF14532D),
    ),
    statusArchivee: StatusPalette(
      foreground: Color(0xFFE2E8F0),
      background: Color(0xFF334155),
    ),
  );

  /// Jetons du thème courant (repli sur la palette claire hors MaterialApp).
  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  StatusPalette statusOf(InvoiceStatus status) {
    switch (status) {
      case InvoiceStatus.enCours:
        return statusEnCours;
      case InvoiceStatus.enLivraison:
        return statusEnLivraison;
      case InvoiceStatus.livree:
        return statusLivree;
      case InvoiceStatus.archivee:
        return statusArchivee;
    }
  }

  @override
  AppColors copyWith({
    Color? primary,
    Color? onPrimary,
    Color? primaryStrong,
    Color? heroStart,
    Color? heroEnd,
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceAlt,
    Color? overlay,
    Color? border,
    Color? textStrong,
    Color? textBody,
    Color? textMuted,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? shadow,
    Color? successSoft,
    Color? warningSoft,
    Color? dangerSoft,
    StatusPalette? statusEnCours,
    StatusPalette? statusEnLivraison,
    StatusPalette? statusLivree,
    StatusPalette? statusArchivee,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryStrong: primaryStrong ?? this.primaryStrong,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      overlay: overlay ?? this.overlay,
      border: border ?? this.border,
      textStrong: textStrong ?? this.textStrong,
      textBody: textBody ?? this.textBody,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      shadow: shadow ?? this.shadow,
      successSoft: successSoft ?? this.successSoft,
      warningSoft: warningSoft ?? this.warningSoft,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      statusEnCours: statusEnCours ?? this.statusEnCours,
      statusEnLivraison: statusEnLivraison ?? this.statusEnLivraison,
      statusLivree: statusLivree ?? this.statusLivree,
      statusArchivee: statusArchivee ?? this.statusArchivee,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    StatusPalette mixStatus(StatusPalette a, StatusPalette b) => StatusPalette(
          foreground: mix(a.foreground, b.foreground),
          background: mix(a.background, b.background),
        );
    return AppColors(
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      primaryStrong: mix(primaryStrong, other.primaryStrong),
      heroStart: mix(heroStart, other.heroStart),
      heroEnd: mix(heroEnd, other.heroEnd),
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      overlay: mix(overlay, other.overlay),
      border: mix(border, other.border),
      textStrong: mix(textStrong, other.textStrong),
      textBody: mix(textBody, other.textBody),
      textMuted: mix(textMuted, other.textMuted),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
      info: mix(info, other.info),
      shadow: mix(shadow, other.shadow),
      successSoft: mix(successSoft, other.successSoft),
      warningSoft: mix(warningSoft, other.warningSoft),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      statusEnCours: mixStatus(statusEnCours, other.statusEnCours),
      statusEnLivraison:
          mixStatus(statusEnLivraison, other.statusEnLivraison),
      statusLivree: mixStatus(statusLivree, other.statusLivree),
      statusArchivee: mixStatus(statusArchivee, other.statusArchivee),
    );
  }
}

/// Couleurs du statut [status] pour le thème courant.
StatusPalette statusStyle(BuildContext context, InvoiceStatus status) =>
    AppColors.of(context).statusOf(status);

/// Couleurs fixes du papier (aperçu du reçu) : un ticket reste blanc avec une
/// encre noire, quel que soit le thème de l'application.
abstract final class PaperColors {
  static const Color sheet = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF000000);
  static const Color rule = Color(0xFFE2E8F0);
  static const Color backdrop = Color(0xFFE2E8F0);
}
