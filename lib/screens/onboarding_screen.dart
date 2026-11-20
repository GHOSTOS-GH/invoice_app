import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product.dart';
import '../services/auth_service.dart';
import '../services/document_settings_service.dart';
import '../services/product_image_store.dart';
import '../services/product_service.dart';
import '../services/receipt_settings_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/theme_controller.dart';
import '../widgets/ui/app_text_field.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onCompleted,
    this.authService,
    this.documentSettingsService,
    this.receiptSettingsService,
    this.productService,
    this.productImageStore,
    this.imagePicker,
  });

  final Future<void> Function() onCompleted;
  final AuthService? authService;
  final DocumentSettingsService? documentSettingsService;
  final ReceiptSettingsService? receiptSettingsService;
  final ProductService? productService;
  final ProductImageStore? productImageStore;
  final ImagePicker? imagePicker;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _stepCount = 8;
  static const Map<String, String> _feedProductAssets = {
    'Super Ladoum': 'assets/articles/Super Ladoum.jpg',
    'Sorgho': 'assets/articles/Sorgho.jpeg',
    'Son de ble': 'assets/articles/Son de ble.jpeg',
    'Rakkal': 'assets/articles/Rakkal.jpg',
    'Ngogne': 'assets/articles/Ngogne.jpg',
    'Mil': 'assets/articles/Mil.jpg',
    'Melange': 'assets/articles/Melange.jpg',
    'Mais': 'assets/articles/Mais.jpg',
    'Lalo': 'assets/articles/Lalo.jpg',
    'Koppou thiep': 'assets/articles/Koppou thiep.jpg',
    'Jargua': 'assets/articles/Jargua.jpg',
    'Gaar': 'assets/articles/Gaar.jpg',
    'FKS': 'assets/articles/FKS.jpg',
    'Ble': 'assets/articles/Ble.jpg',
    'Aliments Demarrage': 'assets/articles/Aliments Demarrage.jpg',
    'Aliments Croissance': 'assets/articles/Aliments Croissance.jpg',
  };

  final PageController _pageController = PageController();
  final TextEditingController _businessName = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _registration = TextEditingController();
  final TextEditingController _footerLine1 = TextEditingController();
  final TextEditingController _footerLine2 = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _passwordConfirmation = TextEditingController();
  final TextEditingController _productName = TextEditingController();

  late final AuthService _authService = widget.authService ?? AuthService();
  late final DocumentSettingsService _documentSettingsService =
      widget.documentSettingsService ?? DocumentSettingsService.instance;
  late final ReceiptSettingsService _receiptSettingsService =
      widget.receiptSettingsService ?? ReceiptSettingsService();
  late final ProductService _productService =
      widget.productService ?? ProductService();
  late final ProductImageStore _productImageStore =
      widget.productImageStore ?? ProductImageStore.instance;
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();
  late final Set<String> _selectedFeedProducts =
      Set<String>.from(_feedProductAssets.keys);

  int _step = 0;
  ThemeMode _selectedTheme = ThemeController.instance.value;
  bool _showFooter = false;
  bool _passwordProtection = false;
  bool _sellsLivestockFeed = false;
  bool _saving = false;
  bool _selectingLogo = false;
  String? _logoPath;
  String? _error;

  @override
  void dispose() {
    _pageController.dispose();
    _businessName.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    _registration.dispose();
    _footerLine1.dispose();
    _footerLine2.dispose();
    _username.dispose();
    _password.dispose();
    _passwordConfirmation.dispose();
    _productName.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_step == 1 && _businessName.text.trim().isEmpty) {
      setState(() => _error = 'Le nom de l’entreprise est obligatoire.');
      return;
    }
    if (_step == 4 && _passwordProtection && !_validPasswordFields()) return;
    if (_step == _stepCount - 1) {
      await _finish();
      return;
    }
    setState(() => _error = null);
    await _pageController.nextPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
    setState(() => _step++);
  }

  void _back() {
    if (_step == 0 || _saving) return;
    setState(() => _error = null);
    _pageController.previousPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    setState(() => _step--);
  }

  bool _validPasswordFields() {
    final username = _username.text;
    final code = _password.text;
    if (username != username.trim() ||
        username.length < 3 ||
        username.length > 20) {
      setState(() {
        _error =
            'L’identifiant doit contenir 3 à 20 caractères sans espace au début ni à la fin.';
      });
      return false;
    }
    if (code.length < 4 || code.length > 12) {
      setState(() => _error = 'Le code doit contenir 4 à 12 caractères.');
      return false;
    }
    if (code != _passwordConfirmation.text) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return false;
    }
    return true;
  }

  Future<void> _pickLogo() async {
    setState(() {
      _selectingLogo = true;
      _error = null;
    });
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
      );
      if (!mounted) return;
      if (picked == null) return;
      final path = await _documentSettingsService.importLogo(picked.path);
      if (!mounted) return;
      setState(() => _logoPath = path);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Logo impossible à charger : $error');
    } finally {
      if (mounted) setState(() => _selectingLogo = false);
    }
  }

  Future<void> _finish() async {
    if (_businessName.text.trim().isEmpty) {
      setState(() {
        _step = 1;
        _error = 'Le nom de l’entreprise est obligatoire.';
      });
      await _pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      return;
    }
    if (_passwordProtection && !_validPasswordFields()) {
      setState(() => _step = 4);
      await _pageController.animateToPage(
        4,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ThemeController.instance.setMode(_selectedTheme);
      if (!mounted) return;

      final currentDocument = await _documentSettingsService.loadSettings();
      if (!mounted) return;
      final footer = _footerText;
      final document = currentDocument.copyWith(
        businessName: _businessName.text.trim(),
        businessAddress: _address.text.trim(),
        businessPhone: _phone.text.trim(),
        businessEmail: _email.text.trim(),
        businessRegistration: _registration.text.trim(),
        logoPath: _logoPath,
        showLogo: _logoPath == null ? currentDocument.showLogo : true,
        footerLine1: _footerLine1.text.trim(),
        footerLine2: _footerLine2.text.trim(),
        showFooter: _showFooter && footer.isNotEmpty,
      );
      await _documentSettingsService.saveSettings(document);
      if (!mounted) return;

      final currentReceipt = await _receiptSettingsService.loadSettings();
      if (!mounted) return;
      final receipt = currentReceipt.copyWith(
        shopName: _businessName.text.trim(),
        shopAddress: _address.text.trim(),
        shopPhone: _phone.text.trim(),
        shopNinea: _registration.text.trim(),
        footerMessage: footer,
        showFooter: _showFooter && footer.isNotEmpty,
        logoPath: _logoPath,
        showLogo: _logoPath == null ? currentReceipt.showLogo : true,
      );
      await _receiptSettingsService.saveSettings(receipt);
      if (!mounted) return;

      await _saveInitialProducts();
      if (!mounted) return;

      if (_passwordProtection) {
        final result = await _authService.enablePassword(
          _username.text,
          _password.text,
        );
        if (!mounted) return;
        if (result != CredentialChangeResult.success) {
          setState(() {
            _saving = false;
            _error = result == CredentialChangeResult.passwordAlreadyEnabled
                ? 'La protection est déjà activée sur cet appareil.'
                : 'Impossible d’activer le mot de passe. Vérifiez les champs.';
            _step = 4;
          });
          await _pageController.animateToPage(
            4,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
          return;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await prefs.setBool('onboarding_done', true);
      if (!mounted) return;
      await widget.onCompleted();
      if (!mounted) return;
      setState(() => _saving = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Enregistrement impossible : $error';
      });
    }
  }

  Future<void> _saveInitialProducts() async {
    final products = await _productService.loadProducts();
    if (!mounted) return;
    final existingNames =
        products.map((product) => product.name.trim().toLowerCase()).toSet();
    final additions = <Product>[];
    final manualName = _productName.text.trim();
    if (manualName.isNotEmpty) {
      additions.add(
        Product(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: manualName,
        ),
      );
      existingNames.add(manualName.toLowerCase());
    }

    if (_sellsLivestockFeed) {
      var index = 0;
      for (final entry in _feedProductAssets.entries) {
        if (!_selectedFeedProducts.contains(entry.key) ||
            !existingNames.add(entry.key.toLowerCase())) {
          index++;
          continue;
        }

        final asset = await rootBundle.load(entry.value);
        if (!mounted) return;
        final extension = entry.value.substring(entry.value.lastIndexOf('.'));
        final imageName =
            'feed_${DateTime.now().microsecondsSinceEpoch}_$index$extension';
        final bytes = asset.buffer.asUint8List(
          asset.offsetInBytes,
          asset.lengthInBytes,
        );
        await _productImageStore.writeBytes(imageName, bytes);
        if (!mounted) return;
        additions.add(
          Product(
            id: 'feed-${DateTime.now().microsecondsSinceEpoch}-$index',
            name: entry.key,
            imagePath: imageName,
          ),
        );
        index++;
      }
    }

    if (additions.isEmpty) return;
    await _productService.saveProducts([...products, ...additions]);
  }

  void _selectTheme(ThemeMode mode) {
    setState(() => _selectedTheme = mode);
    ThemeController.instance.value = mode;
  }

  String get _footerText => [
        _footerLine1.text.trim(),
        _footerLine2.text.trim(),
      ].where((line) => line.isNotEmpty).join('\n');

  Widget _buildStep(int index) {
    switch (index) {
      case 0:
        return _buildWelcome();
      case 1:
        return _buildBusiness();
      case 2:
        return _buildLogo();
      case 3:
        return _buildFooter();
      case 4:
        return _buildSecurity();
      case 5:
        return _buildTheme();
      case 6:
        return _buildProduct();
      case 7:
        return _buildSummary();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildWelcome() => const _StepContent(
        icon: Icons.waving_hand_outlined,
        title: 'Bienvenue dans Facturier',
        description:
            'Quelques étapes pour personnaliser vos factures et préparer votre boutique.',
        child: Text(
          'Vos informations restent enregistrées sur cet appareil. Vous pourrez les modifier plus tard dans les Paramètres.',
          textAlign: TextAlign.center,
        ),
      );

  Widget _buildBusiness() => _StepContent(
        icon: Icons.storefront_outlined,
        title: 'Votre entreprise',
        description:
            'Les informations renseignées apparaîtront sur vos documents.',
        child: Column(
          children: [
            AppTextField(
              controller: _businessName,
              label: 'Nom de l’entreprise *',
              icon: Icons.storefront_outlined,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _address,
              label: 'Adresse',
              icon: Icons.location_on_outlined,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _phone,
              label: 'Téléphone',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _email,
              label: 'E-mail',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _registration,
              label: 'NINEA / RC',
              icon: Icons.badge_outlined,
              textInputAction: TextInputAction.done,
            ),
          ],
        ),
      );

  Widget _buildLogo() => _StepContent(
        icon: Icons.image_outlined,
        title: 'Votre logo',
        description:
            'Ajoutez le logo de votre boutique, ou passez cette étape.',
        child: Column(
          children: [
            if (_logoPath != null) ...[
              const Icon(Icons.check_circle_outline, size: 40),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _logoPath!.split(RegExp(r'[/\\]')).last,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _selectingLogo ? null : _pickLogo,
                icon: _selectingLogo
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_outlined),
                label: const Text('Choisir un logo'),
              ),
            ),
            TextButton(
              onPressed: _saving ? null : _next,
              child: const Text('Passer'),
            ),
          ],
        ),
      );

  Widget _buildFooter() => _StepContent(
        icon: Icons.format_align_left,
        title: 'Pied de page',
        description: 'Ajoutez un message facultatif au bas de vos documents.',
        child: Column(
          children: [
            AppTextField(
              controller: _footerLine1,
              label: 'Première ligne',
              icon: Icons.short_text,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _footerLine2,
              label: 'Deuxième ligne',
              icon: Icons.short_text,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Afficher le pied de page'),
              value: _showFooter,
              onChanged: (value) => setState(() => _showFooter = value),
            ),
          ],
        ),
      );

  Widget _buildSecurity() => _StepContent(
        icon: Icons.lock_outline,
        title: 'Sécurité',
        description:
            'Choisissez si l’application doit demander un mot de passe une fois par jour.',
        child: RadioGroup<bool>(
          groupValue: _passwordProtection,
          onChanged: (value) =>
              setState(() => _passwordProtection = value ?? false),
          child: Column(
            children: [
              const RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                title: Text('Oui, protéger l’application'),
                value: true,
              ),
              const RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                title: Text('Non, ouvrir directement l’application'),
                value: false,
              ),
              if (_passwordProtection) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Notez bien votre code : il ne peut pas être récupéré.',
                  style: TextStyle(color: AppColors.of(context).warning),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _username,
                  label: 'Identifiant',
                  icon: Icons.person_outline,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _password,
                  label: 'Code (4 à 12 caractères)',
                  icon: Icons.password_outlined,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _passwordConfirmation,
                  label: 'Confirmer le code',
                  icon: Icons.password_outlined,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                ),
              ],
            ],
          ),
        ),
      );

  Widget _buildProduct() => _StepContent(
        icon: Icons.inventory_2_outlined,
        title: 'Premiers produits',
        description:
            'Vendez-vous des aliments pour bétail ? Vous pourrez choisir les '
            'produits à ajouter.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadioGroup<bool>(
              groupValue: _sellsLivestockFeed,
              onChanged: (value) => setState(
                () => _sellsLivestockFeed = value ?? false,
              ),
              child: const Column(
                children: [
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Oui, je vends des aliments de bétail'),
                    value: true,
                  ),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Non'),
                    value: false,
                  ),
                ],
              ),
            ),
            if (_sellsLivestockFeed) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final entry in _feedProductAssets.entries)
                CheckboxListTile(
                  key: ValueKey('feed-product-${entry.key}'),
                  contentPadding: EdgeInsets.zero,
                  value: _selectedFeedProducts.contains(entry.key),
                  title: Text(entry.key),
                  secondary: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      entry.value,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  onChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selectedFeedProducts.add(entry.key);
                      } else {
                        _selectedFeedProducts.remove(entry.key);
                      }
                    });
                  },
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _productName,
              label: 'Autre premier produit (facultatif)',
              icon: Icons.shopping_bag_outlined,
              textInputAction: TextInputAction.done,
            ),
            TextButton(
              onPressed: _saving ? null : _next,
              child: const Text('Passer'),
            ),
          ],
        ),
      );

  Widget _buildTheme() => _StepContent(
        icon: Icons.palette_outlined,
        title: 'Choisissez votre thème',
        description: 'Vous pourrez le modifier plus tard dans Paramètres.',
        child: RadioGroup<ThemeMode>(
          groupValue: _selectedTheme,
          onChanged: (mode) {
            if (mode != null) _selectTheme(mode);
          },
          child: Column(
            children: [
              for (final mode in ThemeMode.values)
                RadioListTile<ThemeMode>(
                  key: ValueKey('theme-mode-${mode.name}'),
                  contentPadding: EdgeInsets.zero,
                  value: mode,
                  title: Text(ThemeController.labelOf(mode)),
                  subtitle: mode == ThemeMode.system
                      ? const Text('Suit le thème du téléphone')
                      : null,
                ),
            ],
          ),
        ),
      );

  Widget _buildSummary() {
    final initialProducts = <String>[
      if (_productName.text.trim().isNotEmpty) _productName.text.trim(),
      if (_sellsLivestockFeed && _selectedFeedProducts.isNotEmpty)
        '${_selectedFeedProducts.length} aliment(s) de bétail',
    ];
    return _StepContent(
      icon: Icons.fact_check_outlined,
      title: 'Tout est prêt',
      description: 'Vérifiez votre configuration avant de commencer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SummaryRow(label: 'Entreprise', value: _businessName.text.trim()),
          if (_phone.text.trim().isNotEmpty)
            _SummaryRow(label: 'Téléphone', value: _phone.text.trim()),
          _SummaryRow(
            label: 'Pied de page',
            value: _showFooter && _footerText.isNotEmpty
                ? 'Activé'
                : 'Désactivé',
          ),
          _SummaryRow(
            label: 'Sécurité',
            value: _passwordProtection
                ? 'Mot de passe quotidien'
                : 'Ouverture directe',
          ),
          _SummaryRow(
            label: 'Thème',
            value: ThemeController.labelOf(_selectedTheme),
          ),
          _SummaryRow(
            label: 'Premiers produits',
            value: initialProducts.isEmpty ? 'Aucun' : initialProducts.join(', '),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Configuration de Facturier')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                children: [
                  Text('Étape ${_step + 1} sur $_stepCount'),
                  const SizedBox(height: AppSpacing.xs),
                  LinearProgressIndicator(value: (_step + 1) / _stepCount),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _stepCount,
                itemBuilder: (context, index) => SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: _buildStep(index),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.danger),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _step == 0 || _saving ? null : _back,
                      child: const Text('Retour'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _next,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _step == _stepCount - 1 ? 'Terminer' : 'Suivant',
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepContent extends StatelessWidget {
  const _StepContent({
    required this.icon,
    required this.title,
    required this.description,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 44, color: AppColors.of(context).primary),
        const SizedBox(height: AppSpacing.md),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          description,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.lg),
        child,
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      );
}
