#!/usr/bin/env python3
"""Prépare le dossier de relecture du portugais pour un locuteur natif (pt-BR et pt-PT).

    python3 tools/i18n/export_relecture_pt.py

Écrit AppStoreSubmission/relecture-pt/ :
  app-pt.csv        tous les textes de l'app (catalogue iOS) : français | anglais | portugais (Brésil) | portugais (Portugal) —
                    la colonne « correction » est à remplir par le relecteur ; le français est la source de vérité. Le portugais
                    du Portugal est tiré du brésilien PAR RÈGLES (tools/i18n/pt_pt_build.py) : à relire avec le plus d'attention
  ouvertures-pt.csv les textes des cours d'ouvertures (fichier, endroit, anglais, portugais, portugais du Portugal s'il diffère)
  fiches-pt.md      les fiches des stores (pt-BR et pt-PT) et les nouveautés de la 2.6
  LISEZ-MOI.md      ce qu'on demande au relecteur
"""
import csv, glob, json, re
from pathlib import Path

R = Path(__file__).resolve().parents[2]
OUT = R / "AppStoreSubmission/relecture-pt"
OUT.mkdir(parents=True, exist_ok=True)


def val(loc, lang):
    u = loc.get(lang, {}).get("stringUnit") if isinstance(loc.get(lang), dict) else None
    if u: return u.get("value", "")
    v = loc.get(lang, {}).get("variations", {}).get("plural") if isinstance(loc.get(lang), dict) else None
    if v: return " | ".join(f"{k}: {x['stringUnit']['value']}" for k, x in v.items())
    return ""


cat = json.loads((R / "ChessLab/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
n = 0
with open(OUT / "app-pt.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["français (source)", "anglais", "portugais (Brésil)", "portugais (Portugal)", "correction"])
    for k, v in cat.items():
        loc = v.get("localizations", {})
        pt = val(loc, "pt")
        if not pt: continue
        w.writerow([val(loc, "fr") or k, val(loc, "en"), pt, val(loc, "pt-PT"), ""]); n += 1
print("app-pt.csv :", n, "textes")


def walk(o, path=""):
    if isinstance(o, dict):
        if isinstance(o.get("pt"), str) and "en" in o:
            yield path, o
        else:
            for k, x in o.items(): yield from walk(x, f"{path}/{k}")
    elif isinstance(o, list):
        for i, x in enumerate(o): yield from walk(x, f"{path}[{i}]")


m = 0
with open(OUT / "ouvertures-pt.csv", "w", newline="", encoding="utf-8-sig") as f:
    w = csv.writer(f); w.writerow(["cours", "endroit", "anglais", "portugais (Brésil)", "portugais (Portugal, si différent)", "correction"])
    for p in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
        for path, o in walk(json.loads(Path(p).read_text(encoding="utf-8"))):
            w.writerow([Path(p).stem, path, o["en"], o["pt"], o.get("pt-PT", ""), ""]); m += 1
print("ouvertures-pt.csv :", m, "textes")

meta = (R / "AppStoreSubmission/METADATA.md").read_text(encoding="utf-8")
parts = ["# Fiches des stores en portugais — 2.6\n", "Rédigées par Claude, SANS relecture native. À relire pour pt-BR (Brésil) et pt-PT (Portugal).\n"]
for titre in ("## Português (Brasil)", "## Português (Portugal)"):
    i = meta.index("\n" + titre); j = meta.index("\n## ", i + 4)
    parts.append(meta[i:j].strip() + "\n")
i = meta.index("\n## Nouveautés de cette version"); j = meta.index("\n## ", i + 4)
sec = meta[i:j]
for sub in ("Português (Brasil)", "Português (Portugal)"):
    mm = re.search(r"### " + re.escape(sub) + r"\n\n```\n(.*?)\n```", sec, re.S)
    if mm: parts.append(f"## Nouveautés 2.6 — {sub}\n\n```\n{mm.group(1)}\n```\n")
play = R / "android/app/src/main/play"
for loc in ("pt-BR", "pt-PT"):
    d = play / "listings" / loc
    parts.append(f"## Play Store — {loc}\n")
    for nom in ("title", "short-description", "full-description"):
        parts.append(f"### {nom}\n\n```\n{(d / (nom + '.txt')).read_text(encoding='utf-8').strip()}\n```\n")
    parts.append(f"### notes de version (production)\n\n```\n{(play / 'release-notes' / loc / 'production.txt').read_text(encoding='utf-8').strip()}\n```\n")
(OUT / "fiches-pt.md").write_text("\n".join(parts), encoding="utf-8")
print("fiches-pt.md")

(OUT / "LISEZ-MOI.md").write_text("""# Relecture du portugais — ChessLab 2.6

Merci de relire. Le français est la source de vérité, l'anglais sert de contrôle.

## Ce qu'on vous demande
1. `app-pt.csv` : ~2 000 textes de l'app. Remplir la colonne **correction** seulement là où le portugais est faux,
   maladroit ou trop « traduit ». Laisser vide si c'est bon.
2. `ouvertures-pt.csv` : les explications des cours d'ouvertures (même principe).
3. `fiches-pt.md` : les fiches App Store et Google Play (pt-BR et pt-PT) et les nouveautés de la 2.6.

## Ce qu'il faut savoir
- **Deux portugais dans l'app**. Le BRÉSILIEN (colonne « portugais (Brésil) ») est celui d'origine : « você », « arquivo », « tela »,
  « celular ». Le PORTUGAIS DU PORTUGAL (colonne suivante) en est tiré PAR RÈGLES, puis relu par LanguageTool : « o seu », « ficheiro »,
  « ecrã », « a ler », « guardar », « utilizador »… Il sert aux appareils réglés en portugais du Portugal (et d'Angola, du Mozambique…).
  Dites surtout si une tournure du pt-PT sonne brésilienne ou faussée (accord, place des pronoms, « lance » au lieu de « jogada »).
- Les **fiches pt-PT** sont, elles, écrites en portugais européen (« ecrã », « ficheiro », « telemóvel »…).
- Vocabulaire d'échecs retenu : partida, lance, tabuleiro, casa, coluna / fileira / diagonal, peça, peão, cavalo, bispo,
  torre, dama, rei, xeque, xeque-mate, empate, afogamento (pat), roque pequeno / grande, tablebase, « puzzle » (gardé).
  Lettres des pièces en notation portugaise : R (rei), D (dama), T (torre), B (bispo), C (cavalo).
- Ne se traduisent pas : coups (Nf3, O-O…), ChessLab, Stockfish, Maia, Elo, FSRS, PGN, FEN, Lichess, iCloud, Chess.com.
- Les marques `%@`, `%lld`, `%1$d` sont des emplacements remplacés par l'app : à laisser tels quels.
- Nom de l'app : « ChessLab » (repli prévu : « ChessLab Xadrez » si le nom est pris dans une des boutiques).
""", encoding="utf-8")
