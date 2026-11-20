# État d'avancement des éditions

Date de l'état des lieux : 2026-11-15

Branche : `feature/recette-vente`
HEAD avant ce rapport : `958fa46` — « Livre la recette et la documentation des éditions »

## 1. État Git

- `git status` : branche `feature/recette-vente`, arbre de travail propre avant la création de ce rapport. Aucun commit WIP n'était nécessaire.
- `git branch -a` : les branches locales `feature/editions`, `feature/licence`, `feature/onboarding`, `feature/keygen` et `feature/recette-vente` sont présentes. Les références distantes visibles sont `origin/main`, `origin/HEAD` et les anciennes branches `origin/refonte/p0-regles` et `origin/refonte/p1-argent`; aucune branche `feature/*` n'est visible sur `origin`.
- Les branches de fonctionnalités suivent bien l'ordre demandé, sur une même suite de commits :

  ```text
  feature/editions       2091c54
  feature/licence        9310433
  feature/onboarding     9fc3cc8
  feature/keygen         1978372
  feature/recette-vente  958fa46 (branche courante)
  ```

- `git log --oneline --graph --all -40` : ces cinq commits sont en chaîne au-dessus de `main` (`46cf06b`). `git stash list` : vide. Les branches de fonctionnalités n'ont pas de branche distante de suivi; leurs commits sont locaux.
- Fichiers non suivis avant ce rapport : aucun.
- Fichiers suivis de plus de 5 Mo : aucun. Un balayage des fichiers présents hors `.git` et `.dart_tool` a repéré 194 artefacts ignorés de plus de 5 Mo, essentiellement sous `build/`, `android/.gradle/`, `tools/keygen/build/`, `tools/keygen/android/.gradle/` et `windows/flutter/ephemeral/`. Les APK générés incluent :

  | Chemin | Taille |
  |---|---:|
  | `build/app/outputs/apk/admin/debug/app-admin-debug.apk` et `build/app/outputs/flutter-apk/app-admin-debug.apk` | 119,7 Mo chacun |
  | `build/app/outputs/apk/admin/release/app-admin-release.apk` et `build/app/outputs/flutter-apk/app-admin-release.apk` | 63,1 Mo chacun |
  | `build/app/outputs/apk/client/debug/app-client-debug.apk` et `build/app/outputs/flutter-apk/app-client-debug.apk` | 119,7 Mo chacun |
  | `build/app/outputs/apk/client/release/app-client-release.apk` et `build/app/outputs/flutter-apk/app-client-release.apk` | 58,9 Mo chacun |
  | `build/app/outputs/apk/debug/app-debug.apk` et `build/app/outputs/flutter-apk/app-debug.apk` | 159,2 Mo chacun |
  | `build/app/outputs/apk/release/app-release.apk` et `build/app/outputs/flutter-apk/app-release.apk` | 63,1 Mo chacun |
  | `tools/keygen/build/app/outputs/apk/release/app-release.apk` et `tools/keygen/build/app/outputs/flutter-apk/app-release.apk` | 49,9 Mo chacun |

  Ces APK et intermédiaires sont ignorés par Git; aucun n'est un fichier suivi ou non suivi.

## 2. Vérifications automatiques et audits

### Analyse et tests

| Projet/commande | Résultat |
|---|---|
| Racine — `flutter analyze` | Succès : aucun problème. |
| Racine — `flutter test --concurrency=1` | Succès : 263 tests, aucun échec. Aucun nom de test en échec. |
| `packages/license_core` — `dart analyze` | Succès : aucun problème. |
| `packages/license_core` — `flutter test` | Échec de lancement, pas échec d'un test : `Test directory "test" not found.` Le package n'a pas de répertoire de tests autonome. Ses cas sont testés depuis la racine, notamment dans `test/license_core_test.dart`, `test/encrypted_seed_backup_test.dart` et `test/pin_hasher_test.dart`. |
| `tools/keygen` — `flutter analyze` | Succès : aucun problème. |
| `tools/keygen` — `flutter test` | Succès : 15 tests, aucun échec. Le projet se trouve bien dans `tools/keygen/`. |

