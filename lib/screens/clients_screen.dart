// lib/screens/clients_screen.dart
// Liste des clients : fiches + clients dérivés des factures et de l'historique.

import 'package:flutter/material.dart';

import '../services/client_service.dart';
import '../services/history_service.dart';
import '../services/invoice_repository.dart';
import '../services/manual_debt_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/ui/ui.dart';
import 'client_detail_screen.dart';
import 'settings_screen.dart';

class _ClientRow {
  final String name;
  final String? phone;
  final int totalSpent;
  final int debt;
  final bool hasFiche;

  const _ClientRow({
    required this.name,
    required this.phone,
    required this.totalSpent,
    required this.debt,
    required this.hasFiche,
  });
}

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key, this.onInvoiceUpdated});

  final VoidCallback? onInvoiceUpdated;

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final InvoiceRepository _repository = InvoiceRepository();
  final TextEditingController _searchController = TextEditingController();
  final ClientService _clientService = ClientService.instance;
  final ManualDebtService _manualService = ManualDebtService.instance;
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_onChanged);
    _clientService.addListener(_onChanged);
    _manualService.addListener(_onChanged);
    _searchController.addListener(_onSearch);
    _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_onChanged);
    _clientService.removeListener(_onChanged);
    _manualService.removeListener(_onChanged);
    _searchController.removeListener(_onSearch);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch() {
    setState(() => _query = normalizeKey(_searchController.text));
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await _repository.load();
    if (!_clientService.isLoaded) await _clientService.load();
    await _manualService.load();
    await HistoryService().getClientNames();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  List<_ClientRow> _rows() {
    final names = <String, String>{};
    for (final client in _clientService.clients) {
      final key = normalizeKey(client.name);
      if (key.isNotEmpty) names.putIfAbsent(key, () => client.name);
    }
    for (final invoice in _repository.invoices) {
      final key = normalizeKey(invoice.clientName);
      if (key.isEmpty || key == normalizeKey('Client inconnu')) continue;
      names.putIfAbsent(key, () => invoice.clientName.trim());
    }
    for (final debt in _manualService.debts) {
      final key = normalizeKey(debt.clientName);
      if (key.isNotEmpty) {
        names.putIfAbsent(key, () => debt.clientName.trim());
      }
    }
    for (final name in HistoryService().cachedClientNames) {
      final key = normalizeKey(name);
      if (key.isNotEmpty) names.putIfAbsent(key, () => name.trim());
    }

    final rows = <_ClientRow>[];
    for (final entry in names.entries) {
      final fiche = _clientService.findByName(entry.value);
      final invoices = _repository.invoices
          .where((inv) => normalizeKey(inv.clientName) == entry.key)
          .toList();
      final spent = invoices.fold<int>(0, (s, inv) => s + inv.payableTotal);
      final manualDebt = _manualService.debts
          .where((debt) => normalizeKey(debt.clientName) == entry.key)
          .fold<int>(0, (s, debt) => s + debt.balance);
      final debt = invoices
              .where((inv) => inv.isPaymentTracked)
              .fold<int>(0, (s, inv) => s + inv.balance) +
          manualDebt;
      rows.add(
        _ClientRow(
          name: fiche?.name ?? entry.value,
          phone: fiche?.phone,
          totalSpent: spent,
          debt: debt,
          hasFiche: fiche != null,
        ),
      );
    }
    rows.sort(
      (a, b) => normalizeKey(a.name).compareTo(normalizeKey(b.name)),
    );
    if (_query.isEmpty) return rows;
    return rows
        .where((row) => normalizeKey(row.name).contains(_query))
        .toList();
  }

  Future<void> _openClient(_ClientRow row) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClientDetailScreen(
          clientName: row.name,
          onInvoiceUpdated: widget.onInvoiceUpdated,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final rows = _rows();
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        title: const Text('Clients'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Paramètres',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  color: colors.surface,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Rechercher un client...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              tooltip: 'Effacer la recherche',
                              onPressed: _searchController.clear,
                            ),
                    ),
                  ),
                ),
                Expanded(
                  child: rows.isEmpty
                      ? const EmptyState(
                          icon: Icons.people_outline,
                          title: 'Aucun client',
                          message:
                              'Les clients apparaissent dès la première facture.',
                        )
                      : ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.lg,
                            AppSpacing.lg,
                            floatingNavBottomInset(context),
                          ),
                          itemCount: rows.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.md),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            return _ClientListCard(
                              row: row,
                              onTap: () => _openClient(row),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _ClientListCard extends StatelessWidget {
  final _ClientRow row;
  final VoidCallback onTap;

  const _ClientListCard({required this.row, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          ClientAvatar(name: row.name),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Dépensé : ${formatCurrency(row.totalSpent)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textBody,
                  ),
                ),
                if (row.debt > 0) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Dette : ${formatCurrency(row.debt)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (row.phone != null && row.phone!.trim().isNotEmpty)
                Icon(Icons.phone_outlined, size: 18, color: colors.success),
              if (row.phone != null && row.phone!.trim().isNotEmpty)
                const SizedBox(height: AppSpacing.xs),
              Icon(Icons.chevron_right, color: colors.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

