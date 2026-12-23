# Changelog de la modernisation — `v3.1.0-modernisation`

Branche de recette : `feature/m3-recette`, fusionnée dans `main` avec le tag
`v3.1.0-modernisation` (après `v3.1.1-fonctions` et `v3.1.2-design`).

Cette modernisation en trois lots n'ajoute aucune dépendance et ne touche ni à
la licence, ni au Keygen, ni à la signature, ni à l'impression, ni à
l'`applicationId`.

## Lot 1 — Fonctions (`v3.1.1-fonctions`)

- **Paiements** : modèle `Payment` / `PaymentMethod`, suivi des factures,
  acompte ou paiement total à la création, encaissement et « Solder » depuis le
  détail, badges Payée / Acompte / Impayée, filtre de paiement dans l'Historique,
  tampon **PAYÉE** sur le PDF, colonnes `Payé; Reste; Statut de paiement` dans
  le CSV et la sauvegarde.
- **Fiches clients** : `Client`, `ClientService`, écran Clients, fiche client
  (téléphone, adresse, note, total dépensé, solde dû, factures), appel et
  WhatsApp, prix spéciaux par produit.
- **Prix intelligent** : `Product.defaultPrice`, priorité prix spécial du client
  > dernier prix vendu > prix par défaut > vide (1 FCFA), case « Mémoriser ce
  prix », badge et filtre **« Prix à confirmer »** (création, détail, historique,
  partage).
- **Montant en lettres** : conversion française (`number_to_words_fr.dart`),
  réglages `showAmountInWords` / `amountInWordsLabel`, bloc insécable dans le
  PDF et la version longue.
- **Dettes** : écran dédié par client ou par facture, tri montant / ancienneté,
  filtre « Plus de 30 jours », encaissement réparti avec ANNULER, rappel
  WhatsApp prérempli, CSV des dettes, actions de masse dans l'Historique.

## Lot 2 — Design « fintech doux » (`v3.1.2-design`)

- Jetons de thème (`AppColors`, `AppRadius`, `AppElevation`), 6 accents
  accessibles AA, variante **Sombre profond**, page **Apparence**, chiffres
  tabulaires et style héros.
- Kit de mouvement maison `lib/widgets/motion/` : `FadeSlideIn` (cascade 40 ms
  par carte, max 8), `AnimatedAmount` (600 ms), `PressableScale`,
  `SuccessCheck` (600 ms), `ShimmerBox` (600 ms), tous respectant
  `MediaQuery.disableAnimationsOf`.
- Navigation pilule `FloatingPillNav` : Accueil, Historique, « + » central
  plein écran, Stats, Réglages ; masquée quand le clavier est ouvert.
- Refonte de l'Accueil (salutation, héros du jour, courbe 7 jours, à encaisser,
  en cours / en livraison, raccourcis, brouillon, 5 dernières factures),
  Historique (en-têtes de jours, puces à compteurs, feuille d'options, entrée
  en cascade, `cacheExtent`), création (produits fréquents, feuille
  pré-remplie, barre de total animée, coche de succès), détail, Stats,
  Réglages, Partage, page Facture et modèles PDF.

## Lot 3 — Recette finale

### Accessibilité

- **Boutons-icônes** : tous les `IconButton` des écrans contrôlés ont un
  `tooltip` ou un libellé `Semantics` (test automatisé sur 12 écrans).
- **Lecture vocale** : `AmountText` et `AnimatedAmount` annoncent
  « 7 700 francs CFA » (`formatCurrencySpoken`), `StatusBadge` « Facture
  payée », `PaymentStatusBadge` « Facture payée / avec acompte, reste X francs
  CFA / impayée », `ProvisionalBadge` « Prix à confirmer », `AppChip` avec son
  compteur.
- **Cibles tactiles** : `ProvisionalBadge` tactile passée de 32 à 48 dp ;
  test des badges, puces et barre de navigation ≥ 48 dp ; test des cibles
  étendu aux nouveaux écrans.
- **Contraste AA** : 6 accents × 3 thèmes (clair, sombre, sombre profond) sur
  jetons, badges doux, puces et statuts. Deux défauts corrigés :
  - puce sélectionnée en bleu clair : 4,37 < 4,5 → texte `primaryStrong` en
    thème clair (`AppChip`) ;
  - badge danger sombre sur `dangerSoft` : 3,62 < 4,5 → `dangerSoft` assombri
    (`#4C1717` sombre, `#3B1212` sombre profond).
