"""Verify a library piece against recorded human performances (ASAP aligned MIDI), build time only.

Used where no second independent score encoding is openly available (La Campanella). Each
performance was played from the pianist's own printed edition, so it is an independent witness of
the notes, although a noisy one (wrong notes, ornaments, octave doublings). The ASAP annotations
give each performance's downbeat times, so its notes can be cut into bars; bars are aligned to ours
by dynamic programming on pitch multisets (verify_library.align). A note of ours counts as confirmed
when at least half of the performances aligned there play that pitch in the same bar or a neighbour.

Usage: verify_performances.py <piece id> <dir with *.mid + *_annotations.txt>
Writes out/verification/<id>.json in the same shape as verify_library.py.
"""
import glob, json, os, sys
from collections import Counter
import mido
from verify_library import primary_bars, sim, align, OUTD


def perf_bars(mid, ann):
    downs = []
    for line in open(ann):
        parts = line.rstrip("\n").split("\t")
        if len(parts) >= 3 and parts[2].startswith("db"):
            downs.append(float(parts[0]))
    notes, now = [], 0.0
    for msg in mido.MidiFile(mid):
        now += msg.time
        if msg.type == "note_on" and msg.velocity > 0:
            notes.append((now, msg.note))
    bounds = [-1e9] + downs + [1e9]
    bars = []
    for a, b in zip(bounds, bounds[1:]):
        bars.append(Counter(p for t, p in notes if a - 0.04 <= t < b - 0.04))
    return bars


def main():
    pid, d = sys.argv[1], sys.argv[2]
    P = primary_bars(pid)
    Pn = [(Counter(), Counter(p for _, p in n)) for _, n, _ in P]
    perfs = [m for m in sorted(glob.glob(os.path.join(d, "*.mid"))) if os.path.exists(m[:-4] + "_annotations.txt")
             and not os.path.basename(m).startswith("midi_score")]
    votes = [Counter() for _ in P]    # per bar: pitch -> performances confirming one instance (counted per instance)
    seen = [0] * len(P)
    conf_count = [Counter() for _ in P]
    for m in perfs:
        R = perf_bars(m, m[:-4] + "_annotations.txt")
        Rn = [(Counter(), r) for r in R]
        pairs = dict(align(Pn, Rn))
        for i in range(len(P)):
            if i not in pairs:
                continue
            seen[i] += 1
            pool = Counter()
            for ii in (i - 1, i, i + 1):
                if ii in pairs:
                    pool |= R[pairs[ii]]
            ours = Pn[i][1]
            ok = ours & pool
            conf_count[i] += ok
    n_notes = n_unc = 0
    detail = []
    for i, (b, notes, _) in enumerate(P):
        ours = Pn[i][1]
        n_notes += sum(ours.values())
        unc = Counter()
        for p, c in ours.items():
            # conf_count[i][p] = summed over performances of min(ours, theirs); per instance needs >= half
            need = seen[i] / 2
            ok_inst = int(conf_count[i][p] / max(1, seen[i]) + 0.5) if seen[i] else 0
            if seen[i] == 0 or conf_count[i][p] < need * c:
                unc[p] = c - min(c, ok_inst)
        n_unc += sum(unc.values())
        if unc:
            detail.append({"bar": b, "status": "differs", "unconfirmed": sorted(unc.elements()), "performances": seen[i]})
    summary = {"notes": n_notes, "unconfirmedNotes": n_unc, "performances": len(perfs)}
    json.dump({"piece": pid, "method": "performances", "summary": summary, "detail": detail, "proposedCorrections": []},
              open(os.path.join(OUTD, pid + ".json"), "w"), indent=1)
    print(f"{pid}: {len(perfs)} performances, notes confirmed {1 - n_unc / max(1, n_notes):.4f} ({n_unc} of {n_notes})")


if __name__ == "__main__":
    main()
