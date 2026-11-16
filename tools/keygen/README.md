# Facturier Keygen

Application Android hors ligne pour créer et restaurer l’identité de signature
des licences Facturier.

## Utilisation

1. Au premier démarrage, recopiez les 12 mots de récupération dans un endroit
   sûr, hors de l’appareil, puis confirmez les mots demandés.
2. Créez un PIN. Il protège l’accès à l’application; il ne remplace pas les
   mots de récupération.
3. Pour chaque vente, saisissez le code de demande fourni par Facturier, puis
   le nom du client et le montant payé en FCFA (entier). Le même code retrouve
   la clé déjà générée sans ajouter une seconde vente à l’historique.
4. Conservez les sauvegardes chiffrées et exportez régulièrement l’historique.
   Une sauvegarde de graine nécessite une phrase de passe forte et distincte
   du PIN.
5. Si l’identité doit être restaurée, utilisez les 12 mots ou importez une
   sauvegarde chiffrée. Vérifiez ensuite l’empreinte de la clé publique.

La phrase de récupération donne accès à la clé privée de signature. Ne la
transmettez jamais aux clients et ne la saisissez pas dans Facturier. Seule la
clé publique est destinée à être fournie au build client via
`LICENSE_PUBLIC_KEY`.

## Développement et compilation

Depuis ce dossier :

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

L’APK est produit dans
`build/app/outputs/flutter-apk/app-release.apk`. Le profil de signature Android
de développement est utilisé par défaut dans ce projet : cet APK n’est pas
prêt à être distribué. Configurez une signature de publication avant toute
distribution et gardez sa clé privée en lieu sûr.

Le projet client doit être compilé avec la clé publique affichée dans
l’application :

```powershell
flutter build apk --dart-define=LICENSE_PUBLIC_KEY=<CLE_PUBLIQUE>
```

La valeur ci-dessus est publique; ne fournissez jamais la phrase de
récupération ou la graine à cette commande.
