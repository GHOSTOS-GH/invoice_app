# Recette manuelle sur téléphone — édition client

Ces contrôles nécessitent un ou deux appareils Android et, pour l'impression,
une imprimante thermique compatible. Notez le modèle du téléphone, la version
d'Android, les versions APK testées et le résultat de chaque étape.

## Préparation

- Préparer l'APK `admin` de mise à jour, signé comme l'ancienne édition.
- Préparer un APK `client` obfusqué, signé avec le keystore client et construit
  avec la clé publique de l'identité Keygen de test.
- Garder Keygen et une clé de test pour chaque appareil. Préparer une
  sauvegarde de factures de test.
- Si possible, garder une imprimante Bluetooth et une imprimante Wi-Fi à
  portée.

## Scénario

1. **Éditions côte à côte et mise à jour admin**
   - Installer l'ancienne édition admin avec des factures et produits de test.
   - Installer la nouvelle édition admin par-dessus avec `adb install -r`.
   - Vérifier que l'installation réussit, que l'application admin s'ouvre et
     que ses données sont toujours présentes.
   - Installer l'édition client séparément. Vérifier que les deux icônes
     apparaissent et que chaque édition ouvre les bonnes données.
2. **Démo**
   - Effacer les données de l'édition client, puis la lancer.
   - Vérifier le bandeau, le compte à rebours de 15 minutes et **Payer
     maintenant**. Vérifier que le compte à rebours diminue après quelques
     minutes et que l'application peut être fermée puis rouverte sans le
     remettre à zéro.
   - Créer une facture de test et générer un PDF : vérifier la mention/filigrane
     de démo lorsque le réglage Filigrane est activé.
   - Ouvrir l'aperçu du reçu : vérifier que Bluetooth et Wi-Fi sont désactivés
     pendant la démo.
   - Utiliser **Payer maintenant** pour accéder à l'écran de licence sans
     attendre l'expiration. Vérifier aussi l'écran après une expiration réelle
     de 15 minutes sur une installation de test dédiée.
3. **Demande et activation**
   - Copier puis partager le code de demande par WhatsApp (le partage nécessite
     une application compatible). Vérifier que le texte partagé contient le
     code complet.
   - Dans Keygen, générer une clé correspondant à ce code et l'envoyer au
     téléphone. Vérifier que la bonne clé active l'appareil et qu'une clé
     destinée à un autre appareil est refusée.
   - Vérifier l'assistant, le choix avec mot de passe puis la connexion (variante
     A). Recommencer sur une installation propre avec l'option sans mot de
     passe (variante B). Vérifier le tutoriel dans les deux cas.
4. **Persistance de l'activation**
   - Fermer puis relancer l'édition client activée. Elle doit aller directement
     à l'application, sans licence, assistant, tutoriel ni connexion (si la
     variante B a été choisie).
   - Désinstaller puis réinstaller l'édition client sur le même appareil.
     Vérifier le code de demande; si les préférences ont été supprimées,
     saisir de nouveau la même clé. La clé doit être acceptée pour le même
     code.
5. **Facture et partage**
   - Créer une facture avec 3 articles : 2 × 1 500, 1 × 2 500 et 4 × 500 FCFA.
     Le total attendu est **7 500 FCFA**. Vérifier l'historique, le PDF et le
     partage de facture.
   - Après activation, imprimer le reçu par Bluetooth puis par Wi-Fi si les
     deux imprimantes sont disponibles.
6. **Sauvegarde sur une installation non activée**
   - Restaurer la sauvegarde de factures sur l'édition client d'un autre
     appareil encore non activée.
   - Vérifier que les données restaurées ne déverrouillent pas l'application :
     l'écran de licence reste requis. Activer ensuite avec une clé liée au
     code de demande de cet appareil si la suite du test le nécessite.

## Nouvelles fonctions de la modernisation — contrôles sur téléphone

À dérouler sur l'APK **client** (et, si possible, sur l'APK admin) :

- **Paiements**
  - [ ] Créer une facture de 4 900 FCFA avec un acompte de 1 900 FCFA : l'Historique affiche « Acompte · reste 3 000 FCFA ». Ouvrir le détail, toucher **Solder**, enregistrer : la facture passe **Payée**, reste 0 FCFA.
  - [ ] Partager le PDF soldé : le tampon **PAYÉE** est visible (option active). Le désactiver dans Réglages → Facture (PDF & images) puis vérifier qu'il disparaît.
  - [ ] Refuser un montant supérieur au reste ; supprimer un paiement demande confirmation.
- **Dettes et rappel WhatsApp**
  - [ ] Avec deux factures impayées pour un client ayant un téléphone, ouvrir **Dettes** : total, vues Par client / Par facture, tri et filtre Plus de 30 jours sont corrects.
  - [ ] Encaisser un montant partiel : l'aperçu de répartition est juste, puis **ANNULER** restaure les soldes.
  - [ ] Toucher **Rappel WhatsApp** puis **Envoyer sur WhatsApp** : WhatsApp s'ouvre sur la conversation du numéro (`+221…`) avec le message prérempli (nom, montant, nombre de factures, références).
- **Clients et prix spéciaux**
  - [ ] Réglages → Clients : renseigner téléphone, adresse, note ; tester Appeler et WhatsApp.
  - [ ] Ajouter un prix spécial (Riz parfumé à 1 200 FCFA), créer une facture pour ce client avec ce produit : l'encart **Prix spécial** s'affiche et 1 200 est prérempli.
  - [ ] Ajouter un produit sans aucun prix : ligne à 1 FCFA avec le badge **Prix à confirmer** ; l'Historique et le bandeau du **Partage** l'indiquent aussi. Vérifier le **Total dépensé** de la fiche client.
- **Montant en lettres**
  - [ ] Réglages → Facture (PDF & images) : activer le montant en lettres, personnaliser la phrase, partager une facture de 7 500 FCFA en PDF : le montant en toutes lettres et la phrase sont lisibles et corrects.
- **Accents et caractères spéciaux**
  - [ ] Client « Aïssatou Diop », article « Riz parfumé » : PDF, PNG/JPG, WhatsApp, fiche client et CSV (Excel/LibreOffice) affichent correctement les accents ; sauvegarde/restauration les conserve.
- **Thème sombre profond et accents**
  - [ ] Réglages → Apparence : tester les 6 accents en clair et en sombre, puis **Sombre profond**. Vérifier la lisibilité des badges de paiement, puces et boutons sur Accueil, Historique, Détail, Stats, Dettes, Clients et Partage. Le choix persiste au redémarrage.
  - [ ] Activer « Réduire les animations » dans Android : les transitions et compteurs deviennent instantanés, sans blocage.
- **Caméra et galerie**
  - [ ] Réglages → Produits : ajouter une photo depuis la **caméra** puis depuis la **galerie**, vérifier l'aperçu et la compression, la persistance après redémarrage, puis la sauvegarde/restauration de l'image.
- **Tutoriel client**
  - [ ] Vérifier que le Guide d'utilisation contient les pages **Paiements**, **Dettes**, **Clients** et **Montant en lettres**, et que la page Sécurité et licence mentionne la licence et le mode démo.

## Limites à noter

L'effacement des données ou une désinstallation peut réinitialiser le temps de
démo. Une réinitialisation d'usine peut aussi modifier l'identifiant Android;
consigner le nouveau code et appliquer la procédure de réémission de
[`LICENCE.md`](LICENCE.md). Ne conclure à la compatibilité des imprimantes,
de WhatsApp, des signatures Android ou de la mise à jour admin qu'après un
essai réel sur les appareils ciblés.
