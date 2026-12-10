"""Suggested fingering for every note (build time).

The edition (Berners/Winterberger via Mutopia) prints fingering for only part of the
notes (12-55% depending on movement and hand). The app needs a finger for each key it
shows, so the gaps are filled by a dynamic-programming search that:

  * keeps every printed edition finger as a hard constraint (never overridden),
  * tracks notes still held down (e.g. the 1st-movement melody over the triplets), so a
    held finger is not reused and finger order stays consistent with pitch order,
  * scores transitions with the finger-pair stretch table and rules of Parncutt et al. (1997),
    "An ergonomic model of keyboard fingering for melodic fragments" (Music Perception 14),
    simplified: comfortable/practical span limits, relaxed span, weak fingers, thumb on black,
    same finger on different keys; costs are relaxed across rests.

Output is labelled "auto" in the asset (fingerProvenance) and shown in the app as a
suggestion, distinct from edition fingering. Agreement with held-out edition fingers is
reported by `python fingering.py --evaluate` (see docs/VERIFICATION_REPORT.md).
"""
from __future__ import annotations

import itertools
from fractions import Fraction as F

# (MinPrac, MinComf, MinRel, MaxRel, MaxComf, MaxPrac) in semitones, right hand, lower finger first
PAIRS = {
    (1, 2): (-5, -3, 1, 5, 8, 10), (1, 3): (-4, -2, 3, 7, 10, 12), (1, 4): (-3, -1, 5, 9, 12, 14),
    (1, 5): (-1, 1, 7, 10, 13, 15), (2, 3): (1, 1, 1, 2, 3, 5), (2, 4): (1, 1, 3, 4, 5, 7),
    (2, 5): (2, 2, 5, 6, 8, 10), (3, 4): (1, 1, 1, 2, 2, 4), (3, 5): (1, 1, 3, 4, 5, 7),
    (4, 5): (1, 1, 1, 2, 3, 5),
}
BLACK = {1, 3, 6, 8, 10}
BEAM = 80


def is_black(p):
    return p % 12 in BLACK


def span_cost(f1, p1, f2, p2, chord=False, shift=False):
    """Cost of fingers f1 on p1 and f2 on p2 (transformed pitch space, RH rules).
    shift: moving a chord shape (octaves, sixths …), where the same finger on the next key is normal."""
    if f1 == f2:
        return 0.0 if p1 == p2 else (W["same_chord"] if shift else W["same"]) + abs(p2 - p1)
    if f1 > f2:
        f1, p1, f2, p2 = f2, p2, f1, p1
    d = p2 - p1
    mn_prac, mn_comf, mn_rel, mx_rel, mx_comf, mx_prac = PAIRS[(f1, f2)]
    c = 0.0
    if d > mx_comf: c += 2 * (d - mx_comf)
    if d < mn_comf: c += 2 * (mn_comf - d)
    if not chord:
        if d > mx_rel: c += d - mx_rel
        if d < mn_rel: c += (mn_rel - d) * (1 if f1 == 1 else 2)
    if d > mx_prac or d < mn_prac: c += 20
    if chord and d > mx_comf: c += 10   # held together: beyond a comfortable span (e.g. an octave with 1-3)
    return c


def static_cost(assign, real_pitch):
    """Per-note cost: weak fingers, thumb / little finger on black keys."""
    c = 0.0
    for (tp, f) in assign:
        p = real_pitch[tp]
        if f in (4, 5): c += W["weak"]
        if f == 1 and is_black(p): c += W["thumb_black"]
        if f == 5 and is_black(p): c += W["five_black"]
    return c


def events_for_hand(notes):
    """Group one hand's struck notes by onset → list of (onset, [note dicts])."""
    by = {}
    for n in notes:
        by.setdefault(F(n["onset"]), []).append(n)
    return sorted(by.items())


# cost weights; tuned by random search on held-out edition fingers (all 3 movements, 2/3-fold):
# v1: 60% (Mvt I 60, II 67, III 58) → v2: 73% (I 70, II 70, III 76); see docs/FINGERING_REPORT.md
W = dict(weak=0.2, thumb_black=2.0, relax=0.2, chord=1.0, three=0.2, five_black=0.3, release=1.0, same=30.0, same_chord=8.0)


