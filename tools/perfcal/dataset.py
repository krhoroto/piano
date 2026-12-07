"""Build the training set for the performance model from (n)ASAP note alignments.

(n)ASAP: github.com/CPJKU/asap-dataset (CC BY-NC-SA 4.0) — ~1,000 performances of ~240 scores by
students and professionals (Yamaha e-Competition Disklavier recordings), every performed note matched to
its score note. Used at build time only; nothing of it ships in the app.

For every score, targets are averaged over its performances (the "consensus" of the pianists), so the
model learns what pianists share, not one person's habits:
    group  tdev  log local tempo (to the next onset) minus the section tempo (running median, ±16 q)
           ldev  local loudness (mean velocity, ±2 groups) minus the section loudness (±32 q)
    note   vdev  velocity minus the local loudness       (voicing: melody, bass, inner voices, accents)
           adev  onset minus the group's median onset, ms (chord spread, melody lead)

Usage: dataset.py <nasap root> <out.npz> [jobs]
"""
import os, sys, csv, re, warnings
from collections import defaultdict, Counter
from multiprocessing import Pool
import numpy as np
warnings.filterwarnings("ignore")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, "..", "library"))
from features import featurize, DYN, ERA, FERMATA, ACCENT, STACC, MARC, GROUP_FEATURES, NOTE_FEATURES


def folded_score(xml):
    import partitura as pt
    sc = pt.load_musicxml(xml)
    part = pt.score.merge_parts(sc.parts) if len(sc.parts) > 1 else sc.parts[0]
    qm = part.quarter_map
    Q = lambda t: float(qm(t))
    notes = {}
    for n in part.notes_tied:
        f = 0
        arts = set(getattr(n, "articulations", None) or [])
        if "staccato" in arts or "staccatissimo" in arts: f |= STACC
        if "accent" in arts or "strong-accent" in arts: f |= ACCENT
        if n.fermata if hasattr(n, "fermata") else False: f |= FERMATA
        notes[n.id] = (Q(n.start.t), n.staff or 1, f)
    slurs = []
    for s in part.iter_all(pt.score.Slur):
        if s.start_note is None or s.end_note is None: continue
        slurs.append((Q(s.start_note.start.t), Q(s.end_note.start.t), 0 if (s.start_note.staff or 1) == 1 else 1))
    dyn, hp, ag = [], [], []
    for d in part.iter_all(pt.score.LoudnessDirection, include_subclasses=True):
        name = type(d).__name__; x = Q(d.start.t)
        if name == "ConstantLoudnessDirection":
            t = (d.text or "").strip().lower()
            if t in DYN: dyn.append((x, DYN[t]))
        elif name in ("IncreasingLoudnessDirection", "DecreasingLoudnessDirection"):
            x2 = Q(d.end.t) if d.end is not None else x + 4
            hp.append((x, x2, 1 if name.startswith("Incr") else -1))
    for d in part.iter_all(pt.score.Dynamic) if hasattr(pt.score, "Dynamic") else []:
        t = (getattr(d, "text", "") or "").strip().lower()
        if t in DYN: dyn.append((Q(d.start.t), DYN[t]))
    for d in part.iter_all(pt.score.TempoDirection, include_subclasses=True):
        name = type(d).__name__; x = Q(d.start.t)
        if name == "DecreasingTempoDirection": ag.append((x, "rit"))
        elif name == "IncreasingTempoDirection": ag.append((x, "accel"))
        elif name == "ConstantTempoDirection": ag.append((x, "tempo"))
        elif name == "ResetTempoDirection": ag.append((x, "atempo"))
    for t in part.iter_all(pt.score.Tempo):
        ag.append((Q(t.start.t), "tempo"))
    for f in part.iter_all(pt.score.Fermata):
        ag.append((Q(f.start.t), "fermata"))
    meters = [(Q(m.start.t), m.beats, m.beat_type) for m in part.iter_all(pt.score.TimeSignature)]
    bars = [Q(m.start.t) for m in part.iter_all(pt.score.Measure)]
    return notes, slurs, sorted(set(dyn)), hp, ag, meters, bars


