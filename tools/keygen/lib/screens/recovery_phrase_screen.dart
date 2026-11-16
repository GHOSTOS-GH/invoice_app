import 'package:flutter/material.dart';

import '../services/mnemonic_identity_service.dart';

class RecoveryPhraseScreen extends StatefulWidget {
  const RecoveryPhraseScreen({
    super.key,
    required this.service,
    required this.words,
    required this.onConfirmed,
    required this.onRestore,
  });

  final MnemonicIdentityService service;
  final List<String> words;
  final Future<void> Function() onConfirmed;
  final VoidCallback onRestore;

  @override
  State<RecoveryPhraseScreen> createState() => _RecoveryPhraseScreenState();
}

class _RecoveryPhraseScreenState extends State<RecoveryPhraseScreen> {
  final List<TextEditingController> _controllers = List.generate(
    3,
    (_) => TextEditingController(),
  );
  RecoveryChallenge? _challenge;
  bool _checking = false;
  bool _showChallenge = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadChallenge();
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadChallenge() async {
    try {
      final challenge = await widget.service.createChallenge();
      if (!mounted) return;
      setState(() => _challenge = challenge);
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    }
  }

  Future<void> _verify() async {
    final challenge = _challenge;
    if (challenge == null || _checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final matches = await widget.service.verifyRecoveryWords(
        challenge,
        _controllers.map((controller) => controller.text).toList(),
      );
      if (!mounted) return;
      if (!matches) {
        setState(() {
          _checking = false;
          _error = 'Un ou plusieurs mots sont incorrects. Réessayez.';
        });
        return;
      }
      await widget.onConfirmed();
      if (!mounted) return;
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.words;
    return Scaffold(
      appBar: AppBar(title: const Text('Votre phrase de récupération')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Notez-les sur papier, dans l’ordre, et gardez le papier en lieu sûr. '
              'Ne les photographiez pas.',
            ),
            const SizedBox(height: 16),
            if (words.isEmpty)
              const Center(child: CircularProgressIndicator())
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = (constraints.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var index = 0; index < words.length; index++)
                        SizedBox(
                          width: itemWidth,
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Text(
                                '${index + 1}. ${words[index]}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 16),
            if (!_showChallenge)
              FilledButton(
                onPressed: words.length == 12 && _challenge != null
                    ? () => setState(() => _showChallenge = true)
                    : null,
                child: const Text('J’ai noté les 12 mots'),
              ),
            if (_showChallenge && _challenge != null) ...[
              const Text(
                'Vérifiez votre note en saisissant les mots demandés.',
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < _challenge!.positions.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _controllers[index],
                    autocorrect: false,
                    textCapitalization: TextCapitalization.none,
                    decoration: InputDecoration(
                      labelText: 'Mot ${_challenge!.positions[index]}',
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _checking ? null : _verify,
                child: _checking
                    ? const CircularProgressIndicator()
                    : const Text('Confirmer la phrase'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: widget.onRestore,
              child: const Text('Restaurer une phrase existante'),
            ),
          ],
        ),
      ),
    );
  }
}
