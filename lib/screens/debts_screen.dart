// lib/screens/debts_screen.dart
// Dettes : vue par client et par facture, encaissements répartis, rappels.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/invoice.dart';
import '../models/manual_debt.dart';
import '../services/client_service.dart';
import '../services/contact_launcher.dart';
import '../services/debt_service.dart';
import '../services/document_settings_service.dart';
import '../services/invoice_repository.dart';
import '../services/manual_debt_service.dart';
import '../services/payment_settings_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/payment_status_badge.dart';
import '../widgets/ui/ui.dart';
import 'client_detail_screen.dart';
import 'invoice_detail_screen.dart';
import 'settings/payments_page.dart';

enum _DebtView { client, invoice }

enum _DebtSort { amount, age }

String refOfId(String id) =>
    id.length >= 6 ? '#${id.substring(id.length - 6)}' : '#$id';

class _DebtEntry {
  final Invoice? invoice;
  final ManualDebt? manualDebt;

  const _DebtEntry.invoice(Invoice this.invoice) : manualDebt = null;
  const _DebtEntry.manual(ManualDebt this.manualDebt) : invoice = null;

  DateTime get createdAt => invoice?.createdAt ?? manualDebt!.createdAt;
}

class _ManualDebtInput {
  final String clientName;
  final int amount;
  final String? note;
  final String? invoiceId;

