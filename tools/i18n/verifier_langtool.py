#!/usr/bin/env python3
"""Grammaire et orthographe des traductions par LanguageTool, EN LOCAL (rien ne quitte la machine).

    brew install languagetool
    /opt/homebrew/opt/languagetool/bin/languagetool-server --port 8081 &        # écoute sur localhost seulement
    python3 tools/i18n/verifier_langtool.py <pt|es|de|it|fr> [--code pt-PT] [--cours] [--tout]

Vérifie les textes du catalogue iOS (hors clés mortes), et avec --cours les explications des cours d'ouvertures.
Les emplacements (%@, %lld) sont remplacés par un mot neutre. Par défaut les règles de ponctuation / majuscule de début
de phrase sont ignorées : un libellé de bouton n'est pas une phrase. Sort un rapport par règle, du plus fréquent au plus rare ;
c'est une liste de QUESTIONS (LanguageTool se trompe sur les noms d'ouvertures, les sigles, le vocabulaire d'échecs).
"""
import glob, json, re, sys, urllib.parse, urllib.request
from collections import Counter, defaultdict
from pathlib import Path

R = Path(__file__).resolve().parents[2]
CODES = {"pt": "pt-BR", "es": "es", "de": "de-DE", "it": "it", "fr": "fr"}
IGNORE = "WHITESPACE_RULE,UPPERCASE_SENTENCE_START,SENTENCE_WHITESPACE,COMMA_PARENTHESIS_WHITESPACE,EN_QUOTES,DOUBLE_PUNCTUATION," \
         "PUNTUACAO_FINAL,FINAL_STOPS,PT_QUOTES,DASH_RULE,UNPAIRED_BRACKETS,TYPOGRAPHY,CAPITALIZATION"


def check(text, code, port=8081):
    data = urllib.parse.urlencode({"language": code, "text": text, "disabledRules": IGNORE}).encode()
    with urllib.request.urlopen(f"http://localhost:{port}/v2/check", data, timeout=60) as r:
        return json.load(r)["matches"]


def propre(s):
    s = re.sub(r"%\d*\$?(?:ll|l)?[@d]", "X", s)
    return re.sub(r"%%", "%", s)


def textes(lang, avec_cours):
    cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    src = "".join(f.read_text(encoding="utf-8", errors="ignore") for d in ("ChessLab", "ChessLabShare") for f in (R / d).rglob("*.swift"))
    for key, v in cat.items():
        t = v.get("localizations", {}).get(lang, {}).get("stringUnit", {}).get("value", "")
        if not t or not re.search(r"[^\W\d_]{3,}", re.sub(r"%\S*", "", t)): continue
        lit = key.replace("\\", "\\\\").replace("\n", "\\n").replace('"', '\\"')
        if v.get("extractionState") == "stale" and lit not in src: continue
        yield f"ios {key[:40]!r}", t
    if avec_cours:
        def walk(o, f, p=""):
            if isinstance(o, dict):
                if isinstance(o.get(lang), str) and "en" in o: yield f"cours {f}{p}", o[lang]
                else:
                    for k, x in o.items(): yield from walk(x, f, p + "/" + k)
            elif isinstance(o, list):
                for i, x in enumerate(o): yield from walk(x, f, p + f"[{i}]")
        for f in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
            yield from walk(json.loads(Path(f).read_text(encoding="utf-8")), Path(f).stem)


def main():
    a = sys.argv[1:]
    lang = a[0]; code = a[a.index("--code") + 1] if "--code" in a else CODES[lang]
    par_regle = defaultdict(list); n = 0
    for ou, t in textes(lang, "--cours" in a):
        n += 1
        for m in check(propre(t), code):
            ctx = m["context"]["text"][max(0, m["context"]["offset"] - 25): m["context"]["offset"] + m["context"]["length"] + 20]
            mot = m["context"]["text"][m["context"]["offset"]: m["context"]["offset"] + m["context"]["length"]]
            par_regle[m["rule"]["id"]].append((ou, mot, ctx.replace("\n", " "), m["message"][:80], [r["value"] for r in m["replacements"][:3]]))
    print(f"{n} textes vérifiés ({code}) — {sum(map(len, par_regle.values()))} remarques")
    for rule, items in sorted(par_regle.items(), key=lambda x: -len(x[1])):
        print(f"\n## {rule} ({len(items)})  {items[0][3]}")
        for ou, mot, ctx, msg, rep in items[:(None if '--tout' in a else 8)]:
            print(f"   {ou:38} …{ctx}…  [{mot}] → {rep}")


if __name__ == "__main__":
    main()