- **Responsive** : `test/screens_responsive_test.dart` étendu à Accueil,
  Clients, Fiche client, Dettes, Paiements, Partage, Réglages et Apparence
  (320 dp, textScaler 1,3, clair et sombre) ; aucune exception de layout.
- **Tailles de texte** : libellés de la barre pilule 10 → 12 sp, raccourcis de
  l'Accueil 11 → 12 sp.

### Mouvement

- `disableAnimations` désactive tout : `FadeSlideIn`, `AnimatedAmount`,
  `SuccessCheck` (callback immédiat), `ShimmerBox`, `PressableScale`, et aucune
  frame animée sur Accueil et Historique.
- **Défaut corrigé — cascade `FadeSlideIn`** : avec une durée de contrôleur
  égale à la durée d'animation, les cartes d'index ≥ 7 restaient bloquées à
  opacité 0 (index 8 : délai 320 ms pour 320 ms d'animation). La durée totale
  intègre désormais le délai (280 ms + 8 × 40 ms = **600 ms maximum**) et la
  carte devient visible.
- Attente de succès de création ramenée de 700 à **600 ms** (alignée sur
  `SuccessCheck`).
- Tests d'ouverture/fermeture répétées (3 cycles) : Accueil, création,
  Historique avec anti-rebond en attente, Stats, Réglages, page Facture avec
  aperçu en attente, kit de mouvement démonté en pleine animation ; aucun
  `Timer` ni contrôleur orphelin.

### Performance (mesures `debugPrint`, `test/performance_m3_test.dart`)

| Mesure | Résultat P3 | Référence | Écart |
| --- | --- | --- | --- |
| PDF 10 articles | 685 ms (437 414 octets) | P2 : 1 467 ms · P1 : 1 320 ms | **−53 % vs P2** · −48 % vs P1 |
| Historique 1 000 factures — ouverture | 2 398 ms | aucune mesure antérieure | nouvelle référence (VM de test debug) |
| Historique 1 000 factures — défilement (5 × 600 px) | 804 ms | aucune mesure antérieure | nouvelle référence (VM de test debug) |
| Historique 1 000 factures — ouverture du détail | 1 070 ms | aucune mesure antérieure | nouvelle référence (VM de test debug) |

Aucune régression : le PDF 10 articles est plus rapide que les références
P1/P2. Les durées d'écran sont des mesures du test widget en mode debug sur la
machine de recette (compilation JIT, sans appareil) : elles servent de référence
relative, pas de temps réel sur téléphone. Des mesures antérieures effectuées
avec des processus de test orphelins encore actifs donnaient 4 581 / 1 441 /
2 087 ms et 1 280 à 1 331 ms pour le PDF ; après nettoyage de ces processus,
les valeurs ci-dessus (issues du passage complet final) sont les mesures
retenues (mesures isolées voisines : PDF 648–685 ms, ouverture 2 344–2 398 ms,
défilement 759–804 ms, détail 1 070–1 122 ms).

### Migration globale

`test/migration_globale_test.dart` vérifie qu'un jeu de données de la version
précédente s'ouvre, se restaure et affiche les mêmes totaux :

- factures sans champ `payments` ni ids d'articles (4 500 + 3 000 = 7 500 FCFA),
  relues comme non suivies ;
- produits sans `defaultPrice` ;
- réglages de facture version 2 sans `showPaymentSummary`, `showPaidStamp`,
  `showAmountInWords` ni `amountInWordsLabel` → valeurs par défaut ;
- ancienne sauvegarde v2 sans `clients` ni `paymentSettings` → restauration
  sans erreur, fiches absentes, réglages de paiement par défaut, mêmes totaux
  affichés dans l'Historique.

### Parcours bout en bout (widget, admin et client)

`test/recette_finale_e2e_test.dart` déroule pour les deux éditions :

- création avec acompte (1 900 sur 4 900) → badges dans l'Historique et les
  Dettes → détail → « Solder » le reste de 3 000 → facture Payée → PDF avec et
  sans tampon PAYÉE différents → Dettes mises à jour → fiche client (total
  dépensé 4 900) → rappel WhatsApp (lien `wa.me/221…` et message vérifiés) ;
- client avec prix spécial 1 200 prioritaire sur dernier prix 1 400 et prix par
  défaut 1 500 → article sans prix à 1 FCFA avec badge « Prix à confirmer » →
  bandeau « 1 prix à confirmer dans cette facture » sur le partage.

### Tutoriel et documentation

- `TutorialScreen` adapté à l'édition (`edition` transmise depuis
  `AuthChecker` et `SettingsScreen`) ; guide mis à jour pour l'admin et pages
  **Paiements**, **Dettes**, **Clients**, **Montant en lettres** et
  **Apparence** ajoutées (vérifiées pour les deux éditions par
  `test/tutoriel_m3_test.dart`).