Aucun `flutter build` n'a été exécuté pendant cet état des lieux, conformément à la demande. Les builds d'APK mentionnés en section 11.5 sont ceux déjà réalisés lors du prompt 11.

### Édition admin

- Dans `lib/config/edition.dart`, `Edition.current` utilise `String.fromEnvironment('EDITION', defaultValue: 'admin')`; la valeur par défaut est donc `Edition.admin`. Test : `edition_test.dart` — « l’édition par défaut est admin ».
- `git diff main -- android/app/build.gradle.kts` montre l'ajout du chargement des propriétés client et des product flavors. Le `defaultConfig.applicationId` historique reste `com.example.invoice_app`; le flavor `admin` reprend ce même ID. Le bloc `buildTypes.release` préexistant et sa signature debug n'ont pas été modifiés. Le flavor admin n'ajoute pas de configuration de signature distincte : il conserve la configuration du type de build, identique à `main`.
- Le build admin a réussi au prompt 11. La comparaison de configuration et le build ne prouvent pas qu'une mise à jour s'installe par-dessus une ancienne version sur téléphone : cela reste **non vérifié**.

### Sécurité et recherche de données

- `git ls-files` filtré sur `key.properties`, `*.jks`, `*.keystore`, `*.p12` et `*.pfx` ne retourne aucun fichier.
- `git grep` sur les sources suivies trouve les mots `seed`, `mnemonic` et `privateKey` dans les implémentations de chiffrement, signature, récupération, stockage et dans les tests. La recherche de marqueurs de clé PEM (`BEGIN ... PRIVATE KEY`), `LICENSE_PRIVATE_KEY` et `PRIVATE_KEY_BASE32` ne trouve aucun résultat. Aucun vrai secret ou vraie phrase de récupération n'a été trouvé.
- Les valeurs de graine ci-dessous sont des fixtures déterministes de tests, expressément factices :
  - `test/encrypted_seed_backup_test.dart` et `test/license_core_test.dart` : octets `0..31`.
  - `test/client_end_to_end_test.dart`, `test/license_service_test.dart` et `test/license_settings_page_test.dart` : octets `1..32`.
  - `tools/keygen/test/activation_generator_screen_test.dart` : octets `30..61`.
  - `tools/keygen/test/history_and_generation_test.dart` : octets `20..51`.
  - `tools/keygen/test/license_verifier_integration_test.dart` : octets `255..224` et `100..131`.
  - Les tests BIP-39 créent leur phrase en mémoire; aucune phrase de récupération réelle ou fixe n'est stockée.
- La clé publique de l'application est lue par `String.fromEnvironment('LICENSE_PUBLIC_KEY')` dans `lib/services/license_service.dart`; Keygen lit aussi cette valeur de build. Aucune valeur de clé publique de vente n'est codée en dur.
- Recherche `Konté|Mohamed` dans `lib/` et `assets/` :
  - `lib/models/document_settings.dart` : « Facturier Konté Business Services » et « Solution conçue par Mohamed », valeurs historiques par défaut de l'édition admin. `DocumentSettings.defaultsFor(Edition.client)` les remplace par des champs neutres.
  - `lib/config/contact.dart` : « Mohamed », nom de contact commercial demandé.
  - `assets/` : aucun résultat.

### TODO/FIXME restant

La recherche sur les sources suivies trouve trois commentaires `TODO`, aucun `FIXME` :

- `android/app/build.gradle.kts:38` : « Specify your own unique Application ID »; l'ID admin historique doit justement rester inchangé.
- `android/app/build.gradle.kts:89` : commentaire de signature release debug.
- `tools/keygen/android/app/build.gradle.kts:27` : commentaire de signature release debug.

