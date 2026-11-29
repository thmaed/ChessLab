"""Construit le recueil de parties de maîtres de « Devinez le coup » (28/11/2026).

    python3 -I tools/master-games/build_collection.py <dossier-des-sources>

<dossier-des-sources> contient les cinq archives de thechessdog décompressées (pawn, knight, bishop, rook,
queen — voir README.md, commits épinglés). Le script n'écrit qu'UN fichier : ChessLab/Resources/master_games.pgn,
recopié dans les assets Android au build (android/app/build.gradle.kts, `copyAssets`).

Ce qu'il garde :
- des PARTIES CÉLÈBRES, retrouvées par joueurs, année (et résultat quand il faut départager) — les coups
  viennent des sources, jamais d'une mémoire ;
- pour chaque grand maître, ses VICTOIRES contre les adversaires les plus forts. Faute de classement pour
  les parties anciennes, la force d'un adversaire se lit à sa présence dans les archives (un joueur dont on a
  gardé mille parties jouait les grands tournois) ;
- rien qui ne soit une vraie partie : ni simultanée, ni partie à l'aveugle, ni partie à avantage, ni position
  de départ arrangée ; 20 à 70 coups (de quoi deviner), quatre parties au plus par tournoi et par maître.

Chaque partie est REJOUÉE coup par coup (python-chess) : une seule erreur de transcription l'écarte.

Les archives comptent ~570 000 parties : une première passe ne lit que les EN-TÊTES (présence des joueurs, qui
mesure la force d'un adversaire, et pertinence du fichier) ; seules les parties d'un maître retenu ou d'une
partie célèbre sont ensuite rejouées.
"""
import collections
import hashlib
import io
import json
import multiprocessing
import shutil
import math
import os
import re
import sys
import unicodedata

import chess
import chess.pgn

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUTPUT = os.path.join(ROOT, "ChessLab", "Resources", "master_games.pgn")

# (clé du nom dans les archives, identifiant stable, nombre de victoires gardées)
MASTERS = [
    # Ron étudie Rubinstein (28/11/2026) : la plus grosse part du recueil.
    ("Rubinstein, Akiba", "rubinstein", 150),
    ("Capablanca, José Raúl", "capablanca", 40),
    ("Alekhine, Alexander", "alekhine", 40),
    ("Lasker, Emanuel", "lasker", 30),
    ("Morphy, Paul", "morphy", 30),
    ("Steinitz, William", "steinitz", 25),
    ("Anderssen, Adolf", "anderssen", 20),
    ("Tarrasch, Siegbert", "tarrasch", 20),
    ("Nimzowitsch, Aron", "nimzowitsch", 25),
    ("Reti, Richard", "reti", 15),
    ("Marshall, Frank James", "marshall", 15),
    ("Pillsbury, Harry Nelson", "pillsbury", 15),
    ("Chigorin, Mikhail", "chigorin", 15),
    ("Zukertort, Johannes Hermann", "zukertort", 10),
    ("Schlechter, Carl", "schlechter", 10),
    ("Maroczy, Geza", "maroczy", 10),
    ("Euwe, Max", "euwe", 15),
    ("Botvinnik, Mikhail", "botvinnik", 30),
    ("Smyslov, Vasily", "smyslov", 20),
    ("Keres, Paul", "keres", 20),
    ("Bronstein, David Ionovich", "bronstein", 15),
    ("Tal, Mikhail", "tal", 30),
    ("Petrosian, Tigran", "petrosian", 20),
    ("Spassky, Boris V.", "spassky", 20),
    ("Fischer, Robert", "fischer", 30),
    ("Geller, Efim P", "geller", 10),
    ("Stein, Leonid", "stein", 10),
    ("Korchnoi, Viktor", "korchnoi", 10),
    ("Larsen, Bent Ravn", "larsen", 10),
    # 1976–1989 (archives rook et queen, ajoutées le 28/11/2026).
    ("Karpov, Anatoly", "karpov", 40),
    ("Kasparov, Garry", "kasparov", 40),
    ("Timman, Jan H", "timman", 10),
    ("Portisch, Lajos", "portisch", 10),
    # Diversité (28/11/2026) : l'époque de Rubinstein, l'après-guerre, les années 1980 et les championnes.
    ("Tartakower, Saviely", "tartakower", 15),
    ("Bogoljubov, Efim", "bogoljubov", 15),
    ("Janowski, Dawid Markelowicz", "janowski", 10),
    ("Teichmann, Richard", "teichmann", 8),
    ("Breyer, Gyula", "breyer", 5),
    ("Najdorf, Miguel", "najdorf", 10),
    ("Flohr, Salo", "flohr", 10),
    ("Reshevsky, Samuel Herman", "reshevsky", 10),
    ("Fine, Reuben", "fine", 8),
    ("Polugaevsky, Lev", "polugaevsky", 10),
    ("Ljubojevic, Ljubomir", "ljubojevic", 8),
    ("Beliavsky, Alexander G", "beliavsky", 8),
    ("Short, Nigel D", "short", 8),
    ("Miles, Anthony J", "miles", 8),
    ("Anand, Viswanathan", "anand", 5),
    ("Menchik, Vera Frantsevna (Stevenson)", "menchik", 8),
    ("Gaprindashvili, Nona", "gaprindashvili", 10),
    ("Chiburdanidze, Maia", "chiburdanidze", 10),
    ("Polgar, Susan", "polgar-susan", 5),
    ("Polgar, Judit", "polgar-judit", 5),
    # Depuis 2020 : parties classiques d'élite des retransmissions Lichess (lichess_broadcasts.py, CC BY-SA 4.0).
    ("Carlsen, Magnus", "carlsen", 20),
    ("Caruana, Fabiano", "caruana", 12),
    ("Gukesh, D", "gukesh", 12),
    ("Ding, Liren", "ding", 10),
    ("Nepomniachtchi, Ian", "nepomniachtchi", 10),
    ("Firouzja, Alireza", "firouzja", 8),
    ("Praggnanandhaa, R", "praggnanandhaa", 8),
    ("Abdusattorov, Nodirbek", "abdusattorov", 6),
    ("Nakamura, Hikaru", "nakamura", 6),
    ("So, Wesley", "so", 6),
    ("Giri, Anish", "giri", 6),
    ("Vachier-Lagrave, Maxime", "vachier-lagrave", 6),
    ("Erigaisi, Arjun", "erigaisi", 5),
    ("Aronian, Levon", "aronian", 5),
]

