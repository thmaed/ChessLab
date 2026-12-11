# Notes de version — ChessLab 2.8 (PRÉPARÉE le 10/12/2026, rien de téléversé)

Notes DÉTAILLÉES pour le dépôt. Les textes à coller sont dans `METADATA.md` (App Store) et `android/app/src/main/play/release-notes/` (Play). iOS : version 2.8, build 47 ; Android : versionName 2.8, versionCode 47.

## Ce qui est nouveau depuis la 2.7

- **Médailles : le palmarès** (demande d'Olivier, 10/12/2026). Une médaille gagnée reste acquise : tout se relit dans les jours d'entraînement (`MedalHistory`), rien n'est enregistré à part. Médaille dessinée à trois états (obtenue, prochaine avec anneau, à venir), écran « Médailles » (prochaine médaille, cinq paliers datés, record, total des jours), carte « Régularité » en tête de Progression, ligne de médaille de la séance du jour devenue un lien, confettis une seule fois le jour du palier. Les jours d'entraînement sont gardés 4 000 jours (400 avant).
- **Séance du jour : « Puzzles à retenter » se vide enfin** (retour d'Olivier). Un puzzle raté puis réussi à sa reprise restait compté raté ; l'objectif du jour ne pouvait pas se finir.
- **Android** : les jours d'entraînement voyagent dans le fichier `.clab` (réunion à l'import).
- **Parcours des nouveautés** : qui a déjà vu celui de la 2.7 ne reçoit que deux étapes (les médailles, l'Aide) ; les autres, le parcours entier 2.6 → 2.8 (sept étapes). Rejeu depuis l'Aide : le parcours entier.

## Ce qui n'y est PAS

- La synchro iCloud des jours d'entraînement (iOS) : ils restent dans `UserDefaults`, comme la série depuis toujours. Les médailles ne suivent donc pas d'un iPhone à un iPad.
- iOS 17 : l'essai en 17.4 (build 46, TestFlight interne, branche `ios17-support`) attend un essai réel sur un appareil sous iOS 17 ; non fusionné.

## Avant de soumettre

- Arabe : les 12 textes des médailles, l'étape du parcours et le bloc « Nouveautés » sont à faire relire par la locutrice.
- À voir sur le Galaxy : l'écran « Médailles » et la carte « Régularité » (vus sur l'émulateur seulement).
- Aucun nouveau type CloudKit : rien à déployer dans le schéma.
