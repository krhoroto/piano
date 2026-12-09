import pickle, glob, numpy as np, json, sys
def nanc(a,b):
    m=np.isfinite(a)&np.isfinite(b)
    return np.corrcoef(a[m],b[m])[0,1] if m.sum()>8 else np.nan
rows=[]
for line in open('/tmp/cmp/jobs.txt'):
    app=line.split()[0]; d=pickle.load(open(f'/tmp/cmp/{app}.pkl','rb'))
    P=[p for p in d['perfs'] if p['cover']>0.7]
    if not P: print(app,'no perf'); continue
    lo=max(p['edges'][0] for p in P); hi=min(p['edges'][-1] for p in P)
    g=np.arange(lo,hi,d['win'])
    def onto(p,which):
        T=np.r_[0,np.cumsum(p['d'+which])]; e=p['edges']
        return np.diff(np.interp(g,e,T))
    def loud(p,which):
        mid=(p['edges'][:-1]+p['edges'][1:])/2; L=p['L'+which]; m=np.isfinite(L)
        return np.interp((g[:-1]+g[1:])/2, mid[m], L[m])
    A=onto(P[0],'A'); LA=loud(P[0],'A')
    H=np.array([onto(p,'B') for p in P]); LH=np.array([loud(p,'B') for p in P])
    lt=lambda x: np.log(np.clip(x,1e-3,None))
    ltA=lt(A); ltH=lt(H)
    ltA-=np.median(ltA); ltH-=np.median(ltH,axis=1,keepdims=True)
    cons=np.median(ltH,0); lcons=np.median((LH-LH.mean(1,keepdims=True))/LH.std(1,keepdims=True),0)
    r={'app':app,'n':len(P),'cover':np.median([p['cover'] for p in P])}
    r['dur_app']=A.sum(); r['dur_hum']=np.median(H.sum(1)); r['dur_hum_lo']=H.sum(1).min(); r['dur_hum_hi']=H.sum(1).max()
    r['tsd_app']=100*np.std(ltA); r['tsd_hum']=100*np.median(np.std(ltH,1))
    r['tcorr_app']=nanc(ltA,cons)
    if len(P)>2:
        r['tcorr_hum']=np.median([nanc(ltH[k],np.median(np.delete(ltH,k,0),0)) for k in range(len(P))])
        r['lcorr_hum']=np.median([nanc(LH[k],np.median(np.delete(LH,k,0),0)) for k in range(len(P))])
    r['lcorr_app']=nanc(LA,lcons)
    rng=lambda x: np.nanpercentile(x,90)-np.nanpercentile(x,10)
    r['lrng_app']=rng(LA); r['lrng_hum']=np.median([rng(x) for x in LH])
    r['async_app']=d['app_async']; r['async_hum']=np.median([p['hum_async'] for p in P])
    r['top_app']=d['app_topvel']; r['top_hum']=np.median([p['hum_topvel'] for p in P])
    S=d['appstats']; HS=[p['stats'] for p in P]
    for k in ['beat_sd%','bar_sd%','phrase_sd%','offbeat_ms','async_ms','lead_ms','melody_vel','vel_sd','RminusL','onbeat_vel+','legato_ratio']:
        r['s_'+k+'_app']=S.get(k,np.nan); r['s_'+k+'_hum']=np.nanmedian([h.get(k,np.nan) for h in HS])
        if 'kissinstats' in d: r['s_'+k+'_kis']=d['kissinstats'].get(k,np.nan)
    # per window worst deviations (consensus vs app), seconds per window ratio
    dev=ltA-cons
    r['worst']=[(float(g[i]), float(100*(np.exp(dev[i])-1))) for i in np.argsort(-np.abs(dev))[:3]] if len(P)>2 else []
    rows.append(r)
pickle.dump(rows,open('/tmp/cmp/rows.pkl','wb'))
print(f"{'piece':24s} n cov  dur app/hum(range)        tempoSD app/hum  tcorr app/hum  loudR app/hum lcorr app/hum")
for r in rows:
    print(f"{r['app']:24s} {r['n']:2d} {r['cover']:.2f} {r['dur_app']:6.0f}/{r['dur_hum']:6.0f}({r['dur_hum_lo']:4.0f}-{r['dur_hum_hi']:4.0f})  {r['tsd_app']:5.1f}/{r['tsd_hum']:5.1f}   {r['tcorr_app']:+.2f}/{r.get('tcorr_hum',np.nan):+.2f}   {r['lrng_app']:5.1f}/{r['lrng_hum']:5.1f}  {r['lcorr_app']:+.2f}/{r.get('lcorr_hum',np.nan):+.2f}")
print()
ks=['beat_sd%','bar_sd%','phrase_sd%','offbeat_ms','async_ms','lead_ms','melody_vel','vel_sd','RminusL','onbeat_vel+','legato_ratio']
print(f"{'piece':24s}"+''.join(f"{k[:11]:>14s}" for k in ks))
for r in rows:
    print(f"{r['app']:24s}"+''.join(f"{r['s_'+k+'_app']:6.1f}/{r['s_'+k+'_hum']:6.1f} " for k in ks))
for r in rows: print(r['app'], r['worst'])