# Les parties d'élite depuis 2020 : seulement ces tournois CLASSIQUES (liste blanche) — les retransmissions mêlent
# des tournois en ligne et des départages rapides que les en-têtes ne signalent pas toujours. Écartés exprès :
# Norway Chess (ses Armageddons ne se distinguent pas sûrement des parties classiques) et la Coupe du monde
# (départages rapides dans les mêmes rondes).
ELITE_EVENTS = re.compile(
    r"World Championship Match|Candidates|Tata Steel|Sinquefield Cup|Superbet Chess Classic|Super Chess Classic|"
    r"Grand Prix|Grand Swiss|Uzchess Cup|WR Chess Masters|Prague Chess Festival.*Masters|"
    r"PICF.*Masters|Chennai Grand ?Masters|Quantbox Chennai|U\.S\. Chess Championship|US Chess Championship|"
    r"Superfinal|GRENKE Chess Classic|TePe Sigeman|Biel Chess Festival classic", re.I)
ELITE_NOT_CLASSICAL = re.compile(r"tie-?break|play-?off|armageddon|rapid|blitz|960|freestyle|knockout", re.I)
# Les rondes au-delà du tournoi régulier sont des départages (deux « rondes » le même jour) : écartées.
ELITE_MAX_ROUND = [(re.compile(p, re.I), n) for p, n in [
    (r"Grand Prix", 6), (r"Superbet|Super Chess Classic|Sinquefield|Uzchess|Prague|PICF|WR Chess|GRENKE|Biel|Sigeman", 9),
    (r"Chennai|Quantbox", 9), (r"Superfinal|U\.?S\.? Chess", 13), (r"Tata Steel", 13), (r"Grand Swiss", 11),
    (r"Candidates|World Championship Match", 14)]]
NAME_FIXES = {"Gukesh D": "Gukesh, D", "Praggnanandhaa R": "Praggnanandhaa, R", "Erigaisi Arjun": "Erigaisi, Arjun",
              "Dominguez Perez, Leinier": "Dominguez, Leinier", "Gujrathi, Vidit": "Vidit, Santosh Gujrathi",
              "Sam Shankland, Sam": "Shankland, Sam", "Pentala, Harikrishna": "Harikrishna, Pentala",
              "Van Foreest, Jorden van Foreest": "Van Foreest, Jorden", "Ding Liren": "Ding, Liren"}


def elite_round_ok(event, round_label):
    number = re.match(r"(\d+)", round_label or "")
    if not number:
        return True
    for pattern, last in ELITE_MAX_ROUND:
        if pattern.search(event):
            return int(number.group(1)) <= last
    return True


def normalize_name(name):
    """« Karjakin Sergey (RUS) » → « Karjakin, Sergey » ; les noms connus d'abord (NAME_FIXES)."""
    name = re.sub(r"\s*\([A-Z]{3}\)\s*$", "", name.strip())
    if name in NAME_FIXES:
        return NAME_FIXES[name]
    if "," not in name and len(name.split()) == 2:
        surname, given = name.split()
        return f"{surname}, {given}"
    return name

