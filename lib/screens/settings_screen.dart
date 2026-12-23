// lib/screens/settings_screen.dart
// Paramètres : liste d'entrées groupées en cartes, chacune ouvrant une
// sous-page dédiée.

import 'package:flutter/material.dart';

import '../config/edition.dart';
import '../models/document_settings.dart';
import '../services/history_service.dart';
import '../services/document_settings_service.dart';
import '../services/invoice_repository.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/theme_controller.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/ui/app_card.dart';
import '../widgets/ui/section_header.dart';
import 'clients_screen.dart';
import 'debts_screen.dart';
import 'settings/appearance_page.dart';
import 'settings/backup_page.dart';
import 'settings/document_page.dart';
import 'settings/help_contact_page.dart';
import 'settings/license_page.dart';
import 'settings/name_history_page.dart';
import 'settings/payments_page.dart';
import 'settings/products_page.dart';
import 'settings/receipt_page.dart';
import 'settings/security_page.dart';
import 'tutorial_screen.dart';

class SettingsScreen extends StatefulWidget {
  /// Appelé après une restauration de données pour rafraîchir les autres écrans.
  final VoidCallback? onDataRestored;

  /// Appelé après une déconnexion (retour à l'écran de connexion).
  final VoidCallback? onLogout;
  final Future<void> Function()? onPasswordChanged;
  final Edition edition;

  const SettingsScreen({
    super.key,
    this.onDataRestored,
    this.onLogout,
    this.onPasswordChanged,
    this.edition = Edition.admin,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final HistoryService _historyService = HistoryService();
  final ProductService _productService = ProductService();
  final InvoiceRepository _repository = InvoiceRepository();

  int _clientCount = 0;
  int _productHistoryCount = 0;
  int _productCount = 0;
  int _invoiceCount = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _repository.addListener(_onRepositoryChanged);
    _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }

  Future<void> _load() async {
    await _repository.load();
    final clients = await _historyService.getClientNames();
    final productNames = await _historyService.getProductNames();
    final products = await _productService.loadProducts();
    if (!mounted) return;
    setState(() {
      _clientCount = clients.length;
      _productHistoryCount = productNames.length;
      _productCount = products.length;
      _invoiceCount = _repository.invoices.length;
    });
  }

  void _onRepositoryChanged() {
    if (!mounted) return;
    setState(() => _invoiceCount = _repository.invoices.length);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (!mounted) return;
    await _load();
  }

  bool _matches(_SettingsTile tile) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return tile.title.toLowerCase().contains(q) ||
        tile.subtitle.toLowerCase().contains(q);
  }

  List<Widget> _filterTiles(List<Widget> tiles) =>
      tiles.whereType<_SettingsTile>().where(_matches).toList();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final docSettings = DocumentSettingsService.settingsNotifier.value;

    final catalog = <Widget>[
      _SettingsTile(
        icon: Icons.person_outline,
        title: 'Clients',
        subtitle: 'Fiches, téléphones et prix spéciaux · '
            '$_clientCount nom(s) mémorisé(s)',
        onTap: () => _open(const ClientsScreen()),
      ),
      _SettingsTile(
        icon: Icons.people_outline,
        title: 'Historique des clients',
        subtitle: '$_clientCount nom(s) mémorisé(s) pour l\'autocomplétion',
        onTap: () => _open(
          const NameHistoryPage(kind: NameHistoryKind.clients),
        ),
      ),
      _SettingsTile(
        icon: Icons.inventory_2_outlined,
        title: 'Historique des articles',
        subtitle: '$_productHistoryCount nom(s) de produit(s) mémorisé(s)',
        onTap: () => _open(
          const NameHistoryPage(kind: NameHistoryKind.products),
        ),
      ),
      _SettingsTile(
        icon: Icons.storefront_outlined,
        title: 'Produits',
        subtitle: '$_productCount produit(s) dans la bibliothèque',
        onTap: () => _open(const ProductsPage()),
      ),
    ];

    final billing = <Widget>[
      _SettingsTile(
        icon: Icons.picture_as_pdf_outlined,
        title: 'Facture (PDF & images)',
        subtitle: 'Entreprise, éléments affichés, modèle, QR et images',
        onTap: () => _open(const DocumentSettingsPage()),
      ),
      _SettingsTile(
        icon: Icons.payments_outlined,
        title: 'Paiements',
        subtitle: 'Suivi, moyens de paiement et modèle de rappel',
        onTap: () => _open(const PaymentsSettingsPage()),
      ),
      _SettingsTile(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Dettes clients',
        subtitle: 'Soldes à encaisser, ancienneté et rappels',
        onTap: () => _open(const DebtsScreen()),
      ),
    ];

