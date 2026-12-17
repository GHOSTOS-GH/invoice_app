# Tests manuels à exécuter sur téléphone

Checklist de recette de la version modernisée (`v3.1.0-modernisation`).
À dérouler **sur un vrai appareil Android** (les points 1 et 2 valent aussi
pour iPhone en Wi-Fi). Cocher chaque case et noter tout écart. Les points 11 à
18 couvrent les nouveautés de la modernisation (paiements, dettes, clients,
WhatsApp, montant en lettres, accents, sombre profond, caméra/galerie).

Préparation :

- installer l'APK release (`flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`) ;
- garder une imprimante thermique 58 mm, idéalement aussi une 80 mm, appairée en Bluetooth ;
- avoir une facture avec remise, TVA, notes et au moins 3 articles ;
- avoir WhatsApp installé.

---

## 1. Impression Bluetooth — reçu thermique (58 mm et 80 mm)

1. [ ] Paramètres → Reçu thermique : laisser le format sur **58 mm**, choisir l'imprimante Bluetooth (elle doit apparaître dans la liste des appareils appairés).
2. [ ] Ouvrir une facture → **Aperçu du reçu** : le ticket affiché à l'écran doit correspondre à ce qui sort.
3. [ ] Imprimer : le ticket sort complet, sans caractère manquant ni ligne coupée.
4. [ ] Vérifier le total imprimé (`TOTAL À PAYER`) : il doit être **identique** à celui de l'écran de détail.
5. [ ] Tableau des articles : nom tronqué/wrappé à 10 caractères, quantité `x4` max, prix 8 caractères max — **aucun débordement du bord du papier**.
6. [ ] Repasser le format en **80 mm** et réimprimer : mêmes règles, l'espace restant doit devenir de la marge (colonnes non agrandies).
7. [ ] Tester avec le **logo** activé puis désactivé, et avec le **QR code** activé puis désactivé.
8. [ ] Refuser la permission Bluetooth (écran « Appareils à proximité ») puis réessayer : le message d'erreur doit être explicite et actionnable.
9. [ ] Éteindre le Bluetooth et imprimer : message « Bluetooth indisponible / éteint », pas de plantage.

> Non vérifiable en test automatique : tout le chemin natif ESC/POS.

---

## 2. Impression réseau Wi-Fi

1. [ ] Téléphone et imprimante sur le **même réseau Wi-Fi**.
2. [ ] Paramètres → Reçu thermique → **Imprimante Wi-Fi** : saisir l'IP, lancer **Tester la connexion** (port 9100).
3. [ ] Imprimer une facture : le rendu doit être **identique** à celui du Bluetooth.
4. [ ] Saisir une IP invalide puis imprimer : message d'erreur clair, pas de blocage de l'application.
5. [ ] Couper le Wi-Fi pendant l'impression : message d'erreur, retour possible à l'application.

> Non vérifiable en test automatique : socket TCP réelle vers l'imprimante.

---

## 3. Partage WhatsApp — PDF, PNG, JPG

1. [ ] Depuis une facture → **Partager** → format **PDF** → WhatsApp : le fichier arrive, s'ouvre, et le total est correct.
2. [ ] Même test en **PNG** : image lisible, texte net, marges correctes.
3. [ ] Même test en **JPG** : comparer la **taille du fichier** et la **qualité** (le JPG doit être plus léger que le PNG, sans être illisible).
4. [ ] Compositeur WhatsApp : la vignette du document s'affiche correctement (pas de page blanche).
5. [ ] Sur un document multi-pages (voir point 9), vérifier que **toutes** les pages arrivent dans le partage.
6. [ ] Vérifier le nom des fichiers partagés (référence de facture lisible).
7. [ ] Refuser l'accès aux photos/fichiers si demandé, puis réessayer : message compréhensible.

> Non vérifiable en test automatique : partage natif, applications destinataires, tailles réelles.

---

## 4. Mise à jour par-dessus l'ancienne version (données existantes)

**À faire avant d'installer la nouvelle version** : sur l'ancienne application,
créer 2–3 factures, 2 produits avec photo, et noter les totaux.

