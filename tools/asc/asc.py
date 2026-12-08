#!/usr/bin/env python3
"""ChessLab → App Store Connect, jusqu'au seuil de la soumission.

    tools/asc/.venv/bin/python tools/asc/asc.py <commande> [--version 1.8.0] [--build 11]

Commandes :
    apps         vérifie la clé et affiche l'app
    version      crée (ou retrouve) la version App Store et l'affiche
    metadata     nom, sous-titre, mots-clés, promo, description, nouveautés,
                 URLs, en FR et EN — lus dans AppStoreSubmission/METADATA.md
    screenshots  remplace les captures des deux formats (iPhone 6,7", iPad 13")
    previews     remplace les aperçus vidéo des deux formats
    duo          captures et aperçus iPhone Duo (API « asset library »)
    build        attend que le build soit traité par Apple, l'affiche
    attach       rattache le build à la version
    review       notes pour la révision (et « pas de compte de démonstration »)
    status       ce qu'App Store Connect a pour cette version
    all          tout ce qui précède, dans l'ordre, puis s'arrête AVANT la soumission
    submit       SOUMET la version pour révision — à ne lancer que sur demande
                 explicite, après relecture de `status`

Authentification : clé d'API d'équipe (rôle App Manager) dans ~/.private_keys/
AuthKey_<KEY_ID>.p8, avec ASC_ISSUER_ID dans l'environnement (et ASC_KEY_ID
si plusieurs clés sont présentes). Rien de tout cela n'entre dans le dépôt.
"""
import argparse, glob, hashlib, json, os, re, sys, time
from pathlib import Path

import jwt, requests

ROOT = Path(__file__).resolve().parents[2]
SUBMISSION = ROOT / "AppStoreSubmission"
BUNDLE_ID = "com.chesslab.ChessLab"
API = "https://api.appstoreconnect.apple.com/v1"

# Formats App Store Connect ↔ dossiers du dépôt.
# - Les captures iPhone font 1284 × 2778 : c'est le format « 6,5 pouces » de
#   l'API (le « 6,7 pouces » exige 1290 × 2796 et REFUSE 1284 × 2778 —
#   IMAGE_INCORRECT_DIMENSIONS, constaté le 06/09/2026). Le dossier garde
#   son nom historique.
# - Le « iPad 13 pouces » de l'interface est, dans l'API, le jeu « iPad Pro
#   12,9 pouces 3e génération » ; il accepte 2064 × 2752.
SCREENSHOT_SETS = {
    "APP_IPHONE_65": SUBMISSION / "screenshots" / "iphone-6.7",
    "APP_IPAD_PRO_3GEN_129": SUBMISSION / "screenshots" / "ipad-13",
}
PREVIEW_SETS = {
    "IPHONE_65": ["iphone-classic-puzzle.mov", "iphone-variants.mov"],
    "IPAD_PRO_3GEN_129": ["ipad-classic-puzzle.mov", "ipad-variants.mov"],
}
# iPhone Duo (13/10/2026) : ce format n'existe PAS dans l'ancienne API des
# jeux de captures (`screenshotDisplayType` n'a aucune valeur Duo). Il passe
# par l'« asset library » de l'app : chaque fichier y est déposé une fois,
# puis « placé » sur la localisation de la version. Le groupe de placement
# (IPHONE_DUO_PROFILE) découle des dimensions du fichier : 2853 × 2007 /
# 2007 × 2853 pour l'écran intérieur, 2034 × 1398 / 1398 × 2034 pour
# l'extérieur ; aperçus en 1920 × 886 / 886 × 1920, 15 à 30 s.
DUO_GROUP = "IPHONE_DUO_PROFILE"
DUO_SCREENSHOTS = SUBMISSION / "screenshots" / "iphone-duo" / "en"
DUO_PREVIEWS = ["duo-inner-tour.mov", "duo-outer-tour.mov"]

# Les langues de la fiche : le français, et l'anglais du ROYAUME-UNI — c'est
# celui que la fiche a depuis l'origine ; un « en-US » neuf est refusé parce
# que le nom « ChessLab » y est déjà pris par une autre app.
LOCALES = {"fr-FR": "Français", "en-GB": "English", "es-ES": "Español", "de-DE": "Deutsch", "it": "Italiano",
           "pt-BR": "Português (Brasil)", "pt-PT": "Português (Portugal)",  # (pt-BR et pt-PT : textes propres, 04/12/2026)
           "ar-SA": "العربية"}  # arabe, 06/12/2026 : le code Apple est « ar-SA »
# Apple nomme l'italien « it » tout court : « it-IT » est refusé (« not a valid locale »)

# Variantes régionales : elles reprennent TEXTE pour TEXTE celui de leur langue-source (14/11/2026 : créées
# sans rien réécrire). « en-US » porte un nom à lui (NAME_OVERRIDES) : « ChessLab » seul y est pris.
# Les variantes de l'anglais reçoivent le jeu de l'anglais UK (dossiers `en`).
VARIANTS = {"en-AU": "en-GB", "en-CA": "en-GB", "en-US": "en-GB", "es-MX": "es-ES", "fr-CA": "fr-FR"}
# « ChessLab » seul est pris en en-US (et en de, it) : la fiche américaine porte un nom à elle.
NAME_OVERRIDES = {"en-US": "ChessLab: Chess Trainer"}
LOCALES.update({"en-US": "English (U.S.)", "en-AU": "English (Australia)", "en-CA": "English (Canada)", "es-MX": "Español (México)", "fr-CA": "Français (Canada)"})
VISUALS_INHERITED = set()   # vide depuis le 14/11 : en-AU, en-CA, en-US reçoivent aussi les visuels de l'anglais UK (Apple devrait les reprendre seul ; on ne parie pas dessus)


