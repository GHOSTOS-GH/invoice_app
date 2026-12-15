# RÈGLES PERMANENTES DU PROJET

- Stockage : SharedPreferences. Clés existantes à ne JAMAIS renommer ni supprimer : invoices, draft_invoice, last_login_date, receipt_settings, default_printer_mac, default_printer_ip, history_client_names, history_product_names, products. Tout changement de modèle doit continuer à lire l'ancien JSON (rétro-compatibilité obligatoire, avec test sur un JSON ancien).
- Montants FCFA : TOUJOURS des entiers (int). Aucun décimal dans les calculs, la saisie, l'affichage, les exports. Arrondi = `.round()`.
- Les identifiants admin par défaut (Admin / 0000, dans lib/utils/constants.dart) et la génération des ids/références de facture (millisecondsSinceEpoch, référence = 6 derniers chiffres) restent inchangés.
- Dans l'édition admin, ne pas changer `applicationId`, la configuration de signature, la logique d'impression Bluetooth/Wi-Fi (bluetooth_printer_service, network_printer_service, receipt_printer_common) ni les permissions Bluetooth/localisation du manifest. Le comportement de receipt_builder reste identique (seules les signatures peuvent s'adapter).
- Éditions : l'édition `admin` reste strictement identique à aujourd'hui (même applicationId, même signature, mêmes données, mêmes tests). Toute nouveauté commerciale vit dans l'édition `client`. L'interdiction de changer applicationId/signature s'applique à l'édition admin ; l'édition client a son propre applicationId.
- Tout élément affiché sur les PDF et images de facture doit être activable/désactivable dans les Paramètres.
- Code : null-safety stricte ; `if (!mounted) return;` après chaque await avant setState/context ; dispose de tous les controllers/focus nodes/timers/listeners ; pas de `print` (utiliser debugPrint) ; pas de `withOpacity` (utiliser `withValues(alpha:)`) ; `const` partout où possible ; textes UI en français ; dates en locale fr_FR.
- Nouvelles dépendances : interdites sauf celles explicitement citées dans l'étape en cours.
- Chaque étape se termine par : `flutter analyze` = 0 problème, `flutter test` = tout vert, un commit propre (message en français, impératif), et un rapport final listant : fichiers modifiés, tests ajoutés, ce qui n'a PAS pu être vérifié (tout ce qui exige un vrai appareil).
- En cas d'ambiguïté ou de contradiction avec le code existant : t'arrêter et le signaler plutôt qu'inventer.

## Modernisation

- Les éditions admin et client reçoivent TOUTES les évolutions ; tout écran qui diffère selon l'édition est testé dans les deux (client via le mécanisme d'édition injectable des tests : `Edition.debugOverride` / `Edition.resetOverride`).
- Aucune nouvelle dépendance.
- Données : ajouts rétro-compatibles uniquement. Nouvelles clés SharedPreferences autorisées : `payment_settings`, `clients`, `theme_accent`, `theme_dark_variant`. Jamais renommer ni supprimer l'existant. Tout champ JSON nouveau absent = valeur par défaut ; test sur un ancien JSON ; la sauvegarde v2 inclut les nouveautés et restaure toujours les anciennes.
- `receipt_builder` et l'impression thermique restent intacts. Licence, démo et Keygen restent intacts ; le filigrane DÉMO est conservé.
- Design : tokens de `lib/theme`, aucune couleur en dur, 48 dp, 320 dp + textScaler 1.3 sans débordement, clair/sombre, `MediaQuery.disableAnimationsOf` respecté, chiffres tabulaires pour les montants.
- Tests jamais supprimés ni affaiblis (on peut adapter des sélecteurs) ; le total ne diminue pas ; tests de durée avec marges larges.
- Régressions interdites : clés stables des articles, saisies non validées conservées, Annuler restaure tout, autocomplétion client et dernier prix, stats rafraîchies, pas de clavier au retour (UnfocusNavigatorObserver), prix vide = 1 FCFA à l'ajout, glissement de statut avec ANNULER, nombre d'articles dans l'historique, pas de catégories, photo caméra/galerie.