# Parties célèbres : (fragment du nom des Blancs, fragment des Noirs, années, résultat attendu ou None,
# identifiant, départage). Les fragments sont comparés en minuscules. Quand les archives ont plusieurs parties
# pour les mêmes joueurs la même année (autre partie du match, version tronquée, analyse ajoutée aux coups),
# le DÉPARTAGE s'appuie sur un fait vérifiable dans la partie elle-même : son dernier coup (« last »), une suite
# de coups (« contains »), le tournoi (« event », expression rationnelle) ou la ronde (« round »). Une partie
# célèbre qui reste ambiguë après départage est ÉCARTÉE plutôt que devinée — SAUF si toutes les versions restantes
# ont la même longueur et la même POSITION FINALE : elles ne diffèrent alors que par l'ordre de quelques coups
# (1.d4 e6 2.e4 contre 1.e4 e6 2.d4), et l'on garde la première.
# Zukertort–Blackburne, Londres 1883, est absente : ses deux versions finissent différemment (32…Kxg7 ou 32…Kg8)
# et aucune seconde source fiable n'a pu trancher (28/11/2026).
FAMOUS = [
    ("anderssen", "kieseritzky", (1851,), "1-0", "immortal", {"last": "Be7#"}),
    ("anderssen", "dufresne", (1852,), "1-0", "evergreen", {"last": "Bxe7#"}),
    ("morphy", "isouard", (1858,), "1-0", "opera", {"last": "Rd8#"}),
    ("lasker, emanuel", "bauer", (1889,), "1-0", "lasker-bauer", {"contains": "Bxh7+ Kxh7", "longest": True}),
    # La partie s'arrête sur 25.Rxh7+, quand Bardeleben quitte la salle ; une version ajoute le mat que Steinitz
    # montra ensuite, qui n'a pas été joué.
    ("steinitz", "bardeleben", (1895,), "1-0", "steinitz-bardeleben", {"last": "Rxh7+"}),
    ("pillsbury", "lasker, emanuel", (1895, 1896), "0-1", "pillsbury-lasker", {}),
    ("rotlewi", "rubinstein", (1907,), "0-1", "rubinstein-immortal", {"last": "Rh3"}),
    ("levitsky", "marshall", (1912,), "0-1", "gold-coins", {"contains": "Qg3"}),
    ("lasker, edward", "thomas", (1912,), "1-0", "king-hunt", {}),
    ("lasker, emanuel", "capablanca", (1914,), "1-0", "st-petersburg-1914", {}),
    ("capablanca", "marshall", (1918,), "1-0", "marshall-attack", {}),
    ("adams", "torre", (1920,), "1-0", "adams-torre", {}),
    ("bogoljubov", "alekhine", (1922,), "0-1", "alekhine-hastings-1922", {}),
    ("saemisch", "nimzowitsch", (1923,), "0-1", "immortal-zugzwang", {"event": "openhagen|Kopenhagen|København"}),
    ("reti", "bogoljubov", (1924,), "1-0", "reti-bogoljubov", {}),
    ("reti", "alekhine", (1925,), "0-1", "alekhine-baden-baden", {}),
    ("botvinnik", "capablanca", (1938,), "1-0", "avro-1938", {}),
    ("byrne, donald", "fischer", (1956,), "0-1", "game-of-the-century", {}),
    ("polugaevsky", "nezhmetdinov", (1958,), "0-1", "nezhmetdinov", {}),
    ("spassky", "bronstein", (1960,), "1-0", "spassky-bronstein-1960", {}),
    ("byrne, robert", "fischer", (1963,), "0-1", "byrne-fischer-1963", {}),
    ("botvinnik", "portisch", (1968,), "1-0", "botvinnik-portisch", {}),
    ("fischer", "spassky", (1972,), "1-0", "reykjavik-1972-game-6", {"round": "6"}),
] + [
    # Parties de la « List of chess games » de Wikipédia (https://en.wikipedia.org/wiki/List_of_chess_games,
    # 28/11/2026), retrouvées dans les archives. La liste ne sert qu'à DÉSIGNER une partie (joueurs, année, lieu,
    # numéro de partie d'un match) ; les coups viennent des archives. Chaque règle de départage reprend un fait
    # de la liste ; les entrées introuvables ou restées ambiguës sont absentes (voir le README). Sans surnom
    # traduit, elles portent l'en-tête [Famous "1"].
    (w, b, (y,), None, None, rule) for w, b, y, rule in [
        ("bourdonnais", "mcdonnell", 1834, {"round": "4"}),
        ("mcdonnell", "bourdonnais", 1834, {"round": "16"}),
        ("amant", "staunton", 1843, {"round": "5", "site": "Paris|Parijs"}),
        ("steinitz", "mongredien", 1862, {}),
        ("pillsbury", "tarrasch", 1895, {}),
        ("pillsbury", "gunsberg", 1895, {}),
        ("lasker, emanuel", "napier", 1904, {}),
        ("rubinstein", "lasker, emanuel", 1909, {"site": "Petersburg"}),
        ("rubinstein", "vidmar", 1918, {}),
        ("alekhine", "bogoljubov", 1922, {"site": "Pistyan"}),
        ("reti", "capablanca", 1924, {}),
        ("capablanca", "tartakower", 1924, {}),
        ("euwe", "alekhine", 1935, {"round": "26"}),
        ("parr", "wheatcroft", 1938, {}),
        ("molinari", "roux cabral", 1943, {}),
        ("geller", "euwe", 1953, {}),
        ("botvinnik", "smyslov", 1954, {"round": "14"}),
        ("sliwa", "bronstein", 1957, {}),
        ("tal, mikhail", "botvinnik", 1960, {"round": "1", "event": "World Championship"}),
        ("portisch", "tal, mikhail", 1964, {}),
        ("geller", "smyslov", 1965, {"round": "5"}),
        ("petrosian", "spassky", 1966, {"round": "10"}),
        ("fischer", "stein, leonid", 1967, {}),
        ("spassky", "petrosian", 1969, {"round": "19"}),
        ("larsen", "spassky", 1970, {"site": "Belgrade"}),
        ("spassky", "fischer", 1972, {"round": "11"}),
        ("spassky", "fischer", 1972, {"round": "13"}),
        ("bronstein", "ljubojevic", 1973, {}),
        ("karpov", "spassky", 1974, {"round": "9"}),
        ("lputian", "kasparov", 1976, {}),
        ("tatai", "karpov", 1977, {}),
        ("liu", "donner", 1978, {}),
        ("ivanov", "karpov", 1979, {}),
        ("karpov", "miles", 1980, {}),
        ("kasparov", "gavrikov", 1981, {}),
        ("kavalek", "kasparov", 1982, {}),
        ("karpov", "geller", 1983, {}),
        ("portisch", "pinter", 1984, {}),
        ("karpov", "kasparov", 1985, {"round": "16"}),
        ("karpov", "kasparov", 1985, {"round": "24"}),
        ("kasparov", "karpov", 1986, {"round": "16"}),
        ("kasparov", "karpov", 1987, {"round": "24"}),
        ("piket", "kasparov", 1989, {}),
    ]
]

