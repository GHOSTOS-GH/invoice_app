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
| P2 | L1 Fondations visuelles | Tokens, thème, accent, variante sombre | [ ] |
| P2 | L2 Navigation et Accueil | Nouvelle navigation, écran d'accueil | [ ] |
| P2 | L3 Création/Historique/Détail | Refonte des trois écrans | [ ] |
| P2 | L4 Stats/Réglages/Partage/PDF | Refonte des écrans restants | [ ] |
| P3 | Recette | Recette complète et validation | [ ] |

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
