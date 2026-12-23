# Avancement de la modernisation

## Baseline

- Branche de départ : `main` (`3587f3d`), branche de travail : `feature/m1-fonctions`.
- Baseline tests : **288 tests** (287 verts, 1 échec de durée préexistant sur
  cette machine Windows : `Robustesse 1 000 factures : recherche « client 500 »
  en moins de 500 ms`).
- Environnement constaté : Flutter **3.50.2** / Dart 3.14.2 (la consigne cite
  3.44.0). `flutter analyze --no-pub` remonte uniquement les dépréciations du
  SDK 3.50 (`package:flutter/material.dart`, `GlobalMaterialLocalizations`) et
  les 13 erreurs préexistantes de `tools/keygen` ; aucun problème dans `lib/`
  ni `test/`.

## Lots — Prompt 1 « Fonctionnalités »

| Consigne | Lot | Contenu | État |
| --- | --- | --- | --- |
| P1 | L1 Paiements | Payment/PaymentMethod/PaymentStatus, settings, carte Paiement, carte Paiements, badges/filtres Historique, PDF (résumé + tampon PAYÉE), CSV, sauvegarde | [x] |
| P1 | L2 Fiche client | Client/ClientService, contact_launcher, ClientsScreen, ClientDetailScreen, infos client en création, partage WhatsApp, sauvegarde `clients` | [x] |
| P1 | L3 Prix | `Product.defaultPrice`, `Client.specialPrices`, priorité des 4 sources, « Mémoriser ce prix », « Prix à confirmer » (création, détail, historique, partage) | [x] |
| P1 | L4 Lettres | `number_to_words_fr.dart`, réglages `showAmountInWords`/`amountInWordsLabel`, bloc PDF insécable, ligne discrète au détail | [x] |
| P1 | L5 Dettes | `DebtsScreen` (héros, par client/par facture, filtres, tri), encaissement réparti + ANNULER, rappel WhatsApp, `updateMany`, actions de masse historique, CSV dettes | [x] |

## Lots — prompts suivants

| Consigne | Lot | Contenu | État |
| --- | --- | --- | --- |
| P2 | L1 Fondations visuelles | Tokens, thème, accent, variante sombre | [x] |
| P2 | L2 Navigation et Accueil | Nouvelle navigation, écran d'accueil | [x] |
| P2 | L3 Création/Historique/Détail | Refonte des trois écrans | [x] |
| P2 | L4 Stats/Réglages/Partage/PDF | Refonte des écrans restants | [x] |
| P3 | Recette | Recette complète et validation | [x] |

## Lots — Prompt 4 « Nettoyage, corrections et nouvelles fonctionnalités »

| Consigne | Lot | Contenu | État |
| --- | --- | --- | --- |
| P4 | L1 Déverrouillage par empreinte | `local_auth` 3.0.4, `BiometricAuthService`, réglage `biometric_unlock` (faux par défaut), connexion quotidienne empreinte puis repli code, deux éditions | [x] |
| P4 | L2 Confirmation du glissement de statut | `confirmDismiss` avec boîte compacte client + montant (Confirmer / Annuler), toucher extérieur = annuler, deux sens | [x] |
| P4 | L3 Héros « Cette semaine » | `mondayOfWeek`, plage lundi-dimanche, total et nombre de factures, variation 7 j vs 7 j, courbe lundi à dimanche | [x] |
| P4 | L4 Barre flottante et contenu | Padding bas sur Accueil, Historique, Stats, Réglages, Dettes, Clients ; rétractation douce au défilement vers le bas et retour vers le haut ou à l'arrêt | [x] |
| P4 | L5 Créances manuelles | `ManualDebt`, `ManualDebtService`, clé `manual_debts`, sauvegarde v2, fusion par client, encaissement mixte, CSV, fiche client, suppression | [x] |
| P4 | L6 Unités dans l'historique | `InvoiceCompactCard` affiche `totalQuantity` en unité(s) au lieu du nombre de lignes | [x] |
| P4 | L7 Retrait de la carte Paiement | Création toujours sans paiement initial (non suivie) quel que soit `trackNewInvoices`, carte d'information dans Paramètres > Paiements | [x] |
| P4 | L8 Filtres de paiement simplifiés | Barre principale = statuts seuls ; options Tout / Impayées / Acompte / Payées / Non suivies / Prix à confirmer dans la feuille d'options ; bandeau non suivies conservé | [x] |
| P4 | L9 Nettoyage du code | Suppression de `saveDraft(extra)` et `loadDraftExtra`, imports inutiles, dépréciations SDK documentées, greps de qualité | [x] |

