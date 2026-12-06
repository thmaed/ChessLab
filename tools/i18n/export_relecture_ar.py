#!/usr/bin/env python3
"""Prépare le dossier de relecture de l'arabe, avec l'ANGLAIS comme source (le relecteur lit l'anglais).

    python3 tools/i18n/export_relecture_ar.py

Écrit AppStoreSubmission/relecture-ar/ :
  app-ar.csv        les textes de l'app iOS : English | العربية | correction
  android-ar.csv    les textes propres à Android (le reste est repris d'iOS) : name | English | العربية | correction
  courses-ar.csv    les explications des cours d'ouvertures et de finales : course | where | English | العربية | correction
  eco-ar.csv        les noms d'ouvertures
  stores-ar.md      les fiches App Store et Google Play (anglais puis arabe) et les nouveautés 2.7
  README.md         ce qu'on demande au relecteur (en anglais)
"""
import csv, glob, json, re
import xml.etree.ElementTree as ET
from pathlib import Path

R = Path(__file__).resolve().parents[2]
OUT = R / "AppStoreSubmission/relecture-ar"
OUT.mkdir(parents=True, exist_ok=True)


def val(loc, lang):
    e = loc.get(lang)
    if not isinstance(e, dict): return ""
    u = e.get("stringUnit")
    if u: return u.get("value", "")
    v = e.get("variations", {}).get("plural")
    if v: return " | ".join(f"{k}: {x['stringUnit']['value']}" for k, x in v.items())
    return ""


