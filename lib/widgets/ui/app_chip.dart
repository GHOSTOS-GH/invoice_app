// lib/widgets/ui/app_chip.dart
// Puce sélectionnable commune (48 dp), avec icône et compteur optionnels.

import 'package:flutter/material.dart';

import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_colors.dart';

class AppChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;
  final int? count;
  final bool compact;

  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onSelected,
    this.icon,
    this.count,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // En clair, primaryStrong garde un contraste AA sur le fond teinté de la
    // puce sélectionnée ; en sombre, primary est déjà assez lumineux.
    final selectedForeground =
        Theme.of(context).brightness == Brightness.light
            ? colors.primaryStrong
            : colors.primary;
    final foreground = selected ? selectedForeground : colors.textBody;
    final background = selected
        ? colors.primary.withValues(alpha: 0.12)
        : colors.surface;
    final side = selected ? colors.primary : colors.border;

    final content = Container(
      constraints: const BoxConstraints(minHeight: kMinTapTarget),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.md : AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: side, width: selected ? 1.5 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: foreground),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? colors.primary
                    : colors.surfaceAlt,
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                '$count',
                style: textTheme.labelSmall?.copyWith(
                  color: selected ? colors.onPrimary : colors.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final tappable = onSelected == null
        ? content
        : InkWell(
            onTap: () => onSelected!(!selected),
            borderRadius: AppRadius.pillAll,
            child: content,
          );
    return Semantics(
      button: onSelected != null,
      selected: selected,
      label: '$label${count != null ? ', $count' : ''}',
      excludeSemantics: true,
      child: tappable,
    );
  }
}
