# Vente et licence de l'édition client

## Préparer une version à vendre

1. Dans Keygen, créez l'identité de signature et sauvegardez les 12 mots de
   récupération hors du téléphone. Notez la clé publique affichée.
2. Créez un keystore Android de publication pour l'application client (voir
   « Signature Android client » ci-dessous). Ce keystore est différent de
   l'identité Ed25519 de Keygen.
3. Créez `android/key.properties` avec le chemin du keystore et ses mots de
   passe. Ce fichier et le keystore doivent rester privés et hors du dépôt.
4. Depuis la racine du dépôt, compilez l'APK client en fournissant la clé
   publique Keygen :

   ```powershell
   flutter build apk --release --flavor client --dart-define=EDITION=client --dart-define=LICENSE_PUBLIC_KEY=<CLE_PUBLIQUE_CROCKFORD> --obfuscate --split-debug-info=build/symbols
   ```

   Archivez les fichiers de symboles avec la version correspondante. Ne les
   distribuez pas avec l'APK. Ne construisez pas deux éditions simultanément.

## Procédure de vente

1. Le client installe l'APK Facturier client. À la première ouverture, il
   bénéficie d'une démo de 15 minutes avec un bandeau et un compte à rebours.
2. À l'expiration de la démo, ou en touchant **Payer maintenant**, l'écran
   d'activation affiche son code de demande. Le client peut le copier ou le
   partager, notamment par WhatsApp.
3. Dans Keygen, saisissez ce code de demande, puis les informations de vente
   requises par l'application. Vérifiez le code avant de générer la clé.
4. Envoyez uniquement la clé d'activation au client. Il la saisit dans
   Facturier. La signature Ed25519 est vérifiée localement : une connexion
   Internet n'est pas nécessaire.
5. Après activation, l'assistant de configuration s'affiche une fois. Selon le
   choix du client, il définit un mot de passe ou ouvre directement
   l'application; il peut ensuite suivre le tutoriel.

Une activation valide est liée au code de demande de l'appareil et demeure
valide hors ligne. La clé est enregistrée localement. Une fermeture ou un
redémarrage normal de l'application ne redemande ni licence, ni assistant, ni
tutoriel.

## Réinitialisation, réinstallation et restauration

- **Effacement des données ou réinstallation :** les préférences locales,
  notamment la licence et le temps de démo utilisé, peuvent être supprimées.
  La démo peut donc recommencer; cette protection ne prétend pas empêcher une
  réinitialisation locale. Si l'identifiant Android reste identique, le code
  de demande est identique et la même clé peut être saisie à nouveau.
- **Réinitialisation d'usine :** l'identifiant Android peut rester stable ou
  changer selon l'appareil et sa version d'Android. Si le code affiché est
  identique, réutilisez la clé déjà émise. S'il est différent, demandez au
  client son nouveau code et traitez une réémission dans Keygen après avoir
  vérifié la situation. Le système est hors ligne : il ne révoque pas à
  distance l'ancienne clé et ne transfère pas automatiquement une licence.
- **Sauvegarde applicative :** les sauvegardes de factures ne contiennent pas
  la licence. Restaurer les données sur une installation client non activée
  ne contourne donc pas l'écran de licence.

## Portée et limites de la protection

La vérification cryptographique refuse une clé invalide ou une clé générée
pour un autre code de demande/appareil. L'édition client est obfusquée afin
d'augmenter l'effort nécessaire pour analyser l'APK.

Ce mécanisme hors ligne n'est pas un DRM inviolable : il n'y a ni serveur
d'activation, ni révocation à distance, ni détection garantie de la
modification ou du reconditionnement de l'APK. L'effacement des données peut
réinitialiser la démo et effacer la clé enregistrée. Ne présentez donc pas la
protection comme une prévention absolue du partage ou de la copie.

## Protéger et restaurer l'identité Keygen

La phrase de récupération de 12 mots donne accès à la clé privée de signature.
Ne la communiquez jamais au client, ne la mettez pas dans Facturier et ne la
stockez pas dans le dépôt. Conservez-la hors ligne dans un lieu sûr.

Keygen permet également de créer une sauvegarde chiffrée de la graine. Choisissez
une phrase de passe forte et distincte du PIN Keygen; gardez la sauvegarde et
sa phrase de passe séparément. Pour restaurer sur un nouveau téléphone,
restaurez la phrase de 12 mots ou importez la sauvegarde chiffrée, puis
comparez l'empreinte et la clé publique restaurées avec celles du build client
avant toute nouvelle vente. La clé publique peut être distribuée; la graine,
la phrase de récupération, le PIN et la phrase de passe de sauvegarde ne le
peuvent pas.

## Signature Android client

Avec le JDK Android disponible, générez un keystore de publication dans un
emplacement privé, en dehors du dépôt :

```powershell
keytool -genkeypair -v -keystore facturier-client.jks -alias facturier -keyalg RSA -keysize 2048 -validity 10000
```

Créez ensuite `android/key.properties` (non suivi par Git) :

```properties
storeFile=C:/chemin-prive/facturier-client.jks
storePassword=REMPLACER
keyAlias=facturier
keyPassword=REMPLACER
```

Remplacez les valeurs par vos chemins et mots de passe réels. N'insérez jamais
de vraies valeurs dans un commit ou une capture d'écran. Gardez une copie
sécurisée du keystore et de ses mots de passe : une mise à jour Android doit
être signée avec la même clé. La signature Android sert à mettre à jour
l'application; elle est distincte de la clé privée Ed25519 qui émet les
licences.