EXCLUDED_EVENT = re.compile(r"simul|\bsim\b|blind|odds|handicap|consult|allies|corr|blitz|exhibition", re.IGNORECASE)
# Un adversaire sans nom (« NN ») n'est pas un adversaire fort : les archives en comptent beaucoup (parties
# amicales, simultanées), ce qui le faisait passer pour un grand joueur au critère de présence.
ANONYMOUS = re.compile(r"^(N\.?\s?N\.?|NN|\?|Amateur.*|Unknown.*)$", re.IGNORECASE)

# Les sources mêlent l'anglais et le néerlandais (« Londen », « Moskou ») : tout en anglais, comme le reste.
PLACE_NAMES = {
    "Londen": "London", "Berlijn": "Berlin", "Moskou": "Moscow", "Nederland": "Netherlands",
    "Den Haag": "The Hague", "Kopenhagen": "Copenhagen", "Praag": "Prague", "Wenen": "Vienna",
    "Candidats": "Candidates", "Habana": "Havana",
}


def english_place(text):
    for source, target in PLACE_NAMES.items():
        text = re.sub(r"\b%s\b" % re.escape(source), target, text)
    return text
# 15 à 70 coups : les miniatures entrent, une partie décidée trop tôt par une gaffe est écartée par la qualité.
MIN_PLIES, MAX_PLIES = 30, 140
MAX_PER_EVENT = 4
# Trois parties au plus contre un même adversaire, par maître : Korchnoï et Gligorić perdaient trop souvent.
MAX_PER_OPPONENT = 3


def fold(text):
    return unicodedata.normalize("NFD", text).encode("ascii", "ignore").decode().lower()
KEPT_TAGS = ["Event", "Site", "Date", "Round", "White", "Black", "Result", "ECO", "Opening", "Variation"]
EXPORTED_TAGS = KEPT_TAGS + ["Nickname", "Famous", "Thumb", "Quality"]
THUMB_PLIES = 22


def read_all(source_dir):
    for dirpath, _, files in os.walk(source_dir):
        for name in sorted(files):
            if not name.endswith(".pgn"):
                continue
            with open(os.path.join(dirpath, name), encoding="utf-8", errors="replace") as handle:
                text = handle.read()
            stream = io.StringIO(text)
            while True:
                game = chess.pgn.read_game(stream)
                if game is None:
                    break
                yield game


def year_of(game):
    match = re.match(r"(\d{4})", game.headers.get("Date", ""))
    return int(match.group(1)) if match else None