1. [ ] Installer le nouvel APK **sans désinstaller** l'ancien.
2. [ ] Se reconnecter (`Admin` / `0000` si le code n'a jamais été changé).
3. [ ] **Historique** : les factures sont toujours là, avec les mêmes montants et statuts.
4. [ ] **Produits** : les deux produits sont là et **leurs photos s'affichent** (migration des anciennes images).
5. [ ] Ouvrir une ancienne facture : aucune erreur, total inchangé.
6. [ ] Créer une nouvelle facture puis vérifier qu'elle apparaît bien dans l'historique et les stats.
7. [ ] Les anciennes factures (sans paiements) s'affichent comme **non suivies** avec le bandeau « ancienne(s) facture(s) non suivie(s) » ; aucune erreur.
8. [ ] Les anciens produits s'affichent sans prix par défaut ; la création propose « Prix à confirmer » sans planter.
9. [ ] Les anciens réglages de facture s'ouvrent avec les valeurs par défaut des nouveaux champs (paiement, tampon, montant en lettres).
10. [ ] Restaurer une ancienne sauvegarde **v2** sans `clients` ni `paymentSettings` : elle se restaure, les factures gardent leurs totaux et les réglages prennent les valeurs par défaut.

> Point le plus critique de la recette : c'est la seule vérification réelle de
> la rétro-compatibilité du stockage.

---

## 5. Restauration d'une sauvegarde v1 (créée avec l'ANCIENNE version)

1. [ ] Récupérer un fichier de sauvegarde `.json` exporté par l'ancienne version (`"backupVersion": "1.0"`).
2. [ ] Paramètres → Sauvegarde → **Restaurer** → choisir ce fichier.
3. [ ] L'aperçu (nombre de factures, produits, clients) s'affiche **avant** confirmation.
4. [ ] Confirmer : les factures anciennes sont restaurées, les prix décimaux sont arrondis à l'entier le plus proche, aucune facture n'est perdue.
5. [ ] Vérifier qu'un fichier `pre_restore_….json` a bien été créé (dossier de sauvegarde de sécurité de l'application) — sinon, au moins vérifier que la restauration reste réversible en réimportant l'ancien fichier.
6. [ ] Refaire un export immédiatement après : le fichier produit doit être en `"backupVersion": "2.0"`.

> Non vérifiable en test automatique : le sélecteur de fichiers natif.

---

## 6. Changement du code depuis Paramètres → Sécurité

1. [ ] Paramètres → **Sécurité** : saisir le code actuel (`0000`), un nouvel identifiant et un nouveau code (4 à 12 caractères), confirmer.
2. [ ] Message de succès affiché.
3. [ ] Se **déconnecter**.
4. [ ] Se reconnecter avec les **nouveaux** identifiants : succès.
5. [ ] Se reconnecter avec `Admin` / `0000` : **refus**.
6. [ ] Saisir un mauvais code actuel dans la page Sécurité : le changement est refusé, l'ancien code fonctionne toujours.
7. [ ] **Fermer et rouvrir l'application** : les nouveaux identifiants fonctionnent toujours (persistance).

---

## 7. Mode sombre

Paramètres → Apparence : basculer entre **Système / Clair / Sombre**.

Pour chaque écran, vérifier : pas de texte noir sur fond noir, pas de carte
blanche qui « flashe », contrastes corrects, montants lisibles.