Les deux commentaires sur la signature rappellent que les builds actuels ne remplacent pas une configuration de publication dédiée.

## 3. Matrice d'avancement des prompts

`Fait et testé` signifie que les cas automatisés cités passent. Les essais Android réels restent séparément indiqués comme **non vérifiés**.

### Prompt 7 — Éditions

| Point | Statut | Fichiers et tests |
|---|---|---|
| 7.1 — Enumération, édition par défaut admin et nom client | **Fait et testé** | `lib/config/edition.dart`; `test/edition_test.dart` — « les éditions exposent leur nom et leur type », « l’édition par défaut est admin ». |
| 7.2 — Flavors, IDs, signature admin et signature client | **Partiel** — les flavors et l'ID admin sont comparés à `main`; les builds ont réussi. L'installation par-dessus l'ancienne édition n'est pas testée sur téléphone. | `android/app/build.gradle.kts`; build APK admin/client au prompt 11; comparaison `git diff main -- android/app/build.gradle.kts`. Pas de test automatisé d'installation/mise à jour. |
| 7.3 — Commandes de build dans le README | **Fait, non testé** comme documentation; les builds correspondants ont réussi au prompt 11. | `README.md`; validations de build du prompt 11. |
| 7.4 — Valeurs neutres client, anciennes valeurs admin | **Fait et testé** | `lib/models/document_settings.dart`; `test/document_settings_test.dart` — « défauts différents par édition et valeurs admin préservées », « premier chargement client utilise les défauts neutres ». |
| 7.5 — Authentification client sans identifiants par défaut et mot de passe facultatif | **Fait et testé** | `lib/services/auth_service.dart`; `test/auth_service_test.dart` — « client ne possède aucun identifiant par défaut », « client active et désactive le mot de passe avec vérification », « client valide le format lors de l’activation du mot de passe ». |
| 7.6 — AppGate et ordre des écrans | **Fait et testé** | `lib/config/app_gate.dart`; `test/app_gate_test.dart` — « admin conserve le parcours connexion puis principal », « client licencié suit assistant, tutoriel et mot de passe optionnel », « démo active ouvre le principal, démo expirée bloque sur licence ». |

### Prompt 8 — Licence hors ligne et démo

