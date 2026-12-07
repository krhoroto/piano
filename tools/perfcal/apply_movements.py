"""The same learned shaping for the three Moonlight movements (app score assets + Notation/<id>/marks.json).

Writes into marks.json: "shapeG" [[q, tdev, ldev]] in performance quarters, and "shapeN" {note id: [[vdev, adev], …]}
one entry per time the note is played (repeats), in performance order.

Usage: apply_movements.py <MoonlightCore Resources/Scores dir> <App Resources/Notation dir>
"""
import os, sys, json
from fractions import Fraction as Fr
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from apply import predict
from features import DYN, FERMATA, ACCENT, STACC, MARC

ART = {"staccato": STACC, "accent": ACCENT, "fermata": FERMATA, "marcato": MARC, "staccatissimo": STACC}


def movement(asset, marks):
    segs = [(float(Fr(a)), float(Fr(b))) for a, b in asset["performanceSegments"]]
    notes_all = sorted(asset["notes"], key=lambda n: Fr(n["onset"]))
    notes, keys, mp = [], [], []
    occ = {}
    last = {}
    t0 = 0.0
    bars = []
    L = float(Fr(asset["measureLength"])); pick = float(Fr(asset["pickup"])) if asset.get("pickup") else 0.0
    for a, b in segs:
        mp.append((a, b, t0))
        for n in notes_all:
            on = float(Fr(n["onset"]))
            if not (a - 1e-9 <= on < b - 1e-9): continue
            k = occ.get(n["id"], 0); occ[n["id"]] = k + 1
            if n["grace"]: continue
            q = t0 + on - a; dur = float(Fr(n["duration"])); h = 1 if n["hand"] == "L" else 0
            if n["tieContinuation"]:
                j = last.pop((h, n["pitch"], round(q, 3)), None)
                if j is not None:
                    q0, d0, p0, h0, f0 = notes[j]; notes[j] = (q0, d0 + dur, p0, h0, f0)
                    last[(h, n["pitch"], round(q + dur, 3))] = j
                continue
            f = 0
            for art in n.get("articulations", []): f |= ART.get(art, 0)
            notes.append((q, dur, n["pitch"], h, f)); keys.append((n["id"], k))
            last[(h, n["pitch"], round(q + dur, 3))] = len(notes) - 1
        if pick > 0 and a < pick: bars.append(t0)
        kk = 1
        while pick + (kk - 1) * L < b - 1e-9:
            st = pick + (kk - 1) * L
            if st >= a - 1e-9: bars.append(t0 + st - a)
            kk += 1
        t0 += b - a
    def times(x): return [s[2] + x - s[0] for s in mp if s[0] - 1e-9 <= x < s[1] - 1e-9]
    def span(x, y): return [(s[2] + x - s[0], s[2] + min(y, s[1]) - s[0]) for s in mp if s[0] - 1e-9 <= x < s[1] - 1e-9]
    num, den = (int(v) for v in asset["timeSignature"].split("/"))
    ag = [(t, r[1]) for r in marks.get("agogic", []) for t in times(r[0]) if r[1] in ("rit", "accel", "atempo", "fermata")]
    ag += [(t, "tempo") for r in marks.get("tempoFactors", []) if r[0] > 0 for t in times(r[0])]
    S = {"notes": notes, "era": 1, "meters": [(0.0, num, den)], "bars": sorted(bars),
         "slurs": [(x, y, r[2] if len(r) > 2 else 0) for r in marks.get("slur", []) if r[1] is not None for x, y in span(r[0], r[1])],
         "dyn": sorted((t, DYN[r[1]]) for r in marks.get("dyn", []) if r[1] in DYN for t in times(r[0])),
         "hairpins": [(x, y, 1 if str(r[2]).startswith("cresc") else -1) for r in marks.get("hairpin", []) if r[1] is not None for x, y in span(r[0], r[1])],
         "agogic": sorted(ag)}
    return S, keys


def main():
    scores, nota = sys.argv[1], sys.argv[2]
    for mid in ("moonlight_1", "moonlight_2", "moonlight_3"):
        asset = json.load(open(os.path.join(scores, mid + ".json")))
        mpath = os.path.join(nota, mid, "marks.json")
        marks = json.load(open(mpath))
        S, keys = movement(asset, marks)
        G, v, a = predict(S)
        N = {}
        for (nid, k), vv, aa in zip(keys, v, a):
            lst = N.setdefault(nid, [])
            while len(lst) < k: lst.append([0.0, 0.0])
            lst.append([round(float(vv), 2), round(float(aa), 1)])
        marks["shapeG"], marks["shapeN"] = G, N
        json.dump(marks, open(mpath, "w"), separators=(",", ":"))
        print(mid, len(G), "groups", len(keys), "notes")


if __name__ == "__main__":
    main()
