// lib/widgets/ui/sticky_total_bar.dart

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../motion/motion.dart';

/// Barre fixe de bas d'écran : total à payer, nombre d'articles et action
/// principale en pleine largeur.
class StickyTotalBar extends StatelessWidget {
  final int total;
  final int itemCount;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onAddItem;
  final bool isLoading;
  final Widget? secondary;

  /// Nombre d'articles à prix provisoire (« Prix à confirmer »).
  final int provisionalCount;

  const StickyTotalBar({
    super.key,
    required this.total,
    required this.itemCount,
    required this.actionLabel,
    required this.onAction,
    this.onAddItem,
    this.actionIcon = Icons.check_circle_outline,
    this.isLoading = false,
    this.secondary,
    this.provisionalCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final articles = '$itemCount article${itemCount > 1 ? 's' : ''}';

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total à payer',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AnimatedAmount(
                          amount: total,
                          size: AmountVisualSize.large,
                          style: AppTypography.withTabular(
                            textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        articles,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      if (provisionalCount > 0) ...[
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.warning.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$provisionalCount prix à confirmer',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              if (secondary != null) ...[
                const SizedBox(height: AppSpacing.md),
                secondary!,
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (onAddItem != null) ...[
                    IconButton.filled(
                      onPressed: isLoading ? null : onAddItem,
                      tooltip: 'Ajouter un article à la facture',
                      icon: const Icon(Icons.add),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(52, 52),
                        shape: const CircleBorder(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isLoading ? null : onAction,
                      icon: isLoading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onPrimary,
                              ),
                            )
                          : Icon(actionIcon, size: 20),
                      label: Text(
                        isLoading ? 'Enregistrement...' : actionLabel,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
