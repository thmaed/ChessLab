import json,sys
d,n=sys.argv[1],int(sys.argv[2])
for r in json.load(open(f"{d}/src-{n:02d}.json")):
    print(r["id"],"|",r["fr"].replace("\n","\\n"),"|",r["en"].replace("\n","\\n"))
