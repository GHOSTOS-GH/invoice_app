// lib/widgets/payment_status_badge.dart
// Badge de paiement d'une facture suivie (Payée, Acompte, Impayée).

import 'package:flutter/material.dart';

import '../models/invoice.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';

class PaymentStatusBadge extends StatelessWidget {
  final Invoice invoice;
  final bool compact;

  const PaymentStatusBadge({
    super.key,
    required this.invoice,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!invoice.isPaymentTracked) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final status = invoice.paymentStatus;

    final Color foreground;
    final Color background;
    final String label;
    switch (status) {
      case PaymentStatus.paid:
        foreground = colors.success;
        background = colors.successSoft;
        label = 'Payée';
        break;
      case PaymentStatus.partial:
        foreground = colors.warning;
        background = colors.warningSoft;
        label = 'Acompte · reste ${formatCurrency(invoice.balance)}';
        break;
      case PaymentStatus.unpaid:
        foreground = colors.danger;
        background = colors.dangerSoft;
        label = 'Impayée';
        break;
      case PaymentStatus.untracked:
        return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Alias public explicite du badge de paiement.
class PaymentBadge extends PaymentStatusBadge {
  const PaymentBadge({super.key, required super.invoice, super.compact});
}

/// Badge « Prix à confirmer » (optionnellement tactile).
class ProvisionalBadge extends StatelessWidget {
  final VoidCallback? onTap;

  const ProvisionalBadge({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final content = Container(
      constraints: onTap == null
          ? null
          : const BoxConstraints(minHeight: 32, minWidth: 48),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.warning.withValues(alpha: 0.4)),
      ),
      child: Text(
        'Prix à confirmer',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.warning,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: content,
    );
  }
}
