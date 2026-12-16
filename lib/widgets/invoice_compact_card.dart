// lib/widgets/invoice_compact_card.dart
// Carte compacte de facture, partagée entre l'Accueil et l'Historique.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/invoice.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'motion/motion.dart';
import 'payment_status_badge.dart';
import 'ui/ui.dart';

class InvoiceCompactCard extends StatelessWidget {
  final Invoice invoice;
  final VoidCallback? onTap;
  final bool selected;
  final bool selectionMode;
  final bool highlighted;
  final bool animateAmount;
  final int? cascadeIndex;
  final bool enableHero;

  const InvoiceCompactCard({
    super.key,
    required this.invoice,
    this.onTap,
    this.selected = false,
    this.selectionMode = false,
    this.highlighted = false,
    this.animateAmount = false,
    this.cascadeIndex,
    this.enableHero = false,
  });

  static String formatDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Aujourd\'hui';
    if (diff == 1) return 'Hier';
    return DateFormat('dd MMM yyyy', 'fr_FR').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final articleCount = invoice.items.length;
    final provisionalCount =
        invoice.items.where((item) => item.isProvisional).length;

    final content = AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      color: selected ? colors.primary.withValues(alpha: 0.06) : null,
      border: (selected || highlighted)
          ? BorderSide(
              color: colors.primary,
              width: highlighted ? 2 : 1.4,
            )
          : null,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (selectionMode) ...[
                Checkbox(
                  value: selected,
                  onChanged: (_) => onTap?.call(),
                  activeColor: colors.primary,
                ),
                const SizedBox(width: AppSpacing.xs),
              ] else ...[
                if (enableHero)
                  Hero(
                    tag: 'invoice-icon-${invoice.id}',
                    child: ClientAvatar(name: invoice.clientName),
                  )
                else
                  ClientAvatar(name: invoice.clientName),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.textStrong,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.calendar_today,
                            size: 11, color: colors.textMuted),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            formatDate(invoice.createdAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'Réf. ${invoice.id.length > 6 ? invoice.id.substring(invoice.id.length - 6) : invoice.id}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: animateAmount
                    ? AnimatedAmount(
                        amount: invoice.payableTotal,
                        size: AmountVisualSize.medium,
                        style: AppTypography.withTabular(
                          textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ).copyWith(color: colors.textStrong),
                      )
                    : AmountText(
                        invoice.payableTotal,
                        size: AmountSize.medium,
                        color: colors.textStrong,
                      ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$articleCount article${articleCount == 1 ? '' : 's'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  StatusBadge(status: invoice.status, compact: true),
                  if (invoice.isPaymentTracked) ...[
                    const SizedBox(height: AppSpacing.xs),
                    PaymentStatusBadge(invoice: invoice, compact: true),
                  ],
                  if (provisionalCount > 0) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$provisionalCount prix à confirmer',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );

    if (cascadeIndex == null) return content;
    return FadeSlideIn(index: cascadeIndex!, child: content);
  }
}
