import json, re, subprocess, sys, time, urllib.parse, os
OUT = sys.argv[1]
UA = "ChessLabPortraitFetch/1.0"
OVERRIDES = {
    "capablanca": ("Capablanca, José Raúl", "José Raúl Capablanca 1920.jpg"),
    "marshall": ("Marshall, Frank James", "Frank Marshall (chess player).jpg"),
    "spielmann": ("Spielmann, Rudolf", "Rudolf Spielmann.jpg"),
    "larsen": ("Larsen, Bent Ravn", "Bent Larsen in 1970.jpg"),
    "kasparov": ("Kasparov, Garry", "Persconferentie Grandmasters Association Garri Kasparov, Bestanddeelnr 934-1636.jpg"),
    # La recherche « Magnus Carlsen chess » tombe sur l'article de l'affaire Niemann (et sa photo).
    "carlsen": ("Carlsen, Magnus", "Magnus Carlsen Tata 2023 - 71 (cropped v4).jpg"),
}
# --only nom1,nom2 : ne refaire que ceux-là (un lot de portraits n'a pas toutes les photos).
if "--only" in sys.argv:
    wanted = set(sys.argv[sys.argv.index("--only") + 1].split(","))
    OVERRIDES = {k: v for k, v in OVERRIDES.items() if k in wanted}
clean = lambda v: re.sub("<[^>]+>", "", v or "").strip()
sources = json.load(open(os.path.join(OUT, "sources.json")))
for key, (player, file) in OVERRIDES.items():
    q = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode({"action": "query", "prop": "imageinfo", "iiprop": "url|extmetadata", "iiurlwidth": 700, "titles": "File:" + file, "format": "json", "formatversion": 2})
    time.sleep(1.5)
    ii = json.loads(subprocess.run(["curl", "-s", "-A", UA, q], capture_output=True, text=True).stdout)["query"]["pages"][0]["imageinfo"][0]
    m = ii["extmetadata"]
    time.sleep(1.0)
    subprocess.run(["curl", "-s", "-A", UA, "-o", os.path.join(OUT, "src", key + ".jpg"), ii.get("thumburl") or ii["url"]])
    sources[key] = {"player": player, "wikipedia": None, "file": file.replace(" ", "_"), "license": clean(m.get("LicenseShortName", {}).get("value")),
                    "artist": clean(m.get("Artist", {}).get("value"))[:120], "date": clean(m.get("DateTimeOriginal", {}).get("value"))[:40]}
    print(key, "|", sources[key]["license"], "|", sources[key]["date"])
json.dump(sources, open(os.path.join(OUT, "sources.json"), "w"), ensure_ascii=False, indent=1)
print(len(sources), "sources")