| Point | Statut | Fichiers et tests |
|---|---|---|
| 8.A.1 — Base32 Crockford tolérant | **Fait et testé** | `packages/license_core/lib/src/crockford_base32.dart`; `test/license_core_test.dart` — « les codes et clés tolèrent minuscules, espaces et tirets », « les entrées invalides sont rejetées ». |
| 8.A.2 — Code de demande déterministe dérivé de l'identifiant | **Fait et testé** | `packages/license_core/lib/src/request_code.dart`; `test/license_core_test.dart` — « les mêmes entrées produisent le même code et la même clé », « des appareils distincts ont des codes différents ». |
| 8.A.3 — Message signé et productId | **Fait et testé** | `packages/license_core/lib/src/license_message.dart`; `test/license_core_test.dart` — « une signature modifiée et un productId différent sont refusés ». |
| 8.A.4 — Clé d'activation, groupes et normalisation | **Fait et testé** | `packages/license_core/lib/src/activation_key.dart`; `test/license_core_test.dart` — normalisation et entrées invalides. |
| 8.A.5 — Signer/vérificateur Ed25519 | **Fait et testé** | `packages/license_core/lib/src/license_signer.dart`; `test/license_core_test.dart` — signature acceptée pour le bon code, autre code et signature altérée refusés. |
| 8.B.1 — Coordonnées commerciales | **Fait et testé pour l'affichage** | `lib/config/contact.dart`, `lib/screens/activation_screen.dart`; `test/activation_screen_test.dart` — « affiche le code de demande et le contact d’activation ». Les appels d'applications externes ne sont pas testés sur téléphone. |
| 8.B.2 — Identifiant Android, repli injectable et avertissement | **Partiel** — la lecture `ANDROID_ID` et le repli sont implémentés; le repli est persisté dans SharedPreferences et marqué non lié. Le canal natif et la vraie identité n'ont pas été testés sur appareil. | `android/app/src/main/kotlin/com/example/invoice_app/MainActivity.kt`, `lib/services/license_service.dart`; `test/license_service_test.dart` — « un identifiant Android défectueux utilise un repli persistant ». Le transfert manuel des préférences en mode repli n'est pas testé. |
| 8.B.3 — Service de licence et revérification de signature au démarrage | **Fait et testé** | `lib/services/license_service.dart`; `test/license_service_test.dart` — licence valide, autre appareil refusé, repli, signature stockée invalide refusée. |
| 8.B.4 — Décompte cumulatif au premier plan, pause et persistance | **Fait et testé** | `lib/services/demo_service.dart`; `test/demo_service_test.dart` — démo 15 minutes, reprise, pause en arrière-plan, expiration, licence qui ignore la démo. |
| 8.B.5 — Bandeau, bouton de paiement et expiration bloquante | **Fait et testé** | `lib/widgets/demo_banner.dart`, `lib/main.dart`; `test/client_end_to_end_test.dart` — « démo, filigrane, expiration, activation, parcours A et relance », scénario B. |
| 8.B.6 — Filigrane documents et blocage de l'impression pendant la démo | **Partiel** — PDF et images sont testés; le widget E2E vérifie le bouton Wi-Fi désactivé. L'impression Bluetooth réelle et l'impression sur matériel ne sont pas vérifiées. | `lib/services/pdf_service.dart`, `lib/services/invoice_image_service.dart`, `lib/screens/receipt_preview_screen.dart`; `test/pdf_document_test.dart` — « le réglage Filigrane contrôle aussi la mention de démo »; `test/invoice_image_test.dart`; E2E client. |
| 8.B.7 — Écran d'activation, saisie de clé et contacts | **Partiel** — écran et activation réussie sont testés; le lancement réel de tel, e-mail, WhatsApp, copier/coller natif n'est pas vérifié sur téléphone. | `lib/screens/activation_screen.dart`; `test/activation_screen_test.dart`; `test/client_end_to_end_test.dart`. |
| 8.B.8 — Licence exclue des sauvegardes/restaurations | **Fait et testé** | `lib/services/backup_service.dart`; `test/backup_service_test.dart` — « les identifiants de licence ne sont ni exportés ni restaurés ». |
| 8.B.9 — README et build avec clé publique | **Partiel** — documentation et build obfusqué existent; le dernier APK client a été compilé avec une valeur de test non valide et la signature debug, faute de clé de vente et de `android/key.properties`. | `README.md`, `android/app/build.gradle.kts`; build client au prompt 11 avec `--obfuscate`. Un APK de vente n'est pas produit. |

### Prompt 9 — Assistant, tutoriel et paramètres

| Point | Statut | Fichiers et tests |
|---|---|---|
| 9.1 — Assistant complet, champs obligatoires, données facture/reçu/produit, choix sécurité | **Fait et testé** | `lib/screens/onboarding_screen.dart`, `lib/main.dart`; `test/client_onboarding_test.dart` — nom obligatoire, « termine sans mot de passe et synchronise facture, reçu et produit », « active le mot de passe choisi pendant l’assistant »; E2E A/B. |
| 9.2 — Tutoriel 12 pages et accès permanent depuis Paramètres | **Fait et testé** | `lib/screens/tutorial_screen.dart`, `lib/screens/settings_screen.dart`; `test/client_onboarding_test.dart` — « le tutoriel peut être passé et enregistre son drapeau »; `test/screens_responsive_test.dart` — « Guide d’utilisation ». |
| 9.3 — Pages Licence, Aide et Sécurité côté client | **Fait et testé pour les vues et paramètres** | `lib/screens/settings/license_page.dart`, `help_contact_page.dart`, `security_page.dart`; `test/license_settings_page_test.dart` — « affiche licence, code, date et avertissement de repli »; `test/client_onboarding_test.dart` — activation/désactivation et changement des identifiants. Les liens externes ne sont pas vérifiés sur téléphone. |
| 9.4 — Thèmes clair/sombre et responsive 320 dp, textScaler 1.3 | **Fait et testé** | `test/screens_responsive_test.dart` — « lisible à 320 dp en clair et sombre », pages Assistant, Guide, Licence, Aide et Sécurité. |

