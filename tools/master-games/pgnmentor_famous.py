"""Parties mythiques 1990–2017 ENTRE GRANDS MAÎTRES, absentes de Wikipédia (28/11/2026) → famous_1990_2019_b.pgn.

    python3 -I tools/master-games/pgnmentor_famous.py <dossier-chessdatabase>

Source : le dépôt Dragjon/chessdatabase (licence MIT, commit 389bada908a5d33d1f5917bc9ecad60555af0006), dont le
README précise que les parties viennent de PGN Mentor. Cette base n'est PAS reprise en masse : seules ces onze parties
isolées le sont — les coups d'une partie sont des faits. Chacune est désignée par la « List of chess games » de
Wikipédia (joueurs, année, tournoi, numéro de partie du match), rejouée par python-chess et retenue seulement si une
seule version correspond. Écartées faute d'opposer deux grands maîtres : Deep Blue–Kasparov 1996, Kasparov contre
le reste du monde 1999.
"""
import io, os, re, sys
import chess, chess.pgn

OUTPUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "famous_1990_2019_b.pgn")
# (Blancs, Noirs, année, tournoi (expression), ronde ou None)
GAMES = [
    ("Ivanchuk", "Anand", 1992, r"^Linares m$", "1"),
    ("Tal", "Lautier", 1992, r"Barcelona", None),
    ("Short", "Kasparov", 1993, r"PCA-World Championship", "8"),
    ("Topalov", "Kramnik", 1995, r"Belgrade", "6"),
    ("Topalov", "Shirov", 1998, r"^Linares$", "10"),
    ("Kasparov", "Kramnik", 2000, r"Braingames WCC", "3"),
    ("Ponomariov", "Ivanchuk", 2002, r"FIDE WCh KO Final", "7.5"),
    ("Kramnik", "Leko", 2004, r"^WCh$", "14"),
    ("Anand", "Topalov", 2005, r"Mtel Masters", "1"),
    ("Kramnik", "Topalov", 2006, r"WCh Playoffs", "4"),
    ("Bai", "Ding", 2017, r"TCh-CHN", None),
]
KEPT = ["Event", "Site", "Date", "Round", "White", "Black", "Result", "ECO"]
# Les noms tels que les écrit le reste du recueil.
NAMES = {"Ivanchuk": "Ivanchuk, Vassily", "Anand": "Anand, Viswanathan", "Tal": "Tal, Mikhail", "Lautier": "Lautier, Joel",
         "Short": "Short, Nigel D", "Kasparov": "Kasparov, Garry", "Topalov": "Topalov, Veselin", "Kramnik": "Kramnik, Vladimir",
         "Shirov": "Shirov, Alexei", "Ponomariov": "Ponomariov, Ruslan", "Leko": "Leko, Peter", "Bai": "Bai, Jinshi",
         "Ding": "Ding, Liren"}


def main(root):
    chunks = []
    for dirpath, _, files in os.walk(root):
        for name in files:
            if name.endswith(".pgn"):
                text = open(os.path.join(dirpath, name), encoding="latin-1").read()
                chunks += re.split(r"\n(?=\[Event )", text)
    out = []
    for white, black, year, event, rnd in GAMES:
        versions = {}
        # Filtre rapide sur le texte des en-têtes, avant tout rejeu.
        pattern_w = re.compile(r'\[White "[^"]*%s' % re.escape(white), re.I)
        pattern_b = re.compile(r'\[Black "[^"]*%s' % re.escape(black), re.I)
        for chunk in chunks:
            if not (pattern_w.search(chunk) and pattern_b.search(chunk) and f'[Date "{year}' in chunk):
                continue
            game = chess.pgn.read_game(io.StringIO(chunk))
            if game is None or game.errors:
                continue
            h = game.headers
            if white.lower() not in h.get("White", "").lower() or black.lower() not in h.get("Black", "").lower():
                continue
            if h.get("Date", "")[:4] != str(year) or not re.search(event, h.get("Event", "")):
                continue
            if rnd is not None and h.get("Round") != rnd:
                continue
            board = game.board()
            for move in game.mainline_moves():
                board.push(move)
            versions.setdefault(board.board_fen() + str(board.ply()), game)
        if len(versions) != 1:
            sys.exit(f"{white}–{black} {year} : {len(versions)} versions distinctes, aucune retenue")
        game = next(iter(versions.values()))
        clean = chess.pgn.Game()
        for tag in KEPT:
            if game.headers.get(tag) and game.headers[tag] != "?":
                clean.headers[tag] = game.headers[tag]
        clean.headers["White"], clean.headers["Black"] = NAMES[white], NAMES[black]
        clean.headers["Famous"] = "1"
        node = clean
        for move in game.mainline_moves():
            node = node.add_variation(move)
        out.append(str(clean))
        print(f"{game.headers['White']} – {game.headers['Black']} {year} ({game.headers['Event']}, r{game.headers.get('Round')}) "
              f"{game.headers['Result']}, {len(list(game.mainline_moves()))} demi-coups")
    with open(OUTPUT, "w", encoding="utf-8") as handle:
        handle.write("\n\n".join(out) + "\n")


if __name__ == "__main__":
    main(sys.argv[1])
