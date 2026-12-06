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
W_WEAK, W_THUMB_BLACK, W_RELAX, W_CHORD = 0.5, 1.0, 0.35, 0.5


def is_black(p):
    return p % 12 in BLACK


def span_cost(f1, p1, f2, p2, chord=False):
    """Cost of fingers f1 on p1 and f2 on p2 (transformed pitch space, RH rules)."""
    if f1 == f2:
        return 0.0 if p1 == p2 else 8.0 + abs(p2 - p1)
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
    return c


def static_cost(assign, real_pitch):
    """Per-note cost: weak fingers, thumb / little finger on black keys."""
    c = 0.0
    for (tp, f) in assign:
        p = real_pitch[tp]
        if f in (4, 5): c += W_WEAK
        if f == 1 and is_black(p): c += W_THUMB_BLACK
        if f == 5 and is_black(p): c += 0.3
    return c


def events_for_hand(notes):
    """Group one hand's struck notes by onset → list of (onset, [note dicts])."""
    by = {}
    for n in notes:
        by.setdefault(F(n["onset"]), []).append(n)
    return sorted(by.items())


def solve_hand(notes, hand):
    """notes: struck (non-grace, non-tie-continuation) notes of one hand. Returns {note id: finger}."""
    sign = 1 if hand == "R" else -1
    evs = events_for_hand(notes)
    # state: tuple of (tpitch, finger, end) currently held, plus the just-struck subset for transitions
    beam = {(): (0.0, None, (), ())}   # key: held tuple -> (cost, back-pointer, struck, held)
    history = []
    for onset, ns in evs:
        uniq = {}
        for n in ns:
            uniq.setdefault(n["pitch"], []).append(n)
        pitches = sorted(uniq)
        tps = sorted(sign * p for p in pitches)
        real = {sign * p: p for p in pitches}
        end = {sign * p: max(F(n["onset"]) + F(n["duration"]) for n in uniq[p]) for p in pitches}
        fixed = {}
        for p in pitches:
            fs = [n["finger"] for n in uniq[p] if n.get("finger")]
            if fs: fixed[sign * p] = fs[0]
        new_beam = {}
        for key, (cost, _, struck_prev, held_prev) in beam.items():
            held = tuple(h for h in held_prev if h[2] > onset and h[0] not in end)
            used = {h[1] for h in held}
            free = [f for f in range(1, 6) if f not in used]
            if len(free) < len(tps):
                held = (); free = list(range(1, 6))  # hand must let go: release held notes
            for combo in itertools.combinations(free, len(tps)):
                assign = list(zip(tps, combo))   # ascending pitch ↔ ascending finger (RH space)
                if any(fixed.get(tp, f) != f for tp, f in assign):
                    continue
                allnotes = sorted([(h[0], h[1]) for h in held] + assign)
                if any(allnotes[i][1] >= allnotes[i + 1][1] for i in range(len(allnotes) - 1)
                       if allnotes[i][0] != allnotes[i + 1][0]):
                    continue   # finger order must follow pitch order (no crossing while holding)
                c = cost + static_cost(assign, real)
                for i in range(len(allnotes) - 1):
                    c += span_cost(allnotes[i][1], allnotes[i][0], allnotes[i + 1][1], allnotes[i + 1][0], chord=True) * W_CHORD
                if struck_prev:
                    gap = onset - max(s[2] for s in struck_prev)
                    relax = W_RELAX if gap > 0 else 1.0
                    a_lo, a_hi = struck_prev[0], struck_prev[-1]
                    b_lo, b_hi = assign[0], assign[-1]
                    t = span_cost(a_lo[1], a_lo[0], b_lo[1], b_lo[0])
                    if len(struck_prev) > 1 or len(assign) > 1:
                        t = (t + span_cost(a_hi[1], a_hi[0], b_hi[1], b_hi[0])) / 2
                    c += t * relax
                struck = tuple((tp, f, end[tp]) for tp, f in assign)
                new_held = tuple(sorted(held + struck))
                k2 = (new_held, struck)
                if k2 not in new_beam or new_beam[k2][0] > c:
                    new_beam[k2] = (c, key, struck, new_held)
        if not new_beam:   # constraint conflict (e.g. edition finger impossible with held notes): restart
            new_beam = {((), ()): (0.0, None, (), ())}
            for tp in tps: pass
        best = sorted(new_beam.items(), key=lambda kv: kv[1][0])[:BEAM]
        beam = dict(best)
        history.append((onset, uniq, sign, beam))
    # backtrack
    out = {}
    key = min(beam, key=lambda k: beam[k][0]) if beam else None
    for onset, uniq, sg, b in reversed(history):
        if key not in b:
            key = min(b, key=lambda k: b[k][0])
        cost, back, struck, held = b[key]
        for tp, f, _ in struck:
            for n in uniq[sg * tp]:
                out[n["id"]] = f
        key = back
    return out


def hand_of(n):
    return n["hand"] or ("R" if n["staff"] == "up" else "L")


def normalize_chord_fingers(notes):
    """A digit written after a whole chord (<a c>-5) reaches every note of it in the parser.
    Keep it only where it is unambiguous: 5 → outer note, 1 → thumb-side note; drop 2–4."""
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
        for n in ns:
            if n is not keep:
                n["finger"] = None
                n["fingerProvenance"] = None if not n.get("fingerText") else n["fingerProvenance"]
                fixed += 1
    return fixed


def assign(notes):
    """notes: asset note dicts. Adds finger (auto where the edition has none) and provenance in place."""
    normalize_chord_fingers(notes)
    stats = {}
    for hand in ("R", "L"):
        hn = [n for n in notes if not n["grace"] and not n["tieContinuation"]
              and (n["hand"] or ("R" if n["staff"] == "up" else "L")) == hand]
        sol = solve_hand(hn, hand)
        auto = 0
        for n in hn:
            if n.get("finger") is None and n["id"] in sol:
                n["finger"] = sol[n["id"]]
                n["fingerProvenance"] = "auto:parncutt-dp-v1"
                auto += 1
        stats[hand] = {"notes": len(hn), "auto": auto}
    return stats


def evaluate(notes, holdout_every=2):
    """Hide every other edition finger, solve, and report agreement on the hidden ones."""
    import copy
    ns = copy.deepcopy(notes)
    normalize_chord_fingers(ns)
    hidden = {}
    k = 0
    for n in ns:
        if n.get("finger") and not n["grace"] and not n["tieContinuation"]:
            k += 1
            if k % holdout_every == 0:
                hidden[n["id"]] = n["finger"]; n["finger"] = None
    agree = total = 0
    for hand in ("R", "L"):
        hn = [n for n in ns if not n["grace"] and not n["tieContinuation"]
              and (n["hand"] or ("R" if n["staff"] == "up" else "L")) == hand]
        sol = solve_hand(hn, hand)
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