def is_clean(game):
    """Une vraie partie, complète, légale du premier au dernier coup."""
    headers = game.headers
    if "FEN" in headers or headers.get("SetUp") == "1":
        return False
    if game.errors:
        return False
    if headers.get("Result") not in ("1-0", "0-1", "1/2-1/2"):
        return False
    board = game.board()
    for move in game.mainline_moves():
        if not board.is_legal(move):
            return False
        board.push(move)
    return True


def plies(game):
    return sum(1 for _ in game.mainline_moves())


def sans_of(game):
    board = game.board()
    out = []
    for move in game.mainline_moves():
        out.append(board.san(move))
        board.push(move)
    return out


def final_position(game):
    board = game.board()
    for move in game.mainline_moves():
        board.push(move)
    return board.board_fen() + (" w" if board.turn else " b")


def signature(game):
    return " ".join(m.uci() for m in game.mainline_moves())


def export(game, nickname=None):
    out = chess.pgn.Game()
    for tag in KEPT_TAGS:
        value = game.headers.get(tag)
        if value and value != "?":
            out.headers[tag] = english_place(value) if tag in ("Site", "Event") else value
    for tag in list(out.headers.keys()):
        if tag not in KEPT_TAGS:
            del out.headers[tag]
    if nickname:
        out.headers["Nickname"] = nickname
    elif nickname == "":
        out.headers["Famous"] = "1"
    # La VIGNETTE de l'explorateur : la position au 12e coup (le milieu de partie, sans rien dévoiler du
    # dénouement), ou la dernière d'une partie plus courte. Calculée ici pour que l'app n'ait pas à rejouer
    # mille parties pour afficher une liste.
    board = game.board()
    for index, move in enumerate(game.mainline_moves()):
        if index >= THUMB_PLIES:
            break
        board.push(move)
    out.headers["Thumb"] = board.fen()
    # La QUALITÉ mesurée par Stockfish (0-100, voir `measure_quality`) : l'app propose à la une, après les parties
    # célèbres, les plus belles parties pas encore jouées (29/11/2026). Absente pour une partie non mesurée.
    quality = _quality_cache().get(game_key(signature(game)), {}).get("score")
    if quality is not None:
        out.headers["Quality"] = str(round(quality))
    node = out
    for move in game.mainline_moves():
        node = node.add_variation(move)
    exporter = chess.pgn.StringExporter(headers=True, variations=False, comments=False)
    return out.accept(exporter)


HEADER = re.compile(r'\[(White|Black|Date) "([^"]*)"\]')


def relevant_files(source_dir, appearances):
    """Première passe, en-têtes seulement : compte la présence de chaque joueur et garde les fichiers qui
    concernent un maître retenu ou une partie célèbre."""
    masters = {name for name, _, _ in MASTERS}
    famous = [(w, b, years) for w, b, years, _, _, _ in FAMOUS]
    kept = []
    for dirpath, _, files in os.walk(source_dir):
        if os.path.basename(dirpath) == "lichess":
            continue        # les parties d'élite depuis 2020 passent par leur propre filtre (liste blanche)
        for name in sorted(files):
            if not name.endswith(".pgn"):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8", errors="replace") as handle:
                text = handle.read()
            players, years = [], []
            for tag, value in HEADER.findall(text):
                if tag == "Date":
                    years.append(int(value[:4]) if value[:4].isdigit() else None)
                else:
                    players.append(value)
                    appearances[value] += 1
            lowered = [fold(p) for p in players]
            if any(p in masters for p in players) or any(
                    any(w in p for p in lowered) and any(b in p for p in lowered) and any(y in yrs for y in years)
                    for w, b, yrs in famous):
                kept.append(path)
    return kept


def read_files(paths):
    for path in paths:
        with open(path, encoding="utf-8", errors="replace") as handle:
            stream = io.StringIO(handle.read())
        while True:
            game = chess.pgn.read_game(stream)
            if game is None:
                break
            yield game


# ---------------------------------------------------------------------------------------------------------
# La QUALITÉ d'une partie (28/11/2026), mesurée par Stockfish une fois pour toutes (cache versionné).
#
# Être une victoire contre un adversaire fort ne fait pas une belle partie : une gaffe au 15e coup gagne aussi.
# Pour chaque candidate, Stockfish évalue chaque position à budget FIXE en nœuds (reproductible d'une machine à
# l'autre) ; on en tire, sur l'échelle de l'app (probabilité de gain, seuils de la classification des coups) :
# - la perte moyenne du VAINQUEUR par coup (plus elle est faible, plus il a joué juste) ;
# - un « cadeau » : une gaffe du perdant (≥ 20 points) avant le 20e coup — la partie s'est jouée là ;
# - les gaffes du vainqueur lui-même.
# Note = 100 − 4 × perte moyenne − 25 si cadeau − 10 par gaffe du vainqueur. Les parties célèbres n'en ont pas
# besoin. Sans Stockfish (`stockfish` absent du PATH), le tri par force de l'adversaire reste seul.
QUALITY_CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "quality_cache.json")
QUALITY_NODES = 25_000
QUALITY_POOL = 3          # candidates mesurées par place à pourvoir
BLUNDER = 20.0
EARLY_PLIES = 40