# Langue du dossier de captures d'une localisation : `fr`, `en`, `es`, `de` ou `it` (le code court de la
# locale). Une localisation n'a ses visuels à elle que si son dossier de captures existe
# (`screenshots/iphone-6.7/<langue>/`) ; sinon on ne lui en téléverse AUCUN et Apple affiche ceux de la
# langue principale. Les aperçus iPhone/iPad classiques (`videos/*.mov`) sont communs à toutes les langues.
def visuals_lang(locale):
    return locale[:2]


def locale_has_own_visuals(locale):
    if locale in VISUALS_INHERITED:
        return False
    return (SUBMISSION / "screenshots" / "iphone-6.7" / visuals_lang(locale)).is_dir()


# ---------------------------------------------------------------- client

class Client:
    def __init__(self):
        # ~/.private_keys/asc.env : ASC_KEY_ID et ASC_ISSUER_ID, hors dépôt.
        env_file = Path.home() / ".private_keys" / "asc.env"
        if env_file.exists():
            for line in env_file.read_text().splitlines():
                if "=" in line and not line.startswith("#"):
                    k, v = line.split("=", 1)
                    os.environ.setdefault(k.strip(), v.strip())
        keys = sorted(Path.home().glob(".private_keys/AuthKey_*.p8"))
        key_id = os.environ.get("ASC_KEY_ID")
        if not key_id:
            if len(keys) != 1:
                sys.exit(f"ASC_KEY_ID requis : {len(keys)} clé(s) dans ~/.private_keys")
            key_id = keys[0].stem.split("_", 1)[1]
        self.issuer = os.environ.get("ASC_ISSUER_ID") or sys.exit("ASC_ISSUER_ID manquant dans l'environnement")
        self.key_id = key_id
        self.private_key = (Path.home() / ".private_keys" / f"AuthKey_{key_id}.p8").read_text()
        self._token = None
        self._token_time = 0

    def token(self):
        if time.time() - self._token_time > 600:
            now = int(time.time())
            self._token = jwt.encode(
                {"iss": self.issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                self.private_key, algorithm="ES256", headers={"kid": self.key_id},
            )
            self._token_time = now
        return self._token

    def call(self, method, path, **kw):
        url = path if path.startswith("http") else API + path
        headers = {"Authorization": f"Bearer {self.token()}"}
        # Les 5xx d'Apple sont fréquents et passagers (constaté le 27/10) : on réessaie avant d'abandonner.
        for attempt in range(6):
            try:
                r = requests.request(method, url, headers=headers, timeout=120, **kw)
            except requests.exceptions.RequestException:
                if attempt == 5:
                    raise
                time.sleep(5 * (attempt + 1))
                continue
            if r.status_code < 500 or attempt == 5:
                break
            time.sleep(5 * (attempt + 1))
        if r.status_code >= 400:
            try:
                errors = r.json().get("errors", [])
                detail = "; ".join(f"{e.get('title')}: {e.get('detail')}" for e in errors)
            except ValueError:
                detail = r.text[:400]
            sys.exit(f"{method} {path} → {r.status_code} {detail}")
        return r.json() if r.content else {}

    def get(self, path, **params):
        return self.call("GET", path, params=params)

    def get_all(self, path, **params):
        out = []
        page = self.call("GET", path, params=params)
        out += page.get("data", [])
        while page.get("links", {}).get("next"):
            page = self.call("GET", page["links"]["next"])
            out += page.get("data", [])
        return out

    def post(self, path, data):
        return self.call("POST", path, json={"data": data})

    def try_post(self, path, data):
        """Comme `post`, mais rend None (et explique) sur un refus 409."""
        r = requests.request("POST", API + path, headers={"Authorization": f"Bearer {self.token()}"},
                             json={"data": data}, timeout=120)
        if r.status_code == 409:
            detail = "; ".join(e.get("detail", "") for e in r.json().get("errors", []))
            print(f"  ⚠️ refusé : {detail}")
            return None
        if r.status_code >= 400:
            sys.exit(f"POST {path} → {r.status_code} {r.text[:400]}")
        return r.json()

    def patch(self, path, data):
        return self.call("PATCH", path, json={"data": data})

    def delete(self, path):
        return self.call("DELETE", path)


def rel(type_, id_):
    return {"data": {"type": type_, "id": id_}}


# ---------------------------------------------------------------- METADATA.md

def read_metadata():
    """Les champs à coller, lus dans METADATA.md : chaque champ est un bloc
    ``` sous son étiquette en gras, dans la section de sa langue."""
    text = (SUBMISSION / "METADATA.md").read_text(encoding="utf-8")

    def section(title_re):
        m = re.search(r"^## " + title_re + r".*?$(.*?)(?=^## |\Z)", text, re.M | re.S)
        if not m:
            sys.exit(f"section introuvable dans METADATA.md : {title_re}")
        return m.group(1)

    def field(block, label):
        m = re.search(r"\*\*" + re.escape(label) + r"\*\*.*?```\n(.*?)```", block, re.S)
        if not m:
            sys.exit(f"champ introuvable dans METADATA.md : {label}")
        return m.group(1).strip("\n")

    def subsection(block, title):
        m = re.search(r"^### " + re.escape(title) + r".*?```\n(.*?)```", block, re.M | re.S)
        if not m:
            sys.exit(f"sous-section introuvable dans METADATA.md : {title}")
        return m.group(1).strip("\n")

    fr = section(r"Français \(langue principale\)")
    en = section(r"English")
    es = section(r"Español")
    de = section(r"Deutsch")
    it = section(r"Italiano")
    ptbr = section(r"Português \(Brasil\)")
    ptpt = section(r"Português \(Portugal\)")
    ar = section(r"العربية — ar-SA")
    news = section(r"Nouveautés de cette version")
    common = section(r"Champs communs")
    notes = section(r"App Review Notes")

    def url(label):
        m = re.search(r"\*\*" + re.escape(label) + r"\*\*[^`]*`([^`]+)`", common)
        return m.group(1) if m else None

    meta = {
        "fr-FR": {
            "name": field(fr, "Nom de l'app"), "subtitle": field(fr, "Sous-titre"),
            "keywords": field(fr, "Mots-clés"), "promotionalText": field(fr, "Texte promotionnel"),
            "description": field(fr, "Description"), "whatsNew": subsection(news, "Français"),
        },
        "en-GB": {
            "name": field(en, "Name"), "subtitle": field(en, "Subtitle"),
            "keywords": field(en, "Keywords"), "promotionalText": field(en, "Promotional text"),
            "description": field(en, "Description"), "whatsNew": subsection(news, "English"),
        },
        "es-ES": {
            "name": field(es, "Nombre"), "subtitle": field(es, "Subtítulo"),
            "keywords": field(es, "Palabras clave"), "promotionalText": field(es, "Texto promocional"),
            "description": field(es, "Descripción"), "whatsNew": subsection(news, "Español"),
        },
        "de-DE": {
            "name": field(de, "Name"), "subtitle": field(de, "Untertitel"),
            "keywords": field(de, "Schlüsselwörter"), "promotionalText": field(de, "Werbetext"),
            "description": field(de, "Beschreibung"), "whatsNew": subsection(news, "Deutsch"),
        },
        "it": {
            "name": field(it, "Nome"), "subtitle": field(it, "Sottotitolo"),
            "keywords": field(it, "Parole chiave"), "promotionalText": field(it, "Testo promozionale"),
            "description": field(it, "Descrizione"), "whatsNew": subsection(news, "Italiano"),
        },
        "pt-BR": {
            "name": field(ptbr, "Nome"), "subtitle": field(ptbr, "Subtítulo"),
            "keywords": field(ptbr, "Palavras-chave"), "promotionalText": field(ptbr, "Texto promocional"),
            "description": field(ptbr, "Descrição"), "whatsNew": subsection(news, "Português (Brasil)"),
        },
        "pt-PT": {
            "name": field(ptpt, "Nome"), "subtitle": field(ptpt, "Subtítulo"),
            "keywords": field(ptpt, "Palavras-chave"), "promotionalText": field(ptpt, "Texto promocional"),
            "description": field(ptpt, "Descrição"), "whatsNew": subsection(news, "Português (Portugal)"),
        },
        "ar-SA": {
            "name": field(ar, "Nom"), "subtitle": field(ar, "العنوان الفرعي"),
            "keywords": field(ar, "الكلمات المفتاحية"), "promotionalText": field(ar, "النص الترويجي"),
            "description": field(ar, "الوصف"), "whatsNew": subsection(news, "العربية"),
        },
        "supportUrl": url("URL du support"),
        "marketingUrl": url("URL marketing"),
        "privacyPolicyUrl": url("URL de la politique de confidentialité"),
        "reviewNotes": re.search(r"```\n(.*?)```", notes, re.S).group(1).strip("\n"),
    }
    for variant, source in VARIANTS.items():
        meta[variant] = dict(meta[source])
        if variant in NAME_OVERRIDES:
            meta[variant]["name"] = NAME_OVERRIDES[variant]
    limits = {"name": 30, "subtitle": 30, "keywords": 100, "promotionalText": 170, "description": 4000, "whatsNew": 4000}
    for locale in LOCALES:
        for key, limit in limits.items():
            n = len(meta[locale][key])
            if n > limit:
                sys.exit(f"{locale} {key} : {n} caractères, limite {limit}")
    return meta


# ---------------------------------------------------------------- app, version

def find_app(c):
    apps = c.get("/apps", **{"filter[bundleId]": BUNDLE_ID})["data"]
    if not apps:
        sys.exit(f"aucune app {BUNDLE_ID} visible avec cette clé")
    return apps[0]


def same_version(a, b):
    """« 1.8 » et « 1.8.0 » désignent la même version pour App Store Connect."""
    norm = lambda s: tuple(int(x) for x in s.split(".")) + (0, 0, 0)
    return norm(a)[:3] == norm(b)[:3]


def find_version(c, app_id, version_string, create=False):
    versions = c.get_all(f"/apps/{app_id}/appStoreVersions", **{"filter[platform]": "IOS"})
    for v in versions:
        if same_version(v["attributes"]["versionString"], version_string):
            return v
    if not create:
        sys.exit(f"version {version_string} absente d'App Store Connect (commande `version` pour la créer)")
    return c.post("/appStoreVersions", {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version_string},
        "relationships": {"app": rel("apps", app_id)},
    })["data"]


