"""Turn verification proposals into pitch corrections (tools/library/corrections/<id>.json).

A proposal is accepted only when
  * the note's pitch is found in no reference's aligned bar (or its neighbours) — a real disagreement,
    not a difference of rhythm notation or voice order, and
  * every reference that proposes something for that note proposes the same pitch, at the same onset,
    no more than a whole tone away (octave errors and missing/extra notes are left for review).
Corrections are keyed by the note's source location, so they survive rebuilding; tied continuations
of a corrected note are corrected with it. Existing corrections are kept (idempotent).
"""
import json, os, sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    ids = sys.argv[1:] or [f[:-5] for f in os.listdir(os.path.join(HERE, "out", "verification"))]
    os.makedirs(os.path.join(HERE, "corrections"), exist_ok=True)
    total = 0
    for pid in sorted(ids):
        v = json.load(open(os.path.join(HERE, "out", "verification", pid + ".json")))
        side = json.load(open(os.path.join(HERE, "out", "origins", pid + ".json")))
        origins = {int(k): o for k, o in side["origins"].items()}
        nxt = {a: b for a, b in side["ties"]}
        unconf = {d["bar"]: Counter(d.get("unconfirmed", [])) for d in v["detail"]}
        path = os.path.join(HERE, "corrections", pid + ".json")
        cur = json.load(open(path)) if os.path.exists(path) else {"piece": pid, "corrections": []}
        have = {c["o"] for c in cur["corrections"]}
        have |= {r["o"] for r in cur.get("rejected", [])}   # proposals checked against the edition and turned down
        added = 0
        for c in v["proposedCorrections"]:
            # (a unanimous-references rule was tried and rejected: it "corrects" runs whose rhythm is
            #  notated differently, e.g. op.9/3 bar 89, ballade 1 bars 146-147)
            if unconf.get(c["bar"], Counter())[c["from"]] <= 0:
                continue
            unconf[c["bar"]][c["from"]] -= 1
            chain, k = [], c["k"]
            while k is not None and k in origins:
                chain.append(k); k = nxt.get(k)
            for k in chain:
                o = origins[k]
                if o in have:
                    continue
                cur["corrections"].append({"o": o, "bar": c["bar"], "from": c["from"], "to": c["to"], "octave": c["octave"],
                                           "step": c["step"], "alter": c["alter"],
                                           "why": f"{c['agree']} of {c['of']} references ({', '.join(c['refs'])}) read this note as MIDI {c['to']}"})
                have.add(o); added += 1
        if cur["corrections"]:
            json.dump(cur, open(path, "w"), indent=1, ensure_ascii=False)
        total += added
        if added:
            print(f"{pid}: +{added} corrections (total {len(cur['corrections'])})")
    print("added", total)


if __name__ == "__main__":
    main()