1. [ ] **Historique** (liste, filtres, sélection multiple, export CSV).
2. [ ] **Détail** d'une facture (mode lecture et mode édition).
3. [ ] **Stats** (carte chiffre d'affaires, donut, barres Top 5).
4. [ ] **Paramètres** (toutes les sous-pages, y compris Sécurité et Facture (PDF & images)).
5. [ ] Revenir en mode **Système** et changer le réglage sombre d'Android : l'application doit suivre sans redémarrage.

---

## 8. Aperçu PDF avec un logo personnalisé

1. [ ] Paramètres → **Facture (PDF & images)** → Logo → choisir une image dans la galerie.
2. [ ] L'aperçu du logo se met à jour immédiatement.
3. [ ] Ouvrir une facture → **Partager** → PDF : le logo apparaît, net, non déformé, à la bonne place.
4. [ ] Désactiver **Logo** dans les paramètres : le PDF suivant ne doit plus l'afficher.
5. [ ] Faire de même avec le **filigrane** (opacité faible, ne doit pas gêner la lecture).
6. [ ] Tester avec une image très claire et une image très sombre : le logo reste lisible.
7. [ ] Tester les **3 modèles** (Classique / Moderne / Minimal) et 2 couleurs d'accent, puis partager un PDF de chaque : le style doit changer, le contenu rester identique.

---

## 9. Facture à 50 articles

1. [ ] Créer une facture avec **50 articles** (noms longs pour être réaliste).
2. [ ] Le total et le compteur d'articles restent fluides pendant la saisie (pas de saccade).
3. [ ] Partager en **PDF** : le document fait **plusieurs pages**, l'en-tête du tableau se répète, aucun article n'est perdu entre deux pages.
4. [ ] Le bloc `TOTAL À PAYER` ne doit **jamais** être coupé au milieu : il descend en bloc sur la page suivante si nécessaire.
5. [ ] Vérifier le numéro de page en pied de page (si l'option est active).
6. [ ] Partager en **PNG format long** : une seule image continue, marges rognées, texte lisible.
7. [ ] Partager en **PNG format A4** : autant d'images que de pages.
8. [ ] Revenir à l'historique : l'ouverture de cette grosse facture reste fluide.

---

## 10. Sauvegarde JSON v2 (images produit incluses)

1. [ ] Créer au moins un produit **avec photo**.
2. [ ] Paramètres → Sauvegarde → **Exporter** : le fichier JSON doit contenir `"backupVersion": "2.0"`, `"productImages"` et `"documentSettings"`.
3. [ ] Modifier les réglages de facture (par exemple le nom de la boutique ou la couleur d'accent), puis **restaurer** le fichier exporté à l'étape 2.
4. [ ] Les factures, produits, clients **et les photos produits** sont restaurés.
5. [ ] Les réglages de facture sont restaurés à leur valeur du fichier.
6. [ ] Vérifier qu'une sauvegarde de sécurité `pre_restore_` a été créée avant l'écrasement.
7. [ ] Tester la restauration d'un fichier **corrompu** (tronqué) : message d'erreur clair, **données actuelles intactes**.

---

## 11. Paiements, acomptes et tampon PAYÉE

1. [ ] Créer une facture de **4 900 FCFA** avec le client « Awa » et choisir **Acompte** dans la carte Paiement, puis saisir **1 900 FCFA** (espèces). Finaliser.
2. [ ] Dans l'**Historique**, la carte affiche le badge **« Acompte · reste 3 000 FCFA »** ; les filtres Paiement retrouvent Payée / Acompte / Impayée.
3. [ ] Ouvrir le détail : « Payé : 1 900 FCFA », « Reste : 3 000 FCFA ». Toucher **Solder** : le montant 3 000 est prérempli, refuser un montant supérieur, puis enregistrer.
4. [ ] La facture passe **Payée**, reste 0 FCFA ; le badge **Payée** apparaît dans l'Historique.
5. [ ] Partager le PDF : le tampon **PAYÉE** est visible. Désactiver l'option dans Réglages → Facture (PDF & images) : le tampon disparaît.
6. [ ] Exporter le CSV : les colonnes **Payé**, **Reste** et **Statut de paiement** sont correctes.
7. [ ] Supprimer un paiement (icône corbeille) : confirmation demandée, solde recalculé.

---

## 12. Dettes, encaissement réparti et rappel WhatsApp

1. [ ] Créer deux factures non payées pour un même client ayant un téléphone dans sa fiche (« Moussa », 2 500 et 5 000 FCFA).
2. [ ] Ouvrir **Stats → Dettes** (ou Réglages → Dettes clients) : total à encaisser 7 500 FCFA, vues **Par client / Par facture**, tri par montant ou ancienneté, filtre **Plus de 30 jours**.
3. [ ] Toucher **Encaisser** pour Moussa et saisir 3 500 FCFA : l'aperçu de répartition indique quelle facture est soldée et le reste de l'autre. Enregistrer.
4. [ ] Toucher **ANNULER** dans le message : les soldes des deux factures reviennent exactement à l'état précédent.
5. [ ] Toucher **Rappel WhatsApp** : le dialogue affiche le message prérempli (client, montant, nombre de factures, références). Toucher **Envoyer sur WhatsApp** : WhatsApp s'ouvre sur la conversation du numéro normalisé `+221…` avec le texte.
6. [ ] Tester un numéro avec espaces (ex. 77 123 45 67) : le lien doit viser `wa.me/221771234567`.
7. [ ] Exporter les dettes en CSV et vérifier les accents/clients.

---

## 13. Fiches clients et prix spéciaux

1. [ ] Réglages → **Clients** : modifier une fiche (téléphone, adresse, note), vérifier **Appeler** et **WhatsApp** depuis la fiche.
2. [ ] Onglet **Prix spéciaux** : choisir un produit et enregistrer par exemple 1 200 FCFA pour « Riz parfumé ».
3. [ ] Créer une facture pour ce client avec ce produit : l'encart indique **Prix spécial** et le prix 1 200 est prérempli (prioritaire sur le dernier prix et le prix par défaut).
4. [ ] Modifier le prix dans la feuille d'article : la case **Mémoriser ce prix pour …** apparaît, décochée par défaut ; cochée, elle enregistre le prix spécial après ajout.
5. [ ] Ajouter un produit sans prix spécial, sans dernier prix et sans prix par défaut : la ligne vaut 1 FCFA avec le badge **Prix à confirmer** ; l'Historique et le bandeau de l'écran **Partage** le signalent.
6. [ ] Ouvrir la fiche client : **Total dépensé** et **Solde dû** correspondent aux factures ; la facture est cliquable.

---

## 14. Montant en lettres sur le PDF

1. [ ] Réglages → **Facture (PDF & images)** : activer le **montant en lettres**, personnaliser la phrase d'introduction, enregistrer.
2. [ ] Partager en PDF une facture de 7 500 FCFA : le bloc en lettres est lisible, sans coupure de page, avec la phrase choisie.
3. [ ] Tester un grand montant (15 000 000 FCFA) : le bloc reste entier, quitte à descendre sur la page suivante.
4. [ ] Désactiver l'option : le bloc disparaît du PDF suivant.

---

## 15. Accents et caractères spéciaux

1. [ ] Créer un client « Aïssatou Diop » et un article « Riz parfumé » ; vérifier l'affichage dans la création, l'Historique, le détail et la fiche client.
2. [ ] Partager en PDF puis en PNG/JPG : les accents et caractères spéciaux sont nets et corrects.
3. [ ] Envoyer le message WhatsApp de partage : le nom et les accents sont corrects.
4. [ ] Exporter le CSV et l'ouvrir dans Excel/LibreOffice : accents corrects (BOM UTF-8).
5. [ ] Sauvegarder puis restaurer : accents conservés.

---

## 16. Thème sombre profond et accents

1. [ ] Réglages → **Apparence** : tester les **6 accents** en thème clair puis sombre ; vérifier la lisibilité des montants, badges de paiement, puces et boutons.
2. [ ] Activer **Sombre profond** : vérifier Accueil, Historique, Détail, Stats, Dettes, Clients, Paiements, Partage et Réglages (aucun texte noir sur fond noir, contrastes corrects).
3. [ ] Fermer/rouvrir l'application : l'accent et la variante sombre sont conservés.
4. [ ] Activer « Réduire les animations » dans Android : les transitions, le compteur de montants, la coche de succès et les squelettes deviennent instantanés, sans blocage.

---

## 17. Caméra et galerie (photos produit)

1. [ ] Réglages → **Produits** : ajouter une photo depuis la **caméra** ; accepter la permission, prendre une photo, vérifier l'aperçu et l'enregistrement.
2. [ ] Modifier le produit et choisir une image depuis la **galerie** ; vérifier la compression et le rendu dans la grille produits.
3. [ ] Refuser la permission caméra : message clair, aucun plantage, possibilité de choisir la galerie.
4. [ ] Fermer/rouvrir l'application : la photo est toujours là.
5. [ ] Sauvegarder en JSON puis restaurer sur un appareil vide : la photo produit revient et s'affiche.

---

## 18. Rappel WhatsApp et partage WhatsApp

1. [ ] Depuis **Dettes**, envoyer un rappel WhatsApp : le texte prérempli correspond au modèle configuré dans Réglages → Paiements (variables {client}, {montant}, {nombre}, {refs}).
2. [ ] Modifier le modèle dans Réglages → **Paiements**, puis rouvrir le dialogue de rappel : le nouveau texte est utilisé.
3. [ ] Depuis le détail, **Partager** → « Écrire au client sur WhatsApp » : message facture prérempli si le client a un téléphone ; sinon message clair sans lancement.
4. [ ] Désinstaller WhatsApp (ou sur un appareil sans WhatsApp) : message d'erreur explicite, pas de blocage.

---

## Ce qu'il faut remonter après la recette

- Version d'Android, modèle du téléphone, marque et format de l'imprimante.
- Pour chaque échec : écran, action exacte, message affiché, capture d'écran.
- Toute différence entre l'aperçu à l'écran et le rendu imprimé.