def solve_hand(notes, hand, hints=None, subs=None):
    """notes: struck (non-grace, non-tie-continuation) notes of one hand. Returns {note id: finger}.
    hints: {note id: (finger, weight)} soft preferences (same figure fingered in the edition elsewhere).
    subs: {note id: finger} printed finger change on a held key ("5-4"): struck with the fixed finger,
    then held by this one."""
    hints = hints or {}
    subs = subs or {}
    sign = 1 if hand == "R" else -1
    evs = events_for_hand(notes)
    # state: held notes (tpitch, finger, end), the last struck group and the one before (3-note rule)
    beam = {((), (), ()): (0.0, None, (), (), ())}
    history = []
    for onset, ns in evs:
        uniq = {}
        for n in ns:
            uniq.setdefault(n["pitch"], []).append(n)
        pitches = sorted(uniq)
        tps = sorted(sign * p for p in pitches)
        real = {sign * p: p for p in pitches}
        end = {sign * p: max(F(n["onset"]) + F(n["duration"]) for n in uniq[p]) for p in pitches}
        fixed, soft, sub = {}, {}, {}
        for p in pitches:
            fs = [n["finger"] for n in uniq[p] if n.get("finger")]
            if fs: fixed[sign * p] = fs[0]
            hs = [hints[n["id"]] for n in uniq[p] if n["id"] in hints]
            if hs: soft[sign * p] = hs[0]
            ss = [subs[n["id"]] for n in uniq[p] if n["id"] in subs]
            if ss: sub[sign * p] = ss[0]
        new_beam = {}
        for key, (cost, _, struck_prev, held_prev, struck_prev2) in beam.items():
            held_keep = tuple(h for h in held_prev if h[2] > onset and h[0] not in end)
            cands = []
            # keep the held keys down, or let go of them (the pedal carries them) at a small cost
            for held, release in ((held_keep, 0.0), ((), W["release"])):
                if release and not held_keep:
                    break
                used = {h[1] for h in held}
                free = [f for f in range(1, 6) if f not in used]
                for combo in itertools.combinations(free, len(tps)):
                    assign = list(zip(tps, combo))   # ascending pitch ↔ ascending finger (RH space)
                    if any(fixed.get(tp, f) != f for tp, f in assign):
                        continue
                    allnotes = sorted([(h[0], h[1]) for h in held] + assign)
                    if any(allnotes[i][1] >= allnotes[i + 1][1] for i in range(len(allnotes) - 1)
                           if allnotes[i][0] != allnotes[i + 1][0]):
                        continue   # finger order must follow pitch order (no crossing while holding)
                    cands.append((held, assign, allnotes, release))
            for held, assign, allnotes, release in cands:
                c = cost + release + static_cost(assign, real)
                for tp, f in assign:
                    if tp in soft and soft[tp][0] != f: c += soft[tp][1]
                for i in range(len(allnotes) - 1):
                    c += span_cost(allnotes[i][1], allnotes[i][0], allnotes[i + 1][1], allnotes[i + 1][0], chord=True) * W["chord"]
                if struck_prev:
                    gap = onset - max(s[2] for s in struck_prev)
                    relax = W["relax"] if gap > 0 else 1.0
                    a_lo, a_hi = struck_prev[0], struck_prev[-1]
                    b_lo, b_hi = assign[0], assign[-1]
                    shift = len(struck_prev) > 1 and len(assign) > 1
                    t = span_cost(a_lo[1], a_lo[0], b_lo[1], b_lo[0], shift=shift)
                    if len(struck_prev) > 1 or len(assign) > 1:
                        t = (t + span_cost(a_hi[1], a_hi[0], b_hi[1], b_hi[0], shift=shift)) / 2
                    c += t * relax
                    if W["three"] and struck_prev2 and len(struck_prev2) == 1 and len(assign) == 1 and len(struck_prev) == 1:
                        c += W["three"] * relax * span_cost(struck_prev2[0][1], struck_prev2[0][0], assign[0][1], assign[0][0])
                struck = tuple((tp, f, end[tp]) for tp, f in assign)
                held_now = tuple((tp, sub.get(tp, f), e) for tp, f, e in struck)
                new_held = tuple(sorted(held + held_now))
                k2 = (new_held, struck, struck_prev)
                if k2 not in new_beam or new_beam[k2][0] > c:
                    new_beam[k2] = (c, key, struck, new_held, struck_prev)
        if not new_beam:   # constraint conflict (e.g. edition finger impossible with held notes): restart
            new_beam = {((), (), ()): (0.0, None, (), (), ())}
        best = sorted(new_beam.items(), key=lambda kv: kv[1][0])[:BEAM]
        beam = dict(best)
        history.append((onset, uniq, sign, beam))
    # backtrack
    out = {}
    key = min(beam, key=lambda k: beam[k][0]) if beam else None
    for onset, uniq, sg, b in reversed(history):
        if key not in b:
            key = min(b, key=lambda k: b[k][0])
        cost, back, struck, held, _ = b[key]
        for tp, f, _ in struck:
            for n in uniq[sg * tp]:
                out[n["id"]] = f
        key = back
    return out


