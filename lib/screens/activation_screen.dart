import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/contact.dart';
import '../formatters/activation_key_input_formatter.dart';
import '../services/demo_service.dart';
import '../services/license_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class ActivationScreen extends StatefulWidget {
  const ActivationScreen({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onActivated,
    this.demoService,
  });

  final LicenseService service;
  final LicenseSnapshot snapshot;
  final Future<void> Function() onActivated;
  final DemoService? demoService;

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final TextEditingController _activationController = TextEditingController();
  static const _activationKeyFormatter = ActivationKeyInputFormatter();
  late final DemoService _demoService =
      widget.demoService ?? DemoService.instance;
  bool _isActivating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _demoService.addListener(_onDemoChanged);
  }

  @override
  void dispose() {
    _demoService.removeListener(_onDemoChanged);
    _activationController.dispose();
    super.dispose();
  }

  void _onDemoChanged() {
    if (mounted) setState(() {});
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

  Future<void> _pasteActivationKey() async {
    final ClipboardData? data;
    try {
      data = await Clipboard.getData('text/plain');
    } on PlatformException catch (error) {
      _showError('Impossible de coller la clé : ${error.message}');
      return;
    } on MissingPluginException {
      _showError('La fonction de collage est indisponible.');
      return;
    }
    if (!mounted) return;
    final value = data?.text?.trim();
    if (value == null || value.isEmpty) {
      _showError('Aucune clé à coller dans le presse-papiers.');
      return;
    }
    final formattedValue = _activationKeyFormatter.formatEditUpdate(
      _activationController.value,
      TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      ),
    );
    setState(() => _activationController.value = formattedValue);
  }

  Future<void> _shareRequestCode() async {
    try {
      await Share.share(
        'Code de demande Facturier : ${widget.snapshot.requestCode.formatted}',
      );
    } on PlatformException catch (error) {
      _showError('Impossible de partager le code : ${error.message}');
      return;
    } on MissingPluginException {
      _showError('La fonction de partage est indisponible.');
      return;
    }
    if (!mounted) return;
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
    final requestCode = widget.snapshot.requestCode.formatted;
    final contactMessage =
        'Bonjour, je souhaite obtenir une clé Facturier. Mon code de demande est $requestCode.';
    final whatsAppUri = Uri.parse(ContactInfo.whatsAppUrl).replace(
      queryParameters: {'text': contactMessage},
    );
    final emailUri = Uri(
      scheme: 'mailto',
      path: ContactInfo.email,
      queryParameters: {
        'subject': 'Clé d’activation Facturier',
        'body': contactMessage,
      },
    );

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Activation requise')),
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
              'Cette application est payante. Pour l’obtenir, contactez '
              '${ContactInfo.displayName} au +221 ${ContactInfo.phoneLabel} '
              'ou par e-mail à ${ContactInfo.email}.',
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
                    OutlinedButton.icon(
                      onPressed: _shareRequestCode,
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Partager le code'),
                    ),
                  ],
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _openContact(
                Uri.parse('tel:${ContactInfo.phoneNumber}'),
              ),
              icon: const Icon(Icons.call_outlined),
              label: const Text('Appeler · +221 ${ContactInfo.phoneLabel}'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openContact(whatsAppUri),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('WhatsApp · +221 ${ContactInfo.phoneLabel}'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openContact(emailUri),
              icon: const Icon(Icons.email_outlined),
              label: const Text(ContactInfo.email),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _activationController,
              enabled: widget.snapshot.isConfigured && !_isActivating,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              inputFormatters: const [_activationKeyFormatter],
              decoration: const InputDecoration(
                labelText: 'Clé d’activation',
                border: OutlineInputBorder(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.snapshot.isConfigured && !_isActivating
                    ? _pasteActivationKey
                    : null,
                icon: const Icon(Icons.content_paste),
                label: const Text('Coller'),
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
            if (_demoService.isActive) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: Navigator.of(context).canPop()
                    ? () => Navigator.of(context).pop()
                    : null,
                child: Text(
                  'Continuer la démo (${_formatRemaining(_demoService.remaining)})',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatRemaining(Duration remaining) {
    final seconds =
        (remaining.inMilliseconds + 999) ~/ Duration.millisecondsPerSecond;
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
