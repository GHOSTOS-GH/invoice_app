# Prompt — Nettoyage, corrections et nouvelles fonctionnalités
Lis CLAUDE.md, AGENTS.md et docs/AVANCEMENT-MODERNISATION.md. Branche `feature/m4-ajustements` depuis main.
Vérifie d'abord `git log -3` et que main contient bien le tag v3.1.0-modernisation. Copie intégralement cette consigne dans docs/SPEC-3.md avant de commencer, puis commit.
Protocole Git identique aux prompts précédents (fusion --no-ff seulement si analyze = 0 et tests verts ; pas de force-push ; tag `v3.2.0-ajustements` à la fin ; push main + tags + branche). Aucune nouvelle dépendance sauf `local_auth`, explicitement autorisée au lot 1. Ne touche pas à android/ (déjà ajusté par l'utilisateur pour builder localement) sauf si local_auth l'exige, auquel cas documente le changement dans docs/DEPENDANCES.md.

LOT 1 — Déverrouillage par empreinte digitale (une fois par jour)
- Ajoute `local_auth` (et `local_auth_android`/`local_auth_darwin` si requis par la résolution). Vérifie sur pub.dev qu'elle est maintenue et compatible Flutter 3.44+.
- AuthService (ou un nouveau BiometricAuthService) : `isBiometricAvailable()` (capteur présent ET activé par le système), réglage `biometricUnlockEnabled` (clé `biometric_unlock`, faux par défaut) proposé UNIQUEMENT si disponible, dans Paramètres > Sécurité, à côté du mot de passe journalier (texte clair : « Déverrouiller par empreinte au lieu du code, une fois par jour »).
- Quand activé : à l'écran de connexion quotidienne, si biométrie disponible, propose d'abord l'empreinte (bouton ou déclenchement automatique) ; en cas d'échec, d'annulation, de capteur momentanément indisponible ou si le réglage est désactivé entre-temps, repli immédiat et sans friction sur le code existant (jamais de blocage total). La vérification biométrique ne remplace PAS le hachage du code stocké : elle ne fait que débloquer l'accès pour la journée, exactement comme le ferait la saisie du code.
- Édition client : la connexion journalière n'existe que si le mot de passe est activé (règle déjà en place) ; la biométrie suit la même condition.
- Tests : disponibilité simulée vraie/fausse, activation visible seulement si disponible, repli sur le code dans tous les cas d'échec, persistance du réglage, aucune régression sur la connexion par code seul, deux éditions.

LOT 2 — Confirmation avant de changer un statut par glissement
- Historique : le glissement (En cours/En livraison/Livrée, dans les deux sens) ouvre une boîte de confirmation compacte (« Marquer cette facture comme livrée ? » avec le nom du client et le montant ; boutons Confirmer/Annuler) AVANT d'appliquer le changement. Si annulé ou fermé sans choix, la carte revient à sa position et rien n'est modifié (comportement actuel du Dismissible à adapter : utilise confirmDismiss plutôt que l'ancien SnackBar ANNULER après coup pour ce cas précis). Garde la rapidité : pas de double confirmation, une seule boîte, fermeture par toucher à l'extérieur = annuler.
- Le mode sélection (action de masse) n'a pas besoin de cette confirmation supplémentaire s'il en a déjà une.
- Tests : confirmation affichée avec les bonnes infos, Confirmer applique, Annuler et toucher à l'extérieur n'appliquent rien, les deux sens (avance/retour) fonctionnent, pas de régression sur les tests de glissement existants (adapte-les au lieu de les supprimer).

LOT 3 — Semaine (lundi à dimanche) à la place d'« Aujourd'hui » sur l'Accueil
- HomeScreen : renomme/retravaille la carte héros pour afficher la semaine EN COURS, du lundi au dimanche (le lundi est le début même si la semaine n'est pas terminée). Libellé « Cette semaine » avec la plage de dates (ex. « 15 – 21 déc. »), total de la semaine, nombre de factures de la semaine, variation vs la semaine précédente (même méthode que la variation jour actuelle, adaptée à 7 jours contre 7 jours). La mini courbe passe de 7 jours glissants à 7 points (un par jour de la semaine, lundi à dimanche, y compris les jours futurs de la semaine à zéro).
- Garde la logique de calcul des autres cartes (à encaisser, en cours) inchangée.
- Tests : semaine qui commence un lundi même si aujourd'hui est mercredi, somme et nombre corrects sur un jeu de factures à cheval sur deux semaines, variation vs semaine précédente, 320 dp/1.3.

LOT 4 — La barre flottante ne doit plus cacher le contenu
- Diagnostique d'abord le problème exact (padding de la liste insuffisant sous la barre, ou barre qui ne descend pas au défilement) avant de corriger.
- Corrige par les deux moyens combinés : (a) chaque écran avec une liste défilante sous la barre (Accueil, Historique, Stats, Réglages, Dettes, Clients) réserve assez d'espace en bas (padding ou SafeArea tenant compte de la hauteur réelle de FloatingPillNav) pour qu'aucun contenu ne reste caché derrière elle, même en bout de liste ; (b) la barre se rétracte légèrement (glisse vers le bas, reste visible en partie ou se réduit) quand l'utilisateur défile vers le bas, et réapparaît en défilant vers le haut ou à l'arrêt du défilement (comportement doux, pas de saccade). Garde le masquage déjà existant quand le clavier est ouvert.
- Tests : aucun dernier élément de liste n'est recouvert sur les écrans concernés (vérifie par le rect de la barre vs le rect du dernier élément), la barre réapparaît après un défilement vers le haut, 320 dp/1.3, deux éditions.

LOT 5 — Refaire la page Dettes : créances manuelles
- Nouveau modèle `ManualDebt { id, clientName, amount int>0, note?, createdAt, invoiceId? (référence optionnelle vers une facture existante), payments: List<Payment> }` dans une nouvelle clé `manual_debts` (additive, incluse dans la sauvegarde v2, absente d'une ancienne sauvegarde = aucune créance manuelle). `ManualDebtService` (cache + ChangeNotifier), solde = amount − somme des paiements (réutilise le modèle Payment existant).
- DebtsScreen : bouton « Ajouter une dette » (nom du client, obligatoire ; montant en FCFA entier, obligatoire ; note optionnelle ; sélection optionnelle d'une facture existante de ce client, via recherche, pour en garder la trace). Les créances manuelles apparaissent dans les deux vues (Par client : fusionnées avec les dettes de factures du même client, normalizeKey comme ClientPriceIndex ; Par facture ou liste équivalente pour les créances manuelles sans facture : affichées avec un badge « Manuelle »). L'encaissement, la répartition « plus ancienne d'abord », le rappel WhatsApp, l'historique d'ancienneté et l'export CSV existants prennent en compte les créances manuelles de façon homogène avec les factures. Suppression d'une créance manuelle avec confirmation (ne supprime jamais la facture référencée).
- Fiche client : les créances manuelles du client apparaissent dans son solde dû et dans un onglet ou une section dédiée.
- Tests : création avec et sans facture liée, fusion par client avec les dettes de factures, encaissement et répartition mixte facture + créance manuelle, suppression, ancienne sauvegarde sans manual_debts, CSV, 320 dp/1.3, deux éditions.

LOT 6 — Nombre d'unités au lieu du nombre d'articles dans l'historique
- Remplace, sur la carte compacte de l'historique (InvoiceCompactCard) UNIQUEMENT, le nombre de lignes par la somme des quantités de tous les articles de la facture (« 5 unités », singulier/pluriel). Vérifie s'il existe déjà un total de quantité réutilisable (ex. display.totalQuantity vu dans le détail) ; sinon calcule-le simplement. Ne touche pas à l'affichage du nombre de lignes ailleurs si un autre écran en a besoin pour une autre raison (vérifie d'abord).
- Tests : 2 articles de quantités différentes affichent la somme et non le compte de lignes, singulier/pluriel, 320 dp/1.3.

LOT 7 — Nettoyage : retirer la carte Paiement de la création de facture
- Retire entièrement la carte « Paiement » (Non payé / Acompte / Payé en totalité) de NewInvoiceScreen. La facture est créée SANS paiement initial (non suivie par défaut, comme avant le lot Paiements), quel que soit le réglage `trackNewInvoices`.
- Le suivi des paiements reste disponible APRÈS création, depuis le détail de la facture (bouton « Suivre le paiement » déjà existant), inchangé.
- Vérifie et nettoie : le réglage `payment_settings.trackNewInvoices` devient sans effet sur la création (documente-le dans Paramètres > Paiements ou retire le réglage s'il ne sert plus à rien ailleurs, en gardant la clé lisible pour compatibilité).
- Tests : une facture finalisée est non suivie par défaut ; adapte les tests qui vérifiaient la carte de paiement à la création sans les supprimer s'ils testent autre chose d'utile (ex. extraire la logique testée vers le détail) ; pas de régression sur l'encaissement depuis le détail.

LOT 8 — Nettoyage : simplifier les filtres de l'historique
- Retire les 5 puces de filtre par paiement (Impayées, Acompte, Payées, Non suivies, Prix à confirmer) de la barre de filtres principale. Les badges de paiement et de prix à confirmer restent visibles sur chaque carte (information, pas de filtre retiré ailleurs).
- Déplace ces 5 options dans la feuille d'options existante (tri, exports, Dettes) sous une section « Filtrer par paiement », pour qui en a besoin sans encombrer l'écran principal. Garde le bandeau « N anciennes factures non suivies » qui ouvre déjà ce filtre.
- Tests : la barre principale ne montre plus que les filtres de statut (En cours/En livraison/Livrée/Archivée) ; les 5 filtres de paiement restent accessibles et fonctionnels depuis la feuille d'options ; le bandeau non suivies fonctionne toujours ; 320 dp/1.3.

LOT 9 — Nettoyage du code
- `flutter analyze --no-pub` : corrige toutes les dépréciations SIGNALABLES par la version de Flutter du projet déclarée dans pubspec.lock (ignore celles qui n'existent que sous une version de SDK plus récente que celle installée sur la machine de build de l'utilisateur, documente-les sans les « corriger » à l'aveugle).
- Retire tout code mort : widgets, méthodes, imports, fichiers non référencés (vérifie avec grep avant suppression), notamment tout reste de la carte Paiement retirée au lot 7 et des puces retirées au lot 8.
- Vérifie qu'aucun doublon de logique n'existe entre les filtres déplacés (lot 8) et ce qui reste affiché sur les cartes.
- Ne change AUCUN comportement fonctionnel dans ce lot : uniquement suppression de code mort, correction de dépréciations sûres, et petites clarifications (renommage de variables trop ambiguës) si elles n'affectent aucun test.

FIN
1. analyze = 0 (hors dépréciations documentées comme liées à la version du SDK) ; tests tous verts, total ≥ celui d'avant ce prompt ; greps habituels = 0.
2. Fusionne dans main (--no-ff), tag `v3.2.0-ajustements`, push main + tags + branche.
3. UN SEUL build de contrôle avec la commande qui a fonctionné pour l'utilisateur sur sa machine (cherche-la dans docs/DEPENDANCES.md ou l'historique git ; si absente, utilise `flutter build apk --debug --flavor admin --dart-define=EDITION=admin`).
4. Mets à jour docs/AVANCEMENT-MODERNISATION.md (nouveau tableau pour ce prompt, un lot par ligne) et docs/CHANGELOG-modernisation.md.
5. Rapport final détaillé : pour chaque lot, fichiers touchés, décisions prises (notamment le repli biométrique et la fusion dette manuelle/facture) ; liste précise de ce qui est invérifiable sans téléphone (biométrie en particulier) ; nombre de tests avant/après.
