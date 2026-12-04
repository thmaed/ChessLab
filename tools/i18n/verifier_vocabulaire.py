#!/usr/bin/env python3
"""Recoupe le vocabulaire des traductions de l'app avec celui de Lichess (traductions publiques, relues par sa communauté).

    python3 tools/i18n/verifier_vocabulaire.py <dossier des XML Lichess> [langue ...]    # défaut : toutes

Pour chaque texte COURT du catalogue iOS (≤ 4 mots) dont l'anglais est identique à un texte de Lichess, compare notre
traduction à la leur. Un écart n'est pas une faute : c'est une question à se poser (terme d'échecs différent ? ordre ?).
Les XML se téléchargent avec `--fetch <dossier>` depuis github.com/lichess-org/lila (translation/dest et translation/source) ;
ils servent à VÉRIFIER seulement : aucune phrase de Lichess n'est copiée dans le dépôt.
"""
import json, re, sys, urllib.request
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

R = Path(__file__).resolve().parents[2]
LOC = {"fr": "fr-FR", "es": "es-ES", "de": "de-DE", "it": "it-IT", "pt": "pt-BR", "pt-PT": "pt-PT"}
DOMAINS = ["site", "puzzle", "puzzleTheme", "variant", "preferences", "study", "practice", "learn", "challenge", "perfStat", "settings"]
RAW = "https://raw.githubusercontent.com/lichess-org/lila/master/translation/"


def fetch(dest):
    dest = Path(dest); dest.mkdir(parents=True, exist_ok=True)
    for d in DOMAINS:
        for loc in ["en"] + sorted(set(LOC.values())):
            url = RAW + (f"source/{d}.xml" if loc == "en" else f"dest/{d}/{loc}.xml")
            try: (dest / f"{d}-{loc}.xml").write_bytes(urllib.request.urlopen(url, timeout=30).read())
            except Exception as e: print("  ✗", url, e)


def parse(path):
    out = {}
    try: root = ET.parse(path).getroot()
    except Exception: return out
    for e in root:
        n = e.get("name")
        if e.tag == "string": out[n] = (e.text or "")
        elif e.tag == "plurals":
            for it in e:
                if it.get("quantity") == "other": out[n] = it.text or ""
    return out


def norm(s):
    s = s.replace("\\'", "'").replace("\\\"", "\"").replace("’", "'")
    return re.sub(r"[\s.:!?¿¡…]+$", "", s.strip()).lower()


def main():
    args = sys.argv[1:]
    if args and args[0] == "--fetch":
        fetch(args[1]); return
    d = Path(args[0]); langs = args[1:] or list(LOC)
    cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
    for lang in langs:
        # anglais Lichess normalisé -> {traduction normalisée: (texte, domaine)}
        ref = defaultdict(dict)
        for dom in DOMAINS:
            en = parse(d / f"{dom}-en.xml"); tr = parse(d / f"{dom}-{LOC[lang]}.xml")
            for k, v in en.items():
                if k in tr and tr[k].strip(): ref[norm(v)][norm(tr[k])] = (tr[k].replace("\\'", "'"), dom)
        key = "pt" if lang.startswith("pt") else lang
        ecarts = []; compared = 0
        for fr, v in cat.items():
            loc = v.get("localizations", {})
            en = loc.get("en", {}).get("stringUnit", {}).get("value", "")
            ours = loc.get(key, {}).get("stringUnit", {}).get("value", "")
            if not en or not ours or len(en.split()) > 4 or "%" in en: continue
            r = ref.get(norm(en))
            if not r: continue
            compared += 1
            if norm(ours) not in r:
                ecarts.append((en, ours, " / ".join(t for t, _ in list(r.values())[:3])))
        print(f"\n=== {lang} ({LOC[lang]}) — {compared} textes recoupés, {len(ecarts)} écarts")
        for en, ours, theirs in sorted(ecarts):
            print(f"  {en!r:42} nous : {ours!r:38} Lichess : {theirs!r}")


if __name__ == "__main__":
    main()
