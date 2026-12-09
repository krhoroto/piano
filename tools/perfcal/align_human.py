"""App render vs real performances: DTW on onset-group pitch sets, then bar-window tempo/loudness curves."""
import sys, json, glob, os, warnings, pickle
sys.path.insert(0, '/home/user/piano/tools/perfcal')
warnings.filterwarnings("ignore")
import numpy as np, perfstats

def groups(a):
    # a rows: q, dur, pitch, hand, on, off, vel  -> per score-onset group
    qr = np.round(a[:, 0], 3); order = np.argsort(qr, kind='stable')
    out = []
    for u in np.unique(qr):
        m = qr == u
        P = np.zeros(128); P[a[m, 2].astype(int)] = 1
        top = np.argmax(np.where(m, a[:, 2], -1))
        out.append((u, np.median(a[m, 4]), np.mean(a[m, 6]), P, a[top, 6], a[m, 4].max() - a[m, 4].min(), m.sum()))
    return out

def dtw(GA, GB):
    A = np.array([g[3] for g in GA]); B = np.array([g[3] for g in GB])
    inter = A @ B.T; uni = A.sum(1)[:, None] + B.sum(1)[None, :] - inter
    C = 1 - inter / np.maximum(uni, 1)
    n, m = C.shape; D = np.full((n, m), np.inf); P = np.zeros((n, m), np.int8)
    D[0] = np.cumsum(C[0])
    for i in range(1, n):
        diag = np.r_[np.inf, D[i - 1, :-1]]; up = D[i - 1]
        tmp = C[i] + np.minimum(diag, up)
        S = np.cumsum(C[i]); best = np.minimum.accumulate(tmp - S)
        D[i] = S + best
    # backtrack
    i, j = n - 1, m - 1; path = [(i, j)]
    while i > 0 or j > 0:
        if i == 0: j -= 1
        elif j == 0: i -= 1
        else:
            k = np.argmin([D[i - 1, j - 1], D[i - 1, j], D[i, j - 1]])
            if k == 0: i, j = i - 1, j - 1
            elif k == 1: i -= 1
            else: j -= 1
        path.append((i, j))
    path = path[::-1]
    return [(i, j) for i, j in path if C[i, j] <= 0.34]

def curves(GA, GB, pairs, win):
    # resample both timelines onto app score-q windows
    qa = np.array([GA[i][0] for i, j in pairs]); ta = np.array([GA[i][1] for i, j in pairs]); tb = np.array([GB[j][1] for i, j in pairs])
    va = np.array([GA[i][2] for i, j in pairs]); vb = np.array([GB[j][2] for i, j in pairs])
    # keep strictly increasing in both
    keep = np.r_[True, (np.diff(qa) > 0)]
    qa, ta, tb, va, vb = qa[keep], ta[keep], tb[keep], va[keep], vb[keep]
    ok = (np.r_[True, np.diff(np.maximum.accumulate(tb)) > 0]) & (np.r_[True, np.diff(np.maximum.accumulate(ta)) > 0])
    qa, ta, tb, va, vb = qa[ok], ta[ok], tb[ok], va[ok], vb[ok]
    edges = np.arange(qa[0], qa[-1], win)
    TA = np.interp(edges, qa, ta); TB = np.interp(edges, qa, tb)
    dA = np.diff(TA); dB = np.diff(TB)
    LA = np.full(len(edges) - 1, np.nan); LB = LA.copy()
    for k in range(len(edges) - 1):
        m = (qa >= edges[k]) & (qa < edges[k + 1])
        if m.sum(): LA[k] = va[m].mean(); LB[k] = vb[m].mean()
    return dict(edges=edges, dA=dA, dB=dB, LA=LA, LB=LB, n=len(qa))

def run(app_id, asap_dir, win):
    ren = perfstats.load_render(f"/tmp/rd/{app_id}.score.json")
    GA = groups(ren)
    res = []
    for mf in sorted(glob.glob(f"/tmp/nasap/{asap_dir}/*.match")):
        try:
            hb = perfstats.load_match(mf)
        except Exception as e:
            print("skip", mf, e, file=sys.stderr); continue
        GB = groups(hb)
        pairs = dtw(GA, GB)
        c = curves(GA, GB, pairs, win)
        c["file"] = os.path.basename(mf); c["cover"] = len(pairs) / len(GA)
        c["stats"] = perfstats.stats(hb)
        c["hum_async"] = float(np.median([g[5] for g in GB if g[6] >= 3]) * 1000)
        c["hum_topvel"] = float(np.median([g[4] - g[2] for g in GB if g[6] >= 3]))
        res.append(c)
    out = dict(app=app_id, win=win, appstats=perfstats.stats(ren), perfs=res,
               app_async=float(np.median([g[5] for g in GA if g[6] >= 3]) * 1000),
               app_topvel=float(np.median([g[4] - g[2] for g in GA if g[6] >= 3])))
    kis = f"/tmp/rd/{app_id}.kissin.json"
    if os.path.exists(kis): out["kissinstats"] = perfstats.stats(perfstats.load_render(kis))
    pickle.dump(out, open(f"/tmp/cmp/{app_id}.pkl", "wb"))
    print("done", app_id, len(res))

if __name__ == "__main__":
    run(sys.argv[1], sys.argv[2], float(sys.argv[3]))
