import json, re, subprocess, sys, urllib.parse, os
OUT = sys.argv[1]
UA = "ChessLabPortraitFetch/1.0"
import time
def get(url, params):
    q = url + "?" + urllib.parse.urlencode(params)
    for attempt in range(6):
        time.sleep(1.0 + attempt * 3)
        out = subprocess.run(["curl", "-s", "-A", UA, q], capture_output=True, text=True).stdout
        try:
            return json.loads(out)
        except json.JSONDecodeError:
            continue
    raise SystemExit("réponse illisible : " + q)
def key(name):
    import unicodedata
    s = name.split(",")[0].strip()
    return unicodedata.normalize("NFD", s).encode("ascii", "ignore").decode().lower().replace(" ", "-")
def clean(v): return re.sub("<[^>]+>", "", v or "").strip()
names = [n for n in open(os.path.join(OUT, "players.txt")).read().split("\n") if n.strip()]
sources = {}
for name in names:
    surname, given = [p.strip() for p in name.split(",", 1)]
    given = re.sub(r"\(.*?\)", "", given).strip()
    search = get("https://en.wikipedia.org/w/api.php", {"action": "query", "list": "search", "srsearch": f"{given} {surname} chess", "srlimit": 1, "format": "json"})
    hits = search.get("query", {}).get("search", [])
    if not hits: print("INTROUVABLE", name); continue
    title = hits[0]["title"]
    pi = get("https://en.wikipedia.org/w/api.php", {"action": "query", "prop": "pageimages", "piprop": "name|thumbnail", "pithumbsize": 700, "titles": title, "format": "json", "formatversion": 2})
    page = pi["query"]["pages"][0]
    image, thumb = page.get("pageimage"), page.get("thumbnail", {}).get("source")
    if not image or not thumb: print("SANS IMAGE", name, "|", title); continue
    meta = get("https://commons.wikimedia.org/w/api.php", {"action": "query", "prop": "imageinfo", "iiprop": "extmetadata", "titles": "File:" + image, "format": "json", "formatversion": 2})
    m = (meta["query"]["pages"][0].get("imageinfo") or [{}])[0].get("extmetadata", {})
    k = key(name)
    time.sleep(1.0)
    subprocess.run(["curl", "-s", "-A", UA, "-o", os.path.join(OUT, "src", k + ".jpg"), thumb])
    sources[k] = {"player": name, "wikipedia": title, "file": image, "license": clean(m.get("LicenseShortName", {}).get("value")),
                  "artist": clean(m.get("Artist", {}).get("value"))[:120], "date": clean(m.get("DateTimeOriginal", {}).get("value"))[:40]}
    print(k.ljust(16), "|", title[:28].ljust(28), "|", image[:40].ljust(40), "|", sources[k]["license"][:22], "|", sources[k]["date"][:12])
json.dump(sources, open(os.path.join(OUT, "sources.json"), "w"), ensure_ascii=False, indent=1)
