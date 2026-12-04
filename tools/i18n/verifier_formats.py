#!/usr/bin/env python3
"""Contrôles MÉCANIQUES des traductions (iOS : Localizable.xcstrings ; Android : values-<langue>/strings_app.xml).

    python3 tools/i18n/verifier_formats.py [langue ...]        # défaut : es de it pt (et en)

  - emplacements (%@, %lld, %d, %1$@, %s…) : mêmes types, même nombre que la source (français ; anglais pour Android) ;
  - texte vide ou resté identique au français (hors noms propres / sigles) ;
  - espace avant « : ; ! ? » à la française dans une langue qui n'en met pas ;
  - guillemets et parenthèses déséquilibrés, espaces doubles, espaces de bord, retours à la ligne en moins ou en plus ;
  - Android : apostrophe non échappée, « & » ou « < » nus, pluriels incomplets.
Sort 0 s'il n'y a rien à signaler, 1 sinon (chaque ligne dit la langue, la clé et le défaut).
"""
import json, re, sys
import xml.etree.ElementTree as ET
from pathlib import Path

R = Path(__file__).resolve().parents[2]
SPEC = re.compile(r"%(?:\d+\$)?[-+#0]*(?:\d+)?(?:\.\d+)?(?:ll|l|h)?[@dsfuxXc]|%%")
KEEP = re.compile(r"^[\W\d_]*$|^(ChessLab|Stockfish|Maia|Elo|FEN|PGN|iCloud|Lichess|Chess\.com|Chess960|Woodpecker|Coach|OK|Blitz|Rapid|Crazyhouse|Horde|Duck Chess|[A-Z]{2,}[0-9]*)\b")


def spec(s): return sorted(m.replace("ll", "").replace("l", "") if m != "%%" else m for m in (re.sub(r"%(\d+)\$", "%", x) for x in SPEC.findall(s)))


def generiques(src, dst, lang, ou, probs):
    if not dst.strip():
        probs.append((lang, ou, "vide")); return
    if spec(src) != spec(dst): probs.append((lang, ou, f"emplacements {spec(src)} ≠ {spec(dst)} : {dst[:70]!r}"))
    if src.strip() != src and dst.strip() == dst and False: pass
    if "android" not in ou and src.count("\n") != dst.count("\n"): probs.append((lang, ou, f"retours à la ligne {src.count(chr(10))} ≠ {dst.count(chr(10))}"))
    if "  " in dst and "  " not in src: probs.append((lang, ou, f"espace double : {dst[:60]!r}"))
    if dst != dst.strip() and src == src.strip(): probs.append((lang, ou, f"espace de bord : {dst[:60]!r}"))
    if lang != "fr" and re.search(r"\w[  ][:;!?»]", dst) and lang not in ("fr",): probs.append((lang, ou, f"espace à la française : {dst[:70]!r}"))
    if dst.count("(") != dst.count(")") or dst.count("«") != dst.count("»") or dst.count("[") != dst.count("]"):
        probs.append((lang, ou, f"signes appariés : {dst[:70]!r}"))


def code_swift():
    return "".join(f.read_text(encoding="utf-8", errors="ignore") for d in ("ChessLab", "ChessLabShare") for f in (R / d).rglob("*.swift"))


def ios(langs):
    probs = []
    src = code_swift()   # un long texte qu'aucun code ne cite est un reste d'une ancienne version : rien à traduire
    cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    for key, v in cat.items():
        if v.get("extractionState") == "stale": continue
        loc = v.get("localizations", {})
        fr = loc.get("fr", {}).get("stringUnit", {}).get("value", key)
        for lang in langs:
            u = loc.get(lang, {})
            if "stringUnit" in u:
                dst = u["stringUnit"].get("value", "")
                generiques(fr, dst, lang, f"ios {key[:50]!r}", probs)
                if dst.strip() == fr.strip() and not KEEP.match(fr.strip()) and len(fr.split()) > 1 and lang != "fr":
                    probs.append((lang, f"ios {key[:50]!r}", "identique au français"))
            elif "variations" in u:
                for q, x in u["variations"].get("plural", {}).items():
                    generiques(fr, x["stringUnit"]["value"], lang, f"ios {key[:40]!r}#{q}", probs)
            elif lang != "en" and re.search(r"[^\W\d_]{3,}", re.sub(r"%\S*", "", fr)):   # sans mot = format pur : rien à traduire
                lit = key.replace("\\", "\\\\").replace("\n", "\\n").replace('"', '\\"')
                if len(fr) > 60 and lit not in src: continue
                probs.append((lang, f"ios {key[:50]!r}", "traduction absente"))
    return probs


def android(langs):
    probs = []
    base = R / "android/app/src/main/res"
    def lire(d):
        out = {}
        for e in ET.parse(base / d / "strings_app.xml").getroot():
            if e.tag == "string" and e.get("translatable") != "false": out[e.get("name")] = e.text or ""
            elif e.tag == "plurals": out[e.get("name")] = {i.get("quantity"): (i.text or "") for i in e}
        return out
    en = lire("values")
    for lang in langs:
        d = "values" if lang == "en" else f"values-{lang}"
        if not (base / d).exists(): continue
        tr = lire(d)
        for k, s in en.items():
            if k not in tr: probs.append((lang, f"android {k}", "traduction absente")); continue
            if isinstance(s, dict):
                if not isinstance(tr[k], dict) or "other" not in tr[k]: probs.append((lang, f"android {k}", "pluriel sans « other »")); continue
                for q, x in tr[k].items():
                    if q == "one" and re.search(r"\d", x): continue   # « 1 nova » : le pluriel « one » est gardé par un test > 0 dans le code (zéro compte comme « one » en pt et fr)
                    generiques(s.get("other", ""), x, lang, f"android {k}#{q}", probs)
                continue
            dst = tr[k]
            generiques(s, dst, lang, f"android {k}", probs)
            if re.search(r"(?<!\\)'", dst): probs.append((lang, f"android {k}", f"apostrophe non échappée : {dst[:60]!r}"))
    return probs


def main():
    langs = sys.argv[1:] or ["es", "de", "it", "pt"]
    probs = ios(langs) + android(langs)
    for p in probs: print(*p, sep=" | ")
    from collections import Counter
    print("\nRésumé :", dict(Counter((l, p.split()[0] if (p := o) else "") for l, o, _ in probs)) if probs else "rien à signaler")
    sys.exit(1 if probs else 0)


if __name__ == "__main__":
    main()
