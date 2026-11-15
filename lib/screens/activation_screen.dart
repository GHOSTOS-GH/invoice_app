import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/license_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onActivated,
  });

  final LicenseService service;
  final LicenseSnapshot snapshot;
  final Future<void> Function() onActivated;

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  static const String _email = 'mohamed.mbodian047@gmail.com';
  static const String _phoneLabel = '+221 76 842 41 44';
  static const String _whatsAppNumber = '221768424144';

  final TextEditingController _activationController = TextEditingController();
  bool _isActivating = false;
  String? _errorMessage;

  @override
  void dispose() {
    _activationController.dispose();
    super.dispose();
  }

  Future<void> _copyRequestCode() async {
    try {
      await Clipboard.setData(
        ClipboardData(text: widget.snapshot.requestCode.formatted),
      );
    } on PlatformException catch (error) {
      _showError('Impossible de copier le code : ${error.message}');
      return;
    } on MissingPluginException {
      _showError('La fonction de copie est indisponible.');
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Code de demande copié.')),
    );
  }

  Future<void> _activate() async {
    setState(() {
      _isActivating = true;
      _errorMessage = null;
    });
    final LicenseActivationResult result;
    try {
      result = await widget.service.activate(_activationController.text);
    } on LicenseIdentityException catch (error) {
      if (!mounted) return;
      setState(() {
        _isActivating = false;
        _errorMessage = error.message;
      });
      return;
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _isActivating = false;
        _errorMessage = 'Erreur de stockage : ${error.message}';
      });
      return;
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _isActivating = false;
        _errorMessage = 'Un service requis est indisponible.';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _isActivating = false);

    switch (result) {
      case LicenseActivationResult.activated:
        await widget.onActivated();
        if (!mounted) return;
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      case LicenseActivationResult.configurationMissing:
        setState(() {
          _errorMessage =
              'L’activation n’est pas configurée dans cette version.';
        });
      case LicenseActivationResult.invalidFormat:
        setState(() {
          _errorMessage = 'Le format de la clé d’activation est invalide.';
        });
      case LicenseActivationResult.invalidSignature:
        setState(() {
          _errorMessage =
              'Cette clé ne correspond pas à cet appareil ou à ce produit.';
        });
    }
  }

  Future<void> _openContact(Uri uri) async {
    final bool launched;
    try {
      launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException catch (error) {
      _showError('Impossible d’ouvrir le contact : ${error.message}');
      return;
    } on MissingPluginException {
      _showError('La fonction de contact est indisponible.');
      return;
    }
    if (!mounted) return;
    if (!launched) {
      _showError('Impossible d’ouvrir l’application de contact.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final configurationError = widget.snapshot.configurationError;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Activer Facturier')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Icon(
              Icons.verified_user_outlined,
              size: 56,
              color: colors.primary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Activation hors ligne',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Envoyez ce code de demande pour recevoir une clé liée à '
              'cet appareil.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  children: [
                    const Text('Code de demande'),
                    const SizedBox(height: AppSpacing.xs),
                    SelectableText(
                      widget.snapshot.requestCode.formatted,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: _copyRequestCode,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copier le code'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _activationController,
              enabled: widget.snapshot.isConfigured && !_isActivating,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Clé d’activation',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: widget.snapshot.isConfigured && !_isActivating
                  ? _activate
                  : null,
              child: _isActivating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Activer'),
            ),
            if (configurationError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                configurationError,
                style: TextStyle(color: colors.danger),
                textAlign: TextAlign.center,
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _errorMessage!,
                style: TextStyle(color: colors.danger),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Obtenir une clé d’activation',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => _openContact(
                Uri.https(
                  'wa.me',
                  '/$_whatsAppNumber',
                  {
                    'text': 'Bonjour, je souhaite obtenir une clé d’activation.'
                  },
                ),
              ),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('WhatsApp · $_phoneLabel'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openContact(
                Uri(
                  scheme: 'mailto',
                  path: _email,
                  queryParameters: {'subject': 'Clé d’activation Facturier'},
                ),
              ),
              icon: const Icon(Icons.email_outlined),
              label: const Text(_email),
            ),
          ],
        ),
      ),
    );
  }
}
