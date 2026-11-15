import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:license_core/license_core.dart';
import 'package:share_plus/share_plus.dart';

import '../services/mnemonic_identity_service.dart';
import '../services/passphrase_policy.dart';
import '../services/public_key_service.dart';

class SeedBackupScreen extends StatefulWidget {
  const SeedBackupScreen({
    super.key,
    required this.identityService,
    required this.onSeedChanged,
  });

  final MnemonicIdentityService identityService;
  final Future<void> Function() onSeedChanged;

  @override
  State<SeedBackupScreen> createState() => _SeedBackupScreenState();
}

class _SeedBackupScreenState extends State<SeedBackupScreen> {
  final _newPassphraseController = TextEditingController();
  final _confirmationController = TextEditingController();
  final _importPassphraseController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _newPassphraseController.dispose();
    _confirmationController.dispose();
    _importPassphraseController.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    final passphrase = _newPassphraseController.text;
    final policyError = PassphrasePolicy.validate(passphrase);
    if (policyError != null) {
      setState(() => _error = policyError);
      return;
    }
    if (passphrase != _confirmationController.text) {
      setState(
        () => _error = 'Les deux phrases de passe ne correspondent pas.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final seed = await widget.identityService.loadSeed();
      if (!mounted) return;
      final json = await EncryptedSeedBackup.encrypt(
        seed,
        passphrase: passphrase,
      );
      if (!mounted) return;
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode(json)),
        name: 'facturier-key-backup.json',
        mimeType: 'application/json',
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          fileNameOverrides: const ['facturier-key-backup.json'],
          title: 'Sauvegarde chiffrée Facturier',
        ),
      );
      if (!mounted) return;
      _newPassphraseController.clear();
      _confirmationController.clear();
    } on SeedBackupException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de partager la sauvegarde chiffrée.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'Le partage de fichier est indisponible.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    final passphrase = _importPassphraseController.text;
    if (passphrase.length < 12) {
      setState(
        () =>
            _error = 'La phrase de passe doit contenir au moins 12 caractères.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choisir une sauvegarde chiffrée',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (!mounted) return;
      if (file == null) {
        setState(() => _busy = false);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final json = utf8.decode(bytes);
      final seed = await EncryptedSeedBackup.decrypt(
        json,
        passphrase: passphrase,
      );
      if (!mounted) return;
      final details = await PublicKeyService().details(seed);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remplacer la clé actuelle ?'),
          content: Text(
            'L’empreinte restaurée est ${details.fingerprint}. '
            'Cette action modifiera les clés générées ensuite.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restaurer'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true) {
        setState(() => _busy = false);
        return;
      }
      await widget.identityService.replaceSeed(seed);
      if (!mounted) return;
      await widget.onSeedChanged();
      if (!mounted) return;
      _importPassphraseController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clé restaurée depuis la sauvegarde.')),
      );
    } on SeedBackupException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _error = 'Impossible de lire ou enregistrer la sauvegarde.',
      );
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La sélection de fichier est indisponible.');
    } on FormatException {
      if (!mounted) return;
      setState(
        () => _error = 'Le fichier de sauvegarde n’est pas un JSON valide.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegarde chiffrée')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Le fichier ne contient que la graine chiffrée en AES-256-GCM. '
              'Gardez la phrase de passe séparément.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Prénom + nom + chiffres est devinable. Utilisez une phrase '
              'longue et unique.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newPassphraseController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nouvelle phrase de passe (12 caractères minimum)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _confirmationController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmer la phrase de passe',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _exportBackup,
              child: const Text('Chiffrer et partager le fichier'),
            ),
            const Divider(height: 32),
            const Text('Restaurer depuis un fichier JSON chiffré'),
            const SizedBox(height: 8),
            TextField(
              controller: _importPassphraseController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Phrase de passe de la sauvegarde',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _importBackup,
              child: const Text('Choisir et restaurer le fichier'),
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