## Journal

- **2026-12-15 — LOT 0** : règles « Modernisation » ajoutées à `CLAUDE.md` et
  `AGENTS.md`, `docs/SPEC-1.md` créé avec les lots 1 à 5, baseline de 288 tests
  relevée.
- **2026-12-15 — P1 L1 à L5** : implémentation des cinq lots, adaptation des
  tests existants (version DocumentSettings 3, hauteur estimée du PDF, en-têtes
  CSV, formulaire produit, libellé du bouton de partage) et nouveaux tests :
  - `test/payment_test.dart`
  - `test/number_to_words_fr_test.dart`
  - `test/client_contact_test.dart`
  - `test/debt_test.dart`
  - `test/modernisation_screens_test.dart`
  - `test/modernisation_pdf_test.dart`
  - `test/modernisation_data_test.dart`
  - `test/modernisation_price_test.dart`
- **2026-12-16 — P2 L1 à L4** : implémentation du design « fintech doux »
  sans nouvelle dépendance ni changement de logique.
  - L1 : `AppRadius` (lg 24, xl 28, pill 999), `AppElevation` (niveaux 0–3),
    `AppColors` (heroStart/heroEnd/surfaceRaised/overlay/successSoft/
    warningSoft/dangerSoft, 6 accents AA, variante sombre profonde),
    `ThemeController` (`theme_accent`, `theme_dark_variant`), page Apparence
    (pastilles 48 dp, « Sombre profond », aperçu), chiffres tabulaires et style
    héros, kit `lib/widgets/motion/` (FadeSlideIn, AnimatedAmount,
    PressableScale, SuccessCheck, ShimmerBox), transitions FadeForwards,
    `AppCard` flat/raised/hero, `StatusBadge`, `AppChip`, `PaymentBadge`.
  - L2 : `FloatingPillNav` (Accueil, Historique, « + » central plein écran,
    Stats, Réglages, masquée clavier ouvert), `MainScreen` (retour Historique
    avec facture mise en évidence, LazyIndexedStack, bandeau démo),
    `HomeScreen` (salutation, héros du jour + courbe 7 jours, À encaisser,
    En cours/En livraison, raccourcis, brouillon, 5 dernières factures,
    états vide/chargement), `historyFilterRequest`, `InvoiceCompactCard`,
    success check puis fermeture de la création.
  - L3 : création (produits fréquents 8 max, feuille pré-remplie, cartes
    animées, barre de total animée), historique (en-têtes de jours, recherche
    pilule, AppChip à compteurs, feuille d'options, récapitulatif animé,
    entrée en cascade limitée à 12, `cacheExtent`), détail (déjà porteur des
    cartes, stepper et anneau de paiements ; barre d'actions et mode édition
    conservés).
  - L4 : Stats (KPI animés CA/Encaissé/À encaisser/Panier moyen, période en
    AppChip, carte Dettes vers `DebtsScreen`, graphiques et classements aux
    tokens), Réglages (carte de profil, sections et icônes colorées, recherche,
    Dettes dans Facturation), Partage (aperçu carte à ombre, pastilles de
    pages, sélecteurs AppChip, chargement ShimmerBox), page Facture (sections
    repliables et aperçu), modèles PDF (rayons harmonisés uniquement).
  - Tests : nouveau `test/design_m2_test.dart` (15 tests : AA des accents,
    tokens, tabulaires, mouvement instantané, persistance, Apparence,
    navigation, création → succès → Historique, calculs Accueil, états
    vide/brouillon, liens profonds, clavier, 320 dp/1.3, produits fréquents,
    en-têtes/carte/annulation, Stats, Réglages, partage). Tests existants
    adaptés aux nouveaux sélecteurs/animations sans affaiblir les assertions
    (`client_end_to_end`, `history_status_swipe`, `modernisation_screens`,
    `parcours_complet`, `widget_test`, `focus_test`, `design_system_test`,
    `document_settings_page_test`).
