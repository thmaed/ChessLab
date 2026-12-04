# Notes de version — ChessLab 2.6 (PRÉPARÉE, rien de téléversé)

Notes DÉTAILLÉES pour le dépôt. Les textes à coller sont dans `METADATA.md` (App Store) et `android/app/src/main/play/` (Play). Prête le 04/12/2026 ; le build n'est pas fait (iOS : version 2.6, build ≥ 37 ; Android : versionCode 40).

## Ce qui est nouveau depuis la 2.5

- **Portugais** (Brésil et Portugal) : sixième langue — interface, 137 cours, ECO, aide, notation des pièces (R D T B C), coups à la voix (`pt-BR`, ou `pt-PT` si iOS le propose). Le texte d'app existe en DEUX variantes : brésilien (`pt`, l'original) et européen (`pt-PT`, ajouté le 04/12/2026 : tiré du brésilien par règles + LanguageTool, `tools/i18n/pt_pt_build.py` — NON relu par un natif). Choix de langue : « Português (Brasil) » / « Português (Portugal) » ; le système choisit tout seul selon la région (PT, AO, MZ… → Portugal).
- **Import en ligne** de ses parties Lichess / Chess.com (pseudo seul envoyé ; permission INTERNET sur Android), bibliothèque en dossiers (site › compte › mois), « Mes erreurs », camp du joueur dans les parties importées, partage d'une partie (PGN) vers l'app.
- **Écrans refaits** : accueil (carte « Aujourd'hui », tuiles animées), Laboratoire, Deux joueurs, Réglages, lignes Ouvertures / Finales, séance du jour, états vides, variantes, Progression.
- **Coup de maître** : reprise d'une partie interrompue, abandon des parties en cours, filtres de « Vos parties », table Stockfish à six coups.

## Fiches préparées (7 langues)

- **Play** (`android/app/src/main/play/`) : `listings/{fr-FR,en-US,es-ES,de-DE,it-IT,pt-BR,pt-PT}` (titre, description courte, description longue ≤ 4000 car. — le bloc « Nouveau dans la 2.6 », un paragraphe « Importer ses parties », la vie privée CORRIGÉE : l'app a la permission INTERNET pour l'import seul) et `release-notes/<langue>/` (les cinq pistes). Graphismes pt-BR / pt-PT (mêmes images) : téléphone (Galaxy), tablettes 7 et 10 pouces (émulateurs), visuel d'en-tête, icône ; les cinq autres langues ont aussi des captures refaites.
- **App Store** (`METADATA.md`) : « Nouveautés » 2.6 en 7 langues, descriptions mises à jour (import en ligne, six langues, vie privée), textes promotionnels (« sans réseau » remplacé par « sans pistage » : faux depuis l'import), sections « Português (Brasil) » et « Português (Portugal) », notes de relecture Apple (le réseau). `tools/asc/asc.py` lit `pt-BR` et `pt-PT` (non lancé). Captures : `screenshots/{iphone-6.7,ipad-13,iphone-duo}/pt` (le dossier `pt` sert aux DEUX localisations : `visuals_lang` = deux premières lettres), en-têtes et résultats de recherche `entete/*-pt-*.png` ; accueil, ouvertures et finales REFAITS dans les cinq autres langues.

## À savoir avant de publier

- AUCUN texte portugais n'a été relu par un locuteur natif (ni app, ni fiches).
- « ChessLab » est pris en en-US, de, it : la disponibilité du nom en pt-BR / pt-PT est INCONNUE ; repli prévu `ChessLab Xadrez`.
- Confidentialité : réponses préparées dans `CONFIDENTIALITE-2.6.md` (Apple : garder « Données non collectées » ou déclarer l'ID utilisateur, au choix de Thierry ; Play : « Collecte : non », transfert à déclarer au besoin). Rien n'est saisi dans les consoles. `docs/privacy-policy.html` (fr + en) est mise à jour dans le dépôt : **ne pousser `docs/` qu'avec la 2.6**.
- Relecture native : `relecture-pt/` (app 2 173 textes, cours d'ouvertures 2 656 textes, fiches des stores, consignes) — à donner à un locuteur pt-BR et un pt-PT.
- Site : `docs/pt/` généré par `tools/site/build.py` (le générateur lisait `METADATA.md` par numéros de ligne et était déjà en retard sur les fiches : réparé ; « Coup de maître » remplace « Vos puzzles » dans la galerie ; six langues partout). Même consigne : ne pas pousser avant la 2.6.
- Aperçu vidéo Duo (écran extérieur) en portugais : `videos/duo-outer-tour-pt.mov` (886×1920, 28 s, même parcours que les autres langues ; `tools/video-duo.sh` connaît `pt` et attend plus longtemps chaque écran). `asc.py duo-previews` le lit pour pt-BR et pt-PT (non lancé).
- Captures Play des cinq langues existantes REFAITES le 04/12 (téléphone Galaxy A16, tablettes 7 et 10 pouces) : nouvel accueil, « Coup de maître ». `tools/captures-play.py` rendu patient (émulateurs lents : attente de l'accueil, nouvel essai de la saisie du PGN, boîte « ne répond pas », arrêt de l'émulateur attendu avant le suivant).
- Pas fait : écran INTÉRIEUR du Duo (reste noir au simulateur : seul l'extérieur se capture, déjà noté à la 1.9) ; vidéos d'aperçu iPhone / iPad (en anglais seulement, non refaites) ; banc de voix iOS (iPhone) ; test de la disponibilité du nom en pt-BR / pt-PT (modifierait la fiche App Store Connect, à décider par Thierry).
- Cours : 137 fichiers modifiés (clé `pt` ajoutée) — le même JSON est lu par iOS et Android.
