import sys, glob, os, json, statistics, bisect, mido
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from scoredyn import dyn_by_bar
LV=["ppp","pp","p","mp","mf","f","ff","fff"]
def dbs(f): return [float(l.split("\t")[0]) for l in open(f) if l.strip() and l.split("\t")[2].startswith("db")]
def notes(f):
    m=mido.MidiFile(f); t=0; out=[]
    for msg in mido.merge_tracks(m.tracks):
        t+=mido.tick2second(msg.time,m.ticks_per_beat,tempo) if False else 0
    # use mido iteration for seconds
    t=0
    for msg in m:
        t+=msg.time
        if msg.type=="note_on" and msg.velocity>0: out.append((t,msg.velocity))
    return out
res={}  # piece -> perf -> level -> [vels]
for d in sys.argv[1:]:
    marks,pk,n=dyn_by_bar(os.path.join(d,"xml_score.musicxml"))
    ref=dbs(os.path.join(d,"midi_score_annotations.txt"))
    if len(ref)==n-pk and pk: marks=[(b-1,f,s_,v) for b,f,s_,v in marks]; n-=1
    if len(ref)!=n: print("SKIP bar mismatch",d,len(ref),n,pk); continue
    lv=sorted((b+f,v) for b,f,s,v in marks if v in LV)
    keys=[x[0] for x in lv]
    for mf in sorted(glob.glob(os.path.join(d,"*.mid"))):
        if "midi_score" in mf: continue
        db=dbs(mf[:-4]+"_annotations.txt")
        if len(db)!=n: continue
        per={}
        for t,v in notes(mf):
            k=bisect.bisect_right(db,t)-1
            if k<0: continue
            nxt=db[k+1] if k+1<len(db) else db[k]+(db[k]-db[k-1])
            pos=k+min(0.999,(t-db[k])/max(1e-3,nxt-db[k]))
            i=bisect.bisect_right(keys,pos+1e-6)-1
            if i<0: continue
            per.setdefault(lv[i][1],[]).append(v)
        res.setdefault(d,{})[os.path.basename(mf)]=per
json.dump(res,open('vels.json','w'))
# summary
import numpy as np
tab={l:{"med":[],"p85":[],"n":0} for l in LV}
for d,pp in res.items():
    for pf,per in pp.items():
        for l,vs in per.items():
            if len(vs)<40: continue
            tab[l]["med"].append(np.median(vs)); tab[l]["p85"].append(np.percentile(vs,85)); tab[l]["n"]+=len(vs)
for l in LV:
    t=tab[l]
    if t["med"]: print(l, "perfs",len(t["med"]),"notes",t["n"],"median",round(float(np.median(t["med"])),1),"p85",round(float(np.median(t["p85"])),1), "IQR of medians", np.percentile(t["med"],[25,75]).round(1))
for d,pp in res.items():
    row={l:round(float(np.median([np.median(per[l]) for per in pp.values() if l in per and len(per[l])>=40])),1) for l in LV if any(l in per and len(per[l])>=40 for per in pp.values())}
    print(d.split('asapfull/')[-1], len(pp), row)