### Prompt 10 — Keygen

| Point | Statut | Fichiers et tests |
|---|---|---|
| 10.1 — Identité BIP-39 de 12 mots et même clé après restauration | **Fait et testé** | `tools/keygen/lib/services/mnemonic_identity_service.dart`; `tools/keygen/test/mnemonic_identity_service_test.dart` — « une phrase générée puis restaurée produit la même clé publique ». |
| 10.2 — Affichage de la phrase et confirmation de trois mots | **Fait et testé** | `tools/keygen/lib/screens/recovery_phrase_screen.dart`; `tools/keygen/test/keygen_app_flow_test.dart` — « premier démarrage, confirmation, PIN et génération complète »; service de confirmation couvert par le test mnemonic. |
| 10.3 — Restauration BIP-39 et correspondance de clé publique | **Partiel** — restauration, contrôle de phrase et identité cryptographique sont testés au niveau service; suggestions et interaction complète de l'écran Restaurer ne sont pas couvertes par un test widget dédié. | `tools/keygen/lib/screens/restore_phrase_screen.dart`, `mnemonic_identity_service.dart`; `tools/keygen/test/mnemonic_identity_service_test.dart`. |
| 10.4 — Sauvegarde AES-256-GCM/PBKDF2 et partage/import de fichier | **Partiel** — chiffrement, mauvaise phrase, altération, longueur de graine et nombre d'itérations sont testés dans le cœur; sélecteur et partage natifs de fichier ne sont pas testés sur appareil. | `packages/license_core/lib/src/encrypted_seed_backup.dart`, `tools/keygen/lib/screens/seed_backup_screen.dart`; `test/encrypted_seed_backup_test.dart`, `tools/keygen/test/history_and_generation_test.dart` — politique de phrase de passe. |
| 10.5 — Clé privée au repos et écran de clé publique | **Partiel** — le code utilise `flutter_secure_storage`; les tests injectent un stockage mémoire et le test croisé vérifie la clé. Stockage sécurisé Android et copie depuis l'écran public non vérifiés sur téléphone. | `tools/keygen/lib/services/secure_store.dart`, `public_key_service.dart`, `public_key_screen.dart`; `tools/keygen/test/license_verifier_integration_test.dart`. |
| 10.6 — PIN, hachage salé, 5 essais et délai croissant | **Fait et testé** | `tools/keygen/lib/services/pin_lock_service.dart`, `packages/license_core/lib/src/pin_hasher.dart`; `tools/keygen/test/pin_lock_service_test.dart` — configuration, 30/60 secondes et validation 4–6 chiffres; `test/pin_hasher_test.dart`. |
| 10.7 — Génération d'activation, validation, doublon et champs vente | **Fait et testé** | `tools/keygen/lib/screens/activation_generator_screen.dart`; `tools/keygen/test/activation_generator_screen_test.dart` — génération vérifiable, code invalide et doublon; `history_and_generation_test.dart` — montant entier. |
| 10.8 — Historique, total, CSV/JSON et doublons | **Partiel** — logique de service, total, CSV/JSON et fusion sans doublon sont testés; recherche, copie de clé et suppression confirmée dans l'écran n'ont pas de couverture widget complète. | `tools/keygen/lib/services/history_service.dart`, `tools/keygen/lib/screens/history_screen.dart`; `tools/keygen/test/history_and_generation_test.dart`. |
| 10.9 — Thème, cibles tactiles 48 dp et responsive 320 dp | **Partiel** — le parcours complet est exécuté à 320 dp, mais il n'y a pas de test Keygen qui contrôle le débordement à textScaler 1.3, toutes les cibles 48 dp et thème clair/sombre. | `tools/keygen/lib/keygen_app.dart`; `tools/keygen/test/keygen_app_flow_test.dart` — test widget à largeur 320 dp. |

