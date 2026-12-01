#!/usr/bin/env python3
"""Le précalcul Stockfish de « Coup de maître » (29/11/2026).

Pour chaque position du recueil où un coup est à deviner, et pour le coup que le maître y a joué : les SIX
meilleurs coups de Stockfish et leurs évaluations, et celle du coup du maître, tirées de la MÊME recherche (MultiPV 6 ;
si le maître n'est pas parmi les six, une recherche jointe [1er … 6e, maître]). Trois au départ (idée de Ron,
29/11/2026), six depuis le 01/12/2026 : le banc (400 positions, joueurs Maia) montre que les 4e-6e couvrent 11 à 14 %
des coups joués en plus, autant de recherches que le téléphone n'a plus à faire. Les apps n'en AFFICHENT que trois.
Profondeur 20, un cœur par position, mémoire vidée : le résultat est reproductible.

Pourquoi (études du 29/11, scratchpad guess-bench) : la qualité du coup du maître (« !! », « ?! ») et la flèche du
meilleur coup deviennent identiques sur tous les appareils, et le téléphone ne calcule plus que le coup du joueur
(rien du tout s'il joue celui du maître) — deux fois moins de batterie, pour la même justesse des verdicts.

Sortie : ChessLab/Resources/master_engine.tsv, une ligne par (position, coup du maître), 22 colonnes :
    clé  coup_maître  1er  cp  mat  …  6e  cp  mat  cp_maître  mat_maître
(les apps lisent aussi l'ancien format à 13 colonnes, trois coups : 2 + 3 × n + 2 colonnes)
- clé : FNV-1a 64 bits (hexadécimal, 16 caractères) des trois premiers champs du FEN — pièces, trait, roques —
  séparés par une espace ; la prise en passant n'y est pas (les bibliothèques ne l'écrivent pas de la même façon).
  Même calcul dans les apps (`MasterEngineTable.key`).
- coups en notation UCI ; cp du point de vue du joueur au trait ; mat en demi-coups signés, vide sinon ;
  2e à 6e vides s'il y a moins de coups légaux ; cp_maître et mat_maître vides quand le maître joue le meilleur.

Reprise : chaque position calculée est ajoutée au cache local (precompute_cache.tsv, même format, non versionné ;
seules les lignes à 22 colonnes y comptent ;
le fichier livré sert aussi de cache) ; relancer le script
reprend là où il s'était arrêté et ne calcule que les positions nouvelles du recueil.

Usage : python3 precompute_engine.py [--jobs 6] [--depth 20] [--limit N]
"""
import argparse
import multiprocessing as mp
import os
import sys
import time

import chess
import chess.engine
import chess.pgn

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
RECUEIL = os.path.join(ROOT, "ChessLab", "Resources", "master_games.pgn")
OUTPUT = os.path.join(ROOT, "ChessLab", "Resources", "master_engine.tsv")
CACHE = os.path.join(HERE, "precompute_cache.tsv")
HASH_MB = 64
TOP = 6
COLUMNS = 2 + 3 * TOP + 2


