// lib/screens/new_invoice_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/invoice.dart';
import '../models/product.dart';
import '../services/storage_service.dart';
import '../services/history_service.dart';
import '../services/client_price_index.dart';
import '../services/client_service.dart';
import '../services/payment_settings_service.dart';
import '../services/invoice_repository.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../utils/text_utils.dart';
import '../widgets/product_grid_sheet.dart';
import '../widgets/last_price_hint.dart';
import '../widgets/payment_status_badge.dart';
import '../widgets/motion/motion.dart';
import '../widgets/ui/ui.dart';
import 'package:intl/intl.dart';

enum _PaymentChoice { unpaid, deposit, full }

class NewInvoiceScreen extends StatefulWidget {
  final VoidCallback onInvoiceCreated;
  final Invoice? initialInvoice;

  /// Affiche la coche de succès puis ferme l'écran (parcours plein écran).
  final bool showSuccessCheck;

  const NewInvoiceScreen({
    super.key,
    required this.onInvoiceCreated,
    this.initialInvoice,
    this.showSuccessCheck = false,
  });

  @override
  State<NewInvoiceScreen> createState() => _NewInvoiceScreenState();
}

class _NewInvoiceScreenState extends State<NewInvoiceScreen>
    with WidgetsBindingObserver {
  final _clientNameController = TextEditingController();
  final _storageService = StorageService();
  final _historyService = HistoryService();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<InvoiceItem> _items = [];
  List<Product> _frequentProducts = const [];
  bool _sheetOpen = false;
  bool _isLoading = false;
  final FocusNode _clientFocusNode = FocusNode();
  final TextEditingController _depositController = TextEditingController();
  PaymentSettings _paymentSettings = PaymentSettings.defaults();
  _PaymentChoice _paymentChoice = _PaymentChoice.unpaid;
  PaymentMethod _depositMethod = PaymentMethod.especes;

  // Nom appliqué par une suggestion : tant que le champ garde ce texte, la
  // liste de suggestions reste fermée (elle ne se rouvre pas au focus).
  String? _lastAppliedClientName;
  bool _clientOptionsSuppressed = false;

  @override
  void initState() {
    super.initState();
    _loadFrequentProducts();
    WidgetsBinding.instance.addObserver(this);
    _clientNameController.addListener(_onClientNameChanged);
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    _paymentSettings = await PaymentSettingsService.instance.loadSettings();
    await ClientService.instance.load();
    if (!mounted) return;
    _depositMethod = _paymentSettings.defaultMethod;
    if (widget.initialInvoice != null) {
      _clientNameController.text = widget.initialInvoice!.clientName;
      _items.addAll(
        widget.initialInvoice!.items.map((item) => item.copyWith()),
      );
    } else {
      final draft = await _storageService.loadDraft();
      if (!mounted) return;
      if (draft != null) {
        // Un brouillon peut avoir un client vide : ne remplace pas le champ
        // par une chaîne vide inutile.
        if (draft.clientName.trim().isNotEmpty) {
          _clientNameController.text = draft.clientName;
        }
        _items.addAll(draft.items);
      }
      final extra = await _storageService.loadDraftExtra();
      if (!mounted) return;
      if (extra != null && draft != null) {
        final rawChoice = extra['draft_payment_choice'];
        for (final choice in _PaymentChoice.values) {
          if (choice.name == rawChoice) _paymentChoice = choice;
        }
        final rawAmount = extra['draft_deposit_amount'];
        if (rawAmount is String) _depositController.text = rawAmount;
        final rawMethod = extra['draft_deposit_method'];
        final parsed = PaymentMethod.fromName(rawMethod as String?);
        if (_paymentSettings.enabledMethods.contains(parsed)) {
          _depositMethod = parsed;
        }
      }
    }
    // Garantit que les derniers prix sont disponibles (chargement unique).
    await InvoiceRepository().load();
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveDraft();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Sauvegarde avant de libérer les contrôleurs : _saveDraft lit encore
    // le nom du client.
    _saveDraft();
    _clientNameController.removeListener(_onClientNameChanged);
    _clientNameController.dispose();
    _clientFocusNode.dispose();
    _depositController.dispose();
    super.dispose();
  }

  Future<void> _saveDraft() async {
    if (_items.isEmpty && _clientNameController.text.trim().isEmpty) {
      await _storageService.clearDraft();
      return;
    }
    // Le nom vide est autorisé dans le brouillon : « Client inconnu » ne doit
    // pas être stocké à la place d'un champ resté vide.
    final draft = Invoice(
      id: 'draft',
      clientName: _clientNameController.text.trim(),
      createdAt: DateTime.now(),
      items: List.from(_items),
    );
    await _storageService.saveDraft(draft, extra: <String, dynamic>{
      'draft_payment_choice': _paymentChoice.name,
      'draft_deposit_amount': _depositController.text,
      'draft_deposit_method': _depositMethod.name,
    });
  }

  // ---------- Client ----------

  void _onClientNameChanged() {
    if (!mounted) return;
    final text = _clientNameController.text;
    setState(() {
      if (_lastAppliedClientName != null &&
          text.trim() != _lastAppliedClientName) {
        // L'utilisateur retape : les suggestions redeviennent disponibles.
        _lastAppliedClientName = null;
        _clientOptionsSuppressed = false;
      }
    });
  }

  /// Suggestions calculées de façon SYNCHRONE (aucun await, donc aucune course).
  Iterable<String> _buildClientOptions(TextEditingValue value) {
    if (_clientOptionsSuppressed) return const <String>[];
    final query = normalizeKey(value.text);
    if (query.isEmpty) return const <String>[];

    final names = ClientPriceIndex().clientNames();
    // Nom déjà complet : plus rien à proposer, la liste reste fermée.
    if (names.any((name) => normalizeKey(name) == query)) {
      return const <String>[];
    }

    final matches = <String>[];
    for (final name in names) {
      if (normalizeKey(name).contains(query)) matches.add(name);
    }

    // Les noms qui commencent par la recherche d'abord ; à égalité, l'ordre de
    // l'index (du plus récent au plus ancien) est conservé.
    final ranked = matches.asMap().entries.toList()
      ..sort((a, b) {
        final aStarts = normalizeKey(a.value).startsWith(query) ? 0 : 1;
        final bStarts = normalizeKey(b.value).startsWith(query) ? 0 : 1;
        if (aStarts != bStarts) return aStarts - bStarts;
        return a.key - b.key;
      });
    return ranked.map((entry) => entry.value).take(6).toList();
  }

  /// Seul client connu commençant par la saisie courante (quand elle n'est pas
  /// encore résolue) : affiché en aide discrète sous le champ.
  String? get _singleStartingClient {
    final query = normalizeKey(_clientNameController.text);
    if (query.isEmpty) return null;
    final names = ClientPriceIndex().clientNames();
    if (names.any((name) => normalizeKey(name) == query)) return null;
    final starts =
        names.where((name) => normalizeKey(name).startsWith(query)).toList();
    return starts.length == 1 ? starts.single : null;
  }

  void _applyClientName(String name) {
    _lastAppliedClientName = name;
    _clientOptionsSuppressed = true;
    _clientNameController.text = name;
    if (!mounted) return;
    setState(() {});
  }

  // ---------- Articles ----------

  /// Ouvre la feuille « Nouvel article » (bottom sheet) : la liste et le
  /// total suivent dès la validation.
  Future<void> _loadFrequentProducts() async {
    final products = await ProductService().loadProducts();
    final counts = <String, int>{};
    for (final invoice in InvoiceRepository().invoices) {
      for (final item in invoice.items) {
        final key = normalizeKey(item.name);
        counts[key] = (counts[key] ?? 0) + item.quantity;
      }
    }
    final ranked = products.where((p) => (counts[normalizeKey(p.name)] ?? 0) > 0).toList()
      ..sort((a, b) =>
          (counts[normalizeKey(b.name)] ?? 0).compareTo(counts[normalizeKey(a.name)] ?? 0));
    if (!mounted) return;
    setState(() => _frequentProducts = ranked.take(8).toList());
  }

  Widget _buildFrequentProducts() {
    if (_frequentProducts.isEmpty || _sheetOpen) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt, size: 16, color: colors.primary),
              const SizedBox(width: 4),
              Text(
                'Produits fréquents',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.textBody,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final product in _frequentProducts) ...[
                  AppChip(
                    label: product.name,
                    icon: Icons.add,
                    onSelected: (_) =>
                        _openAddItemSheet(initialProduct: product),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openAddItemSheet({Product? initialProduct}) {
    FocusScope.of(context).unfocus();
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null) return;

    setState(() => _sheetOpen = true);
    late PersistentBottomSheetController controller;
    controller = scaffold.showBottomSheet(
      (sheetContext) => _AddItemSheet(
        clientController: _clientNameController,
        initialProduct: initialProduct,
        onAdd: (item) {
          controller.close();
          _onItemAdded(item);
        },
        onClose: () => controller.close(),
      ),
    );
    controller.closed.whenComplete(() {
      if (!mounted) return;
      setState(() => _sheetOpen = false);
    });
  }

  void _onItemAdded(InvoiceItem item) {
    if (!mounted) return;
    setState(() => _items.add(item));
    _historyService.saveProductName(item.name);
    _saveDraft();
  }

  void _editItem(int index) {
    showDialog(
      context: context,
      builder: (_) => _ItemEditDialog(
        item: _items[index],
        onSave: (updated) {
          if (!mounted) return;
          setState(() => _items[index] = updated);
          _saveDraft();
        },
      ),
    );
  }

  /// Retrait immédiat + possibilité d'annuler : l'article retrouve alors sa
  /// position d'origine. Le brouillon est sauvegardé dans les deux cas.
  void _removeItem(InvoiceItem item) {
    final index = _items.indexWhere((candidate) => candidate.id == item.id);
    if (index == -1) return;

    HapticFeedback.lightImpact();
    setState(() => _items.removeAt(index));
    _saveDraft();

    AppSnack.show(
      context,
      'Article supprimé',
      actionLabel: 'ANNULER',
      onAction: () {
        if (!mounted) return;
        setState(() {
          final position = index.clamp(0, _items.length);
          _items.insert(position, item);
        });
        _saveDraft();
      },
    );
  }

  /// Facture en cours de saisie : le total affiché est toujours son
  /// `payableTotal` (cet écran ne gère ni remise ni TVA).
  Invoice get _previewInvoice => Invoice(
        id: 'draft',
        clientName: _clientNameController.text.trim(),
        createdAt: DateTime.now(),
        items: List.from(_items),
      );

  /// Paiements créés à la finalisation selon le choix de la carte
  /// « Paiement ». null = facture non suivie.
  List<Payment>? _plannedPayments(Invoice invoice) {
    if (!_paymentSettings.trackNewInvoices) return null;
    final now = DateTime.now();
    switch (_paymentChoice) {
      case _PaymentChoice.unpaid:
        return const <Payment>[];
      case _PaymentChoice.deposit:
        final amount = int.tryParse(_depositController.text.trim()) ?? 0;
        if (amount <= 0) return const <Payment>[];
        return [
          Payment(amount: amount, date: now, method: _depositMethod),
        ];
      case _PaymentChoice.full:
        final amount = invoice.payableTotal;
        if (amount <= 0) return const <Payment>[];
        return [
          Payment(amount: amount, date: now, method: _depositMethod),
        ];
    }
  }

  Future<void> _openClientInfoSheet() async {
    final name = _clientNameController.text.trim();
    if (name.isEmpty) return;
    final client = ClientService.instance.findByName(name);
    final phone = TextEditingController(text: client?.phone ?? '');
    final address = TextEditingController(text: client?.address ?? '');
    final note = TextEditingController(text: client?.note ?? '');
    try {
      await showAppSheet<void>(
        context: context,
        builder: (sheetContext) => SingleChildScrollView(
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
                title: 'Infos du client',
                subtitle: name,
                icon: Icons.person_outline,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone',
                  prefixIcon: Icon(Icons.phone_outlined, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: address,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  prefixIcon: Icon(Icons.place_outlined, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      await ClientService.instance.saveInfo(
        name,
        phone: phone.text,
        address: address.text,
        note: note.text,
      );
    } finally {
      phone.dispose();
      address.dispose();
      note.dispose();
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _finalizeInvoice() async {
    if (_items.isEmpty) {
      AppSnack.info(
        context,
        'Ajoutez au moins un article avant de finaliser',
      );
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isLoading = true);

    final clientName = _clientNameController.text.trim().isEmpty
        ? 'Client inconnu'
        : _clientNameController.text.trim();

    final baseInvoice = Invoice(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      clientName: clientName,
      createdAt: DateTime.now(),
      items: List.from(_items),
    );
    final invoice = baseInvoice.copyWith(
      payments: _plannedPayments(baseInvoice),
    );

    try {
      await InvoiceRepository().add(invoice);
      if (clientName != 'Client inconnu') {
        await _historyService.saveClientName(clientName);
      }
      await _storageService.clearDraft();

      if (!mounted) return;

      setState(() {
        _clientNameController.clear();
        _items.clear();
        _isLoading = false;
        _paymentChoice = _PaymentChoice.unpaid;
        _depositController.clear();
        _depositMethod = _paymentSettings.defaultMethod;
      });

      if (widget.showSuccessCheck && mounted) {
        await _showSuccessAndClose(invoice.id);
      } else {
        AppSnack.success(context, 'Facture enregistrée avec succès !');
        widget.onInvoiceCreated();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppSnack.error(context, 'Erreur lors de la sauvegarde: $e');
    }
  }

  Future<void> _showSuccessAndClose(String invoiceId) async {
    final colors = AppColors.of(context);
    unawaited(
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'Facture enregistrée',
        barrierColor: colors.overlay,
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (dialogContext, _, __) => Center(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              boxShadow: [
                BoxShadow(color: colors.shadow, blurRadius: 30),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SuccessCheck(size: 84, color: colors.success),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Facture enregistrée',
                  style: Theme.of(dialogContext)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: colors.textStrong),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).maybePop();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(invoiceId);
    } else {
      widget.onInvoiceCreated();
    }
  }

  /// Efface le brouillon, en demandant confirmation quand il contient des
  /// articles.
  Future<void> _clearDraft() async {
    if (_items.isNotEmpty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          title: const Text('Effacer le brouillon ?'),
          content: Text(
            'Le brouillon contient ${_items.length} article'
            '${_items.length > 1 ? 's' : ''}. Cette action est irréversible.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'Effacer',
                style: TextStyle(color: AppColors.of(context).danger),
              ),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    await _storageService.clearDraft();
    if (!mounted) return;
    setState(() {
      _clientNameController.clear();
      _items.clear();
      _paymentChoice = _PaymentChoice.unpaid;
      _depositController.clear();
    });
    AppSnack.neutral(context, 'Brouillon effacé');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: colors.canvas,
      appBar: AppBar(
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Fermer',
                onPressed: () {
                  _saveDraft();
                  Navigator.of(context).maybePop();
                },
              )
            : null,
        title: const Text('Nouvelle Facture'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Effacer le brouillon',
            onPressed: _clearDraft,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Ajouter un article',
            onPressed: _openAddItemSheet,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(
          children: [
            _buildClientSection(),
            Expanded(
              // La carte Paiement vit dans la zone défilante (sous les
              // articles) : elle reste au-dessus de la barre de total sans
              // jamais écraser la liste sur un écran bas ou en paysage.
              child: _items.isEmpty
                  ? SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildFrequentProducts(),
                          _buildEmptyState(),
                          if (_paymentSettings.trackNewInvoices)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                0,
                                AppSpacing.lg,
                                AppSpacing.lg,
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.md),
                                child: _buildPaymentCard(),
                              ),
                            ),
                        ],
                      ),
                    )
                  : _buildItemsList(),
            ),
            StickyTotalBar(
              total: _previewInvoice.payableTotal,
              itemCount: _items.length,
              actionLabel: 'Finaliser',
              isLoading: _isLoading,
              onAction: _items.isEmpty ? null : _finalizeInvoice,
              onAddItem: _openAddItemSheet,
              provisionalCount: _items.where((item) => item.isProvisional).length,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClientSection() {
    final colors = AppColors.of(context);

    return Container(
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClientAvatar(name: _clientNameController.text),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _buildClientField()),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                tooltip: 'Infos du client',
                onPressed: _clientNameController.text.trim().isEmpty
                    ? null
                    : _openClientInfoSheet,
              ),
            ],
          ),
          if (_clientFichePhone != null) _buildPhoneChip(_clientFichePhone!),
          if (_singleStartingClient != null)
            _buildExistingClientLine(_singleStartingClient!),
        ],
      ),
    );
  }

  String? get _clientFichePhone {
    final fiche =
        ClientService.instance.findByName(_clientNameController.text.trim());
    final phone = fiche?.phone?.trim();
    return (phone == null || phone.isEmpty) ? null : phone;
  }

  Widget _buildPhoneChip(String phone) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.phone_outlined, size: 16, color: colors.success),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              phone,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.textBody,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final methods = _paymentSettings.enabledMethods.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final selectedMethod = methods.contains(_depositMethod)
        ? _depositMethod
        : methods.first;

    Widget choiceChip(_PaymentChoice choice, String label) {
      final selected = _paymentChoice == choice;
      return InkWell(
        onTap: () {
          setState(() => _paymentChoice = choice);
          _saveDraft();
        },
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
            border: Border.all(
              color: selected ? colors.primary : colors.border,
            ),
          ),
          child: Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: selected ? colors.primary : colors.textBody,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Container(
      color: colors.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, size: 18, color: colors.primary),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Paiement',
                style: textTheme.titleSmall?.copyWith(
                  color: colors.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              choiceChip(_PaymentChoice.unpaid, 'Non payé'),
              choiceChip(_PaymentChoice.deposit, 'Acompte'),
              choiceChip(_PaymentChoice.full, 'Payé en totalité'),
            ],
          ),
          if (_paymentChoice == _PaymentChoice.deposit) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _depositController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onChanged: (_) => _saveDraft(),
                    decoration: const InputDecoration(
                      labelText: 'Montant de l’acompte (FCFA)',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<PaymentMethod>(
                    key: ValueKey('deposit-method-${selectedMethod.name}'),
                    initialValue: selectedMethod,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Moyen',
                      isDense: true,
                    ),
                    items: [
                      for (final method in methods)
                        DropdownMenuItem(
                          value: method,
                          child: Text(
                            method.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _depositMethod = value);
                      _saveDraft();
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClientField() {
    final colors = AppColors.of(context);
    return RawAutocomplete<String>(
      textEditingController: _clientNameController,
      focusNode: _clientFocusNode,
      optionsBuilder: _buildClientOptions,
      displayStringForOption: (option) => option,
      onSelected: (option) => _applyClientName(option),
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => onFieldSubmitted(),
          decoration: const InputDecoration(
            labelText: 'Nom du client (optionnel)',
            hintText: 'Ex. Aïssatou Diop',
            prefixIcon: Icon(Icons.person_outline, size: 20),
          ),
        );
      },
      optionsViewBuilder: (context, onSelect, options) {
        if (_clientOptionsSuppressed) return const SizedBox.shrink();
        final entries = options.toList();
        if (entries.isEmpty) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(AppRadius.md),
            color: colors.surface,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: 220,
                maxWidth: MediaQuery.sizeOf(context).width - 32,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: entries.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final name = entries[i];
                  return ListTile(
                    key: ValueKey('client-option-$name'),
                    dense: true,
                    leading: Icon(
                      Icons.history,
                      size: 18,
                      color: colors.textMuted,
                    ),
                    title: Text(
                      name,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    onTap: () => onSelect(name),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildExistingClientLine(String name) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: InkWell(
        onTap: () => _applyClientName(name),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            children: [
              Icon(Icons.person_search, size: 16, color: colors.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Client existant : $name — Utiliser',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.textBody,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return EmptyState(
      icon: Icons.shopping_cart_outlined,
      title: 'Aucun article',
      message: 'Ajoutez votre premier article pour construire la facture.',
      actionLabel: 'Ajouter un article',
      onAction: _openAddItemSheet,
    );
  }

  Widget _buildItemsList() {
    final showPaymentCard = _paymentSettings.trackNewInvoices;
    final hasFrequent = _frequentProducts.isNotEmpty;
    final headerCount = hasFrequent ? 1 : 0;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        0,
        AppSpacing.sm,
        0,
        AppSpacing.lg,
      ),
      itemCount: headerCount + _items.length + (showPaymentCard ? 1 : 0),
      itemBuilder: (context, rawIndex) {
        if (hasFrequent && rawIndex == 0) {
          return _buildFrequentProducts();
        }
        final index = rawIndex - headerCount;
        if (index == _items.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: _buildPaymentCard(),
            ),
          );
        }
        final item = _items[index];
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: FadeSlideIn(
            index: index < 8 ? index : 8,
            child: Dismissible(
              key: ValueKey(item.id),
              direction: DismissDirection.endToStart,
              background: _buildDismissBackground(),
              onDismissed: (_) => _removeItem(item),
              child: _buildItemCard(item, index),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDismissBackground() {
    final colors = AppColors.of(context);
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.danger,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Icon(Icons.delete_outline, color: colors.surface, size: 22),
    );
  }

  Widget _buildItemCard(InvoiceItem item, int index) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(Icons.shopping_bag_outlined,
                color: colors.primary, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.textStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${item.quantity} × ${formatNumber(item.unitPrice)} FCFA',
                  style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Sous-total : ${formatCurrency(item.subtotal)}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.isProvisional) ...[
                  const SizedBox(height: AppSpacing.xs),
                  ProvisionalBadge(onTap: () => _editItem(index)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: colors.primary,
            onPressed: () => _editItem(index),
            tooltip: 'Modifier',
          ),
        ],
      ),
    );
  }
}

class _PriceSuggestion {
  final int? price;
  final String? source;
  final DateTime? date;

  const _PriceSuggestion({this.price, this.source, this.date});
}

/// Feuille « Nouvel article » : produit, quantité, prix et dernier prix.
class _AddItemSheet extends StatefulWidget {
  final TextEditingController clientController;
  final ValueChanged<InvoiceItem> onAdd;
  final VoidCallback onClose;
  final Product? initialProduct;

  const _AddItemSheet({
    required this.clientController,
    required this.onAdd,
    required this.onClose,
    this.initialProduct,
  });

  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  Product? _selectedProduct;
  bool _priceTouched = false;
  bool _rememberPrice = false;
  String? _quantityError;

  @override
  void initState() {
    super.initState();
    widget.clientController.addListener(_onClientChanged);
    if (widget.initialProduct != null) {
      _selectedProduct = widget.initialProduct;
      _syncSuggestedPrice();
    }
  }

  @override
  void dispose() {
    widget.clientController.removeListener(_onClientChanged);
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  String? get _resolvedClientName {
    final text = widget.clientController.text.trim();
    final query = normalizeKey(text);
    if (query.isEmpty) return null;
    final fiche = ClientService.instance.findByName(text);
    if (fiche != null) return fiche.name;
    for (final name in ClientPriceIndex().clientNames()) {
      if (normalizeKey(name) == query) return name;
    }
    return null;
  }

  /// Priorité : prix spécial du client > dernière vente à ce client > prix par
  /// défaut du produit > vide (1 FCFA à l'ajout).
  _PriceSuggestion get _suggestion {
    final product = _selectedProduct;
    if (product == null) return const _PriceSuggestion();
    final client = _resolvedClientName;
    if (client != null) {
      final special = ClientService.instance.specialPriceFor(
        client,
        product.name,
      );
      if (special != null && special > 0) {
        return _PriceSuggestion(price: special, source: 'Prix spécial');
      }
      final sale = ClientPriceIndex().lastSale(client, product.name);
      if (sale != null) {
        final date =
            DateFormat('dd/MM/yyyy', 'fr_FR').format(sale.date);
        return _PriceSuggestion(
          price: sale.price,
          date: sale.date,
          source: 'Dernier prix, le $date',
        );
      }
    }
    final defaultPrice = product.defaultPrice;
    if (defaultPrice != null && defaultPrice > 0) {
      return _PriceSuggestion(
        price: defaultPrice,
        source: 'Prix par défaut',
      );
    }
    return const _PriceSuggestion();
  }

  void _syncSuggestedPrice() {
    if (_priceTouched) return;
    final text = _suggestion.price?.toString() ?? '';
    if (_priceController.text == text) return;
    _priceController.text = text;
  }

  /// Le client saisi derrière la feuille doit rafraîchir l'encart et le prix.
  void _onClientChanged() {
    if (!mounted) return;
    setState(() {
      _rememberPrice = false;
      _syncSuggestedPrice();
    });
  }

  void _openProductGrid() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      builder: (ctx) => ProductGridSheet(
        onProductSelected: (product) {
          if (!mounted) return;
          setState(() {
            final isSameProduct = _selectedProduct?.id == product.id;
            _selectedProduct = product;
            if (!isSameProduct) {
              // Nouveau produit : le pré-remplissage redevient autorisé.
              _priceTouched = false;
              _rememberPrice = false;
              _syncSuggestedPrice();
            }
          });
        },
      ),
    );
  }

  Future<void> _submit() async {
    final quantity = int.tryParse(_quantityController.text.trim());
    final rawPrice = int.tryParse(_priceController.text.trim());
    // Prix vide ou nul : 1 FCFA par défaut (choix utilisateur), modifiable
    // ensuite depuis la liste des articles.
    final price = (rawPrice == null || rawPrice <= 0) ? 1 : rawPrice;

    setState(() {
      _quantityError = (quantity == null || quantity <= 0)
          ? 'Quantité obligatoire (entier supérieur à 0)'
          : null;
    });

    if (_selectedProduct == null) {
      AppSnack.info(context, 'Veuillez sélectionner un produit');
      return;
    }

    // Quantité invalide : la feuille reste ouverte, l'article n'est pas ajouté.
    if (_quantityError != null) return;

    final productName = _selectedProduct!.name;
    final client = _resolvedClientName;
    if (_rememberPrice && client != null) {
      await ClientService.instance.setSpecialPrice(client, productName, price);
      if (!mounted) return;
    }

    final item = InvoiceItem(
      name: productName,
      quantity: quantity!,
      unitPrice: price,
    );
    widget.onAdd(item);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selectedProduct = _selectedProduct;
    final suggestion = _suggestion;
    final resolvedClient = _resolvedClientName;
    final enteredPrice = int.tryParse(_priceController.text.trim());
    final canRemember = resolvedClient != null &&
        selectedProduct != null &&
        enteredPrice != null &&
        enteredPrice > 0 &&
        enteredPrice != suggestion.price;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.add_box_outlined, color: colors.primary, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Nouvel article',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.textStrong,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Fermer',
                  onPressed: widget.onClose,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            InkWell(
              onTap: _openProductGrid,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: colors.textMuted, size: 20),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        selectedProduct?.name ??
                            'Appuyez pour choisir un produit',
                        style: textTheme.bodyLarge?.copyWith(
                          color: selectedProduct != null
                              ? colors.textStrong
                              : colors.textMuted,
                        ),
                      ),
                    ),
                    Icon(Icons.expand_more, color: colors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            QuantityStepper(
              controller: _quantityController,
              onChanged: (_) {
                if (_quantityError != null) {
                  setState(() => _quantityError = null);
                }
              },
            ),
            if (_quantityError != null)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.xs,
                  left: AppSpacing.xs,
                ),
                child: Text(
                  _quantityError!,
                  style: textTheme.bodySmall?.copyWith(color: colors.danger),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) {
                // Saisie manuelle : le pré-remplissage ne doit plus écraser.
                _priceTouched = true;
                setState(() {});
              },
              decoration: const InputDecoration(
                labelText: 'Prix unitaire (FCFA)',
                prefixIcon: Icon(Icons.payments_outlined, size: 20),
                helperText: 'Laisser vide = 1 FCFA (à modifier plus tard)',
              ),
            ),
            LastPriceHint(
              lastPrice: suggestion.price,
              lastDate: suggestion.date,
              sourceLabel: suggestion.source,
              clientName: resolvedClient ?? widget.clientController.text,
              onUsePrice: suggestion.price == null
                  ? null
                  : () {
                      setState(() {
                        _priceController.text =
                            suggestion.price.toString();
                        _priceTouched = true;
                      });
                    },
            ),
            if (canRemember)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _rememberPrice,
                onChanged: (value) =>
                    setState(() => _rememberPrice = value ?? false),
                title: Text(
                  'Mémoriser ce prix pour $resolvedClient',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textBody,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check, size: 20),
              label: const Text('Ajouter l\'article'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemEditDialog extends StatefulWidget {
  final InvoiceItem item;
  final Function(InvoiceItem) onSave;

  const _ItemEditDialog({required this.item, required this.onSave});

  @override
  State<_ItemEditDialog> createState() => _ItemEditDialogState();
}

class _ItemEditDialogState extends State<_ItemEditDialog> {
  late TextEditingController _nameController;
  late TextEditingController _quantityController;
  late TextEditingController _priceController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item.name);
    _quantityController =
        TextEditingController(text: widget.item.quantity.toString());
    _priceController =
        TextEditingController(text: widget.item.unitPrice.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _save() {
    final quantity = int.tryParse(_quantityController.text);
    final price = int.tryParse(_priceController.text);
    if (quantity == null || quantity <= 0 || price == null || price <= 0) {
      AppSnack.error(context, 'Valeurs invalides');
      return;
    }
    final updated = widget.item.copyWith(
      name: _nameController.text.trim().isEmpty
          ? 'Sans nom'
          : _nameController.text.trim(),
      quantity: quantity,
      unitPrice: price,
    );
    widget.onSave(updated);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Modifier l\'article'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Quantité'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration:
                        const InputDecoration(labelText: 'Prix unitaire'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}