### Prompt 11 — Recette et livraison

| Point | Statut | Fichiers et tests |
|---|---|---|
| 11.1 — E2E démo → activation → assistant A/B → tutoriel → facture → relance; mauvaise clé et réinstallation simulée | **Partiel** — le parcours automatisé complet passe pour A/B, autre appareil et préférences vidées. Le contrôle thermique sur hôte vérifie Wi-Fi; Bluetooth et l'ensemble des actions natives sont non vérifiés sur appareil. | `test/client_end_to_end_test.dart` — « démo, filigrane, expiration, activation, parcours A et relance », « démo, expiration, activation, parcours B sans mot de passe et relance », « refuse un autre appareil et conserve code/clé après effacement des prefs ». |
| 11.2 — Régression admin, historique ≥201 tests sans modification, mise à jour sur ancienne APK | **Partiel** — 263 tests passent, mais l'assertion de durée dans `test/demo_service_test.dart` a été modifiée de 30 à 15 minutes pour suivre la dernière consigne. Le build admin a réussi; l'installation par-dessus l'ancienne version n'est pas testée sur téléphone. | Suite racine 263 tests; `test/demo_service_test.dart`; `android/app/build.gradle.kts`. |
| 11.3 — Aucun secret suivi, clé publique non codée, build client obfusqué | **Fait et testé** pour les fichiers suivis et la commande de build. Les fixtures déterministes indiquées en section 2 sont factices. Une configuration de build avec clé absente ou `TEST_ONLY_NOT_FOR_SALE` affiche l'erreur « Cette version n'est pas prête à la vente : clé publique manquante » et désactive l'activation (`test/activation_screen_test.dart`). Le build client de test antérieur n'est pas publiable. | Audit `git ls-files`/`git grep`; `lib/services/license_service.dart`, `lib/screens/activation_screen.dart`; `test/activation_screen_test.dart`; build client obfusqué au prompt 11. |
| 11.4 — Documentation vente, tests manuels et README monorepo | **Fait, non testé** par tests automatisés de documentation. | `docs/LICENCE.md`, `docs/TESTS-MANUELS-CLIENT.md`, `README.md`. |
| 11.5 — Analyses, toutes les suites, builds et tag | **Partiel** — analyse sans problème dans les trois projets; 263 tests racine et 15 Keygen passent. `packages/license_core` n'a pas de suite locale, et `flutter test` y échoue faute de répertoire `test/`; ses tests s'exécutent depuis la racine. Les trois APK ont compilé antérieurement et le tag existe localement. Pas de signature client de production, de tests téléphone ni de push GitHub. | `test/`, `tools/keygen/test/`, `test/license_core_test.dart`; branches/commits `feature/recette-vente`, tag `v3.0.0-editions`. |

## 4. Décisions, écarts et risques

### Choix d'implémentation