- `README.md`, `docs/TESTS-MANUELS.md` et `docs/TESTS-MANUELS-CLIENT.md` mis à
  jour avec les contrôles téléphone : paiements, dettes, clients, WhatsApp,
  montant en lettres, accents, sombre profond, caméra/galerie.

## Défauts trouvés et corrigés en recette

1. **Cascade `FadeSlideIn`** : cartes d'index élevé invisibles (délai ≥ durée) ;
   durée totale désormais délai + animation ≤ 600 ms.
2. **Contraste AA** : puce sélectionnée bleu clair (4,37) → `primaryStrong` en
   clair ; `danger` sur `dangerSoft` en sombre (3,62) → fond assombri.
3. **Cibles tactiles** : `ProvisionalBadge` tactile à 48 dp ; vérification
   étendue aux badges, puces et barre de navigation.
4. **Lisibilité vocale** : libellés Semantics explicites pour montants, statuts,
   badges de paiement et puces ; tests sur l'Historique avec arbre fusionné.
5. **Tailles minimales** : libellés de navigation et raccourcis Accueil relevés
   à 12 sp.
6. **Attente de succès** : ramenée à 600 ms pour ne jamais dépasser la durée
   maximale d'animation.

## Vérifications finales

- `dart analyze lib test` : **0 erreur, 0 avertissement** (seules les infos de
  dépréciation du SDK Flutter 3.50.2 installé, hors cible 3.44.0).
- `flutter test --no-pub --concurrency=1` : **405 tests, tous verts** (total ≥
  baseline 372), voir le journal `docs/AVANCEMENT-MODERNISATION.md`.
- Greps de qualité : 0 `print(`, 0 `withOpacity`, 0 `pw.Page(`, 0 couleur en dur
  hors `lib/theme` et `PdfColor`.
- Builds de contrôle admin puis client : **non réalisables dans cet
  environnement** (Flutter installé 3.50.2 exige Gradle ≥ 9.3.1 ; le projet
  cible Flutter 3.44.0 avec Gradle 8.14.0 et AGP 8.11.1). La configuration
  Android n'a pas été modifiée.

## Non vérifiable sans téléphone

- Rendu réel des PDF/images (polices embarquées, logo, tampon, montant en
  lettres), impression Bluetooth/Wi-Fi 58/80 mm, permissions Android.
- Partages natifs WhatsApp / fichiers, ouverture des liens `wa.me` et `tel:`,
  messages d'erreur si WhatsApp est absent.
- Migration réelle par mise à jour de l'application installée, restauration via
  le sélecteur de fichiers natif.
- Clavier virtuel, caméra, galerie, permissions appareil photo, tailles réelles
  et temps de réponse sur téléphone.
- Rendu visuel final (aucun écran n'a été regardé sur appareil ou émulateur) :
  les contrastes sont vérifiés sur les jetons, les débordements par tests
  widget, mais une vérification visuelle sur téléphone reste nécessaire.

---

# Ajustements — `v3.2.0-ajustements`

Branche `feature/m4-ajustements`, fusionnée dans `main` avec `--no-ff` et
étiquetée `v3.2.0-ajustements`. La seule nouvelle dépendance est `local_auth`
3.0.4, explicitement autorisée au lot 1 ; les ajustements Android exigés par
cette dépendance sont documentés dans `docs/DEPENDANCES.md`.

## Lot 1 — Déverrouillage par empreinte (une fois par jour)

- `BiometricAuthService` avec `BiometricAuthenticator` injectable
  (`LocalAuthBiometricAuthenticator` en production), `isBiometricAvailable()`
  vérifiant capteur présent ET activé côté système ; réglage `biometric_unlock`
  (faux par défaut) proposé uniquement si la biométrie est disponible dans
  Paramètres > Sécurité, texte « Déverrouiller par empreinte au lieu du code,
  une fois par jour ».
- Écran de connexion : si le réglage est actif et la biométrie disponible,
  l'empreinte est proposée (déclenchement automatique et bouton manuel).
  **Repli immédiat sur le code** en cas d'échec, d'annulation, de capteur
  momentanément indisponible, de réglage désactivé entre-temps ou de changement
  de mot de passe/réglage pendant l'invite. Un succès écrit `last_login_date`
  exactement comme la saisie du code ; le hachage du code stocké reste intact.
- Édition client : la biométrie suit la même condition que la connexion
  journalière (mot de passe activé).
- Tests : `test/biometric_test.dart` (20 tests : disponibilité vraie/fausse,
  activation conditionnelle, persistance, repli dans tous les cas, sécurité,
  deux éditions, 320 dp / 1.3).

## Lot 2 — Confirmation du glissement de statut

- Historique : le glissement dans les deux sens ouvre une boîte compacte
  « Marquer cette facture comme {statut} ? » avec le client et le montant,
  boutons Confirmer / Annuler. `confirmDismiss` n'applique rien si l'on annule
  ou touche l'extérieur ; la mise à jour se fait sur place (plus de SnackBar
  ANNULER pour ce glissement). Le mode sélection garde sa confirmation propre.
