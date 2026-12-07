"""Predict the pianists' consensus shaping for a library piece and store it in piece.json:

    "shapeG": [[q, tdev, ldev], ...]   per onset group: log tempo deviation (to the next onset) and loudness
                                        deviation from the section's level, phrase scale and below
    "shapeN": [[vdev, adev], ...]      per "perf" row: velocity against the local loudness (voicing) and
                                        onset offset in ms (chord spread, melody lead); 0 for graces / ties

The model (train.py) learned these from ~1,000 real performances of ~240 pieces ((n)ASAP). The printed
rit./accel./fermatas are hidden from it here, because the app plays those from the words itself.

Usage: apply.py <Library dir> [ids ...]      (all pieces when no ids)
"""
import os, sys, json, glob
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "..", "library"))
from features import featurize, neutral_agogic, DYN, ERA, GROUP_FEATURES

_models = {}


def models(d=os.path.join(HERE, "model")):
    if not _models:
        import joblib
        for t in ("yt", "yl", "yv", "ya"):
            _models[t] = joblib.load(os.path.join(d, f"{t}.joblib"))
    return _models


def score_of(d):
    perf = d["perf"]
    notes, rowidx = [], []
    last = {}                       # (hand, pitch, end q) -> index in notes, to merge tie continuations
    for r, row in enumerate(perf):
        k, t, g, dur, pitch, hand, voice, bar, flags = row[:9]
        if g < 0 or flags & 1: continue                         # grace notes: no shaping of their own
        if flags & 2:                                           # tie continuation: lengthen the struck note
            j = last.pop((hand, pitch, round(t, 3)), None)
            if j is not None:
                q0, d0, p0, h0, f0 = notes[j]
                notes[j] = (q0, d0 + dur, p0, h0, f0); last[(hand, pitch, round(t + dur, 3))] = j
            continue
        notes.append((t, dur, pitch, hand, flags)); rowidx.append(r)
        last[(hand, pitch, round(t + dur, 3))] = len(notes) - 1
    ag = [(a[0], a[1]) for a in d.get("agogic", []) if a[1] in ("rit", "accel", "atempo", "fermata")]
    ag += [(t[0], "tempo") for t in d.get("tempo", []) if t[0] > 0]
    composer = d.get("composer", "")
    S = {"notes": notes, "era": next((v for k, v in ERA.items() if k in composer), 2),
         "meters": [tuple(m) for m in d.get("time", [])] or [(0.0, 4, 4)],
         "bars": [b[0] for b in d.get("bars", [])],
         "slurs": [(s[0], s[1], s[2] if len(s) > 2 else 0) for s in d.get("slur", []) if s[1] is not None],
         "dyn": sorted((x[0], DYN[x[1]]) for x in d.get("dyn", []) if x[1] in DYN),
         "hairpins": [(h[0], h[1], 1 if str(h[2]).startswith("cresc") else -1) for h in d.get("hairpin", []) if h[1] is not None],
         "agogic": sorted(ag)}
    return S, rowidx


def predict(S):
    """Model outputs for a score S (features.py): group q, tempo and loudness deviation; per note voicing and onset."""
    gq, mem, gi, Xg, Xn = featurize(S)
    M = models()
    Xg0 = neutral_agogic(Xg)
    Xn0 = Xn.copy(); Xn0[:, :len(GROUP_FEATURES)] = Xg0[gi]
    t = M["yt"].predict(Xg0); l = M["yl"].predict(Xg0)
    v = M["yv"].predict(Xn0); a = M["ya"].predict(Xn0)
    t[-1] = 0.0
    # keep each section at its printed tempo: the shaping only moves time around inside ±32 quarters
    ioi = np.r_[np.diff(gq), 0.0]
    tc = t.copy()
    for i in range(len(gq)):
        w = (gq >= gq[i] - 32) & (gq <= gq[i] + 32)
        tc[i] = t[i] - np.sum(t[w] * ioi[w]) / max(1e-6, ioi[w].sum())
    G = [[round(float(q), 4), round(float(x), 4), round(float(y), 2)] for q, x, y in zip(gq, tc, l)]
    return G, v, a


def shape(d):
    S, rowidx = score_of(d)
    if len(S["notes"]) < 8: return None, None
    G, v, a = predict(S)
    N = [[0.0, 0.0] for _ in d["perf"]]
    for j, r in enumerate(rowidx):
        N[r] = [round(float(v[j]), 2), round(float(a[j]), 1)]
    return G, N


def main():
    lib = sys.argv[1]
    ids = sys.argv[2:] or sorted(os.path.basename(os.path.dirname(p)) for p in glob.glob(os.path.join(lib, "*", "piece.json")))
    for pid in ids:
        p = os.path.join(lib, pid, "piece.json")
        d = json.load(open(p, encoding="utf-8"))
        G, N = shape(d)
        if G is None: continue
        d["shapeG"], d["shapeN"] = G, N
        json.dump(d, open(p, "w", encoding="utf-8"), separators=(",", ":"), ensure_ascii=False)
        t = np.array([g[1] for g in G]); v = np.array([n[0] for n in N])
        print(f"{pid}: {len(G)} groups, tempo sd {t.std():.3f}, voicing sd {v.std():.2f}")


if __name__ == "__main__":
    main()
