import json, re, subprocess, sys, time, urllib.parse, io
import chess, chess.pgn
UA = "ChessLabCollectionBuilder/1.0"
def wikitext(title, lang="en"):
    q = f"https://{lang}.wikipedia.org/w/api.php?" + urllib.parse.urlencode({"action": "parse", "page": title, "prop": "wikitext", "format": "json", "formatversion": 2, "redirects": 1})
    time.sleep(1.2)
    out = subprocess.run(["curl", "-s", "-A", UA, q], capture_output=True, text=True).stdout
    try: return json.loads(out)["parse"]["wikitext"]
    except Exception: return ""
def plain(t):
    t = re.sub(r"<ref.*?(</ref>|/>)", " ", t, flags=re.S)
    t = re.sub(r"\{\{\s*chesspunc[^{}]*\}\}", "", t, flags=re.I)
    t = re.sub(r"\((diagram|Diagramm|диаграмма)\)", " ", t, flags=re.I)
    t = re.sub(r"\{\{\s*(cite|sfn|pad|efn|harvnb|refn|chess diagram|Chess diagram)[^{}]*\}\}", " ", t, flags=re.I)
    t = t.replace("{{", " ").replace("}}", " ").replace("|", " ")
    t = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", t)
    t = re.sub(r"'''?|<[^>]+>", " ", t)
    return t
RU = [("Кр", "K"), ("Ф", "Q"), ("Л", "R"), ("С", "B"), ("К", "N"), ("х", "x")]
DE = [("D", "Q"), ("T", "R"), ("L", "B"), ("S", "N")]


def localized(san):
    """La SAN telle quelle, puis lue en notation russe (« Кf3 », « Ф:d4 ») ou allemande (« Sf3 », « Dxd4 »)."""
    yield san
    ru = san
    for a, b in RU:
        ru = ru.replace(a, b)
    ru = ru.replace(":", "x")
    if ru != san:
        yield ru
    if san and san[0] in "DTLS":
        de = dict(DE)[san[0]] + san[1:]
        yield de.replace(":", "x")


def sequences(text):
    """Toutes les suites de coups commençant à « 1. » qui se rejouent sur ≥ 20 demi-coups. Les lignes « ; »
    (coups) d'un article commenté sont recollées entre elles, sans les lignes « : » (commentaires)."""
    defs = "\n".join(l[1:] for l in text.split("\n") if l.startswith(";"))
    body = "\n".join(l for l in text.split("\n") if not l.startswith(":"))   # sans les commentaires
    text = plain(defs + "\n\n" + body).replace("…", "...").replace("–", "-")
    found = []
    for m in re.finditer(r"(?<![\d.])1\.\s*[a-hKQRBNO]", text):
        tokens = re.split(r"\s+", text[m.start(): m.start() + 20000])
        board = chess.Board(); sans = []; skipped = 0; pending_number = False
        for tok in tokens:
            if not tok:
                continue
            if tok in ("1-0", "0-1", "1/2-1/2", "½-½", "*") and skipped == 0:
                break
            numbered = re.match(r"^(\d+)\.(\.\.\.?)?(.*)$", tok)
            if numbered:
                number, dots, rest = int(numbered.group(1)), bool(numbered.group(2)), numbered.group(3)
                expected_black = board.turn == chess.BLACK
                if number != board.fullmove_number or dots != expected_black:
                    if dots is False and expected_black and number == board.fullmove_number:
                        pass  # « 5. Ng5 » suivi de « 5... Ngf6 » : le numéro des Noirs sans points est rare, on l'ignore
                    skipped += 1
                    if skipped > 400: break
                    continue
                pending_number = True
                tok = rest
                if not tok:
                    continue
            elif skipped > 0 and not pending_number:
                # Dans un commentaire, un coup sans numéro n'est jamais pris pour un coup de la partie.
                skipped += 1
                if skipped > 400: break
                continue
            san = tok.strip("!?,;()[]'\"").rstrip(":").replace("0-0-0", "O-O-O").replace("0-0", "O-O")
            move = None
            for candidate in localized(san):
                try:
                    move = board.parse_san(candidate)
                    break
                except Exception:
                    continue
            if move is None:
                if not sans: break
                skipped += 1; pending_number = False
                if skipped > 400: break
                continue
            sans.append(board.san(move)); board.push(move); skipped = 0; pending_number = False
        if len(sans) >= 20:
            found.append(sans)
    # dédoublonner les préfixes
    out = []
    for s in sorted(found, key=len, reverse=True):
        if not any(o[:len(s)] == s for o in out): out.append(s)
    return out
if __name__ == "__main__":
    for title in sys.argv[1:]:
        lang = "en"
        if ":" in title and title.split(":")[0] in ("de", "fr", "ru", "es", "it", "nl"):
            lang, title = title.split(":", 1)
        seqs = sequences(wikitext(title, lang))
        print(f"=== {lang}:{title} : {len(seqs)} partition(s)")
        for s in seqs:
            print(f"   {len(s)} demi-coups | {' '.join(s[:8])} … {' '.join(s[-4:])}")
