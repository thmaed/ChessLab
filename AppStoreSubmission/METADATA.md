# Métadonnées App Store Connect — ChessLab

**Version courante : 2.9, build 48 (préparée le 22/12/2026 : fiche 2.9 créée et remplie dans App Store Connect, build 48 NI construit NI téléversé, rien de soumis : attendre l'accord de Thierry ; la 2.8, build 47, est EN VENTE depuis le 15/12/2026)** — « Tous mes puzzles », « Répéter les marqués », Woodpecker « Marqués seulement », leur synchro iCloud (`CD_SyncedOwnPuzzle`, déployé en production le 22/12). Historique de la ligne précédente : **Version courante : 2.8, build 47 (préparée le 10/12/2026, RIEN de téléversé ni de soumis : attendre l'accord de Thierry ; la 2.7, build 45, est EN VENTE ; le build 46 est le TestFlight 2.7.1 de l'essai iOS 17.4, sur la branche `ios17-support`)** — médailles (palmarès, écran « Médailles », carte « Régularité ») et correctif « Puzzles à retenter ». Historique de la ligne précédente : Version courante : 2.7, build 41 (préparée le 06/12/2026, build 41 le 07/12 : arabe relu par la locutrice + prénoms des personnages en lettres arabes + flèches des coups dans le bon sens ; les 38, 39 et 40 sont remplacés ; la 2.6 build 37 est EN VENTE) — historique : 2.5, build 35 (fixés dans `project.pbxproj`). La 2.4 (build 32) est EN VENTE ; le build 33 est chez les testeurs internes de TestFlight (groupe « Test ChessLab ») depuis le 29/11/2026, le 34 (30/11) le remplace, puis le 35 (30/11 au soir : table Stockfish complète, correctif d'un plantage du verdict, roulette / pause, verdict compact, symboles du coup du maître). Voir `RELEASE_NOTES-2.5.md`. **Préparée le 30/11/2026 : fiche à cinq langues, nouveautés, paragraphe « Coup de maître » de la description et notes de révision ; la version n'est PAS soumise à la révision (attendre l'accord de Thierry). Les textes es/de/it attendent une relecture par un locuteur natif.**

