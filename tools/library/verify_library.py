"""Verify each library piece against independent encodings, bar by bar (build time only).

Primary  = what LilyPond engraved from our source (piece.json "engraved").
Refs     = other encodings of the same work (refs.json): NIFC first-edition Humdrum (Chopin),
           CCARH Humdrum + ASAP MusicXML (Bach), ASAP MusicXML / aligned performances (Liszt).
Bars are aligned by dynamic programming (so pickups, written-out repeats and numbering
differences do not matter); each primary bar is compared by its multiset of
(onset in bar, pitch) and, more leniently, by its pitch multiset.

Result per bar: exact (some ref agrees exactly), pitches (same notes, different rhythm notation),
variant (refs disagree with each other here too), differs (refs agree with each other but not with us).
Output: tools/library/out/verification/<id>.json and VERIFICATION_LIBRARY.md
"""
import json, os, sys
from collections import Counter, defaultdict
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LIB = os.path.join(ROOT, "App", "Moonlight", "Resources", "Library")
OUTD = os.path.join(HERE, "out", "verification")


def primary_bars(piece):
    d = json.load(open(os.path.join(LIB, piece, "piece.json")))
    by = defaultdict(list)
    for k, t, p, hand, bar, flags in d["engraved"]:
        if flags & 1 or flags & 2:      # grace / tie continuation
            continue
        by[bar].append((F(t).limit_denominator(192), p, k))
    bars = []
    for b in sorted(by):
        bars.append((b, [(t, p) for t, p, _ in by[b]], by[b]))
    return bars


class Spelled(int):
    """MIDI pitch that remembers how a reference spelled it (letter index, accidental, letter octave)."""
    def __new__(cls, midi, step=None, alter=None, octave=None):
        o = int.__new__(cls, midi); o.step, o.alter, o.octave = step, alter, octave; return o


KERN_STEPS = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}


def kern_pitch(tok):
    import re
    m = re.search(r"([a-gA-G])\1*", tok)
    if not m:
        return None
    letters = m.group(0)
    step = KERN_STEPS[letters[0].lower()]
    if letters[0].islower():
        octave = 4 + len(letters) - 1
    else:
        octave = 3 - (len(letters) - 1)
    acc = tok.count("#") - tok.count("-")
    return Spelled(12 * (octave + 1) + step + acc, "cdefgab".index(letters[0].lower()), acc, octave)


def kern_dur(tok):
    import re
    m = re.search(r"(\d+)(%(\d+))?(\.*)", tok)
    if not m:
        return F(0)
    n = int(m.group(1)); d = int(m.group(3) or 1)
    base = F(8) if n == 0 else F(4 * d, n)
    dots = len(m.group(4)); tot = base
    for i in range(dots):
        base = base / 2; tot += base
    return tot


def kern_bars(path):
    """Minimal Humdrum **kern reader: spine splits/joins, chords, ties, grace notes, bars by index."""
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    kinds = None          # list of exclusive interpretations per active spine
    t = F(0); ends = []
    bar = 0; per = defaultdict(list)
    for ln in lines:
        if not ln or ln.startswith("!"):
            continue
        f = ln.split("\t")
        if ln.startswith("**"):
            kinds = f; ends = [F(0)] * len(f); continue
        if kinds is None:
            continue
        if ln.startswith("*"):
            nk, ne = [], []
            i = 0
            while i < len(f):
                tok = f[i]
                if tok == "*^":
                    nk += [kinds[i]] * 2; ne += [ends[i]] * 2; i += 1
                elif tok == "*v":
                    j = i
                    while j < len(f) and f[j] == "*v": j += 1
                    nk.append(kinds[i]); ne.append(max(ends[i:j])); i = j
                elif tok == "*-":
                    i += 1
                else:
                    nk.append(kinds[i]); ne.append(ends[i]); i += 1
            kinds, ends = nk, ne
            continue
        if ln.startswith("="):
            if t > F(0) or any(per.values()):
                bar += 1
            continue
        # data line
        if len(f) != len(kinds):
            continue
        for i, tok in enumerate(f):
            if kinds[i] != "**kern" or tok == ".":
                continue
            durs = []
            for sub in tok.split(" "):
                if "q" in sub or "Q" in sub:
                    continue          # grace note
                d = kern_dur(sub); durs.append(d)
                if "r" in sub:
                    continue
                if "_" in sub or "]" in sub:
                    continue          # tie continuation
                p = kern_pitch(sub)
                if p is not None:
                    per[bar].append((t, p))
            if durs:
                ends[i] = t + max(durs)
        nxt = [e for e, k in zip(ends, kinds) if k == "**kern" and e > t]
        if nxt:
            t = min(nxt)
    return [(b, per[b]) for b in sorted(per)]


