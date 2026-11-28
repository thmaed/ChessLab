"""Parties mythiques 1990–2019 relevées dans Wikipédia (28/11/2026) → famous_1990_2019.pgn.

    python3 -I tools/master-games/wiki_famous.py

Les archives du recueil s'arrêtent en 1989, et The Week in Chess (« usage personnel uniquement ») ne peut pas
servir. Les coups d'une partie sont des faits ; ces six-là sont lus dans les articles de Wikipédia qui les donnent
en entier (anglais ou russe), rejoués par python-chess, et chacune est DÉSIGNÉE par un fait vérifiable : le titre
de la partie dans l'article, ou son nombre de demi-coups et son dernier coup — la fin connue de la partie.
"""
import os, sys
import chess, chess.pgn

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wiki_scores import sequences, wikitext  # noqa: E402

OUTPUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "famous_1990_2019.pgn")

# (langue, article, sélection, en-têtes, surnom)
GAMES = [
    ("en", "World Chess Championship 1990", {"heading": "Game 23: Karpov-Kasparov"},
     {"Event": "World Championship", "Site": "Lyon", "Date": "1990", "Round": "23", "White": "Karpov, Anatoly", "Black": "Kasparov, Garry", "Result": "1-0"}, None),
    ("en", "Deep Blue versus Kasparov, 1997, Game 6", {"plies": 37, "last": "c4"},
     {"Event": "IBM Man-Machine", "Site": "New York", "Date": "1997", "Round": "6", "White": "Deep Blue", "Black": "Kasparov, Garry", "Result": "1-0"}, "deep-blue-1997"),
    ("en", "Kasparov's Immortal", {"plies": 87, "last": "Qa7", "fen": "8/Q6p/6p1/5p2/5P2/2p3P1/3r3P/2K1k3"},
     {"Event": "Hoogovens", "Site": "Wijk aan Zee", "Date": "1999", "Round": "4", "White": "Kasparov, Garry", "Black": "Topalov, Veselin", "Result": "1-0"}, "kasparov-immortal"),
    ("en", "Anand's Immortal", {"plies": 46, "last": "Be3"},
     {"Event": "Tata Steel", "Site": "Wijk aan Zee", "Date": "2013", "Round": "4", "White": "Aronian, Levon", "Black": "Anand, Viswanathan", "Result": "0-1"}, "anand-immortal"),
    ("ru", "Матч за звание чемпиона мира по шахматам 2013", {"plies": 56, "last": "Qe1"},
     {"Event": "World Championship", "Site": "Chennai", "Date": "2013", "Round": "9", "White": "Anand, Viswanathan", "Black": "Carlsen, Magnus", "Result": "0-1"}, None),
    ("ru", "Матч за звание чемпиона мира по шахматам 2016", {"plies": 99, "last": "Qh6+"},
     {"Event": "World Championship (rapid tiebreak)", "Site": "New York", "Date": "2016", "Round": "16", "White": "Carlsen, Magnus", "Black": "Karjakin, Sergey", "Result": "1-0"}, None),
]


def pick(text, rule):
    if "heading" in rule:
        i = text.find(rule["heading"])
        if i < 0:
            return None
        found = sequences(text[i:])
        # La première partition APRÈS le titre : la plus proche dans le texte.
        firsts = sorted(found, key=lambda s: text[i:].find(s[0]))
        return firsts[0] if firsts else None
    hits = [s for s in sequences(text) if len(s) == rule["plies"] and s[-1] == rule["last"]]
    if "fen" in rule:
        # La position finale publiée dans l'article (diagramme « The final position »).
        def final(sans):
            board = chess.Board()
            for san in sans:
                board.push_san(san)
            return board.board_fen()
        hits = [s for s in hits if final(s) == rule["fen"]]
    return hits[0] if len(hits) == 1 else None


def main():
    out = []
    for lang, article, rule, headers, nickname in GAMES:
        sans = pick(wikitext(article, lang), rule)
        if not sans:
            sys.exit(f"partie introuvable ou ambiguë : {lang}:{article} {rule}")
        game = chess.pgn.Game()
        for k, v in headers.items():
            game.headers[k] = v
        game.headers["Famous"] = "1"
        if nickname:
            game.headers["Nickname"] = nickname
        game.headers["Source"] = f"https://{lang}.wikipedia.org/wiki/{article.replace(' ', '_')}"
        board, node = chess.Board(), game
        for san in sans:
            move = board.parse_san(san)
            node = node.add_variation(move)
            board.push(move)
        out.append(str(game))
        print(f"{headers['White']} – {headers['Black']} {headers['Date']} : {len(sans)} demi-coups, fin {sans[-1]}")
    with open(OUTPUT, "w", encoding="utf-8") as handle:
        handle.write("\n\n".join(out) + "\n")


if __name__ == "__main__":
    main()