def hand_of(n):
    return n["hand"] or n.get("_hand") or ("R" if n["staff"] == "up" else "L")


def infer_cross_staff_hands(notes):
    """Notes the edition moves to the other staff without saying which hand (hand None) are played by
    the hand whose part they are written in (e.g. Moonlight I triplets dipping into the bass staff are
    still right hand). The part = the music variable in the source file: take the hand of the note
    written nearest to it in the source (same file, by line)."""
    import bisect
    known = sorted((int(n["source"].split(":")[1]), n["hand"]) for n in notes
                   if n["hand"] and n.get("source", "").count(":") >= 2)
    lines = [k[0] for k in known]
    for n in notes:
        if n["hand"] or not known:
            continue
        ln = int(n["source"].split(":")[1])
        i = bisect.bisect_left(lines, ln)
        cand = [known[j] for j in (i - 1, i) if 0 <= j < len(known)]
        n["_hand"] = min(cand, key=lambda k: abs(k[0] - ln))[1]


def normalize_chord_fingers(notes):
    """A digit written after a whole chord (<a c>-5) reaches every note of it in the parser.
    Keep it only where it is unambiguous: 5 → outer note, 1 → thumb-side note; on a two-note chord
    (mostly octaves) a 3 or 4 also belongs to the outer note (the thumb takes the other one, as
    editions leave it unprinted); otherwise drop 2–4."""
    groups = {}
    for n in notes:
        if n.get("finger") and not n["grace"]:
            groups.setdefault((hand_of(n), n["onset"], n["finger"]), []).append(n)
    fixed = 0
    for (hand, _, f), ns in groups.items():
        if len({n["pitch"] for n in ns}) < 2:
            continue
        ns.sort(key=lambda n: n["pitch"])
        keep = None
        if f == 5: keep = ns[-1] if hand == "R" else ns[0]
        if f == 1: keep = ns[0] if hand == "R" else ns[-1]
        if f in (3, 4) and len(ns) == 2: keep = ns[-1] if hand == "R" else ns[0]
        for n in ns:
            if n is not keep:
                n["finger"] = None
                n["fingerProvenance"] = None if not n.get("fingerText") else n["fingerProvenance"]
                fixed += 1
    return fixed


def hand_notes(notes, hand):
    return [n for n in notes if not n["grace"] and not n["tieContinuation"] and hand_of(n) == hand]


def substitutions(notes):
    """Printed finger change on a held key ("5-4" or a stacked "5 / 4"): the key is struck with the
    first finger and held by the second. → {note id: holding finger}; sets finger = striking finger."""
    subs = {}
    for n in notes:
        t = n.get("fingerText") or ""
        if len(t) == 3 and t[0].isdigit() and t[1] == "-" and t[2].isdigit():
            n["finger"] = int(t[0])
            n["fingerProvenance"] = n.get("fingerProvenance") or "edition"
            subs[n["id"]] = int(t[2])
    return subs


