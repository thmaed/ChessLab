import json,sys
# usage: python3 mk.py N  < lignes "id|traduction"
n=int(sys.argv[1]); out=[]
for line in sys.stdin.read().splitlines():
    if not line.strip(): continue
    i,t=line.split("|",1); out.append({"id":int(i),"ar":t.replace("\\n","\n")})
json.dump(out,open(f"{sys.argv[2] if len(sys.argv)>2 else '.'}/tr-{n:02d}.json","w"),ensure_ascii=False,indent=0)
print(n,len(out))