    final printing = <Widget>[
      _SettingsTile(
        icon: Icons.print_outlined,
        title: 'Reçu thermique',
        subtitle: 'Boutique, logo, format 58 / 80 mm et imprimante',
        onTap: () => _open(const ReceiptSettingsPage()),
      ),
    ];

    final data = <Widget>[
      _SettingsTile(
        icon: Icons.backup_outlined,
        title: 'Sauvegarde',
        subtitle:
            '$_invoiceCount facture(s) · export CSV, JSON et restauration',
        onTap: () => _open(
          BackupPage(onDataRestored: widget.onDataRestored),
        ),
      ),
    ];

    final clientAccount = <Widget>[
      _SettingsTile(
        icon: Icons.verified_user_outlined,
        title: 'Licence',
        subtitle: 'Statut, code de demande et date d’activation',
        onTap: () => _open(const ClientLicensePage()),
      ),
      _SettingsTile(
        icon: Icons.support_agent_outlined,
        title: 'Aide et contact',
        subtitle: 'Téléphone, e-mail, WhatsApp et version',
        onTap: () => _open(const HelpContactPage()),
      ),
    ];

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          floatingNavBottomInset(context),
        ),
        children: [
          AppCard(
            variant: AppCardVariant.raised,
            onTap: () => _open(const DocumentSettingsPage()),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Image.asset(
                    DocumentSettings.defaultLogoAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.storefront_outlined,
                      color: colors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        docSettings.businessName.trim().isEmpty
                            ? 'Mon entreprise'
                            : docSettings.businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: colors.textStrong,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        docSettings.businessPhone.trim().isEmpty
                            ? 'Touchez pour compléter vos informations'
                            : docSettings.businessPhone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.textMuted,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colors.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Rechercher dans les réglages',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_filterTiles(catalog).isNotEmpty) ...[
            _buildGroup(
              title: 'Catalogue',
              icon: Icons.inventory_2_outlined,
              tiles: _filterTiles(catalog),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (_filterTiles(billing).isNotEmpty) ...[
            _buildGroup(
              title: 'Facturation',
              icon: Icons.receipt_long_outlined,
              tiles: _filterTiles(billing),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (_filterTiles(printing).isNotEmpty) ...[
            _buildGroup(
              title: 'Impression',
              icon: Icons.print_outlined,
              tiles: _filterTiles(printing),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (_filterTiles(data).isNotEmpty) ...[
            _buildGroup(
              title: 'Données',
              icon: Icons.storage_outlined,
              tiles: _filterTiles(data),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (_filterTiles(_applicationTiles(colors)).isNotEmpty) ...[
            _buildGroup(
              title: 'Application',
              icon: Icons.tune,
              tiles: _filterTiles(_applicationTiles(colors)),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (widget.edition.isClient && _filterTiles(clientAccount).isNotEmpty)
            _buildGroup(
              title: 'Compte client',
              icon: Icons.verified_user_outlined,
              tiles: _filterTiles(clientAccount),
            ),
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: Text(
              'Montants en FCFA · Stockage local',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: colors.textMuted),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  List<Widget> _applicationTiles(AppColors colors) => [
              _SettingsTile(
                icon: Icons.palette_outlined,
                title: 'Apparence',
                subtitle: 'Thème Système, Clair ou Sombre',
                trailing: ValueListenableBuilder<ThemeMode>(
                  valueListenable: ThemeController.instance,
                  builder: (context, mode, _) => Text(
                    ThemeController.labelOf(mode),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                onTap: () => _open(const AppearancePage()),
              ),
              _SettingsTile(
                icon: Icons.lock_outline,
                title: 'Sécurité',
                subtitle: widget.edition.isClient
                    ? 'Mot de passe quotidien et session'
                    : 'Identifiant, code et déconnexion',
                onTap: () => _open(
                  SecurityPage(
                    edition: widget.edition,
                    onLogout: widget.onLogout,
                    onPasswordChanged: widget.onPasswordChanged,
                  ),
                ),
              ),
              _SettingsTile(
                icon: Icons.menu_book_outlined,
                title: 'Guide d’utilisation',
                subtitle: 'Découvrez les principales fonctionnalités',
                onTap: () => _open(TutorialScreen(edition: widget.edition)),
              ),
            ];

  Widget _buildGroup({
    required String title,
    required IconData icon,
    required List<Widget> tiles,
  }) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title, icon: icon),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) Divider(height: 1, color: colors.border, indent: 64),
                tiles[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final foreground = colors.textStrong;
    final secondary = colors.textMuted;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: colors.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyLarge?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(color: secondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            if (trailing != null) trailing!,
            if (onTap != null)
              Icon(Icons.chevron_right, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}