def simile_hints(hn, window=2):
    """Editions print a fingering once and expect it to be kept where the same figure returns.
    For each note without a printed finger, find printed notes in the same context — same key
    (level 0) or same key colour (1) with the same intervals to the neighbouring two note groups
    on each side, or (2) just the next/previous group — and take the nearest one's finger.
    Held-out check on the Moonlight edition fingers: level 0/1 agree ~78%, level 2 ~57%.
    → {note id: (finger, level)}"""
    evs = events_for_hand(hn)
    idx, keys = {}, {}
    for i, (_, grp) in enumerate(evs):
        for n in grp:
            p = n["pitch"]
            prev = tuple(tuple(sorted(x["pitch"] - p for x in evs[j][1])) for j in range(max(0, i - window), i))
            nxt = tuple(tuple(sorted(x["pitch"] - p for x in evs[j][1])) for j in range(i + 1, min(len(evs), i + 1 + window)))
            chord = tuple(sorted(x["pitch"] - p for x in grp))
            b = is_black(p)
            idx[n["id"]] = i
            keys[n["id"]] = [(p, prev, chord, nxt), (b, prev, chord, nxt), (b, prev[-1:], chord, nxt[:1])]
    lib = [{}, {}, {}]
    for n in hn:
        if n.get("finger"):
            for lv, k in enumerate(keys[n["id"]]):
                lib[lv].setdefault(k, []).append((idx[n["id"]], n["finger"]))
    out = {}
    for n in hn:
        if n.get("finger"):
            continue
        for lv, k in enumerate(keys[n["id"]]):
            c = lib[lv].get(k)
            if c:
                i = idx[n["id"]]
                out[n["id"]] = (min(c, key=lambda x: (abs(x[0] - i), x[0] > i))[1], lv)
                break
    return out


HINT_W = (12.0, 12.0, 3.0)   # soft-constraint weight per simile level (tuned on held-out edition fingers)


def assign(notes, extra=None):
    """notes: asset note dicts. Adds finger and provenance in place:
    edition (printed) > consensus (extra: {note id: (finger, provenance)}, e.g. other scores agree)
    > auto (DP, steered toward the edition's fingering of the same figure elsewhere)."""
    infer_cross_staff_hands(notes)
    normalize_chord_fingers(notes)
    subs = substitutions(notes)
    extra = extra or {}
    stats = {}
    for hand in ("R", "L"):
        hn = hand_notes(notes, hand)
        for n in hn:
            if n.get("finger") is None and n["id"] in extra:
                n["finger"], n["fingerProvenance"] = extra[n["id"]]
        hints = {i: (f, HINT_W[lv]) for i, (f, lv) in simile_hints(hn).items()}
        sol = solve_hand(hn, hand, hints, subs)
        st = {"notes": len(hn), "edition": 0, "consensus": 0, "simile": 0, "auto": 0}
        for n in hn:
            pv = n.get("fingerProvenance") or ""
            if n.get("finger") is not None:
                st["edition" if pv.startswith("edition") else "consensus"] += 1
            elif n["id"] in sol:
                n["finger"] = sol[n["id"]]
                h = hints.get(n["id"])
                if h and h[0] == n["finger"] and h[1] >= HINT_W[1]:
                    n["fingerProvenance"] = "auto:simile (same figure fingered in the edition)"
                    st["simile"] += 1
                else:
                    n["fingerProvenance"] = "auto:parncutt-dp-v2"
                    st["auto"] += 1
        stats[hand] = st
    for n in notes:
        n.pop("_hand", None)
    return stats


def evaluate(notes, folds=(2, 3)):
    """Hide edition fingers (k-fold: every k-th, each offset), solve the rest the way assign() does
    (simile hints from the visible edition fingers only) and count agreement on the hidden ones."""
    import copy
    base = copy.deepcopy(notes)
    for n in base:
        if not (n.get("fingerProvenance") or "").startswith("edition"):
            n["finger"] = None
    infer_cross_staff_hands(base)
    normalize_chord_fingers(base)
    agree = total = 0
    for k in folds:
        for off in range(k):
            ns = copy.deepcopy(base)
            subs = substitutions(ns)
            hidden, c = {}, 0
            for n in ns:
                if n.get("finger") and not n["grace"] and not n["tieContinuation"]:
                    c += 1
                    if c % k == off:
                        hidden[n["id"]] = n["finger"]; n["finger"] = None
            for hand in ("R", "L"):
                hn = hand_notes(ns, hand)
                hints = {i: (f, HINT_W[lv]) for i, (f, lv) in simile_hints(hn).items()}
                sol = solve_hand(hn, hand, hints, {i: f for i, f in subs.items() if i not in hidden})
                for i, f in hidden.items():
                    if i in sol:
                        total += 1; agree += sol[i] == f
    return agree, total


if __name__ == "__main__":
    import json, sys
    for p in sys.argv[1:]:
        a = json.load(open(p))
        g, t = evaluate(a["notes"])
        print(p, f"held-out edition fingers reproduced: {g}/{t} = {g / max(t, 1):.0%}")