LETTERS = re.compile(r"[A-Za-zÀ-ÿ]{2,}")
cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
n = 0
with open(OUT / "app-ar.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["English", "العربية", "correction"])
    for k, v in cat.items():
        loc = v.get("localizations", {})
        ar = val(loc, "ar")
        if not ar: continue
        en = val(loc, "en") or val(loc, "fr") or k
        if not LETTERS.search(re.sub(r"%(?:\d+\$)?(?:l{0,2})[@dDiuxXfsS]", "", en)): continue   # symboles, formats purs
        w.writerow([en, ar, ""]); n += 1
print("app-ar.csv :", n)


def unesc(t):
    return (t or "").replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n").replace("\\@", "@").replace("\\?", "?")


en_res = {}
root = ET.parse(R / "android/app/src/main/res/values/strings_app.xml").getroot()
for e in root:
    if e.tag == "string": en_res[e.get("name")] = unesc("".join(e.itertext()))
    elif e.tag == "plurals":
        for i in e: en_res[f"{e.get('name')}#{i.get('quantity')}"] = unesc("".join(i.itertext()))
extra = json.loads((R / "tools/i18n/work/android-extra-ar.json").read_text(encoding="utf-8"))
k = 0
with open(OUT / "android-ar.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["name", "English", "العربية", "correction"])
    for name, d in extra.items():
        en = en_res.get(name, "")
        if not LETTERS.search(en): continue
        w.writerow([name, en, d["ar"], ""]); k += 1
print("android-ar.csv :", k)


def walk(o, path=""):
    if isinstance(o, dict):
        if isinstance(o.get("ar"), str) and "en" in o:
            yield path, o
        else:
            for kk, x in o.items(): yield from walk(x, f"{path}/{kk}")
    elif isinstance(o, list):
        for i, x in enumerate(o): yield from walk(x, f"{path}[{i}]")


m = 0
seen = set()
with open(OUT / "courses-ar.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["course", "where", "English", "العربية", "correction"])
    for p in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
        for path, o in walk(json.loads(Path(p).read_text(encoding="utf-8"))):
            if o["en"] in seen: continue      # le même texte revient dans plusieurs cours : une seule ligne à relire
            seen.add(o["en"])
            w.writerow([Path(p).stem, path, o["en"], o["ar"], ""]); m += 1
print("courses-ar.csv :", m, "textes uniques")

eco = json.loads((R / "ChessLab/Resources/eco_openings.json").read_text(encoding="utf-8"))
with open(OUT / "eco-ar.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["ECO", "English", "العربية", "correction"])
    done = set()
    for e in eco:
        if e["name_en"] in done: continue
        done.add(e["name_en"]); w.writerow([e["eco"], e["name_en"], e.get("name_ar", ""), ""])
print("eco-ar.csv :", len(done))

meta = (R / "AppStoreSubmission/METADATA.md").read_text(encoding="utf-8")
parts = ["# ChessLab — store listings in Arabic (draft, to be reviewed)\n",
         "Written by Claude, WITHOUT native review. For each store: the English text first, then the Arabic.\n"]


def section(title_start, end_marker="\n## "):
    i = meta.index("\n## " + title_start); j = meta.index(end_marker, i + 4)
    return meta[i:j].strip()


parts.append("# App Store — English (reference)\n\n" + section("English"))
parts.append("# App Store — Arabic (ar-SA)\n\n" + section("العربية"))
news = section("Nouveautés de cette version")
for sub in ("English", "العربية"):
    mm = re.search(r"### " + re.escape(sub) + r"\n\n```\n(.*?)\n```", news, re.S)
    if mm: parts.append(f"# What's new in 2.7 — {sub}\n\n```\n{mm.group(1)}\n```")
play = R / "android/app/src/main/play"
for loc, label in (("en-US", "English (reference)"), ("ar", "Arabic")):
    d = play / "listings" / loc
    block = [f"# Google Play — {label}\n"]
    for nom in ("title", "short-description", "full-description"):
        block.append(f"## {nom}\n\n```\n{(d / (nom + '.txt')).read_text(encoding='utf-8').strip()}\n```")
    block.append(f"## release notes\n\n```\n{(play / 'release-notes' / loc / 'production.txt').read_text(encoding='utf-8').strip()}\n```")
    parts.append("\n\n".join(block))
(OUT / "stores-ar.md").write_text("\n\n".join(parts) + "\n", encoding="utf-8")
print("stores-ar.md")

(OUT / "README.md").write_text("""# ChessLab — Arabic review

Thank you for reviewing. The English text is the source; the Arabic was written by an AI (Claude), **never checked by a native speaker**.
Please correct what is wrong, awkward or too literal. Leave the **correction** column empty when the Arabic is fine.

## Files
1. `app-ar.csv` — the app's screens and messages (English | Arabic | correction).
2. `android-ar.csv` — a few hundred texts that exist only in the Android app (name | English | Arabic | correction).
3. `courses-ar.csv` — the explanations in the opening and endgame courses (about 2,400 sentences; each distinct sentence once).
4. `eco-ar.csv` — names of openings (Sicilian Defence, Queen's Gambit…).
5. `stores-ar.md` — the App Store and Google Play pages, and the release notes.

Open the CSV files in Excel / Numbers / Google Sheets (they are UTF-8).

## What to know
- **Register**: everyday Arabic that chess players across the Arab world understand — simple Modern Standard Arabic, no slang specific
  to one country; buttons use the masculine imperative (احفظ، ابدأ). Please flag any word that sounds regional, or that players in your
  country would not use, and suggest the one most players would recognise.
- **Moves are written in standard chess notation**, in Latin letters, exactly as in an English or French lesson: the d-pawn capturing on e5
  is `dxe5`, a knight to f3 is `Nf3`, castling is `O-O`. They are never translated or transliterated.
- **Chess words I used** (check them against what players actually say, e.g. on Lichess or Chess.com in Arabic):

| English | Arabic |
| --- | --- |
| game / move / board / square | مباراة / نقلة / رقعة / مربع |
| pawn / knight / bishop / rook / queen / king | بيدق / حصان / فيل / قلعة / وزير / ملك |
| check / checkmate / stalemate / draw | كش / كش مات / جمود / تعادل |
| castling (short / long) / en passant | تبييت (قصير / طويل) / الأخذ بالتجاوز |
| opening / middlegame / endgame | افتتاح / منتصف اللعب / نهاية اللعب |
| gambit / defence / fork / pin / skewer | غامبت / دفاع / شوكة / تثبيت / سيخ |
| puzzle / engine / analysis | لغز / محرك / تحليل |
| blunder / mistake / inaccuracy | خطأ فادح / خطأ / عدم دقة |
| brilliant / great / best / excellent / good | رائعة / عظيمة / الأفضل / ممتازة / جيدة |
| White / Black | الأبيض / الأسود |
| Masterstroke (a mode of the app) | ضربة المعلم |

- **Do not translate**: moves (Nf3, O-O, exd5…), ChessLab, Stockfish, Maia, Elo, FSRS, PGN, FEN, Lichess, Chess.com, iCloud.
- **Moves stay in Latin letters** (K Q R B N), like on Lichess; digits are Western (0-9). The board is never mirrored.
- Marks such as `%@`, `%lld`, `%1$d` are placeholders filled in by the app: keep them as they are. In `android-ar.csv`, `%%` means a literal %.
- Plurals: Arabic has six plural forms; I wrote number-neutral sentences (e.g. "النقلات الملعوبة: 3") to avoid agreement errors.
- The sentences in `courses-ar.csv` come from chess lessons; the idea of each position matters more than word-for-word fidelity.
""", encoding="utf-8")
print("README.md")