ONLY_LANGS = None   # --langs es,de,it : ne toucher QUE ces langues (codes courts) pour captures, aperçus et Duo


def version_localizations(c, version_id):
    locs = {l["attributes"]["locale"]: l for l in c.get_all(f"/appStoreVersions/{version_id}/appStoreVersionLocalizations")}
    return locs


def visual_localizations(c, version_id):
    """Les localisations dont les visuels sont à (re)poser : toutes, ou celles de --langs."""
    locs = version_localizations(c, version_id)
    if ONLY_LANGS:
        locs = {k: v for k, v in locs.items() if k in ONLY_LANGS or k[:2] in ONLY_LANGS}
    return locs


# ---------------------------------------------------------------- commandes

def cmd_apps(c, args):
    app = find_app(c)
    print(f"{app['attributes']['name']}  ({app['attributes']['bundleId']})  id {app['id']}")
    for v in c.get_all(f"/apps/{app['id']}/appStoreVersions", **{"filter[platform]": "IOS"})[:5]:
        a = v["attributes"]
        print(f"  {a['versionString']:8} {a['appStoreState']}")


def cmd_version(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version, create=True)
    print(f"version {v['attributes']['versionString']} : {v['attributes']['appStoreState']}  id {v['id']}")


def cmd_metadata(c, args):
    meta = read_metadata()
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    existing = version_localizations(c, v["id"])
    for locale in LOCALES:
        m = meta[locale]
        attrs = {
            "description": m["description"], "keywords": m["keywords"],
            "promotionalText": m["promotionalText"], "whatsNew": m["whatsNew"],
            "supportUrl": meta["supportUrl"], "marketingUrl": meta["marketingUrl"],
        }
        if locale in existing:
            c.patch(f"/appStoreVersionLocalizations/{existing[locale]['id']}",
                    {"type": "appStoreVersionLocalizations", "id": existing[locale]["id"], "attributes": attrs})
        else:
            created = c.try_post("/appStoreVersionLocalizations", {
                "type": "appStoreVersionLocalizations",
                "attributes": {"locale": locale, **attrs},
                "relationships": {"appStoreVersion": rel("appStoreVersions", v["id"])},
            })
            if not created:
                print(f"  {locale}: langue absente de la fiche et refusée — voir ci-dessus")
                continue
        print(f"  {locale}: description, mots-clés, promo, nouveautés, URLs")

    # Nom, sous-titre, URL de confidentialité : au niveau de l'app (appInfo
    # modifiable, celui de la version en préparation).
    infos = c.get_all(f"/apps/{app['id']}/appInfos")
    editable = [i for i in infos if i["attributes"].get("appStoreState") not in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")]
    info = (editable or infos)[0]
    locs = {l["attributes"]["locale"]: l for l in c.get_all(f"/appInfos/{info['id']}/appInfoLocalizations")}
    for locale in LOCALES:
        attrs = {"name": meta[locale]["name"], "subtitle": meta[locale]["subtitle"], "privacyPolicyUrl": meta["privacyPolicyUrl"]}
        if locale in locs:
            c.patch(f"/appInfoLocalizations/{locs[locale]['id']}",
                    {"type": "appInfoLocalizations", "id": locs[locale]["id"], "attributes": attrs})
        elif not c.try_post("/appInfoLocalizations", {
                "type": "appInfoLocalizations", "attributes": {"locale": locale, **attrs},
                "relationships": {"appInfo": rel("appInfos", info["id"])},
            }):
            continue
        print(f"  {locale}: nom, sous-titre, URL de confidentialité")


def upload_asset(c, create_path, set_rel_name, set_type, set_id, path, type_):
    """Réserve, téléverse par morceaux, puis confirme avec la somme MD5 —
    le protocole commun aux captures et aux aperçus."""
    data = path.read_bytes()
    reservation = c.post(create_path, {
        "type": type_,
        "attributes": {"fileName": path.name, "fileSize": len(data)},
        "relationships": {set_rel_name: rel(set_type, set_id)},
    })["data"]
    for op in reservation["attributes"]["uploadOperations"]:
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        chunk = data[op["offset"]: op["offset"] + op["length"]]
        r = requests.request(op["method"], op["url"], headers=headers, data=chunk, timeout=600)
        if r.status_code >= 400:
            sys.exit(f"téléversement de {path.name} : {r.status_code} {r.text[:200]}")
    c.patch(f"{create_path}/{reservation['id']}", {
        "type": type_, "id": reservation["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
    })
    return reservation["id"]


def wait_asset_state(c, path, ids, label):
    """Apple traite les fichiers après le téléversement : on attend COMPLETE,
    et on s'arrête net sur FAILED."""
    pending = set(ids)
    deadline = time.time() + 900
    while pending and time.time() < deadline:
        for id_ in list(pending):
            state = c.get(f"{path}/{id_}")["data"]["attributes"]["assetDeliveryState"]
            if state["state"] == "COMPLETE":
                pending.discard(id_)
            elif state["state"] == "FAILED":
                sys.exit(f"{label} {id_} refusé par Apple : {state.get('errors')}")
        if pending:
            time.sleep(5)
    if pending:
        # Apple traite parfois très lentement : ne pas faire échouer le reste de l'envoi pour autant.
        print(f"  ⚠️ {label} : {len(pending)} fichier(s) toujours en traitement après 15 min — à revérifier avec `status`")


def cmd_screenshots(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    locs = visual_localizations(c, v["id"])
    if not locs:
        sys.exit("aucune localisation sur la version : lancer `metadata` d'abord")
    for locale in locs:
        if not locale_has_own_visuals(locale):
            print(f"  {locale}: pas de captures à lui (repli sur la langue principale)")
            continue
        sets = {s["attributes"]["screenshotDisplayType"]: s
                for s in c.get_all(f"/appStoreVersionLocalizations/{locs[locale]['id']}/appScreenshotSets")}
        for display_type, folder in SCREENSHOT_SETS.items():
            # Un jeu par langue (dossier `fr` / `en`) ; à défaut, le jeu anglais
            # sert aux deux, comme avant la 2.0.
            lang = visuals_lang(locale)
            files = sorted((folder / lang).glob("*.png")) or sorted((folder / "en").glob("*.png"))
            if not files:
                sys.exit(f"aucune capture dans {folder}/{lang}")
            if len(files) > 10:
                # App Store Connect n'accepte que dix captures par format ;
                # les suivantes vont dans hors-fiche/, pas sur la fiche.
                print(f"  ⚠️ {folder.name} : {len(files)} captures, seules les dix premières partent — "
                      + ", ".join(f.name for f in files[10:]) + " ignorées")
                files = files[:10]
            if display_type in sets:
                set_id = sets[display_type]["id"]
                current = c.get_all(f"/appScreenshotSets/{set_id}/appScreenshots")
                # Déjà là, dans le même ordre, avec le MÊME contenu (somme MD5) et traité (ou en cours de
                # traitement) : on n'y touche pas. Le nom seul ne suffit pas : une capture refaite garde le sien,
                # et la version suivante hérite des anciennes images de la précédente.
                if [x["attributes"]["fileName"] for x in current] == [f.name for f in files] and [
                        x["attributes"].get("sourceFileChecksum") for x in current
                ] == [hashlib.md5(f.read_bytes()).hexdigest() for f in files] and all(
                        x["attributes"]["assetDeliveryState"]["state"] in ("COMPLETE", "UPLOAD_COMPLETE") for x in current):
                    print(f"  {locale} {display_type}: {len(files)} captures déjà en place")
                    continue
                for shot in current:
                    c.delete(f"/appScreenshots/{shot['id']}")
            else:
                set_id = c.post("/appScreenshotSets", {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": display_type},
                    "relationships": {"appStoreVersionLocalization": rel("appStoreVersionLocalizations", locs[locale]["id"])},
                })["data"]["id"]
            ids = [upload_asset(c, "/appScreenshots", "appScreenshotSet", "appScreenshotSets", set_id, f, "appScreenshots") for f in files]
            c.call("PATCH", f"/appScreenshotSets/{set_id}/relationships/appScreenshots",
                   json={"data": [{"type": "appScreenshots", "id": i} for i in ids]})
            wait_asset_state(c, "/appScreenshots", ids, "capture")
            print(f"  {locale} {display_type}: {len(files)} captures")


def cmd_previews(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    locs = visual_localizations(c, v["id"])
    if not locs:
        sys.exit("aucune localisation sur la version : lancer `metadata` d'abord")
    for locale in locs:
        if not locale_has_own_visuals(locale):
            print(f"  {locale}: pas d'aperçus à lui (repli sur la langue principale)")
            continue
        sets = {s["attributes"]["previewType"]: s
                for s in c.get_all(f"/appStoreVersionLocalizations/{locs[locale]['id']}/appPreviewSets")}
        for preview_type, names in PREVIEW_SETS.items():
            files = [SUBMISSION / "videos" / n for n in names if (SUBMISSION / "videos" / n).exists()]
            if not files:
                sys.exit(f"aucun aperçu pour {preview_type}")
            if preview_type in sets:
                set_id = sets[preview_type]["id"]
                for p in c.get_all(f"/appPreviewSets/{set_id}/appPreviews"):
                    c.delete(f"/appPreviews/{p['id']}")
            else:
                set_id = c.post("/appPreviewSets", {
                    "type": "appPreviewSets",
                    "attributes": {"previewType": preview_type},
                    "relationships": {"appStoreVersionLocalization": rel("appStoreVersionLocalizations", locs[locale]["id"])},
                })["data"]["id"]
            ids = [upload_asset(c, "/appPreviews", "appPreviewSet", "appPreviewSets", set_id, f, "appPreviews") for f in files]
            wait_asset_state(c, "/appPreviews", ids, "aperçu")
            print(f"  {locale} {preview_type}: {len(files)} aperçu(s)")


def library_upload(c, kind, library_id, path, reference, category="APP_SCREENSHOTS_AND_PREVIEWS"):
    """Dépose un fichier dans l'asset library : réservation, téléversement
    par morceaux, confirmation."""
    data = path.read_bytes()
    reservation = c.post(f"/{kind}", {
        "type": kind,
        "attributes": {"category": category, "fileName": path.name,
                       "fileSize": len(data), "referenceName": reference},
        "relationships": {"assetLibrary": rel("appAssetLibraries", library_id)},
    })["data"]
    for op in reservation["attributes"].get("uploadOperations") or []:
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        chunk = data[op["offset"]: op["offset"] + op["length"]]
        r = requests.request(op["method"], op["url"], headers=headers, data=chunk, timeout=600)
        if r.status_code >= 400:
            sys.exit(f"téléversement de {path.name} : {r.status_code} {r.text[:200]}")
    c.patch(f"/{kind}/{reservation['id']}", {
        "type": kind, "id": reservation["id"], "attributes": {"uploaded": True},
    })
    return reservation["id"]


def wait_library(c, kind, ids, label):
    """Attend la fin du traitement d'Apple ; s'arrête net sur FAILED."""
    pending = set(ids)
    deadline = time.time() + 900
    while pending and time.time() < deadline:
        for id_ in list(pending):
            a = c.get(f"/{kind}/{id_}")["data"]["attributes"]
            if a["state"] == "FAILED":
                sys.exit(f"{label} {id_} refusé par Apple : {a.get('stateDetails')}")
            if a["state"] not in ("AWAITING_UPLOAD", "UPLOAD_COMPLETE"):
                pending.discard(id_)
        if pending:
            time.sleep(5)
    if pending:
        sys.exit(f"{label} : {len(pending)} fichier(s) toujours en traitement après 15 min")


def cmd_duo(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    locs = visual_localizations(c, v["id"])
    if not locs:
        sys.exit("aucune localisation sur la version : lancer `metadata` d'abord")
    library_id = c.get(f"/apps/{app['id']}/assetLibrary")["data"]["id"]
    prefix = f"duo-{args.version}-"
    # Relancer remplace : les fichiers de CETTE version déposés auparavant
    # sont retirés de la bibliothèque, et leurs placements avec eux.
    resume = getattr(args, "resume", False)  # --resume : reprendre après un traitement trop lent, sans rien redéposer
    for kind in () if resume else ("appAssetLibraryImages", "appAssetLibraryVideos"):
        for item in c.get_all(f"/appAssetLibraries/{library_id}/{kind.replace('appAssetLibrary', '').lower()}"):
            if (item["attributes"].get("referenceName") or "").startswith(prefix):
                for placement in c.get_all(f"/{kind}/{item['id']}/placements"):
                    c.delete(f"/appAssetLibraryPlacements/{placement['id']}")
                c.delete(f"/{kind}/{item['id']}")
    # Une version neuve HÉRITE du jeu de captures Duo de la précédente (10 au plus par groupe) : sans les retirer,
    # le premier placement échoue en 409 « at most 10 APP_SCREENSHOT placements » (constaté le 20/11/2026, 2.4).
    if not resume:
        for locale, loc in locs.items():
            if not locale_has_own_visuals(locale):
                continue
            for s in c.get_all(f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets"):
                if s["attributes"]["screenshotDisplayType"] == "APP_IPHONE_DUO":
                    for shot in c.get_all(f"/appScreenshotSets/{s['id']}/appScreenshots"):
                        c.delete(f"/appScreenshots/{shot['id']}")
    images_only = getattr(args, "images_only", False)   # --images-only : les aperçus vidéo (hérités) restent tels quels
    videos = [] if images_only else [SUBMISSION / "videos" / n for n in DUO_PREVIEWS if (SUBMISSION / "videos" / n).exists()][:3]
    video_ids = [library_upload(c, "appAssetLibraryVideos", library_id, f, prefix + f.stem) for f in videos]
    # Un jeu de captures par langue (dossier `fr` / `en`, repli sur `en`) : chaque
    # jeu est déposé une fois, puis placé sur la ou les localisations de sa langue.
    image_ids = {}
    for lang in sorted({visuals_lang(loc) for loc in locs if locale_has_own_visuals(loc)}):
        folder = DUO_SCREENSHOTS.parent / lang
        shots = sorted((folder if folder.exists() else DUO_SCREENSHOTS).glob("*.png"))[:10]
        if resume:
            existing = {(i["attributes"].get("referenceName") or ""): i["id"]
                        for i in c.get_all(f"/appAssetLibraries/{library_id}/images")}
            image_ids[lang] = [existing[f"{prefix}{lang}-{f.stem}"] for f in shots]
        else:
            image_ids[lang] = [library_upload(c, "appAssetLibraryImages", library_id, f, f"{prefix}{lang}-{f.stem}") for f in shots]
    wait_library(c, "appAssetLibraryImages", [i for ids in image_ids.values() for i in ids], "capture Duo")
    wait_library(c, "appAssetLibraryVideos", video_ids, "aperçu Duo")
    for locale, loc in locs.items():
        if not locale_has_own_visuals(locale):
            continue
        lang = visuals_lang(locale)
        for placement_type, rel_name, kind, ids in (
            ("APP_SCREENSHOT", "image", "appAssetLibraryImages", image_ids[lang]),
            ("APP_PREVIEW", "video", "appAssetLibraryVideos", video_ids),
        ):
            placed = []
            for id_ in ids:
                placed.append(c.post("/appAssetLibraryPlacements", {
                    "type": "appAssetLibraryPlacements",
                    # Le groupe se NOMME : sans lui, Apple répond 409 (« combinaison
                    # placementType / placementGroup non prise en charge »), il ne
                    # le déduit pas des dimensions du fichier (constaté le 13/10).
                    "attributes": {"placementType": placement_type, "placementGroup": DUO_GROUP},
                    "relationships": {rel_name: rel(kind, id_),
                                      "appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc["id"])},
                })["data"])
            if len(placed) > 1:
                # L'ordre des fichiers du dépôt est celui de la fiche.
                c.post("/appAssetLibraryPlacementOrderingRequests", {
                    "type": "appAssetLibraryPlacementOrderingRequests",
                    "attributes": {"placementGroup": DUO_GROUP},
                    "relationships": {
                        "orderedPlacements": {"data": [{"type": "appAssetLibraryPlacements", "id": p["id"]} for p in placed]},
                        "appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc["id"]),
                    },
                })
            group = placed[0]["attributes"].get("placementGroup") if placed else "—"
            print(f"  {locale} {placement_type}: {len(placed)} placé(s), groupe {group}")


def cmd_duo_previews(c, args):
    """Remplace l'aperçu vidéo iPhone Duo de la version, SANS toucher aux captures : un fichier par langue
    (`videos/duo-outer-tour-<fr|en>.mov`), déposé dans l'asset library puis placé sur les localisations de sa
    langue. L'aperçu hérité de la version précédente est retiré d'abord (trois au plus par langue)."""
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    locs = visual_localizations(c, v["id"])
    if not locs:
        sys.exit("aucune localisation sur la version : lancer `metadata` d'abord")
    library_id = c.get(f"/apps/{app['id']}/assetLibrary")["data"]["id"]
    prefix = f"duo-prev-{args.version}-"
    for item in c.get_all(f"/appAssetLibraries/{library_id}/videos"):
        if (item["attributes"].get("referenceName") or "").startswith(prefix):
            for placement in c.get_all(f"/appAssetLibraryVideos/{item['id']}/placements"):
                c.delete(f"/appAssetLibraryPlacements/{placement['id']}")
            c.delete(f"/appAssetLibraryVideos/{item['id']}")
    uploaded = {}
    for lang in sorted({visuals_lang(loc) for loc in locs if locale_has_own_visuals(loc)}):
        path = SUBMISSION / "videos" / f"duo-outer-tour-{lang}.mov"
        if not path.exists():
            sys.exit(f"aperçu Duo introuvable : {path}")
        uploaded[lang] = library_upload(c, "appAssetLibraryVideos", library_id, path, prefix + lang)
    wait_library(c, "appAssetLibraryVideos", list(uploaded.values()), "aperçu Duo")
    for locale, loc in locs.items():
        if not locale_has_own_visuals(locale):
            continue
        lang = visuals_lang(locale)
        for s in c.get_all(f"/appStoreVersionLocalizations/{loc['id']}/appPreviewSets"):
            if s["attributes"]["previewType"] == "IPHONE_DUO":
                for p in c.get_all(f"/appPreviewSets/{s['id']}/appPreviews"):
                    c.delete(f"/appPreviews/{p['id']}")
        placed = c.post("/appAssetLibraryPlacements", {
            "type": "appAssetLibraryPlacements",
            "attributes": {"placementType": "APP_PREVIEW", "placementGroup": DUO_GROUP},
            "relationships": {"video": rel("appAssetLibraryVideos", uploaded[lang]),
                              "appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc["id"])},
        })["data"]
        print(f"  {locale} APP_PREVIEW: placé, groupe {placed['attributes'].get('placementGroup')}")


def find_build(c, app_id, version, build):
    builds = c.get_all("/builds", **{
        "filter[app]": app_id, "filter[version]": build,
        "filter[preReleaseVersion.version]": version, "sort": "-uploadedDate",
    })
    return builds[0] if builds else None


def cmd_build(c, args):
    app = find_app(c)
    deadline = time.time() + (3600 if args.wait else 0)
    while True:
        b = find_build(c, app["id"], args.version, args.build)
        state = b["attributes"]["processingState"] if b else "ABSENT"
        if state == "VALID":
            print(f"build {args.version} ({args.build}) traité, id {b['id']}")
            return b
        if state in ("FAILED", "INVALID"):
            sys.exit(f"build {args.build} : {state}")
        if time.time() >= deadline:
            sys.exit(f"build {args.version} ({args.build}) : {state} — relancer avec --wait après le téléversement")
        print(f"  build {args.build} : {state}, nouvelle vérification dans 60 s")
        time.sleep(60)


def cmd_attach(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    b = cmd_build(c, args)
    if b["attributes"].get("usesNonExemptEncryption") is None:
        # Le projet règle ITSAppUsesNonExemptEncryption = NO ; si la clé
        # n'était pas dans le binaire, on répond ici, comme documenté.
        c.patch(f"/builds/{b['id']}", {"type": "builds", "id": b["id"], "attributes": {"usesNonExemptEncryption": False}})
    c.call("PATCH", f"/appStoreVersions/{v['id']}/relationships/build", json={"data": {"type": "builds", "id": b["id"]}})
    print(f"build {args.build} rattaché à la version {args.version}")


def cmd_review(c, args):
    meta = read_metadata()
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    detail = c.get(f"/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
    attrs = {"notes": meta["reviewNotes"], "demoAccountRequired": False}
    if detail:
        c.patch(f"/appStoreReviewDetails/{detail['id']}", {"type": "appStoreReviewDetails", "id": detail["id"], "attributes": attrs})
        a = detail["attributes"]
        if not a.get("contactEmail"):
            print("  ⚠️ contact de révision vide (nom, téléphone, e-mail) : à remplir dans App Store Connect")
    else:
        c.post("/appStoreReviewDetails", {
            "type": "appStoreReviewDetails", "attributes": attrs,
            "relationships": {"appStoreVersion": rel("appStoreVersions", v["id"])},
        })
        print("  ⚠️ fiche de révision créée sans contact : nom, téléphone, e-mail à remplir dans App Store Connect")
    print("  notes pour la révision posées")


def cmd_status(c, args):
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    a = v["attributes"]
    print(f"{a['versionString']} — {a['appStoreState']} — sortie {a.get('releaseType')}")
    build = c.get(f"/appStoreVersions/{v['id']}/build").get("data")
    print("  build :", f"{build['attributes']['version']} ({build['attributes']['processingState']})" if build else "aucun")
    for locale, loc in version_localizations(c, v["id"]).items():
        shots = sum(len(c.get_all(f"/appScreenshotSets/{s['id']}/appScreenshots"))
                    for s in c.get_all(f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets"))
        previews = sum(len(c.get_all(f"/appPreviewSets/{s['id']}/appPreviews"))
                       for s in c.get_all(f"/appStoreVersionLocalizations/{loc['id']}/appPreviewSets"))
        la = loc["attributes"]
        print(f"  {locale}: {shots} captures, {previews} aperçus, nouveautés {len(la.get('whatsNew') or '')} car., description {len(la.get('description') or '')} car.")
    detail = c.get(f"/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
    print("  révision :", "notes posées" if detail and detail["attributes"].get("notes") else "sans notes",
          "· contact", detail["attributes"].get("contactEmail") if detail else "absent")


def cmd_submit(c, args):
    """Soumission pour révision, par l'API des « review submissions » : une
    soumission ouverte (ou créée) pour l'app, la version comme élément, puis
    `submitted`. Refuse si la version n'a pas de build rattaché."""
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    state = v["attributes"]["appStoreState"]
    if state not in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"):
        sys.exit(f"version {args.version} en état {state} : rien à soumettre")
    if not c.get(f"/appStoreVersions/{v['id']}/build").get("data"):
        sys.exit(f"version {args.version} sans build rattaché (commande `attach`)")
    open_subs = c.get_all("/reviewSubmissions", **{
        "filter[app]": app["id"], "filter[platform]": "IOS", "filter[state]": "READY_FOR_REVIEW",
    })
    sub = open_subs[0] if open_subs else c.post("/reviewSubmissions", {
        "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
        "relationships": {"app": rel("apps", app["id"])},
    })["data"]
    items = c.get_all(f"/reviewSubmissions/{sub['id']}/items")
    if not items:
        c.post("/reviewSubmissionItems", {
            "type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": rel("reviewSubmissions", sub["id"]),
                              "appStoreVersion": rel("appStoreVersions", v["id"])},
        })
    c.patch(f"/reviewSubmissions/{sub['id']}", {
        "type": "reviewSubmissions", "id": sub["id"], "attributes": {"submitted": True},
    })
    print(f"version {args.version} soumise pour révision (soumission {sub['id']})")
    cmd_status(c, args)


HEADER_SLOTS = (
    # (type de placement, fichier de AppStoreSubmission/entete/, libellé) — un seul visuel par emplacement (DEFAULT_PROFILE, max 1).
    ("PRODUCT_PAGE_HEADER_ASSET", "entete-{lang}-3840x1646.png", "en-tête de la page produit"),
    ("APP_STORE_SEARCH_RESULTS_ASSET", "recherche-{lang}-5244x2950.png", "résultats de recherche"),
)


def cmd_headers(c, args):
    """L'en-tête de la page produit et le visuel des RÉSULTATS DE RECHERCHE, par langue : l'API les accepte
    par l'asset library (`PRODUCT_PAGE_HEADER_ASSET`, `APP_STORE_SEARCH_RESULTS_ASSET`, groupe DEFAULT_PROFILE,
    un seul chacun), en catégorie CREATIVE_ASSETS. Fichiers : AppStoreSubmission/entete/. Avec --langs."""
    app = find_app(c)
    v = find_version(c, app["id"], args.version)
    locs = visual_localizations(c, v["id"])
    library_id = c.get(f"/apps/{app['id']}/assetLibrary")["data"]["id"]
    uploaded = {}   # (langue, créneau) -> id dans la bibliothèque : un fichier par langue, placé sur chaque localisation
    for locale, loc in locs.items():
        if not locale_has_own_visuals(locale):
            continue
        lang = visuals_lang(locale)
        for placement_type, pattern, label in HEADER_SLOTS:
            path = SUBMISSION / "entete" / pattern.format(lang=lang)
            if not path.exists():
                print(f"  {locale} {label}: {path.name} introuvable")
                continue
            key = (lang, placement_type)
            if key not in uploaded:
                reference = f"hdr-{args.version}-{path.stem}"
                # Relancer REMPLACE (08/12/2026) : le nom de référence est unique dans la bibliothèque (409 sinon), et l'emplacement
                # DEFAULT_PROFILE n'accepte qu'un visuel. L'ancien fichier part avec ses placements.
                for old_image in c.get_all(f"/appAssetLibraries/{library_id}/images"):
                    if old_image["attributes"].get("referenceName") == reference:
                        for placement in c.get_all(f"/appAssetLibraryImages/{old_image['id']}/placements"):
                            c.delete(f"/appAssetLibraryPlacements/{placement['id']}")
                        c.delete(f"/appAssetLibraryImages/{old_image['id']}")
                uploaded[key] = library_upload(c, "appAssetLibraryImages", library_id, path,
                                               reference, category="CREATIVE_ASSETS")
                wait_library(c, "appAssetLibraryImages", [uploaded[key]], label)
            placed = c.try_post("/appAssetLibraryPlacements", {
                "type": "appAssetLibraryPlacements",
                "attributes": {"placementType": placement_type, "placementGroup": "DEFAULT_PROFILE"},
                "relationships": {"image": rel("appAssetLibraryImages", uploaded[key]),
                                  "appStoreVersionLocalization": rel("appStoreVersionLocalizations", loc["id"])},
            })
            print(f"  {locale} {label}: {'placé' if placed else 'refusé (voir ci-dessus)'}")


def cmd_all(c, args):
    args.wait = True
    print("version"); cmd_version(c, args)
    print("métadonnées"); cmd_metadata(c, args)
    print("captures"); cmd_screenshots(c, args)
    print("aperçus"); cmd_previews(c, args)
    print("iPhone Duo"); cmd_duo(c, args)
    print("build"); cmd_attach(c, args)
    print("révision"); cmd_review(c, args)
    print("\nTout est en place. Il reste à ouvrir App Store Connect, relire, et cliquer « Soumettre pour révision ».")
    cmd_status(c, args)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("command", choices=["apps", "version", "metadata", "screenshots", "previews", "duo", "duo_previews", "headers", "build", "attach", "review", "status", "all", "submit"])
    p.add_argument("--version", default=None, help="version marketing (défaut : MARKETING_VERSION du projet)")
    p.add_argument("--build", default=None, help="numéro de build (défaut : CURRENT_PROJECT_VERSION du projet)")
    p.add_argument("--resume", action="store_true", help="duo : reprendre les fichiers déjà déposés (traitement Apple trop lent)")
    p.add_argument("--langs", default=None, help="captures/aperçus/Duo : ne traiter que ces langues (codes courts, ex. es,de,it)")
    p.add_argument("--images-only", action="store_true", dest="images_only", help="duo : ne traiter que les captures, pas les aperçus vidéo")
    p.add_argument("--wait", action="store_true", help="build : attendre le traitement par Apple (1 h max)")
    args = p.parse_args()
    global ONLY_LANGS
    ONLY_LANGS = set(args.langs.split(",")) if args.langs else None
    # Version et build de la CIBLE APPLICATIVE : les cibles de test portent
    # leurs propres numéros (1.2.0 / 3), sans rapport avec la soumission.
    pbx = (ROOT / "ChessLab.xcodeproj" / "project.pbxproj").read_text()
    app_settings = [b for b in re.findall(r"buildSettings = \{(.*?)\};", pbx, re.S)
                    if f"PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};" in b]
    versions = {re.search(r"MARKETING_VERSION = ([\d.]+);", b).group(1) for b in app_settings}
    builds = {re.search(r"CURRENT_PROJECT_VERSION = ([\d.]+);", b).group(1) for b in app_settings}
    if len(versions) != 1 or len(builds) != 1:
        sys.exit(f"version/build incohérents entre Debug et Release : {versions} / {builds}")
    args.version = args.version or versions.pop()
    args.build = args.build or builds.pop()
    c = Client()
    globals()["cmd_" + args.command](c, args)


if __name__ == "__main__":
    main()