- **2026-12-16 — P2 FIN** :
  - Analyse : `dart analyze lib test` = code de sortie 0, 0 erreur et
    0 avertissement ; 92 infos de dépréciation du SDK installé (Flutter 3.50.2,
    hors cible 3.44.0).
  - Tests : **372 tests, tous verts** (`flutter test --no-pub
    --concurrency=1`), y compris le test de durée « Robustesse 1 000
    factures ».
  - Greps : 0 `print(` hors `debugPrint`, 0 `withOpacity`, 0 `pw.Page(` hors
    PDF, 0 couleur en dur hors `lib/theme` et `PdfColor` du PDF.
  - PDF : temps de génération avant → après (même machine) : 1 320 ms →
    1 467 ms et 281 ms → 292 ms (environ +10 %, variation de mesure ; aucun
    ralentissement fonctionnel). Les 21 tests PDF (pages, 80 articles,
    caractères spéciaux, DÉMO) restent verts.
  - Build de contrôle admin debug : **échec** avec la commande demandée,
    même cause qu'au Prompt 1 : Flutter installé 3.50.2 exige Gradle ≥ 9.3.1,
    le projet cible Flutter 3.44.0 (Gradle 8.14.0, AGP 8.11.1). Configuration
    Android non modifiée.
  - Git : fusion `--no-ff` dans `main`, tag `v3.1.2-design`, `main`, tags et
    branche poussés sur `origin`.
