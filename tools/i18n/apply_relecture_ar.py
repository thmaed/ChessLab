#!/usr/bin/env python3
"""Applique à l'app les corrections du classeur de relecture arabe (colonne « correction »).

    python3 tools/i18n/apply_relecture_ar.py [--dry-run] [classeur.xlsx]

Le classeur est celui qu'écrit export_relecture_ar.py, rempli par les relecteurs. Pour chaque ligne
corrigée, le script remplace l'arabe par la correction PARTOUT où le même texte anglais (+ le même
arabe actuel) apparaît :

  feuille App         → ChessLab/Localizable.xcstrings   (localisation « ar », clé retrouvée par anglais + arabe)
  feuille Android     → tools/i18n/work/android-extra-ar.json (clé = name)
  feuille Courses     → ChessLab/Resources/openings/*.json (champs {en, ar}, partagés avec Android)
  feuille Openings    → ChessLab/Resources/eco_openings.json (name_ar)

Android reprend le catalogue iOS : après ce script, régénérer values-ar avec
`python3 tools/i18n/android_strings.py write ar`.

Les lignes qui touchent à un POINT EN ATTENTE (vocabulaire à faire valider par une locutrice : déclinaisons
régionales, choix entre deux mots…) ne sont PAS appliquées ; elles sont écrites dans
AppStoreSubmission/relecture-ar/en-attente.csv avec la raison, pour être rejouées une fois tranchées
(retirer la règle correspondante de RULES, puis relancer : une ligne déjà appliquée ne correspond plus
à l'arabe actuel et est ignorée).
"""
import csv, difflib, glob, json, re, sys
from pathlib import Path

R = Path(__file__).resolve().parents[2]
DRY = "--dry-run" in sys.argv
args = [a for a in sys.argv[1:] if not a.startswith("--")]
XLSX = Path(args[0]) if args else R / "AppStoreSubmission/relecture-ar/ChessLab-arabic-review.xlsx"
PENDING_CSV = R / "AppStoreSubmission/relecture-ar/en-attente.csv"

# Mots qui, s'ils sont AJOUTÉS ou RETIRÉS par une correction, la mettent en attente d'un avis natif.
RULES = {
    "échec/mat (pluriels, articles, nom de la variante Trois échecs)": {"كشوف", "الكشوف", "المات", "الكش", "حالات", "مات", "كش"},
    "défenses indiennes (ordre des mots)": {"هندي", "الهندي", "للوزير", "الهندية", "هندية"},
    "opposition des rois": {"المعارضة", "التقابل"},
    "transposition": {"تبادل", "بتبادل", "التبادل"},
    "gagner la qualité": {"المبادلة"},
    "tempo / temps": {"تمبو", "بتمبو", "التمبو", "بالتمبو", "كسب", "إضافية"},
    "case faible (trou)": {"حفرة", "ثغرة"},
    "nulle théorique": {"كتابي", "كتابية"},
    "roi seul": {"عارٍ", "وحيد", "عارٍ،"},
    "thématique": {"موضوعي", "الموضوعي", "النموذجي", "المعهود", "المميّز", "النموذجية", "الموضوعية"},
    "tablebase / référence": {"المرجع", "جدول"},
    "hypermoderne": {"حداثي", "الحداثة", "الحداثية", "فائق", "فوق"},
    "partie / ouverture (لعبة)": {"لعبة"},
    "« quoi de plus naturel »": {"أطبع", "طبيعية"},
    "à l'aveugle / visualisation": {"معصوب", "العمى", "التصور"},
    "écrit à la main": {"بخط", "اليد", "يدويًا"},
    "surnom Béton": {"الخرسانة", "الصخرة"},
    "mise en veille de l'écran": {"السكون", "مضاءة", "قفل"},
    "demi-coups": {"نصف", "أنصاف"},
    "verdict (الحكم / النتيجة)": {"الحكم", "النتيجة"},
    "un joueur sur neuf": {"لاعب", "تسعة"},
    "abandonner (Coup de maître)": {"التخلي", "الاستسلام"},
}
TOK = re.compile(r"[؀-ۿ]+|[A-Za-z0-9%$@#\-]+|\S")


def changed_tokens(a, b):
    A, B = TOK.findall(a), TOK.findall(b)
    out = set()
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, A, B, autojunk=False).get_opcodes():
        if op != "equal": out |= set(A[i1:i2]) | set(B[j1:j2])
    return out


def pending_reasons(cur, corr):
    ch = changed_tokens(cur, corr)
    return [k for k, v in RULES.items() if ch & v]


def read_rows(xlsx):
    import openpyxl
    wb = openpyxl.load_workbook(xlsx)
    out = {}
    for ws in wb.worksheets[1:]:
        hdr = [c.value for c in ws[1]]
        L = []
        for i, r in enumerate(ws.iter_rows(min_row=2, values_only=True), start=2):
            d = dict(zip(hdr, r)); d["_row"] = i
            if d.get("correction") and str(d["correction"]).strip(): L.append(d)
        out[ws.title] = L
    return out


def val(loc, lang):
    e = loc.get(lang)
    if not isinstance(e, dict): return ""
    u = e.get("stringUnit")
    if u: return u.get("value", "")
    v = e.get("variations", {}).get("plural")
    if v: return " | ".join(f"{k}: {x['stringUnit']['value']}" for k, x in v.items())
    return ""