- Tests adaptés : `test/history_status_swipe_test.dart`,
  `test/editions_alignment_test.dart`, `test/design_m2_test.dart`.

## Lot 3 — Héros « Cette semaine »

- `HomeScreen` : `mondayOfWeek` et `formatWeekRange`, carte « Cette semaine »
  du lundi au dimanche (semaine en cours même si incomplète), total et nombre
  de factures de la semaine, variation `% vs semaine précédente` (7 jours
  contre 7 jours), courbe avec un point par jour du lundi au dimanche (jours
  futurs à zéro). Les calculs « À encaisser » et « En cours » restent
  inchangés.
- Tests : `test/ajustements_m4_ui_test.dart` et `test/design_m2_test.dart`
  (lundi même un mercredi, jeu à cheval sur deux semaines, variation,
  320 dp / 1.3).

## Lot 4 — Barre flottante et contenu

- Diagnostic : padding bas insuffisant sous `FloatingPillNav` et barre fixe
  au défilement.
- Correctifs combinés : `floatingNavBottomInset(context)` et padding bas sur
  Accueil, Historique, Stats, Réglages, Dettes, Clients ; `FloatingPillNav`
  rétractée par `AnimatedSlide` doux (0,32 ; 180 ms) au défilement vers le bas,
  retour au défilement vers le haut ou à l'arrêt, masquage clavier conservé.
- Tests : dernier élément au-dessus du rect de la barre sur Accueil, Réglages,
  Stats ; rétractation et réapparition ; 320 dp / 1.3 et deux éditions.

## Lot 5 — Créances manuelles dans Dettes

- Nouveau modèle `ManualDebt` (`id`, `clientName`, `amount > 0`, `note?`,
  `createdAt`, `invoiceId?`, `payments`) et `ManualDebtService` (cache +
  `ChangeNotifier`), clé additive `manual_debts` incluse dans la sauvegarde v2
  (`RestoreResult.manualDebtCount`). Une ancienne sauvegarde sans cette clé
  restaure sans créance manuelle.
- `DebtService.byClient` fusionne créances manuelles et dettes de factures par
  `normalizeKey` ; `allocateMixed` mélange les deux sources, plus ancienne
  d'abord, avec trop-perçu refusé ; CSV, rappel WhatsApp, historique
  d'ancienneté et encaissement + ANNULER sont homogènes.
- Écran Dettes : bouton « Ajouter une dette » (client et montant obligatoires,
  note optionnelle, facture liée optionnelle par recherche), cartes manuelles
  avec badge « Manuelle », suppression confirmée qui ne supprime jamais la
  facture référencée. Fiche client : solde dû inclut les créances et onglet
  « Créances » ; liste Clients mise à jour.
- Tests : `test/manual_debt_test.dart` (11 tests : création avec/sans facture,
  fusion par client, répartition mixte, suppression, ancienne sauvegarde, CSV,
  UI Dettes et fiche client, 320 dp / 1.3, deux éditions).

## Lot 6 — Unités dans l'historique

- `InvoiceCompactCard` affiche `invoice.totalQuantity` suivi de « unité » ou
  « unités » à la place du nombre de lignes. Aucun autre usage du nombre de
  lignes n'est modifié.