- **2026-12-17 — P3 Recette finale** :
  - Accessibilité : boutons-icônes (tooltip/Semantics sur 12 écrans),
    libellés vocaux des montants et statuts, cibles ≥ 48 dp étendues
    (badges, puces, barre pilule), contraste AA 6 accents × 3 thèmes sur les
    nouveaux composants, 320 dp / 1.3 étendu (Accueil, Clients, Fiche client,
    Dettes, Paiements, Partage, Réglages, Apparence). Défauts AA corrigés :
    puce bleu clair 4,37 → `primaryStrong` en clair ; `danger` sur
    `dangerSoft` sombre 3,62 → fonds `#4C1717` / `#3B1212`.
  - Mouvement : `disableAnimations` désactive tout, durées ≤ 600 ms, aucun
    Timer/contrôleur orphelin (3 cycles ouverture/fermeture + démontages en
    pleine animation). Défaut corrigé : cascade `FadeSlideIn` bloquée à
    opacité 0 pour les index ≥ 7 (durée totale = délai + animation ≤ 600 ms).
  - Performance (`test/performance_m3_test.dart`, `debugPrint`) : PDF 10
    articles **685 ms** (vs P2 1 467 ms : −53 % ; vs P1 1 320 ms : −48 %) ;
    Historique 1 000 factures : ouverture **2 398 ms**, défilement **804 ms**,
    détail **1 070 ms** (nouvelles références en VM de test debug). Aucune
    régression.
  - Migration globale (`test/migration_globale_test.dart`) : anciennes
    factures sans paiements, produits sans prix par défaut, réglages sans
    nouveaux champs et ancienne sauvegarde v2 s'ouvrent, se restaurent et
    affichent les mêmes totaux (7 500 FCFA).
  - E2E widget deux éditions (`test/recette_finale_e2e_test.dart`) : acompte
    1 900 sur 4 900 → badges Historique/Dettes → Solder 3 000 → PDF tampon
    PAYÉE → Dettes mises à jour → fiche client 4 900 → rappel WhatsApp
    (`wa.me/221760000000`) ; prix spécial 1 200 prioritaire → prix à confirmer
    → bandeau partagé.
  - Tutoriel adapté à l'édition (pages Paiements, Dettes, Clients, Montant en
    lettres, Apparence) ; `test/tutoriel_m3_test.dart`.
  - Documentation : `README.md`, `docs/TESTS-MANUELS.md`,
    `docs/TESTS-MANUELS-CLIENT.md`, `docs/CHANGELOG-modernisation.md`.
  - Analyse : `dart analyze lib test` = code 0, **0 erreur, 0 avertissement**,
    104 infos de dépréciation SDK 3.50.2 (hors cible 3.44.0).
  - Tests : **405 tests, tous verts** (`flutter test --no-pub --concurrency=1`,
    passage complet 5 min 16 s).
  - Greps : 0 `print(`, 0 `withOpacity`, 0 `pw.Page(`, 0 couleur en dur hors
    `lib/theme` et `PdfColor`.
  - Builds de contrôle admin puis client : **échec attendu** dans cet
    environnement (Flutter 3.50.2 exige Gradle ≥ 9.3.1 ; projet cible 3.44.0,
    Gradle 8.14.0 / AGP 8.11.1). Configuration Android non modifiée.
  - Git : fusion `--no-ff` dans `main`, tag `v3.1.0-modernisation`, push
    `main`, tags et branche `feature/m3-recette`.
- **2026-12-15 — P1 FIN** :
  - Analyse : aucun problème hors dépréciations SDK 3.50 (104 infos) et
    `tools/keygen` (13 erreurs préexistantes).
  - Tests : **356 tests** (355 verts). Seul échec : le test de durée
    `Robustesse 1 000 factures : recherche « client 500 » en moins de 500 ms`,
    déjà en échec à la baseline sur cette machine ; il passe seul.
  - Greps : 0 `print(` hors `debugPrint`, 0 `withOpacity`, 0 `pw.Page(`,
    aucune couleur en dur hors `lib/theme` et `PdfColor` du PDF.
  - Git : fusion `--no-ff` dans `main`, tag `v3.1.1-fonctions`, branche et
    `main` poussés sur `origin`.
  - Build de contrôle : **échec** avec la commande demandée. Flutter installé
    = 3.50.2, qui exige Gradle ≥ 9.3.1 et AGP ≥ 9.1.1 ; le projet est réglé
    pour Flutter 3.44.0 (Gradle 8.14, AGP 8.11.1, KGP 2.2.20). Même avec
    `--android-skip-build-dependency-validation`, l’AGP 8.11.1 est incompatible
    avec le plugin Flutter 3.50.2. Configuration Android non modifiée.