- `tools/keygen` est l'emplacement imposé par le prompt. La wordlist BIP-39 anglaise a été retenue pour l'interopérabilité; les phrases réelles sont générées au démarrage.
- Dépendances et versions résolues principales : `cryptography 2.9.0`, `bip39_mnemonic 4.1.0`, `flutter_secure_storage 11.2.0`, `file_picker 13.3.3`, `share_plus 13.3.1`; `file_picker` et `share_plus` ont été montés pour résoudre leur conflit de contrainte `win32` avec `flutter_secure_storage`. L'application utilise aussi `url_launcher` pour les contacts.
- L'identifiant Android utilise `Settings.Secure.ANDROID_ID` via MethodChannel. Lorsque l'ID est indisponible/défectueux, `LicenseService` génère 16 octets aléatoires et les persiste dans SharedPreferences sous `license_device_identifier`, en marquant `deviceBound=false`. Le prompt demandait un repli persistant, mais ne fixait pas son stockage. Le scénario de copie manuelle de ces préférences vers un second téléphone en mode repli n'est pas couvert; l'interface avertit que la licence peut ne pas être conservée.
- Le chronomètre utilise `Stopwatch` et `WidgetsBindingObserver`, avec persistance du temps cumulé. La méthode suit le prompt; c'est la durée qui a changé : prompt 8 indiquait 15 minutes, une confirmation utilisateur ultérieure a retenu 30 minutes, puis le prompt 11 a explicitement redemandé 15 minutes. Le code actuel et ses tests sont à 15 minutes.
- La clé publique est codée en Base32 Crockford et injectée par `--dart-define=LICENSE_PUBLIC_KEY`; ce format est demandé par les prompts précédents, pas une invention de cette étape.

### Écarts et consignes non entièrement vérifiées

- Le test historique `test/demo_service_test.dart` a été ajusté de 30 à 15 minutes. La suite actuelle passe, mais la condition littérale « suite historique sans modification » du prompt 11 n'est donc pas entièrement respectée.
- `packages/license_core` ne possède pas de dossier `test/`. Les tests du cœur sont dans la suite racine; la commande de test autonome demandée a été exécutée et a retourné « Test directory not found », sans test en échec.
- Le build client précédent a utilisé `TEST_ONLY_NOT_FOR_SALE` et la signature debug, car la vraie clé publique et `android/key.properties` n'étaient pas disponibles. Il prouve la compilation avec `--obfuscate`, pas une activation de vente ni une signature distribuable.
- Le build client a signalé que la bibliothèque ELF générée contient du DWARF non obfusqué. Cela n'annule pas l'option Dart `--obfuscate`; la sortie avait indiqué `--strip` pour retirer ces informations natives.
- Aucun prompt n'a demandé de pousser les branches; aucun push n'a été effectué. Les branches et le tag de livraison sont locaux.
- Le nouvel accès au tutoriel en édition admin a été ajouté explicitement par le prompt 9. Les autres changements sont conditionnés par l'édition : `Edition.current` reste `admin` par défaut, les valeurs admin `DocumentSettings` sont préservées, `AuthService`/`AppGate` gardent leur chemin admin, et les services d'impression et permissions protégés n'ont pas été modifiés. Les tests `app_gate_test.dart`, `auth_service_test.dart` et `document_settings_test.dart` couvrent ces invariants; la mise à jour physique de l'app admin reste non vérifiée.
- Les appels d'activation externes, stockage Android sécurisé, comportement exact d'`ANDROID_ID`, sélection/partage de fichiers, partage WhatsApp, permissions et impression réelle sont **non vérifiés** sans téléphone.

## 5. Alignement client (2026-11-20)

Branche : `fix/alignement-client`, créée depuis `main` (`1de77b0`). `main`
contient bien `feature/garde-cle-publique` (`1acd0c9`).

### Diagnostic initial

