// lib/screens/settings/payments_page.dart
// Paramètres « Paiements » : suivi des nouvelles factures, moyens activés,
// moyen par défaut et modèle de rappel.

import 'package:flutter/material.dart';

import '../../models/payment.dart';
import '../../services/payment_settings_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/ui/ui.dart';

class PaymentsSettingsPage extends StatefulWidget {
  const PaymentsSettingsPage({super.key});

  @override
  State<PaymentsSettingsPage> createState() => _PaymentsSettingsPageState();
}

class _PaymentsSettingsPageState extends State<PaymentsSettingsPage> {
  final PaymentSettingsService _service = PaymentSettingsService.instance;
  final TextEditingController _templateController = TextEditingController();
  PaymentSettings _settings = PaymentSettings.defaults();
  bool _loading = true;
  bool _templateFilled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _templateController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await _service.loadSettings();
    if (!mounted) return;
    if (!_templateFilled) {
      _templateFilled = true;
      _templateController.text = loaded.reminderTemplate;
    }
    setState(() {
      _settings = loaded;
      _loading = false;
    });
  }

  Future<void> _update(PaymentSettings settings) async {
    setState(() => _settings = settings);
    await _service.saveSettings(settings);
  }

  Future<void> _toggleMethod(PaymentMethod method, bool enabled) async {
    final methods = Set<PaymentMethod>.from(_settings.enabledMethods);
    if (enabled) {
      methods.add(method);
    } else {
      if (methods.length == 1) {
        AppSnack.info(
          context,
          'Au moins un moyen de paiement doit rester activé',
        );
        return;
      }
      methods.remove(method);
    }
    var defaultMethod = _settings.defaultMethod;
    if (!methods.contains(defaultMethod)) {
      defaultMethod = methods.first;
    }
    await _update(
      _settings.copyWith(
        enabledMethods: methods,
        defaultMethod: defaultMethod,
      ),
    );
  }

  Future<void> _saveTemplate() async {
    final text = _templateController.text.trim();
    final template = text.isEmpty
        ? PaymentSettings.defaultReminderTemplate
        : text;
    if (text.isEmpty) _templateController.text = template;
    await _update(_settings.copyWith(reminderTemplate: template));
    if (!mounted) return;
    AppSnack.success(context, 'Modèle de rappel enregistré');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final methods = PaymentMethod.values.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final enabled = _settings.enabledMethods;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Paiements')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const SectionHeader(
                  title: 'Suivi des paiements',
                  icon: Icons.payments_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 20, color: colors.info),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Les nouvelles factures sont créées sans paiement '
                          'initial. Pour suivre ou encaisser un paiement, ouvrez '
                          'la facture puis touchez « Suivre le paiement ».',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textBody,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(
                  title: 'Moyens de paiement',
                  icon: Icons.account_balance_wallet_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      for (final method in methods)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: enabled.contains(method),
                          title: Text(method.label),
                          onChanged: (value) =>
                              _toggleMethod(method, value ?? false),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<PaymentMethod>(
                        key: ValueKey(
                          'default-method-${_settings.defaultMethod.name}-${enabled.length}',
                        ),
                        initialValue: enabled.contains(_settings.defaultMethod)
                            ? _settings.defaultMethod
                            : enabled.first,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Moyen par défaut',
                        ),
                        items: [
                          for (final method in methods)
                            if (enabled.contains(method))
                              DropdownMenuItem(
                                value: method,
                                child: Text(method.label),
                              ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          _update(_settings.copyWith(defaultMethod: value));
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(
                  title: 'Rappel WhatsApp',
                  icon: Icons.chat_outlined,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _templateController,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Modèle de rappel',
                          helperText:
                              'Variables : {client} {montant} {nombre} {refs} {boutique}',
                          helperMaxLines: 3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: _saveTemplate,
                        icon: const Icon(Icons.check, size: 20),
                        label: const Text('Enregistrer le modèle'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
    );
  }
}