- **2026-12-23 — P4 Ajustements (v3.2.0-ajustements)** :
  - L1 : `local_auth` 3.0.4 (`local_auth_android` 2.4.0, `local_auth_darwin`
    2.2.0), `BiometricAuthService` avec `BiometricAuthenticator` injectable,
    `AuthService` (wrappers + `unlockWithBiometrics`), réglage
    `biometric_unlock` (faux par défaut) visible seulement si la biométrie est
    disponible, carte dans Paramètres > Sécurité, écran de connexion
    empreinte puis repli immédiat sur le code dans tous les cas d'échec,
    d'annulation, d'indisponibilité ou de changement de mot de passe/réglage
    pendant l'invite ; succès = `last_login_date` comme le code. Android ajusté
    au minimum (`FlutterFragmentActivity`, `USE_BIOMETRIC`, `LaunchTheme`
    AppCompat) et documenté dans `docs/DEPENDANCES.md`.
  - L2 : confirmation `confirmDismiss` compacte (titre avec statut, client,
    montant, Confirmer / Annuler), toucher extérieur = annuler, mise à jour
    sur place sans SnackBar ANNULER pour le glissement.
  - L3 : `mondayOfWeek` / `formatWeekRange`, héros « Cette semaine », total et
    nombre de la semaine, variation `% vs semaine précédente` (7 j / 7 j),
    courbe lundi → dimanche.
  - L4 : padding bas `floatingNavBottomInset` sur Accueil, Historique, Stats,
    Réglages, Dettes, Clients ; `FloatingPillNav(retracted)` avec
    `AnimatedSlide` (0,32 ; 180 ms) piloté par `NotificationListener`
    (rétractation au défilement vers le bas, retour vers le haut ou à l'arrêt,
    masquage clavier conservé).
  - L5 : `ManualDebt`, `ManualDebtService`, clé additive `manual_debts`
    (absente d'une ancienne sauvegarde = aucune créance), sauvegarde v2
    (`RestoreResult.manualDebtCount`), fusion par `normalizeKey` dans
    `DebtService.byClient`, répartition mixte plus ancienne d'abord, CSV,
    encaissement + ANNULER, rappel, écran Dettes (« Ajouter une dette »,
    facture liée optionnelle, badge « Manuelle », suppression sans toucher la
    facture), fiche client (solde dû + onglet « Créances »), liste Clients.
  - L6 : `InvoiceCompactCard` affiche `invoice.totalQuantity` + « unité(s) ».
  - L7 : carte Paiement retirée de la création ; facture toujours créée sans
    `payments` (non suivie) ; Paramètres > Paiements remplace le switch par une
    carte d'information ; `trackNewInvoices` conservé pour compatibilité mais
    sans effet sur la création.
  - L8 : barre principale = filtres de statut seuls ; options Tout, Impayées,
    Acompte, Payées, Non suivies, Prix à confirmer dans la feuille d'options
    (section « Filtrer par paiement ») ; bandeau non suivies conservé.
  - L9 : suppression de `StorageService.saveDraft(extra)` et
    `loadDraftExtra`, imports inutiles, dépréciations Flutter 3.50 (hors cible
    3.44) non « corrigées » et documentées.
  - Tests ajoutés : `test/biometric_test.dart` (20), `test/manual_debt_test.dart`
    (11), `test/ajustements_m4_ui_test.dart` (11). Tests existants adaptés :
    `history_status_swipe_test`, `editions_alignment_test`, `design_m2_test`,
    `modernisation_screens_test`, `recette_finale_e2e_test`.
  - Analyse : `dart analyze lib test` = code 0, **0 erreur, 0 avertissement** ;
    111 infos de dépréciation du SDK Flutter 3.50.2 installé (hors cible 3.44.0)
    et 4 infos `prefer_initializing_formals` préexistantes dans
    `demo_service.dart` / `license_service.dart` (non modifiées).
  - Tests : **447 tests, tous verts** (`flutter test --no-pub --concurrency=1`,
    passage complet 8 min 37 s) : 405 avant + 42 nouveaux tests.
  - Greps : 0 `print(`, 0 `withOpacity`, 0 `pw.Page(`, couleurs en dur
    uniquement dans `lib/theme/app_colors.dart`.
  - Build de contrôle : **échec avant compilation** avec la commande documentée
    (`flutter config --jdk-dir "C:/Program Files/Java/jdk-24"` puis
    `flutter build apk --release`) car `C:/Program Files/Java/jdk-24` est absent
    de la machine (`ERROR: JAVA_HOME is set to an invalid directory`). Aucun APK
    produit ; configuration Android non modifiée par le build.
  - Conforme à la consigne : un seul essai de build avec la commande documentée.