def key(board: chess.Board) -> str:
    text = " ".join(board.fen().split()[:3])
    value = 0xCBF29CE484222325
    for byte in text.encode("utf-8"):
        value ^= byte
        value = (value * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return f"{value:016x}"


def jobs_from_recueil():
    """Les (clé, FEN, coup du maître) distincts du recueil, dans l'ordre des parties."""
    seen, jobs = set(), []
    with open(RECUEIL, encoding="utf-8") as handle:
        while (game := chess.pgn.read_game(handle)) is not None:
            board = game.board()
            for move in game.mainline_moves():
                entry = (key(board), move.uci())
                if entry not in seen:
                    seen.add(entry)
                    jobs.append((entry[0], board.fen(), move.uci()))
                board.push(move)
    return jobs


def score_fields(score: chess.engine.PovScore, turn) -> tuple[str, str]:
    pov = score.pov(turn)
    if pov.is_mate():
        mate = pov.mate()
        return ("10000" if mate > 0 else "-10000"), str(mate)
    return str(pov.score()), ""


_engine = None
_depth = 20


def _init(depth):
    global _engine, _depth
    _depth = depth
    _engine = chess.engine.SimpleEngine.popen_uci(_stockfish())
    _engine.configure({"Threads": 1, "Hash": HASH_MB})


def _stockfish():
    for path in ("/opt/homebrew/bin/stockfish", "/usr/local/bin/stockfish"):
        if os.path.exists(path):
            return path
    sys.exit("stockfish introuvable")


def compute(job):
    position_key, fen, master_uci = job
    board = chess.Board(fen)
    master = chess.Move.from_uci(master_uci)
    limit = chess.engine.Limit(depth=_depth)
    _engine.configure({"Clear Hash": None})
    infos = [i for i in _engine.analyse(board, limit, multipv=TOP) if i.get("pv")]
    top = [i["pv"][0] for i in infos]
    scores = {i["pv"][0]: i["score"] for i in infos}
    if master not in top:
        # Le maître hors des six meilleurs : les sept coups, côte à côte, dans une seule recherche.
        _engine.configure({"Clear Hash": None})
        joint = [i for i in _engine.analyse(board, limit, multipv=len(top) + 1, root_moves=top + [master])
                 if i.get("pv")]
        scores = {i["pv"][0]: i["score"] for i in joint}
        top = sorted(top, key=lambda m: -scores[m].pov(board.turn).score(mate_score=100_000))
    fields = [position_key, master_uci]
    for rank in range(TOP):
        if rank < len(top):
            cp, mate = score_fields(scores[top[rank]], board.turn)
            fields += [top[rank].uci(), cp, mate]
        else:
            fields += ["", "", ""]
    if top[0] == master:
        fields += ["", ""]
    else:
        fields += list(score_fields(scores[master], board.turn))
    return "\t".join(fields)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--jobs", type=int, default=6)
    parser.add_argument("--depth", type=int, default=20)
    parser.add_argument("--limit", type=int, default=0, help="ne calculer que N positions (essai)")
    args = parser.parse_args()

    jobs = jobs_from_recueil()
    done = {}
    # Le fichier livré tient lieu de cache entre deux machines (le cache local n'est pas versionné).
    for path in (OUTPUT, CACHE):
        if not os.path.exists(path):
            continue
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                fields = line.rstrip("\n").split("\t")
                if len(fields) == COLUMNS:
                    done[(fields[0], fields[1])] = line.rstrip("\n")
    todo = [job for job in jobs if (job[0], job[2]) not in done]
    if args.limit:
        todo = todo[: args.limit]
    print(f"{len(jobs)} (position, coup du maître) ; {len(done)} en cache ; {len(todo)} à calculer", flush=True)

    start = time.time()
    with open(CACHE, "a", encoding="utf-8") as cache, mp.Pool(args.jobs, initializer=_init, initargs=(args.depth,)) as pool:
        for count, line in enumerate(pool.imap_unordered(compute, todo, chunksize=4), 1):
            cache.write(line + "\n")
            fields = line.split("\t")
            done[(fields[0], fields[1])] = line
            if count % 200 == 0:
                cache.flush()
                rate = count / (time.time() - start)
                remaining = (len(todo) - count) / rate / 3600
                print(f"{count}/{len(todo)} — {rate:.2f} pos/s — reste ~{remaining:.1f} h", flush=True)

    # Le fichier livré : seulement les positions du recueil ACTUEL, triées (diffs lisibles). Jamais incomplet : un
    # essai (--limit) ou un calcul interrompu laisse la table livrée intacte (01/12/2026 : un essai l'avait écrasée).
    wanted = {(job[0], job[2]) for job in jobs}
    lines = sorted(done[entry] for entry in wanted if entry in done)
    if len(lines) < len(wanted):
        print(f"{len(lines)}/{len(wanted)} calculées : {OUTPUT} laissé intact (relancer pour finir)", flush=True)
        return
    with open(OUTPUT, "w", encoding="utf-8") as out:
        out.write("\n".join(lines) + "\n")
    print(f"{OUTPUT} : {len(lines)}/{len(wanted)} lignes", flush=True)


if __name__ == "__main__":
    main()
