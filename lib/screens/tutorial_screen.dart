import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/edition.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, this.onCompleted, this.edition});

  final Future<void> Function()? onCompleted;

  /// Édition courante : le guide s'adapte (admin ou client).
  final Edition? edition;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

List<_TutorialPage> _buildPages(Edition edition) => [
      const _TutorialPage(
        icon: Icons.receipt_long_outlined,
        title: 'Créer une facture',
        description:
            'Depuis l’Accueil, touchez le bouton « + » central. Saisissez le client, ajoutez les articles, choisissez le paiement (non payé, acompte ou payé en totalité) puis vérifiez le total.',
      ),
      const _TutorialPage(
        icon: Icons.inventory_2_outlined,
        title: 'Articles et produits',
        description:
            'Ajoutez des lignes directement ou choisissez des produits enregistrés dans votre bibliothèque. Vos produits fréquents apparaissent en premier.',
      ),
      const _TutorialPage(
        icon: Icons.price_change_outlined,
        title: 'Retrouver vos prix',
        description:
            'Le prix d’un article est proposé dans cet ordre : prix spécial du client, dernier prix vendu à ce client, puis prix par défaut du produit. Sans aucune source, le prix est à confirmer (1 FCFA à l’ajout).',
      ),
      const _TutorialPage(
        icon: Icons.check_circle_outline,
        title: 'Finaliser',
        description:
            'Relisez les quantités, les prix et le paiement, puis touchez « Finaliser ». Une coche de succès confirme l’enregistrement avant l’ouverture de l’Historique.',
      ),
      const _TutorialPage(
        icon: Icons.payments_outlined,
        title: 'Paiements',
        description:
            'Enregistrez un acompte ou un paiement total dès la création. Depuis le détail d’une facture, encaissez le reste ou soldez en un geste ; les badges Payée, Acompte et Impayée restent lisibles dans l’Historique.',
      ),
      const _TutorialPage(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Dettes',
        description:
            'L’écran Dettes regroupe les soldes par client ou par facture, avec l’ancienneté, l’encaissement réparti sur plusieurs factures et le rappel WhatsApp prérempli.',
      ),
      const _TutorialPage(
        icon: Icons.people_outline,
        title: 'Clients',
        description:
            'Chaque fiche client mémorise le téléphone, l’adresse, une note et des prix spéciaux par produit. Le total dépensé et la liste des factures y sont rappelés.',
      ),
      const _TutorialPage(
        icon: Icons.text_fields_outlined,
        title: 'Montant en lettres',
        description:
            'Dans Réglages → Facture (PDF & images), activez le montant en lettres et personnalisez la phrase « Arrêtée la présente facture à la somme de » pour vos documents.',
      ),
      const _TutorialPage(
        icon: Icons.manage_search_outlined,
        title: 'Historique',
        description:
            'Recherchez une facture, filtrez par statut, paiement ou prix à confirmer, sélectionnez plusieurs lignes pour agir en groupe, ou faites glisser une carte pour changer son statut.',
      ),
      const _TutorialPage(
        icon: Icons.edit_note_outlined,
        title: 'Détail et archivage',
        description:
            'Ouvrez une facture pour consulter les paiements, encaisser, la modifier, la dupliquer, l’archiver ou la supprimer. Le tampon PAYÉE apparaît sur le PDF d’une facture soldée.',
      ),
      const _TutorialPage(
        icon: Icons.ios_share_outlined,
        title: 'Partager vos factures',
        description:
            'Exportez en PDF, PNG ou JPG et informez le client sur WhatsApp. Un bandeau signale les prix à confirmer ; sur WhatsApp, le PDF est pratique, ou choisissez « Document » pour une image nette.',
      ),
      const _TutorialPage(
        icon: Icons.print_outlined,
        title: 'Reçu thermique',
        description:
            'Préparez un reçu pour une imprimante thermique compatible (Bluetooth ou Wi-Fi) et choisissez le format papier 58 ou 80 mm dans les paramètres.',
      ),
      const _TutorialPage(
        icon: Icons.bar_chart_outlined,
        title: 'Statistiques',
        description:
            'Suivez l’évolution de vos factures, le chiffre d’affaires, l’encaissé et le reste à encaisser depuis l’onglet Stats, avec un accès direct aux dettes.',
      ),
      const _TutorialPage(
        icon: Icons.tune_outlined,
        title: 'Réglages de facture',
        description:
            'Personnalisez les coordonnées, le logo, les éléments visibles, le montant en lettres, le tampon PAYÉE, le pied de page et le style de vos documents.',
      ),
      const _TutorialPage(
        icon: Icons.palette_outlined,
        title: 'Apparence',
        description:
            'Dans Réglages → Apparence, choisissez le thème Système, Clair ou Sombre, la variante sombre profonde et l’une des six couleurs d’accent.',
      ),
      const _TutorialPage(
        icon: Icons.backup_outlined,
        title: 'Sauvegarde et restauration',
        description:
            'Exportez régulièrement vos données et conservez la sauvegarde dans un endroit sûr pour pouvoir la restaurer. Les anciennes sauvegardes restent compatibles.',
      ),
      _TutorialPage(
        icon: Icons.verified_user_outlined,
        title: 'Sécurité et licence',
        description: edition.isClient
            ? 'La licence et le mode démo sont accessibles depuis Réglages → Licence. Le mot de passe quotidien est facultatif ; consultez Aide et contact pour toute question.'
            : 'L’identifiant et le code de connexion sont modifiables dans Réglages → Sécurité. Le mot de passe quotidien est facultatif et la déconnexion se fait au même endroit.',
      ),
    ];

class _TutorialScreenState extends State<TutorialScreen> {
  late final List<_TutorialPage> _pages =
      _buildPages(widget.edition ?? Edition.current);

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
              child: Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 4,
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
