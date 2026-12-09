import sys, json, glob, os, warnings, numpy as np, statistics as st
# Pedal/sustain audit: app renders (RenderDump JSON with pedals) vs (n)ASAP sustain-pedal data. Paths are /tmp working dirs; adjust.
warnings.filterwarnings("ignore")
sys.path.insert(0, '/home/user/piano/tools/perfcal')
CAP = 4.0
def intervals(events, end):
    # events: [(t, down)] -> list of (a,b) down intervals
    out=[]; cur=None
    for t,d in sorted(events):
        if d and cur is None: cur=t
        elif not d and cur is not None: out.append((cur,t)); cur=None
    if cur is not None: out.append((cur,end))
    return out
def metrics(notes, downs, end):
    # notes: array on, off, hand, pitch
    starts=np.array([a for a,b in downs]); ends=np.array([b for a,b in downs])
    tot=sum(b-a for a,b in downs)
    def sound_end(off):
        k=np.where((starts<=off)&(ends>off))[0]
        e = ends[k[0]] if len(k) else off
        return e
    res={'down%':100*tot/end, 'press_s': float(np.median(np.diff(starts))) if len(starts)>2 else float('nan'),
         'presses/min': 60*len(starts)/end}
    for h,name in ((1,'L'),(0,'R')):
        m=notes[notes[:,2]==h]
        if len(m)<20: continue
        m=m[np.argsort(m[:,0])]
        ons=np.unique(np.round(m[:,0],3))
        rat=[]
        for on,off in m[:,:2]:
            nxt=ons[ons>on+0.03]
            if not len(nxt): continue
            ioi=nxt[0]-on
            if ioi>3: continue
            se=min(sound_end(off), on+CAP)
            rat.append((se-on)/ioi)
        rat=np.array(rat)
        res[name+'_sus']=float(np.median(rat)); res[name+'_dry%']=100*float(np.mean(rat<0.95))
    return res
def app(fn):
    d=json.load(open(fn))
    n=np.array([(r['on'],r['off'],r['h'],r['p']) for r in d['notes']])
    end=n[:,1].max()
    ev=[(p[0],p[1]==1) for p in d.get('pedals',[])]
    return metrics(n, intervals(ev,end), end)
def human(mf):
    import partitura as pt
    perf,al,sc=pt.load_match(mf, create_score=True)
    pa=perf.note_array(); sa=sc.note_array(include_staff=True)
    si={x['id']:x for x in sa}; pi={x['id']:x for x in pa}
    rows=[]
    for a in al:
        if a['label']!='match': continue
        s=si.get(a['score_id']); p=pi.get(a['performance_id'])
        if s is None or p is None: continue
        rows.append((p['onset_sec'],p['onset_sec']+p['duration_sec'],0 if s['staff']==1 else 1,p['pitch']))
    n=np.array(rows); end=n[:,1].max()
    ev=[]; last=None
    for c in perf.performedparts[0].controls:
        if c['number']!=64: continue
        d=c['value']>=64
        if d!=last: ev.append((c['time'],d)); last=d
    return metrics(n, intervals(ev,end), end)
if __name__=="__main__":
    out={}
    if sys.argv[1]=='app':
        for f in sorted(glob.glob('/tmp/rdAll/*.score.json')):
            out[os.path.basename(f).split('.')[0]]=app(f)
    else:
        piece, d = sys.argv[2], sys.argv[3]
        out[piece]=[human(m) for m in sorted(glob.glob(f'/tmp/nasap/{d}/*.match'))]
    json.dump(out, open(sys.argv[-1],'w'))
