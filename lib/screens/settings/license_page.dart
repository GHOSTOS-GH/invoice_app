import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/license_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class ClientLicensePage extends StatefulWidget {
  const ClientLicensePage({super.key, this.service});

  final LicenseService? service;

  @override
  State<ClientLicensePage> createState() => _ClientLicensePageState();
}

class _ClientLicensePageState extends State<ClientLicensePage> {
  late final LicenseService _service = widget.service ?? LicenseService();
  LicenseSnapshot? _snapshot;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final snapshot = await _service.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Chargement de la licence impossible : $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final snapshot = _snapshot;
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Licence')),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: _load,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            )
          : snapshot == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  snapshot.isLicensed
                                      ? Icons.verified_outlined
                                      : Icons.error_outline,
                                  color: snapshot.isLicensed
                                      ? colors.success
                                      : colors.warning,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    snapshot.isLicensed
                                        ? 'Licence activée'
                                        : 'Licence non activée',
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'Code de demande',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SelectableText(
                              snapshot.requestCode.formatted,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                  ),
                            ),
                            if (snapshot.activatedAt != null) ...[
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                'Date d’activation',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                DateFormat.yMMMMd('fr_FR')
                                    .format(snapshot.activatedAt!),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!snapshot.deviceBound) ...[
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        color: colors.warning.withValues(alpha: 0.10),
                        child: const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Text(
                            'Cet appareil utilise un identifiant de repli. La licence peut ne pas être conservée après la suppression des données de l’application.',
                          ),
                        ),
                      ),
                    ],
                    if (!snapshot.isConfigured) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        snapshot.configurationError ??
                            'La configuration de la licence est incomplète.',
                        style: TextStyle(color: colors.danger),
                      ),
                    ],
                  ],
                ),
    );
  }
}
