// lib/widgets/ui/app_card.dart

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

enum AppCardVariant { flat, raised, hero }

/// Carte de surface standard : variantes plate, surélevée ou héros.
///
/// Le fond est porté par un [Material] : les [ListTile] et effets d'encre
/// qu'elle contient peignent ainsi correctement leur fond et leurs ondulations.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final BorderSide? border;
  final double radius;
  final AppCardVariant variant;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.onTap,
    this.color,
    this.border,
    this.radius = AppRadius.lg,
    this.variant = AppCardVariant.flat,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isHero = variant == AppCardVariant.hero;
    final isRaised = variant == AppCardVariant.raised;
    final content = Padding(padding: padding, child: child);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border ??
          (isHero
              ? BorderSide.none
              : BorderSide(color: colors.border)),
    );

    Widget card = Material(
      color: color ??
          (isHero
              ? colors.heroStart
              : isRaised
                  ? colors.surfaceRaised
                  : colors.surface),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              splashColor: colors.primary.withValues(alpha: 0.06),
              highlightColor: colors.primary.withValues(alpha: 0.04),
              child: content,
            ),
    );

    if (isHero) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.heroStart, colors.heroEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: AppElevation.level2(colors.shadow),
        ),
        child: card,
      );
      card = DefaultTextStyle.merge(
        style: TextStyle(color: colors.onPrimary),
        child: IconTheme.merge(
          data: IconThemeData(color: colors.onPrimary),
          child: card,
        ),
      );
    } else if (isRaised) {
      card = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: AppElevation.level1(colors.shadow),
        ),
        child: card,
      );
    }

    return Padding(padding: margin ?? EdgeInsets.zero, child: card);
  }
}
