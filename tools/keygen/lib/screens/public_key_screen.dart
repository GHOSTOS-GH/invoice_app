import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/public_key_service.dart';

class PublicKeyScreen extends StatefulWidget {
  const PublicKeyScreen({
    super.key,
    required this.seed,
    required this.onRestore,
    required this.onBackup,
  });

  final List<int> seed;
  final VoidCallback onRestore;
  final VoidCallback onBackup;

  @override
  State<PublicKeyScreen> createState() => _PublicKeyScreenState();
}

class _PublicKeyScreenState extends State<PublicKeyScreen> {
  final _service = PublicKeyService();
  PublicKeyDetails? _details;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PublicKeyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed) _load();
  }

  Future<void> _load() async {
    try {
      final details = await _service.details(widget.seed);
      if (!mounted) return;
      setState(() {
        _details = details;
        _error = null;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de calculer la clé publique.');
    }
  }

  Future<void> _copy() async {
    final details = _details;
    if (details == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: details.base32));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Clé publique copiée.')));
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de copier la clé publique.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La fonction de copie est indisponible.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final details = _details;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Cette clé publique doit être transmise au build client :'),
        const SizedBox(height: 8),
        if (details == null && _error == null)
          const Center(child: CircularProgressIndicator()),
        if (details != null) ...[
          SelectableText(
            details.base32,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _copy,
            icon: const Icon(Icons.copy),
            label: const Text('Copier la valeur LICENSE_PUBLIC_KEY'),
          ),
          const SizedBox(height: 16),
          const Text('Empreinte SHA-256'),
          SelectableText(details.fingerprint),
          const SizedBox(height: 8),
          Text(
            details.clientKeyMatches == null
                ? details.clientKeyInvalid
                      ? 'La valeur LICENSE_PUBLIC_KEY fournie à ce build est invalide.'
                      : 'Comparez cette valeur avec LICENSE_PUBLIC_KEY du build client.'
                : details.clientKeyMatches!
                ? 'Correspond à LICENSE_PUBLIC_KEY fourni au build.'
                : 'Ne correspond pas à LICENSE_PUBLIC_KEY fourni au build.',
          ),
        ],
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: widget.onRestore,
          icon: const Icon(Icons.restore),
          label: const Text('Restaurer avec les 12 mots'),
        ),
        OutlinedButton.icon(
          onPressed: widget.onBackup,
          icon: const Icon(Icons.lock_outline),
          label: const Text('Sauvegarde chiffrée'),
        ),
      ],
    );
  }
}