def set_ar(loc, new):
    e = loc["ar"]
    if e.get("stringUnit"):
        e["stringUnit"]["value"] = new; return True
    v = e["variations"]["plural"]
    parts = [p.strip() for p in new.split(" | ")]
    got = {}
    for p in parts:
        m = re.match(r"^(zero|one|two|few|many|other): (.*)$", p, re.S)
        if not m: return False
        got[m.group(1)] = m.group(2)
    if set(got) != set(v): return False
    for k, t in got.items(): v[k]["stringUnit"]["value"] = t
    return True


def main():
    rows = read_rows(XLSX)
    pending, stats = [], {}

    def split(sheet, key):
        todo = []
        for d in rows.get(sheet, []):
            cur, corr = d["العربية"] or "", str(d["correction"]).strip()
            # Les espaces de bord comptent (« المستوى: » collé à sa valeur) : le classeur les a perdus, on les rend.
            corr = cur[:len(cur) - len(cur.lstrip())] + corr + cur[len(cur.rstrip()):]
            if cur == corr: continue
            why = pending_reasons(cur, corr)
            if why:
                pending.append([sheet, d["_row"], d.get(key) or d.get("name") or "", d.get("English") or "", cur, corr, " ; ".join(why)])
            else: todo.append((d, cur, corr))
        return todo

    # ---- App : catalogue iOS
    cat_path = R / "ChessLab/Localizable.xcstrings"
    cat = json.loads(cat_path.read_text(encoding="utf-8"))
    idx = {}
    for k, v in cat["strings"].items():
        loc = v.get("localizations", {})
        ar = val(loc, "ar")
        if not ar: continue
        idx.setdefault(((val(loc, "en") or val(loc, "fr") or k), ar), []).append(k)
    ok = miss = bad = 0
    for d, cur, corr in split("App", "English"):
        keys = idx.get((d["English"], cur), [])
        if not keys: miss += 1; print("App : introuvable", d["_row"], d["English"][:60]); continue
        for k in keys:
            if set_ar(cat["strings"][k]["localizations"], corr): ok += 1
            else: bad += 1; print("App : pluriel illisible", d["_row"], d["English"][:60])
    stats["App"] = (ok, miss, bad)
    if not DRY: cat_path.write_text(json.dumps(cat, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # ---- Android : chaînes propres
    ex_path = R / "tools/i18n/work/android-extra-ar.json"
    raw = ex_path.read_text(encoding="utf-8")
    extra = json.loads(raw)
    ok = miss = 0
    for d, cur, corr in split("Android", "name"):
        name = d["name"]
        if extra.get(name, {}).get("ar") != cur: miss += 1; print("Android : introuvable", name); continue
        old = f'"{name}": {{\n"ar": {json.dumps(cur, ensure_ascii=False)}'
        new = f'"{name}": {{\n"ar": {json.dumps(corr, ensure_ascii=False)}'
        if raw.count(old) != 1: miss += 1; print("Android : motif non unique", name); continue
        raw = raw.replace(old, new); ok += 1
    stats["Android"] = (ok, miss, 0)
    if not DRY:
        json.loads(raw); ex_path.write_text(raw, encoding="utf-8")

    # ---- Cours : champs {en, ar}
    todo = {(d["English"], cur): corr for d, cur, corr in split("Courses", "course")}
    seen = set(); changed = 0; diverge = {}
    for p in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
        t = Path(p).read_text(encoding="utf-8"); o = json.loads(t); hit = False

        def walk(x):
            nonlocal hit, changed
            if isinstance(x, dict):
                if isinstance(x.get("ar"), str) and "en" in x:
                    k = (x["en"], x["ar"])
                    if k in todo: x["ar"] = todo[k]; seen.add(k); hit = True; changed += 1
                    else: diverge.setdefault(x["en"], set()).add(x["ar"])
                else:
                    for y in x.values(): walk(y)
            elif isinstance(x, list):
                for y in x: walk(y)
        walk(o)
        if hit and not DRY: Path(p).write_text(json.dumps(o, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    miss = [k for k in todo if k not in seen]
    for k in miss[:20]: print("Cours : introuvable", k[0][:70])
    stats["Courses"] = (len(seen), len(miss), changed)
    # même anglais, arabe différent d'une occurrence à l'autre : à signaler (non appliqué)
    multi = [e for e, s in diverge.items() if len(s) > 1 and any((e, a) in todo for a in s)]
    if multi: print("Cours : même anglais, arabes divergents (partiellement corrigés) :", len(multi))

    # ---- ECO
    eco_path = R / "ChessLab/Resources/eco_openings.json"
    eco = json.loads(eco_path.read_text(encoding="utf-8"))
    ok = miss = 0
    for d, cur, corr in split("Openings (ECO)", "ECO"):
        hits = [e for e in eco if e["name_en"] == d["English"] and e.get("name_ar") == cur]
        if not hits: miss += 1; print("ECO : introuvable", d["English"]); continue
        for e in hits: e["name_ar"] = corr
        ok += 1
    stats["ECO"] = (ok, miss, 0)
    if not DRY: eco_path.write_text(json.dumps(eco, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    with open(PENDING_CSV, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f); w.writerow(["feuille", "ligne", "clé", "English", "arabe actuel", "correction non appliquée", "point en attente"])
        w.writerows(pending)
    print("\n(appliquées, introuvables, autres) :", stats)
    print("en attente :", len(pending), "→", PENDING_CSV.relative_to(R))
    if DRY: print("(--dry-run : rien d'écrit sauf le CSV)")


main()
