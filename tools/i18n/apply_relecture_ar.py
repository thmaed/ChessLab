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

Deuxième temps (décembre 2026) : la relectrice native a tranché 20 des 21 points de la page « 21 points de plus » ;
les règles correspondantes sont dans RESOLUES (leurs lignes sont donc appliquées) et le vocabulaire tranché
(tour = رخ, pat = بات, en passant = بالمرور, tablebase = قاعدة بيانات النهايات, hypermoderne = المدرسة فوق الحديثة,
partie → افتتاح…) est appliqué à TOUS les textes arabes par tools/i18n/vocab_ar.py. Reste ouvert : le point 19
(« à l'aveugle et visualisation », titre de paragraphe d'une fiche, qui n'est pas dans le classeur).

Les lignes qui touchent à un POINT EN ATTENTE (vocabulaire à faire valider par une locutrice : déclinaisons
régionales, choix entre deux mots…) ne sont PAS appliquées ; elles sont écrites dans
AppStoreSubmission/relecture-ar/en-attente.csv avec la raison, pour être rejouées une fois tranchées
(retirer la règle correspondante de RULES, puis relancer : une ligne déjà appliquée ne correspond plus
à l'arabe actuel et est ignorée).
"""
import csv, difflib, glob, json, re, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vocab_ar import normalise, normalise_fiche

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
# Règles tranchées par la relectrice (leurs lignes s'appliquent désormais).
RESOLUES = {
    "roi seul", "case faible (trou)",   # 07/12 : ملك منفرد, ثغرة (vocab_ar.py)
    "échec/mat (pluriels, articles, nom de la variante Trois échecs)", "défenses indiennes (ordre des mots)",
    "thématique", "tablebase / référence", "hypermoderne", "partie / ouverture (لعبة)",
    "« quoi de plus naturel »", "à l'aveugle / visualisation", "écrit à la main", "surnom Béton",
    "mise en veille de l'écran", "demi-coups", "verdict (الحكم / النتيجة)",
}
# Lignes dont la correction du classeur est écartée : la relectrice garde la forme actuelle (« %lld نصف نقلة »).
GARDER = {("Android", 325), ("Android", 326)}
# Lignes en attente sans enjeu de vocabulaire (formulation ou grammaire seulement) : appliquées d'office (07/12).
# Points où la locutrice a gardé le mot actuel (07/12) : leurs corrections ne sont PAS appliquées.
GARDE_MOT = {"tempo / temps", "nulle théorique", "opposition des rois", "gagner la qualité"}
SANS_ATTENTE = {("App", 1900), ("Courses", 848), ("Courses", 1104), ("Courses", 1331), ("Courses", 1525), ("Courses", 1898)}


def ajuster(sheet, row, corr):
    """Retouches imposées par les réponses de la relectrice, sur la correction du classeur."""
    corr = corr.replace("منع قفل الشاشة", "منع وضع السكون")
    corr = corr.replace(": معصوب العينين،", ": اللعب بدون مساعدة،").replace("معصوب العينين", "بدون مساعدة")
    for a, b in (("الكسر المركزي المعهود", "الكسر المعتاد في الوسط"), ("الكسر النموذجي", "الكسر المعتاد"),
                 ("الدفعة النموذجية", "الدفعة المعتادة")):
        corr = corr.replace(a, b)
    if sheet == "Courses" and "ما أكثر ذلك طبيعية" in corr:
        corr = corr.replace("ما أكثر ذلك طبيعية!", "أمر طبيعي تمامًا، أليس كذلك؟")
    for a, b in (("وهي أكثر المحاولات طبيعية للبحث", "وهذه أكثر المحاولات طبيعيةً للبحث"),
                 ("لاعب من كل تسعة بالأبيض", "لاعب واحد من كل تسعة بالأبيض"),
                 ("أكثر من لاعب من كل أربعة بالأسود", "أكثر من لاعب واحد من كل أربعة بالأسود")):
        corr = corr.replace(a, b)
    return corr


TOK = re.compile(r"[؀-ۿ]+|[A-Za-z0-9%$@#\-]+|\S")


def changed_tokens(a, b):
    A, B = TOK.findall(a), TOK.findall(b)
    out = set()
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, A, B, autojunk=False).get_opcodes():
        if op != "equal": out |= set(A[i1:i2]) | set(B[j1:j2])
    return out


def pending_reasons(cur, corr):
    ch = changed_tokens(cur, corr)
    return [k for k, v in RULES.items() if ch & v and k not in RESOLUES]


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
            if (sheet, d["_row"]) in GARDER: continue
            cur, corr = d["العربية"] or "", ajuster(sheet, d["_row"], str(d["correction"]).strip())
            # Les espaces de bord comptent (« المستوى: » collé à sa valeur) : le classeur les a perdus, on les rend.
            corr = cur[:len(cur) - len(cur.lstrip())] + corr + cur[len(cur.rstrip()):]
            if cur == corr: continue
            why = [] if (sheet, d["_row"]) in SANS_ATTENTE else pending_reasons(cur, corr)
            if why and set(why) <= GARDE_MOT: continue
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
        if not keys: miss += 1; continue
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
        if extra.get(name, {}).get("ar") != cur: miss += 1; continue
        old = f'"{name}": {{\n"ar": {json.dumps(cur, ensure_ascii=False)}'
        new = f'"{name}": {{\n"ar": {json.dumps(corr, ensure_ascii=False)}'
        if raw.count(old) != 1: miss += 1; continue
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
        if not hits: miss += 1; continue
        for e in hits: e["name_ar"] = corr
        ok += 1
    stats["ECO"] = (ok, miss, 0)
    if not DRY: eco_path.write_text(json.dumps(eco, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    with open(PENDING_CSV, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f); w.writerow(["feuille", "ligne", "clé", "English", "arabe actuel", "correction non appliquée", "point en attente"])
        w.writerows(pending)
    print("\n(appliquées, déjà faites ou introuvables, autres) :", stats)
    print("en attente :", len(pending), "→", PENDING_CSV.relative_to(R))
    if DRY: print("(--dry-run : rien d'écrit sauf le CSV)")


def vocab_pass():
    """Applique vocab_ar.normalise à tous les textes arabes des quatre magasins, puis compte ce qui a bougé."""
    n = {"catalogue": 0, "cours": 0, "ECO": 0, "Android": 0}
    cat_path = R / "ChessLab/Localizable.xcstrings"
    cat = json.loads(cat_path.read_text(encoding="utf-8"))
    for v in cat["strings"].values():
        e = v.get("localizations", {}).get("ar")
        if not isinstance(e, dict): continue
        units = [e["stringUnit"]] if e.get("stringUnit") else [x["stringUnit"] for x in e.get("variations", {}).get("plural", {}).values()]
        for u in units:
            new = normalise(u["value"])
            if new != u["value"]: u["value"] = new; n["catalogue"] += 1
    cat_path.write_text(json.dumps(cat, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    for p in sorted(glob.glob(str(R / "ChessLab/Resources/openings/*.json"))):
        o = json.loads(Path(p).read_text(encoding="utf-8")); hit = False

        def walk(x):
            nonlocal hit
            if isinstance(x, dict):
                if isinstance(x.get("ar"), str) and "en" in x:
                    new = normalise(x["ar"])
                    if new != x["ar"]: x["ar"] = new; hit = True; n["cours"] += 1
                else:
                    for y in x.values(): walk(y)
            elif isinstance(x, list):
                for y in x: walk(y)
        walk(o)
        if hit: Path(p).write_text(json.dumps(o, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    eco_path = R / "ChessLab/Resources/eco_openings.json"
    eco = json.loads(eco_path.read_text(encoding="utf-8"))
    for e in eco:
        new = normalise(e.get("name_ar", ""))
        if new != e.get("name_ar", ""): e["name_ar"] = new; n["ECO"] += 1
    eco_path.write_text(json.dumps(eco, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    ex_path = R / "tools/i18n/work/android-extra-ar.json"
    raw = ex_path.read_text(encoding="utf-8")

    def sub(m):
        old = json.loads(m.group(1)); new = normalise(old)
        if new != old: n["Android"] += 1
        return '"ar": ' + json.dumps(new, ensure_ascii=False)
    raw = re.sub(r'"ar": ("(?:[^"\\]|\\.)*")', sub, raw)
    json.loads(raw); ex_path.write_text(raw, encoding="utf-8")
    # fiches des boutiques (arabe) : mêmes décisions
    fich = [R / "AppStoreSubmission/METADATA.md"] + sorted((R / "android/app/src/main/play/listings/ar").glob("*.txt")) \
        + sorted((R / "android/app/src/main/play/release-notes/ar").glob("*.txt"))
    n["fiches"] = 0
    for f in fich:
        old = f.read_text(encoding="utf-8"); new = normalise_fiche(old)
        if new != old: f.write_text(new, encoding="utf-8"); n["fiches"] += 1
    print("vocabulaire normalisé :", n)


main()
if not DRY: vocab_pass()
