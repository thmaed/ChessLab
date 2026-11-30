# Notes de version — ChessLab 2.5

Notes DÉTAILLÉES pour le dépôt. Les textes à coller dans App Store Connect sont dans la section « Nouveautés de cette version » de `METADATA.md` (un par langue : fr-FR, en-GB, es-ES, de-DE, it).

> Version `2.5`, build `34` (la 2.4, build 32, est en vente). Build 33 en TestFlight interne le 29/11/2026, remplacé par le 34 le 30/11 ; fiche préparée le 30/11/2026, version NON soumise. Côté Android, la refonte de l'explorateur, la mémoire des parties jouées et les nouveautés 2.5 restent à porter (`android/PARITE.md`).

## Ce qui est nouveau

- **Coup de maître** (nouveau module, tuile de l'accueil, barre latérale iPad, action « Deviner les coups » de la bibliothèque d'Analyser) : on rejoue une partie de maître en cachant la suite et on devine chaque coup. Stockfish juge l'écart au coup du maître avec les seuils de la classification des coups (barème 3/3/2/1/0/0, seuils de 2, 5 et 10 % de chances de gain), flèches maître / vous / moteur, qualité du coup du maître (!!, !), bilan (justes, faux, % des points, sortie de théorie) et façon dont la partie s'est terminée (mat, abandon de qui, au temps, nulle consentie, pat, triple répétition, matériel insuffisant, 50 coups). « Analyser la partie » à la fin.
  - **Recueil** : 1 142 parties, de 1610 à aujourd'hui — archives thechessdog (Unlicense) et retransmissions Lichess (CC BY-SA 4.0) ; 97 parties célèbres, portraits dessinés des maîtres (Wikimédia Commons, crédités un par un).
  - **Écran de sélection refait** : onglets Célèbres / Maîtres / Toutes / Les vôtres, partie à la une (célèbres non jouées d'abord, puis les plus belles par qualité mesurée), bouton « Une autre », recherche et filtres (époque, ouverture, résultat, miniatures), pastille « Masquer les jouées » (allumée par défaut).
  - **Précalcul Stockfish** livré avec l'app (`master_engine.tsv`, profondeur 20, trois meilleurs coups + celui du maître) : le verdict tombe sans attendre le moteur. Le build 33 n'en avait que 8 830 positions sur 80 976, le 34 en a 46 030 (57 %) ; ailleurs, le calcul se fait sur l'appareil comme avant.
  - Statistiques dans Progression, scores synchronisés par iCloud (type `CD_GuessAttemptRecord`, déployé en production le 29/11).
  - Icône propre (cavalier aux lauriers, symbole SF personnalisé).
- **Ouvertures : mode « deviner »** dans le lecteur (retour de Ron) : l'œil masque flèches, coups du répertoire, maîtres et moteur ; on joue le coup attendu.
- **Voix** : coups mieux compris dans les cinq langues, la prise d'un pion annonce sa colonne, écran allumé pendant une partie à la voix.
- **Aide** : quatre familles, rubriques repliées, textes raccourcis ; bloc « Nouveautés 2.5 ».
- **Parcours des nouveautés** 2.5 (cinq étapes, la première sur la tuile Coup de maître).
- **Build 34** : l'icône de Coup de maître manquait dans la barre latérale de l'iPad (`No image named 'masterstroke'` : la barre latérale ne trouve pas un symbole de l'app passé par son nom) ; elle reçoit désormais l'image toute faite.
- **Correctif ChessKit** : un roque donnant échec (« O-O-O+ ») était refusé et tronquait une partie importée.

## À savoir avant de publier

- Les textes es/de/it (fiche, aide) n'ont PAS été relus par un locuteur natif.
- Aucune nouvelle autorisation, aucun nouvel appel réseau.
- Table Stockfish partielle dans le build 34 (57 %) : à remplacer par un build ≥ 35 portant la table complète avant la soumission, de préférence.
- Captures de la fiche : « 05-coup-de-maitre » (partie immortelle, coup 15, `-openRoute guessImmortal`) remplace « 05-puzzles-ecran », iPhone et iPad, cinq langues. Le Duo garde les siennes (pas de Coup de maître).

---

## English

Version 2.5 (build 34). New: Masterstroke (guess the moves of 1,142 master games, judged by Stockfish, with a redesigned selection screen and a memory of played games), a “guess” mode in the openings reader, better voice recognition, a reorganised Help. Details above (French). The es/de/it texts still await native-speaker review.
