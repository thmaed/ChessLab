# Recueil de parties de maîtres — « Devinez le coup »

`build_collection.py` produit `ChessLab/Resources/master_games.pgn`, le recueil livré avec l'app iOS et recopié
dans les assets Android au build (`android/app/build.gradle.kts`, tâche `copyAssets`).

## Sources (28/11/2026)

Cinq archives de **thechessdog**, toutes sous licence **Unlicense** (domaine public), « taken from public
domain sources » selon leurs README :

| Dépôt | Période | Parties | Commit épinglé |
| --- | --- | --- | --- |
| [thechessdog/pawn](https://github.com/thechessdog/pawn) | 1610–1899 | 10 942 | `72dd46bae8cd69795468983f8bf16ddd10bc4be9` |
| [thechessdog/knight](https://github.com/thechessdog/knight) | 1900–1947 | 47 947 | `6a7a27a64ec51ae9ebddfb78855784b89631ff92` |
| [thechessdog/bishop](https://github.com/thechessdog/bishop) | 1948–1975 | 170 482 | `c2a3f2fc172fc3224b252b94bd06cd4997144493` |
| [thechessdog/rook](https://github.com/thechessdog/rook) | 1976–1984 | 142 190 | `1db569f3fff3d2b68c757b5af362257aaaaf507b` |
| [thechessdog/queen](https://github.com/thechessdog/queen) | 1985–1989 | 200 002 | `cc14b63728c1bc22bff2df4913f12c4f7b27e432` |

Seuls les COUPS et les en-têtes factuels (tournoi, lieu, date, joueurs, résultat, ECO) sont repris : aucune
annotation. Les coups d'une partie sont des faits ; la licence des dépôts lève en plus tout doute sur la
collection. Crédit dans l'écran Licences des deux apps.

Écartées, faute de licence explicite : PGN Mentor, chessgames.com (pas de conditions de réutilisation
publiées), les bases annotées.

**Désignation des parties célèbres.** Aux 22 parties à surnom traduit s'ajoutent celles de la
[« List of chess games » de Wikipédia](https://en.wikipedia.org/wiki/List_of_chess_games) (consultée le
28/11/2026) : la liste ne sert qu'à DÉSIGNER une partie (joueurs, année, lieu, numéro de partie d'un match) —
aucun texte n'en est repris, les coups viennent des archives. Chaque entrée retenue a sa règle de départage dans
le script, tirée d'un fait de la liste. Absentes : les parties introuvables dans les archives (Hamppe–Meitner,
Knorre–Chigorin, Glucksberg–Najdorf, Flohr–Euwe 1932, Gusev–Auerbach, Lazarević–Gaprindashvili, Harper–Zuk,
Minić–Planinc, Kopylov–Korolev, la partie de *2001*), celles qui restent ambiguës (Zukertort–Blackburne,
Réti–Alekhine 1925, Paulsen–Morphy, Schulten–Morphy, Hoffmann–Petrov, Tal–Smyslov et Fischer–Petrosian 1959,
Gufeld–Kavalek), et Høi–Gulko, Thessalonique 1988 : les archives n'ont qu'une partie jouée à Bienne.

## Reconstruire

```sh
mkdir -p /tmp/mg && cd /tmp/mg
for r in pawn knight bishop rook queen; do
  curl -sL -o $r.zip https://codeload.github.com/thechessdog/$r/zip/<commit>   # commits ci-dessus
  mkdir -p $r && unzip -q -o $r.zip -d $r
done
cd - && python3 -I tools/master-games/build_collection.py /tmp/mg      # python-chess et stockfish (brew) requis
```

**Après 1989.** Les archives s'arrêtent en 1989 et *The Week in Chess* est « free for personal use only, all rights
reserved » : inutilisable. Six parties mythiques de 1990–2016 (Karpov–Kasparov 1990 n° 23, Deep Blue–Kasparov 1997
n° 6, Kasparov–Topalov 1999, Aronian–Anand 2013, Anand–Carlsen 2013 n° 9, Carlsen–Karjakin 2016 départage) sont
lues dans les articles de Wikipédia qui les donnent en entier (`wiki_famous.py` → `famous_1990_2019.pgn`, rejouées par
python-chess et désignées par un fait de l'article : titre de la partie, ou longueur et dernier coup, et pour
Kasparov–Topalov la position finale publiée). Onze autres, toutes entre grands maîtres (Ivanchuk–Anand 1992,
Tal–Lautier 1992, Short–Kasparov 1993, Topalov–Kramnik 1995, Topalov–Shirov 1998, Kasparov–Kramnik 2000,
Ponomariov–Ivanchuk 2002, Kramnik–Leko 2004 n° 14, Anand–Topalov 2005, Kramnik–Topalov 2006 départage, Bai–Ding
2017), sont prises une à une, coups seulement, dans les fichiers de PGN Mentor (`pgnmentor_famous.py` →
`famous_1990_2019_b.pgn`, noms ramenés à la forme du recueil) : les coups d'une partie sont des faits.

**Depuis 2020.** La base des retransmissions de Lichess (https://database.lichess.org/#broadcasts, **CC BY-SA 4.0**)
fournit les parties d'élite : `lichess_broadcasts.py` garde les parties classiques entre grands maîtres à 2700 et
plus, que `build_collection.py` relit dans `<sources>/lichess/elite_2020.pgn` en ne laissant passer qu'une LISTE
BLANCHE de tournois classiques de premier ordre (matchs de championnat du monde, tournois des candidats, Tata Steel
Masters, Sinquefield Cup, Superbet Classic, Grand Prix FIDE en phase de poules, Grand Swiss, Uzchess Cup, Prague
Masters, Chennai Grandmasters, GRENKE, championnat des États-Unis, Superfinale russe, Sigeman, Biel classique). Les
rondes au-delà du tournoi régulier (départages) sont écartées, comme Norway Chess (Armageddons indiscernables), la
Coupe du monde (départages rapides dans les mêmes rondes), le Mémorial Gashimov (rapide) et tout tournoi en ligne ou
par équipes. Les noms sont ramenés à la forme « Nom, Prénom ». Les parties décisives des matchs de championnat du
monde 2021, 2023 et 2024 entrent comme parties célèbres ; les maîtres d'aujourd'hui (Carlsen, Caruana, Gukesh, Ding,
Nepomniachtchi…) ont leur quota, choisi par la mesure de qualité ci-dessous. Le recueil contenant ces parties est
diffusé sous CC BY-SA 4.0 (crédit dans l'écran Licences des deux apps).

**Qualité.** Parmi les victoires d'un maître contre les adversaires les plus forts (trois candidates par place),
le script garde les mieux JOUÉES : Stockfish 19 évalue chaque position à 25 000 nœuds, et la note d'une partie
tient à la perte moyenne du vainqueur par coup (sur la probabilité de gain, comme l'app), moins une pénalité si le
perdant a gaffé avant le 20e coup (la partie s'est jouée là) et une par gaffe du vainqueur. Les mesures sont gardées
dans `quality_cache.json` (versionné) : une reconstruction ne relance le moteur que pour les parties nouvelles.
Trois parties au plus contre un même adversaire par maître.

Le script rejoue chaque partie (python-chess) et écarte toute partie illisible, illégale, à avantage ou à
position arrangée, ainsi que les doublons exacts. Ce qu'il garde est décrit en tête du script : les parties
célèbres (départagées sur un fait vérifiable de la partie, écartées si le doute reste) et, pour chaque grand
maître, ses victoires contre les adversaires les plus forts.

Les tests `GuessTheMoveTests.theBundledLibraryIsPlayable` (iOS) et `GuessTheMoveTest` (Android, JVM) rejouent le
recueil livré avec le lecteur de l'app.
