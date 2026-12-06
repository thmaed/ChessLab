import json,sys,os
p="work/android-extra-ar.json"
d=json.load(open(p)) if os.path.exists(p) else {}
n=0
for line in sys.stdin.read().splitlines():
    if not line.strip(): continue
    k,t=line.split("|",1)
    d[k.strip()]={"ar":t.replace("\\n","\n")}; n+=1
json.dump(d,open(p,"w"),ensure_ascii=False,indent=0)
print(n,len(d))
