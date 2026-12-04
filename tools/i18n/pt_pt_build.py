#!/usr/bin/env python3
"""Écrit la variante pt-PT de l'app (portugais du Portugal) à partir du portugais existant (d'esprit brésilien).

    python3 tools/i18n/pt_pt_build.py [--lt] [--cache FICHIER]       # --lt : passe LanguageTool (serveur local, port 8081)

Entrées  : les textes `pt` du catalogue iOS, de `values-pt/strings_app.xml` et des cours (ChessLab/Resources/openings/*.json).
Sorties  : - `pt-PT` dans les trois catalogues iOS (Localizable, InfoPlist, ChessLabShare) — COMPLET : chaque clé qui a un `pt` ;
           - `android/app/src/main/res/values-pt-rPT/strings_app.xml` — seulement ce qui DIFFÈRE du portugais brésilien (Android
             retombe sur `values-pt` pour le reste) ;
           - une clé `"pt-PT"` dans chaque texte de cours qui diffère (l'app retombe sur `pt` sinon).
--refresh REGEX : ne recalcule que les textes dont la source correspond (le reste vient du cache).
Correctifs à la main : `tools/i18n/work/pt-PT-overrides.json` {texte pt → texte pt-PT}, appliqués en dernier.
Relançable : le résultat ne dépend que des entrées (la passe LanguageTool est mise en cache dans --cache).
"""
import glob, json, re, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from ptbr_to_ptpt import convert

R = Path(__file__).resolve().parents[2]
WORK = R / "tools/i18n/work"
args = sys.argv[1:]
USE_LT = "--lt" in args
CACHE = Path(args[args.index("--cache") + 1]) if "--cache" in args else Path("/tmp/pt-PT-cache.json")
cache = json.loads(CACHE.read_text(encoding="utf-8")) if CACHE.exists() else {}
if "--refresh" in args:   # recalcule seulement les textes dont la SOURCE correspond (après une retouche des règles)
    _rx = re.compile(args[args.index("--refresh") + 1])
    cache = {k: v for k, v in cache.items() if not _rx.search(k.split("|", 1)[1])}
OVERRIDES = json.loads((WORK / "pt-PT-overrides.json").read_text(encoding="utf-8")) if (WORK / "pt-PT-overrides.json").exists() else {}
todo_report = []


def to_pt(text, kind):
    """pt → pt-PT pour un texte : règles (sans « você »), LanguageTool, « você », puis correctifs à la main."""
    if text in OVERRIDES: return OVERRIDES[text]
    key = f"{kind}|{text}"
    if key in cache: return cache[key]
    out = convert(text, kind, "pre")
    if USE_LT and out.strip():
        import pt_pt_lt
        out, todo = pt_pt_lt.fix(out)
        todo_report.extend((text[:60], r, w) for r, w in todo)
    out = convert(out, kind, "post")
    cache[key] = out
    return out


def prefetch(items):
    """Passe LanguageTool en parallèle sur tous les textes inconnus du cache."""
    new = [(t, k) for t, k in dict.fromkeys(items) if f"{k}|{t}" not in cache and t not in OVERRIDES and t.strip()]
    if not USE_LT:
        return
    import pt_pt_lt
    from concurrent.futures import ThreadPoolExecutor
    conv = [convert(t, k, "pre") for t, k in new]
    with ThreadPoolExecutor(6) as ex:
        res = list(ex.map(pt_pt_lt.fix, conv))
    for (t, k), (out, todo) in zip(new, res):
        cache[f"{k}|{t}"] = convert(out, k, "post")
        todo_report.extend((t[:60], r, w) for r, w in todo)
    CACHE.write_text(json.dumps(cache, ensure_ascii=False), encoding="utf-8")
    print(f"  LanguageTool : {len(new)} textes traités")


# ── catalogues iOS ───────────────────────────────────────────────────────────────────────────────
def ios_catalog(path, sep):
    p = R / path
    raw = p.read_text(encoding="utf-8")
    d = json.loads(raw)
    items = []
    for v in d["strings"].values():
        pt = v.get("localizations", {}).get("pt")
        if not pt: continue
        if "stringUnit" in pt: items.append((pt["stringUnit"]["value"], "ui"))
        for x in pt.get("variations", {}).get("plural", {}).values(): items.append((x["stringUnit"]["value"], "ui"))
    prefetch(items)
    n = 0
    for v in d["strings"].values():
        loc = v.get("localizations", {})
        pt = loc.get("pt")
        if not pt: continue
        new = json.loads(json.dumps(pt))
        if "stringUnit" in new: new["stringUnit"]["value"] = to_pt(new["stringUnit"]["value"], "ui")
        for x in new.get("variations", {}).get("plural", {}).values(): x["stringUnit"]["value"] = to_pt(x["stringUnit"]["value"], "ui")
        rebuilt = {}
        for k, x in loc.items():
            if k == "pt-PT": continue
            rebuilt[k] = x
            if k == "pt": rebuilt["pt-PT"] = new
        v["localizations"] = rebuilt
        n += 1
    out = json.dumps(d, indent=2, ensure_ascii=False, separators=sep) + "\n"
    p.write_text(out, encoding="utf-8")
    print(f"  {path} : {n} textes pt-PT")