def segments(pairs):
    """(folded, unfolded) note positions in unfolded order → [(f0, f1, offset)] stretches played in order."""
    segs = []
    for f, u in pairs:
        off = round(u - f, 3)
        if segs and segs[-1][2] == off and f >= segs[-1][0] - 1e-6:
            segs[-1][1] = max(segs[-1][1], f)
        else:
            segs.append([f, f, off])
    return segs


def unfold(x, segs, tol=0.0):
    return [x + o for f0, f1, o in segs if f0 - 1e-3 <= x <= f1 + tol + 1e-3]


def one_score(args):
    root, folder, perfs, composer = args
    import partitura as pt
    try:
        notes, slurs, dyn, hp, ag, meters, bars = folded_score(os.path.join(root, folder, "xml_score.musicxml"))
    except Exception as e:
        return folder, None, f"xml: {e}"
    per = []
    for m in perfs:
        try:
            perf, align, sc = pt.load_match(os.path.join(root, m), create_score=True)
        except Exception as e:
            continue
        sa = sc.note_array(); pa = perf.note_array()
        pi = {n["id"]: n for n in pa}
        match = {a["score_id"]: pi.get(a["performance_id"]) for a in align if a["label"] == "match"}
        per.append((sa, match))
    if not per:
        return folder, None, "no performances"
    # the most common unfolding
    sig = Counter(len(sa) for sa, _ in per).most_common(1)[0][0]
    per = [p for p in per if len(p[0]) == sig]
    sa = per[0][0]
    base = lambda sid: sid.rsplit("-", 1)[0]
    pairs, Nn, ids = [], [], []
    for n in sa:
        b = base(n["id"]); fo = notes.get(b)
        if fo is None: continue
        uq = float(n["onset_quarter"])
        pairs.append((fo[0], uq))
        Nn.append((uq, float(n["duration_quarter"]), int(n["pitch"]), 0 if fo[1] == 1 else 1, fo[2])); ids.append(n["id"])
    if len(Nn) < 50:
        return folder, None, "few notes"
    order = np.argsort([p[1] for p in pairs], kind="stable")
    segs = segments([pairs[i] for i in order])
    S = {"notes": Nn, "era": ERA.get(composer, 2),
         "meters": sorted({(u, m[1], m[2]) for m in meters for u in unfold(m[0], segs)}) or [(0.0, 4, 4)],
         "bars": sorted({u for b in bars for u in unfold(b, segs)}),
         "slurs": [(u, u + (s[1] - s[0]), s[2]) for s in slurs for u in unfold(s[0], segs)],
         "dyn": sorted((u, d[1]) for d in dyn for u in unfold(d[0], segs)),
         "hairpins": [(u, u + (h[1] - h[0]), h[2]) for h in hp for u in unfold(h[0], segs)],
         "agogic": sorted((u, a[1]) for a in ag for u in unfold(a[0], segs, tol=4))}
    gq, mem, gi, Xg, Xn = featurize(S)
    G = len(gq)
    tsum = np.zeros(G); tcnt = np.zeros(G); lsum = np.zeros(G); lcnt = np.zeros(G)
    vsum = np.zeros(len(Nn)); vcnt = np.zeros(len(Nn)); asum = np.zeros(len(Nn)); acnt = np.zeros(len(Nn))
    for _, match in per:
        on = np.full(len(Nn), np.nan); vel = np.full(len(Nn), np.nan)
        for j, sid in enumerate(ids):
            p = match.get(sid)
            if p is not None:
                on[j] = p["onset_sec"]; vel[j] = p["velocity"]
        T = np.array([np.nanmedian(on[mm]) if np.isfinite(on[mm]).any() else np.nan for mm in mem])
        Lraw = np.array([np.nanmean(vel[mm]) if np.isfinite(vel[mm]).any() else np.nan for mm in mem])
        # local tempo to the next onset
        lt = np.full(G, np.nan)
        for i in range(G - 1):
            dt = T[i + 1] - T[i]
            if np.isfinite(dt) and dt > 0.02:
                lt[i] = np.log((gq[i + 1] - gq[i]) / dt)
        # section tempo: median over ±16 quarters
        Sx = np.full(G, np.nan); Ll = np.full(G, np.nan); Ls = np.full(G, np.nan)
        lo = hi = 0; lo2 = hi2 = 0
        for i in range(G):
            w = (gq >= gq[i] - 16) & (gq <= gq[i] + 16)
            v = lt[w]; v = v[np.isfinite(v)]
            if len(v) >= 4: Sx[i] = np.median(v)
            w2 = slice(max(0, i - 2), min(G, i + 3))
            v2 = Lraw[w2]; v2 = v2[np.isfinite(v2)]
            if len(v2): Ll[i] = v2.mean()
            w3 = (gq >= gq[i] - 32) & (gq <= gq[i] + 32)
            v3 = Lraw[w3]; v3 = v3[np.isfinite(v3)]
            if len(v3) >= 4: Ls[i] = np.median(v3)
        td = np.clip(lt - Sx, -0.8, 0.8); ld = Ll - Ls
        ok = np.isfinite(td); tsum[ok] += td[ok]; tcnt[ok] += 1
        ok = np.isfinite(ld); lsum[ok] += ld[ok]; lcnt[ok] += 1
        vd = vel - Ll[gi]; ad = np.clip(1000 * (on - T[gi]), -120, 120)
        ok = np.isfinite(vd); vsum[ok] += vd[ok]; vcnt[ok] += 1
        ok = np.isfinite(ad); asum[ok] += ad[ok]; acnt[ok] += 1
    gk = tcnt >= max(1, len(per) // 2); lk = lcnt >= max(1, len(per) // 2)
    nk = vcnt >= max(1, len(per) // 2)
    out = dict(Xg=Xg, yt=np.where(gk, tsum / np.maximum(tcnt, 1), np.nan), yl=np.where(lk, lsum / np.maximum(lcnt, 1), np.nan),
               wg=np.sqrt(tcnt), Xn=Xn, yv=np.where(nk, vsum / np.maximum(vcnt, 1), np.nan),
               ya=np.where(nk, asum / np.maximum(acnt, 1), np.nan), wn=np.sqrt(vcnt), nperf=len(per))
    return folder, out, f"{len(per)} perfs, {G} groups, slurs {len(slurs)}, dyn {len(dyn)}"


def main():
    root, outp = sys.argv[1], sys.argv[2]
    jobs = int(sys.argv[3]) if len(sys.argv) > 3 else 8
    rows = list(csv.DictReader(open(os.path.join(root, "metadata.csv"))))
    by = defaultdict(list); comp = {}
    for r in rows:
        if r.get("match_file") and os.path.exists(os.path.join(root, r["match_file"])):
            by[r["folder"]].append(r["match_file"]); comp[r["folder"]] = r["composer"]
    tasks = [(root, f, by[f], comp[f]) for f in sorted(by)]
    acc = defaultdict(list); names_g = []; names_n = []
    with Pool(jobs) as pool:
        for folder, out, msg in pool.imap_unordered(one_score, tasks):
            print(folder, msg, flush=True)
            if out is None: continue
            for k in ("Xg", "yt", "yl", "wg"): acc[k].append(out[k])
            for k in ("Xn", "yv", "ya", "wn"): acc[k].append(out[k])
            names_g += [folder] * len(out["Xg"]); names_n += [folder] * len(out["Xn"])
    np.savez_compressed(outp, **{k: np.concatenate(v) for k, v in acc.items()},
                        sg=np.array(names_g), sn=np.array(names_n))


if __name__ == "__main__":
    main()
