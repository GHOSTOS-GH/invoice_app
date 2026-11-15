import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, this.onCompleted});

  final Future<void> Function()? onCompleted;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  static const List<_TutorialPage> _pages = [
    _TutorialPage(
      icon: Icons.receipt_long_outlined,
      title: 'Créer une facture',
      description:
          'Saisissez le nom du client, ajoutez les articles et vérifiez le total avant d’enregistrer.',
    ),
    _TutorialPage(
      icon: Icons.inventory_2_outlined,
      title: 'Articles et produits',
      description:
          'Ajoutez des lignes directement ou choisissez des produits enregistrés dans votre bibliothèque.',
    ),
    _TutorialPage(
      icon: Icons.price_change_outlined,
      title: 'Retrouver vos prix',
      description:
          'Un prix par défaut peut être défini pour un produit. Le dernier prix utilisé pour un client est aussi proposé.',
    ),
    _TutorialPage(
      icon: Icons.check_circle_outline,
      title: 'Finaliser',
      description:
          'Relisez les quantités, les prix et les éventuelles remises, puis enregistrez la facture.',
    ),
    _TutorialPage(
      icon: Icons.manage_search_outlined,
      title: 'Historique',
      description:
          'Recherchez une facture, filtrez la liste et faites glisser une ligne pour changer son statut.',
    ),
    _TutorialPage(
      icon: Icons.edit_note_outlined,
      title: 'Détail et archivage',
      description:
          'Ouvrez une facture pour consulter ses informations, la modifier ou l’archiver.',
    ),
    _TutorialPage(
      icon: Icons.ios_share_outlined,
      title: 'Partager vos factures',
      description:
          'Exportez en PDF, PNG ou JPG. Sur WhatsApp, le PDF est pratique ; pour une image, choisissez « Document » afin de conserver sa qualité.',
    ),
    _TutorialPage(
      icon: Icons.print_outlined,
      title: 'Reçu thermique',
      description:
          'Préparez un reçu pour une imprimante thermique compatible et choisissez le format papier dans les paramètres.',
    ),
    _TutorialPage(
      icon: Icons.bar_chart_outlined,
      title: 'Statistiques',
      description:
          'Suivez l’évolution de vos factures et de vos montants depuis l’onglet Statistiques.',
    ),
    _TutorialPage(
      icon: Icons.tune_outlined,
      title: 'Réglages de facture',
      description:
          'Personnalisez les coordonnées, le logo, les éléments visibles, le pied de page et le style de vos documents.',
    ),
    _TutorialPage(
      icon: Icons.backup_outlined,
      title: 'Sauvegarde et restauration',
      description:
          'Exportez régulièrement vos données et conservez la sauvegarde dans un endroit sûr pour pouvoir la restaurer.',
    ),
    _TutorialPage(
      icon: Icons.verified_user_outlined,
      title: 'Sécurité et licence',
      description:
          'Le mot de passe quotidien est facultatif. Pour toute question sur la licence, consultez la page Aide et contact.',
    ),
  ];

  final PageController _controller = PageController();
  int _index = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    await prefs.setBool('tutorial_done', true);
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    await widget.onCompleted?.call();
  }

  Future<void> _next() async {
    if (_index == _pages.length - 1) {
      await _complete();
      return;
    }
    await _controller.nextPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Guide d’utilisation')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(
                  _pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: index == _index ? 18 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: index == _index ? colors.primary : colors.border,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      children: [
                        Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.10),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            page.icon,
                            size: 48,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          page.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          page.description,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: _finishing ? null : _complete,
                      child: const Text('Passer'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _finishing ? null : _next,
                      child: Text(
                        _index == _pages.length - 1 ? 'Commencer' : 'Suivant',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorialPage {
  const _TutorialPage({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}
