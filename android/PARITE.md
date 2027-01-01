# Parité avec l'app iOS

Relevé du 12/09/2026, fonction par fonction, en lisant les deux codes. La
synchronisation iCloud est HORS PÉRIMÈTRE (décision du 12/09 : le transfert
Android passe par un fichier).

Ce document est une liste de travail : chaque ligne cochée l'a été après
vérification sur appareil, pas après compilation.

> **22/11/2026 — archivage.** Les sections sans point ouvert (67 sur 97, de septembre à début novembre 2026) sont
> passées dans [`PARITE-ARCHIVE.md`](PARITE-ARCHIVE.md), intactes. Ce fichier ne garde que ce qui contient encore un
> `- [ ]` ou un écart ouvert. Les écarts ASSUMÉS qui n'y figurent plus sont dans l'archive ; `CLAUDE.md` et le code
> (commentaires à l'endroit exact) en tiennent la liste de référence.

> **23/12/2026 — second passage.** Cases périmées cochées (travail livré, fonction retirée), écarts ASSUMÉS sortis des
> cases (ce ne sont pas des tâches), dix-sept sections closes passées dans l'archive. Rien n'a été supprimé.
> Le 24/12, une décision tranchée : le bouton « Passer » des puzzles est retiré d'Android (il en reste quatre).
> Le 26/12, Galaxy rebranché (Android 16) : batteries complètes, premières captures ; une tâche s'ajoute en fin de
> fichier (captures de fiche Play à refaire). Les échecs au hasard des batteries sont RÉGLÉS le soir même : règle de
> test Compose v2, et un vrai défaut de l'app corrigé (un chargement ANNULÉ de la séance du jour affichait un plan
> de zéros) — deux batteries de suite à 270/270. Puis une passe de captures : huit cases cochées, trois défauts
> d'affichage trouvés et corrigés (section en fin de fichier), et une troisième batterie verte, 273/273.

## État au 23/12/2026 — ce qui reste VRAIMENT ouvert

Les cases `[ ]` de ce fichier se rangent en quatre familles. Seule la première est du code.

**1. Écarts de code (4)**
- Tablettes Android : pas de barre latérale ni de mise en page large (section « ⬜ Écart OUVERT — les tablettes »).
- Puzzles et Contre la montre : le coup faux rejoué en rouge sur le plateau (iOS) n'est pas animé sur Android.
- Droit de roque périmé : la cause racine, dans la bibliothèque de règles, n'est pas corrigée (un garde-fou la masque
  pour le moteur) — des deux côtés.
- Outillage : `tools/i18n/android_strings.py write es,de,it` ne sait plus régénérer 25 chaînes — ne pas le relancer.

**2. Décisions à prendre (5)**
- Dire la sortie de répertoire dans l'analyse du coup (« Coup 6 : vous avez quitté votre répertoire… »).
- Proposer « Réanalyser mes parties » pour celles analysées avant le profil de faiblesses.
- Grands titres (C2, iOS seulement) : ils changeraient l'ossature de tous les écrans Android.
- À CONFIRMER dans les consoles : formulaire « Sécurité des données » de Play (import en ligne, voix) et « App
  Privacy » d'App Store Connect.
- Trois défauts relevés par la revue d'écrans du 31/12/2026 et pas corrigés (pluriels « (s) », bas d'écran vide en
  partie et en finale libre, noms anglais de l'index des ouvertures) : la liste est en fin de fichier. Les trois
  autres (« Indice » de l'entraînement, titres rognés, tuile du Laboratoire) sont faits le 01/01/2027.

**3. Vérifications à l'œil ou à l'oreille, sur appareil (83 cases)** — du travail livré et testé, jamais regardé sur le
Galaxy ou sur un vrai iPhone : aspect des écrans, langues longues (allemand), arabe de droite à gauche, voix, iPhone
Duo ouvert. Une passe sur le Galaxy branché en coche la plus grande part.

**4. Relectures par un locuteur natif (11 cases)** — espagnol, allemand, italien, portugais (Brésil et Portugal),
arabe. Dépendent de relecteurs. Une question précise attend en arabe : « الإخفاقات » ou « الفائتة ».

### Le portugais du Portugal (`pt-PT`) — 04/12/2026 — FAIT des deux côtés, NON relu par un natif
Variante européenne du texte de l'app, tirée du portugais brésilien PAR RÈGLES (`tools/i18n/ptbr_to_ptpt.py`, passe LanguageTool
locale `pt_pt_lt.py`, correctifs à la main `tools/i18n/work/pt-PT-overrides.json`, le tout lancé par `pt_pt_build.py`).
iOS : `pt-PT` dans les trois catalogues (complet), `AppLanguage.portuguesePortugal` (réglage « Português (Portugal) »), le système choisit
`pt-PT` pour PT, AO, MZ, CV, GW, ST, TL, MO, GQ ; `LocalizedText.ptPT`. Android : `values-pt-rPT` (seulement ce qui diffère),
`AppLanguage.portuguesePortugal`, `locales_config` (`pt-BR` + `pt-PT`), `CourseRepository` (clé `pt-PT`, repli `pt`). Les cours portent
`"pt-PT"` là où le texte diffère (506 sur 2 656). Mêmes mots des deux côtés : un texte converti une fois, lu par les deux apps.
- [ ] Voir l'app en portugais du Portugal sur le Galaxy (réglage de langue par application, Android 13+) et sur iPhone.
      *26/12/2026, Galaxy : accueil et Puzzles en pt-PT, rien de coupé, et les textes propres au Portugal sont là (« Definições », « A rever », « As minhas partidas », « Ficheiros PGN »). Reste l'iPhone.*
- [ ] Relecture par un locuteur du Portugal (colonne « portugais (Portugal) » de `AppStoreSubmission/relecture-pt/`) : accords, place
      des pronoms, « lance » / « jogada », tutoiement / « si ». Chaque correction va dans `pt-PT-overrides.json`, puis `pt_pt_build.py`.
- Restes assumés : « lance » garde son genre brésilien (le Portugal dit aussi « jogada ») ; « puzzle » et « app » restent ; « você »
  disparaît (3e personne seule), « Você » seul devient « Tu ».

### Le portugais (Brésil) — 04/12/2026 — FAIT des deux côtés, À VÉRIFIER sur appareil et par un natif
Code, textes (1 754 chaînes Android, `values-pt`), cours (même fichier que iOS), ECO (`name_pt`), lecteur de voix
(`VoiceMoveParser.portuguese`, mêmes mots que Swift), fiche Play `pt-BR`. Voir `PROGRESS.md` (04/12/2026).
- [x] Banc de voix synthétiques sur le Galaxy A16 (paquet `pt-BR` installé par la fenêtre du système) : formes apprises
      « pelo D4 », « rock pequeno », « cavalo senteres », « Torre comia oito »… ajoutées aux DEUX lecteurs (mêmes mots).
- [ ] Banc de voix sur un iPhone (`tools/voix-synthese/mesurer-ios.sh <dossier> <UDID>`) : iPhone3 hors réseau, iPhone 11
      refuse de lancer l'app tant que le profil développeur n'est pas approuvé (Réglages › Général › VPN et gestion de
      l'appareil). Les mots appris viennent d'Android seul ; ceux d'iOS pourront en demander d'autres.
- [ ] Relecture par un locuteur natif (interface, cours, aide, fiches) : AUCUNE n'a été faite.
- [ ] Voir l'app en portugais sur le Galaxy (longueurs des libellés, notation R D T B C, réglage de langue) et sur iPhone.
      *26/12/2026, Galaxy : accueil et Puzzles en pt-BR, rien de coupé (« Visualização », « Laboratório » tiennent). La notation n'a été vue que par l'exemple des Réglages (« Cf3, Dxd5 »), pas dans une partie. Reste l'iPhone.*
- [x] Captures de fiche en portugais (04/12 : Play téléphone + tablettes 7 et 10 pouces ; App Store iPhone, iPad, Duo extérieur ; aperçu Duo extérieur). Écran INTÉRIEUR du Duo : non capturable au simulateur.
- [x] Site web (`docs/pt`, généré) et `asc.py` (locales `pt-BR` et `pt-PT`, non lancé). `docs/` à ne pousser qu'avec la 2.6.
- [x] Fiches Play des cinq autres langues : la vie privée dit maintenant la vérité sur l'import en ligne (04/12) ; la politique
      de confidentialité du site aussi (à publier avec la 2.6).

### Accueil : la carte « Aujourd'hui » et des tuiles qui donnent des nouvelles — 01/12/2026 — CODÉ des deux côtés
Porté depuis `HomeView.swift`, `HomeLiveInfo.swift`, `DailySessionView.swift` (`HomeScreen.kt`, `HomeLiveInfo.kt`,
`DailySessionScreen.kt`) :
- [x] « Aujourd'hui » : la reprise (bandeau d'accent, texte sombre — Android l'avait en bande teintée, écart soldé),
  la séance du jour et les nouveaux puzzles dans UNE carte sous un en-tête de section ; repères inchangés
  (`reprendre`, `seance-du-jour`, `nouveaux-puzzles` / `resumeGame`, `dailySessionCard`, `newPuzzlesPill`).
- [x] Séance du jour : les étapes restantes en pastilles (icône de l'étape, nombre ; pas de nombre pour la finale),
  la phrase gardée pour TalkBack / VoiceOver, bouton « Commencer » (rien fait aujourd'hui) ou « Continuer ».
- [x] Tuiles : « Victoire / Nulle / Défaite contre <personnage> » (Stockfish pour le moteur bridé), « Cote 1480 ·
  6 à retenter » (« Cote ~1480 » sous dix puzzles), « N position(s) à réviser » (toutes les dues, sans le plafond de
  la séance) ; texte clair, PAS dans la teinte du mode. Sans rien à dire : l'accroche fixe.
- [x] Coup de maître : pastille « NOUVEAU » (jamais ouvert ni joué ; vue posée à la première ouverture de l'écran
  de choix), sinon le nombre de parties en cours.
- [x] Flèche ↗ des grandes tuiles retirée ; filigrane atténué (0,14 → 0,08).
- [x] « Plus » réordonné, une rangée par usage : Coup de maître, Finales, Visualisation / 2 joueurs, Variantes,
  Laboratoire. Fenêtre large et basse : les six sur une rangée (Android en mettait cinq, Laboratoire restait seul).
- [x] Teintes des tuiles redistribuées : Ouvertures bleu, Analyser jaune, Finales rose (celui de l'étape « Une
  finale »), Variantes vert, Laboratoire violet ; Coup de maître garde l'or de son module. Pastille « ouvertures » de la
  séance en bleu. Barre latérale iPad aux mêmes teintes. Émulateur vu le 01/12.
- [x] Séance du jour : bouton et série sur la ligne du titre, pastilles dessous sur toute la largeur (sur l'iPhone 11,
  à côté du bouton, cinq pastilles tenaient sur trois lignes).
- [x] Boutons ronds de l'accueil (Aide, Progression, Réglages) NEUTRES : glyphe clair, fond sombre, même liseré
  (`CircleIconButton(tint = null)` côté Android) — leurs trois couleurs faisaient concurrence aux tuiles.
- [x] En-tête allégé : logo 46 (56), nom 28 (32) ; sous le nom, la série (flamme, ou la médaille gagnée dans sa
  couleur) et la cote de puzzles ; le slogan tant qu'il n'y a ni l'une ni l'autre. La série quitte la carte de la
  séance (elle y faisait doublon).
- [x] Finales : COURONNE sur Android (`CrownIcon.kt`, pendant de `crown.fill`) — tuile, pastille de la séance, visite
  guidée, liste des cours de finales ; Android montrait un trophée. Écart soldé.
- [x] Visite guidée et Aide aux teintes des tuiles (Ouvertures bleu, Finales rose, Analyser jaune, Variantes vert,
  Laboratoire violet), des deux côtés.
- [x] **Accueil animé et compact (01/12/2026, après maquette validée)** : en-tête sur UNE rangée (logo 38, nom 23, série
  · cote, capsule des trois boutons à droite ; plus de barre de navigation à l'accueil sur iOS, ce qui règle aussi
  les barres verticales de l'écran extérieur du Duo) ; plus d'étiquette « Aujourd'hui » ; reprise en bandeau d'une
  ligne ; séance du jour sur deux niveaux — TROIS ANNEAUX (Ouvertures bleu, Puzzles violet, Finale rose) et pastilles
  « Ouvertures 3/5 · Puzzles 2/5 · Finale 0/1 ». Le total du jour se garde (`DailyRingsBuilder`, base du jour dans
  les préférences : `dailySession.baseline.v1` iOS, `daily_baseline` Android) ; un cycle Woodpecker compte pour un
  puzzle. La ligne « nouveaux puzzles » est supprimée : « 2 nouveaux · 6 à retenter » sur la tuile Puzzles, dont l'ouverture
  acquitte les nouveaux.
- [x] **Petits films** des quatre grandes tuiles (`ModeFilm.swift` / `ModeFilm.kt`, même grille 112 × 94, même chronologie
  de 3,6 s) : un pion avance, un cavalier saute, un arbre de coups pousse, la courbe d'évaluation se dessine (!! et ??).
  Pièces du jeu « chessnut » de l'app. Animations réduites : une image fixe.
- [x] **Tailles selon la place** (`HomeTileMetrics` iOS / Android, mêmes règles) : tuile 148 / 172 / 186 / 196, ou 118-124
  sur une zone courte (≤ 700 pt : écran extérieur du Duo, iPhone SE) ; « Plus » sur UNE rangée de six dès 560 pt ; l'ancien
  cas « large et bas » à quatre colonnes disparaît (deux colonnes, film plus large). `WideLowDashboardUITests` suit.
- [x] **Coup de maître prend la quatrième grande tuile, à la place d'Analyser** (01/12/2026) : c'est la nouveauté de la 2.5, et
  l'analyse s'ouvre déjà depuis la fin de partie et « Parties récentes ». Analyser passe en TÊTE de « Plus » (repère
  `mode_analysis` iOS, `mode-analysis` Android). Film de Coup de maître (`ModeFilmKind.masterstroke` / `Masterstroke`) : un
  « ? » sur la case visée, la flèche du maître se dessine, le fou glisse, « !! » — un fou, pour ne pas refaire le cavalier de
  Puzzles. Accroche « Devinez le coup » ×5 ; sous-titre vivant : « N parties en cours », ou « Nouveau · Devinez le coup » tant que
  le mode n'a jamais été ouvert. La pastille « Nouveau » / compteur disparaît (le sous-titre la remplace) ; le film d'Analyser
  disparaît avec la tuile. `WideLowDashboardUITests` suit.
- [x] Tests : iOS `HomeLiveInfoTests` (5), `DailyRingsTests` (8), `HomeTileMetricsTests` (6) ; Android `HomeLiveInfoTest` (4),
  `DailyRingsTest` (7), `HomeTileMetricsTest` (6) ; JVM 796/796, instrumentés de l'accueil 13/13 (émulateur 01/12).
- [ ] Android : pas de barre latérale ni de mise en page « régulière » (écart ancien, voir plus haut) : l'accueil reste
  une colonne bornée à la largeur de lecture, mais les tailles de tuiles suivent la place comme sur iOS.
- [ ] À voir à l'œil sur le Galaxy A16 et sur un vrai iPhone Duo / iPad : les films (fluidité), la carte à deux niveaux,
  l'écran extérieur du Duo (tout doit tenir sans défiler).
- [x] Tests : iOS `HomeLiveInfoTests` (4) ; Android `HomeLiveInfoTest` (JVM, 4). Émulateur vu le 01/12.
- [ ] À voir à l'œil sur le Galaxy (carte avec une partie à reprendre, pastilles de la séance, nouvelles des tuiles).
      *26/12/2026, Galaxy : la pastille « Finale 0/1 » de la séance et la nouvelle « Nouveau · Devinez le coup » sont à l'écran. La carte « partie à reprendre » n'a PAS été vue (une partie quittée sans coup joué n'en laisse pas).*
- [x] `AppTest#anInterruptedGameCanBeResumed` échoue sur une INSTALLATION NEUVE (« Partie reprise » jamais vu), et
  échouait déjà AVANT ce changement (code mis de côté, même échec, ligne 570 — vérifié le 01/12) ; passe sur une app
  déjà installée. La reprise marche à la main (émulateur, 01/12). À comprendre.
  23/12/2026 : PASSE sur installation neuve, deux batteries complètes de suite sur l'émulateur (Android 15) ; la cause
  de l'échec du 01/12 n'a jamais été établie. PASSE sur le Galaxy (Android 16) dans les deux batteries complètes du 26/12/2026.

### « Devinez le coup » : la refonte de l'écran — iOS 28/11/2026, Android PORTÉ le 29/11/2026 — À VOIR SUR LE GALAXY
Déjà communs : le recueil (1 142 parties, même fichier), les époques « 1946–1999 » / « Depuis 2000 », le crédit
Licences des parties d'élite (Lichess, CC BY-SA 4.0) et des portraits, l'aide. Porté depuis
`GuessTheMoveExplorerView.swift` et `GuessTheMoveView.swift` (`GuessTheMoveExplorerScreen.kt`, `GuessTheMoveScreen.kt`) :
- [x] explorateur : en-tête « N parties de maîtres », carte « à la une » (la MÊME partie que l'iPhone le même jour :
  jours comptés depuis l'an 1, décalage 719 163), carrousel des célèbres à vignette (surnommées d'abord, « Tout
  voir »), médaillons des maîtres par époque (année médiane, ordre alphabétique), filtres tous en or ;
- [x] portraits dessinés : `ChessLab/Resources/master_portraits/*.jpg` recopiés dans les assets au build
  (`copyAssets`), initiales en repli ; un test JVM vérifie qu'aucun maître n'est sans portrait ;
- [x] parties importées en carrousel (15) + page « toutes » ; vignettes calculées à l'affichage
  (`GuessTheMove.thumbnailFen`, même règle que `build_collection.py`, vérifiée sur 200 parties) ;
- [x] retour (`BackHandler`, flèche ET bouton du téléphone) depuis un maître, une recherche, des filtres ou la page
  des parties importées → accueil du module ;
- [x] fiche de réglages : vignette et surnom de la partie, bouton or ;
- [x] écran de jeu : plaques des joueurs (nom + prénom, « À vous » ×5), ligne progression + barre + score, carte
  d'action (bordure teintée par le verdict), fil des coups CLIQUABLE entre ‹ › (`deviner-coup-N`), plateau le plus
  grand possible, disposition large couchée / tablette ; bilan avec anneau de score.
- Écart de détail CONNU : dans la liste des résultats, une partie célèbre SANS surnom porte « ★ Partie célèbre » sur
  Android, ses joueurs (redite du titre) sur iOS. Android garde le libellé, plus parlant.
- [ ] Vérifié sur l'émulateur (explorateur, médaillons, jeu, consultation, bilan) ; À VOIR sur le Galaxy A16.
- [x] Galaxy A16, 29/11/2026 : l'ouverture du module figeait l'écran ~12 s (« ne répond pas ») — le recueil se lisait
  sur le fil de l'interface et `movetext` recompilait ses expressions à chaque coup. Lecture désormais hors de
  l'interface (indicateur d'attente) et 1,06 s au lieu de 2,25 s (mesuré par `GuessLibraryLoadTest` sur le Galaxy).
  iOS (même jour, « les portraits prennent du temps à la première ouverture ») : même découpage écrit à la main
  dans `PGNLoader.movetext`, recueil lu en tâche de fond dès l'accueil, portraits décodés en tâche de fond.
- [x] 29/11/2026, des DEUX côtés : plus de « Continuer » — le verdict et ses flèches restent 1,4 s, puis la partie
  avance seule ; le verdict reste affiché au-dessus de la question suivante (`verdictBeatNanoseconds` /
  `VERDICT_BEAT_MS`). Une autre liste de l'explorateur (maître, « Tout voir », recherche) s'ouvre EN HAUT ; « Fermer »
  au lieu de « Tout effacer » pour une liste ouverte d'un geste (`isOpenedList`).
- [x] 29/11/2026, écran de jeu iOS resserré sur les écrans bas (iPhone Duo fermé, SE, 17 Pro : plaques 30 pt, panneau
  ~150 pt, « Montrer le coup » réduit à l'œil) ; Android : œil sous 360 dp, plaques 32 dp.
- Écart de FORME assumé (29/11/2026, retour sur le Galaxy A16 : 384 dp de large contre ~400 pt sur iPhone) :
  l'explorateur Android est plus serré (vignettes 124 au lieu de 152, médaillons 56 au lieu de 66, partie à la une
  104 au lieu de 132, sections à 18 dp au lieu de 26). Même contenu, même ordre.
- [x] 29/11/2026, des DEUX côtés : barème 3/3/2/1/0/0 (maître, meilleur, aussi bon, presque, imprécis, faux), mesuré
  par un banc Maia-3 + Stockfish (l'ancien 3/3/3/2/1/0 donnait 31 % au hasard) ; l'aide dit le barème ×5 langues.
  Statistiques générales : ligne en tête de l'explorateur (parties, coups devinés, % des points, record) et carte
  « Devinez le coup » dans Progression (tendance sur 10 parties, justes, coups du maître, record ≥ 10 coups) —
  `GuessStats` des deux côtés, testé sur les mêmes données. Chaque essai garde ses coups justes et du maître
  (iOS : champs de `GuessAttemptRecord`, CloudKit à déployer ; Android : base v16, `.clab`). La recherche classe les
  joueurs d'abord, puis tournoi/lieu/année, puis ouverture (« rubinstein » ouvrait sur Harrwitz–Morphy, une
  « Dutch defence, Rubinstein variation »). [ ] À voir sur le Galaxy.
- [x] 29/11/2026, des DEUX côtés : le mode s'appelle « Coup de maître » (Masterstroke, Jugada maestra, Meisterzug,
  Mossa da maestro) — tuile, barre latérale, titres, aide, Progression, crédits Licences, compte du transfert `.clab`.
  Plus de titre court (« Devinez ») : la tuile basse rapetisse le nom jusqu'à 70 % (iOS `minimumScaleFactor`,
  Android `TextAutoSize`). Le mode « deviner » du lecteur d'ouvertures garde son nom. Identifiants inchangés
  (`guessTheMove`, `deviner-…`). Icône partout où le mode apparaît (tuile, barre latérale, Progression, aide,
  Licences, action de la bibliothèque) : le « !! » du 29/11 midi est REMPLACÉ le 29/11 au soir (« pas joli ») par le
  CAVALIER LAURÉ — le cavalier cburnett des pièces de l'app entre deux lauriers, UN SEUL tracé généré par
  `tools/masterstroke-icon/masterstroke.py` dans le symbole personnalisé iOS (`masterstroke.symbolset`, `AppSymbol`,
  `Image(symbol:)`) et dans `MasterstrokeIcon` (Android). Puis deux fois +20 % (×1,44) à la demande de l'utilisateur : symbole iOS
  élargi, Android agrandi à l'affichage (`MASTERSTROKE_SCALE`, `iconScale` dans `IconBadge`, la rangée de l'accueil
  et le menu de la bibliothèque). Vu sur simulateur, sur l'iPhone3 et sur le Galaxy A16 (tuile de l'accueil).
  30/11/2026, iOS SEUL (build 34) : la barre latérale de l'iPad n'affichait pas l'icône (« No image named
  'masterstroke' » : elle ne retrouve pas un symbole de l'app passé par son nom) ; `sidebarLabel` lui passe l'image
  toute faite (`UIImage(named:)`). Sans objet sur Android (`ImageVector`, pas de recherche par nom).