def dcml_bars(path):
    """DCML 'notes' TSV (ms3 extraction of the corpus's MuseScore files): one row per note, mc = measure count."""
    import csv
    per = defaultdict(list)
    for r in csv.DictReader(open(path, encoding="utf-8"), delimiter="\t"):
        if r.get("tied") in ("0", "-1"):          # tie continuation
            continue
        if F(r["duration_qb"]) == 0 or r.get("gracenote"):
            continue
        name = r["name"]; step = "CDEFGAB".index(name[0]); acc = name[1:].rstrip("-0123456789")
        alter = acc.count("#") - acc.count("b")
        # quarterbeats is empty in pieces with voltas; only the onset within the bar matters here
        off = F(r["quarterbeats"]) if r.get("quarterbeats") else int(r["mc"]) * 1000 + F(r["mc_onset"]) * 4
        per[int(r["mc"])].append((F(off).limit_denominator(192),
                                  Spelled(int(r["midi"]), step, alter, int(r["octave"]))))
    return [(i, per[i]) for i in sorted(per)]


def m21_bars(path, fmt):
    if fmt == "humdrum":
        return kern_bars(path)
    if fmt == "dcml":
        return dcml_bars(path)
    import music21 as m21
    s = m21.converter.parse(path, format=fmt)
    # measure index sequence from the first part; collect notes of all parts by measure *index*
    per = defaultdict(list)
    starts = {}
    for part in s.parts:
        ms = list(part.getElementsByClass("Measure"))
        for i, meas in enumerate(ms):
            off0 = meas.getOffsetInHierarchy(part)
            starts.setdefault(i, off0)
            for n in meas.recurse().notes:
                if n.duration.isGrace:
                    continue
                if n.tie is not None and n.tie.type in ("stop", "continue"):
                    continue
                off = F(n.getOffsetInHierarchy(part)).limit_denominator(192)
                for p in n.pitches:
                    per[i].append((off, Spelled(int(p.midi), "CDEFGAB".index(p.step), int(p.alter or 0), p.octave)))
    return [(i, per[i]) for i in sorted(per)]


def norm(notes):
    """bar contents relative to the bar's first onset."""
    if not notes:
        return Counter(), Counter()
    t0 = min(t for t, _ in notes)
    return Counter((t - t0, p) for t, p in notes), Counter(p for _, p in notes)


def sim(a, b):
    pa, pb = a[1], b[1]
    if not pa and not pb:
        return 1.0
    inter = sum((pa & pb).values()); union = sum((pa | pb).values())
    return inter / union if union else 0


def align(A, B):
    """Needleman–Wunsch over bars; returns list of (i, j) matched pairs."""
    n, m = len(A), len(B)
    gap = -0.35
    S = [[0.0] * (m + 1) for _ in range(n + 1)]
    T = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(1, n + 1): S[i][0] = i * gap; T[i][0] = 1
    for j in range(1, m + 1): S[0][j] = j * gap; T[0][j] = 2
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            d = S[i - 1][j - 1] + (sim(A[i - 1], B[j - 1]) * 2 - 1)
            u = S[i - 1][j] + gap; l = S[i][j - 1] + gap
            S[i][j], T[i][j] = max((d, 0), (u, 1), (l, 2))
    i, j, pairs = n, m, []
    while i > 0 or j > 0:
        t = T[i][j]
        if i > 0 and j > 0 and t == 0: pairs.append((i - 1, j - 1)); i -= 1; j -= 1
        elif i > 0 and (j == 0 or t == 1): i -= 1
        else: j -= 1
    return pairs[::-1]


