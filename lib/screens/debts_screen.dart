// lib/screens/debts_screen.dart
// Dettes : vue par client et par facture, encaissements répartis, rappels.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../models/invoice.dart';
import '../services/client_service.dart';
import '../services/contact_launcher.dart';
import '../services/debt_service.dart';
import '../services/document_settings_service.dart';
import '../services/invoice_repository.dart';
import '../services/payment_settings_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';
import '../widgets/payment_status_badge.dart';
import '../widgets/ui/ui.dart';
import 'client_detail_screen.dart';
import 'invoice_detail_screen.dart';
import 'settings/payments_page.dart';

enum _DebtView { client, invoice }

enum _DebtSort { amount, age }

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
    _searchController.addListener(_onSearch);
    _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_onChanged);
    _clientService.removeListener(_onChanged);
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
    var rows = DebtService.byClient(_repository.invoices, phones: _phones);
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

  List<Invoice> _invoiceRows() {
    var rows = DebtService.debtInvoices(_repository.invoices)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (_onlyOverdue) {
      rows = rows.where((inv) => DebtService.isOverdue(inv)).toList();
    }
    if (_query.isNotEmpty) {
      rows = rows
          .where((inv) => normalizeKey(inv.clientName).contains(_query))
          .toList();
    }
    return rows;
  }

  List<Invoice> _clientInvoices(Invoice invoice) {
    final key = normalizeKey(invoice.clientName);
    return _repository.invoices
        .where((inv) => normalizeKey(inv.clientName) == key)
        .toList();
  }

  Future<void> _openCollect({
    required List<Invoice> scope,
    required String clientName,
  }) async {
    final result = await showAppSheet<_CollectInput>(
      context: context,
      maxHeightFactor: 0.9,
      builder: (_) => _DebtCollectSheet(
        clientName: clientName,
        scope: scope,
        settings: _paymentSettings,
      ),
    );
    if (result == null || !mounted) return;

    final allocation = DebtService.allocate(
      invoices: scope,
      amount: result.amount,
      method: result.method,
      date: result.date,
      note: result.note,
    );
    if (allocation.error != null) {
      AppSnack.error(context, allocation.error!);
      return;
    }

    final previous = allocation.updatedInvoices
        .map(
          (updated) => scope.firstWhere((inv) => inv.id == updated.id),
        )
        .toList();
    await _repository.updateMany(allocation.updatedInvoices);
    if (!mounted) return;
    _onInvoiceUpdated();
    if (!mounted) return;
    AppSnack.neutral(
      context,
      'Paiement de ${formatCurrency(result.amount)} enregistré',
      actionLabel: 'ANNULER',
      duration: const Duration(seconds: 5),
      onAction: () async {
        await _repository.updateMany(previous);
        _onInvoiceUpdated();
      },
    );
  }

  void _onInvoiceUpdated() {
    widget.onInvoiceUpdated?.call();
  }

  Future<void> _remind(DebtClient client) async {
    final invoices = DebtService.debtInvoices(
      _repository.invoices
          .where((inv) => normalizeKey(inv.clientName) == normalizeKey(client.name)),
    )..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    String refOf(Invoice inv) => inv.id.length >= 6
        ? '#${inv.id.substring(inv.id.length - 6)}'
        : '#${inv.id}';
    final message = DebtService.buildReminder(
      template: _paymentSettings.reminderTemplate,
      client: client.name,
      amount: client.totalDue,
      count: invoices.length,
      references: invoices.map(refOf),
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
      DebtService.byClient(_repository.invoices, phones: _phones),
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
    final totalToCollect = allDebts.fold<int>(0, (s, inv) => s + inv.balance);
    final debtorCount = DebtService.byClient(allDebts).length;
    final oldestDate = allDebts.isEmpty
        ? null
        : allDebts
            .map((inv) => inv.createdAt)
            .reduce((a, b) => a.isBefore(b) ? a : b);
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
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                _HeroCard(
                  totalToCollect: totalToCollect,
                  debtorCount: debtorCount,
                  unpaidCount: allDebts.length,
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
            onCollect: () => _openCollect(
              scope: DebtService.debtInvoices(
                _repository.invoices.where(
                  (inv) =>
                      normalizeKey(inv.clientName) ==
                      normalizeKey(client.name),
                ),
              ),
              clientName: client.name,
            ),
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
                ? 'Aucune facture ne correspond aux filtres.'
                : 'Toutes les factures suivies sont soldées.',
          ),
        ),
      ];
    }
    return [
      for (final invoice in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: AppCard(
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
                    onPressed: () => _openCollect(
                      scope: _clientInvoices(invoice),
                      clientName: invoice.clientName,
                    ),
                    icon: const Icon(Icons.add_card, size: 18),
                    label: const Text('Encaisser'),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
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
                      '${client.invoiceCount} facture'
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

class _DebtCollectSheet extends StatefulWidget {
  final String clientName;
  final List<Invoice> scope;
  final PaymentSettings settings;

  const _DebtCollectSheet({
    required this.clientName,
    required this.scope,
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
    final totalDue = widget.scope.fold<int>(0, (s, inv) => s + inv.balance);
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
    final preview = DebtService.allocate(
      invoices: widget.scope,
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
