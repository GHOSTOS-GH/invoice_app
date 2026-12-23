// lib/screens/home_screen.dart
// Accueil : salutation, héros « Aujourd'hui », encaissement, raccourcis,
// brouillon en cours et dernières factures.

import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/invoice.dart';
import '../services/debt_service.dart';
import '../services/document_settings_service.dart';
import '../services/invoice_repository.dart';
import '../services/storage_service.dart';
import '../state/history_filter_request.dart';
import '../theme/app_colors.dart';
import '../theme/app_elevation.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/invoice_compact_card.dart';
import '../widgets/motion/motion.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/ui/ui.dart';
import 'clients_screen.dart';
import 'debts_screen.dart';
import 'invoice_detail_screen.dart';
import 'settings/products_page.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onNewInvoice;
  final VoidCallback onOpenSettings;
  final ValueChanged<HistoryFilterRequest> onOpenHistory;
  final ValueNotifier<int>? refreshTick;

  const HomeScreen({
    super.key,
    required this.onNewInvoice,
    required this.onOpenSettings,
    required this.onOpenHistory,
    this.refreshTick,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final InvoiceRepository _repository = InvoiceRepository();
  final StorageService _storage = StorageService();
  Invoice? _draft;
  bool _loadingDraft = true;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_onChanged);
    DocumentSettingsService.settingsNotifier.addListener(_onChanged);
    widget.refreshTick?.addListener(_onRefreshTick);
    _loadDraft();
  }

  @override
  void dispose() {
    _repository.removeListener(_onChanged);
    DocumentSettingsService.settingsNotifier.removeListener(_onChanged);
    widget.refreshTick?.removeListener(_onRefreshTick);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onRefreshTick() {
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    final draft = await _storage.loadDraft();
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _loadingDraft = false;
    });
  }

  bool get _hasDraft =>
      _draft != null &&
      (_draft!.items.isNotEmpty || _draft!.clientName.trim().isNotEmpty);

  int _daySum(DateTime day) {
    var sum = 0;
    for (final invoice in _repository.invoices) {
      final d = invoice.createdAt;
      if (d.year == day.year && d.month == day.month && d.day == day.day) {
        sum += invoice.payableTotal;
      }
    }
    return sum;
  }

  bool _isInRange(DateTime date, DateTime start, DateTime endExclusive) =>
      !date.isBefore(start) && date.isBefore(endExclusive);

  int _weekSum(DateTime monday) {
    final end = monday.add(const Duration(days: 7));
    var sum = 0;
    for (final invoice in _repository.invoices) {
      if (_isInRange(invoice.createdAt, monday, end)) {
        sum += invoice.payableTotal;
      }
    }
    return sum;
  }

  int _weekCount(DateTime monday) {
    final end = monday.add(const Duration(days: 7));
    return _repository.invoices
        .where((invoice) => _isInRange(invoice.createdAt, monday, end))
        .length;
  }

  double _variationFromTotals(int current, int previous) {
    if (previous == 0) return current == 0 ? 0 : 100;
    return ((current - previous) / previous) * 100;
  }

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Bonjour';
    if (now.hour < 18) return 'Bon après-midi';
    return 'Bonsoir';
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _openNewInvoice() async {
    widget.onNewInvoice();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = DocumentSettingsService.settingsNotifier.value;
    final now = DateTime.now();
    final monday = mondayOfWeek(now);
    final previousMonday = monday.subtract(const Duration(days: 7));
    final invoices = _repository.invoices;
    final weekTotal = _weekSum(monday);
    final weekCount = _weekCount(monday);
    final variation = _variationFromTotals(
      weekTotal,
      _weekSum(previousMonday),
    );
    final debts = DebtService.debtInvoices(invoices);
    final totalDebt = debts.fold<int>(0, (sum, invoice) => sum + invoice.balance);
    final inProgress = invoices
        .where((i) =>
            i.status == InvoiceStatus.enCours ||
            i.status == InvoiceStatus.enLivraison)
        .toList();
    final recent = List<Invoice>.from(invoices)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final latest = recent.take(5).toList();
    final dateLabel = _capitalize(
      DateFormat('EEEE d MMMM yyyy', 'fr_FR').format(now),
    );

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            floatingNavBottomInset(context),
          ),
          children: [
            FadeSlideIn(
              index: 0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_greeting(now)} 👋',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: colors.textBody),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          settings.businessName.trim().isEmpty
                              ? 'Mon activité'
                              : settings.businessName,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: colors.textStrong),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateLabel,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Réglages',
                    onPressed: widget.onOpenSettings,
                    icon: const Icon(Icons.tune),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            if (_loadingDraft && !_repository.isLoaded)
              const SkeletonLoader(height: 180, radius: AppRadius.lg)
            else if (invoices.isEmpty && !_hasDraft)
              _buildWelcome(colors)
            else ...[
              FadeSlideIn(
                index: 1,
                child: _WeekHero(
                  total: weekTotal,
                  count: weekCount,
                  variation: variation,
                  rangeLabel: formatWeekRange(monday),
                  series: List<int>.generate(
                    7,
                    (i) => _daySum(monday.add(Duration(days: i))),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                index: 2,
                child: Row(
                  children: [
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'À encaisser',
                        value: totalDebt,
                        subtitle:
                            '${debts.length} facture${debts.length == 1 ? '' : 's'}',
                        onTap: () => _open(const DebtsScreen()),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _MetricCard(
                        icon: Icons.local_shipping_outlined,
                        label: 'En cours / En livraison',
                        value: inProgress.fold<int>(
                          0,
                          (sum, invoice) => sum + invoice.payableTotal,
                        ),
                        subtitle: '${inProgress.length} facture'
                            '${inProgress.length == 1 ? '' : 's'}',
                        onTap: () => widget.onOpenHistory(
                          const HistoryFilterRequest(
                            statuses: {
                              InvoiceStatus.enCours,
                              InvoiceStatus.enLivraison,
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                index: 3,
                child: Row(
                  children: [
                    Expanded(
                      child: _Shortcut(
                        icon: Icons.add_circle_outline,
                        label: 'Nouvelle facture',
                        onTap: _openNewInvoice,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _Shortcut(
                        icon: Icons.people_outline,
                        label: 'Clients',
                        onTap: () => _open(const ClientsScreen()),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _Shortcut(
                        icon: Icons.request_quote_outlined,
                        label: 'Dettes',
                        onTap: () => _open(const DebtsScreen()),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _Shortcut(
                        icon: Icons.inventory_2_outlined,
                        label: 'Produits',
                        onTap: () => _open(const ProductsPage()),
                      ),
                    ),
                  ],
                ),
              ),
              if (_hasDraft) ...[
                const SizedBox(height: AppSpacing.md),
                FadeSlideIn(
                  index: 4,
                  child: AppCard(
                    variant: AppCardVariant.raised,
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: colors.warningSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.edit_note,
                              color: colors.warning),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Brouillon en cours',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(color: colors.textStrong),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_draft!.items.length} article${_draft!.items.length == 1 ? '' : 's'}'
                                '${_draft!.clientName.trim().isNotEmpty ? ' · ${_draft!.clientName}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: colors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        FilledButton(
                          onPressed: _openNewInvoice,
                          child: const Text('Reprendre'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              FadeSlideIn(
                index: 5,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Dernières factures',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: colors.textStrong),
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onOpenHistory(
                        const HistoryFilterRequest(),
                      ),
                      child: const Text('Tout voir'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (latest.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    'Aucune facture pour le moment.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: colors.textMuted),
                  ),
                )
              else
                for (var i = 0; i < latest.length; i++) ...[
                  FadeSlideIn(
                    index: 6 + i,
                    child: InvoiceCompactCard(
                      invoice: latest[i],
                      onTap: () => _open(
                        InvoiceDetailScreen(
                          invoice: latest[i],
                          onInvoiceUpdated: () {},
                        ),
                      ),
                    ),
                  ),
                  if (i < latest.length - 1)
                    const SizedBox(height: AppSpacing.md),
                ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWelcome(AppColors colors) {
    return FadeSlideIn(
      index: 1,
      child: AppCard(
        variant: AppCardVariant.raised,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            SizedBox(
              width: 150,
              height: 110,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: 10,
                    top: 22,
                    child: Transform.rotate(
                      angle: -0.16,
                      child: Container(
                        width: 72,
                        height: 64,
                        decoration: BoxDecoration(
                          color: colors.surfaceAlt,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.border),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 10,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.receipt_long,
                          size: 34, color: colors.primary),
                    ),
                  ),
                  Positioned(
                    bottom: 4,
                    left: 28,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: colors.successSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Icon(Icons.trending_up,
                          size: 20, color: colors.success),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Bienvenue dans votre espace',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: colors.textStrong),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Créez votre première facture en quelques touches et suivez votre activité.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openNewInvoice,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Créer ma première facture'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}

/// Lundi (00:00) de la semaine contenant [date] ; le lundi est toujours le
/// premier jour, même en début de semaine.
DateTime mondayOfWeek(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

/// Plage lisible de la semaine, ex. « 15 – 21 déc. ».
String formatWeekRange(DateTime monday) {
  final sunday = monday.add(const Duration(days: 6));
  final startFmt = monday.month == sunday.month
      ? DateFormat('d', 'fr_FR')
      : DateFormat('d MMM', 'fr_FR');
  final endFmt = DateFormat('d MMM', 'fr_FR');
  return '${startFmt.format(monday)} – ${endFmt.format(sunday)}';
}

class _WeekHero extends StatelessWidget {
  final int total;
  final int count;
  final double variation;
  final String rangeLabel;
  final List<int> series;

  const _WeekHero({
    required this.total,
    required this.count,
    required this.variation,
    required this.rangeLabel,
    required this.series,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final positive = variation >= 0;
    final sign = positive ? '+' : '';
    final variationLabel = '$sign${variation.round()} % vs semaine précédente';

    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cette semaine',
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rangeLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onPrimary.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.onPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count facture${count == 1 ? '' : 's'}',
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Chiffre d\'affaires',
            style: textTheme.bodySmall?.copyWith(
              color: colors.onPrimary.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: 4),
          AnimatedAmount(
            amount: total,
            style: AppTypography.heroAmount.copyWith(color: colors.onPrimary),
            // Le compteur est déjà tabulaire via AppTypography.heroAmount.
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                positive ? Icons.trending_up : Icons.trending_down,
                size: 16,
                color: colors.onPrimary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  variationLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxValue = series.fold<int>(
                  1,
                  (max, v) => v > max ? v : max,
                );
                return LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: 6,
                    minY: 0,
                    maxY: maxValue.toDouble(),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    lineTouchData: const LineTouchData(enabled: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < series.length; i++)
                            FlSpot(i.toDouble(), series[i].toDouble()),
                        ],
                        isCurved: true,
                        curveSmoothness: 0.3,
                        barWidth: 2.5,
                        color: colors.onPrimary,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: colors.onPrimary.withValues(alpha: 0.14),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final String subtitle;
  final VoidCallback onTap;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return PressableScale(
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: colors.primary),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedAmount(
              amount: value,
              size: AmountVisualSize.medium,
              style: textTheme.titleMedium?.copyWith(
                color: colors.textStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PressableScale(
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.xs,
        ),
        radius: AppRadius.md,
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                boxShadow: AppElevation.level0,
              ),
              child: Icon(icon, size: 20, color: colors.primary),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.textBody,
                    fontSize: 12,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