Le constat de départ (« modifications présentes seulement en édition admin »)
ne correspondait pas à l'état Git : les quatre modifications n'existaient que
sur `feature/saisie-cle-activation`, dans les commits `326d5b4` (« Supprime les
catégories des produits ») et `8129df2` (« Améliore les photos et
l'historique »), **non fusionnés dans `main`**. Aucune n'était conditionnée par
`Edition`/`isClient`, et il n'existe pas de copie client des écrans concernés
(l'assistant, le tutoriel et la page Produits sont uniques). Une compilation
depuis `main` ne pouvait donc afficher ces modifications dans **aucune** des
deux éditions ; seule une compilation depuis `feature/saisie-cle-activation`
les montrait. Les deux commits ont été portés sur `fix/alignement-client`
(`a3a5d86`, `c1ddcf7`), sans toucher à `license_core`, au Keygen, à
`ActivationScreen`, à l'`applicationId`, à la signature ni à l'impression.

| Modification | Implémentation | Conditionnement d'édition | Copie client |
|---|---|---|---|
| a — Catégories supprimées | `326d5b4` : `lib/models/product.dart` (lecture conservée), `lib/screens/settings/products_page.dart`, `lib/widgets/product_grid_sheet.dart`, `lib/widgets/product_form_dialog.dart`, `lib/screens/onboarding_screen.dart`, `lib/screens/settings_screen.dart`, `lib/services/product_service.dart`, `README.md` | Aucun | Aucune, écrans partagés |
| b — Photo produit (caméra, galerie, suppression) | `8129df2` : `lib/widgets/product_form_dialog.dart` (même formulaire pour les Paramètres et la feuille de choix) | Aucun | Aucune |
| c — Annulation du glissement de statut | `8129df2` : `lib/screens/history_screen.dart` | Aucun | Aucune |
| d — Nombre d'articles sur la carte | `8129df2` : `lib/screens/history_screen.dart` | Aucun | Aucune |

### Corrections complémentaires de cette branche

- Tri alphabétique (insensible à la casse) des produits dans
  `lib/screens/settings/products_page.dart` et `lib/widgets/product_grid_sheet.dart`.
- Bouton d'annulation du SnackBar libellé « ANNULER » dans
  `lib/screens/history_screen.dart`.
- Réglage de test `Edition.debugOverride` / `Edition.resetOverride`
  (`@visibleForTesting`) dans `lib/config/edition.dart` pour exécuter les
  mêmes tests dans les deux éditions.
- `android/app/src/main/AndroidManifest.xml` déclare `CAMERA` (aucun manifeste
  de flavor séparé) ; la demande d'exécution est déjà gérée par
  `ProductFormDialog` (refus → message clair + accès aux paramètres).

### Vérifications

| Commande | Résultat |
|---|---|
| `flutter analyze` | 0 problème. |
| `flutter test --concurrency=1` | 285 tests, tous verts (dont 14 nouveaux dans `test/editions_alignment_test.dart`, exécutés une fois en admin et une fois en client). |

Aucun `flutter build` n'a été lancé. Restent **non vérifiés** sans appareil :
la caméra réelle et la boîte de dialogue de permission Android, le sélecteur
galeries, ainsi que le rendu visuel des deux éditions installées.

## 6. Reste à faire

À reprendre dans l'ordre des prompts :

| Ordre | Travail restant | Taille |
|---|---|---|
| Prompt 7 | Installer l'APK admin sur un téléphone déjà équipé de l'ancienne version; vérifier mise à jour, applicationId, signature et conservation des données. | Moyen |
| Prompt 8 | Tester l'ID Android natif et les contacts externes; vérifier sur appareil l'expiration, le PDF/image et le blocage des deux modes d'impression. Pour un appareil en repli, vérifier explicitement la copie des préférences. | Moyen |
| Prompt 9 | Vérifier le choix de logo, les liens d'Aide, ainsi que l'assistant, le mot de passe et le tutoriel sur téléphone; corriger seulement si l'essai révèle un défaut. | Moyen |
| Prompt 10 | Recetter Keygen sur Android : stockage sécurisé, verrouillage, restauration 12 mots, sauvegarde chiffrée, sélection/import/partage de fichier, export d'historique et interface responsive. Ajouter des tests ciblés si des lacunes de code sont constatées. | Gros |
| Prompt 11 | Générer le keystore client hors dépôt, créer `android/key.properties`, refaire le build client obfusqué avec la vraie clé publique, valider l'activation réelle et la réinstallation; terminer la recette admin et Keygen, puis pousser les branches et le tag vers GitHub. | Gros |