- [x] 29/11/2026, des DEUX côtés : petite aide du score (`QuickHelpSheet` + `GuessScoringTable`, iOS et Android) —
  bouton « ? » de la barre ET toucher du compteur de points ; « Toute l'aide du mode » ouvre l'Aide dépliée sur
  Coup de maître (dans la feuille). La rubrique de l'Aide affiche la MÊME table, plus de barème recopié en texte.

### « Coup de maître » : précalcul Stockfish et verdicts reproductibles — 29/11/2026 — CODÉ des deux côtés
- [x] `master_engine.tsv` (tools/master-games/precompute_engine.py, profondeur 20, 1 cœur par position) : meilleur
  coup, deuxième et coup du maître d'une même recherche, par position du recueil. Lu par `MasterEngineTable`
  (iOS / Android, même clé FNV-1a des 3 premiers champs du FEN, vérifiée par un test des deux côtés contre le
  recueil). Le téléphone ne calcule plus en coulisse ; il évalue seulement le coup du joueur (rien si c'est celui du
  maître ou le meilleur coup). Parties importées : calcul sur le téléphone comme avant.
- [x] Recherche reproductible des deux côtés : 1 cœur, mémoire vidée (`ucinewgame`), 600 000 nœuds fixes, sans
  freinage thermique, plafond 5 s (filet). Android repasse ensuite le moteur partagé à ses `Threads` habituels.
- [x] Retour de Ron (29/11) : le précalcul garde les TROIS meilleurs coups (13 colonnes) ; un coup du joueur parmi
  eux est jugé sans calcul ; le verdict montre la ligne « Stockfish » (jusqu'à 3 coups et leur valeur) quand le
  maître n'a pas joué le meilleur ou que le joueur a joué un autre coup. Camp « Vainqueur » (les deux sur une
  nulle) et « Moments clés seulement » (coups que le précalcul annote !!, !, ?!, ?, ??, ✕ ; repli sur tous les coups
  si aucun) dans la fiche de départ, des deux côtés ; l'aide le dit ×5.
- [x] Le fichier COMPLET (80 976 lignes, 13 colonnes), fini le 30/11/2026 à 17 h 43 : tests de concordance verts
  des deux côtés (iOS GuessTheMoveTests, Android GuessTheMoveTest), vu sur l'iPhone3 et l'iPhone 11 ; commit 32427cda.
  [ ] À voir sur le Galaxy.
- [x] SIX meilleurs coups (01/12/2026, banc : +11,5 à 14 % de coups jugés sans calcul) : `precompute_engine.py`
  (TOP = 6, 22 colonnes) relancé le 01/12 à 7 h 33, FINI le 03/12 à 15 h 08. Lecteurs iOS ET Android : 13 OU 22
  colonnes (2 + 3 × n + 2), tous les coups servent au jugement, le verdict n'en MONTRE que trois
  (`shownEngineMoves` / `SHOWN_ENGINE_MOVES`) ; tests de lecture des deux côtés. Table livrée (80 976 lignes, 22
  colonnes, mêmes (clé, coup) que la table à trois coups, 77 343 lignes à six coups, évaluations triées) ;
  concordance rejouée verte des deux côtés (iOS GuessTheMoveTests 41, Android GuessTheMoveTest 28). Installée sur
  l'iPhone3 le 03/12. Reste vu sur Galaxy. 50 positions (0,06 %) où le coup du maître est évalué MIEUX que le
  « meilleur » (recherche profondeur 20 instable en tactique, jusqu'à 12 pions d'écart) : connu, non corrigé.

### « Coup de maître » : statistiques détaillées — 01/12/2026 — CODÉ des deux côtés, À VOIR sur le Galaxy
- [x] Écran « Statistiques » (`GuessStatsView.swift` / `GuessStatsScreen.kt`, route `guessStats` /
  `Route.GuessStats`), ouvert en touchant les chiffres en tête de l'écran de choix et par « Toutes les
  statistiques » sous la carte de Progression : six chiffres, courbe (une partie par point, moyenne glissante sur 5),
  vos réponses par verdict, moments clés (« !! »/« ! » trouvés, erreurs du maître corrigées), par maître (≥ 15 coups ;
  les 3 mieux lus, les 3 plus résistants), par époque, par ouverture, la collection. Calcul pur `GuessInsights`,
  mêmes cas de test des deux côtés (iOS `GuessInsightsTests`, Android `GuessInsightsTest`).
- [x] Le détail coup par coup de chaque essai (`detail`, deux lettres par coup : verdict + qualité du coup du maître,
  `GuessDetail`, même texte des deux côtés) : SwiftData (iCloud) côté iOS ; Room v17 (`MIGRATION_16_17`) et fichier
  `.clab` (`detail`, vide dans un fichier plus ancien) côté Android. Les essais plus anciens n'ont pas de détail :
  « Vos réponses » et les moments clés ne comptent que les parties jouées depuis.
- [x] iOS : champ `CD_detail` de `CD_GuessAttemptRecord` ajouté en développement (`cktool import-schema`) puis
  DÉPLOYÉ EN PRODUCTION par l'utilisateur le 01/12/2026 ; schémas prod et dev identiques (vérifié par `cktool`).
