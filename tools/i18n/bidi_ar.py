#!/usr/bin/env python3
"""Sens d'affichage de l'arabe : empêche les signes collés à un coup (+ # ! ?) de s'envoler à gauche du coup.

    python3 tools/i18n/bidi_ar.py [--dry]

Problème (constaté le 07/12/2026 avec CoreText) : dans un paragraphe de droite à gauche, un coup en lettres latines suivi de
« + », « ?! », « !! »… puis d'une lettre arabe ou de la fin de la ligne s'affiche « +Qc3 », « ?!Nxe4 » — le signe passe à
GAUCHE du coup, et « ?! » se lit « !? » (autre annotation). Les signes neutres prennent le sens du paragraphe.
Remède : une marque gauche-à-droite invisible (U+200E, LRM) juste après le signe — ou autour d'une annotation isolée
(«?!», «!!»…). Elle ne change ni le texte lu à voix haute ni la recherche ; idempotent.
Deuxième défaut (08/12/2026, vu sur la capture de la fiche) : une phrase qui COMMENCE par un coup ou un `%@` est un paragraphe de gauche à
droite — voir `needs_rlm` : on lui ajoute un RLM en tête.
Touche : l'arabe du catalogue iOS, des cours (`ar`), de android-extra-ar.json, et values-ar (écrit AUSSI par
`android_strings.py write ar`, à relancer après un changement de sources).
"""
import glob, json, re, sys, unicodedata
from pathlib import Path

R = Path(__file__).resolve().parents[2]
DRY = "--dry" in sys.argv
LRM = "‎"
RLM = "‏"
AR = r"؀-ۿ"
# un coup / mot latin terminé par + # ! ?  suivi (après espaces) d'une lettre arabe, d'une ponctuation arabe ou de la fin
ATTACHED = re.compile(rf"([A-Za-z0-9=][+#!?]+)(?!{LRM})(?=\s*(?:[{AR}]|$|[،؛.)»\]\"]))")
# annotation isolée (« ?! », « !! », « ? »…), pas collée à une lettre ou un chiffre
ISOLATED = re.compile(rf"(?<![A-Za-z0-9{AR}{LRM}])([!?]{{1,2}})(?![A-Za-z0-9{AR}{LRM}])")

# Suite de coups : « 5.f3 », « 4…Nf6?? 5.Nc6+! », « …Nc6 », « 1. e4 e5 2. Nf3 ». Après une lettre arabe, un chiffre devient un nombre
# arabe (AN) et le point ou « … » qui le suit prend le sens du paragraphe : « 1.e4 e5 » s'affiche « e4 e5 . 1 ».
_SAN = r"(?:O-O(?:-O)?|0-0(?:-0)?|[KQRBNP]?[a-h]?[1-8]?[x×]?[a-h][1-8](?:=[QRBN])?|[KQRBN][x×][KQRBNP])[+#]?[!?]{0,2}"
_NUM = r"(?:\d+(?:\.\.\.|…|\.)\s?)"
_TOK = rf"(?:{_NUM}(?:…)?{_SAN}|(?:…|\.\.\.){_SAN})"
MOVES = re.compile(rf"{LRM}?((?<![A-Za-z0-9]){_TOK}(?: {_TOK})*){LRM}?")
# (le dernier signe d'un coup est déjà dans _SAN ; un point final de phrase reste dehors)

# Sens du PARAGRAPHE : il suit le premier caractère « fort » (Text de SwiftUI, TextView d'Android). Une phrase qui commence par un coup
# (« Nxf7: شوكة على… ») ou par un `%@` que l'app remplira par un coup devient un paragraphe de gauche à droite : le point final passe à
# DROITE. Remède : une marque droite-à-gauche invisible (U+200F, RLM) en tête. Le LRM posé autour d'un coup en tête compte aussi comme
# « fort gauche » : il faut donc le précéder du RLM.
_PH = re.compile(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?(lld|ld|d|u|@|f|lf|s|%)")
def needs_rlm(t: str) -> bool:
    i = 0
    while i < len(t):
        c = t[i]
        if c == "%":
            m = _PH.match(t, i)
            if m:
                if m.group(1) in ("@", "s"):
                    return True       # texte inconnu, souvent un coup en lettres latines
                i = m.end(); continue
        bc = unicodedata.bidirectional(c)
        if bc in ("R", "AL"): return False
        if bc == "L": return True
        i += 1
    return False

def fix(t: str) -> str:
    if not re.search(rf"[{AR}]", t):
        return t                      # pas d'arabe : rien à protéger
    t = _fix(t)
    return RLM + t if needs_rlm(t) else t

def _fix(t: str) -> str:
    t = MOVES.sub(lambda m: LRM + m.group(1) + LRM, t)
    t = ATTACHED.sub(lambda m: m.group(1) + LRM, t)
    t = ISOLATED.sub(lambda m: LRM + m.group(1) + LRM, t)
    return t

changed = {}
def count(src):
    changed[src] = changed.get(src, 0) + 1

# 1. catalogue iOS
p = R / "ChessLab/Localizable.xcstrings"
d = json.loads(p.read_text(encoding="utf-8"))
for k, v in d["strings"].items():
    u = v.get("localizations", {}).get("ar", {}).get("stringUnit")
    if u and (n := fix(u["value"])) != u["value"]:
        u["value"] = n; count("catalogue")
if not DRY and changed.get("catalogue"):
    p.write_text(json.dumps(d, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

# 2. cours : texte brut en JSON compact, on ne réécrit que si quelque chose change
def walk(o):
    if isinstance(o, dict):
        for k, x in o.items():
            if k == "ar" and isinstance(x, str):
                n = fix(x)
                if n != x: o[k] = n; count("cours")
            else: walk(x)
    elif isinstance(o, list):
        for x in o: walk(x)
for f in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
    raw = Path(f).read_text(encoding="utf-8"); obj = json.loads(raw); before = changed.get("cours", 0)
    walk(obj)
    if changed.get("cours", 0) != before and not DRY:
        Path(f).write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")) + ("\n" if raw.endswith("\n") else ""), encoding="utf-8")

# 3. chaînes Android propres à l'arabe
p = R / "tools/i18n/work/android-extra-ar.json"
x = json.loads(p.read_text(encoding="utf-8")); raw = p.read_text(encoding="utf-8")
for k, v in x.items():
    if isinstance(v, dict) and isinstance(v.get("ar"), str) and (n := fix(v["ar"])) != v["ar"]:
        v["ar"] = n; count("android-extra")
if not DRY and changed.get("android-extra"):
    p.write_text(json.dumps(x, ensure_ascii=False, indent=0) + ("\n" if raw.endswith("\n") else ""), encoding="utf-8")

# 4. values-ar (filet : ce que `android_strings.py write ar` n'aurait pas régénéré)
for f in glob.glob(str(R / "android/**/values-ar/*.xml"), recursive=True):
    if "/build/" in f: continue
    s = Path(f).read_text(encoding="utf-8")
    def sub(m):
        n = fix(m.group(2))
        if n != m.group(2): count("android-xml")
        return m.group(1) + n + m.group(3)
    s2 = re.sub(r'(<(?:string name="[^"]+"|item)[^>]*>)(.*?)(</(?:string|item)>)', sub, s, flags=re.S)
    if s2 != s and not DRY: Path(f).write_text(s2, encoding="utf-8")
print(("À changer : " if DRY else "Changé : ") + (", ".join(f"{k} {v}" for k, v in changed.items()) or "rien"))