def win_percent(score):
    """Probabilité de gain (0..100) du joueur au trait — même formule que l'app (EvalConversion)."""
    mate = score.mate()
    if mate is not None:
        return 100.0 if mate > 0 else 0.0
    cp = score.score()
    return 50 + 50 * (2 / (1 + math.exp(-0.00368 * cp)) - 1)


_QUALITY = None


def _quality_cache():
    """Le cache des mesures de qualité, lu une fois (vide s'il manque)."""
    global _QUALITY
    if _QUALITY is None:
        _QUALITY = json.load(open(QUALITY_CACHE, encoding="utf-8")) if os.path.exists(QUALITY_CACHE) else {}
    return _QUALITY


def game_key(uci_line):
    return hashlib.sha1(uci_line.encode()).hexdigest()[:16]


_ENGINE = None


def _measure(job):
    """Un travail de la file : (clé, ligne UCI, camp vainqueur) → (clé, mesure). Un moteur par processus."""
    global _ENGINE
    import chess.engine
    key, uci_line, winner_white = job
    if _ENGINE is None:
        _ENGINE = chess.engine.SimpleEngine.popen_uci(shutil.which("stockfish"))
        _ENGINE.configure({"Threads": 1, "Hash": 32})
    board = chess.Board()
    moves = [chess.Move.from_uci(u) for u in uci_line.split()]
    wins = []
    for move in moves + [None]:
        if board.is_game_over():
            wins.append(0.0 if board.is_checkmate() else 50.0)
        else:
            info = _ENGINE.analyse(board, chess.engine.Limit(nodes=QUALITY_NODES))
            wins.append(win_percent(info["score"].relative))
        if move is None:
            break
        board.push(move)
    losses_winner, winner_blunders, early_gift = [], 0, False
    for ply, move in enumerate(moves):
        loss = max(0.0, wins[ply] - (100.0 - wins[ply + 1]))
        mover_white = ply % 2 == 0
        if mover_white == winner_white:
            losses_winner.append(loss)
            if loss >= BLUNDER:
                winner_blunders += 1
        elif loss >= BLUNDER and ply < EARLY_PLIES:
            early_gift = True
    avg = sum(losses_winner) / max(1, len(losses_winner))
    score = 100 - 4 * avg - (25 if early_gift else 0) - 10 * winner_blunders
    return key, {"score": round(score, 2), "avgLoss": round(avg, 2), "earlyGift": early_gift,
                 "winnerBlunders": winner_blunders}


def measure_quality(games):
    """Mesure (ou relit dans le cache) la qualité de chaque partie ; rend {clé: mesure}."""
    cache = {}
    if os.path.exists(QUALITY_CACHE):
        with open(QUALITY_CACHE, encoding="utf-8") as handle:
            cache = json.load(handle)
    jobs = []
    for g in games:
        line = " ".join(m.uci() for m in g.mainline_moves())
        key = game_key(line)
        if key not in cache:
            jobs.append((key, line, g.headers.get("Result") == "1-0"))
    if jobs and shutil.which("stockfish") is None:
        print(f"Stockfish absent : {len(jobs)} parties sans mesure de qualité", file=sys.stderr)
        return cache
    if jobs:
        print(f"Qualité : {len(jobs)} parties à mesurer ({len(cache)} déjà en cache)…", file=sys.stderr)
        workers = max(1, (os.cpu_count() or 2) - 1)
        with multiprocessing.Pool(workers) as pool:
            for done, (key, result) in enumerate(pool.imap_unordered(_measure, jobs, chunksize=4), 1):
                cache[key] = result
                if done % 200 == 0:
                    print(f"  {done}/{len(jobs)}", file=sys.stderr)
                    with open(QUALITY_CACHE, "w", encoding="utf-8") as handle:
                        json.dump(cache, handle, sort_keys=True)
        with open(QUALITY_CACHE, "w", encoding="utf-8") as handle:
            json.dump(cache, handle, sort_keys=True, indent=0)
    return cache


