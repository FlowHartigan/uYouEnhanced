# Compiler HartzTube dans uYouEnhanced

La branche `hartztube` rassemble le code uYouEnhanced utilisé par HartzTube, le logo
et le workflow GitHub Actions. Un push sur cette branche lance le workflow
**Build and verify HartzTube**. Le dépôt YTLite n'est pas nécessaire au workflow.

## Préparer l'IPA source une seule fois

Dans les Releases de ce dépôt, créer un **brouillon** exactement nommé
`Build input - YouTube 21.44.4`, avec un unique fichier
`YouTube_21.44.4_ios_decrypted.ipa` provenant de votre copie autorisée.
Le workflow exige la version **21.44.4** et le SHA-256
`f2cdf5b0d9dd44c4b6c76f757b59fbafe8949400055dd44aa8dcced94dcd0a94`
pour produire un paquet comparable à la version testée sur iPhone.
Ne pas mettre de binaire source dans Git, ne pas publier le brouillon et ne pas
ajouter d'identifiant ou de jeton personnel à la configuration.

## Vérifier et récupérer la compilation

1. Dans **Actions**, ouvrir **Build and verify HartzTube**.
2. Les tests simulent six démarrages à froid sur une seule installation d'une app
   de test UIKit. Un témoin vérifie que l'ancien logo disparaissait au 2e
   lancement. Les tests ne lancent pas l'IPA appareil dans le simulateur.
3. Après les tests, le workflow assemble l'IPA de la même révision, vérifie
   le nom `HartzTube`, le module de logo lié au binaire et l'identifiant
   `com.dumstube.uyou.test`. Il dépose `HartzTube.ipa` et son SHA-256
   dans une release **en brouillon** de ce dépôt.
4. Mettre à jour HartzTube dans SideStore sans désinstaller l'app existante.
   La première compilation sans cache FFmpeg peut prendre davantage de temps.

Si la source manquait au premier lancement, l'ajouter au brouillon, puis
relancer les tâches échouées dans GitHub Actions.