- Tests : 2 articles de quantités 2 et 3 → « 5 unités », 1 article → « 1 unité »,
  320 dp / 1.3.

## Lot 7 — Retrait de la carte Paiement à la création

- `NewInvoiceScreen` ne contient plus de carte Paiement ni de contrôleurs de
  paiement initial : une facture finalisée est toujours créée sans `payments`
  (non suivie), quel que soit `payment_settings.trackNewInvoices`. Le brouillon
  n'écrit plus de clés de paiement. Le suivi reste disponible après création
  depuis le détail (« Suivre le paiement »).
- Paramètres > Paiements : le switch est remplacé par une carte d'information
  expliquant la création sans paiement initial ; la clé `trackNewInvoices`
  reste lisible pour compatibilité mais n'a plus d'effet sur la création.
- Tests : `test/ajustements_m4_ui_test.dart` (réglage vrai/faux),
  `test/modernisation_screens_test.dart`, `test/recette_finale_e2e_test.dart`.

## Lot 8 — Filtres de paiement simplifiés

- La barre principale de l'Historique ne garde que les filtres de statut
  (En cours, En livraison, Livrée, Archivée). Les options Tout, Impayées,
  Acompte, Payées, Non suivies et Prix à confirmer sont dans la feuille
  d'options, section « Filtrer par paiement ». Les badges restent sur les
  cartes et le bandeau « N ancienne(s) facture(s) non suivie(s) » ouvre
  toujours le filtre correspondant.
- Tests adaptés : `test/modernisation_screens_test.dart`,
  `test/ajustements_m4_ui_test.dart` (barre, feuille fonctionnelle, bandeau,
  320 dp / 1.3).

## Lot 9 — Nettoyage du code

- Code mort retiré : paramètre `extra` de `StorageService.saveDraft`,
  `StorageService.loadDraftExtra`, import inutile du test des créances ; aucun
  reste de la carte Paiement ni des anciennes puces de filtre.
- Aucun doublon de logique : les filtres de la feuille utilisent les mêmes
  prédicats que la barre de statuts et les badges des cartes restent purement
  informatifs.
- Aucun comportement fonctionnel modifié dans ce lot.

## Vérifications des ajustements

- `dart analyze lib test` : code 0, **0 erreur, 0 avertissement** ; 111 infos
  de dépréciation liées au SDK Flutter 3.50.2 installé (cible projet 3.44.0,
  documentées sans correction à l'aveugle) et 4 infos `prefer_initializing_formals`
  préexistantes dans `demo_service.dart` / `license_service.dart` (laissées
  intactes : licence et démo hors périmètre).
- `flutter test --no-pub --concurrency=1` : **447 tests, tous verts**
  (405 avant + 42 nouveaux tests).
- Greps : 0 `print(`, 0 `withOpacity`, 0 `pw.Page(`, couleurs en dur uniquement
  dans `lib/theme/app_colors.dart`.
- Build de contrôle : **échec avant compilation** avec la commande documentée
  (`flutter config --jdk-dir "C:/Program Files/Java/jdk-24"` puis
  `flutter build apk --release`) : `ERROR: JAVA_HOME is set to an invalid
  directory: C:/Program Files/Java/jdk-24` (dossier absent de la machine au
  moment du contrôle ; seuls JDK 21 et un lien `latest` cassé sont présents).
  Aucun APK produit, aucune configuration Android modifiée ; le build reste à
  refaire sur la machine avec un JDK valide.

## Non vérifiable sans téléphone — ajustements

- **Biométrie réelle** (lot 1) : présence du capteur, activation système,
  `BiometricPrompt` Android, empreinte/visage, annulation, verrouillage du
  capteur, comportement après changement de mot de passe ; seuls les tests avec
  authentificateur simulé couvrent la logique de repli.
- **Android `local_auth`** : `FlutterFragmentActivity`, thème AppCompat et
  permission `USE_BIOMETRIC` compilent/analysent mais n'ont pas été essayés sur
  appareil ; le build de contrôle ne remplace pas un essai sur téléphone.
- Confirmation du glissement : box réelle et geste tactile sur appareil.
- Rétractation douce de la barre flottante et absence réelle de contenu caché
  sous la barre sur poignée de navigation système.
- Créances manuelles : saisie réelle, clavier, recherche de facture liée,
  rappel WhatsApp, restauration via sélecteur de fichiers natif.
- Rendu visuel 320 dp / 1.3 sur tous les écrans modifiés et deux éditions.
