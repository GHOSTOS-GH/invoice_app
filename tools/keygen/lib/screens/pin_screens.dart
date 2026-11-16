import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/mnemonic_identity_service.dart';
import '../services/pin_lock_service.dart';

class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({
    super.key,
    required this.service,
    required this.identityService,
    required this.onConfigured,
  });

  final PinLockService service;
  final MnemonicIdentityService identityService;
  final Future<void> Function() onConfigured;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final _pinController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _configure() async {
    final pin = _pinController.text;
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      setState(() => _error = 'Le PIN doit contenir 4 à 6 chiffres.');
      return;
    }
    if (pin != _confirmationController.text) {
      setState(() => _error = 'Les deux PIN ne correspondent pas.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.configure(pin);
      if (!mounted) return;
      await widget.identityService.finishSetup();
      if (!mounted) return;
      await widget.onConfigured();
      if (!mounted) return;
    } on PinLockException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on IdentityException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible d’enregistrer le PIN sécurisé.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer votre PIN')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Choisissez un PIN de 4 à 6 chiffres.'),
            const SizedBox(height: 16),
            _pinField(_pinController, 'PIN'),
            const SizedBox(height: 12),
            _pinField(_confirmationController, 'Confirmer le PIN'),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _configure,
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Enregistrer le PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pinField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: InputDecoration(labelText: label),
    );
  }
}

class PinUnlockScreen extends StatefulWidget {
  const PinUnlockScreen({
    super.key,
    required this.service,
    required this.onVerified,
    required this.onRestore,
  });

  final PinLockService service;
  final Future<void> Function() onVerified;
  final VoidCallback onRestore;

  @override
  State<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends State<PinUnlockScreen> {
  final _pinController = TextEditingController();
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_checking || _remaining > Duration.zero) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result = await widget.service.verify(_pinController.text);
      if (!mounted) return;
      switch (result.status) {
        case PinAttemptStatus.unlocked:
          await widget.onVerified();
          if (!mounted) return;
        case PinAttemptStatus.incorrect:
          setState(() {
            _error = 'PIN incorrect.';
            _pinController.clear();
          });
        case PinAttemptStatus.locked:
          _startLockout(result.wait);
      }
    } on PinLockException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de vérifier le PIN sécurisé.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _startLockout(Duration wait) {
    _timer?.cancel();
    setState(() {
      _remaining = wait;
      _error = 'Trop de tentatives. Réessayez dans ${_format(wait)}.';
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _remaining - const Duration(seconds: 1);
      setState(() {
        _remaining = next > Duration.zero ? next : Duration.zero;
        if (_remaining == Duration.zero) {
          _error = null;
          timer.cancel();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Déverrouiller Facturier Keygen')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Saisissez votre PIN pour continuer.'),
            const SizedBox(height: 16),
            TextField(
              controller: _pinController,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(labelText: 'PIN'),
              onSubmitted: (_) => _verify(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _checking || _remaining > Duration.zero
                  ? null
                  : _verify,
              child: _checking
                  ? const CircularProgressIndicator()
                  : const Text('Déverrouiller'),
            ),
            TextButton(
              onPressed: widget.onRestore,
              child: const Text('Restaurer avec ma phrase de récupération'),
            ),
          ],
        ),
      ),
    );
  }

  String _format(Duration duration) {
    final seconds = duration.inSeconds;
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