  const _ManualDebtInput({
    required this.clientName,
    required this.amount,
    this.note,
    this.invoiceId,
  });
}

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({
    super.key,
    this.contactLauncher,
    this.csvSharer,
    this.onInvoiceUpdated,
  });

  final ContactLauncher? contactLauncher;
  final Future<void> Function(String csv)? csvSharer;
  final VoidCallback? onInvoiceUpdated;

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  final InvoiceRepository _repository = InvoiceRepository();
  final ClientService _clientService = ClientService.instance;
  final ManualDebtService _manualService = ManualDebtService.instance;
  late final ContactLauncher _launcher =
      widget.contactLauncher ?? ContactLauncher();
  final TextEditingController _searchController = TextEditingController();

  PaymentSettings _paymentSettings = PaymentSettings.defaults();
  String _shopName = '';
  String _query = '';
  _DebtView _view = _DebtView.client;
  _DebtSort _sort = _DebtSort.amount;
  bool _onlyOverdue = false;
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

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onSearch() {
    setState(() => _query = normalizeKey(_searchController.text));
  }

  Future<void> _load() async {
    await _repository.load();
    if (!_clientService.isLoaded) await _clientService.load();
    await _manualService.load();
    _paymentSettings =
        await PaymentSettingsService.instance.loadSettings();
    final docSettings =
        await DocumentSettingsService.instance.loadSettings();
    if (!mounted) return;
    setState(() {
      _shopName = docSettings.businessName;
      _loading = false;
    });
  }

  Map<String, String?> get _phones {
    final map = <String, String?>{};
    for (final client in _clientService.clients) {
      map[normalizeKey(client.name)] = client.phone;
    }
    return map;
  }

  List<DebtClient> _clientRows() {
    var rows = DebtService.byClient(
      _repository.invoices,
      phones: _phones,
      manualDebts: _manualService.debts,
    );
    if (_sort == _DebtSort.amount) {
      rows = DebtService.byAmount(rows);
    } else {
      rows = DebtService.byAge(rows);
    }
    if (_onlyOverdue) {
      rows = rows
          .where((c) => c.ageInDays() > DebtService.overdueDays)
          .toList();
    }
    if (_query.isNotEmpty) {
      rows = rows
          .where((c) => normalizeKey(c.name).contains(_query))
          .toList();
    }
    return rows;
  }

  List<_DebtEntry> _invoiceRows() {
    final entries = <_DebtEntry>[];
    for (final invoice in DebtService.debtInvoices(_repository.invoices)) {
      if (_onlyOverdue && !DebtService.isOverdue(invoice)) continue;
      if (_query.isNotEmpty &&
          !normalizeKey(invoice.clientName).contains(_query)) {
        continue;
      }
      entries.add(_DebtEntry.invoice(invoice));
    }
    for (final debt in DebtService.debtManualDebts(_manualService.debts)) {
      if (_onlyOverdue && !DebtService.isManualOverdue(debt)) continue;
      if (_query.isNotEmpty &&
          !normalizeKey(debt.clientName).contains(_query)) {
        continue;
      }
      entries.add(_DebtEntry.manual(debt));
    }
    entries.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return entries;
  }

  List<Invoice> _clientInvoicesFor(String clientName) {
    final key = normalizeKey(clientName);
    return _repository.invoices
        .where((inv) => normalizeKey(inv.clientName) == key)
        .toList();
  }

  List<ManualDebt> _clientManualDebtsFor(String clientName) {
    final key = normalizeKey(clientName);
    return DebtService.debtManualDebts(_manualService.debts)
        .where((debt) => normalizeKey(debt.clientName) == key)
        .toList();
  }

  Future<void> _openCollect({required String clientName}) async {
    final invoices = _clientInvoicesFor(clientName);
    final manualDebts = _clientManualDebtsFor(clientName);
    final result = await showAppSheet<_CollectInput>(
      context: context,
      maxHeightFactor: 0.9,
      builder: (_) => _DebtCollectSheet(
        clientName: clientName,
        invoices: invoices,
        manualDebts: manualDebts,
        settings: _paymentSettings,
      ),
    );
    if (result == null || !mounted) return;

    final allocation = DebtService.allocateMixed(
      invoices: invoices,
      manualDebts: manualDebts,
      amount: result.amount,
      method: result.method,
      date: result.date,
      note: result.note,
    );
    if (allocation.error != null) {
      AppSnack.error(context, allocation.error!);
      return;
    }

    final previousInvoices = allocation.updatedInvoices
        .map((updated) => invoices.firstWhere((inv) => inv.id == updated.id))
        .toList();
    final previousManual = allocation.updatedManualDebts
        .map((updated) => manualDebts.firstWhere((d) => d.id == updated.id))
        .toList();
    final writes = <Future<void>>[];
    if (allocation.updatedInvoices.isNotEmpty) {
      writes.add(_repository.updateMany(allocation.updatedInvoices));
    }
    if (allocation.updatedManualDebts.isNotEmpty) {
      writes.add(_manualService.updateAll(allocation.updatedManualDebts));
    }
    if (writes.isNotEmpty) await Future.wait(writes);
    if (!mounted) return;
    _onInvoiceUpdated();
    if (!mounted) return;
    AppSnack.neutral(
      context,
      'Paiement de ${formatCurrency(result.amount)} enregistré',
      actionLabel: 'ANNULER',
      duration: const Duration(seconds: 5),
      onAction: () async {
        // Les deux retours arrière sont lancés ensemble : le cache mémoire
        // de chaque source est restauré immédiatement, avant toute attente.
        final restores = <Future<void>>[];
        if (previousInvoices.isNotEmpty) {
          restores.add(_repository.updateMany(previousInvoices));
        }
        if (previousManual.isNotEmpty) {
          restores.add(_manualService.updateAll(previousManual));
        }
        _onInvoiceUpdated();
        if (restores.isNotEmpty) await Future.wait(restores);
      },
    );
  }

  Future<void> _openAddManualDebt() async {
    final input = await showAppSheet<_ManualDebtInput>(
      context: context,
      maxHeightFactor: 0.9,
      builder: (_) => _AddManualDebtSheet(invoices: _repository.invoices),
    );
    if (input == null || !mounted) return;
    await _manualService.create(
      clientName: input.clientName,
      amount: input.amount,
      note: input.note,
      invoiceId: input.invoiceId,
    );
    if (!mounted) return;
    AppSnack.success(context, 'Créance manuelle ajoutée');
  }

  Future<void> _deleteManualDebt(ManualDebt debt) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: const Text('Supprimer cette créance manuelle ?'),
        content: Text(
          '${debt.clientName} — ${formatCurrency(debt.balance)}\n'
          'La facture éventuellement liée est conservée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Supprimer',
              style: TextStyle(color: AppColors.of(context).danger),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _manualService.delete(debt.id);
    if (!mounted) return;
    AppSnack.neutral(context, 'Créance supprimée');
  }

  void _onInvoiceUpdated() {
    widget.onInvoiceUpdated?.call();
  }

  Future<void> _remind(DebtClient client) async {
    final key = normalizeKey(client.name);
    final invoices = DebtService.debtInvoices(
      _repository.invoices
          .where((inv) => normalizeKey(inv.clientName) == key),
    )..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final manualDebts = DebtService.debtManualDebts(_manualService.debts)
        .where((debt) => normalizeKey(debt.clientName) == key)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    String refOf(Invoice inv) => inv.id.length >= 6
        ? '#${inv.id.substring(inv.id.length - 6)}'
        : '#${inv.id}';
    String refOfManual(ManualDebt debt) =>
        'Manuelle ${refOfId(debt.id)}';
    final references = <String>[
      ...invoices.map(refOf),
      ...manualDebts.map(refOfManual),
    ];
    final message = DebtService.buildReminder(
      template: _paymentSettings.reminderTemplate,
      client: client.name,
      amount: client.totalDue,
      count: invoices.length + manualDebts.length,
      references: references,
      shopName: _shopName,
    );
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: const Text('Rappel WhatsApp'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message),
              const SizedBox(height: AppSpacing.md),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(ctx, false);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PaymentsSettingsPage(),
                    ),
                  );
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Modifier le modèle'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Envoyer sur WhatsApp'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final ok = await _launcher.openWhatsApp(client.phone, message);
    if (!mounted) return;
    if (!ok) {
      AppSnack.error(
        context,
        'Impossible d’ouvrir WhatsApp. Vérifiez le numéro du client.',
      );
    }
  }

  Future<void> _call(DebtClient client) async {
    final ok = await _launcher.openCall(client.phone);
    if (!mounted) return;
    if (!ok) {
      AppSnack.error(
        context,
        'Impossible de lancer l’appel. Vérifiez le numéro du client.',
      );
    }
  }

  Future<void> _exportCsv() async {
    final clients = DebtService.byAmount(
      DebtService.byClient(
        _repository.invoices,
        phones: _phones,
        manualDebts: _manualService.debts,
      ),
    );
    final csv = DebtService.debtsToCsv(clients);
    if (widget.csvSharer != null) {
      await widget.csvSharer!(csv);
      return;
    }
    try {
      final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csv'));
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'text/csv',
            name: 'dettes.csv',
          ),
        ],
        subject: 'Dettes clients',
      );
    } catch (error) {
      if (!mounted) return;
      AppSnack.error(context, 'Export impossible : $error');
    }
  }

  void _openClientDetail(String name) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ClientDetailScreen(
              clientName: name,
              contactLauncher: _launcher,
              onInvoiceUpdated: widget.onInvoiceUpdated,
            ),
          ),
        )
        .then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openInvoice(Invoice invoice) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => InvoiceDetailScreen(
              invoice: invoice,
              onInvoiceUpdated: widget.onInvoiceUpdated ?? () {},
            ),
          ),
        )
        .then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final allDebts = DebtService.debtInvoices(_repository.invoices);
    final allManual = DebtService.debtManualDebts(_manualService.debts);
    final totalToCollect =
        allDebts.fold<int>(0, (s, inv) => s + inv.balance) +
            allManual.fold<int>(0, (s, debt) => s + debt.balance);
    final debtorCount = DebtService.byClient(
      _repository.invoices,
      manualDebts: _manualService.debts,
    ).length;
    final oldestDates = <DateTime>[
      ...allDebts.map((inv) => inv.createdAt),
      ...allManual.map((debt) => debt.createdAt),
    ];
    final oldestDate = oldestDates.isEmpty
        ? null
        : oldestDates.reduce((a, b) => a.isBefore(b) ? a : b);
    final oldestDays =
        oldestDate == null ? 0 : DebtService.ageInDays(oldestDate);

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        title: const Text('Dettes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Exporter en CSV',
            onPressed: _exportCsv,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Paramètres des paiements',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PaymentsSettingsPage(),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                floatingNavBottomInset(context),
              ),
              children: [
                _HeroCard(
                  totalToCollect: totalToCollect,
                  debtorCount: debtorCount,
                  unpaidCount: allDebts.length + allManual.length,
                  oldestDays: oldestDays,
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceTile(
                        title: 'Par client',
                        selected: _view == _DebtView.client,
                        onTap: () => setState(() => _view = _DebtView.client),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChoiceTile(
                        title: 'Par facture',
                        selected: _view == _DebtView.invoice,
                        onTap: () =>
                            setState(() => _view = _DebtView.invoice),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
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
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (_view == _DebtView.client) ...[
                      _FilterChip(
                        label: 'Montant',
                        selected: _sort == _DebtSort.amount,
                        onTap: () =>
                            setState(() => _sort = _DebtSort.amount),
                      ),
                      _FilterChip(
                        label: 'Ancienneté',
                        selected: _sort == _DebtSort.age,
                        onTap: () => setState(() => _sort = _DebtSort.age),
                      ),
                    ],
                    _FilterChip(
                      label: 'Plus de 30 jours',
                      selected: _onlyOverdue,
                      onTap: () =>
                          setState(() => _onlyOverdue = !_onlyOverdue),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openAddManualDebt,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Ajouter une dette'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_view == _DebtView.client)
                  ..._buildClientList(textTheme)
                else
                  ..._buildInvoiceList(textTheme),
              ],
            ),
    );
  }

  List<Widget> _buildClientList(TextTheme textTheme) {
    final colors = AppColors.of(context);
    final rows = _clientRows();
    if (rows.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: EmptyState(
            icon: Icons.task_alt,
            title: 'Aucune dette',
            message: _onlyOverdue || _query.isNotEmpty
                ? 'Aucun client ne correspond aux filtres.'
                : 'Toutes les factures suivies sont soldées.',
          ),
        ),
      ];
    }
    return [
      for (final client in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _DebtClientCard(
            client: client,
            onTap: () => _openClientDetail(client.name),
            onCollect: () => _openCollect(clientName: client.name),
            onRemind: client.phone == null ? null : () => _remind(client),
            onCall: client.phone == null ? null : () => _call(client),
          ),
        ),
      if (rows.isNotEmpty)
        Center(
          child: Text(
            '${rows.length} client(s) débiteur(s)',
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
        ),
    ];
  }

  String _shortRef(Invoice invoice) => invoice.id.length >= 6
      ? '#${invoice.id.substring(invoice.id.length - 6)}'
      : '#${invoice.id}';

  List<Widget> _buildInvoiceList(TextTheme textTheme) {
    final colors = AppColors.of(context);
    final rows = _invoiceRows();
    if (rows.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: EmptyState(
            icon: Icons.task_alt,
            title: 'Aucune dette',
            message: _onlyOverdue || _query.isNotEmpty
                ? 'Aucune facture ni créance ne correspond aux filtres.'
                : 'Toutes les factures suivies et créances sont soldées.',
          ),
        ),
      ];
    }
    return [
      for (final entry in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: entry.manualDebt != null
              ? _buildManualDebtCard(entry.manualDebt!, textTheme)
              : _buildInvoiceDebtCard(entry.invoice!, textTheme, colors),
        ),
    ];
  }

  Widget _buildInvoiceDebtCard(
    Invoice invoice,
    TextTheme textTheme,
    AppColors colors,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => _openInvoice(invoice),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.clientName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.textStrong,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Réf. ${_shortRef(invoice)} · '
                      '${DateFormat('dd/MM/yyyy', 'fr_FR').format(invoice.createdAt)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AmountText(
                    invoice.balance,
                    size: AmountSize.small,
                    color: colors.danger,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _AgePill(
                    days: DebtService.ageInDays(invoice.createdAt),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PaymentStatusBadge(invoice: invoice, compact: true),
              StatusBadge(status: invoice.status, compact: true),
              if (invoice.status == InvoiceStatus.archivee)
                Text(
                  'Archivée',
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () =>
                  _openCollect(clientName: invoice.clientName),
              icon: const Icon(Icons.add_card, size: 18),
              label: const Text('Encaisser'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualDebtCard(ManualDebt debt, TextTheme textTheme) {
    final colors = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          debt.clientName,
                          style: textTheme.titleSmall?.copyWith(
                            color: colors.textStrong,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const _ManualDebtBadge(),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Créance ${refOfId(debt.id)} · '
                      '${DateFormat('dd/MM/yyyy', 'fr_FR').format(debt.createdAt)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                    if (debt.note != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        debt.note!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textBody,
                        ),
                      ),
                    ],
                    if (debt.invoiceId != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Liée à la facture ${refOfId(debt.invoiceId!)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AmountText(
                    debt.balance,
                    size: AmountSize.small,
                    color: colors.danger,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _AgePill(
                    days: DebtService.ageInDays(debt.createdAt),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _openCollect(clientName: debt.clientName),
                icon: const Icon(Icons.add_card, size: 18),
                label: const Text('Encaisser'),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                color: colors.danger,
                tooltip: 'Supprimer la créance',
                onPressed: () => _deleteManualDebt(debt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ManualDebtBadge extends StatelessWidget {
  const _ManualDebtBadge();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Manuelle',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final int totalToCollect;
  final int debtorCount;
  final int unpaidCount;
  final int oldestDays;

  const _HeroCard({
    required this.totalToCollect,
    required this.debtorCount,
    required this.unpaidCount,
    required this.oldestDays,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total à encaisser',
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: AppSpacing.xs),
          AmountText(
            totalToCollect,
            size: AmountSize.large,
            color: colors.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              _HeroStat(label: 'Clients débiteurs', value: '$debtorCount'),
              _HeroStat(label: 'Factures impayées', value: '$unpaidCount'),
              _HeroStat(label: 'Plus ancienne', value: '$oldestDays j'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: textTheme.titleSmall?.copyWith(
            color: colors.textStrong,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(label, style: textTheme.bodySmall?.copyWith(color: colors.textMuted)),
      ],
    );
  }
}

class _AgePill extends StatelessWidget {
  final int days;

  const _AgePill({required this.days});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final Color background;
    final Color foreground;
    if (days > DebtService.overdueDays) {
      background = colors.danger.withValues(alpha: 0.12);
      foreground = colors.danger;
    } else if (days > 7) {
      background = colors.warning.withValues(alpha: 0.14);
      foreground = colors.warning;
    } else {
      background = colors.surfaceAlt;
      foreground = colors.textMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$days j',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colors.primary.withValues(alpha: 0.12)
              : colors.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? colors.primary : colors.border),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? colors.primary : colors.textBody,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class _DebtClientCard extends StatelessWidget {
  final DebtClient client;
  final VoidCallback onTap;
  final VoidCallback onCollect;
  final VoidCallback? onRemind;
  final VoidCallback? onCall;

  const _DebtClientCard({
    required this.client,
    required this.onTap,
    required this.onCollect,
    required this.onRemind,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClientAvatar(name: client.name),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.textStrong,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      client.manualDebtCount > 0
                          ? '${client.invoiceCount} facture'
                              '${client.invoiceCount == 1 ? '' : 's'} · '
                              '${client.manualDebtCount} créance'
                              '${client.manualDebtCount == 1 ? '' : 's'}'
                          : '${client.invoiceCount} facture'
                              '${client.invoiceCount == 1 ? '' : 's'}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AmountText(
                    client.totalDue,
                    size: AmountSize.small,
                    color: colors.danger,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _AgePill(days: client.ageInDays()),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.icon(
                onPressed: onCollect,
                icon: const Icon(Icons.add_card, size: 18),
                label: const Text('Encaisser'),
              ),
              if (onRemind != null)
                OutlinedButton.icon(
                  onPressed: onRemind,
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text('Rappel WhatsApp'),
                ),
              if (onCall != null)
                OutlinedButton.icon(
                  onPressed: onCall,
                  icon: const Icon(Icons.phone_outlined, size: 18),
                  label: const Text('Appeler'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CollectInput {
  final int amount;
  final PaymentMethod method;
  final DateTime date;
  final String? note;

  const _CollectInput({
    required this.amount,
    required this.method,
    required this.date,
    this.note,
  });
}

class _AddManualDebtSheet extends StatefulWidget {
  final List<Invoice> invoices;

  const _AddManualDebtSheet({required this.invoices});

  @override
  State<_AddManualDebtSheet> createState() => _AddManualDebtSheetState();
}

class _AddManualDebtSheetState extends State<_AddManualDebtSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Invoice? _selectedInvoice;
  String? _nameError;
  String? _amountError;
  String? _invoiceError;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onNameChanged);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _searchController.removeListener(_onSearchChanged);
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    final selected = _selectedInvoice;
    if (selected != null &&
        normalizeKey(selected.clientName) !=
            normalizeKey(_nameController.text)) {
      _selectedInvoice = null;
      _invoiceError = null;
    }
    setState(() {});
  }

  void _onSearchChanged() {
    setState(() {});
  }

  List<Invoice> get _candidates {
    final clientKey = normalizeKey(_nameController.text);
    if (clientKey.isEmpty) return const [];
    final query = normalizeKey(_searchController.text);
    return widget.invoices.where((invoice) {
      if (normalizeKey(invoice.clientName) != clientKey) return false;
      if (query.isEmpty) return true;
      final ref = normalizeKey(refOfId(invoice.id));
      final date = DateFormat('dd/MM/yyyy', 'fr_FR').format(invoice.createdAt);
      final amount = '${invoice.payableTotal}';
      return ref.contains(query) ||
          date.contains(query) ||
          amount.contains(query) ||
          normalizeKey(invoice.notes ?? '').contains(query);
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _submit() {
    final name = _nameController.text.trim();
    final amount = int.tryParse(_amountController.text.trim()) ?? 0;
    String? nameError;
    String? amountError;
    String? invoiceError;
    if (name.isEmpty) nameError = 'Nom du client obligatoire';
    if (amount <= 0) {
      amountError = 'Montant obligatoire (entier supérieur à 0)';
    }
    final selected = _selectedInvoice;
    if (selected != null &&
        normalizeKey(selected.clientName) != normalizeKey(name)) {
      invoiceError = 'La facture doit appartenir à ce client';
    }
    setState(() {
      _nameError = nameError;
      _amountError = amountError;
      _invoiceError = invoiceError;
    });
    if (nameError != null || amountError != null || invoiceError != null) {
      return;
    }
    final note = _noteController.text.trim();
    Navigator.pop(
      context,
      _ManualDebtInput(
        clientName: name,
        amount: amount,
        note: note.isEmpty ? null : note,
        invoiceId: selected?.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final candidates = _candidates.take(6).toList();
    final selected = _selectedInvoice;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SectionHeader(
            title: 'Ajouter une dette',
            icon: Icons.request_quote_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Nom du client',
              errorText: _nameError,
              prefixIcon: const Icon(Icons.person_outline, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Montant (FCFA)',
              errorText: _amountError,
              prefixIcon: const Icon(Icons.payments_outlined, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Note (optionnel)',
              prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Facture existante (optionnel)',
            style: textTheme.labelSmall?.copyWith(
              color: colors.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              labelText: 'Rechercher une facture (optionnel)',
              prefixIcon: Icon(Icons.search, size: 20),
              isDense: true,
            ),
          ),
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${refOfId(selected.id)} · '
                      '${DateFormat('dd/MM/yyyy', 'fr_FR').format(selected.createdAt)}'
                      ' · ${formatCurrency(selected.payableTotal)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textStrong,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Retirer la facture',
                    onPressed: () => setState(() {
                      _selectedInvoice = null;
                      _invoiceError = null;
                    }),
                  ),
                ],
              ),
            ),
          ],
          if (_invoiceError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                _invoiceError!,
                style: textTheme.bodySmall?.copyWith(color: colors.danger),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          if (normalizeKey(_nameController.text).isEmpty)
            Text(
              'Saisissez d’abord le nom du client pour retrouver ses factures.',
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            )
          else if (candidates.isEmpty)
            Text(
              'Aucune facture trouvée pour ce client.',
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            )
          else
            for (final invoice in candidates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  _selectedInvoice?.id == invoice.id
                      ? Icons.check_circle
                      : Icons.receipt_long_outlined,
                  color: _selectedInvoice?.id == invoice.id
                      ? colors.primary
                      : colors.textMuted,
                  size: 20,
                ),
                title: Text(
                  '${refOfId(invoice.id)} · '
                  '${DateFormat('dd/MM/yyyy', 'fr_FR').format(invoice.createdAt)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  formatCurrency(invoice.payableTotal),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                onTap: () => setState(() {
                  _selectedInvoice =
                      _selectedInvoice?.id == invoice.id ? null : invoice;
                  _invoiceError = null;
                }),
              ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: _submit,
            icon: Icon(Icons.check, size: 20, color: colors.onPrimary),
            label: const Text('Enregistrer la dette'),
          ),
        ],
      ),
    );
  }
}

class _DebtCollectSheet extends StatefulWidget {
  final String clientName;
  final List<Invoice> invoices;
  final List<ManualDebt> manualDebts;
  final PaymentSettings settings;

  const _DebtCollectSheet({
    required this.clientName,
    required this.invoices,
    required this.manualDebts,
    required this.settings,
  });

  @override
  State<_DebtCollectSheet> createState() => _DebtCollectSheetState();
}

class _DebtCollectSheetState extends State<_DebtCollectSheet> {
  late final TextEditingController _amountController;
  final TextEditingController _noteController = TextEditingController();
  late PaymentMethod _method;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    final totalDue =
        widget.invoices.fold<int>(0, (s, inv) => s + inv.balance) +
            widget.manualDebts.fold<int>(0, (s, debt) => s + debt.balance);
    _amountController = TextEditingController(text: totalDue.toString());
    final enabled = widget.settings.enabledMethods;
    _method = enabled.contains(widget.settings.defaultMethod)
        ? widget.settings.defaultMethod
        : (enabled.isEmpty ? PaymentMethod.especes : enabled.first);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('fr', 'FR'),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final amount = int.tryParse(_amountController.text.trim()) ?? 0;
    final preview = DebtService.allocateMixed(
      invoices: widget.invoices,
      manualDebts: widget.manualDebts,
      amount: amount,
      method: _method,
    );
    final methods = widget.settings.enabledMethods.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final selected = methods.contains(_method) ? _method : methods.first;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionHeader(
            title: 'Encaisser — ${widget.clientName}',
            icon: Icons.payments_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Montant (FCFA)',
              errorText: preview.error,
              prefixIcon: const Icon(Icons.payments_outlined, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<PaymentMethod>(
            key: ValueKey('debt-method-${selected.name}'),
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Moyen de paiement'),
            items: [
              for (final method in methods)
                DropdownMenuItem(
                  value: method,
                  child: Text(method.label),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _method = value);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(
              'Date : ${DateFormat('dd/MM/yyyy', 'fr_FR').format(_date)}',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Note (optionnel)',
              prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
            ),
          ),
          if (preview.error == null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Répartition (plus anciennes d’abord)',
              style: textTheme.labelSmall?.copyWith(
                color: colors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final allocation in preview.allocations)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${allocation.reference} : ${formatNumber(allocation.applied, sep: ' ')}'
                  ' → ${allocation.paid ? 'soldée' : 'reste ${formatNumber(allocation.newBalance, sep: ' ')}'}',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textBody,
                  ),
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: () {
              if (preview.error != null) return;
              final note = _noteController.text.trim();
              Navigator.pop(
                context,
                _CollectInput(
                  amount: amount,
                  method: _method,
                  date: _date,
                  note: note.isEmpty ? null : note,
                ),
              );
            },
            icon: Icon(Icons.check, size: 20, color: colors.onPrimary),
            label: const Text('Enregistrer le paiement'),
          ),
        ],
      ),
    );
  }
}
