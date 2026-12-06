import json
# index.json de ar-stale mappe id -> clé ; vérifier que tous les ids traduits existent
idx=json.load(open("work/ar-stale/index.json"))
import glob
n=0
for f in sorted(glob.glob("work/ar-stale/tr-*.json")):
    for r in json.load(open(f)):
        assert str(r["id"]) in idx,(f,r["id"]); n+=1
print("ok",n)
