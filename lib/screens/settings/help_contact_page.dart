import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/contact.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class HelpContactPage extends StatelessWidget {
  const HelpContactPage({super.key});

  static const String _appVersion = '1.0.0+1';

  Future<void> _open(BuildContext context, Uri uri) async {
    final bool launched;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      _showMessage(context, 'Ouverture impossible : ${error.message}');
      return;
    } on MissingPluginException {
      if (!context.mounted) return;
      _showMessage(context, 'La fonction de contact est indisponible.');
      return;
    }
    if (!context.mounted) return;
    if (!launched) _showMessage(context, 'Aucune application compatible.');
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Aide et contact')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Besoin d’aide ?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Contactez-nous par téléphone, e-mail ou WhatsApp.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => _open(
                      context,
                      Uri.parse('tel:${ContactInfo.phoneNumber}'),
                    ),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Appeler · +221 76 842 41 44'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        _open(context, Uri.parse(ContactInfo.whatsAppUrl)),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('Écrire sur WhatsApp'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(
                      context,
                      Uri(
                        scheme: 'mailto',
                        path: ContactInfo.email,
                      ),
                    ),
                    icon: const Icon(Icons.email_outlined),
                    label: const Text(ContactInfo.email),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: ListTile(
              leading: Icon(Icons.info_outline, color: colors.primary),
              title: const Text('Version de l’application'),
              subtitle: const Text(_appVersion),
            ),
          ),
        ],
      ),
    );
  }
}
