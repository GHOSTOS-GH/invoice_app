// lib/widgets/floating_pill_nav.dart
// Barre de navigation flottante en pilule : Accueil, Historique, « + »
// central, Stats, Réglages.

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_elevation.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Hauteur visuelle de la pilule (sans marge basse ni SafeArea).
const double kFloatingNavBarHeight = 70;
const double kFloatingNavBottomMargin = 12;
const double kFloatingNavTopGap = 16;

/// Espace à réserver sous le dernier élément d'une liste pour que la barre
/// flottante (et sa SafeArea) ne recouvre jamais le contenu.
const double kFloatingNavBottomInset =
    kFloatingNavBarHeight + kFloatingNavBottomMargin + kFloatingNavTopGap;

double floatingNavBottomInset(BuildContext context) =>
    kFloatingNavBarHeight +
    kFloatingNavBottomMargin +
    kFloatingNavTopGap +
    MediaQuery.paddingOf(context).bottom;

class FloatingPillNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onNewInvoice;

  /// Rétractée pendant un défilement vers le bas ; réapparaît au défilement
  /// vers le haut ou à l'arrêt.
  final bool retracted;

  const FloatingPillNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onNewInvoice,
    this.retracted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return AnimatedSlide(
      offset: retracted ? const Offset(0, 0.32) : Offset.zero,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Semantics(
        container: true,
        label: 'Navigation principale',
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: AppRadius.pillAll,
                border: Border.all(color: colors.border),
                boxShadow: AppElevation.level2(colors.shadow),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: _NavItem(
                      label: 'Accueil',
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home_rounded,
                      selected: selectedIndex == 0,
                      onTap: () => onDestinationSelected(0),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      label: 'Historique',
                      icon: Icons.history_outlined,
                      selectedIcon: Icons.history_rounded,
                      selected: selectedIndex == 1,
                      onTap: () => onDestinationSelected(1),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      button: true,
                      label: 'Nouvelle facture',
                      child: Tooltip(
                        message: 'Nouvelle facture',
                        child: Material(
                          color: colors.primary,
                          shape: const CircleBorder(),
                          elevation: 0,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onNewInvoice,
                            child: Container(
                              width: 54,
                              height: 54,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [colors.heroStart, colors.heroEnd],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: AppElevation.level1(colors.shadow),
                              ),
                              child: Icon(
                                Icons.add,
                                color: colors.onPrimary,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      label: 'Stats',
                      icon: Icons.bar_chart_outlined,
                      selectedIcon: Icons.bar_chart_rounded,
                      selected: selectedIndex == 2,
                      onTap: () => onDestinationSelected(2),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      label: 'Réglages',
                      icon: Icons.settings_outlined,
                      selectedIcon: Icons.settings_rounded,
                      selected: selectedIndex == 3,
                      onTap: () => onDestinationSelected(3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? selectedIcon : icon,
                  size: 22,
                  color: selected ? colors.primary : colors.textMuted,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 12,
                      color: selected ? colors.primary : colors.textMuted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
