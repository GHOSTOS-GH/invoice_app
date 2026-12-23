// lib/screens/client_detail_screen.dart
// Fiche client : coordonnées, chiffres, factures, prix spéciaux et infos.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/client.dart';
import '../models/invoice.dart';
import '../models/manual_debt.dart';
import '../models/product.dart';
import '../services/client_service.dart';
import '../services/contact_launcher.dart';
import '../services/history_service.dart';
import '../services/invoice_repository.dart';
import '../services/manual_debt_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';
import '../widgets/product_grid_sheet.dart';
import '../widgets/ui/ui.dart';
import 'invoice_detail_screen.dart';

class ClientDetailScreen extends StatefulWidget {
  const ClientDetailScreen({
    super.key,
    required this.clientName,
    this.onInvoiceUpdated,
    this.contactLauncher,
  });

  final String clientName;
  final VoidCallback? onInvoiceUpdated;
  final ContactLauncher? contactLauncher;

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  final InvoiceRepository _repository = InvoiceRepository();
  final ClientService _clientService = ClientService.instance;
  final ManualDebtService _manualService = ManualDebtService.instance;
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  late final ContactLauncher _launcher =
      widget.contactLauncher ?? ContactLauncher();
  final Map<String, String> _productNames = {};
  bool _controllersFilled = false;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_onChanged);
    _clientService.addListener(_onFicheChanged);
    _manualService.addListener(_onChanged);
    _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_onChanged);
    _clientService.removeListener(_onFicheChanged);
    _manualService.removeListener(_onChanged);
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onFicheChanged() {
    if (!mounted) return;
    _fillControllers();
    setState(() {});
  }

  Future<void> _load() async {
    await _repository.load();
    if (!_clientService.isLoaded) await _clientService.load();
    await _manualService.load();
    await HistoryService().getClientNames();
    final products = await ProductService().loadProducts();
    if (!mounted) return;
    _productNames.clear();
    for (final Product product in products) {
      _productNames[normalizeKey(product.name)] = product.name;
    }
    _fillControllers();
    setState(() {});
  }

  void _fillControllers() {
    final fiche = _fiche;
    if (fiche == null || _controllersFilled) return;
    _controllersFilled = true;
    _phoneController.text = fiche.phone ?? '';
    _addressController.text = fiche.address ?? '';
    _noteController.text = fiche.note ?? '';
  }

  Client? get _fiche => _clientService.findByName(widget.clientName);

  String get _displayName => _fiche?.name ?? widget.clientName.trim();

  List<Invoice> get _invoices {
    final key = normalizeKey(widget.clientName);
    return _repository.invoices
        .where((inv) => normalizeKey(inv.clientName) == key)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  int get _totalSpent =>
      _invoices.fold(0, (sum, inv) => sum + inv.payableTotal);

  List<ManualDebt> get _manualDebts {
    final key = normalizeKey(widget.clientName);
    return _manualService.debts
        .where((debt) => normalizeKey(debt.clientName) == key)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  int get _debt =>
      _invoices
          .where((inv) => inv.isPaymentTracked)
          .fold<int>(0, (sum, inv) => sum + inv.balance) +
      _manualDebts.fold<int>(0, (sum, debt) => sum + debt.balance);

  DateTime? get _lastPurchase {
    final list = _invoices;
    return list.isEmpty ? null : list.first.createdAt;
  }

  String? get _phone {
    final phone = _fiche?.phone?.trim();
    return (phone == null || phone.isEmpty) ? null : phone;
  }

  Future<void> _call() async {
    final ok = await _launcher.openCall(_phone);
    if (!mounted) return;
    if (!ok) {
      AppSnack.error(
        context,
        'Impossible de lancer l’appel. Vérifiez le numéro du client.',
      );
    }
  }

  Future<void> _whatsApp() async {
    final ok = await _launcher.openWhatsApp(
      _phone,
      'Bonjour $_displayName,',
    );
    if (!mounted) return;
    if (!ok) {
      AppSnack.error(
        context,
        'Impossible d’ouvrir WhatsApp. Vérifiez le numéro du client.',
      );
    }
  }

  Future<void> _saveInfo() async {
    await _clientService.saveInfo(
      widget.clientName,
      phone: _phoneController.text,
      address: _addressController.text,
      note: _noteController.text,
    );
    if (!mounted) return;
    AppSnack.success(context, 'Infos du client enregistrées');
  }

  Future<void> _deleteFiche() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: const Text('Supprimer la fiche client ?'),
        content: const Text(
          'La fiche (téléphone, adresse, note, prix spéciaux) sera supprimée. '
          'Les factures sont conservées.',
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
    await _clientService.delete(widget.clientName);
    if (!mounted) return;
    _controllersFilled = false;
    _phoneController.clear();
    _addressController.clear();
    _noteController.clear();
    AppSnack.neutral(context, 'Fiche supprimée');
  }

  Future<void> _addSpecialPrice() async {
    Product? selected;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      builder: (ctx) => ProductGridSheet(
        onProductSelected: (product) => selected = product,
      ),
    );
    if (selected == null || !mounted) return;
    final price = await _askPrice(selected!);
    if (price == null || !mounted) return;
    await _clientService.setSpecialPrice(
      widget.clientName,
      selected!.name,
      price,
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<int?> _askPrice(Product product) async {
    final existing =
        _fiche?.specialPrices[normalizeKey(product.name)];
    final controller = TextEditingController(
      text: existing == null ? '' : existing.toString(),
    );
    try {
      return await showDialog<int>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          title: Text('Prix spécial — ${product.name}'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Prix (FCFA)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                final price = int.tryParse(controller.text.trim());
                Navigator.pop(dialogContext, price);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _editSpecialPrice(String productKey, int price) async {
    final productName = _productNames[productKey] ?? productKey;
    final value = await _askPrice(
      Product(id: productKey, name: productName, defaultPrice: price),
    );
    if (value == null || !mounted) return;
    await _clientService.setSpecialPrice(
      widget.clientName,
      productName,
      value,
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _removeSpecialPrice(String productKey) async {
    final productName = _productNames[productKey] ?? productKey;
    await _clientService.removeSpecialPrice(widget.clientName, productName);
    if (!mounted) return;
    setState(() {});
  }

  void _openInvoice(Invoice invoice) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoiceDetailScreen(
          invoice: invoice,
          onInvoiceUpdated: widget.onInvoiceUpdated ?? () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final fiche = _fiche;
    final specialPrices = fiche?.specialPrices ?? const <String, int>{};
    final hasPhone = _phone != null;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: colors.canvas,
        appBar: AppBar(title: Text(_displayName)),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: colors.surface,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClientAvatar(name: _displayName, size: 52),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          _displayName,
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.textStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: hasPhone ? _call : null,
                          icon: const Icon(Icons.phone_outlined, size: 18),
                          label: const Text('Appeler'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: hasPhone ? _whatsApp : null,
                          icon: const Icon(Icons.chat_outlined, size: 18),
                          label: const Text('WhatsApp'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    children: [
                      _Stat(label: 'Factures', value: '${_invoices.length}'),
                      _Stat(
                        label: 'Total dépensé',
                        value: formatCurrency(_totalSpent),
                      ),
                      _Stat(
                        label: 'Dernier achat',
                        value: _lastPurchase == null
                            ? '—'
                            : DateFormat('dd/MM/yyyy', 'fr_FR')
                                .format(_lastPurchase!),
                      ),
                      _Stat(
                        label: 'Solde dû',
                        value: formatCurrency(_debt),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Factures'),
                Tab(text: 'Créances'),
                Tab(text: 'Prix spéciaux'),
                Tab(text: 'Infos'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildInvoicesTab(),
                  _buildManualDebtsTab(),
                  _buildPricesTab(specialPrices),
                  _buildInfosTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoicesTab() {
    final invoices = _invoices;
    if (invoices.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Aucune facture',
        message: 'Les factures de ce client apparaîtront ici.',
      );
    }
    final colors = AppColors.of(context);
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: invoices.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final invoice = invoices[index];
        return AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          onTap: () => _openInvoice(invoice),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${invoice.id.length >= 6 ? invoice.id.substring(invoice.id.length - 6) : invoice.id}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('dd/MM/yyyy', 'fr_FR')
                          .format(invoice.createdAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                    invoice.payableTotal,
                    size: AmountSize.small,
                    color: colors.textStrong,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  StatusBadge(status: invoice.status, compact: true),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildManualDebtsTab() {
    final debts = _manualDebts;
    if (debts.isEmpty) {
      return const EmptyState(
        icon: Icons.request_quote_outlined,
        title: 'Aucune créance manuelle',
        message: 'Les créances ajoutées pour ce client apparaîtront ici.',
      );
    }
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        for (final debt in debts)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppCard(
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
                                  'Créance ${refOfId(debt.id)}',
                                  style: textTheme.titleSmall?.copyWith(
                                    color: colors.textStrong,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Manuelle',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              DateFormat('dd/MM/yyyy', 'fr_FR')
                                  .format(debt.createdAt),
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AmountText(
                        debt.balance,
                        size: AmountSize.small,
                        color: debt.balance > 0
                            ? colors.danger
                            : colors.success,
                      ),
                    ],
                  ),
                  if (debt.note != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      debt.note!,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textBody,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    debt.isPaid
                        ? 'Soldée'
                        : 'Payé ${formatCurrency(debt.paidTotal)} sur '
                            '${formatCurrency(debt.amount)}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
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
          ),
      ],
    );
  }

  String refOfId(String id) =>
      id.length >= 6 ? '#${id.substring(id.length - 6)}' : '#$id';

  Widget _buildPricesTab(Map<String, int> prices) {
    final colors = AppColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        OutlinedButton.icon(
          onPressed: _addSpecialPrice,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Ajouter un prix spécial'),
        ),
        const SizedBox(height: AppSpacing.md),
        if (prices.isEmpty)
          Text(
            'Aucun prix spécial. Le prix sera prérempli avec le dernier prix '
            'ou le prix par défaut du produit.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                ),
          )
        else
          for (final entry in prices.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _productNames[entry.key] ?? entry.key,
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: colors.textStrong,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                          Text(
                            formatCurrency(entry.value),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: 'Modifier le prix',
                      onPressed: () =>
                          _editSpecialPrice(entry.key, entry.value),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      color: colors.danger,
                      tooltip: 'Supprimer le prix',
                      onPressed: () => _removeSpecialPrice(entry.key),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildInfosTab() {
    final fiche = _fiche;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Téléphone',
            prefixIcon: Icon(Icons.phone_outlined, size: 20),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Adresse',
            prefixIcon: Icon(Icons.place_outlined, size: 20),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _noteController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Note',
            prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          onPressed: _saveInfo,
          icon: const Icon(Icons.check, size: 20),
          label: const Text('Enregistrer'),
        ),
        if (fiche != null) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _deleteFiche,
            icon: Icon(Icons.delete_outline,
                size: 18, color: AppColors.of(context).danger),
            label: Text(
              'Supprimer la fiche',
              style: TextStyle(color: AppColors.of(context).danger),
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: textTheme.titleSmall?.copyWith(
              color: colors.textStrong,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}