- Tests : iOS `testTheDetailedStatisticsOpenFromTheExplorer` (essais d'exemple `-seedGuessStats`, DEBUG seulement) ;
  Android `lesStatistiquesDetailleesSOuvrentDepuisLEcranDeChoix` (émulateur, 01/12).

### « Coup de maître » : reprise d'une partie interrompue — 01/12/2026 — CODÉ des deux côtés
- [x] Sauvegarde APRÈS CHAQUE COUP DEVINÉ : la partie, les réglages et les réponses (verdicts et valeurs du moteur
  compris : rien n'est recalculé à la reprise). Fichier `guess_progress.json`, propre à l'appareil — ni iCloud ni
  `.clab` (décision du 01/12/2026) ; dix parties au plus, la plus récente d'abord ; une réponse au verdict inconnu
  (version future) écarte la sauvegarde. iOS `GuessProgress.swift` (`GuessProgressStore`), Android `GuessProgress.kt`.
- [x] Reprise au premier coup à deviner APRÈS la dernière réponse, le dernier verdict affiché au-dessus de la question,
  le score repris ; toutes les réponses données : la reprise mène au bilan. Une partie finie est oubliée (son essai
  est enregistré comme avant). On ne reprend qu'aux MÊMES réglages ; « Commencer » (devenu « Recommencer ») abandonne
  la sauvegarde.
- [x] Écran de choix : rangée « En cours » sous la carte à la une (trois, puis « Voir les N parties en cours »),
  « Coup 18 · 21/27 pts » (« Bilan à voir » si tout est deviné), appui long → « Abandonner cette partie » ; pastille
  « En cours » sur la ligne de la partie ; la feuille de réglages met « Reprendre » devant « Recommencer ». Chaînes ×5.
- [x] Tests : iOS `GuessProgressTests` (5) + `testAnInterruptedGameResumesFromTheExplorer` ; Android `GuessProgressTest`
  (JVM, 2) + `unePartieInterrompueSeReprendDepuisLEcranDeChoix` (Galaxy A16, 01/12, suite `GuessTheMoveFlowTest` 8/8).
- [ ] À voir à l'œil sur le Galaxy (rangée « En cours », feuille avec « Reprendre », appui long).

### « Coup de maître » : écran de sélection refait + mémoire des parties jouées — iOS 29/11/2026, Android PORTÉ le 30/11/2026
- [x] Refonte iOS (`GuessTheMoveExplorerView.swift`, « moderne, épuré, efficace ») : vos chiffres en une ligne (la
  phrase d'explication avant la première partie seulement) ; carte « À jouer » (à la une, jamais jouée) avec « Jouer »
  et ⤮ « Une autre » (`MasterGameLibrary.suggestion` : célèbres + 30 plus belles, non jouées) ; recherche ; QUATRE
  ONGLETS en pastille d'or (Célèbres, Maîtres en grille par époque, Toutes avec les filtres et « Tout effacer », Les
  vôtres), retenus (`guess.explorerTab`) ; lignes à vignette 52, score ★ ou résultat. Pastille « Masquer les jouées »
  au-dessus de chaque liste, ACTIVE par défaut, retenue (`guess.hidePlayed`) — le menu de barre du premier jet a été
  jugé « un peu complexe ». Clés de score du recueil calculées une fois (`MasterGameLibrary.scoreKeys`). Chaînes ×5.
  Tests : `GuessTheMoveUITests` (onglets, `-guessShowPlayed`). PORTÉ le 30/11/2026 dans `GuessTheMoveExplorerScreen.kt` :
  `GuessExplorerTab`, `GuessExplorerPrefs` (SharedPreferences « guess » : `explorerTab`, `hidePlayed`), carte « À
  jouer » + « Une autre » (`MasterGameLibrary.suggestion`), clés de score calculées une fois avec le recueil
  (`MasterGameLibrary.scoreKey`), lignes à vignette 52 comme iOS (le « ★ Partie célèbre » des lignes Android a
  disparu avec elles), maîtres en grille par époque (78 dp au moins par médaillon), « Tout effacer » dans les
  filtres. Les carrousels et « Tout voir » ont disparu, comme sur iOS. 11 chaînes ×5. Tests : JVM `une autre - …`,
  instrumenté `lEcranDeChoixOngletsEtCarteAJouer` (onglets retenus, retour d'un maître, « Masquer les jouées »).
  [ ] À voir sur le Galaxy (onglets en allemand, grille des maîtres à 384 dp).
- [x] **Aide « Nouveautés 2.6 »** (04/12/2026, iOS + Android) : bloc réécrit — portugais, import en ligne, écrans refaits, Coup de maître repris ; clés Android `help_news26_*` (7 dossiers de ressources, pt-PT compris), texte iOS dans `HelpView` + catalogue (6 langues). Le PARCOURS des nouveautés (`WHATS_NEW_ID`, `buildWhatsNewSteps`) est réécrit pour la 2.6 des deux côtés (04/12/2026, 5 étapes : portugais, import en ligne, variantes, accueil, aide).
- [x] Nouveautés 2.5, PORTÉES le 30/11/2026 : parcours en cinq étapes (Coup de maître ×2 sur la tuile —
  `DiscoverySpot.guessTile` —, Ouvertures : deviner, Coups à la voix, Une aide plus claire), `WHATS_NEW_ID = "2.5"`,
  bloc « Nouveautés 2.5 » de l'Aide (`help_news25_*`), textes repris d'iOS ×5. Android garde l'écran allumé pendant
  une partie à la voix (`keepScreenOn`, PlayScreen) : l'étape « voix » vaut des deux côtés. Test instrumenté
  `theWhatsNewTourReplaysFromHelpAndEnds` mis à jour. Version Android passée à 2.5 (`versionName`).

### « Coup de maître » : comment la partie s'est terminée — 29/11/2026 — FAIT des deux côtés, À VOIR sur le Galaxy
- [x] Le bilan affiche sous le titre « 1-0 · Kasparov gagne · Karpov abandonne » : mat, pat, répétition, matériel
  insuffisant, 50 coups lus sur l'échiquier final ; sinon abandon du perdant, au temps si l'en-tête `Termination` le
  dit, ou accord mutuel pour une nulle (`GuessTheMove.outcome` iOS réutilise `GameOutcome` ; `GuessTheMove.ending`
  Android). Rien si la partie est sans résultat ou n'a pas été lue jusqu'au bout. Mêmes icônes (trophée, drapeau,
  minuteur, « = »). Chaînes ×5 (« %@ gagne », « %@ abandonne », « %@ perd au temps »). Tests : iOS `gameEnding`,
  Android `la fin de partie` (mêmes cas, recueil : 28 mats, 5 nulles).
- [x] Écart de libellé ANTÉRIEUR, vu à cette occasion et ALIGNÉ le 29/11 (décision de l'utilisateur) : « triple
  répétition » (iOS disait « répétition de position ») et « règle des 50 coups » (Android disait « cinquante »), ×5
  langues ; libellés des fins de partie de tout l'app (Jouer, Laboratoire, Coup de maître).
- [ ] Vérifier sur le Galaxy (rangée sous le titre du bilan, retour à la ligne avec des noms longs).

### L'Aide regroupée et repliée — 29/11/2026 — FAIT des deux côtés, À VOIR sur le Galaxy
- [x] Quatre groupes (Jouer, S'entraîner, Analyser, Vos données), rubriques REPLIÉES (icône, titre, une phrase « en
  bref ») qui se déplient au toucher ; les lignes en CAPITALES deviennent des intertitres (`HelpText`, même règle et
  mêmes cas de test des deux côtés). Nouveautés 2.2 et 2.3 retirées (« Revoir les nouveautés » garde la version en
  cours). Coup de maître raccourci des deux côtés ; Puzzles, Vos répertoires et iCloud raccourcis sur iOS (rubriques
  propres à iOS).
- Écart de CONTENU assumé, antérieur : l'Aide Android est un « pendant réduit » (17 rubriques découpées autrement :
  personnages, niveau, filet, cote, cours, entraînement, hors ligne). Même présentation, même groupes ; les
  résumés des rubriques communes sont les mêmes textes.
- [ ] Vérifier sur le Galaxy (dépliage, intertitres, défilement vers Coup de maître depuis la petite aide).
      *26/12/2026, Galaxy : « Nouveautés 2.9 » se déplie, l'intertitre « JOUER » est en place. Le défilement vers Coup de maître depuis la petite aide n'a pas été essayé.*

### Espagnol, allemand et italien (2.3) — 09-10/11/2026 — FAIT des deux côtés, VÉRIFICATION EN COURS

- [x] Mêmes langues des deux côtés : français, anglais, espagnol, allemand, italien. Réglage de langue à
      6 choix (Système + 5), notation des pièces à 5 choix (R D T F C / anglaise / R D T A C / K D T L S / R D T A C italienne),
      notation par défaut dérivée de la langue (`PieceNotation.defaultFor`), noms d'ouvertures ECO,
      textes des 137 cours, aide, libellés d'interface (`values-es`, `values-de`, `locales_config`).
- [x] Tests : iOS `MoreLanguagesSupportTests` ; Android `SanFormatterTest` (es/de/it), `CourseNameTranslationTest`.
      Allemand relu à l'écran sur émulateur Android (API 35) et simulateur iPhone 17 Pro Max.
- [ ] **À vérifier sur le Galaxy A16** (l'émulateur n'a pas la police ni la densité de l'appareil réel) :
      longueurs des libellés allemands, surtout les pastilles, les boutons d'en-tête et les cartes d'accueil.
      *26/12/2026, Galaxy (Android 16), par capture : l'accueil et l'écran Puzzles tiennent (tuiles, « Visualisierung »
      dans un tiers, « Individuelle Serie », « Woodpecker-Methode »). UN défaut : le slogan de l'accueil est coupé,
      « Spielen, analysieren, besser … ». Les autres écrans en allemand ne sont pas vus.*
- [ ] **Relecture par un locuteur natif (es, de, it) : PAS FAITE.** Les traductions suivent `tools/i18n/GLOSSAIRE.md`
      et sont contrôlées par machine (coups, cases, formats), pas par une oreille native.
- Écart de FORME assumé : les cinq pastilles de notation sont en grille 2×2 (3 lignes) sur Android, en rangée
  repliable (`FlowLayout`) sur iOS — « Französisch » ne tenait plus à quatre de front.
- Écart connu, hérité des deux côtés (non corrigé) : les noms d'ouvertures du lecteur (« Italian Game:
  Giuoco Piano ») et le libellé figé d'un programme Woodpecker (« Tous les puzzles, mélangés ») restent
  dans la langue où ils ont été écrits.

### Écran Puzzles repensé — 28/10/2026

- [x] Séries prêtes au toucher, « Série sur mesure » en feuille, Woodpecker en ligne + feuille de
      création, en-tête cote/réussite/thème. **À vérifier sur le Galaxy** (rendu téléphone ; la
      tablette d'émulateur est vérifiée).
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026 : les quatre tuiles, la feuille « Série sur mesure », la feuille de création Woodpecker, et l'en-tête d'un puzzle (thème, niveau, phase, « 0/0 résolus »).*
- Écart mineur assumé : le compte de la feuille est celui des puzzles DUS sur iOS (base), de
  tous les puzzles correspondants sur Android (index du JSON).
- La ligne « Plus de filtres » de la revue UX du même jour est REMPLACÉE par cette refonte.

### Revue UX : la découvrabilité — 28/10/2026

Portée des deux côtés, **à vérifier sur le Galaxy** avant de cocher.

- [x] Bouton « Annuler » de la barre de partie RETIRÉ (iOS ne l'a pas, iOS fait foi).
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026 : la barre porte ‹ › Indice, Coups, « ½ Nulle », Abandonner, et rien d'autre.*
- [x] « Modes » : icône + mot dans les barres du haut.
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026 (partie, puzzle, Puzzles). DÉFAUT trouvé et corrigé le même soir : sous un titre long, le mot se lisait « Mod » — voir la passe du 26/12 en fin de fichier.*
- [x] Analyser : « Autres sources » dépliées par défaut.
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026.*
- [x] Version en bas des Réglages. *Vu sur le Galaxy le 26/12/2026 : « Version 2.9 (50) ».*
- [x] Aide : « Questions fréquentes » avec ouverture de l'écran concerné. *26/12/2026, Galaxy : la rubrique et ses
      cinq questions sont à l'écran ; l'ouverture de l'écran concerné n'a pas été essayée.*
      *Le soir même : « Où retrouver mes puzzles ratés ? » se déplie, et « Ouvrir les puzzles → » ouvre bien l'écran Puzzles. Les quatre autres liens n'ont pas été essayés.*
- [x] Puzzles : « Plus de filtres » (provenance, phase, type) ; compteurs sur « Ratés » / « À revoir ».
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026 : les filtres vivent dans la feuille « Série sur mesure » (niveau, phase, type, provenance), les compteurs sur les tuiles « Ratés », « À revoir », « Mes parties » (0, grisées).*
- [x] « Limite de temps » : la note sur la reprise de coup (retirée de « Aides »).
      *Vu sur le Galaxy (Android 16) par capture le 26/12/2026 : la note est dans la feuille « Personnalisé… » de la cadence, comme sur iOS ; un préréglage du menu (5+0…) ne l'affiche pas, des deux côtés.*
- [ ] Finales libres : consigne selon le verdict.
      *26/12/2026, Galaxy : vu pour un verdict GAGNANT (« Verdict à tenir : gagnant — Gardez le gain… »). Reste à voir une position à tenir en NULLE.*

### Bibliothèque de puzzles : +24 841 — 28/10/2026

- [x] Même fichier des deux côtés (`ChessLab/Resources/lichess_puzzles.json`, copié au
      build) : 130 935 puzzles. Rien à porter ; **à vérifier sur le Galaxy** : la durée
      d'un tirage (le JSON de 23 Mo est lu en flux à chaque série) et la taille de l'APK.
      *Galaxy (Android 16), 26/12/2026 : une série sur « Tous les puzzles, mélangés » (130 935) montre son premier plateau en moins de 3 s après « Commencer » (relevé grossier, un seul essai, app déjà lancée).*

### Réussite partielle des puzzles et « Analyser ici » — 28/10/2026

Portés dans le même chantier que iOS. **Rien n'est coché sur appareil** : à
vérifier sur le Galaxy avant de cocher.

- [ ] **Trois issues** (maîtrisé / partiel / raté) au lieu du binaire. Partiel =
      séquence où au moins un coup est juste puis échec, OU résolu après une
      fausse tentative (réglage 3 essais). L'indice ne rend PAS partiel (décision
      du 23/10 : réussi avec indice = réussi). iOS `PuzzleOutcome`, Android
      `PuzzleResult` (l'autre nom y désigne l'état de l'écran).
- [ ] SM-2 : qualité 3, retour à 2 jours, `repetitions` inchangé. Compteurs
      succès/échec inchangés (stats stables) ; cote Glicko inchangée.
- [ ] Puce **« À revoir »** (EN « Review ») à côté de « Ratés », grisée à zéro,
      exclusive avec elle. « Ratés » = issue `missed`, ou ancienne ligne sans issue
      lue comme avant.
      *26/12/2026, Galaxy : la tuile « À revoir » est à côté de « Ratés », grisée à zéro. Son exclusivité avec « Ratés » n'a pas été exercée (aucun puzzle joué).*
- [ ] Base v11 → v12 (`lastOutcome`), fichier `.clab` : champ `outcome` optionnel,
      pas de changement de `version` (un fichier ancien se lit, un nouveau lu par
      une ancienne version est ignoré). Tests JVM + `MigrationTest` verts.
- [ ] **« Analyser ici »** : en consultation AVEC pendule, pastille à la place de
      « Reprendre ici » (qui n'existe pas), vers l'Analyse sur la position
      affichée. Retour d'un utilisateur : le bouton disparaissait sans un mot.
- [ ] Phrase de fin de partie : « … essayer d'autres lignes … ».
- Écart connu : la séance du jour (`DailySession`) ne compte que les « Ratés » ;
  les partiels n'y sont pas encore proposés (iOS et Android pareil).
- Écart de synchro iOS : le miroir CloudKit adopte l'issue avec l'état de
  révision « le plus avancé » (`repetitions`) ; un partiel, qui ne change pas ce
  compteur, ne se propage pas d'un appareil à l'autre avant la prochaine réussite.

### A3 de la 2.0 — sorties de répertoire → révisions FSRS — 24/10/2026

- [x] À la fin de l'analyse automatique d'une partie, le premier coup où
      l'utilisateur QUITTE son répertoire met la position AVANT ce coup dans
      les révisions (note « encore »). Si l'adversaire a quitté la théorie le
      premier, ou si la ligne s'arrête, rien n'est signalé. Un coup que le cours
      note `inaccuracy` ou `refutation` compte comme une sortie. Une sortie par
      partie au plus. iOS `RepertoireExitDetector`, Android
      `courses/RepertoireExitDetector.kt`.
- [x] « Répertoire suivi » = les répertoires **personnels** (tout compte) et les
      cours livrés **étudiés** (seules comptent les positions réellement
      révisées : jouer 1.d4 une fois ne « quitte » pas l'Italienne). iOS y ajoute
      les cours marqués (`RepertoireMembership`).
- [x] Pastille d'accueil « N positions de votre répertoire à revoir » (tap =
      ouvre les ouvertures, efface la pastille). Compteur local à l'appareil.
- [x] Tests : `RepertoireExitDetectorTests` + `RepertoireExitServiceTests` (iOS) ;
      `RepertoireExitDetectorTest` (JVM, 8) + `RepertoireExitTest` (Galaxy A16).
- **Constat** : `RepertoireStore.toggle` (l'étoile « mon répertoire ») n'a plus
  aucun appelant côté iOS — le marquage n'est offert nulle part, donc
  `RepertoireMembership` reste vide hors données d'un ancien iCloud. Android n'a
  jamais eu ce marquage. Pas un écart : les deux apps se comportent pareil.
- [ ] Non affiché dans l'analyse du coup (« Coup 6 : vous avez quitté votre
      répertoire… ») : seule la pastille et la révision existent. À décider.
- [ ] À vérifier sur appareil en conditions réelles : un répertoire personnel,
      une partie qui en sort, la pastille puis la séance du lendemain.

### A4 de la 2.0 — profil de faiblesses dans Progression — 24/10/2026

- [x] Carte « Vos parties » (dès trois parties analysées contre l'ordinateur) :
      précision sur les dix dernières parties et écart avec les dix d'avant ;
      **point faible** = la phase (ouverture / milieu de partie / finale, même
      classifieur que les puzzles) où l'on perd le plus de points de probabilité
      de gain par coup hors théorie (une phase demande 8 coups pour être jugée) ;
      **tactiques manquées** (mat, pièce en prise, fourchette, découverte,
      clouage, autres) ; **ouvertures coûteuses** (deux parties et six coups hors
      théorie au moins). Mêmes seuils et mêmes libellés des deux côtés.
- [x] Données par partie, additives : iOS `GameRecord` (+5 champs optionnels,
      synchronisés), Android Room v11 (`MIGRATION_10_11`, +5 colonnes).
      Écrites avec les métriques, relues sans recalcul. `nil` = analysée avant
      A4 : la partie compte pour la précision, pas pour le reste.
- [x] Tests : `PlayerProfileTests` (iOS, 8) + `AutoAnalysisServiceTests` (avec
      moteur) ; `PlayerProfileTest` (JVM, 8) + `AutoAnalysisServiceTest` +
      `MigrationTest` (Galaxy A16).
- [ ] Les parties déjà analysées avant A4 ne portent pas de profil : elles
      seront comptées quand elles seront réanalysées. À décider : proposer
      « Réanalyser mes parties » ?
- [ ] À vérifier sur appareil : l'aspect de la carte avec de vraies données
      (aucune capture n'a été faite — pas de jeu de données semé).

### A5 de la 2.0 — Séance du jour + série de jours (et accueil C7) — 24/10/2026

- [x] Carte « Séance du jour » en tête de l'accueil (flamme + série) ; un tap
      ouvre l'écran des étapes : **ouvertures dues** → **puzzles ratés** →
      **puzzles de vos parties** → **une finale**, chaque étape ouvrant l'écran
      existant. Une étape est « faite » quand il n'y a plus rien à y revoir
      (comptes relus au retour) ; la finale l'est une fois ouverte. La finale
      tourne : une par jour, jours depuis l'epoch modulo le nombre de finales
      (même règle des deux côtés). iOS `DailySession/`, Android `dailysession/`.
- [x] Série de jours, locale à l'appareil : un jour compte quand une position
      d'ouverture est révisée, un puzzle tenté (Woodpecker compris) ou la finale
      de la séance ouverte. Les révisions auto de A3 n'y comptent pas. Elle vit
      jusqu'à la fin d'un jour manqué (aujourd'hui vide → on compte jusqu'à hier).
- [x] Tests : `DailySessionTests` (7) + `DailySessionUITests` (iOS) ;
      `DailySessionTest` JVM (6) + instrumenté (Galaxy A16).
- [x] **Séance courte** (retour utilisateur, 24/10) : au plus 10 positions
      d'ouverture et 5 puzzles par étape, plafond réellement appliqué aux écrans
      (`PuzzleSessionFilter.limit`, `reviewLimit` / `TrainMode.Session`) ; le reste
      attend demain. Durée réglable par l'utilisateur : non faite.
- Pas de notification (décision du 24/10). La série n'est pas synchronisée.
- [ ] À vérifier sur appareil : aspect de la carte Android (iOS vérifié au
      simulateur), enchaînement réel des étapes.

### C6 de la 2.0 — l'écran Analyser repensé — 24/10/2026

- [x] La **dernière partie** passe en tête, dans une carte : joueurs, résultat,
      date, ouverture reconnue et précision du joueur quand elle est analysée,
      puis deux gestes — « Analyser » et « Mats manqués » (ouvre l'analyse déjà
      réglée sur la recherche des mats). Scanner et Bibliothèque deviennent deux
      grandes tuiles côte à côte. « Autres sources » inchangé.
- [x] Tests : `AnalysisEntryUITests` (iOS), `AnalysisEntryTest` (Galaxy A16) ;
      `LibraryScreenTest`, `AnalysisReviewTest`, `ScannerFlowUITests` verts.
- [ ] Aspect Android non vu à l'écran (seul le comportement est testé).

### C8 de la 2.0 — médailles de série et comparaison Woodpecker — 25/10/2026

- [x] **Médailles de série** (3 bronze, 7 argent, 30 or, 100 platine, 365
      diamant) : sous la série dans la Séance du jour, en pastille colorée sur
      la carte d'accueil, confettis le jour où un palier est franchi et la
      séance terminée. `StreakMedal` des deux côtés, mêmes paliers et teintes.
- [x] **Bilan de cycle Woodpecker** : barres « Trouvés » et « Temps » (ancien
      cycle pâle contre le nouveau) et mention « Plus rapide de … » quand le
      cycle est à la fois plus rapide et au moins aussi juste. `CycleComparison`.
- [x] Tests : `StreakMedalTests` / `StreakMedalTest` (JVM), `DailySessionTest`
      et `PuzzleDeviceFlowTest` (Galaxy A16), `WoodpeckerUITests` et
      `DailySessionUITests` (iOS) verts.
- [x] **Fin de partie** : mini-courbe du **matériel** au fil de la partie sous
      le résultat (dès 3 demi-coups), sans moteur — celui-ci reste tenu par
      l'écran de jeu. Précision et coups clés restent dans Analyser.
      `GameOverMaterialCurveUITests` (iOS), `PlaySetupTest` (Galaxy A16).
- [ ] Aspect Android non vu à l'écran.

### Plantage à la reprise d'une partie : droit de roque périmé — 27/10/2026

- [x] Retour d'un joueur : l'app plantait **à chaque reprise** de sa partie, dans Stockfish (`Position::set`).
      Cause : la FEN de la bibliothèque d'échecs (ChessKit, et son pendant Kotlin) **garde le droit de roque
      d'un camp quand sa tour est prise dans son coin** (ici la tour a8, prise par Fxa8). Stockfish balaie alors la
      rangée à la recherche de la tour, sans borne, et lit hors de l'échiquier. Corrigé des deux côtés par un
      garde-fou avant le moteur : `UCIPositionSanitizer` (iOS, Stockfish et Fairy) / `UciPositionSanitizer`
      (Android, Stockfish et Fairy) — un droit n'est gardé que si un roi et une tour du camp, du bon côté,
      sont sur la rangée de fond.
- [x] Tests : `CastlingRightsTests`, `UCIPositionSanitizerTests`, `ResumeFromDiskUITests` (la partie réelle du
      joueur, rejouée sur simulateur) ; `UciPositionSanitizerTest` (JVM).
- [ ] La cause racine (la bibliothèque qui garde le droit) n'est PAS corrigée : le garde-fou la masque pour le moteur.
      D'autres usages de la FEN (export, partage) la gardent telle quelle.

## ⬜ Écart OUVERT — les tablettes, 19/09/2026

**iOS s'adapte à l'iPad, Android ne s'adapte pas aux tablettes.** Dix fichiers
Swift lisent `horizontalSizeClass` pour remettre en page sur grand écran ;
Android n'a aucun équivalent, et la découverte s'est faite en prenant les
captures d'écran de tablette pour la fiche Play.

Mesuré sur un émulateur 2560 × 1600 :

- **l'accueil** étale ses huit tuiles sur une rangée de sept plus une
  orpheline, et laisse les deux tiers inférieurs vides ;
- **l'entrée de l'analyse** montre trois lignes puis 70 % de noir ;
- **une partie** place bien le plateau à gauche — la mise en page paysage
  fonctionne — mais la colonne de droite est vide aux trois quarts et le
  plateau colle au bord ;
- seul **l'écran de nouvelle partie** tient : sa grille de personnages remplit
  la largeur.

L'app MARCHE, elle n'est pas mise en page. Rien n'est cassé, rien n'est
inaccessible.

**Décision du 19/09 : on publie sans captures de tablette.** Google affichera
« conçue pour les téléphones », ce qui est exact. Publier les captures telles
quelles aurait desservi la fiche — une app aux deux tiers vide se referme.

**FAIT le 20/09**, mesuré sur l'émulateur 2560 × 1600 (1280 × 800 dp) :

- [x] **Accueil** : la grille est bornée à la mesure de lecture et centrée —
      trois colonnes de trois, au lieu de sept plus une orpheline.
- [x] **Entrée de l'analyse** : bornée et centrée.
- [x] **Partie** : le plateau prend la hauteur à gauche, la colonne de droite
      est plafonnée à 420 dp — sans cap, les commandes s'éparpillaient d'un
      bord à l'autre — et elle porte maintenant la LISTE DES COUPS, qui se
      cachait derrière un bouton. C'est ce que fait l'iPad : il y a la place,
      la feuille modale n'a plus lieu d'être.
- [x] **Listes d'ouvertures et de finales** : bornées à la mesure de lecture,
      champ de recherche compris. **PAS en deux colonnes** : c'était le plan du
      19/09, mais iOS ne le fait pas — il n'a ni grille ni deux colonnes sur
      ces écrans, et le suivre aurait fabriqué une divergence au lieu d'en
      corriger une.
- [x] **Les captures, prises le 20/09** — quatre jeux de six : 10 pouces
      (2560 × 1600) et 7 pouces (1200 × 1920), en français et en anglais.

      Deux pièges rencontrés. Le premier : les images 10 pouces étaient parties
      dans le créneau `tablet-screenshots`, réservé au 7 pouces — le script
      prend le dossier en argument, et rien ne vérifie que la taille
      correspond. Le second : enchaîner les passes dans une même boucle échoue
      en silence, l'émulateur de la précédente n'étant pas encore libéré. Une
      par une, elles passent.

**Ce que les captures montrent, et la décision qui reste** : le 7 pouces en
PORTRAIT est le plus flatteur — deux colonnes qui remplissent l'écran. Le
10 pouces en paysage garde environ un cinquième de vide sous la grille de
l'accueil ; les autres écrans (nouvelle partie, ouvertures, analyse) tiennent
la largeur. Le motif du 19/09 — « une app aux deux tiers vide se referme » —
ne tient plus, mais l'accueil en paysage n'est pas éclatant pour autant.
Publier ou non ces captures reste une décision produit.

Le gabarit vit dans `ui/Layout.kt` : `Metrics.readableWidth` (720 dp, la valeur
d'iOS), les deux largeurs minimales de tuile, et le seuil de 600 dp au-delà
duquel on n'est plus sur un téléphone.

**Un piège Compose, documenté dans le code** : `fillMaxWidth()` AVANT
`widthIn()` perd la borne, sans erreur ni avertissement — le premier fixe la
largeur au maximum du parent, le second ne peut plus la réduire. L'ordre
correct est `widthIn` d'abord. La première tentative n'avait aucun effet
visible, et c'est une capture d'écran qui l'a dit.

Ce chantier a gagné en importance le 19/09 : viser le SDK 36 fait qu'Android 16
IGNORE les restrictions de redimensionnement sur grand écran. L'app y sera
redimensionnable qu'on le veuille ou non.

## L'alerte de coup risqué, faussée dans les variantes — 26/09/2026

Signalé depuis la Horde : « l'alerte ne me semble pas tout à fait juste ».
Elle ne l'était pas, et pas seulement à la Horde — les trois modes de variante
étaient touchés. **iOS a toujours eu raison ; c'est Android qui se contredisait
lui-même**, son mode « Contre l'ordinateur » faisant déjà la chose correcte.

**Le défaut** : le moteur annonce `score mate N` **ou** `score cp N`, jamais
les deux — sur un mat, le champ `cp` est simplement ABSENT. Les trois modes de
variante le ramenaient alors à **zéro**, c'est-à-dire à 50 % de probabilité de
gain, l'égalité parfaite, pour une position gagnée ou perdue.

Conséquence, mesurée sur le vrai moteur compilé pour le bureau :

| situation | iOS | Android (avant) |
| --- | --- | --- |
| on gagne (+400), le coup FORCE le mat | rien | « coup risqué, 4 pions perdus » |
| on était maté en 4, le coup en SORT | rien | « coup risqué, 3 pions perdus » |

Dans les deux cas l'app prévenait sur le **meilleur coup de la position**.

**Pourquoi la Horde le montre** : le moteur y rend l'extinction de la horde
comme un **mat** (mesuré : deux pions restants → `mate 5`, un seul → `mate 3`).
Les scores de mat y sont donc bien plus fréquents qu'aux échecs classiques, où
il faut un vrai mat pour en voir un.

- [x] `BlunderAlert.MATE_CENTIPAWNS` et `BlunderAlert.centipawns()` — la
      convention ±10 000 (celle d'`EngineScore.mateCentipawns` sur iOS) n'est
      plus écrite qu'à UN endroit, pour qu'un quatrième mode ne la recopie pas
      de travers.
- [x] Les trois appels corrigés : `VariantPlayViewModel` (les neuf variantes
      arbitrées par le moteur, dont la Horde), `DuckChessViewModel`,
      `StolenMoveViewModel`. Le mode principal, qui avait déjà raison, cite
      désormais la constante au lieu d'un littéral.
- [x] **Duck Chess, seconde divergence au même endroit** : iOS écarte
      VOLONTAIREMENT le mat dans cette variante — le canard peut barrer la
      ligne au coup suivant, donc un mat annoncé n'en est pas un, et la barre
      d'évaluation n'y affiche jamais « M3 ». Android le prenait au sérieux et
      pouvait annoncer « vous concédez un mat » pour une fin que rien ne
      garantit. Aligné.
- [x] Trois tests JVM, dont deux qui affirment AUSSI ce que l'ancien code
      faisait — la raison d'être du correctif est écrite, pas déduite.
- [ ] **Pas encore vérifié sur appareil** : le téléphone n'était pas branché.
      *Toujours vrai le 01/10 : le Galaxy n'était pas branché pour la passe.*

**Une question de FOND — TRANCHÉE le 26/09 : on garde un seuil UNIQUE.** Le
barème est calibré sur les échecs classiques. Mesuré au moteur, l'écart entre
le meilleur et le pire coup d'une position vaut **46 à 56 points** de
probabilité de gain aux échecs, et seulement **17 à 22** à la Horde : le seuil
de 15 points y est donc proportionnellement bien plus sévère, et seul un coup
proche du pire déclenche l'alerte. Un seuil par variante a été envisagé puis
écarté — douze barèmes à calibrer et à tenir, pour une alerte qui se contente
d'être plus discrète là où les positions bougent moins. Ce n'était pas un
défaut, et ce n'en devient pas un.

## Retour d'un testeur anglophone — CORRIGÉ SUR iOS, À PORTER — 28/09/2026

Trois défauts signalés le 27/09 par un testeur sur iPad Pro 13" et iPhone 16,
interface en anglais. Les correctifs sont faits **côté iOS seulement** — la
demande portait explicitement sur l'iPhone et l'iPad. Ce qui suit est donc
l'écart créé ce jour-là, à refermer.

- [x] **Le nom du joueur s'affichait « Vous » dans une interface anglaise.**
      La bibliothèque stocke le mot français EN CLAIR (c'est aussi la
      sentinelle qui dit de quel côté on jouait) et l'affichait tel quel.
      iOS a désormais un point de résolution unique, `PlayerName`
      (`ChessLab/Localization/PlayerName.swift`) : il traduit les noms
      « spéciaux » — « Vous »/« You », « Blancs »/« White »,
      « Noirs »/« Black », « Ordinateur »/« Computer »/« Stockfish » — dans la
      langue DU JOUR, et laisse intact un vrai nom. Le stockage, lui, ne
      change pas : le sentinelle reste le mot français. Vérifier côté Android
      la ligne de bibliothèque, l'accueil, l'en-tête d'analyse et la plaque de
      joueur.
      **Porté le 01/10** : `library/PlayerName.kt`, pendant exact de `PlayerName.swift` — accueil, bibliothèque (ligne, recherche, suppression), en-tête d'analyse, plaque du joueur, annonce TalkBack, plaques des variantes. Android avait le même défaut dans la bibliothèque.
- [x] **Aucun réglage pour se renommer.** iOS ajoute `AppSettings.playerName`
      (clé `settings.playerName`, synchronisée iCloud, nettoyée des
      guillemets/crochets/sauts de ligne et bornée à 40 caractères) et un
      champ « Votre nom » dans Réglages, juste sous la langue. Vide = « Vous ».
      Le nom choisi remplace la sentinelle PARTOUT où elle s'affiche, y compris
      dans les parties déjà enregistrées, et part dans les balises PGN.
      **Porté le 01/10** : `SettingsStore.playerName` (même nettoyage, même borne de 40) et un champ « Votre nom » sous la langue. Vérifié sur tablette (`ParityPassTest`) : le champ écrit le réglage, et le nom arrive sur la plaque pendant la partie.
- [x] **Le PGN exporté n'avait AUCUNE balise ni résultat.** C'était exact :
      `ChessKit.Game.pgn` ne sérialise que les balises renseignées, et l'app
      n'en renseignait aucune. `PGNExport` porte désormais un `Metadata` et
      émet les sept balises obligatoires — Event (le mode, dans la langue de
      l'app), Site « ChessLab », Date « AAAA.MM.JJ », Round « - », White,
      Black, Result (« * » si la partie n'est pas finie) — plus `SetUp`/`FEN`
      pour une position de départ personnalisée. Le résultat clôt aussi le
      movetext. Les neuf exports de VARIANTES, qui assemblaient leurs balises
      à la main, passent par le même constructeur
      (`PGNExport.tagLines(event:white:black:result:variant:startFEN:)`) et
      gagnent au passage les joueurs, le site et la date.
      Côté Android, l'équivalent est `AnalysisViewModel.pgn()` et les exports
      de variantes : même manque à vérifier.
      **Porté le 01/10** : `library/PgnExport.kt`. Android posait déjà joueurs, résultat et date à la FIN de la partie, mais un export PENDANT la partie n'en portait aucune, et Site/Round manquaient toujours. Les sept balises sortent désormais de Jouer, Deux joueurs, l'analyse et des quatre exports de variantes ; le résultat clôt les coups. Douze tests JVM (`PgnExportTest`). L'enrichissement des vieilles parties à la réouverture n'est PAS porté, et n'a pas à l'être : l'enregistreur Android posait déjà leurs balises.

- [x] **Une fenêtre étroite prend la disposition téléphone (29/09).** Le
      quatrième point du testeur, élucidé : ce n'était ni la barre latérale ni
      le paysage, mais la fenêtre RÉDUITE pour partager l'écran. Le rognage
      visible sur ses captures est un artefact de redimensionnement d'iPadOS,
      pas un défaut de l'app (mesuré : à 744 pt rien ne déborde). En revanche
      iPadOS garde la classe `regular` bien en dessous de la largeur d'un
      écran d'iPad, et l'app y montrait encore deux colonnes — barre latérale
      de 290 pt, plateau à 454 pt sur 744. iOS pose désormais une classe de
      taille CORRIGÉE au plus haut de l'arbre (`ChessLab/NarrowWindowLayout.swift`,
      seuil 744 pt = largeur en portrait de l'iPad mini) : sous ce seuil, tous
      les écrans prennent la disposition téléphone, plateau pleine largeur.
      **Côté Android, il n'y a rien d'équivalent à porter tel quel** :
      l'app n'a pas d'ossature à deux colonnes, et ses écrans de jeu ne
      décident que de l'ORIENTATION (`isLandscape()` dans `ui/BoardScaffold.kt`,
      qui lit `LocalConfiguration` — donc la fenêtre, et non l'écran, en
      multi-fenêtre). Ce qui reste à vérifier sur une grande tablette en écran
      partagé : une fenêtre plus large que haute mais ÉTROITE y prend la
      disposition côte à côte, où le plateau est borné par la hauteur — c'est
      exactement le cas qui a mal tourné côté iOS.
      **Clos le 01/10.** Sans ossature à deux colonnes, Android ne peut pas avoir le défaut d'iOS. Son équivalent — le côte à côte dans une petite fenêtre en largeur — est couvert par le garde-fou de `BoardLayout` : le panneau n'y prend jamais plus de la moitié, l'échiquier n'est jamais plus petit qu'avant (`BoardLayoutTest`).
- [x] **Le partage plateau / panneau, revu le 29/09.** Deux règles côté iOS
      (`PlayView`), toutes deux nées d'un essai sur appareil : en paysage, le
      plateau prend son carré et le panneau prend CE QUI RESTE, borné entre
      340 et 420 pt — ils se disputaient la largeur à parts égales et le
      panneau en emportait 43 % dans une fenêtre réduite ; en colonne unique,
      la liste des coups passe dans la feuille dès que `hauteur − largeur`
      tombe sous 330 pt, au lieu de rogner l'échiquier. Gains mesurés : 626 →
      706 pt en paysage sur 13", 401 → 463 sur mini, 916 → 1032 en portrait
      barre repliée. Côté Android, `BoardScaffold` partage lui aussi le
      paysage entre plateau et panneau : vérifier dans quelle proportion, et
      ce que devient la liste des coups quand la fenêtre est basse.
      **Porté le 01/10** : `ui/BoardLayout.kt` dans `BoardScaffold`, `PlayScreen` et `TwoPlayerScreen` — trois écrans qui partageaient À PARTS ÉGALES. Le plancher de 340 ne dépasse jamais la moitié de la largeur : Android, contrairement à iOS, met plateau et panneau côte à côte sur un téléphone en paysage. En portrait sur grand écran, la liste des coups passe dans sa feuille quand `hauteur − largeur < 330`, et le bouton « Coups » n'apparaît que lorsqu'elle n'est pas affichée (comme sur iOS). Vu sur la tablette 10" : l'échiquier prend toute la hauteur.

### Export PGN d'une collection, plan Woodpecker compressé, Laboratoire Chess960 — 05/11/2026

- [ ] **Export PGN d'une collection** (menu ⋯ de la collection, « Exporter en PGN »). iOS : fichier `.pgn`
      temporaire et feuille de partage ; Android : sélecteur de fichier du système (`CreateDocument`), puis
      message « Collection exportée ». Le fichier se réimporte à l'identique : chaque partie porte
      `[FEN]` = la position de départ du puzzle, `[PuzzleSetup "e7e5"]` (ou `-`) = la préparation, et la
      solution en SAN. Sans cet en-tête, l'importeur garde la convention de Lichess (premier coup =
      préparation). Tests : `PuzzleCollectionExporterTests` (iOS, 9) / `PuzzleCollectionExporterTest` (Android,
      9), dont l'aller-retour export → import. **À vérifier sur le Galaxy** (sélecteur système, nom de
      fichier proposé, réimport du fichier produit).
- [x] **Écart ASSUMÉ — plan Woodpecker compressé : iOS SEULEMENT.** Le plan voyage en un bloc dans un
      enregistrement CloudKit (1 Mo au plus) : 1 000 puzzles × 20 cycles font ~1 Mo en JSON brut, 133 Ko
      compressés (zlib, octet nul en tête ; les anciens plans, du JSON brut, se relisent tels quels).
      Android garde le JSON dans sa base locale, sans cette limite : aucun effet visible, rien à porter.
- [x] **Écart ASSUMÉ — copie iCloud des collections importées : iOS SEULEMENT** (iCloud hors périmètre,
      décision du 12/09). iOS garde, dans le store synchronisé, un PGN compressé par collection (le même que
      l'export) : elle suit l'utilisateur d'un appareil à l'autre, un renommage aussi, et se reconstruit si le
      store local est détruit. Sur Android, l'export PGN (ci-dessus) est la sauvegarde et le moyen de passer à
      un autre appareil ; la boîte de suppression garde son texte « retirés de cet appareil » (celui d'iOS
      ajoute « et de leur copie iCloud »). Rien à porter.
- [ ] **Laboratoire en Chess960.** Un interrupteur « Chess960 » dans la section « Départ » (iOS) / sous la
      position imposée (Android), exclusif de la position personnalisée : Stockfish seul (ni livre ni Maia),
      une position tirée par PAIRE de parties (les deux parties d'une paire ont la même, couleurs inversées)
      ou un numéro de Scharnagl imposé ; le numéro de la partie en cours est affiché ; la graine est
      sauvegardée avec la série (une reprise rejoue les mêmes positions). L'export garde `[Variant "Chess960"]`
      et le FEN ; « Analyser la dernière partie » ouvre l'analyse Chess960 (iOS) / l'analyse de variante
      (Android). Le tirage est un SplitMix64 : les deux côtés calculent 482, 853, 451, 18, 84, 370 pour la
      graine 42 (valeurs calculées à part en Python, testées des deux côtés).
      Vérifié : iOS — une vraie série de deux parties contre Stockfish (`LabChess960SeriesTests`), PGN
      relus par `Chess960PGNParser` coup pour coup ; Android — `LabChess960SeriesTest` (une partie complète
      jouée par Fairy-Stockfish, puis ouverte dans l'analyse) vert sur l'émulateur, 11 tests JVM.
      **À vérifier sur le Galaxy.**
- **Mécanisme différent, comportement identique** : iOS arbitre avec sa couche `Chess960Game` (prouvée par
  perft) et parle à Stockfish sous `UCI_Chess960` ; Android, comme son écran Chess960, fait arbitrer ET jouer
  Fairy-Stockfish. Fins reconnues des deux côtés : mat, pat, matériel insuffisant, 50 coups, triple
  répétition, abandon et nulle par accord (mêmes seuils), plafond de 400 demi-coups.
- [x] **Corrigé au passage (Android)** : le roque Chess960 s'écrivait « Kxh1 » dans le PGN (le moteur le
      donne « roi prend sa tour ») ; `VariantSan` écrit maintenant O-O / O-O-O, comme iOS.
- [x] **CORRIGÉ le 07/11 (Android)** : à l'écran Chess960 contre l'ordinateur, la surbrillance d'un
      roque tombe sur la case de la TOUR d'origine ; iOS surligne la case du roi (`displaySquares`). Le
      Laboratoire, lui, surligne la case du roi (`Chess960Castling.displaySquares`) : brancher la même
      fonction dans `VariantPlayViewModel`.
- [x] **CORRIGÉ le 07/11 (Android)** : l'aide n'avait pas de section « Laboratoire » (iOS en a une,
      qui parle désormais du Chess960).

## 06/11 (nuit) — Scanner : revue des cases douteuses, deuxième hypothèse, trait deviné — FAIT des deux côtés

- [x] **Revue des cases douteuses** : une case à la fois (les moins sûres d'abord), avec la VIGNETTE de l'image
      d'origine à côté de la lecture, flèches précédente / suivante, la case cernée sur le plateau.
      iOS `ScanReviewSection` ; Android `ScanReviewPanel`. Les cases passées en revue cessent d'être surlignées ;
      une rotation de lecture repart de zéro.
- [x] **Deuxième hypothèse** : sur une case douteuse, on propose les autres classes plausibles du détecteur
      (jusqu'à 2, score ≥ 0,05) ; quand le second avis (gabarits) contredit, sa lecture passe EN PREMIER. Choix
      d'un tap : « C'est bien ça », une alternative, ou « Case vide ». `SquareReading.alternatives` (iOS,
      Android) ; Android ajoute aussi la détection perdante d'une même case (sa NMS est par classe).
- [x] **Trait deviné** : un roi en échec trahit le camp au trait ; si un seul des deux traits donne une position
      légale, c'est lui, sinon les Blancs. `suggestedSideToMove`. L'éditeur fait toujours autorité.
- [x] Tests : iOS `ScanReviewTests` (10) ; Android JVM `ScanCrossCheckTest`, `BoardReaderTest`, et instrumenté
      `ScannerReviewTest` — verts sur Galaxy A16 (SM-A165F). Libellés FR/EN des deux côtés.
- [ ] **À regarder sur appareil** : la mise en page de la revue sur iPhone (iOS vérifié par tests unitaires et
      compilation, pas encore à l'œil sur écran) et sur le Galaxy A16.
- [x] **Gabarits préchargés (07/11)** : le scanner rend ses ≈ 300 gabarits quand l'écran s'ouvre, pendant que
      l'utilisateur choisit son image — la première lecture n'attend plus après eux. iOS : cache des gabarits
      (`TemplateSquareClassifier.prewarm`, `.task` de `ScannerView`), en plus, les lectures suivantes ne les
      refont plus. Android : `ScannerViewModel.init` (modèle + gabarits, en arrière-plan) ; prêts 0,6 s après
      l'ouverture sur Galaxy A16 (`ScannerWarmupTest`).


## 07/11 — Scanner : recevoir une image par « Partager » — FAIT des deux côtés, avec UN écart de plateforme

- [x] **Android** : filtre `ACTION_SEND` `image/*` sur `MainActivity` ; `SharedImage.from(intent)` lit l'image,
      l'app s'ouvre sur l'accueil + le scanner, qui charge l'image (`ScannerViewModel.loadShared`, une seule
      fois par image). Pas de visite guidée par-dessus. Aucune permission : le droit de lecture vient de l'intent.
      Test instrumenté `ScannerShareTest` (3) vert sur Galaxy A16 ; parcours réel vérifié par un `SEND` lancé
      depuis le système sur un `content://` de la galerie.
- [x] **iOS** : extension de partage `ChessLabShare` (nouvelle cible, `ChessLabShare/`) qui dépose l'image dans
      le conteneur de groupe `group.com.chesslab.ChessLab` (`Shared/SharedImageInbox.swift`) ; l'app l'y prend à
      son réveil (`HomeView` pousse le scanner, `ScannerView` charge). Tests `SharedImageInboxTests` (7) ;
      parcours vérifié sur simulateur (image déposée dans le conteneur → lancement → scanner → lecture).
- [x] Aide : une phrase de plus dans la carte « scanner », des deux côtés.
- **Écart ASSUMÉ (plateforme)** : une extension de partage iOS ne peut pas lancer l'app qui la contient.
      L'écran de l'extension dit « Image envoyée à ChessLab — ouvrez ChessLab » et le scanner s'ouvre au
      réveil ; Android ouvre l'app tout seul. Le contournement par la chaîne de répondeurs
      (`UIApplication.open` retrouvé à la main) est tenu pour un risque de refus à la révision : non fait.
- [x] **Côté Apple, fait (07/11)** : identifiant `com.chesslab.ChessLab.Share`, groupe d'app
      `group.com.chesslab.ChessLab` rattaché aux deux identifiants, profils de l'app (régénéré) et de
      l'extension, `ExportOptions.plist` à jour. Archive + export signé vérifiés en local (groupe présent
      dans les droits de l'app et de l'extension) ; `release.sh` n'a PAS été lancé (rien téléversé).
- [x] **Vérifié sur appareil (07/11)** : le partage depuis l'app Photos de l'iPhone3 fonctionne (constaté par
      l'auteur). Il ne reste à regarder que l'extension elle-même sur d'autres sources (Fichiers, Safari).
      développement poussé sur l'iPhone3 le 07/11.

## 07/11 (suite) — Sorties de l'éditeur et du scanner, phrase de rotation, partage plus robuste

- [x] **Écart découvert et PORTÉ** : sur iOS, l'éditeur de position autonome et la confirmation du scanner offrent
      trois sorties (« Jouer cette position », « Analyser cette position », « Départ du Laboratoire ») ; Android
      n'avait que l'analyse. `PositionEditorScreen` (`onPlay`, `onUseAsLabStart`) et `ScannerScreen` les portent ;
      depuis le réglage d'une partie (`forSetup`), un seul bouton « Utiliser cette position », comme `Exit.picker`
      d'iOS. Boutons grisés tant que la position est illégale. Test instrumenté `EditorExitsTest` (4).
- **Écart MINEUR conservé** : « Jouer » ouvre le réglage d'une partie pré-rempli de la position
      (`Route.NewGame(startFen)`, comme partout ailleurs sur Android) ; iOS lance la partie directement avec les
      derniers réglages.
- [x] iOS : la phrase « Lecture pivotée de N° … » de la confirmation du scanner passait en français dans
      l'interface anglaise (interpolation non traduite, depuis la 1.0.1) ; elle est dans le catalogue. Android
      l'avait déjà (`scan_rotation_hint`).
- [x] iOS, partage : l'image n'est retirée de la boîte qu'une fois CHARGÉE (`SharedImageInbox.peek`/`discard`), et
      l'accueil la rend au scanner si la pile se vide avant. Cause : sur simulateur, 2 lancements à froid sur ~17 ont
      montré l'accueil au lieu du scanner, l'image consommée puis perdue ; non reproduit depuis, cause exacte non
      établie. 9 lancements d'affilée corrects après le correctif.
- [ ] **À regarder sur appareil** : les trois boutons de sortie sur le Galaxy A16 (testés, pas vus à l'écran).

## 07/11 (suite) — Alignement d'Android sur ce fichier : ce qui est fait, ce qui reste

- [x] **Corrigés dans ce passage** (code, tests, et vérifiés quand c'est visible) : déduction capture / photo d'écran ;
      surbrillance du roque Chess960 contre l'ordinateur (`VariantPlayViewModel.marksFor` / `displayLan`, pour le coup
      joué, le coup de l'ordinateur et les flèches d'indice) ; section « Laboratoire » de l'aide ; photo de l'auteur ;
      sorties jouer / analyser / Laboratoire de l'éditeur. 59 tests instrumentés ciblés + JVM verts sur Galaxy A16.
- [ ] **Roque Chess960 : à regarder sur appareil** — aucune position de départ Chess960 n'autorise un roque au premier
      coup, donc pas de test de bout en bout ; `Chess960Castling.displaySquares` est testé, le câblage non.
- [x] **Retour de Ron (« Reprendre ici » introuvable avec pendule) : DÉJÀ LIVRÉ des deux côtés** (`80e1aa2`, 28/10 :
      « Analyser ici » avec pendule, phrase de fin de partie ; `1e016d1` : version en bas des Réglages), donc dans la 2.1.
      Constat, rien à faire ; case cochée le 23/12/2026.
- **Reste ouvert, et pourquoi** — aucun de ces points n'est du code à porter :
      · contrôles VISUELS sur appareil (une quarantaine de cases « à vérifier sur le Galaxy ») : seul l'œil de
        l'auteur les coche ;
      · écarts de PLATEFORME ou décisions : extension de partage (iOS ne peut pas lancer l'app), invitation d'avis,
        précharge des puzzles, pas de notification, pas de tâche de fond, détection de rectangles de Vision ;
      · **C2 — grands titres** (iOS seulement) : change l'ossature de tous les écrans Android (`LargeTopAppBar`) ;
        décision de design à prendre avant, pas à la volée.
      (La publication Play du binaire intermédiaire, versionCode 33, est réglée : la 2.3 est en production.)
  (23/12/2026 : remplacé par « État au 23/12/2026 » en tête de fichier.)

- [x] **CORRIGÉ le 07/11 — `PuzzleCollectionTest.aCollectionCanBeImportedPracticedWorkedAsAProgrammeAndDeleted`**
      (échouait déjà avant la session). Cause : dans la feuille d'import de puzzles, l'en-tête (titre et « Fermer »)
      faisait partie du contenu qui défile ; en descendant vers « Importer le texte » ou vers le bilan, « Fermer » sortait
      de l'écran (position négative) et un tap à sa place ne fermait rien. Un VRAI défaut de l'app sur téléphone, pas
      seulement du test : l'en-tête est maintenant fixe, seul le contenu défile — comme iOS, dont « Fermer » est dans la
      barre. 5 tests verts (`PuzzleCollectionTest`, `PuzzleDeviceFlowTest`).

## Notation des coups : « Automatique » (14/11/2026)

Fait des deux côtés : pastille « Automatique » par défaut, notation = langue de l'interface, choix explicite mémorisé.
- [x] Code et tests JVM (`SanFormatterTest`).
- [ ] À vérifier SUR APPAREIL (Galaxy) : Réglages › Notation, tuile « Automatique » active par défaut ; choisir « Allemande »,
  quitter l'app, la rouvrir (choix gardé) ; revenir à « Automatique » après un changement de langue.
      *26/12/2026, Galaxy : « Automatique » active par défaut, « Allemande » choisie puis GARDÉE après fermeture forcée et relance. Le retour à « Automatique » après un changement de langue n'a pas été fait à la main. DÉFAUT trouvé et corrigé : la tuile « Automatique » montrait l'exemple du choix en cours — voir la passe du 26/12 en fin de fichier.*
- Forme : six tuiles en 3 × 2 sur Android, pastilles qui se replient (`FlowLayout`) sur iOS — écart de forme déjà assumé.

## Ergonomie 2.3 (14/11/2026) — à vérifier SUR APPAREIL (Galaxy)
- [x] Barre de jeu : « ½ Nulle » en pastille (Jouer) — vu sur Galaxy A16 le 14/11 ; variantes et Deux joueurs non revus.
- [x] Accueil en deux étages (4 grandes tuiles + « Plus ») : vu sur Galaxy A16 le 14/11 ; tablette non revue.
- [x] Réglages : vignettes des thèmes et des jeux de pièces, tuile « Automatique » de la notation active par défaut — vu sur Galaxy A16 le 14/11.
- [ ] Analyser : un fichier de plusieurs parties part dans la bibliothèque, un fichier d'une partie s'ouvre en analyse.
- [x] Aide : bloc « Nouveautés 2.3 » en tête.
      SANS OBJET (23/12/2026) : depuis le 22/12, le bloc « Nouveautés » de l'Aide ne garde que la version courante, des deux côtés.

## Contre la montre (17/11/2026)

Série de puzzles chronométrée : 3 minutes, 3 erreurs au plus, difficulté qui monte de 30 points par réussite (départ
à la cote − 400, jamais sous 600), puzzles de 1 ou 2 coups à trouver, un seul essai, pas d'indice. Ni la cote, ni la
répétition espacée, ni « Ratés » ne sont touchés (décision du 17/11) ; les ratés sont au bilan, avec leur solution et
« Analyser ». Carte pleine largeur sous les quatre tuiles de Puzzles. Mêmes mots dans les cinq langues.
- [x] Code des deux côtés (`PuzzleRush.swift`/`PuzzleRushViewModel.swift`/`PuzzleRushView.swift` ↔
      `PuzzleRush.kt`/`PuzzleRushViewModel.kt`/`PuzzleRushScreen.kt`). Tests : iOS `PuzzleRushRunTests` + tirage et
      parcours dans `PuzzleSessionDrawerTests`, `PuzzleRushUITests` (2) ; Android `PuzzleRushTest` JVM (8) et
      instrumenté (émulateur ET Galaxy A16 : vert, lot prêt en 2,1 s).
- [ ] **À vérifier sur le Galaxy : l'ASPECT** (règle, chrono, pause voilée, bilan). Captures prises SUR le Galaxy le
      17/11 (carte, règle, série, bilan) : lisibles ; le chrono s'y écrivait « 0 : 14 » (police à chasse fixe) —
      corrigé en chiffres de largeur fixe, « 0:20 » revu sur l'appareil. Reste le coup d'œil de l'auteur.
- **Écart de PLATEFORME assumé** : le record suit les réglages par iCloud sur iOS ; il reste sur l'appareil Android.
- **Écart TECHNIQUE, sans effet visible sauf une roue** : iOS tire chaque puzzle dans sa base ; Android lit la
  bibliothèque en flux et tire donc un LOT au moment de la règle (une passe, ≈ 2 s sur le Galaxy) — « Commencer »
  montre une roue pendant ce temps.
- [ ] **Écart relevé, pas propre à ce mode** : un coup faux est rejoué en rouge (aller-retour) sur le plateau iOS,
      dans les puzzles comme ici ; Android ne l'anime pas (croix, coup juste fléché, vibration). À porter avec
      l'écran de puzzle, en même temps.

## Partie à l'aveugle (17/11/2026)

UNE seule porte (décision du 17/11/2026, la carte d'accueil est retirée) : la section « À l'aveugle » du réglage
« Contre l'ordinateur », juste sous l'adversaire, repliée sur l'interrupteur « Jouer à l'aveugle » ; allumée, quatre tuiles
illustrées (le dernier niveau choisi revient). Quatre niveaux du mail aux
testeurs : Cases occupées (disques À LA COULEUR), Pièces adverses cachées, Vos pièces cachées, Tout caché. Coupés à
l'aveugle : points de coups légaux, indice, alerte de gaffe, barre d'évaluation, anneau d'échec d'un roi caché. Toute
case se sélectionne (refuser dirait ce qu'elle contient) ; coup impossible → « Coup impossible ». Dernier coup adverse
en gros, « Coup d'œil » maintenu et compté (gardé dans la sauvegarde), voix éteinte par défaut, pièces de retour à la
fin, bilan « À l'aveugle · niveau · N coups d'œil », étiquette « À l'aveugle » en bibliothèque. Mêmes mots en cinq langues.
- [x] Code des deux côtés (`Blindfold.swift`, `ChessBoardView` `pieceMask`, `PlayViewModel`, `PlayView`, `NewGameSetupView`,
      `HomeView` ↔ `Blindfold.kt`, `BoardView` `pieceMask`, `PlayViewModel.kt`, `PlayScreen.kt`, `NewGameScreen.kt`,
      `HomeScreen.kt`). Tests : iOS `BlindfoldTests` (10), `BlindfoldUITests` (simulateur, iPhone XS iOS 18, iPhone 11
      iOS 26), `WideLowDashboardUITests` (la carte tient sans défiler) ; Android `BlindfoldTest` JVM (5) et instrumenté
      (Galaxy A16 et émulateur).
- [ ] **À vérifier sur appareil, par l'oreille : la VOIX** (aucun test automatique ne l'écoute ; Android : selon les
      voix installées sur le téléphone). iPhone3, 19/11/2026 : muette en mode Silencieux (session ambiante) → la voix
      passe en lecture de paroles le temps de parler ; ENTENDUE ensuite. Elle dit le coup seul, sans le nom de
      l'adversaire (retour du même jour, porté). Android : sortie multimédia rendue explicite (le silencieux ne la coupe
      pas) — reste à l'écouter sur le Galaxy.
- [x] **Choix de la voix** (19/11/2026, « on peut avoir d'autres voix comme une voix féminine ? ») : voix allumée, un
      menu à côté de l'interrupteur — « Voix du système », puis les voix INSTALLÉES dans la langue de l'app ; en choisir
      une la fait entendre (« Cavalier f3 »). Choix propre à l'appareil (préférences locales, jamais iCloud) ; une voix
      disparue ou d'une autre langue retombe sur celle du système. Tests : iOS `BlindfoldVoiceChoiceTests` +
      `BlindfoldUITests` ; Android `BlindfoldTest` JVM + instrumenté (émulateur).
      **Écart ASSUMÉ** : iOS montre le nom et le sexe (« Amélie — Féminine · Canada · Améliorée ») ; Android ne les
      donne pas (codes techniques) → « Voix 1, Voix 2… » (+ région si plusieurs), qu'on reconnaît en les écoutant ; les
      voix qui demandent le réseau sont écartées. [ ] Galaxy : voir quelles voix Samsung/Google propose.
- [ ] **À vérifier sur le Galaxy : l'aspect du réglage** (captures prises de la partie et du « Coup impossible » : lisibles).
- **Écart TECHNIQUE, sans effet visible** : Android garde niveau, voix et coups d'œil de la partie en cours dans la
  colonne `settings_json` de la sauvegarde (aucune migration) ; iOS dans `PlayGameAutosave`.
- **Écart relevé, déjà présent** : les libellés VoiceOver des cases sont en français en dur sur iOS (« Case e4, vide »),
  traduits sur Android — non propre à ce mode.

## Visualisation, lot 1 (18/11/2026)

Porté à l'identique d'iOS : marches « Les cases » (couleur, trouver, nommer) et « Les lignes » (même diagonale,
croisements, trajets du cavalier), mêmes leurres, mêmes clés de reprise, même retour des erreurs (deux réussites pour
sortir de « À revoir »), mêmes réglages (marches, longueur 10 / 20 / 1 minute, vu des Noirs, chrono 10 s / 5 s), même
bilan. Tuile dans « Plus », trois colonnes, icône au-dessus du nom ; « Plus » remis dans l'ordre d'iOS (Variantes avant
Laboratoire). Le plateau Android a gagné `showCoordinates`. Différence de forme seulement : réglages et statistiques
en préférences texte (iOS : JSON dans UserDefaults). Depuis le 18/11 au soir, iOS les synchronise par iCloud
(magasin clé-valeur) quand la synchro est activée ; Android non — écart ASSUMÉ (pas d'iCloud côté Android, CLAUDE.md).

- [x] JVM : `VisualizationTest` (9) ; instrumenté : `VisualizationTest` vert sur l'ÉMULATEUR (le Galaxy était débranché).
- [ ] **À vérifier sur le Galaxy** : le parcours instrumenté, l'aspect de « Plus » à trois colonnes (police agrandie du
      Galaxy : « Visualisation » doit tenir dans un tiers), et un plateau « Touchez… » au doigt.
      *26/12/2026, Galaxy : « Plus » tient à trois colonnes, « Visualisation » entière dans son tiers (et « Visualização » en portugais) ; le parcours instrumenté passe dans les batteries du jour. Reste le plateau « Touchez… » au doigt.*
- [x] **Lot 2 (marches 3 et 4)** porté le même jour : mêmes exercices, même équilibre des réponses, pièces en images
      (noires cernées de clair, silhouette teintée derrière la pièce comme le contour d'iOS). JVM `VisualizationTest`
      (13), instrumenté 2/2 sur l'ÉMULATEUR. Même vérification Galaxy à faire que ci-dessus.
- [x] **Finitions et lot 3 (marche 5 « Calculer »)** portés le même jour : pastilles, couleurs par marche, chrono en
      mots qui grandit avec la marche, « Durée » + 2 minutes, retour vers les réglages, mémoriser/cacher/jouer sur
      plateau vide. JVM `VisualizationTest` (19), instrumenté 3/3 sur l'ÉMULATEUR. Galaxy toujours à vérifier : la
      bibliothèque de puzzles (gros fichier) se charge au lancement d'une série avec la marche 5 — en mesurer le temps.
- [x] **18/11 (nuit)**, portés le même jour : pourcentage des marches sur les 50 DERNIÈRES questions (quatrième bloc
      « marche=1101… » dans le texte des statistiques, l'ancien format se relit) ; plateau de la marche 5 en pleine
      place et de taille FIXE quand on cache (bouton gardé invisible, énoncé sur deux lignes en `autoSize`) ; plus de
      bouton « Arrêter » (la flèche suffit) ; entrée « Visualisation » dans l'aide (cinq langues). JVM 20/20,
      instrumenté 3/3 sur l'ÉMULATEUR, vérifiant aussi que les bornes du plateau ne bougent pas.
- [ ] **Galaxy** : en plus de ce qui précède, la marche 5 au doigt (deux lignes d'énoncé en police agrandie : le texte
      doit rapetisser, pas se couper).

## Coups à la voix (19/11/2026) — iOS FAIT, Android PORTÉ SAUF L'ÉCOUTE DU MICRO

Décisions de l'utilisateur : réglage « Coups à la voix » dans la carte « Partie » de Nouvelle partie (contre
l'ordinateur, avec ou sans aveugle) ; le micro ÉCOUTE SEUL à mon tour ; le coup
compris est JOUÉ DIRECTEMENT et s'affiche À L'ÉCRAN (pas de voix pour mon coup) ; « annule » (et ses pendants) le
reprend ; coup impossible, phrase incomprise ou ambiguë DITS à voix haute ; une conversation est ignorée ; CINQ
langues d'emblée ; reconnaissance SUR L'APPAREIL seulement, aucun son gardé. iOS 18-25 : même fonction, note
« Reconnaissance plus précise à partir d'iOS 26 ». Ajout du 19/11 (après lecture des Règles FIDE, annexe D.2.1 :
l'adversaire RÉPÈTE le coup annoncé) : À L'AVEUGLE, voix allumée, l'app répète à voix haute le coup dicté ; ailleurs
le retour reste à l'écran. La voix met le coup de l'ordinateur À LA SUITE au lieu de couper la phrase en cours.
L'alphabet FIDE (Anna, Bella…) a été écarté par l'utilisateur. Toujours le 19/11 : le bouton pause est REMPLACÉ par
un interrupteur « Micro » dans la barre au-dessus du plateau — coupé, le micro est LIBÉRÉ (« Micro coupé : jouez sur
le plateau »), une phrase en retard ne joue rien, et l'état voyage avec la partie en cours (`voiceMicOff` de
l'autosauvegarde, absent = allumé). Le plateau joue toujours, micro allumé ou non (dit dans l'aide).

iOS : `VoiceMoveParser` (cinq vocabulaires), `VoiceMoveListener` (découpe des phrases au niveau sonore, puis
transcripteur d'iOS 26 ou reconnaissance classique avec indices), `PlayViewModel.handleVoice`, barre et message dans
`PlayView`, ligne dans `NewGameSetupView`, aide « Jouer à la voix », politique de confidentialité (« Le micro »).
Tests : `VoiceMoveParserTests` (+ 51 essais réels rejoués), `VoiceMoveParserLanguagesTests`, `VoiceMovesGameTests`,
`VoiceMovesUITests`.

- [x] `VoiceMoveParser.kt` : les CINQ vocabulaires et l'alphabet radio, portés à l'identique ; même rejeu des 51
      essais de l'iPhone, mêmes chiffres (48/48/47/48/47, 49 avec au moins une) ; tests des langues portés.
- [x] La partie, SANS le micro : `voiceMoves` (réglages, magasin, autosauvegarde avec `voiceMicOff`),
      `VoiceMoves.decide` (pur, testé sur la JVM) et `PlayViewModel.handleVoice` (coup joué, promotion, « annule »,
      coup impossible / incompris / ambigu dits, répétition à l'aveugle voix allumée), interrupteur « Micro »
      (`setVoiceMic`), coup de l'ordinateur À LA SUITE dans la voix (`QUEUE_ADD`). Vérifié par `VoiceMovesGameTest`
      (instrumenté, 8 cas, émulateur).
- [x] Ligne « Coups à la voix » de Nouvelle partie (testTag `voix-coups`, note `voix-coups-note`), barre au-dessus du
      plateau (`voix-barre`, interrupteur `voix-micro`), message en haut du plateau (`voix-message`), aide « Jouer à la
      voix » (cinq langues, sans la phrase sur iOS 26), `RECORD_AUDIO` + `<queries>` du service de reconnaissance
      dans le manifeste PRINCIPAL (toujours PAS `INTERNET`), politique de confidentialité (Android dans « Le micro »).
      `VoiceMovesRowTest` vert sur l'émulateur.
- [x] `UtteranceDetector.kt` : la découpe des phrases au niveau sonore, mêmes seuils qu'iOS, testée sur des sons
      fabriqués.
- [x] Disponibilité (`VoiceRecognizers.availability`) : sous Android 12, ou sans reconnaissance sur l'appareil dans la
      langue, la ligne est GRISÉE et dit pourquoi — comme l'iPhone (l'écart « la ligne n'apparaît pas » proposé plus tôt
      est abandonné au profit de la parité). Le modèle manquant ne se demande au système qu'en ALLUMANT la fonction :
      sa fenêtre de téléchargement passait par-dessus l'app à chaque ouverture de Nouvelle partie (11 tests
      d'interface tombés le 19/11 avant correction).
- [ ] **Mesure sur le Galaxy** (écran « Mesure dictée » de la version de test) — prévue le 19/11 au soir, relevée par
      `tools/mesure-dictee-galaxy.sh` (rapport : chaque reconnaissance rejouée, face aux chiffres de l'iPhone).
- [x] **Aide « Nouveautés 2.4 »** (iOS, 20/11/2026, build 26) : bloc ajouté dans l'Aide iOS (coups à la voix, à l'aveugle, Visualisation, Contre la montre, Nouvelle partie, iCloud) ; le bloc 2.3 y devient « Nouveautés 2.3 ». PAS de pendant Android tant qu'Android n'a pas de version 2.4 : à écrire alors (`help_news24_*`, cinq langues), SANS la voix tant que l'écoute n'est pas branchée et SANS iCloud (hors périmètre).
      SANS OBJET (23/12/2026) : depuis le 22/12, le bloc « Nouveautés » de l'Aide ne garde que la version courante, des deux côtés.
- [ ] **Ligne ORANGE « reconnaissance peut-être pas optimale » + conseil « e quatre »** (iOS, 20/11/2026, demande de
      l'utilisateur) : sous « Coups à la voix » de Nouvelle partie, quand la reconnaissance est la classique d'AVANT
      iOS 26 (`Availability.available(precise: false)` ; iPhone XS : la colonne e se confond avec c ou a) ; l'aide dit
      aussi de dire des coups COURTS. Pas de pendant Android tant que la mesure du Galaxy n'a pas dit si la
      reconnaissance de son pack de langue a le même défaut ; si oui : même ligne orange (`voice_note_*`), même phrase
      dans l'aide (cinq langues).
- [~] **L'écoute** (21/11/2026, `VoiceMoveListener.kt`, pendant de `VoiceMoveListener.swift`) : ÉCRITE et branchée dans
      `PlayScreen` (démarre quand la partie, « Coups à la voix » et l'interrupteur « Micro » sont allumés et l'app au
      premier plan ; coupé, le micro est libéré ; se tait pendant que la voix parle). `AudioRecord` 16 kHz →
      `UtteranceDetector` → chaque phrase donnée au reconnaisseur SUR L'APPAREIL par `EXTRA_AUDIO_SOURCE` (tube) avec
      `EXTRA_BIASING_STRINGS` (les coups légaux) → `handleVoice` ; essai anticipé branché (`onPause` →
      `voiceIsDecisive` → `claim`), une seule reconnaissance à la fois. Journal `ChessLabVoix` (versions debug).
      **ÉCART assumé** : Android 13 minimum (`EXTRA_AUDIO_SOURCE`) ; sous Android 12 la ligne est grisée et le dit.
      **VÉRIFIÉE sur le Galaxy A16 (Android 16), 21/11/2026** : « pion e4 » et « cavalier f3 » se jouent. DEUX
      particularités de ce reconnaisseur, trouvées au journal (`ChessLabVoix`) : (1) le résultat FINAL arrive
      toujours VIDE (paquet sans clé), seuls les résultats PARTIELS portent le texte → on lit le dernier partiel
      (`EXTRA_PARTIAL_RESULTS`) ; (2) la source `VOICE_RECOGNITION` du Galaxy est très basse (crête de la voix à
      −32…−37 dB) → chaque phrase est AMPLIFIÉE (crête ramenée vers −3 dB, gain borné à +30 dB) avant d'être donnée au
      reconnaisseur. Il entend « pion e4 » comme « description E4 » / « pions E4 » (le parseur s'en sort : la case suffit).
      [ ] Reste à mesurer : la fiabilité sur une série de coups (la mesure de dictée de la 2.3), le biais des indices
      (`EXTRA_BIASING_STRINGS`, gardé), la ligne orange iOS 18 (sans objet ici). Tests JVM verts, instrumentés voix (9)
      verts sur émulateur (qui n'a pas de reconnaissance sur l'appareil : le micro y reste « indisponible »).
- [~] **Hésitation de la reconnaissance : vote entre alternatives + « premier ou deuxième »** (iOS, 21/11/2026, essais
      sur iPhone 11, iPhone3 et iPhone XS) : `VoiceMoveParser.resolve(transcripts:)` ne prend plus la PREMIÈRE
      alternative qui donne un coup légal (« e3 » dit, entendu `["A3","E3"]`, jouait a3) ; le coup que le plus
      d'alternatives désignent l'emporte, et à égalité `Outcome.Conflicting` : rien ne se joue, l'app DIT « pion en a 3 ou
      pion en e 3 ? Dites premier ou deuxième. » et la réponse (`VoiceMoveParser.choice`, cinq langues, valable 20 s)
      joue le coup. PORTÉ en Kotlin (`VoiceMoveParser.kt`, `VoiceMoves.kt`, `PlayViewModel.handleVoice`, chaîne
      `voice_conflict` ×5) ; tests JVM verts (VoiceMoveParserTest 24, VoiceMovesTest 13). RESTE : vérifier SUR LE GALAXY
      que la question se dit et que « deuxième » joue (jamais vu sur appareil).
- [~] **Accueil allégé et « mise de côté » retirée** (iOS, 21/11/2026, retours de l'utilisateur : « l'affichage est un peu
      chargé avec les 4 box au-dessus des modes », puis « je comprends pas à quoi sert "partie mise de côté" : quand je
      clique ça va alternativement sur la partie en cours ou sur une partie à l'aveugle ») : la mise de côté (une AUTRE
      partie venue d'un autre appareil laissait la nôtre de côté, la bande d'accueil ÉCHANGEAIT les deux à chaque tap)
      est supprimée de bout en bout — `SyncedAutosave` (la partie plus récente venue d'ailleurs REMPLACE la locale, au
      prix de la nôtre qui n'est plus gardée ; un fichier de côté laissé par une version précédente est effacé à la
      lecture), bande, section de la barre latérale iPad, aide (cinq langues). « 1 position de votre répertoire à
      revoir » n'est plus une carte mais une LIGNE dans la « Séance du jour » (l'ouvrir acquitte l'invitation, la
      position étant déjà dans les révisions de la séance). Android : la ligne du répertoire est PORTÉE
      (`DailySessionCard(repertoireExits)`, `HomeScreen.kt`) ; la mise de côté n'a jamais existé côté Android
      (iCloud, écart assumé), rien à retirer. RESTE : vérifier le rendu SUR LE GALAXY (jamais vu).
- **Écarts iOS sans pendant Android** (21/11/2026) : (1) le transcripteur d'iOS 26 n'est utilisable que si
      `SpeechTranscriber.isAvailable` (iPhone 11 : faux, statut `unsupported`) — `VoiceRecognizers.transcriberIsUsable` ;
      (2) langue réservée (`AssetInventory.reserve`) avant le téléchargement de son modèle ; (3) message « Indisponible »
      qui dit de dictée une phrase dans Notes pour télécharger le modèle de la langue, et ligne orange réécrite « Sur cet
      appareil… » (plus « Sous iOS 18… »). Rien de tout cela n'existe côté Android (autre moteur) ; le message
      « indisponible » Android devra dire de même où télécharger le pack de langue de la reconnaissance.
- [x] **Puzzles : « Analyser cette position » sous le verdict** (21/11/2026, retour de Nils sur le build 29 : « on voit la
      solution sans savoir pourquoi ») — iOS `PuzzleSolveView.onAnalyzePosition`, Android `ResultCard(analyzeFen,
      onAnalyzePosition)` + routes `Puzzles` et `Woodpecker` ; la position du puzzle part vers l'analyse (moteur
      allumé), EMPILÉE : le retour ramène au puzzle, verdict compris. Libellé réutilisé (« Analyser cette position »),
      clé `puzzle_analyze_position` ×5. Testé : iOS `WoodpeckerUITests.testAnalyzeFromTheVerdictThenBackToThePuzzle`
      (simulateur, iPhone SE vérifié à l'œil), Android `PuzzleDeviceFlowTest.leVerdictProposeDAnalyserLaPositionDuPuzzle`
      (émulateur). VÉRIFIÉ SUR LE GALAXY le 21/11/2026 (bouton, ouverture de l'analyse, retour au même puzzle).
- [x] **Visite « Nouveautés 2.4 » et annonce du coup adverse à l'aveugle** (21/11/2026) : la visite (cinq étapes, `WHATS_NEW_ID`
      = "2.4", chaînes ×5) se rejoue depuis l'Aide ; en partie à l'aveugle, l'app annonce le coup de l'ordinateur après le
      sien (c'était du code mort dans `recordAndContinue`, déplacé dans la branche du moteur). VÉRIFIÉS SUR LE GALAXY le
      21/11/2026 par l'utilisateur. RESTE sur le Galaxy : la voix (niveau du micro, « premier ou deuxième ») et la ligne
      du répertoire dans la Séance du jour.
- [ ] **Voix Android : le roque DÉFORMÉ** (21/11/2026, essai sur le Galaxy) : « petit roque » est reconnu « potiro » par le
      Samsung, que ni liste ni synonymes n'attrapaient — l'utilisateur répétait. Filet `Vocabulary.fuzzyShortCastle` /
      `fuzzyLongCastle` (français seulement, lu sur les mots collés, sans effet si le roque est illégal) + tests. Même
      essai : l'ambiguïté « premier ou deuxième » n'a pas été produite ; 2 « erreur 7 » (rien compris, côté moteur) et des
      « d » entendus « des » (déjà reconnus). iOS : pas de pendant tant qu'Apple ne déforme pas le roque de même. RESTE :
      retester « petit roque » et l'ambiguïté sur le Galaxy.
- [ ] **Voix : l'écran reste allumé tant que le micro écoute** (21/11/2026, demande de l'utilisateur : un coup dit est un
      coup comme un autre) : iOS `PlayView.voiceIdleGuard` (`IdleTimerGuard`, pris au démarrage de l'écoute, rendu à son
      arrêt : fin de partie, micro coupé, arrière-plan, sortie de l'écran) ; Android `PlayScreen` (`keepScreenOn` dans le
      même `DisposableEffect` que l'écoute). RESTE : vérifier SUR APPAREIL que l'écran ne s'éteint plus en partie à la
      voix, et qu'il se rendormt après la partie.
- [x] **Voix Android : « OK 4 » lu comme e4** (21/11/2026, Samsung) : « ok », « okay » ajoutés au vocabulaire des colonnes
      (`VoiceMoveParser`). Déformation propre au moteur Samsung : pas de pendant iOS (tant qu'Apple ne l'écrit pas ainsi).
      Resterait non corrigé : « e4 » entendu « à 4 » (= a4 légal aussi, rien à départager).
- [x] **Voix : le filet « pièce rattrapée par la case » est RETIRÉ d'Android** (22/11/2026, décision de l'utilisateur) : il
      jouait l'unique coup de pièce menant à la case quand la pièce entendue ne pouvait pas y aller (« pions B5 » → fou b5).
      Les deux apps refusent désormais pareil (« impossible ») : pièce mal entendue = on redit. Test retiré aussi ; le
      cas « une lettre qui rime est rattrapée quand un seul coup convient » (la LETTRE, pas la pièce) est inchangé.
- [ ] **Voix Android : pré-tampon de la détection porté de 0,3 s à 0,6 s** (`UtteranceDetector.PRE_ROLL_SECONDS`, 21/11/2026) :
      Samsung rendait `F3` pour « cavalier F3 » (mot de la pièce perdu) et une dizaine d'« erreur 7 » ; après le
      changement, sur le Galaxy : « cavalier F3 » ×3, « fou B5 », « tour à huit » tous reconnus AVEC leur pièce, zéro
      erreur (petit échantillon, conditions différentes). iOS garde 0,3 s (`preRollSeconds`) : à ne changer que si un
      essai sur iPhone montre le même mot de pièce perdu. RESTE : confirmer sur plus de phrases.
- [ ] **Voix Android en italien** (21/11/2026, essai sur le Galaxy) : « arrocco corto » entendu « a Rocco corto », « Rocco
      corto », « a poco corto », « corto » → ajoutés au vocabulaire (`VoiceMoveParser.italian`), ainsi que « alfierebbe 5 » /
      « fierebbe 5 » (= alfiere b5) et « ben » = b ; test `italien entendu par le Galaxy`. Italien : e4, cavallo f3 passaient.
      Allemand : micro ouvert en de-DE mais l'accent de l'utilisateur ne permet pas de juger — la voix en allemand, en
      espagnol et en italien reste À VÉRIFIER PAR UN LOCUTEUR NATIF (avec la relecture des textes). Anglais : « e four »,
      « undo » reconnus ; « bishop b five » → « We shove a B5 » (case juste, pièce perdue : refusé, on redit).
- [ ] **Banc de voix SYNTHÉTIQUES et formes apprises** (21/11/2026, `tools/voix-synthese/`, iOS + Android) : `generer.py` fait lire
      chaque coup, dans les cinq langues, par plusieurs voix du Mac ; `VoiceSynthBatchActivity` (Android, debug) et
      `VoiceSynthBench` (iOS, DEBUG, argument `-synthBench`) les font passer par la reconnaissance de l'appareil, avec les
      indices du jeu ; `SynthEvalTest` / `SynthEvalTests` jugent avec le lecteur de coups. Les voix « multilingues » du Mac
      (Flo, Reed, Shelley…) parlent avec un accent d'anglophone : bon substitut d'un locuteur non natif. Les chiffres
      absolus sont optimistes OU pessimistes selon la voix (Jacques, robotique, est très mal compris) : seul compte ce que
      les moteurs ÉCRIVENT. Formes ajoutées aux DEUX lecteurs (mêmes mots, iOS et Android) quand elles revenaient sur les deux
      plateformes avec plusieurs voix : en « rotates », « castles queen size », « i do » ; de « Rockade », « Tom » (Turm),
      « definiert » (d vier), « die vier » ; it « Citroën » (c tre), « Marocco corto » ; fr « Détroit » (d trois),
      « les quatre », « plus » (pion) ; es « zorro » (torre), « centro » (c tres), « entró que cortó ». Avant/après sur les
      MÊMES enregistrements (biaisé) : Android de 45→52, en 55→59, it 53→58, fr 17→23 ; iOS de 36→51, en 43→51, it 45→54, fr 23→33.
      Android espagnol : paquet de langue non installé sur le Galaxy (erreur 13) — rien mesuré. SÉRIE AVEC VARIANTES (6 voix × 2 vitesses, 1 440 enregistrements par
      plateforme, NON utilisée pour choisir les formes), score avant → après les corrections : Android de 95→113, en 173→180,
      es 99→111, fr 56→68, it 140→182 ; iOS de 95→122, en 147→156, es 112→137, fr 75→101, it 135→153 (sur 288 chacun). Les voix
      naturelles (Anna, Daniel, Alice) font 70-90 %, les voix à accent d'anglophone 15-45 %. RESTE : l'essai à la voix réelle
      (un natif) ; outillage : voir `tools/voix-synthese/`.
- [ ] Avant publication : formulaire « Sécurité des données » de Play — audio traité SUR L'APPAREIL seulement (non
      collecté au sens de Google) ; vérifier la ligne « Coups à la voix » sur le Galaxy (Android 15).

## Dette de la 2.4 soldée — 22/11/2026

- [ ] **Annonce des prises de pion : la colonne de départ est dite** (retour de Nils, 21/11) : « pion e prend en d 5 » au
      lieu de « pion prend en d 5 », comme « tour h prend en e 1 » (`MoveNarration.swift` / `MoveNarration.kt`, mêmes mots
      dans les cinq langues, le gabarit « %@ prend en %@ » reçoit « pion e »). Tests : iOS `MoveNarrationTests`, Android
      `MoveNarrationTest` (instrumenté, 9/9 VERT sur le Galaxy A16 le 22/11). Suites complètes le même jour : iOS 1 492
      tests verts, Android JVM 742 verts ; `VoiceMovesGameTest` 8/8 sur le Galaxy.
- [ ] **Voix, écran allumé et vocabulaire côté iOS** : DÉJÀ dans le code (commits f6b47a67, aab95779, bb6e8c8b), pas dans
      le build 32 : partiront avec la 2.4.1. RESTE : vérifier SUR APPAREIL que l'écran ne s'éteint plus en partie à la voix.
- [ ] **Relecture native de/es/it : toujours PAS FAITE** (aucun locuteur natif sous la main) ; voir le premier point de ce fichier.
- [x] **Captures Play refaites** (22/11/2026) : 105 images, cinq langues × téléphone (Galaxy A16) / tablette 7" / tablette 10"
      (`tools/captures-play.py`), dans `app/src/main/play/listings/*/graphics/` ; elles montrent l'accueil allégé, la séance
      du jour, « Nouvelle partie » refondue (avec « Mosse a voce ») et Visualisation. PUBLIÉES sur Play le 22/11/2026 (`publishListing`, édition validée, sur ordre de l'utilisateur).
- [ ] **Galaxy A16** : retest À L'ORAL de la voix (parole réelle) et de l'écran qui reste allumé en partie à la voix.

## Retour de Mohammed, étape 1 — 01/12/2026

- [ ] **Camp du joueur dans une partie importée, reprise d'un puzzle raté, jauge de maîtrise** : portés des deux côtés
      (`PlayerIdentity`, `ColorQuestionSheet`, `PuzzleRetryQueue`, `PuzzleMastery`). Tests JVM + instrumentés VERTS sur
      l'émulateur (20/20) ; RESTE à vérifier SUR APPAREIL (Galaxy A16) : la feuille « Qui étiez-vous ? » après l'analyse
      d'une partie importée, la pastille « À revoir » et les trois points en séance.
- [ ] **Partager une partie (PGN) vers ChessLab** : Android par filtres d'intent (texte, `application/x-chess-pgn`,
      ouverture d'un .pgn) ; iOS par l'extension « Partager ». Écart de plateforme, comme pour l'image : l'extension iOS ne
      peut pas lancer l'app, l'écran dit d'ouvrir ChessLab ; Android y passe tout seul. À essayer pour de vrai : depuis
      Lichess / Chess.com (texte), depuis Fichiers (.pgn) sur iPhone ; depuis Fichiers et Chrome sur Galaxy.
- [x] **Écart ouvert** : sur Android, la file de reprise suit la file tirée d'avance (elle boucle) : le puzzle raté revient
      avant le bouclage au plus tard ; iOS, qui tire un puzzle à la fois, le rend à la limite de la série. Même règle de
      fond (quatre positions, une seule reprise), mécanique différente.
      SOLDÉ le 23/12/2026 : voir « Série de puzzles : Android aligné sur iOS » en fin de fichier.
- [x] **Étapes 2 et 3 du plan, NON commencées** : import en ligne Lichess puis Chess.com (permission INTERNET, formulaires
      des boutiques, ~30 libellés « hors ligne » à reformuler) ; écran « Mes erreurs ».
      FAITES le 02/12/2026 (section suivante), publiées depuis ; case cochée le 23/12/2026.

## Retour de Mohammed, étapes 2 et 3 — 02/12/2026

- [ ] **Import en ligne Lichess / Chess.com** : porté des deux côtés (`OnlineGames`, `OnlineImportView` / `OnlineImportScreen`),
      mêmes règles (50 parties, cadences aux seuils de Lichess, variantes écartées, doublons grisés). Tests JVM +
      instrumentés VERTS sur l'émulateur. RESTE à faire SUR APPAREIL, avec un vrai pseudo : Galaxy A16 et iPhone 3
      (liste, import, bilan, « Analyser la plus récente », question du camp après l'analyse).
- [ ] **Décision de produit du 02/12/2026** : le manifeste Android déclare désormais `INTERNET` (une seule raison : cet
      import). RESTE avant publication d'une version qui le contient : (1) formulaire « Sécurité des données » de
      Play — voir `android/PUBLIER.md` ; (2) « App Privacy » d'App Store Connect — le pseudo envoyé à un site tiers
      choisi par l'utilisateur, à déclarer ou non selon l'avis de l'utilisateur ; (3) politique de confidentialité
      publiée en ligne (PRIVACY.md mis à jour le 02/12) ; (4) captures et textes de fiche qui disaient « aucune
      permission INTERNET » (voir `AppStoreSubmission/PROMOTION.md`, déjà reformulé).
- **Écart de plateforme assumé** : sur iOS, l'import n'a pas besoin d'autorisation ; sur Android, la permission
      `INTERNET` est une permission « normale » (accordée à l'installation, aucune demande à l'écran).
- [ ] **« Mes erreurs »** : porté des deux côtés (`MyMistakes`, `MyMistakesView` / `MyMistakesScreen`), carte dans Puzzles
      quand on a des puzzles de ses parties. RESTE à voir SUR APPAREIL.

- [ ] **Tuile « Analyser » animée (02/12/2026)** : alternance Analyser / Importer, portée des deux côtés (`CompactModeCard`
      `alternate` / `Mode.alternate`). Vue sur le simulateur iPhone (les deux visages) ; RESTE à voir sur le Galaxy A16 et sur
      un vrai iPhone (fluidité).

- [ ] **Bibliothèque par source d'import (02/12/2026)** : étiquette « Lichess » / « Chess.com » posée à l'import, rattrapage
      unique des parties déjà importées, rangée de puces de filtre — portés des deux côtés (`GameSource`). RESTE à voir
      SUR APPAREIL (le rattrapage sur la vraie bibliothèque).

- [ ] **Dossiers de la bibliothèque (02/12/2026)** : accueil par dossiers (sites, ordinateur, deux joueurs, fichiers), comptes d'un
      site, parties par mois / adversaire, étiquette « @compte » + rattrapage — portés des deux côtés (`LibraryFolders`,
      `LibraryHomeView` / `LibraryHomeScreen`). RESTE à voir SUR APPAREIL avec la vraie bibliothèque : le rattrapage des comptes
      (pseudos déjà retenus) et la lisibilité des dossiers.
- [ ] **Import en ligne : critères et pages (02/12/2026)** : période, cadences, couleur, adversaire, taille de page, « Charger plus
      anciennes » — portés des deux côtés. RESTE à essayer avec un vrai compte de milliers de parties (Lichess `until`, Chess.com mois par mois).
- [ ] **Essai réel de l'import (02/12/2026)** : parties sans coup écartées, « Charger plus anciennes » jugé sur les blocs du serveur,
      sous-titre « cadence · année · résultat · ouverture » des parties importées dans Coup de maître — portés des deux côtés (tests JVM
      `OnlineGamesTest`). Essayé sur le réseau côté iOS (simulateur) ; RESTE à le voir SUR APPAREIL Android.
- [ ] **Import en ligne : dates précises, liste par mois, retour d'une étape (03/12/2026)** : portés des deux côtés (`OnlineQuery.window`,
      `OnlineGrouping`, `OnlineImportScreen`). Mêmes tuiles Du / Au et même calendrier déplié (graphique iOS, Material 3 Android) ; puces-icônes identiques. RESTE à voir SUR APPAREIL Android (en-tête de mois collé, sélecteur de date).

### Passe UX : import en ligne et Coup de maître — 03/12/2026 — FAIT des deux côtés
- [x] Import, formulaire : « Chercher » fixé en bas sur un fondu ; période sur deux lignes (`FlowRow`) ; titre « Cadence · … » qui nomme le choix.
- [x] Import, liste : une seule rangée de filtres (cadences | résultats, plus de puces « Toutes »), « Nouvelles seulement » et « Dates » sur la ligne du compteur ; lignes qui défilent derrière le bouton d'import ; pastille de compte de l'en-tête de mois masquée s'il n'y a qu'un mois.
- [x] Coup de maître : curseur du coup de départ (tag `coup-curseur`, remplace `coup-moins` / `coup-plus`) ; étoile seule avant la première réponse ; tournoi sur deux lignes ; échelle du graphique resserrée (`chartRange`, mêmes cas de test des deux côtés).
- [ ] Vu sur le Galaxy A16 (émulateur seulement ; le fond blanc des captures de test est un artefact : le test ne monte pas le fond de l'app).

### Laboratoire : écran de réglage refait — 03/12/2026 — FAIT des deux côtés (forme adaptée)
- [x] Face-à-face A / B (force en grand, « VS » sur la jointure ; la balance animée a été retirée le soir même), puces livre / Maia nommées, quatre tuiles de réglages, trois tuiles de départ (Standard / Position / Chess960), réglages avancés repliés : iOS (`LabSetupView`) et Android (`LabScreen.kt`, panneau sous le plateau).
- [~] Écarts de FORME assumés : Android règle la force par « − » « + » (iOS : curseur) et garde le plateau au-dessus du panneau ; le choix Maia / Stockfish d'un camp reste dans la rangée « Camp A / Camp B » au-dessus du plateau (iOS : puce Maia dans la colonne).
- [ ] Vu sur le Galaxy A16 ; capturé sur l'émulateur et le simulateur seulement.

### Modernisation des autres écrans — 03/12/2026 — FAIT des deux côtés
- [x] Deux joueurs (panneaux face à face, médaillon d'inversion, orientation en tuiles) ; Réglages iOS (pastilles d'icône) ; lignes Ouvertures / Finales (une ligne de repères, vignette arrondie) ; séance du jour (anneau, pastilles) ; états vides communs (`EmptyStateView` / `EmptyStateBlock`) ; réglages de variantes (tuiles de couleur, panneau de force) ; Progression (barre de répartition).
- [ ] Vu sur le Galaxy A16 et le Duo physique : captures du simulateur et de l'émulateur seulement.
- [ ] **Hub Variantes et écrans de partie refaits** (04/12/2026, iOS + Android, branche `variantes-refonte`) : portés, vus sur le Galaxy A16 (hub, Crazyhouse). À vérifier sur appareil : Duck Chess, Coup volé, résultat de fin de partie, petits écrans (l'en-tête ajoute ~50 dp : les commandes passent plus bas sur le A16).

### Retour de Mohammed — Brillant et « Revenir à la partie » — 06/12/2026 — FAIT des deux côtés
- [x] Barème « brillant » élargi (écart 6 au lieu de 15 pour un vrai sacrifice hors position gagnée) : même constante, mêmes tests.
- [x] Bouton « Revenir à la partie » en revue : au coup réellement joué. Écart de MÉCANISME assumé : iOS garde l'arbre des variantes, Android remplace la ligne et garde la partie de côté (`MainLineSnapshot`) ; le geste et le résultat sont identiques.
- [ ] Vu sur iPhone et sur le Galaxy A16 : testé sur simulateur (logique) et émulateur (instrumenté) seulement.

## 06/12/2026 — Arabe (droite à gauche)
- [x] Langue, `supportsRtl`, chiffres occidentaux, `values-ar` (1 767 textes), plateau forcé en LTR, chevrons auto-miroir — vu à l'émulateur (accueil + visite).
- [x] Cours (2 457 textes) et noms ECO : repli sur l'anglais. Fiche Play : non faite.
      FAIT le 06/12/2026 (ligne « suite » ci-dessous) ; case cochée le 23/12/2026.
- Écart ASSUMÉ : coups à la voix indisponibles en arabe (iOS et Android).
- [ ] Non vu sur Galaxy ; plateau de l'éditeur de position et mini-plateaux Android à vérifier en RTL.
- Traduction non relue par un natif.
- [x] (06/12, suite) Cours arabes (2 656 segments, mêmes JSON qu'iOS), ECO `name_ar`, fiche Play `ar` préparée (non publiée).

## Les neuf personnages : prénoms arabes et textes dans toutes les langues (07/12/2026)

- [x] Prénoms écrits en lettres arabes en arabe (Lena → لينا…), validés par la locutrice : iOS `displayFirstName`
  (clé du catalogue = le prénom), Android `OpponentProfile.nameRes`. Le prénom latin reste celui des PGN.
- [x] Surnoms, accroches et étiquettes des personnages dans les huit langues : jusqu'ici Android n'avait que
  l'anglais et le français (de, es, it, pt, pt-PT, ar tombaient sur l'anglais). `generate_profiles.py` écrit
  maintenant `maia/src/main/res/values-{de,es,it,pt,pt-rPT,ar}`. À vérifier sur appareil.

## Écrans de nouveautés : la 2.6 et la 2.7 mêlées (07/12/2026)

- [x] Les deux versions sont sorties à quelques jours d'écart : le parcours des nouveautés (six étapes : portugais ET
  arabe, import des parties, variantes, accueil, revue plus riche, Aide) et le bloc « Nouveautés » de l'Aide (VERSION 2.7
  puis VERSION 2.6) racontent les deux. `whatsNewID` / `WHATS_NEW_ID` passent à « 2.7 » : qui avait vu le parcours de la 2.6
  le revoit une fois, complété. iOS `DiscoveryTour.swift` + `HelpView.swift`, Android `DiscoveryTour.kt` +
  `help_news27_*` / `discovery_wn_0..5_*` dans les huit langues.
- [ ] Les nouveaux textes arabes (réutilisés de la fiche 2.7 relue, sauf quelques phrases de liaison) et pt-PT (écrit à la
  main : `pt_pt_build.py` réécrit tout le dépôt, ne pas le relancer pour sept chaînes) restent à faire relire.
- Prouvé : `DiscoveryTourStepsTests` + `DiscoveryTourUITests` (iOS, 6 étapes), `DiscoveryTourTest` (Android, émulateur).

## Arabe : les coups collés à l'arabe gardent leur ordre (07/12/2026 — passe de revue avant publication)

- [x] CoreText (même algorithme que ICU côté Android) prouve le défaut : dans une phrase arabe, « 1.e4 e5 2.Nf3 » s'affichait
  « e4 e5 2.Nf3 . 1 », « 3…Nxe4?! » → « ?!Nxe4…3 », « Qc3+ » → « +Qc3 » (1 045 segments sur 1 092 mal ordonnés).
  Remède : une marque gauche-à-droite invisible (U+200E) autour des suites de coups, des signes `+ # ! ?` et des annotations
  isolées (« ?! »). `tools/i18n/bidi_ar.py` (idempotent) : catalogue iOS, cours `ar`, `android-extra-ar.json`, `values-ar`.
  À RELANCER après tout nouvel import de texte arabe. Mêmes textes des deux côtés, donc rien de plus à porter.
- [x] Pendant du test : segments vérifiés un à un avec CoreText (avant : 1 045 KO ; après : 0 dans une phrase arabe).
- [ ] À voir sur appareil : un cours (Ouvertures → une ligne) et l'Aide en arabe, iPhone et Galaxy.

## Arabe : relecture de la locutrice, passe 2.7 (08/12/2026) — APPLIQUÉE des deux côtés

- [x] `AppStoreSubmission/relecture-ar/passe2-2.7-relu.md` : les compteurs « libellé : nombre » sont validés. Corrigés : titre
  « الجديد في 2.6 و2.7 » / « الجديد في 2.7 », texte de l'étape portugais + arabe (« أصبح ChessLab متاحًا بسبع لغات… », avec « تنعكس »
  (miroir) et non « تنقلب »), bloc « Nouveautés » de l'Aide (VERSION 2.7 / 2.6 relu en entier), « Position après
  N demi-coups » → « الوضعية بعد نصف النقلة رقم N », « sur N coups devinés », « Devinez au moins N coups », Android :
  `lab_start_from_pgn`, `variant_stolen_blurb`.
- [x] Deux ajustements tirés du CODE, pas de la fiche : « %lld coups » compte des coups COMPLETS (profondeur ÷ 2 ; coups d'une
  partie) → « النقلات: %lld » (c'était « أنصاف النقلات », faux) ; « %lld sur %lld tentatives » est un compteur de RÉUSSITES →
  « المحاولات الناجحة: %1$lld من %2$lld » (iOS et Android `puzzle_stats_solved_of`).
- [x] Sa section D (autres compteurs « nombre + nom ») : déjà reformulés depuis son export du 06/12 ; vérifié dans
  le catalogue et `values-ar`. `transfer_exported_many` garde son `%%d` (double formatage voulu, dans toutes les langues).
- [ ] Reste de sa passe C : à regarder sur téléphone (coups dans une phrase arabe, flèches, prénoms, « +5 » du badge de points).

## Arabe — sens du paragraphe (08/12/2026, vu sur la capture « coach » de la fiche)

- [x] Une phrase arabe qui COMMENCE par un coup (« Nxf7: شوكة على… ») ou par un `%@` rempli d'un coup est lue comme un paragraphe de
  gauche à droite (premier caractère fort = latin) : le point final passait à DROITE. Remède : un RLM (U+200F) en tête de ces textes,
  posé par `tools/i18n/bidi_ar.py` (`needs_rlm`) — iOS (catalogue, cours) et Android (`values-ar`, `android-extra-ar.json`), même
  commit. Le LRM posé autour d'un coup en tête comptait aussi comme « fort gauche ».
- [x] Captures et visuels de fiche arabes refaits (build à jour) ; les titres « 78 نهاية مثبتة », « 130 000 لغز », « 58 افتتاحية »
  portaient des carrés « □□ » (Geeza Pro n'a pas les chiffres occidentaux) : `habiller-captures.py` dessine désormais chiffres et latin en
  Avenir Next. Les aperçus vidéo arabes (4) ne sont pas refaits : à regarder.
- [ ] À voir sur l'émulateur Android en arabe : une phrase qui commence par un coup (analyse, « coach ») — le RLM est posé, pas vérifié visuellement.

## Médailles : le palmarès (2.8, 10/12/2026 — demande d'Olivier)

Une médaille gagnée reste acquise : tout se RELIT dans les jours d'entraînement (`MedalHistory`, fonction pure, mêmes règles des deux
côtés), rien n'est enregistré à part. Une série de jours consécutifs qui atteint 3, 7, 30, 100 ou 365 jours donne la médaille, datée du
jour où le palier est atteint ; une nouvelle série la redonne (« 4 fois · première le … »).

- [x] La médaille DESSINÉE (`MedalBadge`) : disque à deux tons, ruban, nombre de jours gravé ; trois états — obtenue, prochaine (contour +
  anneau de progression), à venir (contour). Teintes refaites (face / bord / encre), identiques des deux côtés : le bronze et l'or
  ne sont plus deux orangés voisins.
- [x] Écran « Médailles » (`MedalsView` / `MedalsScreen`, route `Medals`) : la prochaine médaille et « 10 / 30 jours », les cinq paliers
  avec leur date, le record et le total des jours.
- [x] Progression : carte « Régularité » en tête (série en cours, record, jours d'entraînement, les cinq médailles), qui ouvre l'écran.
  Android : le lien « Médailles › » est un bouton en bas de la carte (les en-têtes de section Android sont HORS de la carte) — écart de
  forme assumé, comme pour « Coup de maître ».
- [x] Séance du jour : la ligne de médaille ouvre l'écran ; « Prochaine médaille à N jours » remplace « Première médaille… » dès qu'une
  médaille a été gagnée un jour. Accueil : la mini-médaille dessinée remplace l'icône.
- [x] La fête (confettis) ne se joue plus qu'UNE fois, le jour où la série atteint le palier (elle rejouait à chaque retour sur la séance).
- [x] Les jours d'entraînement sont gardés 4 000 jours (400 avant) : le palmarès s'y lit.
- [x] Android : les jours d'entraînement voyagent dans le `.clab` (`trainingDays`, réunion à l'import, version du format inchangée) et
  l'import le dit (« 3 jours d'entraînement »). iOS : PAS de synchro iCloud des jours dans cette version (ils restent dans `UserDefaults`,
  comme la série depuis toujours) — à décider pour une suivante.
- [x] Tests : `MedalHistoryTests` (9) et `MedalsUITests` (3) côté iOS ; `MedalHistoryTest` (7), `TransferMergeTest` (+2) en JVM et
  `MedalsTest` (2, instrumenté, émulateur) côté Android.
- [x] Formats d'écran (10/12) — regardé sur iPhone étroit (375 pt, français et allemand), iPhone Duo FERMÉ, iPad 13 pouces, iPad mini,
  Pixel 7 et tablette Android 10 pouces. Deux défauts d'écran étroit corrigés des deux côtés : le libellé de tuile de la carte
  « Régularité » se coupait au milieu du mot (« Jours d'entraîne-ment ») — deux lignes au plus, marge intérieure réduite, corps
  réduit si besoin côté iOS ; la ligne de médaille de la séance montait à trois lignes — deux au plus. Sur tablette Android,
  Progression, Séance du jour et Médailles s'étiraient sur toute la largeur (défaut ANCIEN pour les deux premières) : bornées par
  `ReadableColumn`, comme les autres écrans de lecture.
- [ ] iPhone Duo OUVERT : non vu. Les deux simulateurs Duo sont en posture fermée et la posture ne se change que dans Device Hub
  (interface graphique). Le plus proche regardé est l'iPad mini (744 pt). À voir sur le Duo réel.
- [ ] À voir SUR le Galaxy (vu sur l'émulateur seulement).
- [ ] Arabe : les 12 nouveaux textes sont à faire relire (convention « libellé : nombre » suivie). En disposition droite-à-gauche,
  l'anneau de progression est tracé en miroir côté iOS et pas côté Android — détail laissé tel quel.
- [ ] Outillage : `tools/i18n/android_strings.py write es,de,it` ne sait plus régénérer 25 chaînes (aide, voix, aveugle) présentes dans
  les fichiers : NE PAS le relancer en écriture sur ces langues sans les avoir remises dans un `android-extra*.json` — les textes de la
  2.8 ont été INSÉRÉS dans les fichiers existants.

## 2.8 : contenu de version (10/12/2026) — préparé des deux côtés, RIEN de soumis

- [x] Versions : iOS 2.8 build 47 (`project.pbxproj`), Android `versionName` 2.8, versionCode 47.
- [x] Aide : bloc « Nouveautés » — VERSION 2.8 en tête (médailles, correctif « Puzzles à retenter »), les blocs 2.7 et 2.6 gardés dessous
  (trois versions en dix jours) ; chaînes Android renommées `help_news28_*`. La page « Séance du jour » dit où sont les médailles.
- [x] Parcours des nouveautés (`whatsNewID` / `WHATS_NEW_ID` = « 2.8 ») : qui a DÉJÀ vu celui de la 2.7 ne reçoit que deux étapes (« Vos
  médailles », « Tout est dans l'Aide ») ; les autres — et le rejeu depuis l'Aide — le parcours entier 2.6 → 2.8 (sept étapes). Même
  règle des deux côtés (`startWhatsNew(sinceSeen:)`).
- [x] Notes de version : fiche App Store (`METADATA.md`, huit langues ; la 2.7 archivée dans `RELEASE_NOTES-2.7.md`) et Play
  (`play/release-notes/*`, huit langues, une ligne de plus côté Android : les jours d'entraînement dans le fichier de transfert).
- [ ] Arabe : étape « Vos médailles », bloc 2.8 de l'Aide et notes de version à faire relire.
- [x] Raccourcis clavier ← / → (jeu contre l'ordinateur, analyse) : RÉTABLIS côté iOS le 11/12 — l'option `localization:
  .withoutMirroring`, posée le 07/12 pour l'arabe, les rendait inopérants dans toutes les langues (la 2.7 est partie ainsi). Android :
  sans objet, l'app n'a pas de raccourcis clavier. Pas encore dit dans les notes de version (à décider).
- [x] Build, téléversement, soumission : attendre l'accord de Thierry.
      FAIT : iOS 2.8 build 47 en vente le 15/12/2026 ; Android 2.8 (versionCode 48) en production le 21/12/2026.

## « Mes erreurs » : bouton « Répéter » (13/12/2026, demande de Mohammed) — des deux côtés, pas encore dans un build

- [x] Bouton « Répéter » : tous les puzzles de vos parties, dus ou non, en boucle, compteur « Répétition n/N » ; ni échéance, ni
  maîtrise, ni statistiques écrites (la journée compte). iOS `PuzzleSessionFilter.drill`, Android `PuzzleFilter.drill`.
- [x] iOS : la carte « Mes erreurs » de l'écran Puzzles disparaissait quand plus rien n'était dû (elle restait sur Android).
- [x] « Voir tout » des parties récentes ouvrait l'échiquier d'analyse au lieu de la bibliothèque (Android seulement).
- [x] La série « Mes parties » / « S'entraîner » ne sert plus que les puzzles DUS sur Android aussi (14/12/2026, décision de
  Thierry : iOS fait foi) : `PuzzleDraw.draw` écarte ceux dont l'échéance n'est pas venue, un puzzle répondu quitte la série, le
  bouton « Suivant » disparaît quand plus rien n'est dû, et la tuile « Mes parties » compte les dus. Woodpecker, « Répéter »,
  « Ratés » et « À revoir » ignorent toujours l'échéance. Test `PuzzleDueSeriesTest`.
- [x] Reste, mineur : dans la série GÉNÉRALE (40 puzzles de la bibliothèque), Android ne regarde pas l'échéance des puzzles de
  la bibliothèque déjà joués et reboucle au bout des 40 ; iOS tire un puzzle dû à la fois.
      SOLDÉ le 23/12/2026 : voir « Série de puzzles : Android aligné sur iOS » en fin de fichier.
- [ ] À voir SUR le Galaxy et sur l'iPhone.
- [ ] Arabe, allemand, espagnol, italien : les trois nouveaux textes à faire relire.

## « Tous mes puzzles » (18/12/2026, demande de Mohammed) — des deux côtés, pas encore dans un build

- [x] Liste des puzzles tirés de vos parties (tri récents / thème / plus ratés, étoile, suppression une à une ou par
  sélection), « Répéter les marqués » dans « Mes erreurs », puce « Marqués seulement » dans Woodpecker (source « Mes parties »).
- [x] Voyage entre appareils : iOS par iCloud (`SyncedOwnPuzzle`, une copie par position : puzzle, étoile, suppression ;
  la progression suit par `PuzzleProgressSync` sous la clé « own:<FEN> ») ; Android par le `.clab` (`TransferFile.ownPuzzles`,
  la progression y voyageait déjà sous l'identifiant du puzzle). Écart assumé (iCloud).
- [x] Android, 22/12/2026 : la SUPPRESSION et le RETRAIT d'étoile voyagent aussi dans le `.clab` (les deux nuances
  notées ici le 18/12 sont refermées). Une trace par position supprimée (`OwnPuzzleRemoval`, table `own_puzzle_removals`,
  champ `ownPuzzleRemovals` du fichier) efface le puzzle plus ancien qu'elle et refuse celui d'un vieux fichier ; un puzzle
  recréé depuis est gardé. L'étoile est datée (`OwnPuzzle.starredAt`) : le geste le plus récent l'emporte, comme sur iOS ;
  deux états sans date se réunissent comme avant. Base v18 → v19 (`MIGRATION_18_19`). iOS sans objet (iCloud le fait déjà).
- [x] 22/12/2026, des deux côtés : toucher un puzzle de la liste le REJOUE, seul, en répétition libre (`onlyFEN` /
  `onlyFen` du filtre) — bouton « Réessayer » à la place de « Puzzle suivant », pas de rang « 1/1 ». Aide : paragraphe
  « Vos erreurs » (« Mes erreurs », « Répéter », « Tous mes puzzles », marqués) dans la fiche Puzzles, huit langues.
  Écart de mécanique : iOS oublie la session dans son coffre à chaque toucher ; Android porte un jeton `attempt` dans
  le filtre (son view model vit autant que l'activité).
- [x] iOS : type CloudKit `CD_SyncedOwnPuzzle` déployé en PRODUCTION (22/12/2026, vérifié par `cktool export-schema` : dev = prod, 12 types `CD_*`, les 10 champs du modèle).
- [x] Vu SUR appareil le 21/12/2026 : Galaxy (« Mes erreurs », liste, notation de l'utilisateur) ; iCloud entre iPhone 11 et
  iPhone XS (puzzles en 5 s, étoile et suppression en 4 s, XS réinstallé : l'étoilé revient étoilé, le supprimé ne revient
  pas — `DeviceSyncUITests` test40 à test43).
- [ ] Textes es/de/it/pt/ar : relus le 22/12/2026 contre le vocabulaire en place (11 corrections, iOS + Android), PAS par un locuteur natif ; le paragraphe d'Aide « Vos erreurs » et « Rejouer ce puzzle » (22/12) non plus. Reste à trancher en arabe : « الإخفاقات » / « الأكثر إخفاقًا » face à « الفائتة » utilisé ailleurs.

## 2.9 : contenu de version (22/12/2026) — des deux côtés, rien de construit

- [x] Aide : bloc « Nouveautés » réduit à la seule VERSION 2.9 (22/12, demande de Thierry), huit langues ; Android `help_news29_*`. Écart assumé de texte : la puce « iCloud » d'iOS devient « Transfert entre appareils » sur Android, et le correctif du tirage Woodpecker n'y figure pas (le défaut n'existait que sur iOS).
- [x] Parcours des nouveautés, identifiant « 2.9 » : étape « Tous vos puzzles » sur la tuile Puzzles ; deux étapes après le parcours de la 2.8, trois après celui de la 2.7, huit sinon. Mêmes règles et mêmes textes des deux côtés.
- [x] Versions : iOS 2.9 build 48, Android versionName 2.9 (versionCode 49 à la construction).
- [x] Notes de version : fiche App Store 2.9 créée et remplie (13 localisations), notes Play écrites dans le dépôt (8 langues, NON envoyées à Google).
- [ ] À voir SUR le Galaxy et sur un iPhone : le parcours rejoué depuis l'Aide (l'étape « Tous vos puzzles » pointe bien la tuile Puzzles) et le bloc « Nouveautés ».
      *26/12/2026, Galaxy : le bloc « Nouveautés 2.9 » de l'Aide est à l'écran. Le parcours rejoué n'a pas été regardé (sa carte échappe à `uiautomator`).*
- [ ] Textes es/de/it/pt/ar de ce contenu de version : à faire relire par un locuteur natif.

## Série de puzzles : Android aligné sur iOS (23/12/2026) — Android seulement, pas dans un build

iOS fait foi et n'a pas changé (`PuzzleSessionDrawer`, fin de `PuzzleSolveViewModel.finish`). Quatre écarts d'Android
soldés, trois connus et un trouvé en lisant les deux codes :

- [x] **La bibliothèque suit les échéances.** Un puzzle de la bibliothèque déjà joué et pas encore dû n'est plus tiré
      (`PuzzleDraw.draw` → `PuzzleRepository.sample(skip:)`). Avant : seuls vos puzzles regardaient l'échéance.
- [x] **Les jamais joués d'abord**, comme le « jamais ouverts d'abord » d'iOS (`sample(answered:)`, et l'ordre de service
      de vos puzzles et des collections). Le lot sort dans le DÉSORDRE : Android le rendait trié par cote croissante.
- [x] **Le lot passé, un autre lot.** Quarante puzzles tirés d'avance (relire 23 Mo de JSON par puzzle serait trop
      lent), et quand ils sont passés, quarante AUTRES, préparés en arrière-plan cinq puzzles avant la fin
      (`PuzzleSeries.BATCH`, `REFILL_MARGIN`). Avant : les quarante mêmes repartaient en boucle.
- [x] **La reprise d'un puzzle raté** revient quatre positions plus loin, ou avant la fin de la série — jamais
      aussitôt. Avant, dans « Mes parties », le raté revenait dès le puzzle suivant (la file se vidant par la tête, la
      règle « la file boucle » était toujours vraie). La décision est une fonction pure, `PuzzleSeries.after`, dans
      l'ordre d'iOS : reprise échue, limite, puzzle suivant, puis ce qui attend encore.
- [x] **La limite de la séance du jour compte les reprises**, comme `filter.limit` d'iOS : au dixième puzzle montré,
      la série rend ce qui attend en reprise puis s'arrête.
- [x] **Une collection importée ne sert que ses puzzles DUS** (écart trouvé le 23/12, jamais noté) : iOS tire
      `PuzzleSessionFilter(collection:)` parmi les dus, Android servait toute la collection en boucle. Une collection
      entièrement jouée dit maintenant « Aucun puzzle dû » ; « Refaire les ratés » et le programme Woodpecker (toute
      la collection) ne changent pas.
- [x] **« Aucun puzzle dû »** (`puzzle_no_due`, sept fichiers ; `pt-PT` identique au brésilien) : le message d'iOS,
      mots repris du catalogue iOS. Android disait « Aucun puzzle ne correspond à ces filtres ».
- Écart MINEUR, documenté dans `PuzzleRepository.sample` : iOS marque un puzzle « ouvert » à sa première PRÉSENTATION
  (`firstOpenedAt`), Android à sa première RÉPONSE (une ligne de progression). Un puzzle montré puis quitté sans
  réponse repasse donc en tête sur Android, pas sur iOS.
- **Bouton « Passer » RETIRÉ d'Android le 24/12/2026** (décision de Thierry) : Android l'avait pendant la résolution
  depuis le 11/09/2026, iOS n'en a pas — on y répond ou on quitte. Parti avec lui : la chaîne `puzzle_skip` (huit
  fichiers) et le test `StaleAnswerTest#passerUnPuzzlePendantLaRiposteNeLaJouePasSurLeSuivant`, dont le geste
  n'existe plus ; `AppTest#puzzlesLoadFromTheLibrary` affirme maintenant son ABSENCE. `PuzzleViewModel.next()` reste
  (c'est « Puzzle suivant »), et les tests de série l'appellent encore sans répondre pour parcourir un lot.
  - [x] Vu sur le Galaxy (Android 16) par capture le 26/12/2026 : plus de « Passer » sous « Indice », en portrait
        et en paysage.
  - [ ] Fiche Play, AVANT de publier la version qui retire le bouton (versionCode 50) : refaire la capture
        `6-puzzles.png` — elle montre « Passer » sous « Indice » (vu le 26/12/2026 sur `fr-FR/phone-screenshots`).
        24 fichiers : 8 langues × téléphone, 7 pouces, 10 pouces (`tools/captures-play.py`). La 2.9 publiée (49) a
        encore le bouton : ses captures sont justes tant qu'elle est en ligne.
- Tests : `PuzzleSeriesTest` (JVM, 8) ; `PuzzleSeriesFlowTest` (instrumenté, 5 : tirage, collection, second lot,
  reprise puis « n'est plus raté », limite). Les trois comportements ÉCHOUENT sur le code d'avant (essayé : le 41ᵉ
  puzzle était le premier du lot, 300 tirés au lieu de 297, le raté revenait aussitôt).
- Batterie du 23/12/2026, émulateur (Android 15), installation neuve : JVM 956 tests, instrumentés 269, 0 échec,
  0 ignoré. Une première batterie avait deux échecs, tous deux passés rejoués seuls : `PuzzleCollectionTest` (délai
  à l'import, non reproduit, cause non établie) et `leLotDeLaBibliothequePasseUnAutreLotArrive` (puzzle absent, vu
  deux fois sur sept lancements, jamais sur quarante démarrages en boucle). Pour le second, l'explication RETENUE
  SANS PREUVE est une course du test : il lisait la fin du chargement, que le view model publie un instant avant le
  premier puzzle. Le test attend désormais le puzzle posé et dit ce qu'il voyait s'il échoue ; un tirage qui échoue
  écrit maintenant une ligne au journal (`Log.w("Puzzles", …)`) au lieu de rendre une série vide sans rien dire.
- [ ] À rejouer SUR le Galaxy (le 23/12 il n'était pas branché : vert sur l'émulateur seulement), et à voir à l'œil : une
      série de la bibliothèque au-delà de quarante puzzles (le passage d'un lot à l'autre ne doit pas se voir), une
      collection entièrement jouée. *26/12/2026 : REJOUÉ sur le Galaxy (Android 16), `PuzzleSeriesFlowTest` 5/5 dans
      deux batteries complètes. Le coup d'œil (lot suivant, collection jouée) reste à faire.*
- **Batteries complètes du 26/12/2026 sur le Galaxy (Android 16)** : trois fois 268 tests, 267 verts, et UN échec
  à chaque fois, sur un test DIFFÉRENT ; les deux premières — `PuzzleCollectionTest` (le bilan d'import n'arrive pas en 30 s), puis
  `LibraryScreenTest#laBibliothequeMontreLesParties` (la ligne « Thierry — Camille » n'arrive pas en 20 s ; 1,6 s dans
  l'autre batterie). Chacun passe dans l'autre batterie ; `PuzzleCollectionTest` passe aussi rejoué seul ou à la suite
  de ses voisins (3/3). Cause NON établie : un travail de fond de l'app qui n'aboutit pas à temps, au hasard.
  - Établi en saturant le processeur du téléphone (dix boucles) dans un processus NEUF : le toucher part bien
    (« Lecture en cours… »), et l'import attend le PREMIER plateau du processus, dont `Attacks.createMagics` calcule
    les tables d'attaque (0,6 s au repos, plus de 30 s sous cette charge ; ensuite 0,7 ms par plateau). Cela
    n'explique PAS la batterie, où ces tables existaient depuis longtemps.
  - Outillage ajouté (tests seulement) : `ThreadReport`, joint par `LanguageRule` à tout échec d'un test d'écran — où
    en sont les fils de l'app et du répartiteur de coroutines ; `PuzzleCollectionTest` dit en plus l'état de la
    feuille d'import.
  - TROISIÈME batterie le même jour (avec `ThreadReport`) : encore 267/268, encore un AUTRE test —
    `LibrarySourceTest#lesPartiesDejaImporteesRecoiventLeurSourceEtUnePuceFiltre`, cette fois une exception et non un
    délai : « The current thread must have a looper! », levée par la liste (`LazyColumn`,
    `AnalysisLibraryScreen.kt:261`) RECOMPOSÉE hors du fil principal par le `Recomposer` du banc de test. Piste, non
    prouvée : `dao.all().collectAsState(...)` (ligne 89) reçoit l'émission de Room sur un fil de fond, et le banc
    (`createComposeRule`) recompose là où elle arrive ; dans l'app, la recomposition reste sur le fil principal. Les
    deux échecs voisins (ligne absente de la bibliothèque, bilan d'import absent) peuvent relever de la même course
    entre le banc Compose et un état écrit depuis un fil de fond — rien ne le démontre encore.
  - **CAUSE ÉTABLIE pour l'exception (pile lue en entier)** : la règle Compose d'origine (`createComposeRule`,
    répartiteur « non confiné ») REPREND une coroutine d'écran sur le fil où son `withContext` ou sa requête Room vient
    de finir, y envoie les notifications d'état et y RECOMPOSE (`ApplyingContinuationInterceptor` →
    `Recomposer.performRecompose`). Dans l'app, ce travail reste sur le fil principal : défaut du banc, pas de l'app.
  - **Correctif (tests seulement, 26/12/2026)** : les 48 fichiers de tests d'écran importent la règle `v2`
    (`androidx.compose.ui.test.junit4.v2.createComposeRule` / `createAndroidComposeRule`), qui met ces reprises en file
    et les exécute sur le fil principal. Quatre batteries complètes ensuite sur le Galaxy : 268/268, 267/268, 267/268,
    268/268 — AUCUN des trois échecs d'avant n'est revenu.
  - **`DueOnVariationTest` — CAUSE ÉTABLIE (26/12/2026 au soir), et c'est un défaut de l'APP, pas du banc** : il
    échouait dans 2 de ces 4 batteries (« Positions dues : 1 » absent de la carte de la séance, même après dix secondes),
    passait 14 fois sur 14 rejoué seul, et n'avait jamais échoué avec l'ancienne règle. L'écran de la séance relance
    son chargement dès son ouverture (`LaunchedEffect(resumes, cap)`, `resumes++` au premier `ON_RESUME`) : le premier
    chargement est annulé, le second le remplace. Or `DailySessionBuilder.load` enveloppait chaque lecture dans
    `runCatching`, qui avale AUSSI l'annulation : le chargement annulé allait au bout et rendait un plan fait de zéros,
    que l'écran affichait — parfois APRÈS le bon. L'écran restait alors sur « rien de dû » jusqu'au retour suivant.
    - Prouvé sur le Galaxy : `DailySessionCancelledLoadTest#unChargementAnnuleNeRendPasDePlan` ROUGE sur l'ancien code
      (« positions d'ouverture annoncées : 0, une est due en base »). Mesure (sonde temporaire, hors dépôt : l'écran
      réduit à son chargement, 150 ouvertures sous la règle v2) : 150 doubles publications, 46 puis 54 écrans FIGÉS
      sur 150 avec l'ancien code ; 0 double publication et 0 figé sur 150, deux fois, avec le correctif.
    - Correctif (code de l'app, Android seulement) : `DailySessionBuilder.reading` remplace `runCatching` dans `load`
      et `woodpeckerInfo` — une lecture qui échoue vaut toujours « rien à faire », mais l'annulation REMONTE, et un
      chargement annulé ne rend plus rien. iOS n'est pas concerné : `DailySessionBuilder.load` y lit de façon
      synchrone (`DailySession.swift`), sans annulation possible en cours de route.
    - Portée : c'est le SEUL écran qui relance un chargement par une clé (`MedalsScreen` recalcule de façon synchrone,
      la carte de l'accueil charge une fois). Dans l'app, la course existe aussi hors des tests, mais sa fréquence
      réelle n'a PAS été mesurée (la règle v2 la rend fréquente en mettant les reprises en file). `runCatching`
      autour d'un appel suspendu reste présent ailleurs dans l'app (118 `runCatching` au total, non triés).
  - [x] Stabiliser les batteries complètes. *26/12/2026 au soir, Galaxy (Android 16), règle v2 ET correctif de la
        séance du jour : DEUX batteries complètes de suite, 270/270 et 270/270 (les 268 tests d'avant plus les deux de
        `DailySessionCancelledLoadTest`), 0 échec, 0 ignoré ; `DueOnVariationTest` y passe en 7,9 s et 7,7 s. Deux
        batteries ne font pas une garantie : au prochain échec isolé, lire le logcat (étiquette `ThreadReport`) avant de
        rejouer.*
- Outillage, vu le 26/12/2026 : `uiautomator dump` ne VOIT PAS la carte de la visite guidée sur le Galaxy (Android 16)
  — elle est pourtant à l'écran. `tools/captures-play.py` la ferme en touchant le texte « Passer » : à vérifier avant
  les prochaines captures de fiche (sinon la carte reste sur les sept écrans).

## Passe de captures du 26/12/2026 au soir (Galaxy, Android 16) — trois défauts d'affichage, corrigés — Android seulement

Huit cases cochées plus haut (barre de partie, « Modes », Analyser, questions fréquentes, filtres des puzzles, note
de la pendule, séries de puzzles, durée d'un tirage) et neuf annotées sans être cochées. La passe a aussi trouvé
trois défauts que les tests ne voyaient pas ; chacun a maintenant un test vu ROUGE sur l'ancien code puis vert, sur
le Galaxy. iOS n'est pas touché : aucun des trois n'y existe.

Après ces trois corrections et celle de la séance du jour : suite JVM 956 tests, 0 échec ; batterie complète sur
le Galaxy 273/273 (22 h 15 – 22 h 36), 0 échec, 0 ignoré — la troisième verte de suite ce soir-là.

- [x] **Barre du haut : un titre long rognait les boutons.** Dans un cours au nom long (« Cavalier contre deux pions
      séparés »), « Modes » se lisait « Mod », coupé au bord de l'écran : le titre était mesuré avant les boutons.
      Il prend désormais la place qui reste et se termine par « … », comme la barre de navigation d'iOS
      (`MainActivity.TopBar`). `TopBarLongTitleTest` (largeur du bouton : 224 px avant, 257 px après). *Revu par
      capture : « Cavalier contre deux pions sép… » et « Modes » entier ; la barre d'une partie est inchangée.*
- [x] **Réglages › Notation : la tuile « Automatique » montrait l'exemple du choix en cours.** En français,
      « Allemande » choisie, elle affichait « Sf3, Dxd5, O-O » ; elle montre maintenant ce qu'« Automatique »
      donnerait (`SettingsStore.automaticNotation()`). Propre à Android : iOS n'a qu'une ligne d'exemple, celle de
      la notation en vigueur. `NotationTilesTest`.
- [x] **Le bouton de retour s'appelait « Retour » dans toutes les langues** pour TalkBack (description écrite en dur
      dans les deux barres du haut) : il prend `R.string.back`, déjà traduit partout.
      `EnglishTest#theBackButtonIsNamedInEnglish`.


## En-tête de l'accueil : boutons Aide, Progression, Réglages agrandis (30/12/2026, retour de NauKlau) — iOS + Android

Les trois boutons ronds faisaient 30 points, espacés de 2 : on visait à côté. Chacun occupe maintenant la zone de
toucher recommandée par la plateforme, les cases jointives, la capsule épousant ces cases.

| | iOS | Android |
| --- | --- | --- |
| case touchable | 44 × 44 points (Apple) | 48 × 48 dp (Material) |
| rond dessiné | 38 points | 42 dp |

L'écart de mesure (44 / 48) est voulu : chaque plateforme suit sa propre recommandation. La capsule plus large
prend de la place au texte de gauche, d'où deux ajustements des deux côtés : le nom « ChessLab » se réduit (jusqu'à
0,75) plutôt que d'être rogné, et le slogan — affiché tant qu'il n'y a pas de série — peut passer sur deux lignes
(iOS essaie d'abord une ligne réduite à 0,9 puis 0,8 ; Android, qui n'avait pas de réduction, passe à deux lignes).

Tests vus ROUGES sur l'ancien code puis verts : `HomeToolsTapTargetUITests` (iOS, français et allemand : 30 points
mesurés avant) et `HomeToolsTapTargetTest` (Android, en allemand : 84 px avant, 134 px demandés).

- [x] Android, vu par capture sur le Galaxy (30/12) : en-tête en français et en allemand (slogan sur deux lignes,
      plus de « Jouez, analysez, prog… »), en arabe (une ligne, retourné). Batterie complète 274/274, 0 ignoré.
- [x] iOS, vu par capture sur le simulateur (iPhone 17 Pro, 402 points) : français sur une ligne, allemand sur deux,
      arabe sur une ligne retourné. 1 700 tests unitaires verts. Tests d'interface : PAS de batterie verte d'un
      seul trait — 6 échecs sur 202 à la première, 2 autres à la seconde, huit tests différents, chacun passé dans
      l'autre batterie (et les six premiers rejoués seuls). Symptôme commun : un toucher juste après l'apparition
      d'un écran n'ouvre rien, souvent pendant « Préparation de la bibliothèque de puzzles… » ; l'un des huit est
      sur l'écran Analyser, que ce changement ne touche pas. Cause non établie.
- [ ] À voir sur un écran ÉTROIT (iPhone de 375 points, Android de 360 dp) et à grande taille de police : aucun
      appareil de cette largeur n'était disponible ; le nom doit se réduire, le slogan tenir en deux lignes.

## Lot d'ergonomie du 31/12/2026 : zones de toucher, gris pâle, vouvoiement, icône de la Progression — iOS + Android

Suite de la revue d'ergonomie demandée après le retour de NauKlau. Six points.

**1. Zones de toucher (44 points / 48 dp).** `TapTargetAuditUITests` (iOS) ouvre 32 écrans par `-openRoute` et
MESURE tout ce qui se touche. Sur l'ancien code : 173 relevés sous 44 points, dont de vrais défauts — les flèches
de l'analyse des variantes ne répondaient que sur leur dessin (8 × 13 points), les menus de « Nouvelle partie »
faisaient 18 points de haut, le « i » du personnage 15, « Voir tout » 18, « Indice » 30. Corrigés par
`tapTargetInset` / `tapTargetOutset` (`Theme.swift`) : la zone déborde autour du dessin, qui ne bouge pas d'un
point. Vingt-sept boutons dans vingt fichiers, dont quatre composants partagés (`FilterChip`, `ChipButton`,
`FilterMenu`, `LabChoiceChip`). Tolérés, et dits dans le test : les boutons des barres de navigation et les sélecteurs segmentés
(dessinés par le système), l'interrupteur d'Apple, les coups d'une feuille de partie ou d'un index (liste dense).

| | iOS | Android |
| --- | --- | --- |
| moyen | zone élargie bouton par bouton (`tapTargetInset` / `tapTargetOutset`) | Compose étend de lui-même la zone d'un `clickable` plus petit que 48 dp |
| preuve | `TapTargetAuditUITests` (relevé + toucher À CÔTÉ du dessin) | `SmallTargetTouchBoundsTest` (toucher 7 dp à côté d'un rond de 30 dp : il répond ; 14 dp : non) |

Écart mineur ASSUMÉ : Android ne reprend pas les boutons un par un, il s'en remet à cette règle du système,
vérifiée sur le Galaxy.

**2. Gris pâle.** `textTertiary` passe de 0,38 à 0,50 d'opacité des deux côtés (`Theme.swift`, `Theme.kt`) : le
contraste calculé passe de 3,4-3,6 à 4,8-5,3 pour 1 sur les quatre fonds de l'app (4,5 demandés à un texte
courant). Les pastilles de la séance du jour passent de 10,5 à 11 points / sp.

**3. Vouvoiement.** Le module Ouvertures tutoyait (neuf textes côté iOS, cinq côté Android — dont la tuile
« Ouvertures » de l'accueil : « Apprends et révise ») ; le reste de l'app vouvoie. Tout est au « vous ». La tuile
« Mes parties » avait pour sous-titre « vos erreurs » : « mes erreurs », dans les huit langues.

**4. Icône de la Progression (Android).** Une courbe, jumelle de celle de la tuile « Analyser » : remplacée par le
graphique en barres d'iOS (`chart.bar.xaxis` → `Icons.Default.BarChart`).

**5. Rangée d'étiquettes de l'écran de puzzle (iOS).** Sur une seule ligne, un thème long se rognait
(« ATTAQUE À LA DÉ… », « Milieu de… », vu sur iPhone 17 Pro). La rangée PASSE À LA LIGNE (`FlowLayout`, centré
en hauteur), comme le `FlowRow` qu'Android a depuis le 24/10/2026 : iOS rejoint Android sur ce point, rien à
porter.

**6. Feuilles modales ouvertes à mi-hauteur (Android).** Trouvé en photographiant le Galaxy : la feuille de
réglage de « Coup de maître » s'ouvrait dans l'état « partiellement déployé » de Material, plus courte que son
contenu — « Commencer » dépassait de l'écran, à moitié sous les trois boutons du système (un toucher en son centre
tombait sur « Accueil » et sortait de l'app). Même défaut, MESURÉ par test, dans l'offre de puzzles de fin
d'analyse (« Créer » et le refus) et dans la question « quel camp jouiez-vous ? » (dernière réponse). Les trois
s'ouvrent désormais déployées (`skipPartiallyExpanded = true`, comme les trois feuilles qui l'avaient déjà). Dans
la même feuille de « Coup de maître », la puce « Vainqueur », dans une case d'un quart de la largeur, s'écrivait
« Vainque » : chaque puce prend sa largeur et la rangée passe à la ligne s'il le faut (`FlowRow`). iOS n'a aucun
de ces défauts (hauteur de feuille calculée, sélecteur segmenté) : rien à porter. Tests : `SheetAsserts.kt`
(`assertWhollyAboveSystemBar`), `GuessSetupSheetLayoutTest`, un test ajouté à `PuzzleOfferSheetTest` et à
`PlayerIdentityDeviceTest` — tous vus ROUGES sur l'ancien code, sur le Galaxy.

- [x] Android, vu par capture sur le Galaxy (31/12) : la feuille de « Coup de maître » corrigée — « Commencer »
      entier au-dessus des boutons du système, « Vainqueur » en toutes lettres.
- [ ] Android, à VOIR : les trois feuilles restées à mi-hauteur exprès (aide rapide, règles d'une variante, coups
      de la partie — du texte qui défile, comme le cran `.medium` d'iOS) ; et l'offre de puzzles avec cinq
      propositions ou plus, où les réponses restent sous la liste tant qu'on n'a pas fait défiler.
- [x] Android, vu par capture sur le Galaxy (31/12) : accueil en français — barres pour la Progression,
      « Apprenez et révisez » sur une ligne.
- [ ] À VOIR à l'œil des deux côtés : le gris éclairci sur les écrans denses (index des ouvertures, Réglages,
      Laboratoire) — il se rapproche du gris secondaire (0,58).
- [x] Android : les 35 textes à 10 sp (15 fichiers) passent à 11 sp, le plus petit corps de l'échelle Material
      (`labelSmall`) et le plancher d'iOS (`caption2`). Vu par capture sur le Galaxy, avant et après, en français :
      lecteur d'ouvertures, index des lignes, Laboratoire, Réglages — rien de rogné. Restent à 9 sp, exprès : les
      coordonnées du plateau et quatre mentions de tableaux denses (`LabStatsPanel`, légende de transposition,
      nombre de parties et rang des coups de maîtres).
- [x] Android, vu à 11 sp sur le Galaxy (31/12) : Progression (deux pages), accueil de Coup de maître — rien de
      rogné.
- [ ] Android, à VOIR à 11 sp (non photographiés le 31/12) : analyse d'une partie, analyse des variantes,
      bibliothèque, partie de Coup de maître, scanner, éditeur de répertoire, visite guidée ; et les langues
      longues (allemand).
- [ ] « mes erreurs » en de/es/it/pt/ar (« meine Fehler », « mis errores », « i miei errori », « meus erros » /
      « os meus erros », « أخطائي ») : simple changement de possessif, pas relu par un locuteur natif.

## Écran de puzzle : les actions en bas de l'écran (31/12/2026) — iOS + Android

Point 3 de la revue d'ergonomie, sur maquette validée. En PORTRAIT, « Indice » était une pastille de 30 points au
milieu de l'écran et le tiers du bas restait vide. Désormais : sous le plateau, ce qui se LIT (les essais, puis le
verdict) ; en bas de l'écran, ce qui se TOUCHE — « Indice » en bouton large de 48 points / dp, et à la même place,
une fois répondu, le puzzle suivant (« Réessayer », « Commencer le cycle n »). La rangée garde sa hauteur quand
l'indice est donné : le plateau ne bouge pas. En PAYSAGE large (colonne de droite), rien ne change des deux côtés.

| | iOS | Android |
| --- | --- | --- |
| code | `singleColumn`, `bottomActions`, `hintButton(wide:)`, `resultActions(tall:)` (`PuzzleSolveView`) | portrait de `PuzzleScreen`, `HintButton(wide)`, `NextButton` |
| rangée du bas après la réponse | « Retour » + le puzzle suivant | le puzzle suivant seul (Android n'a jamais eu de « Retour » ici : la touche du système) |
| verdict trop haut pour l'écran | le plateau rétrécit, comme avant | le verdict défile ; le bouton du bas reste |
| test | `OwnPuzzlesUITests.testTheActionsSitAtTheBottomOfThePuzzleScreen` | `PuzzleDeviceFlowTest.lesActionsSontEnBasDeLEcran` |

Les deux tests ont été vus ROUGES sur l'ancien écran (« Indice » large de 81 points sur iPhone, 234 px sur 1080 sur
le Galaxy). `TapTargetAuditUITests.testTheEnlargedZoneReallyAnswers` touchait à côté de l'ancienne pastille
« Indice » : il vise désormais la pastille de couleur de « Nouvelle partie ».

- [x] Vu par capture (31/12) : Galaxy, pendant le puzzle et après un coup faux (« Puzzle suivant » au-dessus des
      boutons du système) ; simulateur iPhone 17 Pro, pendant le puzzle.
- [x] Vu par capture sur le Galaxy (31/12, soir) : en allemand, pendant le puzzle (« Hinweis ») et après un coup
      faux (« Nächstes Puzzle ») ; en arabe, pendant le puzzle (écran retourné, « تلميح » en bas). Rien de rogné.
- [x] Vu par capture sur le simulateur iPhone 17 Pro (31/12, soir) : pendant le puzzle, en allemand et en arabe.
- [ ] À VOIR : iOS après la réponse (mesuré par le test, pas photographié), un programme Woodpecker au cycle bouclé
      (le verdict porte alors le bilan), et un petit écran (iPhone de 375 points, Android de 360 dp).

## Recherche dans l'Aide (31/12/2026) — iOS + Android

Point 7 de la revue d'ergonomie : une vingtaine de rubriques et ~3 000 mots ne se parcouraient qu'en faisant
défiler. Un champ de recherche ne garde que les rubriques et les questions qui portent TOUS les mots tapés, sans
égard à la casse ni aux accents (« reglages » trouve « Réglages »), cherchés dans le texte TRADUIT (titre, résumé,
corps ; question et réponse). Pendant la recherche, la visite, le contact et les remerciements s'effacent ; un
groupe sans résultat perd son intertitre ; rien ne répond : « Aucun résultat ». Quand le mot n'est que dans le
corps d'une rubrique, la carte montre à la place du résumé l'EXTRAIT qui le porte (la ligne du mot, ±44 caractères,
sans couper un mot). Une phrase vaut mieux qu'un intertitre : l'extrait prend la première occurrence HORS intertitre,
et si le mot n'est que dans un intertitre, il le fait suivre du début de la ligne qu'il coiffe (« RÉGLAGES · Cochez
les marches … »). Pas de champ quand l'Aide est ouverte depuis un module (une seule rubrique).

| | iOS | Android |
| --- | --- | --- |
| logique | `HelpSearch.swift` | `help/HelpSearch.kt` (mêmes règles, mêmes cas de test) |
| champ | `.searchable` du système, comme les listes de parties, de finales et d'ouvertures (flottant en bas sous iOS 26+) | `HelpSearchBar`, dessiné comme celui des listes de cours, fixe EN HAUT de l'écran, avec une croix pour vider |
| textes | titres, résumés, questions et réponses passés de `LocalizedStringKey` à des clés françaises lues par `LocalizationController.string` (la recherche doit lire le texte traduit) | `stringResource` |
| tests | `HelpSearchTests` (11), `HelpRouteUITests.testSearchFiltersTheHelp` | `HelpSearchTest` (11, JVM), `HelpSearchScreenTest` |

Écart ASSUMÉ de présentation : la place du champ (celle du système sur iOS, en haut sur Android), comme pour les
autres recherches de l'app. Les mots cherchés par les deux tests d'écran diffèrent parce que le contenu de l'Aide
Android est plus court (écart de contenu déjà assumé). L'extrait compte ses 44 caractères en graphèmes sur iOS et en
unités UTF-16 sur Android : même résultat en alphabet latin, quelques caractères d'écart possibles en arabe.

Les deux tests d'écran ont été vus ROUGES sur l'ancien écran (« l'Aide doit porter un champ de recherche »).
Nouveaux textes : « Rechercher dans l'aide », « Aucune rubrique de l'aide ne correspond à cette recherche. » (et
« Aucun résultat » côté Android, déjà au catalogue iOS), en huit langues, traduits par moi sur le modèle des
recherches existantes — pas relus par un locuteur natif.

- [x] Vu par capture (31/12) : simulateur iPhone 17 Pro en français (« reglages », « saavedra », aucun résultat) ;
      Galaxy en français (le champ, « micro » et son extrait), en allemand (« einstellungen » : c'est là qu'on a vu
      l'extrait réduit à l'intertitre « EINSTELLUNGEN », corrigé le soir même et revu) et en arabe (champ retourné,
      loupe à droite, croix à gauche, « stockfish »).
- [ ] À VOIR : la saisie en lettres ARABES sur appareil (adb ne tape que de l'ASCII ; les voyelles brèves ignorées
      ne sont prouvées que par les tests unitaires), une recherche TAPÉE sur iOS hors du français (l'Aide et son
      champ sont vus en allemand et en arabe sur le simulateur, sans saisie), un iPad (le champ replié en loupe),
      la recherche pendant qu'une rubrique est dépliée, et les textes des cinq langues par un locuteur natif. En arabe, les points de suspension de fin d'extrait passent seuls à la ligne quand la phrase finit par
      un mot latin (vu sur le Galaxy) : inélégant, pas faux.

## Revue d'écrans de l'app iPhone (31/12/2026) — textes des champs de recherche, iOS + Android

Vingt-huit écrans de l'app iPhone capturés en français sur le simulateur (iPhone 17 Pro, 402 points) et lus un par
un. Corrigé dans ce lot, et rien d'autre :

| Défaut | iOS | Android |
| --- | --- | --- |
| Champ de recherche des Ouvertures : « Chercher une ouverture ou un code ECO » se lisait « …ou un cod… » | « Ouverture ou code ECO », huit langues (`OpeningListView`) | `course_search_opening`, mêmes textes ; la surcharge pt-PT, devenue identique au pt, supprimée |
| Champ de recherche de la bibliothèque : « Rechercher un joueur ou une étiquette » tenait au point près sur 402 points | « Joueur ou étiquette » en français, les autres langues inchangées (`AnalysisLibraryView`) | `library_search` (fr) |
| « Tous mes puzzles » (carte de « Mes erreurs ») : sous-titre replié à mi-largeur | `.layoutPriority(1)` sur la pile de textes (`MyMistakesView.listRow`) | sans objet : la ligne Android donne déjà son poids au texte |
| Textes Android qui s'écartaient de l'iPhone | — (il fait foi) | `course_search_endgame` : « Rechercher une finale », « Search for an endgame » ; `library_search` (en) : « Search for a player or tag » |

Une route de lancement `libraryAll` (toute la bibliothèque, champ compris) ajoutée côté iOS pour les captures.

NE PAS généraliser `.layoutPriority(1)` : essayé sur Visualisation, il écrase le texte placé APRÈS le `Spacer`
(« 14 % » replié, « 0 % » disparu) — annulé. Les autres replis relevés sont voulus (`lineLimit(2)` de la séance du
jour) ou naturels (le texte ne tient pas).

- [x] Vu par capture (31/12) : simulateur en français et en allemand (ouvertures, finales, bibliothèque) ; Galaxy en
      français (ouvertures, finales).
- [ ] À VOIR : la bibliothèque sur le Galaxy (vide sur l'installation de test), un iPhone de 375 points, et les
      textes raccourcis par un locuteur natif (es, de, it, pt, ar — traduits par moi).

Relevé par la même revue, PAS corrigé — à décider :

- [ ] Pluriels « (s) » : « 267 partie(s) enregistrée(s) », « coup(s) joué(s) », « puzzle(s) créé(s) »… une vingtaine
      de textes sur iOS, une dizaine sur Android. De vrais pluriels demandent les formes de chaque langue (six en
      arabe) : chantier de textes à part, avec relecture. Le catalogue iOS n'a AUCUNE clé à variations de pluriel
      aujourd'hui (24 clés portent « (s) ») ; Android a déjà 49 `<plurals>`. Vu aussi sur le Galaxy le 01/01/2027 :
      « 1 parties sur 4 déjà jouées. » (reprise d'une série du Laboratoire).
- [x] Entraînement des ouvertures : « Indice » était une petite pastille au milieu, le bas de l'écran vide —
      FAIT le 01/01/2027, voir la section suivante.
- [ ] Écran de partie et finale libre : le tiers inférieur d'un grand iPhone est vide sous le plateau.
- [x] Titres rognés dans la barre du haut : « La faille de la r… » (lecteur de finale), « Chess960 · n° 5… » —
      FAIT le 01/01/2027, voir la section suivante.
- [x] Laboratoire : « Nul par accord » écrit plus petit que ses voisins — FAIT le 01/01/2027 (« Nulle »), voir la
      section suivante.
- [ ] Index des ouvertures : noms anglais (« Italian Game: Giuoco Piano ») dans l'interface française — ils viennent
      des fichiers `openings_stats`, pas du catalogue.

## Suite de la revue d'écrans (01/01/2027) — entraînement des ouvertures, titres longs, Laboratoire, iOS + Android

Trois des six défauts relevés le 31/12 ; rien d'autre n'est touché.

| Défaut | iOS | Android |
| --- | --- | --- |
| Entraînement d'une ligne : « Indice » était une pastille au milieu, le bas de l'écran vide | En portrait : sous le plateau ce qui se LIT (commentaire, consigne, message de variante ou d'erreur), en bas ce qui se TOUCHE, 48 points de haut — « Indice », « Continuer », les deux boutons de variante (`OpeningTrainView.readingArea` / `bottomActions`). Fenêtre large : inchangé | `BoardScaffold` reçoit une fente `bottom` (rangée fixe sous la colonne défilante, portrait seulement) ; `TrainScreen` y met « Indice », « Jouer … et continuer », les deux boutons de variante (tag « entrainement-actions-bas »). Paysage : inchangé |
| Nom de cours rogné dans la barre du haut | Lecteur de finale : titre sur deux lignes (`ToolbarItem(.principal)`, `fixedSize` vertical — sans lui la barre le garde sur une ligne). Partie Chess960 : titre « Chess960 » seul, le numéro reste dans l'en-tête juste dessous | `TopBar` (`MainActivity`) : deux lignes avant de couper, interligne 20 sp |
| Laboratoire : tuile « Nul par accord » plus petite que ses voisines | « Nulle » (clé déjà au catalogue dans les huit langues) ; le libellé lu par VoiceOver reste « Nul par accord autorisé » | `lab_draw_short` : fr « Nulle », en « Draw », ar « تعادل » (es, de, it, pt l'étaient déjà en un mot) |

Petit écart qui EXISTAIT déjà et que ce lot ne touche pas : pendant que le partenaire joue, iOS retire « Indice »
(sa place reste, vide), Android garde le bouton éteint — c'était déjà le cas des deux anciennes pastilles.

Tests neufs, vus ROUGES sur l'ancien écran : `OpeningTrainVariationUITests.testTheActionsSitAtTheBottomOfTheScreen`
(83 points de large au lieu de 321,6) ; `TrainingTest.lesActionsSontEnBasDeLEcran` (230 px sur 1080).

- [x] Vu par capture (01/01/2027) : simulateur iPhone 17 Pro — entraînement en français et en allemand, titre de
      finale sur deux lignes, « Chess960 », tuile « Nulle » ; Galaxy en français — « Indice » puis « Jouer b3 et
      continuer » en bas, « Entraîner : La faille de la règle de Bahr » sur deux lignes, tuile « Nulle ».
- [ ] À VOIR : les deux boutons de variante en bas (mesurés par les tests, pas photographiés), l'arabe, un iPhone
      de 375 points, un iPad et une tablette (disposition large, censée être inchangée), un titre de trois lignes.

## Plantage du moteur des variantes à l'ouverture d'une partie (01/01/2027) — iOS seulement, Android non exposé

Trouvé par la batterie de nuit (deux suites complètes plantées au même endroit), hors du lot d'ergonomie.

**Le défaut (iOS).** La file d'entrée du moteur des variantes est globale au process et survit à l'arrêt. Une
interrogation de position (`FairyEngineController.queryPosition`) y poussait sa commande sans vérifier que le moteur
vivait encore. Un écran de Barricades quitté pendant que son travail moteur finissait laissait donc une position
À MURS en file ; le moteur de la partie suivante, quelle que soit la variante, la lisait dès son démarrage, avant
`UCI_Variant`, donc aux échecs ordinaires où la lettre du mur n'existe pas — et plantait dans `Position::set`
(recherche sans borne de la tour du roque). Pour le joueur : quitter une partie de Barricades au mauvais moment,
puis ouvrir une variante, fermait l'app.

**La correction (iOS).** Deux gardes : `FairyStockfishEngine.send` n'écrit que si l'instance tient le moteur ;
`queryPosition` rend `nil` sur un moteur arrêté. Test neuf `FairyStaleCommandTests`, vu PLANTER (même signature)
sans la correction ; chacune des deux gardes suffit seule.

**Android : rien à porter.** `FairyEngine.kt` garde UN moteur vivant pour toute la durée de l'app (aucun appel à
`stop()`), les variantes maison sont chargées une fois au démarrage, et chaque position part précédée de son
`setoption UCI_Variant` dans le même appel. Le scénario « commande en attente lue par un moteur neuf » n'y existe pas.

- [ ] Reste commun aux DEUX apps, non traité : si le fichier de définition des variantes ne se charge pas, le moteur
      reste aux échecs ordinaires sans rien dire, et une position à murs le ferait planter de la même façon. Jamais
      observé. Remède possible : borner la recherche de la tour dans `position.cpp` (code du moteur, partagé).