# ── Android ──────────────────────────────────────────────────────────────────────────────────────
def android():
    src = (R / "android/app/src/main/res/values-pt/strings_app.xml").read_text(encoding="utf-8")
    strings = re.findall(r'^( *)<string name="([^"]+)"([^>]*)>(.*)</string>$', src, re.M)
    plurals = re.findall(r'<plurals name="([^"]+)">(.*?)</plurals>', src, re.S)
    items = [(t, "ui") for _, _, _, t in strings]
    for _, body in plurals: items += [(t, "ui") for t in re.findall(r"<item quantity=\"[a-z]+\">(.*?)</item>", body)]
    prefetch(items)
    out = ['<?xml version="1.0" encoding="utf-8"?>',
           "<!-- Portugais du Portugal : SEULEMENT ce qui diffère de values-pt (Android retombe sur le portugais brésilien pour le reste).",
           "     Généré par tools/i18n/pt_pt_build.py ; ne pas modifier à la main (correctifs : tools/i18n/work/pt-PT-overrides.json). -->",
           "<resources>"]
    n = 0
    for ind, name, attrs, text in strings:
        new = to_pt(text, "ui")
        if new != text:
            out.append(f'{ind}<string name="{name}"{attrs}>{new}</string>'); n += 1
    for name, body in plurals:
        its = re.findall(r"<item quantity=\"([a-z]+)\">(.*?)</item>", body)
        new = [(q, to_pt(t, "ui")) for q, t in its]
        if any(a != b for (_, a), (_, b) in zip(its, new)):
            out.append(f'    <plurals name="{name}">')
            out += [f'        <item quantity="{q}">{t}</item>' for q, t in new]
            out.append("    </plurals>"); n += 1
    out.append("</resources>")
    d = R / "android/app/src/main/res/values-pt-rPT"
    d.mkdir(exist_ok=True)
    (d / "strings_app.xml").write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"  values-pt-rPT/strings_app.xml : {n} entrées")


# ── cours ────────────────────────────────────────────────────────────────────────────────────────
PT_FIELD = re.compile(r'"pt":"((?:[^"\\]|\\.)*)"')


def cours():
    files = sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json")))
    items = []
    for f in files:
        for m in PT_FIELD.finditer(Path(f).read_text(encoding="utf-8")):
            items.append((json.loads('"' + m.group(1) + '"'), "cours"))
    prefetch(items)
    total = changed = 0
    for f in files:
        txt = Path(f).read_text(encoding="utf-8")
        txt = re.sub(r',"pt-PT":"(?:[^"\\]|\\.)*"', "", txt)   # relançable

        def sub(m):
            nonlocal total, changed
            pt = json.loads('"' + m.group(1) + '"')
            new = to_pt(pt, "cours")
            total += 1
            if new == pt: return m.group(0)
            changed += 1
            return m.group(0) + ',"pt-PT":' + json.dumps(new, ensure_ascii=False, separators=(",", ":"))

        Path(f).write_text(PT_FIELD.sub(sub, txt), encoding="utf-8")
    print(f"  cours : {changed} textes sur {total} ont une variante pt-PT")


if __name__ == "__main__":
    ios_catalog("ChessLab/Localizable.xcstrings", (",", ": "))
    ios_catalog("ChessLab/Resources/InfoPlist.xcstrings", (",", " : "))
    ios_catalog("ChessLabShare/Localizable.xcstrings", (",", ": "))
    android()
    cours()
    CACHE.write_text(json.dumps(cache, ensure_ascii=False), encoding="utf-8")
    if todo_report:
        Path(str(CACHE) + ".todo.txt").write_text("\n".join(f"{a} | {b} | {c}" for a, b, c in todo_report), encoding="utf-8")
        print(f"  {len(todo_report)} remarques LanguageTool non appliquées : {CACHE}.todo.txt")
