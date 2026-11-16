import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:license_core/license_core.dart';
import 'package:share_plus/share_plus.dart';

import '../models/sale_record.dart';
import '../services/activation_generation_service.dart';
import '../services/history_service.dart';

class ActivationGeneratorScreen extends StatefulWidget {
  const ActivationGeneratorScreen({
    super.key,
    required this.service,
    required this.onGenerated,
  });

  final ActivationGenerationService service;
  final VoidCallback onGenerated;

  @override
  State<ActivationGeneratorScreen> createState() =>
      _ActivationGeneratorScreenState();
}

class _ActivationGeneratorScreenState extends State<ActivationGeneratorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _requestCodeController = TextEditingController();
  final _clientNameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  SaleRecord? _result;
  bool _alreadyGenerated = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _requestCodeController.dispose();
    _clientNameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    final amount = _amountController.text.isEmpty
        ? 0
        : int.tryParse(_amountController.text);
    if (amount == null) {
      setState(() => _error = 'Le prix doit être un montant entier en FCFA.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await widget.service.generate(
        requestCode: _requestCodeController.text,
        clientName: _clientNameController.text,
        paidAmount: amount,
        note: _noteController.text,
      );
      if (!mounted) return;
      setState(() {
        _result = result.record;
        _alreadyGenerated = result.alreadyGenerated;
      });
      widget.onGenerated();
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on HistoryException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible d’enregistrer la vente.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyKey() async {
    final result = _result;
    if (result == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: result.activationKey.value));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Clé copiée.')));
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de copier la clé.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La fonction de copie est indisponible.');
    }
  }

  Future<void> _shareKey() async {
    final result = _result;
    if (result == null) return;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Clé d’activation Facturier : ${result.activationKey.value}',
          title: 'Clé d’activation Facturier',
        ),
      );
      if (!mounted) return;
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Impossible de partager la clé.');
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _error = 'La feuille de partage est indisponible.');
    }
  }

  TextEditingValue _normalizeCode(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final compact = newValue.text.toUpperCase().replaceAll(
      RegExp(r'[\s-]'),
      '',
    );
    String normalized;
    try {
      normalized = CrockfordBase32.normalize(compact);
    } on FormatException {
      normalized = compact;
    }
    return TextEditingValue(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
    );
  }

  String? _validateCode(String? value) {
    try {
      RequestCode.parse(value ?? '');
      return null;
    } on FormatException catch (error) {
      return error.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _requestCodeController,
                validator: _validateCode,
                inputFormatters: [
                  TextInputFormatter.withFunction(_normalizeCode),
                ],
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Code de demande',
                  hintText: 'Ex. 01234-56789',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _clientNameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom du client (facultatif)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: const InputDecoration(
                  labelText: 'Prix payé en FCFA (facultatif)',
                  suffixText: 'FCFA',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (facultatif)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _generate,
                child: _busy
                    ? const CircularProgressIndicator()
                    : const Text('Générer la clé'),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (result != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _alreadyGenerated
                        ? 'Déjà généré le ${DateFormat('dd/MM/yyyy à HH:mm', 'fr_FR').format(result.createdAt.toLocal())}'
                        : 'Clé générée avec succès',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Code : ${result.requestCode.formatted}'),
                  const SizedBox(height: 8),
                  SelectableText(
                    result.activationKey.value,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _copyKey,
                    icon: const Icon(Icons.copy),
                    label: const Text('Copier'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _shareKey,
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Partager (WhatsApp)'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
