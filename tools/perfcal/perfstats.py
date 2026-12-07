"""Expressive-performance statistics, computed the same way for real performances ((n)ASAP note
alignments, CC BY-NC-SA, build-time only) and for the app's renderer (RenderDump diag JSON).

Usage: perfstats.py <nasap piece dir> <render json> [more pairs ...]
"""
import sys, json, glob, os, warnings
import numpy as np
np.row_stack = np.vstack
warnings.filterwarnings("ignore")

def rsd(x):
    x = np.asarray(x, float); x = x[np.isfinite(x)]
    if len(x) < 5: return float("nan")
    return float(1.4826 * np.median(np.abs(x - np.median(x))))

def load_match(fn):
    import partitura as pt
    perf, align, score = pt.load_match(fn, create_score=True)
    sa = score.note_array(include_staff=True); pa = perf.note_array()
    si = {n["id"]: n for n in sa}; pi = {n["id"]: n for n in pa}
    rows = []
    for a in align:
        if a["label"] != "match": continue
        s = si.get(a["score_id"]); p = pi.get(a["performance_id"])
        if s is None or p is None: continue
        rows.append((s["onset_quarter"], s["duration_quarter"], s["pitch"], 0 if s["staff"] == 1 else 1,
                     p["onset_sec"], p["onset_sec"] + p["duration_sec"], p["velocity"]))
    return np.array(rows, float)

def load_render(fn):
    d = json.load(open(fn))
    src = d["src"]; occ = {}
    for n in src: occ.setdefault(n["id"], []).append(n)
    used = {}
    rows = []
    for r in d["notes"]:
        lst = occ.get(r["id"]);
        if not lst: continue
        k = used.get(r["id"], 0); used[r["id"]] = k + 1
        s = lst[min(k, len(lst) - 1)]
        if s["g"] < 0 or s["dur"] <= 0: continue
        rows.append((s["q"], s["dur"], r["p"], r["h"], r["on"], r["off"], r["vel"]))
    return np.array(rows, float)

def runmean(x, w):
    k = np.ones(w) / w
    pad = np.pad(x, (w // 2, w - 1 - w // 2), mode="edge")
    return np.convolve(pad, k, mode="valid")

def runmed(x, w):
    pad = np.pad(x, (w // 2, w - 1 - w // 2), mode="edge")
    return np.array([np.median(pad[i:i + w]) for i in range(len(x))])

def stats(a):
    q, dur, pit, hand, on, off, vel = a.T
    keep = dur > 0.01
    q, dur, pit, hand, on, off, vel = [x[keep] for x in (q, dur, pit, hand, on, off, vel)]
    qr = np.round(q, 3)
    uq = np.unique(qr)
    T = np.array([np.median(on[qr == u]) for u in uq])
    # monotone (drop groups that go backwards: misalignments)
    ok = np.r_[True, np.diff(np.maximum.accumulate(T)) > 0]
    uq, T = uq[ok], T[ok]
    beats = np.arange(np.ceil(uq[0]), np.floor(uq[-1]))
    tb = np.interp(beats, uq, T)
    spb = np.diff(tb)
    good = (spb > 0.05) & (spb < 4)
    lt = -np.log(np.clip(spb, 1e-3, None))
    lt[~good] = np.median(lt[good])
    S = runmed(lt, 33); B = runmean(lt, 4); P = runmean(lt, 16)
    out = {}
    out["qpm_med"] = float(60 * np.exp(np.median(lt)))
    out["beat_sd%"] = 100 * rsd((lt - B)[good])          # beat-to-beat tempo jitter
    out["bar_sd%"] = 100 * rsd((B - P)[good])            # bar-scale shaping inside a phrase
    out["phrase_sd%"] = 100 * rsd((P - S)[good])         # phrase-scale arcs against the section tempo
    out["section_sd%"] = 100 * float(np.std(S))           # section tempo spread
    # lag-1 autocorrelation of beat deviations (smooth shaping vs random)
    d = (lt - S)[good]
    out["ac1"] = float(np.corrcoef(d[:-1], d[1:])[0, 1]) if len(d) > 10 else float("nan")
    # micro timing of off-beat groups vs the beat grid
    gi = np.array([u for u in uq if abs(u - round(u)) > 0.01])
    if len(gi) > 10:
        Tg = np.array([np.median(on[qr == u]) for u in gi])
        out["offbeat_ms"] = 1000 * rsd(Tg - np.interp(gi, beats, tb))
    # chord asynchrony and melody lead
    dev, lead, vtop, vsd = [], [], [], []
    for u in uq:
        m = qr == u
        if m.sum() < 2: continue
        o = on[m]; dev += list(1000 * (o - np.median(o)))
        r = m & (hand == 0)
        if r.sum() >= 1 and m.sum() >= 2:
            top = np.argmax(np.where(m, pit, -1))
            if hand[top] == 0:
                others = m.copy(); others[top] = False
                lead.append(1000 * (np.mean(on[others]) - on[top]))
                vtop.append(vel[top] - np.mean(vel[others]))
    out["async_ms"] = rsd(dev); out["lead_ms"] = float(np.median(lead)) if lead else float("nan")
    out["melody_vel"] = float(np.median(vtop)) if vtop else float("nan")
    # velocity variability: residual from a running median per hand (8 notes)
    res = []
    for h in (0, 1):
        m = hand == h
        if m.sum() > 20:
            order = np.argsort(on[m]); v = vel[m][order]
            res += list(v - runmed(v, 9))
    out["vel_sd"] = rsd(res)
    out["RminusL"] = float(np.median(vel[hand == 0]) - np.median(vel[hand == 1]))
    # metric accent: downbeat-ish (integer quarter) vs off-beat velocity
    ib = np.abs(q - np.round(q)) < 0.01
    out["onbeat_vel+"] = float(np.median(vel[ib]) - np.median(vel[~ib])) if (~ib).sum() > 10 else float("nan")
    # legato: RH top line, adjacent notes: (key held) / (time to next onset)
    ratios = []
    rh = np.where(hand == 0)[0]
    tops = {}
    for i in rh:
        if qr[i] in tops and pit[i] <= pit[tops[qr[i]]]: continue
        tops[qr[i]] = i
    ks = sorted(tops); idx = [tops[k] for k in ks]
    for i, j in zip(idx, idx[1:]):
        if abs(q[i] + dur[i] - q[j]) < 0.01 and on[j] > on[i]:
            ratios.append((off[i] - on[i]) / (on[j] - on[i]))
    out["legato_ratio"] = float(np.median(ratios)) if ratios else float("nan")
    return out

def table(name, real, ours):
    keys = list(ours.keys())
    print(f"\n== {name}  ({len(real)} real performances)")
    print(f"{'metric':14s} {'real p25':>9s} {'median':>9s} {'p75':>9s} {'app':>9s}")
    for k in keys:
        v = np.array([r.get(k, np.nan) for r in real], float)
        print(f"{k:14s} {np.nanpercentile(v,25):9.2f} {np.nanmedian(v):9.2f} {np.nanpercentile(v,75):9.2f} {ours.get(k, np.nan):9.2f}")

if __name__ == "__main__":
    args = sys.argv[1:]
    for d, r in zip(args[::2], args[1::2]):
        real = []
        for m in sorted(glob.glob(os.path.join(d, "*.match"))):
            try: real.append(stats(load_match(m)))
            except Exception as e: print("skip", m, e, file=sys.stderr)
        table(os.path.basename(r), real, stats(load_render(r)))
