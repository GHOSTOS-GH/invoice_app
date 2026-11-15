import 'package:bip39_mnemonic/bip39_mnemonic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/mnemonic_identity_service.dart';
import '../services/public_key_service.dart';

class RestorePhraseScreen extends StatefulWidget {
  const RestorePhraseScreen({
    super.key,
    required this.service,
    required this.onRestored,
    this.onCancel,
    this.confirmReplace = false,
  });

  final MnemonicIdentityService service;
  final Future<void> Function() onRestored;
  final VoidCallback? onCancel;
  final bool confirmReplace;

  @override
  State<RestorePhraseScreen> createState() => _RestorePhraseScreenState();
}

class _RestorePhraseScreenState extends State<RestorePhraseScreen> {
  final _controllers = List.generate(12, (_) => TextEditingController());
  final _focusNodes = List.generate(12, (_) => FocusNode());
  final _publicKeyService = PublicKeyService();
  PublicKeyDetails? _details;
  bool _restoring = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final focusNode in _focusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  Future<void> _restore() async {
    if (_restoring) return;
    if (widget.confirmReplace) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remplacer la clé actuelle ?'),
          content: const Text(
            'Les clés générées ensuite utiliseront l’identité restaurée.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remplacer'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true) return;
    }
    final words = _controllers.map((controller) => controller.text.trim());
    if (words.any((word) => word.isEmpty)) {
      setState(() => _error = 'Saisissez les 12 mots de votre phrase.');
      return;
    }
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      await widget.service.restoreFromPhrase(words.join(' '));
      if (!mounted) return;
      final seed = await widget.service.loadSeed();
      if (!mounted) return;
      final details = await _publicKeyService.details(seed);
      if (!mounted) return;
      setState(() => _details = details);
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible d’enregistrer la clé sécurisée.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'Le stockage sécurisé est indisponible.');
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _continue() async {
    await widget.onRestored();
    if (!mounted) return;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final details = _details;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Restaurer une clé'),
        leading: widget.onCancel == null
            ? null
            : IconButton(
                onPressed: widget.onCancel,
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Retour',
              ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Saisissez les 12 mots dans l’ordre. Les suggestions utilisent '
              'la liste BIP-39 anglaise.',
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < _controllers.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _wordField(index),
              ),
            if (details == null)
              FilledButton(
                onPressed: _restoring ? null : _restore,
                child: _restoring
                    ? const CircularProgressIndicator()
                    : const Text('Vérifier et restaurer'),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (details != null) ...[
              const SizedBox(height: 12),
              const Text('Empreinte SHA-256 de la clé publique'),
              SelectableText(details.fingerprint),
              const SizedBox(height: 8),
              Text(
                details.clientKeyMatches == null
                    ? details.clientKeyInvalid
                          ? 'La clé publique définie pour le build client est invalide.'
                          : 'Comparez cette empreinte avec la clé publique du build client.'
                    : details.clientKeyMatches!
                    ? 'La clé correspond au LICENSE_PUBLIC_KEY du build client.'
                    : 'Attention : la clé ne correspond pas au build client.',
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _continue,
                child: const Text('Continuer'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _wordField(int index) {
    return RawAutocomplete<String>(
      textEditingController: _controllers[index],
      focusNode: _focusNodes[index],
      displayStringForOption: (word) => word,
      optionsBuilder: (value) {
        final partial = value.text.trim().toLowerCase();
        if (partial.length < 2) return const Iterable<String>.empty();
        return Language.english.list
            .where((word) => word.startsWith(partial))
            .take(8);
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          autocorrect: false,
          textCapitalization: TextCapitalization.none,
          textInputAction: index == 11
              ? TextInputAction.done
              : TextInputAction.next,
          onSubmitted: (_) => onSubmitted(),
          decoration: InputDecoration(labelText: 'Mot ${index + 1}'),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 280),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(
                      minTileHeight: 48,
                      title: Text(option),
                      onTap: () => onSelected(option),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
