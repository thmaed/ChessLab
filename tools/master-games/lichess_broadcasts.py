"""Parties d'élite depuis 2020, tirées de la base des retransmissions de Lichess (CC BY-SA 4.0) — 28/11/2026.

    python3 -I tools/master-games/lichess_broadcasts.py <dossier>

Télécharge chaque mois (`lichess_db_broadcast_AAAA-MM.pgn.zst`), décompresse AU FIL de l'eau (zstd) et ne garde
que les parties de PREMIER ORDRE : cadence classique (ni rapide, ni blitz, ni Chess960/Freestyle), les deux joueurs
classés 2700 ou plus — et grands maîtres quand le titre est indiqué. Écrit <dossier>/elite_2020.pgn ; le choix des
parties du recueil (qualité Stockfish, quotas par joueur) se fait ensuite dans build_collection.py.

Licence : « Broadcast games are released under the Creative Commons Attribution-ShareAlike 4.0 license »
(https://database.lichess.org/#broadcasts) — crédit à Lichess, recueil sous la même licence.
"""
import io, os, re, subprocess, sys

BASE = "https://database.lichess.org/broadcast/lichess_db_broadcast_{}.pgn.zst"
UA = "ChessLabCollectionBuilder/1.0"
NOT_CLASSICAL = re.compile(r"rapid|blitz|bullet|armageddon|960|freestyle|fischer random|speed|chess\.com|online|titled tuesday", re.I)
MIN_ELO = 2700


def months():
    for year in range(2020, 2027):
        for month in range(1, 13):
            if (year, month) <= (2026, 10):
                yield f"{year}-{month:02d}"


def classical(time_control):
    """Cadence classique : au moins 60 minutes de base (« 5400+30 », « 40/7200:1800+30 »)."""
    if not time_control or time_control in ("-", "?"):
        return True                       # inconnue : l'événement en décide
    first = time_control.split(":")[0]
    base = first.split("/")[-1].split("+")[0]
    try:
        return int(base) >= 3600
    except ValueError:
        return True


def keep(headers):
    text = " ".join(headers.get(k, "") for k in ("Event", "Site", "Round", "BroadcastName", "StudyName", "ChapterName"))
    if NOT_CLASSICAL.search(text):
        return False
    if headers.get("Variant", "Standard") not in ("Standard", ""):
        return False
    if not classical(headers.get("TimeControl")):
        return False
    try:
        if int(headers.get("WhiteElo", 0)) < MIN_ELO or int(headers.get("BlackElo", 0)) < MIN_ELO:
            return False
    except ValueError:
        return False
    for side in ("WhiteTitle", "BlackTitle"):
        if headers.get(side) and headers[side] != "GM":
            return False
    return headers.get("Result") in ("1-0", "0-1", "1/2-1/2")


def split_games(stream):
    """Les parties d'un flux PGN, texte brut — sans rien rejouer ici."""
    buf = []
    for line in stream:
        if line.startswith("[Event ") and buf:
            yield "".join(buf)
            buf = []
        buf.append(line)
    if buf:
        yield "".join(buf)


HEADER = re.compile(r'^\[(\w+) "(.*)"\]$', re.M)


def main(folder):
    out_path = os.path.join(folder, "elite_2020.pgn")
    kept = total = 0
    with open(out_path, "w", encoding="utf-8") as out:
        for month in months():
            url = BASE.format(month)
            curl = subprocess.Popen(["curl", "-s", "-f", "-A", UA, url], stdout=subprocess.PIPE)
            zstd = subprocess.Popen(["zstd", "-dc"], stdin=curl.stdout, stdout=subprocess.PIPE)
            curl.stdout.close()
            month_kept = 0
            for raw in split_games(io.TextIOWrapper(zstd.stdout, encoding="utf-8", errors="replace")):
                total += 1
                headers = dict(HEADER.findall(raw))
                if keep(headers):
                    out.write(raw.rstrip() + "\n\n")
                    kept += 1
                    month_kept += 1
            zstd.wait(); curl.wait()
            print(f"{month} : {month_kept} gardées", file=sys.stderr, flush=True)
    print(f"{kept} parties d'élite gardées sur {total}", file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1])
