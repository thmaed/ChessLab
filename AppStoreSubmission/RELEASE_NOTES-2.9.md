# Notes de version — ChessLab 2.9 (PRÉPARÉE le 22/12/2026, rien de construit ni de téléversé)

Notes DÉTAILLÉES pour le dépôt. Les textes à coller sont dans `METADATA.md` (App Store) et `android/app/src/main/play/release-notes/` (Play). iOS : version 2.9, build 48 ; Android : versionName 2.9, versionCode 49.

## Ce qui est nouveau depuis la 2.8

- **« Tous mes puzzles »** (seconde demande de Mohammed, 18/12/2026). Dans « Mes erreurs », une rangée ouvre la liste des puzzles tirés de ses parties : tri (les plus récents, par thème, les plus ratés), étoile pour marquer, suppression un à un ou par sélection, avec confirmation. Toucher une ligne rejoue ce puzzle seul, en répétition libre (ni l'échéance ni les compteurs ne bougent) ; le bouton de suite dit alors « Réessayer ». iOS + Android.
- **Puzzles marqués** : « Répéter les marqués » sous « Répéter », et l'option « Marqués seulement » du programme Woodpecker quand la source est « Mes parties ». iOS + Android.
- **Synchro** : iOS, par iCloud (type `CD_SyncedOwnPuzzle` : puzzle, étoile, suppression, et la progression qui part avec un puzzle supprimé) ; Android, par le fichier `.clab` (puzzles, étoiles datées, traces de suppression — base Room v19).
- **Woodpecker, tirage** (iOS seul) : sur un petit ensemble, la création d'un programme pouvait tirer deux fois le même puzzle et en garder moins que prévu.
- **Aide** : paragraphe « Vos erreurs » dans la fiche « Puzzles », et bloc « Nouveautés » réduit à la seule 2.9 (demande de Thierry, 22/12 : retour à la règle du 29/11). iOS + Android.
- **Parcours des nouveautés** (identifiant « 2.9 ») : qui a vu celui de la 2.8 reçoit deux étapes (« Tous vos puzzles » sur la tuile Puzzles, puis l'Aide) ; qui s'est arrêté à celui de la 2.7, trois (la médaille en plus) ; les autres et le rejeu depuis l'Aide, le parcours entier 2.6 → 2.9 (huit étapes).

## État au 22/12/2026

- Fiche App Store 2.9 créée (`PREPARE_FOR_SUBMISSION`, sortie manuelle) : nouveautés dans les 13 localisations, notes pour la révision ; captures et aperçus repris de la 2.8 par App Store Connect. Aucun build rattaché.
- `CD_SyncedOwnPuzzle` déployé en production CloudKit (schémas de développement et de production identiques, vérifié par `cktool` le 22/12).
- Synchro iCloud essayée entre deux vrais iPhone (iPhone 11 et iPhone XS) le 21/12, réinstallation comprise.

## Choix à confirmer

- Le parcours des nouveautés rejoué depuis l'Aide garde huit étapes (2.6 → 2.9), alors que le bloc « Nouveautés » ne parle plus que de la 2.9.
- L'Aide Android ne mentionne pas le correctif du tirage Woodpecker (le défaut n'existait que sur iOS) et remplace la puce « iCloud » par « Transfert entre appareils ».

## Avant de soumettre

- Construire et téléverser le build 48 (`tools/asc/release.sh`, après avoir poussé `main`), puis le rattacher.
- Textes es/de/it/pt/ar de cette version (liste, Aide, parcours, fiche) : écrits par Claude, relus contre le vocabulaire en place, PAS par un locuteur natif. En arabe, « الإخفاقات » (échecs d'un puzzle) face à « الفائتة » ailleurs reste à trancher.
- Les écrans des trois ajouts du 22/12 (rejouer au toucher, Aide, parcours) n'ont été vus que par les tests.
- Aucun nouveau réseau, aucune nouvelle permission.
