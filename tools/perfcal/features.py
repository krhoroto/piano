"""Score features for the performance model (tools/perfcal).

One representation for both sides, so the model sees the same thing in training and in the app's library:

    S = {"notes":   [(q, dur, pitch, hand, flags)],   # performance order (repeats unfolded), quarters
         "meters":  [(q, num, den)],
         "bars":    [q, ...],                         # bar starts
         "slurs":   [(q1, q2, hand)],
         "dyn":     [(q, level)],                     # pp=-2 p=-1 mp=-.5 mf=.5 f=1 ff=2 ...
         "hairpins":[(q1, q2, +1|-1)],
         "agogic":  [(q, kind)],                      # rit | accel | atempo | tempo | fermata
         "era":     0 baroque, 1 classical, 2 romantic, 3 modern}

Features are computed per onset group (all notes struck at one score position) and per note.
"""
import numpy as np

DYN = {"ppp": -3, "pp": -2, "p": -1, "mp": -0.5, "mf": 0.5, "f": 1, "ff": 2, "fff": 3}
ERA = {"Bach": 0, "Haydn": 1, "Mozart": 1, "Beethoven": 1, "Schubert": 2, "Chopin": 2, "Schumann": 2,
       "Liszt": 2, "Brahms": 2, "Glinka": 2, "Balakirev": 2, "Rachmaninoff": 2, "Scriabin": 2,
       "Debussy": 3, "Ravel": 3, "Prokofiev": 3,
       "바흐": 0, "모차르트": 1, "베토벤": 1, "슈베르트": 2, "쇼팽": 2, "슈만": 2, "리스트": 2, "브람스": 2,
       "라흐마니노프": 2, "드뷔시": 3, "사티": 3, "조플린": 3}
FERMATA, ACCENT, STACC, MARC = 32, 8, 4, 128

GROUP_FEATURES = [
    "era", "num", "den", "barlen", "pos", "posfrac", "isdown", "onbeat", "beatphase", "barmod2", "barmod4",
    "ioi_next", "ioi_prev", "ioi_ratio", "ioi_local", "dur_max", "n", "nR", "nL",
    "top", "bass", "top_int_prev", "top_int_next", "top_rel", "peak", "trough", "rest_after", "density",
    "in_slur", "slur_pos", "slur_len", "slur_to_end", "slur_from_start", "slur_end", "slur_start",
    "dyn", "hair", "hair_pos", "accent", "stacc",
    "rit_since", "accel_since", "ferm", "ferm_next", "ferm_prev", "end_dist", "start_dist", "sec_since", "sec_to",
]
NOTE_FEATURES = GROUP_FEATURES + ["n_hand", "n_is_top", "n_is_bass", "n_rank", "n_from_bass", "n_below_top",
                                  "n_dur", "n_melody", "n_accent", "n_stacc", "n_pitch"]


def _l2(x):
    return np.log2(np.maximum(x, 1e-3))


def groups(S):
    """Onset groups. Returns (gq, members) where members[i] = indices of notes at gq[i]."""
    q = np.array([n[0] for n in S["notes"]], float)
    order = np.argsort(q, kind="stable")
    gq, members = [], []
    for i in order:
        r = round(q[i], 3)
        if gq and abs(gq[-1] - r) < 1e-3:
            members[-1].append(i)
        else:
            gq.append(r); members.append([i])
    return np.array(gq), members