def main(source_dir):
    games = []
    seen = set()
    appearances = collections.Counter()
    rejected = collections.Counter()
    paths = relevant_files(source_dir, appearances)
    print(f"{len(paths)} fichiers pertinents sur {sum(appearances.values()) // 2} parties lues", file=sys.stderr)
    for game in read_files(paths):
        if not is_clean(game):
            rejected["illisible, illégale ou arrangée"] += 1
            continue
        sig = signature(game)
        if sig in seen:
            rejected["doublon"] += 1
            continue
        seen.add(sig)
        games.append(game)
    print(f"{len(games)} parties lisibles ; écartées : {dict(rejected)}", file=sys.stderr)

    # Les parties d'élite depuis 2020 (lichess_broadcasts.py → <sources>/lichess/elite_2020.pgn).
    elite_path = os.path.join(source_dir, "lichess", "elite_2020.pgn")
    world_championship = []
    if os.path.exists(elite_path):
        with open(elite_path, encoding="utf-8") as handle:
            stream = io.StringIO(handle.read())
        elite = 0
        while (game := chess.pgn.read_game(stream)) is not None:
            h = game.headers
            context = " ".join(h.get(k, "") for k in ("Round", "StudyName", "ChapterName", "BroadcastName"))
            if not ELITE_EVENTS.search(h.get("Event", "")) or ELITE_NOT_CLASSICAL.search(context + " " + h.get("Event", "")):
                continue
            if not elite_round_ok(h.get("Event", ""), h.get("Round", "")):
                continue
            h["White"], h["Black"] = normalize_name(h.get("White", "")), normalize_name(h.get("Black", ""))
            if not re.match(r"\d{4}", h.get("Date", "")):
                # Date absente de certaines retransmissions : celle de l'envoi (UTCDate), sinon l'année du titre.
                utc = h.get("UTCDate", "")
                year = re.search(r"\b(20[2-9]\d)\b", h.get("BroadcastName", "") + " " + h.get("Event", ""))
                if re.match(r"\d{4}\.\d\d\.\d\d", utc):
                    h["Date"] = utc
                elif year:
                    h["Date"] = f"{year.group(1)}.??.??"
                else:
                    continue
            if not is_clean(game):
                continue
            sig = signature(game)
            if sig in seen:
                continue
            seen.add(sig)
            games.append(game)
            appearances[h["White"]] += 1
            appearances[h["Black"]] += 1
            elite += 1
            if "World Championship Match" in h.get("Event", "") and h.get("Result") in ("1-0", "0-1"):
                world_championship.append(game)
        print(f"Élite depuis 2020 : {elite} parties classiques, {len(world_championship)} décisives de championnat du monde", file=sys.stderr)

    chosen = {}      # signature -> (game, nickname)

    # 1) Les parties célèbres.
    for white_key, black_key, years, result, nickname, rule in FAMOUS:
        hits = [g for g in games
                if white_key in fold(g.headers.get("White", ""))
                and black_key in fold(g.headers.get("Black", ""))
                and year_of(g) in years
                and (result is None or g.headers.get("Result") == result)]
        sans = {id(g): sans_of(g) for g in hits}
        if "last" in rule:
            hits = [g for g in hits if sans[id(g)] and sans[id(g)][-1] == rule["last"]]
        if "contains" in rule:
            hits = [g for g in hits if f" {rule['contains']} " in " " + " ".join(sans[id(g)]) + " "]
        if "event" in rule:
            hits = [g for g in hits if re.search(rule["event"], g.headers.get("Event", ""))]
        if "round" in rule:
            hits = [g for g in hits if g.headers.get("Round") == rule["round"]]
        if "site" in rule:
            hits = [g for g in hits if re.search(rule["site"], g.headers.get("Site", "") + " " + g.headers.get("Event", ""))]
        if rule.get("longest") and hits:
            hits = [max(hits, key=plies)]
        # Des doublons à un en-tête près (mêmes coups à l'identique sont déjà fusionnés) : mêmes coups ou
        # non, on ne garde une partie que si les candidates restantes ont TOUTES les mêmes coups.
        distinct = {tuple(sans[id(g)]) for g in hits}
        if len(distinct) > 1 and len({final_position(g) for g in hits}) == 1 and len({len(sans[id(g)]) for g in hits}) == 1:
            distinct = {tuple(sans[id(hits[0])])}
        if len(distinct) != 1:
            label = nickname or f"{white_key}–{black_key} {years[0]}"
            print(f"CÉLÈBRE {label} : ÉCARTÉE ({len(hits)} candidates après départage)", file=sys.stderr)
            continue
        best = hits[0]
        chosen[signature(best)] = (best, nickname or "")
        line = sans[id(best)]
        print(f"CÉLÈBRE {nickname or 'wikipedia'} : {best.headers.get('White')} – {best.headers.get('Black')}, "
              f"{best.headers.get('Event')} {best.headers.get('Date')}, {len(line)} demi-coups, fin « {' '.join(line[-3:])} »",
              file=sys.stderr)

    # 2) Les victoires de chaque maître contre les plus forts adversaires.
    for name, _, quota in MASTERS:
        candidates = []
        for g in games:
            white, black, result = g.headers.get("White"), g.headers.get("Black"), g.headers.get("Result")
            if white == name and result == "1-0":
                opponent = black
            elif black == name and result == "0-1":
                opponent = white
            else:
                continue
            if EXCLUDED_EVENT.search(g.headers.get("Event", "")) or EXCLUDED_EVENT.search(opponent or ""):
                continue
            if not opponent or "," not in opponent or ANONYMOUS.match(opponent):
                continue
            n = plies(g)
            if not MIN_PLIES <= n <= MAX_PLIES:
                continue
            strength = math.log1p(appearances[opponent])
            candidates.append((strength, n, g))
        candidates.sort(key=lambda c: (-c[0], -c[1]))
        # Les plus fortes oppositions d'abord, puis, parmi elles, les parties les mieux jouées.
        # Le vivier s'élargit tant que le quota n'est pas atteint (plafonds par tournoi et par adversaire) et qu'il
        # reste des candidates : seules les parties nouvelles sont mesurées.
        ranked = candidates
        size = quota * QUALITY_POOL
        while True:
            pool = ranked[:size]
            quality = measure_quality([g for _, _, g in pool])

            def note(candidate):
                line = " ".join(m.uci() for m in candidate[2].mainline_moves())
                return quality.get(game_key(line), {}).get("score", 0.0)

            picks = []
            per_event = collections.Counter()
            per_opponent = collections.Counter()
            for candidate in sorted(pool, key=lambda c: (-note(c), -c[0])):
                if len(picks) >= quota:
                    break
                g = candidate[2]
                event = (g.headers.get("Event", ""), year_of(g))      # un même nom de tournoi revient chaque année
                opponent = g.headers.get("Black") if g.headers.get("White") == name else g.headers.get("White")
                if per_event[event] >= MAX_PER_EVENT or per_opponent[opponent] >= MAX_PER_OPPONENT:
                    continue
                per_event[event] += 1
                per_opponent[opponent] += 1
                picks.append(g)
            if len(picks) >= quota or size >= len(ranked):
                break
            size += quota
        kept = 0
        for g in picks:
            sig = signature(g)
            if sig not in chosen:
                chosen[sig] = (g, None)
            kept += 1
        print(f"{name} : {kept}/{quota} ({len(candidates)} victoires candidates)", file=sys.stderr)

    # 2 bis) Les parties décisives des matchs de championnat du monde depuis 2020 : célèbres d'office.
    for game in world_championship:
        chosen[signature(game)] = (game, "")

    # 3) Les parties mythiques 1990–2019, relevées dans Wikipédia (wiki_famous.py → famous_1990_2019.pgn).
    for supplement in [os.path.join(os.path.dirname(os.path.abspath(__file__)), f) for f in ("famous_1990_2019.pgn", "famous_1990_2019_b.pgn")]:
        if not os.path.exists(supplement):
            continue
        with open(supplement, encoding="utf-8") as handle:
            stream = io.StringIO(handle.read())
        added = 0
        while (game := chess.pgn.read_game(stream)) is not None:
            if not is_clean(game):
                print(f"1990–2019 : partie illisible écartée ({game.headers.get('White')} – {game.headers.get('Black')})", file=sys.stderr)
                continue
            chosen[signature(game)] = (game, game.headers.get("Nickname", ""))
            added += 1
        print(f"1990–2019 : {added} parties mythiques", file=sys.stderr)

    # 4) Les QUASI-doublons (revue du 28/11/2026) : la même partie venue de deux archives — date, nom du tournoi
    # ou fin légèrement différents — passait sous la signature exacte (une quarantaine de paires). Même paire de
    # joueurs, même année, mêmes 30 premiers demi-coups : une seule reste — la célèbre d'abord, sinon la plus longue
    # (une archive tronque plus souvent qu'elle n'invente).
    groups = collections.defaultdict(list)
    for sig, (game, nickname) in chosen.items():
        h = game.headers
        key = (fold(h.get("White", "")), fold(h.get("Black", "")), year_of(game), " ".join(sig.split()[:30]))
        groups[key].append((sig, game, nickname))
    dropped = 0
    for members in groups.values():
        if len(members) < 2:
            continue
        members.sort(key=lambda m: (m[2] is None, not m[2], -plies(m[1])))
        for sig, _, _ in members[1:]:
            del chosen[sig]
            dropped += 1
    print(f"Quasi-doublons écartés : {dropped}", file=sys.stderr)

    ordered = sorted(chosen.values(), key=lambda gn: (year_of(gn[0]) or 0, gn[0].headers.get("White", "")))
    with open(OUTPUT, "w", encoding="utf-8") as handle:
        for game, nickname in ordered:
            handle.write(export(game, nickname))
            handle.write("\n\n")
    print(f"{len(ordered)} parties écrites dans {os.path.relpath(OUTPUT, ROOT)}", file=sys.stderr)


if __name__ == "__main__":
    multiprocessing.set_start_method("fork")
    main(sys.argv[1])