> **Variantes régionales (14/11/2026)** — en-AU, en-CA (texte de l'anglais UK), es-MX (texte de es-ES), fr-CA (texte de fr-FR) et **en-US** reprennent le texte de leur langue-source, sans rien réécrire (`VARIANTS` dans `tools/asc/asc.py`). « ChessLab » seul est PRIS en en-US, en allemand et en italien : la fiche américaine s'appelle **« ChessLab: Chess Trainer »**, l'allemande « ChessLab Schach », l'italienne « ChessLab Scacchi ». Le nom sous l'icône reste « ChessLab ». Visuels : es-MX et fr-CA ont leur jeu (celui de es-ES / fr-FR) ; les variantes anglaises reprennent ceux de la langue principale (en-GB).

Tout ce qui suit est à copier-coller directement dans les champs correspondants d'App Store Connect. Les limites de caractères d'Apple sont respectées (vérifiées).

> **Convention d'édition** : dans les blocs à coller, JAMAIS de retour à la ligne à l'intérieur d'un paragraphe — App Store Connect rend chaque saut de ligne tel quel, une césure à 78 colonnes hacherait le texte sur la fiche. Une ligne par paragraphe ; les titres EN CAPITALES gardent leur propre ligne.

> **Révisé le 29/09/2026** — la description annonçait « sept variantes de plus » dans les deux langues, alors que le hub en compte douze depuis la 1.8 : Crazyhouse, Duck Chess, Barricades et Barricades aléatoires y sont entrées sans que la description permanente suive (la fiche Google Play, elle, avait été corrigée le 19/09). Corrigé ici, les deux descriptions vérifiées sous la limite. Captures et aperçus vidéo de la 1.8 conservés — rien du contenu n'a changé.

---

## Nouveautés de cette version — 2.9 (4000 car. max)

C'est le champ « What's New in This Version ». Rédigé pour l'utilisateur final : ce qu'il va sentir, pas ce qui a été refactorisé. Un texte par langue de la fiche (fr-FR, en-GB, es-ES, de-DE, it, pt-BR, pt-PT, ar-SA) ; les langues autres que le français et l'anglais sont de Claude, faute de locuteur natif, à faire relire.

> Version 2.9 (préparée le 22/12/2026, rien de soumis, build 48 non construit) : « Tous mes puzzles » (demande d'un utilisateur) — la liste des puzzles tirés de ses parties, à trier, marquer d'une étoile, supprimer et rejouer —, « Répéter les marqués », Woodpecker « Marqués seulement », leur synchro iCloud, et le correctif du tirage Woodpecker. Les textes de la 2.8 sont dans `RELEASE_NOTES-2.8.md`.

### Français

```
CHESSLAB 2.9

TOUS MES PUZZLES
Dans « Mes erreurs », retrouvez la liste de tous les puzzles tirés de vos parties, triée par date, par thème ou par nombre d'échecs. Touchez un puzzle pour le rejouer tout de suite, marquez d'une étoile ceux que vous voulez travailler et supprimez ceux dont vous n'avez plus besoin.

PUZZLES MARQUÉS
« Répéter les marqués » rejoue seulement vos puzzles étoilés, autant de fois que vous voulez. La méthode Woodpecker peut aussi s'y limiter : choisissez « Marqués seulement » en créant un programme.

ICLOUD
Avec la synchronisation active, vos puzzles, leurs étoiles et leurs suppressions suivent sur vos autres appareils.

WOODPECKER
Un programme créé sur un petit ensemble ne tire plus deux fois le même puzzle.
```

### English

```
CHESSLAB 2.9

ALL MY PUZZLES
In "My mistakes", you will find the list of all the puzzles made from your own games, sorted by date, by theme or by number of misses. Tap a puzzle to replay it right away, star the ones you want to work on and delete the ones you no longer need.

STARRED PUZZLES
"Repeat starred" replays only your starred puzzles, as many times as you like. The Woodpecker method can be limited to them too: choose "Starred only" when you create a programme.

ICLOUD
With sync turned on, your puzzles, their stars and their deletions follow you to your other devices.

WOODPECKER
A programme created from a small set no longer draws the same puzzle twice.
```

### Español

```
CHESSLAB 2.9

TODOS MIS PUZLES
En «Mis errores» encontrarás la lista de todos los puzles sacados de tus partidas, ordenada por fecha, por tema o por número de fallos. Toca un puzle para volver a jugarlo enseguida, marca con estrella los que quieras trabajar y elimina los que ya no necesites.

PUZLES MARCADOS
«Repetir los marcados» vuelve a jugar solo tus puzles marcados, tantas veces como quieras. El método Woodpecker también puede limitarse a ellos: elige «Solo marcados» al crear un programa.

ICLOUD
Con la sincronización activada, tus puzles, sus estrellas y sus eliminaciones te siguen en tus otros dispositivos.

WOODPECKER
Un programa creado con un conjunto pequeño ya no saca dos veces el mismo puzle.
```

### Deutsch

```
CHESSLAB 2.9

ALLE MEINE PUZZLES
Unter „Meine Fehler“ findest du die Liste aller Puzzles aus deinen Partien, sortiert nach Datum, nach Thema oder nach Anzahl der Fehlversuche. Tippe auf ein Puzzle, um es sofort erneut zu spielen, markiere mit einem Stern, was du üben willst, und lösche, was du nicht mehr brauchst.

MARKIERTE PUZZLES
„Markierte wiederholen“ spielt nur deine markierten Puzzles erneut, so oft du willst. Auch die Woodpecker-Methode kann sich darauf beschränken: Wähle „Nur Markierte“, wenn du ein Programm erstellst.

ICLOUD
Bei aktivierter Synchronisierung folgen dir deine Puzzles, ihre Sterne und ihre Löschungen auf deine anderen Geräte.

WOODPECKER
Ein Programm aus einer kleinen Auswahl zieht dasselbe Puzzle nicht mehr zweimal.
```

### Italiano

```
CHESSLAB 2.9

TUTTI I MIEI PUZZLE
In «I miei errori» trovi l'elenco di tutti i puzzle tratti dalle tue partite, ordinato per data, per tema o per numero di errori. Tocca un puzzle per rigiocarlo subito, segna con una stella quelli che vuoi allenare ed elimina quelli che non ti servono più.

PUZZLE CON STELLA
«Ripeti quelli con stella» ripropone solo i tuoi puzzle con stella, quante volte vuoi. Anche il metodo Woodpecker può limitarsi a quelli: scegli «Solo con stella» quando crei un programma.

ICLOUD
Con la sincronizzazione attiva, i tuoi puzzle, le loro stelle e le loro eliminazioni ti seguono sugli altri tuoi dispositivi.

WOODPECKER
Un programma creato su un insieme piccolo non estrae più due volte lo stesso puzzle.
```

### Português (Brasil)

```
CHESSLAB 2.9

TODOS OS MEUS PUZZLES
Em «Meus erros», você encontra a lista de todos os puzzles tirados das suas partidas, ordenada por data, por tema ou por número de erros. Toque em um puzzle para jogá-lo de novo na hora, marque com estrela os que quer treinar e exclua os que não precisa mais.

PUZZLES MARCADOS
«Repetir os marcados» joga de novo apenas os seus puzzles marcados, quantas vezes você quiser. O método Woodpecker também pode se limitar a eles: escolha «Só os marcados» ao criar um programa.

ICLOUD
Com a sincronização ativada, seus puzzles, as estrelas e as exclusões acompanham você nos seus outros aparelhos.

WOODPECKER
Um programa criado a partir de um conjunto pequeno não sorteia mais o mesmo puzzle duas vezes.
```

### Português (Portugal)

```
CHESSLAB 2.9

TODOS OS MEUS PUZZLES
Em «Os meus erros», encontra a lista de todos os puzzles tirados das suas partidas, ordenada por data, por tema ou por número de erros. Toque num puzzle para o jogar de novo de imediato, marque com estrela os que quer treinar e elimine os que já não precisa.

PUZZLES MARCADOS
«Repetir os marcados» volta a jogar apenas os seus puzzles marcados, quantas vezes quiser. O método Woodpecker também pode limitar-se a eles: escolha «Só os marcados» ao criar um programa.

ICLOUD
Com a sincronização ativada, os seus puzzles, as estrelas e as eliminações acompanham-no nos seus outros dispositivos.

WOODPECKER
Um programa criado a partir de um conjunto pequeno já não sorteia duas vezes o mesmo puzzle.
```

### العربية

```
ChessLab 2.9

كل ألغازي
في «أخطائي» تجد قائمة بكل الألغاز المأخوذة من مبارياتك، مرتبة حسب التاريخ أو الموضوع أو عدد الإخفاقات. المس لغزًا لتعيد لعبه فورًا، وضع نجمة على ما تريد التدرب عليه، واحذف ما لم تعد تحتاج إليه.

الألغاز المميزة بنجمة
«كرّر المميزة بنجمة» يعيد ألغازك المميزة بنجمة فقط، بقدر ما تشاء. ويمكن لطريقة Woodpecker أن تقتصر عليها أيضًا: اختر «المميزة بنجمة فقط» عند إنشاء برنامج.

iCloud
عند تفعيل المزامنة، تنتقل ألغازك ونجومها وما حذفته منها إلى أجهزتك الأخرى.

Woodpecker
البرنامج المُنشأ من مجموعة صغيرة لم يعد يسحب اللغز نفسه مرتين.
```

---

## Français (langue principale)

**Nom de l'app** (30 car. max) :
```
ChessLab
```

**Sous-titre** (30 car. max — 30 utilisés) :
```
Jeu d'échecs, analyse, puzzles
```
_29/10/2026 (ASO) : les mots que l'on CHERCHE (« jeu d'échecs », « analyse », « puzzles ») plutôt
qu'une formule ; ils comptent comme mots-clés, qui n'ont donc plus à les répéter. Pas de « gratuit »
ici : Apple refuse les informations tarifaires dans le sous-titre et les mots-clés (règle 2.3.7)._

**Mots-clés** (100 car. max — 95 utilisés, séparés par des virgules, sans espace) :
```
stockfish,maia,tactique,ouverture,finale,entrainement,chess960,coach,elo,pgn,adversaire,scanner
```

**Texte promotionnel** (170 car. max — modifiable sans nouvelle revue) :
_En ligne sur la 2.0 depuis le 29/10/2026 avec « plus de 100 000 puzzles » (la 2.0 en a 106 094) ;
le texte ci-dessous, à 130 000, part avec la version suivante._
```
Sans publicité, sans compte, sans pistage. Neuf adversaires qui jouent comme des humains, l'analyse Stockfish et plus de 130 000 puzzles — tout sur votre appareil.
```

**Description** (4000 car. max) :
```
Entièrement gratuite, sans publicité, sans compte : rien ne quitte votre appareil.

ChessLab est un compagnon d'échecs complet pour iPhone et iPad : jouer, analyser, s'entraîner et expérimenter, avec Stockfish intégré, sans jamais quitter l'app.

DES ADVERSAIRES QUI JOUENT COMME DES HUMAINS
Neuf personnages joués par Maia-3, un réseau entraîné sur des millions de parties humaines : il ne cherche pas le meilleur coup, il joue celui qu'un humain de ce niveau jouerait, gaffes comprises. Chacun a son style, son répertoire et son tempérament, et un niveau réglable sur l'échelle humaine. Ou affrontez Stockfish, du débutant (~900 Elo) au maximum (~3190). Pendule en option, indice, alerte avant un coup risqué et barre d'évaluation à volonté.

ANALYSER ET COMPRENDRE
Chaque coup est classé (imprécision, erreur, gaffe, coup brillant…), chaque joueur reçoit sa précision, et l'app dit pourquoi un coup était mauvais. Le Coach ajoute la part des joueurs de votre niveau qui le jouent. À la fin, elle propose de transformer vos erreurs et vos mats manqués en puzzles. Entrée par PGN, FEN, éditeur de position ou scanner photo.

SÉANCE DU JOUR
Chaque jour, ce qu'il faut revoir : positions d'ouverture dues, puzzles ratés, une finale. Une série de jours et des médailles pour tenir la durée.

OUVERTURES
58 ouvertures rédigées à la main (multilingues) et relues au moteur : chaque coup est expliqué, des flèches colorées relient le plateau à la liste, et la répétition espacée les ancre. Importez aussi vos propres répertoires en PGN.

FINALES
78 cours prouvés par table de finales : aucun coup enseigné ne lâche le gain, aucune défense proposée ne perd la nulle. Et l'entraînement libre, où tout coup qui préserve le verdict est accepté.

PUZZLES
Plus de 130 000 problèmes de la base Lichess, filtrables par niveau et par thème, plus les vôtres : tirés de vos erreurs, ou importés de vos propres fichiers PGN. Cote personnelle et « À mon niveau ». Et « Contre la montre » : trois minutes, autant de problèmes que possible.

IMPORTER SES PARTIES
Lichess ou Chess.com : saisissez votre pseudo, filtrez par période, cadence ou couleur, cochez les parties à garder. Seul le pseudo est envoyé ; les parties sont ensuite analysées sur le téléphone et vos erreurs deviennent des puzzles.

COUP DE MAÎTRE
Rejouez l'une des 1 142 parties de maîtres, des parties célèbres aux championnats d'aujourd'hui, en cachant la suite : devinez chaque coup, et Stockfish dit si le vôtre valait celui du maître.

VARIANTES ET PLUS
Chess960 et onze variantes contre l'ordinateur (Roi de la colline, Trois échecs, Horde, Atomique, Crazyhouse, Duck Chess, Barricades…), chacune avec sa propre analyse. Mode deux joueurs, et Laboratoire pour comparer deux réglages de Stockfish.

VOIX, À L'AVEUGLE ET VISUALISATION
Dictez vos coups (« cavalier f3 », « petit roque », « annule ») : la voix est reconnue sur l'appareil, sans réseau, et n'est jamais enregistrée. Jouez à l'aveugle, pièces cachées en tout ou partie, avec un « Coup d'œil » compté. Et entraînez-vous à voir l'échiquier dans votre tête avec le module Visualisation, en cinq marches.

IPHONE ET IPAD
Grand échiquier et panneaux côte à côte sur iPad, clavier et trackpad, portrait et paysage. En français, anglais, espagnol, allemand, italien et portugais. Synchronisation iCloud optionnelle, désactivée par défaut.

VIE PRIVÉE
Hors ligne par défaut : aucun serveur ChessLab, aucune mesure d'audience, aucune publicité. Vos parties restent sur votre appareil. Seule exception : l'import de vos parties Lichess ou Chess.com, que vous lancez vous-même et qui n'envoie que votre pseudo.

ChessLab intègre le moteur Stockfish (licence GPLv3), le réseau Maia-3 de l'Université de Toronto (licence AGPLv3) et des jeux de pièces vectorielles libres — cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) et merida (GPLv2+). Code source complet et mentions de licence disponibles depuis l'app (Réglages → Licences).
```

---

## English (secondary localization — App Store Connect: "English (U.K.)", en-GB — la fiche a toujours été en anglais britannique ; un « English (U.S.) » neuf est refusé, le nom « ChessLab » y étant pris par une autre app)

**Name** (30 char. max):
```
ChessLab
```

**Subtitle** (30 char. max — 29 used):
```
Chess game, analysis, puzzles
```

**Keywords** (100 char. max — 97 used):
```
stockfish,maia,tactics,openings,endgame,training,chess960,coach,elo,pgn,opponent,scanner,variants
```

**Promotional text** (170 char. max):
```
No ads, no account, no tracking. Nine opponents who play like humans, Stockfish analysis and over 130,000 puzzles — all on your device.
```

**Description** (4000 char. max):
```
Completely free, no ads, no account: nothing leaves your device.

ChessLab is a complete chess companion for iPhone and iPad: play, analyse, train and experiment, with Stockfish built in, without ever leaving the app.

OPPONENTS THAT PLAY LIKE HUMANS
Nine characters played by Maia-3, a network trained on millions of human games: it does not look for the best move, it plays the one a human of that level would play, blunders included. Each has a style, a repertoire and a temperament, and a level set on the human scale. Or take on Stockfish, from beginner (~900 Elo) to maximum (~3190). Optional clock, hints, a warning before risky moves and an evaluation bar, all on demand.

ANALYSE AND UNDERSTAND
Every move is graded (inaccuracy, mistake, blunder, brilliant…), each player gets an accuracy score, and the app tells you why a move was bad. The Coach adds the share of players at your level who play it. At the end, it offers to turn your mistakes and missed mates into puzzles. Load a game by PGN, FEN, position editor or photo scanner.

DAILY SESSION
Every day, what to review: opening positions that are due, missed puzzles, an endgame. A streak of days and medals to keep you going.

OPENINGS
58 hand-written openings (multilingual), checked against the engine: every move is explained, coloured arrows tie the board to the move list, and spaced repetition makes them stick. Import your own repertoires as PGN too.

ENDGAMES
78 courses proven by endgame tablebases: no move taught gives up a win, no defence offered loses a draw. Plus free training, where any move that keeps the verdict is accepted.

PUZZLES
Over 130,000 problems from the Lichess database, filtered by level and theme, plus your own: drawn from your mistakes, or imported from your own PGN files. Personal rating and “At my level”. Plus “Against the clock”: three minutes, as many problems as you can.

IMPORT YOUR GAMES
Lichess or Chess.com: enter your username, filter by period, time control or colour, tick the games to keep. Only the username is sent; the games are then analysed on your phone and your mistakes become puzzles.

MASTERSTROKE
Replay one of 1,142 master games, from famous games to today's championships, with the moves hidden: guess each move, and Stockfish tells you whether yours was as good as the master's.

VARIANTS AND MORE
Chess960 and eleven variants against the computer (King of the Hill, Three-Check, Horde, Atomic, Crazyhouse, Duck Chess, Barricades…), each with its own analysis. Two-player mode, and a Laboratory to compare two Stockfish settings.

VOICE, BLINDFOLD AND VISUALIZATION
Say your moves (“knight f3”, “castles kingside”, “undo”): your voice is recognised on the device, without the network, and is never recorded. Play blindfold, with pieces hidden in whole or in part and a counted “Peek”. And train yourself to see the board in your head with the Visualization module, in five steps.

IPHONE AND IPAD
A large board with side-by-side panels on iPad, keyboard and trackpad, portrait and landscape. In French, English, Spanish, German, Italian and Portuguese. Optional iCloud sync, off by default.

PRIVACY
Offline by default: no ChessLab server, no analytics, no ads. Your games stay on your device. The one exception is importing your Lichess or Chess.com games, which you start yourself and which sends only your username.

ChessLab embeds the Stockfish engine (GPLv3 license), the University of Toronto's Maia-3 network (AGPLv3 license) and free vector piece sets — cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) and merida (GPLv2+). Full source code and license notices are available from within the app (Settings → Licenses).
```

---

## Español (España) — es-ES (2.3 — localisation à ajouter dans App Store Connect ; relue le 14/11/2026 par Claude Opus 5.5, faute de locuteur natif)

**Nombre** (30 car. max) :
```
ChessLab
```

**Subtítulo** (30 car. max — 26 utilisés) :
```
Ajedrez, análisis y puzles
```

**Palabras clave** (100 car. max — 90 utilisés) :
```
stockfish,maia,táctica,apertura,finales,entrenamiento,chess960,coach,elo,pgn,rival,escáner
```

**Texto promocional** (170 car. max — 149 utilisés) :
```
Sin publicidad, sin cuenta, sin rastreo. Nueve rivales que juegan como humanos, el análisis de Stockfish y más de 130 000 puzles: todo en tu dispositivo.
```

**Descripción** (4000 car. max — 2888 utilisés) :
```
Totalmente gratuita, sin publicidad, sin cuenta: nada sale de tu dispositivo.

ChessLab es un compañero de ajedrez completo para iPhone y iPad: jugar, analizar, entrenar y experimentar, con Stockfish integrado, sin salir nunca de la app.

ADVERSARIOS QUE JUEGAN COMO HUMANOS
Nueve personajes interpretados por Maia-3, una red entrenada con millones de partidas humanas: no busca la mejor jugada, sino la que jugaría un humano de ese nivel, errores incluidos. Cada uno tiene su estilo, su repertorio y su temperamento, y un nivel ajustable en la escala humana. O enfréntate a Stockfish, del principiante (~900 Elo) al máximo (~3190). Reloj opcional, pista, aviso antes de una jugada arriesgada y barra de evaluación a voluntad.

ANALIZAR Y ENTENDER
Cada jugada se clasifica (imprecisión, error, error grave, jugada brillante…), cada jugador recibe su precisión y la app explica por qué una jugada era mala. El Coach añade la proporción de jugadores de tu nivel que la juegan. Al final propone convertir tus errores y tus mates perdidos en puzles. Entrada por PGN, FEN, editor de posiciones o escáner de fotos.

SESIÓN DIARIA
Cada día, lo que hay que repasar: posiciones de apertura pendientes, puzles fallados, un final. Una racha de días y medallas para mantener el ritmo.

APERTURAS
58 aperturas escritas a mano (en seis idiomas) y revisadas con el motor: cada jugada se explica, unas flechas de colores unen el tablero con la lista y la repetición espaciada las fija. Importa también tus propios repertorios en PGN.

FINALES
78 cursos demostrados con tablas de finales: ninguna jugada enseñada deja escapar la victoria, ninguna defensa propuesta pierde las tablas. Y el entrenamiento libre, donde se acepta toda jugada que conserve el veredicto.

PUZLES
Más de 130 000 problemas de la base de Lichess, filtrables por nivel y por tema, más los tuyos: sacados de tus errores o importados de tus propios archivos PGN. Puntuación personal y «A mi nivel». Y «Contrarreloj»: tres minutos, tantos problemas como puedas.

IMPORTAR TUS PARTIDAS
Lichess o Chess.com: escribe tu nombre de usuario, filtra por periodo, ritmo o color y marca las partidas que quieres guardar. Solo se envía el nombre de usuario; después las partidas se analizan en el teléfono y tus errores se convierten en puzles.

JUGADA MAESTRA
Repite una de las 1142 partidas de maestros, de las partidas célebres a los campeonatos de hoy, con la continuación oculta: adivina cada jugada y Stockfish te dice si la tuya valía tanto como la del maestro.

VARIANTES Y MÁS
Chess960 y once variantes contra el ordenador (Rey de la colina, Tres jaques, Horda, Atómico, Crazyhouse, Duck Chess, Barricadas…), cada una con su propio análisis. Modo de dos jugadores y Laboratorio para comparar dos ajustes de Stockfish.

VOZ, A CIEGAS Y VISUALIZACIÓN
Di tus jugadas («caballo f3», «enroque corto», «deshacer»): tu voz se reconoce en el dispositivo, sin red, y nunca se graba. Juega a ciegas, con las piezas ocultas en todo o en parte y un «Vistazo» contado. Y entrénate para ver el tablero en la cabeza con el módulo Visualización, en cinco peldaños.

IPHONE Y IPAD
Tablero grande y paneles lado a lado en iPad, teclado y trackpad, vertical y horizontal. En francés, inglés, español, alemán, italiano y portugués. Sincronización iCloud opcional, desactivada por defecto.

PRIVACIDAD
Sin conexión por defecto: ningún servidor de ChessLab, ninguna medición de audiencia, ninguna publicidad. Tus partidas se quedan en tu dispositivo.

ChessLab integra el motor Stockfish (licencia GPLv3), la red Maia-3 de la Universidad de Toronto (licencia AGPLv3) y juegos de piezas vectoriales libres: cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) y merida (GPLv2+). Código fuente completo y avisos de licencia disponibles desde la app (Ajustes → Licencias).
```

---

## Deutsch — de-DE (2.3 — localisation à ajouter dans App Store Connect ; relue le 14/11/2026 par Claude Opus 5.5, faute de locuteur natif)

**Name** (30 car. max — « ChessLab » seul est déjà pris par une autre app en allemand, constaté le 14/11/2026, comme en en-US) :
```
ChessLab Schach
```

**Untertitel** (30 car. max — 24 utilisés) :
```
Schach, Analyse, Puzzles
```

**Schlüsselwörter** (100 car. max — 87 utilisés) :
```
stockfish,maia,taktik,eröffnung,endspiel,training,chess960,coach,elo,pgn,gegner,scanner
```

**Werbetext** (170 car. max — 148 utilisés) :
```
Ohne Werbung, ohne Konto, ohne Tracking. Neun Gegner, die wie Menschen spielen, die Stockfish-Analyse und über 130 000 Puzzles – alles auf deinem Gerät.
```

**Beschreibung** (4000 car. max — 2985 utilisés) :
```
Völlig kostenlos, ohne Werbung, ohne Konto: Nichts verlässt dein Gerät.

ChessLab ist ein kompletter Schachbegleiter für iPhone und iPad: spielen, analysieren, trainieren und experimentieren – mit eingebautem Stockfish, ohne die App je zu verlassen.

GEGNER, DIE WIE MENSCHEN SPIELEN
Neun Charaktere, gespielt von Maia-3, einem Netz, das auf Millionen menschlicher Partien trainiert wurde: Es sucht nicht den besten Zug, sondern den, den ein Mensch dieser Stärke spielen würde – Patzer inklusive. Jeder hat seinen Stil, sein Repertoire und sein Temperament, mit einstellbarer Stärke auf der menschlichen Skala. Oder tritt gegen Stockfish an, vom Anfänger (~900 Elo) bis zum Maximum (~3190). Optionale Uhr, Hinweis, Warnung vor einem riskanten Zug und Bewertungsbalken nach Wunsch.

ANALYSIEREN UND VERSTEHEN
Jeder Zug wird bewertet (Ungenauigkeit, Fehler, Patzer, brillanter Zug …), jeder Spieler erhält seine Genauigkeit, und die App sagt, warum ein Zug schlecht war. Der Coach ergänzt den Anteil der Spieler deiner Stufe, die ihn spielen. Am Ende schlägt sie vor, deine Fehler und verpassten Matts in Puzzles zu verwandeln. Eingabe per PGN, FEN, Stellungseditor oder Foto-Scanner.

TAGESTRAINING
Jeden Tag das, was zu wiederholen ist: fällige Eröffnungsstellungen, verfehlte Puzzles, ein Endspiel. Eine Tagesserie und Medaillen helfen dir, dranzubleiben.

ERÖFFNUNGEN
58 von Hand geschriebene Eröffnungen (in sechs Sprachen), von der Engine geprüft: Jeder Zug wird erklärt, farbige Pfeile verbinden Brett und Liste, und die verteilte Wiederholung verankert sie. Importiere auch eigene Repertoires als PGN.

ENDSPIELE
78 mit Endspieltabellen bewiesene Kurse: Kein gelehrter Zug gibt den Gewinn aus der Hand, keine empfohlene Verteidigung verliert das Remis. Dazu das freie Training, in dem jeder Zug zählt, der das Urteil bewahrt.

PUZZLES
Mehr als 130 000 Aufgaben aus der Lichess-Datenbank, filterbar nach Stufe und Thema, plus deine eigenen: aus deinen Fehlern erzeugt oder aus eigenen PGN-Dateien importiert. Persönliche Wertung und „Auf meiner Stufe“. Dazu „Gegen die Uhr“: drei Minuten, so viele Aufgaben wie möglich.

PARTIEN IMPORTIEREN
Lichess oder Chess.com: dein Benutzername, Filter (Zeitraum, Bedenkzeit, Farbe), und deine Fehler werden zu Puzzles. Nur der Benutzername wird gesendet.

MEISTERZUG
Spiele eine von 1.142 Meisterpartien nach, von berühmten Partien bis zu den Meisterschaften von heute, ohne die Fortsetzung zu sehen: Errate jeden Zug, und Stockfish sagt dir, ob deiner so gut war wie der des Meisters.

VARIANTEN UND MEHR
Chess960 und elf Varianten gegen den Computer (King of the Hill, Drei-Schach, Horde, Atomschach, Crazyhouse, Duck Chess, Barrikaden …), jede mit eigener Analyse. Zwei-Spieler-Modus und Labor, um zwei Stockfish-Einstellungen zu vergleichen.

SPRACHE, BLIND SPIELEN UND VISUALISIERUNG
Sag deine Züge („Springer f3“, „kurze Rochade“, „zurück“): Deine Stimme wird auf dem Gerät erkannt, ohne Netzwerk, und nie gespeichert. Spiele blind, mit ganz oder teilweise verdeckten Figuren und einem gezählten „Blick“. Und übe, das Brett im Kopf zu sehen, mit dem Modul Visualisierung, in fünf Stufen.

IPHONE UND IPAD
Großes Brett und Bedienfelder nebeneinander auf dem iPad, Tastatur und Trackpad, Hoch- und Querformat. Auf Französisch, Englisch, Spanisch, Deutsch, Italienisch und Portugiesisch. Optionale iCloud-Synchronisierung, standardmäßig aus.

DATENSCHUTZ
Standardmäßig offline: kein ChessLab-Server, keine Reichweitenmessung, keine Werbung. Deine Partien bleiben auf deinem Gerät. Einzige Ausnahme: der Import deiner Lichess- oder Chess.com-Partien, den du selbst startest und der nur deinen Benutzernamen sendet.

ChessLab enthält die Engine Stockfish (Lizenz GPLv3), das Netz Maia-3 der University of Toronto (Lizenz AGPLv3) und freie Vektor-Figurensätze: cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) und merida (GPLv2+). Vollständiger Quellcode und Lizenzhinweise sind in der App abrufbar (Einstellungen → Lizenzen).
```

---

## Italiano — it (2.3 — localisation à ajouter dans App Store Connect ; relue le 14/11/2026 par Claude Opus 5.5, faute de locuteur natif)

**Nome** (30 car. max — « ChessLab » seul est déjà pris par une autre app en italien, constaté le 14/11/2026 ; le code de langue Apple est `it`, pas `it-IT`) :
```
ChessLab Scacchi
```

**Sottotitolo** (30 car. max — 24 utilisés) :
```
Scacchi, analisi, puzzle
```

**Parole chiave** (100 car. max — 92 utilisés) :
```
stockfish,maia,tattica,apertura,finale,allenamento,chess960,coach,elo,pgn,avversario,scanner
```

**Testo promozionale** (170 car. max — 154 utilisés) :
```
Senza pubblicità, senza account, senza tracciamento. Nove avversari che giocano come umani, l'analisi Stockfish e oltre 130 000 puzzle: tutto sul tuo dispositivo.
```

**Descrizione** (4000 car. max — 2987 utilisés) :
```
Totalmente gratuita, senza pubblicità, senza account: nulla esce dal tuo dispositivo.

ChessLab è un compagno di scacchi completo per iPhone e iPad: giocare, analizzare, allenarsi e sperimentare, con Stockfish integrato, senza mai uscire dall'app.

AVVERSARI CHE GIOCANO COME UMANI
Nove personaggi interpretati da Maia-3, una rete addestrata su milioni di partite umane: non cerca la mossa migliore, ma quella che giocherebbe un umano di quel livello, errori compresi. Ognuno ha il suo stile, il suo repertorio e il suo temperamento, e un livello regolabile sulla scala umana. Oppure affronta Stockfish, dal principiante (~900 Elo) al massimo (~3190). Orologio facoltativo, suggerimento, avviso prima di una mossa rischiosa e barra di valutazione a piacere.

ANALIZZARE E CAPIRE
Ogni mossa è classificata (imprecisione, errore, errore grave, mossa brillante…), ogni giocatore riceve la sua precisione e l'app spiega perché una mossa era debole. Il Coach aggiunge la quota di giocatori del tuo livello che la giocano. Alla fine propone di trasformare i tuoi errori e i tuoi matti mancati in puzzle. Inserimento tramite PGN, FEN, editor di posizioni o scanner di foto.

SESSIONE DEL GIORNO
Ogni giorno, ciò che c'è da ripassare: posizioni d'apertura in scadenza, puzzle sbagliati, un finale. Una serie di giorni e medaglie per mantenere il ritmo.

APERTURE
58 aperture scritte a mano (in sei lingue) e riviste con il motore: ogni mossa è spiegata, frecce colorate collegano la scacchiera all'elenco e la ripetizione dilazionata le fissa. Importa anche i tuoi repertori in PGN.

FINALI
78 corsi dimostrati con le tablebase dei finali: nessuna mossa insegnata lascia sfuggire la vittoria, nessuna difesa proposta perde la patta. E l'allenamento libero, dove si accetta ogni mossa che conserva il verdetto.

PUZZLE
Oltre 130 000 problemi dal database di Lichess, filtrabili per livello e per tema, più i tuoi: tratti dai tuoi errori o importati dai tuoi file PGN. Punteggio personale e «Al mio livello». E «Contro il tempo»: tre minuti, più problemi che puoi.

IMPORTA LE TUE PARTITE
Lichess o Chess.com: inserisci il tuo nome utente, filtra per periodo, cadenza o colore e spunta le partite da tenere. Viene inviato solo il nome utente; i tuoi errori diventano puzzle.

MOSSA DA MAESTRO
Rigioca una delle 1.142 partite di maestri, dalle partite celebri ai campionati di oggi, senza vedere il seguito: indovina ogni mossa e Stockfish ti dice se la tua valeva quella del maestro.

VARIANTI E ALTRO
Chess960 e undici varianti contro il computer (Re della collina, Tre scacchi, Orda, Atomico, Crazyhouse, Duck Chess, Barricate…), ognuna con la propria analisi. Modalità a due giocatori e Laboratorio per confrontare due impostazioni di Stockfish.

VOCE, ALLA CIECA E VISUALIZZAZIONE
Di' le tue mosse («cavallo f3», «arrocco corto», «annulla»): la voce viene riconosciuta sul dispositivo, senza rete, e non viene mai registrata. Gioca alla cieca, con i pezzi nascosti in tutto o in parte e una «Sbirciata» contata. E allenati a vedere la scacchiera nella testa con il modulo Visualizzazione, in cinque gradini.

IPHONE E IPAD
Scacchiera grande e pannelli affiancati su iPad, tastiera e trackpad, verticale e orizzontale. In francese, inglese, spagnolo, tedesco, italiano e portoghese. Sincronizzazione iCloud facoltativa, disattivata per impostazione predefinita.

PRIVACY
Offline per impostazione predefinita: nessun server ChessLab, nessuna misurazione del pubblico, nessuna pubblicità. Le tue partite restano sul tuo dispositivo. Unica eccezione: l'importazione delle tue partite di Lichess o Chess.com, che avvii tu e che invia soltanto il tuo nome utente.

ChessLab integra il motore Stockfish (licenza GPLv3), la rete Maia-3 dell'Università di Toronto (licenza AGPLv3) e set di pezzi vettoriali liberi: cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) e merida (GPLv2+). Codice sorgente completo e avvisi di licenza disponibili dall'app (Impostazioni → Licenze).
```

---

## Português (Brasil) — pt-BR (2.6 — localisation à ajouter dans App Store Connect ; rédigée le 04/12/2026 par Claude Sonnet 5.5, faute de locuteur natif — À FAIRE RELIRE)

**Nome** (30 car. max — « ChessLab » seul est pris par d'autres apps en anglais, allemand et italien ; vérifier sa disponibilité en pt-BR, sinon ce nom avec le suffixe de la langue, comme « ChessLab Schach » / « ChessLab Scacchi » ; le code de langue Apple est `pt-BR`) :
```
ChessLab Xadrez
```

**Subtítulo** (30 car. max — 24 utilisés) :
```
Xadrez, análise, puzzles
```

**Palavras-chave** (100 car. max — 92 utilisés) :
```
stockfish,maia,tática,abertura,final,treino,chess960,coach,elo,pgn,adversário,scanner,lances
```

**Texto promocional** (170 car. max — 147 utilisés) :
```
Sem anúncios, sem conta, sem rastreamento. Nove adversários que jogam como humanos, a análise do Stockfish e mais de 130 mil puzzles: tudo no seu aparelho.
```

**Descrição** (4000 car. max — 3365 utilisés) :
```
Totalmente gratuito, sem anúncios, sem conta: nada sai do seu aparelho.

O ChessLab é um companheiro de xadrez completo para iPhone e iPad: jogar, analisar, treinar e experimentar, com o Stockfish integrado, sem nunca sair do app.

ADVERSÁRIOS QUE JOGAM COMO HUMANOS
Nove personagens jogados pelo Maia-3, uma rede treinada com milhões de partidas humanas: ele não procura o melhor lance, mas aquele que um humano desse nível jogaria, erros incluídos. Cada um tem seu estilo, seu repertório e seu temperamento, e um nível ajustável na escala humana. Ou enfrente o Stockfish, do iniciante (~900 Elo) ao máximo (~3190). Relógio opcional, dica, alerta antes de um lance arriscado e barra de avaliação à vontade.

ANALISAR E ENTENDER
Cada lance é classificado (imprecisão, erro, erro grave, lance brilhante…), cada jogador recebe sua precisão e o app explica por que um lance era fraco. O Coach acrescenta a parte dos jogadores do seu nível que o jogam. No fim, propõe transformar seus erros e seus mates perdidos em puzzles. Entrada por PGN, FEN, editor de posição ou scanner de foto.

SESSÃO DO DIA
Todo dia, o que há para revisar: posições de abertura pendentes, puzzles errados, um final. Uma sequência de dias e medalhas para manter o ritmo.

ABERTURAS
58 aberturas escritas à mão (em seis idiomas) e revisadas pelo motor: cada lance é explicado, setas coloridas ligam o tabuleiro à lista e a repetição espaçada as fixa. Importe também seus repertórios em PGN.

FINAIS
78 cursos provados por tablebase de finais: nenhum lance ensinado deixa escapar a vitória, nenhuma defesa proposta perde o empate. E o treino livre, em que se aceita todo lance que preserva o veredito.

PUZZLES
Mais de 130 mil problemas da base do Lichess, filtráveis por nível e por tema, mais os seus: tirados dos seus erros ou importados dos seus arquivos PGN. Pontuação pessoal e «No meu nível». E «Contra o relógio»: três minutos, quantos problemas puder.

IMPORTAR SUAS PARTIDAS
Lichess ou Chess.com: digite seu nome de usuário, filtre por período, ritmo ou cor e marque as partidas que quer guardar. Só o nome de usuário é enviado; depois as partidas são analisadas no celular e seus erros viram puzzles.

LANCE DE MESTRE
Reveja uma das 1.142 partidas de mestres, das famosas aos campeonatos de hoje, sem ver a sequência: adivinhe cada lance e o Stockfish diz se o seu valia o do mestre.

VARIANTES E MAIS
Chess960 e onze variantes contra o computador (Rei da Colina, Três Xeques, Horda, Atômico, Crazyhouse, Duck Chess, Barricadas…), cada uma com a própria análise. Modo a dois jogadores e Laboratório para comparar dois ajustes do Stockfish.

VOZ, ÀS CEGAS E VISUALIZAÇÃO
Diga seus lances («cavalo f3», «roque pequeno», «desfazer»): a voz é reconhecida no aparelho, sem rede, e nunca é gravada. Jogue às cegas, com as peças escondidas em parte ou totalmente e uma «Espiada» contada. E treine para ver o tabuleiro de cabeça com o módulo Visualização, em cinco degraus.

IPHONE E IPAD
Tabuleiro grande e painéis lado a lado no iPad, teclado e trackpad, vertical e horizontal. Em francês, inglês, espanhol, alemão, italiano e português. Sincronização iCloud opcional, desativada por padrão.

PRIVACIDADE
Offline por padrão: nenhum servidor ChessLab, nenhuma medição de audiência, nenhuma publicidade. Suas partidas ficam no seu aparelho. Única exceção: a importação das suas partidas do Lichess ou do Chess.com, que você inicia e que envia apenas o seu nome de usuário.

O ChessLab integra o motor Stockfish (licença GPLv3), a rede Maia-3 da Universidade de Toronto (licença AGPLv3) e conjuntos de peças vetoriais livres: cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) e merida (GPLv2+). Código-fonte completo e avisos de licença disponíveis no app (Ajustes → Licenças).
```

---

## Português (Portugal) — pt-PT (2.6 — localisation à ajouter dans App Store Connect ; rédigée le 04/12/2026 par Claude Sonnet 5.5, faute de locuteur natif — À FAIRE RELIRE ; le texte de l'APP a lui aussi sa variante pt-PT, tirée du brésilien par règles le 04/12/2026 : à faire relire)

**Nome** (30 car. max — même remarque que le pt-BR sur la disponibilité de « ChessLab » ; code de langue Apple `pt-PT`) :
```
ChessLab Xadrez
```

**Subtítulo** (30 car. max — 24 utilisés) :
```
Xadrez, análise, puzzles
```

**Palavras-chave** (100 car. max — 92 utilisés) :
```
stockfish,maia,tática,abertura,final,treino,chess960,coach,elo,pgn,adversário,scanner,lances
```

**Texto promocional** (170 car. max — 152 utilisés) :
```
Sem publicidade, sem conta, sem rastreio. Nove adversários que jogam como humanos, a análise do Stockfish e mais de 130 mil puzzles: tudo no seu dispositivo.
```

**Descrição** (4000 car. max — 3469 utilisés) :
```
Totalmente gratuita, sem publicidade, sem conta: nada sai do seu dispositivo.

O ChessLab é um companheiro de xadrez completo para iPhone e iPad: jogar, analisar, treinar e experimentar, com o Stockfish integrado, sem nunca sair da aplicação.

ADVERSÁRIOS QUE JOGAM COMO HUMANOS
Nove personagens jogadas pelo Maia-3, uma rede treinada com milhões de partidas humanas: não procura o melhor lance, mas aquele que um humano desse nível jogaria, erros incluídos. Cada uma tem o seu estilo, o seu repertório e o seu temperamento, e um nível ajustável na escala humana. Ou defronte o Stockfish, do principiante (~900 Elo) ao máximo (~3190). Relógio opcional, dica, alerta antes de um lance arriscado e barra de avaliação à vontade.

ANALISAR E PERCEBER
Cada lance é classificado (imprecisão, erro, erro grave, lance brilhante…), cada jogador recebe a sua precisão e a aplicação explica porque é que um lance era fraco. O Coach acrescenta a parte dos jogadores do seu nível que o jogam. No fim, propõe transformar os seus erros e os seus mates falhados em puzzles. Entrada por PGN, FEN, editor de posição ou scanner de fotografia.

SESSÃO DO DIA
Todos os dias, o que há para rever: posições de abertura pendentes, puzzles falhados, um final. Uma sequência de dias e medalhas para manter o ritmo.

ABERTURAS
58 aberturas escritas à mão (em seis línguas) e revistas pelo motor: cada lance é explicado, setas coloridas ligam o tabuleiro à lista e a repetição espaçada fixa-as. Importe também os seus repertórios em PGN.

FINAIS
78 cursos provados por tablebase de finais: nenhum lance ensinado deixa fugir a vitória, nenhuma defesa proposta perde o empate. E o treino livre, em que se aceita todo o lance que preserva o veredicto.

PUZZLES
Mais de 130 mil problemas da base do Lichess, filtráveis por nível e por tema, mais os seus: tirados dos seus erros ou importados dos seus ficheiros PGN. Pontuação pessoal e «No meu nível». E «Contra o relógio»: três minutos, tantos problemas quantos conseguir.

IMPORTAR AS SUAS PARTIDAS
Lichess ou Chess.com: introduza o seu nome de utilizador, filtre por período, ritmo ou cor e assinale as partidas que quer guardar. Só o nome de utilizador é enviado; depois as partidas são analisadas no telemóvel e os seus erros passam a puzzles.

LANCE DE MESTRE
Reveja uma das 1.142 partidas de mestres, das famosas aos campeonatos de hoje, sem ver a sequência: adivinhe cada lance e o Stockfish diz se o seu valia o do mestre.

VARIANTES E MAIS
Chess960 e onze variantes contra o computador (Rei da Colina, Três Xeques, Horda, Atómico, Crazyhouse, Duck Chess, Barricadas…), cada uma com a sua própria análise. Modo a dois jogadores e Laboratório para comparar duas definições do Stockfish.

VOZ, ÀS CEGAS E VISUALIZAÇÃO
Diga os seus lances («cavalo f3», «roque pequeno», «desfazer»): a voz é reconhecida no dispositivo, sem rede, e nunca é gravada. Jogue às cegas, com as peças escondidas em parte ou totalmente e uma «Espreitadela» contada. E treine a ver o tabuleiro de cabeça com o módulo Visualização, em cinco degraus.

IPHONE E IPAD
Tabuleiro grande e painéis lado a lado no iPad, teclado e trackpad, vertical e horizontal. Em francês, inglês, espanhol, alemão, italiano e português. Sincronização iCloud opcional, desativada por predefinição.

PRIVACIDADE
Offline por predefinição: nenhum servidor ChessLab, nenhuma medição de audiência, nenhuma publicidade. As suas partidas ficam no seu dispositivo. Única exceção: a importação das suas partidas do Lichess ou do Chess.com, iniciada por si e que envia apenas o seu nome de utilizador.

O ChessLab integra o motor Stockfish (licença GPLv3), a rede Maia-3 da Universidade de Toronto (licença AGPLv3) e conjuntos de peças vetoriais livres: cburnett (GPLv2+/CC BY-SA), chessnut (Apache 2.0) e merida (GPLv2+). Código-fonte completo e avisos de licença disponíveis na aplicação (Definições → Licenças).
```

---

## العربية — ar-SA (إصدار قادم — localisation à ajouter dans App Store Connect ; rédigée le 06/12/2026 par Claude Sonnet 5.5, faute de locuteur natif — À FAIRE RELIRE ; le nom « ChessLab » seul n'a pas été vérifié en arabe, d'où « ChessLab شطرنج » ; le code de langue Apple est `ar-SA`)

**Nom** (30 car. max — 14 utilisés) :
```
ChessLab شطرنج
```

**العنوان الفرعي** (30 car. max — 19 utilisés) :
```
شطرنج وتحليل وألغاز
```

**الكلمات المفتاحية** (100 car. max — 86 utilisés) :
```
شطرنج,ستوكفيش,ألغاز,تكتيك,افتتاحيات,نهايات,تدريب,تحليل,مدرب,Maia,PGN,خصم,ماسح,تشيس لاب
```

**النص الترويجي** (170 car. max — 118 utilisés) :
```
بلا إعلانات، بلا حساب، بلا تتبع. تسعة خصوم يلعبون مثل البشر، وتحليل Stockfish، وأكثر من 130 000 لغز: كل شيء على جهازك.
```

**الوصف** (4000 car. max — 3727 utilisés) :
```
ChessLab رفيق شطرنج متكامل لـ iPhone وiPad: العب، وحلّل، وتدرّب، وجرّب، مع محرك Stockfish مدمج. لا يُرسَل شيء إلى أي خادم: لا حساب ولا إعلانات.

خصوم يلعبون مثل البشر
تسع شخصيات يلعب بها Maia-3، وهي شبكة دُرِّبت على ملايين المباريات البشرية: لا تبحث عن أفضل نقلة بل عن النقلة التي سيلعبها إنسان بهذا المستوى، بما فيها الأخطاء حين يكون المستوى منخفضًا. لكل شخصية أسلوبها وذخيرتها الافتتاحية وطبعها وصورتها، ويُضبط مستواها على السلّم البشري. أو واجه Stockfish، من المبتدئ إلى الحد الأقصى. ساعة اختيارية: Bullet وBlitz وسريع وكلاسيكي، مع زيادة.

حلّل مبارياتك حقًا
تُقيَّم كل نقلة (رائعة، عظيمة، ممتازة، جيدة، عدم دقة، خطأ، خطأ فادح، فرصة ضائعة)، ويحصل كل لاعب على دقته من مئة. يبيّن المنحنى بنظرة واحدة أين ساءت المباراة.

والأهم أن التطبيق يقول لماذا كانت النقلة سيئة، في جملة واحدة: «كش مات على الصف الأخير»، «شوكة على قلعتك وحصانك»، «كان فيلك معرَّضًا للأخذ». ليس شرحًا مخترَعًا: يُعاد على الرقعة عقاب المحرك ولا يُسمّى إلا ما يُرى فيها.

الإدخال عبر PGN أو FEN أو محرر الوضعيات أو صورة لرقعة. وتنتقل الوضعية المعروضة بزر واحد إلى وضع آخر.

جلسة اليوم
كل يوم، ما يجب مراجعته: وضعيات افتتاحيات مستحقة، وألغاز فائتة، ونهاية. سلسلة أيام وميداليات للحفاظ على الإيقاع.

الافتتاحيات
58 افتتاحية كُتبت يدويًا بسبع لغات، وجميعها مُراجَعة بالمحرّك. تقدّم نقلة بنقلة: كل نقلة مشروحة، وتُقترح التفريعات، وتربط أسهم ملوّنة الرقعة بالقائمة. ويثبّتها التدريب بالتكرار المتباعد فعلًا. استورد أيضًا ذخائرك بصيغة PGN.

زاوية النهايات
78 دورة مثبتة بقواعد بيانات نهايات اللعب: النتيجة الرياضية الدقيقة. لا تفرّط أي نقلة مُدرَّسة بالفوز، ولا يخسر أي دفاع مقترح التعادل. من المعارضة إلى الدراسات الشهيرة. والتدريب الحر، حيث تُقبل كل نقلة تحافظ على النتيجة.

الألغاز
أكثر من 130 000 مسألة تكتيكية من قاعدة بيانات Lichess، قابلة للتصفية حسب المستوى والموضوع، إضافة إلى ألغازك أنت: مستخرجة من أخطائك أو مستوردة من ملفات PGN. تصنيف شخصي و«بمستواي». و«ضد الساعة»: ثلاث دقائق، وأكبر عدد ممكن من المسائل.

استورد مبارياتك
Lichess أو Chess.com: أدخل اسم المستخدم، وصفِّ حسب الفترة أو نظام الوقت أو اللون، وحدّد المباريات التي تريد الاحتفاظ بها. لا يُرسَل إلا اسم المستخدم؛ ثم تُحلَّل المباريات على الجهاز وتتحول أخطاؤك إلى ألغاز.

ضربة المعلم
أعد لعب إحدى 1,142 مباراة لأساتذة، من المباريات الشهيرة إلى بطولات اليوم، مع إخفاء التتمة: خمّن كل نقلة ويقول لك Stockfish إن كانت نقلتك بجودة نقلة الأستاذ.

الأنماط وأكثر
اثنا عشر نمطًا: شطرنج 960 (فيشر العشوائي)، وملك التل، وكش ثلاث مرات، والحشد، وسباق الملوك، والذري، وCrazyhouse، والشطرنج المضاد، والمتاريس ونسختها العشوائية، وشطرنج البطة والنقلة المسروقة. يُضبط كل منها كمباراة حقيقية (الجانب وقوة المحرك ونظام الوقت والمساعدات) ويُحلَّل بقواعد النمط. ووضع لاعبَين والمختبر لمقارنة إعدادين.

بدون مساعدة، بالتصور الذهني
العب بدون مساعدة، مع إخفاء القطع كليًا أو جزئيًا و«نظرة خاطفة» محسوبة. وتدرّب على رؤية الرقعة في ذهنك مع وحدة التصور، في خمس درجات. (النقلات بالصوت متاحة في اللغات الأخرى، وليست بعدُ بالعربية.)

الواجهة بالعربية، من اليمين إلى اليسار
تُقرأ الواجهة والدورات والمساعدة من اليمين إلى اليسار، مع بقاء الرقعة ثابتة (a1 أسفل اليسار) والنقلات بالحروف اللاتينية والأرقام الغربية. متوفر أيضًا بالفرنسية والإنجليزية والإسبانية والألمانية والإيطالية والبرتغالية. عمودي وأفقي، ورقعة كبيرة ولوحات متجاورة على iPad، ولوحة المفاتيح ولوحة اللمس. مزامنة iCloud اختيارية، معطّلة افتراضيًا.

الخصوصية
لا حساب، ولا خادم، ولا إعلانات، ولا قياس للجمهور. تبقى مبارياتك وإعداداتك على جهازك. لا يصل التطبيق إلى الإنترنت إلا لاستيراد مبارياتك من Lichess أو Chess.com، وهو ما تطلقه أنت ولا يرسل إلا اسم المستخدم. وللانتقال إلى جهاز آخر يكفي ملف تحفظه وتعيد فتحه أينما شئت. استثناء آخر: الميكروفون، الذي تفعّله أنت للنقلات بالصوت؛ يُتعرَّف على صوتك على الجهاز دون شبكة ولا يُسجَّل أبدًا.

يدمج ChessLab محرك Stockfish (GPLv3)، وشبكة Maia-3 من جامعة تورنتو (AGPLv3)، ومجموعة القطع cburnett (CC BY-SA 3.0). الألغاز من قاعدة بيانات Lichess (CC0).
```

**الجديد في هذا الإصدار** (4000 car. max — 336 utilisés) :
```
العربية
واجهة التطبيق والدورات والمساعدة بالعربية، من اليمين إلى اليسار، مع بقاء الرقعة ثابتة والنقلات بالحروف اللاتينية.

نقلة «رائعة» أوسع
تُعدّ التضحية الحقيقية الأفضل بوضوح من الخيارات الأخرى نقلة رائعة، لا النقلة الوحيدة وحدها.

العودة إلى المباراة
بعد تجربة نقلة مختلفة في مراجعة مباراة، يعيدك زر واحد إلى النقلة التي لُعبت فعلًا.
```

---

## Champs communs (indépendants de la langue)

- **Catégorie principale** : Jeux (Games)
- **Sous-catégorie** : Plateau (Board)
- **Catégorie secondaire** (optionnel) : Éducation
- **Copyright** : `© 2026 Thierry Maeder` — déduit du certificat de signature local (« Apple Development: Thierry Maeder (N982QZWW97) »), qui indique un compte individuel. À vérifier contre developer.apple.com/account ▸ Membership pour l'orthographe exacte avant de coller.
- **URL du support** : `https://thmaed.github.io/ChessLab/support.html` (page déposée dans `docs/support.html`, publique — reste à activer GitHub Pages pour qu'elle soit servie, voir `README.md`). En repli immédiat, le temps d'activer Pages : `https://github.com/thmaed/ChessLab/issues`.
- **URL marketing** (optionnel) : `https://github.com/thmaed/ChessLab`
- **URL de la politique de confidentialité** : `https://thmaed.github.io/ChessLab/privacy-policy.html` (page déposée dans `docs/privacy-policy.html`, publique — même remarque sur l'activation de GitHub Pages).
- **Coordonnées de contact** (non publiques, pour Apple uniquement) : nom, adresse, téléphone, email valides — à renseigner dans App Store Connect.

### Export compliance (chiffrement)
`INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO` est déjà réglé dans le projet. L'app n'implémente aucune cryptographie propre. La seule activité réseau possible, la synchronisation iCloud (optionnelle, désactivée par défaut), passe par CloudKit — chiffrement standard fourni par le système Apple, donc **exempté** au sens de l'export compliance. Si App Store Connect pose la question : aucune cryptographie propriétaire, exempté.

### App Privacy (étiquette de confidentialité)
Réponse à la question « Collectez-vous des données ? » : **Non**. Aucun SDK tiers d'analytics, de publicité ou de suivi n'est intégré (les seules dépendances tierces sont ChessKit et le moteur Stockfish vendorisé, qui tournent entièrement localement). Le champ « scan de l'appareil photo » sert uniquement à la reconnaissance locale d'une position, jamais à un envoi réseau. **Micro et reconnaissance vocale (2.4, « Coups à la voix »)** : la parole est reconnue SUR L'APPAREIL (`requiresOnDeviceRecognition`, ou le transcripteur d'iOS 26), jamais envoyée ni gardée ; le fichier temporaire de chaque phrase est effacé dès qu'elle est reconnue — pas une « collecte » au sens d'Apple. La synchronisation iCloud (optionnelle) stocke les données dans l'iCloud **privé** de l'utilisateur (base CloudKit privée), à laquelle le développeur n'a aucun accès : Apple ne considère pas cela comme une collecte de données par le développeur. Résultat attendu dans le questionnaire App Store Connect : « Data Not Collected » pour toutes les catégories.

### Classification par âge
Le nouveau questionnaire d'âge (contenu, pas de violence, pas de contenu généré par les utilisateurs partagé publiquement, pas de jeu d'argent, pas d'accès web non restreint) doit répondre « aucun » partout → note **4+**.

### App Accessibility (App Information ▸ Accessibility)
Réponses déduites du code (vérifié, pas deviné) :
- **VoiceOver** : Oui — `accessibilityLabel`/`Value`/`Hint` sur 17 fichiers, coups annoncés en SAN.
- **Larger Text** (Dynamic Type) : Oui — quasi tous les textes utilisent des styles sémantiques (`.body`, `.headline`…), réactifs par défaut.
- **Reduced Motion** : Oui — `accessibilityReduceMotion` géré dans `Theme.swift` et `ChessBoardView.swift`.
- **Dark Interface** : Oui — l'app est en sombre forcé partout (`.preferredColorScheme(.dark)`).
- **Sufficient Contrast** : probablement oui (texte blanc sur fond très sombre), mais pas d'audit WCAG automatisé fait — à confirmer visuellement avant de cocher.
- **Voice Control** : aucune adaptation spécifique trouvée dans le code — ne cocher que si testé manuellement sur appareil.
- **Captions** : non applicable, pas de contenu audio/vidéo narratif.

### Version et build

**2.9, build 48** — `MARKETING_VERSION = 2.9`, `CURRENT_PROJECT_VERSION = 48` (app et extension de partage), fixés le 22/12/2026. La 2.8 (build 47) est en vente depuis le 15/12/2026 ; le 48 est le premier numéro libre, à revérifier par `asc.py build` avant l'archive. Nouveautés détaillées dans `RELEASE_NOTES-2.9.md`. Le type CloudKit `CD_SyncedOwnPuzzle` est déployé en production (vérifié par `cktool` le 22/12 : schémas de développement et de production identiques).

**2.8, build 47** — `MARKETING_VERSION = 2.8`, `CURRENT_PROJECT_VERSION = 47` (app et extension de partage), fixés le 10/12/2026. La 2.7 (build 45) est en vente ; le 46 a servi au TestFlight 2.7.1 (cible iOS 17.4, branche `ios17-support`, non fusionnée) : le 47 est le premier numéro libre, à revérifier par `asc.py build` avant l'archive. Nouveautés détaillées dans `RELEASE_NOTES-2.8.md`.

**2.5, build 34** — `MARKETING_VERSION = 2.5`, `CURRENT_PROJECT_VERSION = 34` (app et extension de partage). La 2.4 (build 32) est en vente. Le build 33 (29/11) portait une table Stockfish de 8 830 positions sur 80 976 ; le 34 (30/11) en porte 46 030 (57 %, le précalcul tourne encore : ailleurs, le téléphone calcule lui-même) et rend l'icône de Coup de maître à la barre latérale de l'iPad. La table complète partira dans un build ≥ 35. Captures : « 05-coup-de-maitre » remplace « 05-puzzles-ecran » (rangée dans `reserve/`), iPhone et iPad, cinq langues. Nouveautés détaillées dans `RELEASE_NOTES-2.5.md`.

**2.4, build 28** (le 27 portait encore le défaut des jauges sur écran de 320 pt, corrigé dans le 28 ; le 25, téléversé le 19/11, ne portait ni la fin de phrase lissée, ni l'essai anticipé, ni la pastille du micro, ni la ligne orange « Sous iOS 18… » ni les nouveautés 2.4 de l'Aide ; le 26 du 20/11 portait tout cela mais encore l'ancienne phrase d'aide sur l'interrupteur « Micro » et les traductions es/de/it d'avant la relecture du 20/11 au soir) — `MARKETING_VERSION = 2.4`, `CURRENT_PROJECT_VERSION = 28` (aux quatre configurations, app et extension de partage). La 2.3 (build 24) est en vente. Nouveautés détaillées dans `RELEASE_NOTES-2.4.md`. **État au 20/11/2026 :** build 28 téléversé, traité et rattaché à la version 2.4 (PREPARE_FOR_SUBMISSION, NON soumise) ; il est aussi en TestFlight interne (groupe « Test ChessLab », distribution automatique). Captures « 04-adversaires » refaites (iPhone, iPad, Duo extérieur, cinq langues).

**2.3, build 24** (le 23, téléversé le 14/11, est remplacé : il affichait « 2.3 » au-dessus des nouveautés 2.2 dans l'Aide) — `MARKETING_VERSION = 2.3`, `CURRENT_PROJECT_VERSION = 24` (aux quatre configurations, app et extension de partage ; la 2.2, build 22, est en vente : à revérifier par `asc.py build` avant l'archive). Nouveautés détaillées dans `RELEASE_NOTES-2.3.md`.

**2.2, build 22** — `MARKETING_VERSION = 2.2`, `CURRENT_PROJECT_VERSION = 22` (aux quatre configurations, app et extension de partage ; la 2.1, build 21, est en vente et le 22 n'a jamais quitté le dépôt : à revérifier par `asc.py build` avant l'archive, et à monter si Xcode en a envoyé un à l'insu du dépôt). Nouveautés détaillées dans `RELEASE_NOTES-2.2.md`.

**2.1, build 21** — `MARKETING_VERSION = 2.1`, `CURRENT_PROJECT_VERSION = 21` (la 2.0, build 19, est en vente ; le build 20, téléversé le 04/11 sans la tâche Woodpecker de la séance, est écarté). Nouveautés détaillées dans `RELEASE_NOTES-2.1.md`.

**2.0, build 19** — `MARKETING_VERSION = 2.0`, `CURRENT_PROJECT_VERSION = 19` (la 1.9.2, build 17, est la dernière soumise : le 18 est le premier numéro libre, à revérifier par `asc.py build` avant l'archive). Nouveautés détaillées dans `RELEASE_NOTES-2.0.md`.

**1.9.1, build 16** — fixés le 23/10/2026, aux deux configurations de la cible applicative. La 1.9.0 (build 15) est **READY_FOR_SALE** : le 16 est le premier numéro libre (vérifié par l'API le 23/10). Version de correction : la case d'origine de l'échiquier et un coin du recadrage ne répondaient plus en iOS 18.

**1.9.0, build 15** — fixés le 13/10/2026 (`MARKETING_VERSION = 1.9.0`, `CURRENT_PROJECT_VERSION = 15`), aux deux configurations de la cible applicative. La 1.8.1 (build 14) est **READY_FOR_SALE** : le 15 est le premier numéro libre (vérifié par l'API le 13/10). Nouveautés détaillées dans `RELEASE_NOTES-1.9.0.md`, texte prêt à coller ci-dessus.

Pourquoi 1.9.0 : un appareil nouveau pris en charge de bout en bout (iPhone Duo, SDK iOS 27.1), avec des dispositions nouvelles pour les écrans plus larges que hauts et une politique d'orientation qui change. Plus qu'une correction.

**1.8.1, build 14** — 29/09/2026, version de corrections (nom du joueur, balises PGN, fenêtres partagées sur iPad).

**Historique du 06/09/2026** — 1.8.0, build 13 : App Store Connect avait déjà reçu des builds 11 et 12 le matin même, depuis Xcode, et exige un numéro strictement supérieur. Le build 13 est celui téléversé par `tools/asc/release.sh`.

Historique : la 1.7.1 (build 10.1) avait été fixée le 05/09 et n'est jamais partie ; la 1.8.0 l'absorbe.

Vérifié dans `ChessLab.xcodeproj/project.pbxproj` (26/08/2026) : la cible applicative (`com.chesslab.ChessLab`) porte `MARKETING_VERSION = 1.6` aux deux configurations, Debug et Release — correct. Mais `CURRENT_PROJECT_VERSION` **dérive tout seul** au fil des builds locaux (`8.1` le 25/08, `8.2` observé le 26/08, sans action délibérée) — le dernier build réellement soumis était le 7 (1.5.0). App Store Connect exige un entier (ou une liste d'entiers séparés par des points) strictement supérieur au dernier build soumis, donc n'importe laquelle de ces valeurs conviendrait numériquement (`8` > `7`), mais la dérive elle-même est le problème : ne PAS archiver avec la valeur trouvée « par hasard » au dernier build local — la fixer consciemment (`8` tout rond est le plus simple) au moment de l'archive, pas avant, sinon elle continuera de bouger.

⏳ **1.6.0 : pas encore soumise.** Succède au build 7 de la 1.5.0, en ligne depuis le 20/08/2026.

Les cibles de TEST (`ChessLabTests`, `ChessLabUITests`) sont restées en `1.2.0` / build 3. **Sans effet sur la soumission** : leurs bundles ne sont pas livrés. À aligner un jour par propreté, pas avant d'expédier.

Incrémenter `CURRENT_PROJECT_VERSION` à chaque nouveau build renvoyé à Apple, même version marketing.

### ⚠️ À FAIRE AVANT DE SOUMETTRE — pousser le code source

Les notes réviseurs (plus bas) affirment que « the complete source code of the app — **matching this submitted build** — is published publicly at github.com/thmaed/ChessLab ». Ce n'est pas une formule de style : Stockfish étant GPLv3, le binaire ChessLab est une œuvre dérivée GPLv3, et la publication du code correspondant est une **obligation de licence**, pas un argument commercial.

Vérifier donc, juste avant d'archiver :

```
git status -sb        # doit indiquer 'main...origin/main' sans 'ahead'
git push origin main
```

Au 19/08/2026, `main` est poussé au fil de l'eau (la nuit de travail du 18-19/08 a été poussée commit par commit). Vérifier malgré tout au moment de soumettre (`git log --oneline origin/main..HEAD | wc -l` doit rendre 0) : soumettre sans pousser publierait un binaire dont les sources annoncées ne correspondent pas.

### Historique des versions
- **2.9** — build 48, préparée le 22/12/2026 (non construite, non soumise) : « Tous mes puzzles » (liste, tris, étoile, suppression, rejouer au toucher), « Répéter les marqués », Woodpecker « Marqués seulement », synchro iCloud des puzzles de ses parties, correctif du tirage Woodpecker (`RELEASE_NOTES-2.9.md`).
- **2.8** — build 47, en vente depuis le 15/12/2026 : palmarès des médailles, écran « Médailles », carte « Régularité », correctif « Puzzles à retenter » (`RELEASE_NOTES-2.8.md`).
- **2.7** — build 45, en vente depuis le 09/12/2026 : arabe, « Brillant » plus large, « Revenir à la partie » (`RELEASE_NOTES-2.7.md`).
- **2.5** — build 34 (33 en TestFlight interne le 29/11/2026, 34 le 30/11) : Coup de maître, Ouvertures « deviner », voix, Aide refaite (`RELEASE_NOTES-2.5.md`).
- **2.4** — build 28 (les 25, 26 et 27 sont sur TestFlight, remplacés) : coups à la voix, partie à l'aveugle, Visualisation, « Contre la montre », Nouvelle partie refaite, synchro iCloud revue (`RELEASE_NOTES-2.4.md`).
- **2.3** — build 23, préparée (non soumise) : espagnol, allemand et italien complets (interface, aide, cours, noms d'ouvertures, notation), sélecteur de langue en pastilles, noms des joueurs par défaut traduits (`RELEASE_NOTES-2.3.md`).
- **2.2** — build 22, en vente : scanner fiabilisé (photos d'écran, revue des cases douteuses, partage depuis Photos par l'extension ChessLabShare), export PGN et copie iCloud des collections de puzzles, réglage « Afficher le thème du puzzle », Laboratoire Chess960, Stockfish 19, jauge d'avancement de l'analyse (`RELEASE_NOTES-2.2.md`).
- **2.1** — build 21, en vente depuis le 05/11/2026 : collections de puzzles importées, écran Puzzles repensé, réussite partielle, 130 935 puzzles (`RELEASE_NOTES-2.1.md`).
- **2.0** — build 18 : séance du jour, analyse → puzzles avec récapitulatif, Coach (Maia-3), cote de puzzle, ouvertures illustrées, reprise de partie, limite de temps en option ; correctifs (reprise après capture d'une tour, coup de mat noté) (`RELEASE_NOTES-2.0.md`).
- **1.9.2** — build 17, soumise : correctif de la prise au tap-tap sous iOS 18.
- **1.9.1** — build 16 : la pièce du coin haut gauche de l'échiquier (h1 aux Noirs, a8 aux Blancs) et un coin du recadrage du scanner ne répondaient plus au toucher en iOS 18 (`RELEASE_NOTES-1.9.1.md`).
- **1.9.0** — build 15, en ligne : iPhone Duo, dispositions pour écrans plus larges que hauts (`RELEASE_NOTES-1.9.0.md`).
- **1.8.1** — build 14, en ligne : nom du joueur traduit et réglable, PGN exporté avec ses sept balises, disposition iPhone dans une fenêtre d'iPad plus étroite que 744 pt, échiquier servi en premier (`RELEASE_NOTES-1.8.1.md`).
- **1.8.0** — soumise le 06/09/2026, build 13, fiche remplie par `tools/asc/` : neuf personnages joués par Maia-3 (style, répertoire, tempérament, illustration, niveau mémorisé par personnage sur l'échelle humaine), filet Stockfish à quatre cas, Progrès par personnage, camp Maia au Laboratoire, licence AGPLv3, borne Fairy-Stockfish à 2850 (`RELEASE_NOTES-1.8.0.md` — absorbe la 1.7.1).
- **1.7.1** — jamais soumise, absorbée par la 1.8.0 : visite guidée bilingue (11 étapes, rejouable depuis l'Aide), coups en ligne colorés dans TOUTES les analyses de variantes, grille des modes sur l'accueil iPad/Mac, stabilité du moteur des variantes en profondeur (6 mécanismes corrigés, suite de torture), Aide remise à jour (version lue du bundle, module Variantes à douze tuiles), zéro warning de compilation (`RELEASE_NOTES-1.7.1.md` — couvre 1.6 → 1.7.1).
- **1.7.0** — jamais soumise, absorbée par la 1.7.1 : quatre variantes de plus au hub, qui passe à douze — **Crazyhouse** (les prises changent de camp et se reposent), **Duck Chess** (un canard bloque une case, tour en deux temps), **Barricades** (d4 et e5 murées dès le départ) et **Barricades aléatoires** (deux murs qui changent de case à chaque coup), toutes contre l'ordinateur. Plus le correctif d'un défaut moteur récurrent des Variantes (« le moteur n'a pas pu être démarré » après une analyse ou un retour en arrière), et une passe de mise en page menée sur les deux extrêmes du parc — grandes fenêtres en classe *regular* (iPad plein écran, Split View, Stage Manager) et petits iPhone (`RELEASE_NOTES-1.7.0.md` — couvre 1.6 → 1.7).
- **1.6.0** — soumise le 28/08/2026 : module Variantes porté à 8 façons de jouer (Chess960 complet, six variantes Fairy-Stockfish, et Coup Volé — variante maison sur Stockfish standard), analyse de fin de partie commune aux 7 non-Chess960, nouveau lecteur d'Ouvertures en arbre, Finales à 78 cours avec recherche, « Changer de mode » uniformisé, correctifs de fiabilité moteur, stockage allégé (175 → 60 Mo) (notes supprimées après soumission ; détail dans l'historique Git).
- **1.5.0** — module Finales (77 cours prouvés par tablebase, 9 familles), entraînement libre arbitré au verdict, correctif majeur iOS 18, ~900 positions ajoutées aux ouvertures, verdicts d'analyse affinés, sélecteur « Changer de mode » avec reprise de position, Stockfish 17.1 (notes supprimées après soumission ; détail dans l'historique Git).
- **1.4.0** — préparée, **jamais soumise** : répertoires d'ouvertures personnels (import PGN + partage par fichier), les 58 ouvertures relues au moteur, un seul essai par puzzle, lecteur d'ouvertures à plateau ancré (`RELEASE_NOTES-1.4.0.md`, conservé comme document historique). Son contenu est livré avec la 1.5.
- **1.3.0** — préparée, **jamais soumise** : échiquier tolérant au doigt, score de précision recalibré, revue d'analyse fiabilisée, iPhone en portrait. Son contenu est livré avec la 1.4 ; aucune note de version distincte n'a été rédigée.
- **1.2.0** — Ouvertures repensées, interface iPad/Mac, synchro iCloud (`RELEASE_NOTES-1.2.0.md`, regroupe 1.0.2 et 1.1.0).

---

## App Review Notes (paste into App Store Connect → App Review Information → Notes)

English, for the Apple reviewer. Opens with the nature of the update (2.9: the list of the user's own puzzles, stars, their iCloud sync, one Woodpecker fix), puis la proposition de valeur (sept modes, entièrement gratuits), la permission caméra, le seul appel réseau, la situation de licence (moteur GPLv3, sources publiques), et qu'aucun compte de test n'est nécessaire.

```
WHAT'S IN THIS UPDATE (2.9): a small update — no new permission, no account, no data collected, and NO new network call. (1) ALL MY PUZZLES: Home → Puzzles → “My mistakes” has a new “All my puzzles” row. It lists the puzzles made from the user's own games (they exist once a game has been analysed and the user has accepted the puzzles it suggests; a fresh install has none, and the row is then not shown). The list can be sorted; tapping a puzzle replays it; a star marks a puzzle to keep working on; puzzles can be deleted. (2) STARRED: “Repeat starred” in “My mistakes” and the “Starred only” option of the Woodpecker method use only the starred puzzles. (3) ICLOUD: when the optional iCloud sync is ON (it is OFF by default), these puzzles, their stars and their deletions sync through the user's OWN private iCloud database, like the rest of their progress — see NETWORK below; nothing reaches the developer. (4) FIX: a Woodpecker programme created from a small set of puzzles could draw the same puzzle twice. The 2.6 to 2.8 features (online import of the user's own games, Portuguese, Arabic, medals) are unchanged — see NETWORK below for the only network call.

ChessLab is a free chess app — no paywall, no ads, no in-app purchases, no account, no login, no server. Nothing to set up before reviewing. It bundles eight modes: play against the embedded Stockfish engine (Elo ~900 to ~3190) or against one of nine "characters" played by the Maia-3 neural network (University of Toronto, AGPLv3), which predicts human moves at a given level and runs entirely on-device via Core ML; two players on one device; full game analysis with Stockfish; 58 hand-written opening courses with spaced-repetition training; over 130,000 Lichess puzzles; Masterstroke (guess the moves of 1,142 master games); an engine-vs-engine laboratory; and twelve variants (Chess960, King of the Hill, Three-Check, Horde, Racing Kings, Atomic, Antichess, Crazyhouse, Duck Chess, two Barricades, and a house variant, Stolen Move).

CAMERA: the Scanner uses the camera only to photograph a chess diagram — a screenshot or a physical board seen from above — and reconstruct the position with on-device recognition. Photos never leave the device. On Simulator (no camera), use the "Paste" entry in the Scanner screen with any chess diagram in the clipboard: it skips the camera and exercises the same recognition.

NETWORK: there is no ChessLab server, no API, no analytics, no ads. The only network activity is (a) an optional iCloud sync, OFF by default, and (b) the online import of the user's own games, which only runs when the user taps “Find my games”; it contacts lichess.org or api.chess.com over HTTPS, sends only the username the user typed, and stores nothing off the device. Turned on (Settings → Sync), CloudKit syncs the user's own saved games and progress through their OWN private iCloud database; the bundled puzzles and courses stay local. No data reaches the developer, hence "Data Not Collected". With sync off — the default — and no import started, the app makes no network call at all.

ENGINE LICENSE (GPLv3): ChessLab embeds the Stockfish engine, compiled from its own sources, so the binary as a whole is a GPLv3 derivative work. The complete source code matching this build is published at https://github.com/thmaed/ChessLab. Notices for every third-party component (Stockfish/GPLv3, Maia-3/AGPLv3 — compatible per its section 13, the app provides no network service —, ChessKit/MIT, the piece sets cburnett/GPLv2+ & CC BY-SA 3.0, chessnut/Apache 2.0, merida/GPLv2+, the Lichess puzzles/CC0, the master games — public domain and Lichess broadcasts/CC BY-SA 4.0 —, the masters' portraits from Wikimedia Commons) are shown in-app under Settings → Licences.
```