def featurize(S):
    notes = S["notes"]
    q = np.array([n[0] for n in notes], float); dur = np.array([n[1] for n in notes], float)
    pit = np.array([n[2] for n in notes], float); hand = np.array([n[3] for n in notes], int)
    flags = np.array([n[4] for n in notes], int)
    gq, mem = groups(S)
    G = len(gq)
    F = {k: np.zeros(G) for k in GROUP_FEATURES}
    F["era"][:] = S.get("era", 2)
    # meter / bar
    meters = sorted(S["meters"]) or [(0.0, 4, 4)]
    mq = np.array([m[0] for m in meters])
    bars = np.array(sorted(S["bars"])) if len(S["bars"]) else np.array([0.0])
    for i, x in enumerate(gq):
        m = meters[max(0, np.searchsorted(mq, x + 1e-6) - 1)]
        num, den = m[1], m[2]
        barlen = num * 4.0 / den
        bi = max(0, np.searchsorted(bars, x + 1e-6) - 1)
        b0 = bars[bi]
        pos = x - b0
        beat = 4.0 / den * (3 if (den == 8 and num % 3 == 0 and num > 3) else 1)   # compound meters: dotted beat
        F["num"][i] = num; F["den"][i] = den; F["barlen"][i] = barlen
        F["pos"][i] = pos; F["posfrac"][i] = pos / barlen if barlen else 0
        F["isdown"][i] = abs(pos) < 1e-3
        ph = (pos / beat) % 1.0
        F["onbeat"][i] = ph < 1e-3 or ph > 1 - 1e-3
        F["beatphase"][i] = ph
        F["barmod2"][i] = bi % 2; F["barmod4"][i] = bi % 4
    ioi = np.diff(gq); ioi_next = np.r_[ioi, ioi[-1] if len(ioi) else 1]; ioi_prev = np.r_[ioi[0] if len(ioi) else 1, ioi]
    F["ioi_next"] = _l2(ioi_next); F["ioi_prev"] = _l2(ioi_prev); F["ioi_ratio"] = F["ioi_next"] - F["ioi_prev"]
    for i in range(G):
        lo, hi = max(0, i - 8), min(G - 1, i + 8)
        F["ioi_local"][i] = np.median(F["ioi_next"][lo:hi + 1])
    top = np.zeros(G); bass = np.zeros(G)
    for i, mm in enumerate(mem):
        mm = np.array(mm)
        F["dur_max"][i] = _l2(dur[mm].max())
        F["n"][i] = len(mm); F["nR"][i] = (hand[mm] == 0).sum(); F["nL"][i] = (hand[mm] == 1).sum()
        top[i] = pit[mm].max(); bass[i] = pit[mm].min()
        F["accent"][i] = bool((flags[mm] & (ACCENT | MARC)).any())
        F["stacc"][i] = bool((flags[mm] & STACC).any())
        F["ferm"][i] = bool((flags[mm] & FERMATA).any())
        end = (gq[i] + dur[mm]).max()
        nxt = gq[i + 1] if i + 1 < G else end
        F["rest_after"][i] = max(0.0, nxt - end)
    # the melody line: top of the right hand where present
    F["top"] = top; F["bass"] = bass
    F["top_int_prev"] = np.r_[0, np.diff(top)]; F["top_int_next"] = np.r_[np.diff(top), 0]
    for i in range(G):
        lo, hi = max(0, i - 12), min(G, i + 13)
        F["top_rel"][i] = top[i] - top[lo:hi].mean()
        l3, h3 = max(0, i - 3), min(G, i + 4)
        F["peak"][i] = top[i] >= top[l3:h3].max() and top[i] > top[l3:h3].min()
        F["trough"][i] = top[i] <= top[l3:h3].min() and top[i] < top[l3:h3].max()
        win = (q >= gq[i] - 4) & (q < gq[i] + 4)
        F["density"][i] = win.sum() / 8.0
    # slurs (prefer right-hand slurs; longest containing one = phrase)
    F["slur_pos"][:] = -1; F["slur_to_end"][:] = 8; F["slur_from_start"][:] = 8
    sl = sorted(S["slurs"], key=lambda s: (s[0], -(s[1] - s[0])))
    for i, x in enumerate(gq):
        best = None
        for s in sl:
            if s[0] - 1e-3 <= x <= s[1] + 1e-3 and s[1] - s[0] > 0:
                if best is None or (s[2] == 0 and best[2] != 0) or (s[2] == best[2] and s[1] - s[0] > best[1] - best[0]):
                    best = s
            if s[0] > x + 1e-3:
                break
        if best:
            L = best[1] - best[0]
            F["in_slur"][i] = 1; F["slur_len"][i] = _l2(L); F["slur_pos"][i] = (x - best[0]) / L
            F["slur_to_end"][i] = min(8, best[1] - x); F["slur_from_start"][i] = min(8, x - best[0])
            F["slur_start"][i] = abs(x - best[0]) < 1e-3
    # last group of a slur
    for s in sl:
        idx = np.where((gq >= s[0] - 1e-3) & (gq <= s[1] + 1e-3))[0]
        if len(idx): F["slur_end"][idx[-1]] = 1
    # dynamics and hairpins
    dyn = sorted(S["dyn"])
    dq = np.array([d[0] for d in dyn]) if dyn else np.array([])
    for i, x in enumerate(gq):
        k = np.searchsorted(dq, x + 1e-6) - 1
        F["dyn"][i] = dyn[k][1] if k >= 0 else 0
        for h in S["hairpins"]:
            if h[0] - 1e-3 <= x <= h[1] + 1e-3 and h[1] > h[0]:
                F["hair"][i] = h[2]; F["hair_pos"][i] = (x - h[0]) / (h[1] - h[0])
    # agogic context
    ag = sorted(S["agogic"])
    F["rit_since"][:] = -1; F["accel_since"][:] = -1; F["ferm_next"][:] = 8; F["ferm_prev"][:] = 8
    F["sec_since"][:] = 32; F["sec_to"][:] = 32
    fermq = [gq[i] for i in range(G) if F["ferm"][i]] + [a[0] for a in ag if a[1] == "fermata"]
    fermq = np.array(sorted(fermq)) if fermq else np.array([])
    secq = np.array(sorted([a[0] for a in ag if a[1] in ("tempo", "atempo")] + [m[0] for m in meters]))
    for i, x in enumerate(gq):
        state = None
        for a in ag:
            if a[0] > x + 1e-3: break
            if a[1] in ("rit", "accel"): state = (a[1], a[0])
            elif a[1] in ("atempo", "tempo"): state = None
        if state and x - state[1] <= 32:
            F["rit_since" if state[0] == "rit" else "accel_since"][i] = x - state[1]
        if len(fermq):
            nx = fermq[fermq >= x - 1e-3]; pv = fermq[fermq < x - 1e-3]
            if len(nx): F["ferm_next"][i] = min(8, nx[0] - x)
            if len(pv): F["ferm_prev"][i] = min(8, x - pv[-1])
        pv = secq[secq <= x + 1e-3]; nx = secq[secq > x + 1e-3]
        if len(pv): F["sec_since"][i] = min(32, x - pv[-1])
        if len(nx): F["sec_to"][i] = min(32, nx[0] - x)
    endq = (q + dur).max()
    F["end_dist"] = np.minimum(32, endq - gq); F["start_dist"] = np.minimum(16, gq - gq[0])
    Xg = np.stack([F[k] for k in GROUP_FEATURES], 1).astype(np.float32)
    # notes
    gi = np.zeros(len(q), int)
    for i, mm in enumerate(mem):
        for j in mm: gi[j] = i
    rank = np.zeros(len(q))
    for i, mm in enumerate(mem):
        ps = sorted(mm, key=lambda j: -pit[j])
        for r, j in enumerate(ps): rank[j] = r
    # melody: top note of the right hand in its group, and the highest right-hand note still sounding
    rtop = {}
    for i, mm in enumerate(mem):
        rr = [j for j in mm if hand[j] == 0]
        if rr: rtop[i] = max(rr, key=lambda j: pit[j])
    melody = np.zeros(len(q))
    for i, j in rtop.items(): melody[j] = 1
    N = {
        "n_hand": hand.astype(float), "n_is_top": (pit == top[gi]).astype(float), "n_is_bass": (pit == bass[gi]).astype(float),
        "n_rank": rank, "n_from_bass": pit - bass[gi], "n_below_top": top[gi] - pit, "n_dur": _l2(dur),
        "n_melody": melody, "n_accent": ((flags & (ACCENT | MARC)) != 0).astype(float),
        "n_stacc": ((flags & STACC) != 0).astype(float), "n_pitch": pit,
    }
    Xn = np.concatenate([Xg[gi], np.stack([N[k] for k in NOTE_FEATURES[len(GROUP_FEATURES):]], 1)], 1).astype(np.float32)
    return gq, mem, gi, Xg, Xn


def neutral_agogic(Xg):
    """The same features with rit./accel./fermata context removed: the app adds those from the printed
    words itself, so the model must not slow down for them a second time."""
    X = Xg.copy()
    for k, v in (("rit_since", -1), ("accel_since", -1), ("ferm", 0), ("ferm_next", 8), ("ferm_prev", 8)):
        X[:, GROUP_FEATURES.index(k)] = v
    return X