def verify(piece, refs):
    P = primary_bars(piece)
    Pk = {b: ks for b, _, ks in P}
    P = [(b, n) for b, n, _ in P]
    Pn = [norm(n) for _, n in P]
    proposals = defaultdict(list)     # k -> [(ref name, Spelled)]
    blocked = set()                   # k confirmed exactly by some ref
    results = {b: {"bar": b, "refs": {}} for b, _ in P}
    ref_norms = {}
    coverage = {}
    for r in refs:
        path = os.path.join(HERE, "refs", r["path"])
        R = m21_bars(path, r["format"])
        if r.get("rebar"):
            # unbarred reference (e.g. Satie without bar lines): cut its notes at our bar starts
            starts = [(min(t for t, _ in n), b) for b, n in P if n]
            allr = sorted((t, p) for _, n in R for t, p in n)
            per = defaultdict(list)
            for t, p in allr:
                k = max([i for i, (s0, _) in enumerate(starts) if s0 <= t] or [0])
                per[k].append((t, p))
            R = [(i, per[i]) for i in sorted(per)]
        Rn = [norm(n) for _, n in R]
        pairs = align(Pn, Rn)
        ref_norms[r["name"]] = {}
        # completeness: how many of the reference's notes appear in our aligned bars (±1)?
        al = dict(pairs); tot = sum(sum(x[1].values()) for x in Rn); found = 0
        inv = {j: i for i, j in pairs}
        for j, x in enumerate(Rn):
            if j in inv:
                i = inv[j]; pool = Counter()
                for ii in (i - 1, i, i + 1):
                    if 0 <= ii < len(Pn): pool |= Pn[ii][1]
                found += sum((x[1] & pool).values())
        coverage[r["name"]] = round(found / max(1, tot), 4)
        for i, j in pairs:
            b = P[i][0]
            # note-level correction proposals: same onset in bar, pitch off by <=2 semitones or an octave
            ours = Pk[b]; theirs = R[j][1]
            if ours and theirs and sim(Pn[i], Rn[j]) >= 0.75:
                t0a = min(t for t, _, _ in ours); t0b = min(t for t, _ in theirs)
                tb = Counter((t - t0b, int(p)) for t, p in theirs)
                ta = Counter((t - t0a, p) for t, p, _ in ours)
                for t, p, k in ours:
                    if tb[(t - t0a, p)] > 0:
                        blocked.add(k); continue
                    cands = [q for (tt, q) in theirs if tt - t0b == t - t0a and ta[(t - t0a, int(q))] == 0
                             and 0 < abs(int(q) - p) <= 2]
                    if len(cands) == 1:
                        proposals[k].append((r["name"], cands[0]))
            exact = Pn[i][0] == Rn[j][0]
            pitches = Pn[i][1] == Rn[j][1]
            results[b]["refs"][r["name"]] = "exact" if exact else "pitches" if pitches else "differs"
            ref_norms[r["name"]][b] = Rn[j]
    # note level: is each of our notes (pitch) present in the aligned ref bar or its neighbours, in any ref?
    unconfirmed = {}
    bars_idx = [b for b, _ in P]
    for i, (b, notes) in enumerate(P):
        ours = Counter(p for _, p in notes)
        best = None
        for name, rn in ref_norms.items():
            pool = Counter()
            for bb in bars_idx[max(0, i - 1): i + 2]:
                if bb in rn:
                    pool |= rn[bb][1]
            miss = ours - pool
            if best is None or sum(miss.values()) < sum(best.values()):
                best = miss
        unconfirmed[b] = best if best is not None else ours
    n_notes = sum(len(n) for _, n in P)
    n_unc = sum(sum(c.values()) for c in unconfirmed.values())
    # classify
    summary = Counter()
    summary["notes"] = n_notes; summary["unconfirmedNotes"] = n_unc
    summary["refCoverage"] = max(coverage.values()) if coverage else 0
    detail = []
    for b, _ in P:
        rr = results[b]["refs"]
        if any(v == "exact" for v in rr.values()):
            st = "exact"
        elif any(v == "pitches" for v in rr.values()):
            st = "pitches"
        elif not rr:
            st = "unaligned"
        else:
            # do the references agree with each other here?
            names = [n for n in rr if b in ref_norms[n]]
            pcs = [ref_norms[n][b][1] for n in names]
            agree = len(pcs) >= 2 and all(pc == pcs[0] for pc in pcs[1:])
            st = "differs" if agree or len(pcs) == 1 else "variant"
        results[b]["status"] = st
        summary[st] += 1
        if st in ("differs", "unaligned", "variant"):
            i = [x for x, _ in P].index(b)
            ours = Pn[i][1]
            diffs = {}
            for n in rr:
                if b in ref_norms[n]:
                    theirs = ref_norms[n][b][1]
                    diffs[n] = {"onlyOurs": sorted((ours - theirs).elements()), "onlyRef": sorted((theirs - ours).elements())}
            detail.append({"bar": b, "status": st, "diff": diffs, "unconfirmed": sorted(unconfirmed[b].elements())})
    corrections = []
    nrefs = len(refs)
    for b, notes in P:
        for t, p, k in Pk[b]:
            if k in blocked or k not in proposals:
                continue
            props = proposals[k]
            targets = {int(q) for _, q in props}
            if len(targets) != 1:
                continue
            q = props[0][1]
            if q.step is None:
                continue
            corrections.append({"k": k, "bar": b, "from": p, "to": int(q), "octave": q.octave - 4, "step": q.step,
                                "alter": q.alter / 2, "refs": [n for n, _ in props], "agree": len(props), "of": nrefs})
    return summary, detail, corrections


def main():
    cfg = json.load(open(os.path.join(HERE, "refs.json")))
    want = set(sys.argv[1:])
    os.makedirs(OUTD, exist_ok=True)
    for pid, refs in cfg.items():
        if want and pid not in want:
            continue
        summary, detail, corrections = verify(pid, refs)
        total = sum(v for k, v in summary.items() if k not in ("notes", "unconfirmedNotes", "refCoverage"))
        ok = summary["exact"] + summary["pitches"]
        json.dump({"piece": pid, "summary": summary, "detail": detail, "proposedCorrections": corrections},
                  open(os.path.join(OUTD, pid + ".json"), "w"), indent=1)
        print(f"{pid}: bars {total}  exact {summary['exact']}  pitches {summary['pitches']}  variant {summary['variant']}  "
              f"differs {summary['differs']}  unaligned {summary['unaligned']}  -> {ok/total:.3f}  "
              f"refCoverage {summary['refCoverage']}  notes confirmed {1 - summary['unconfirmedNotes']/max(1, summary['notes']):.4f} ({summary['unconfirmedNotes']} of {summary['notes']} unconfirmed)")


if __name__ == "__main__":
    main()
