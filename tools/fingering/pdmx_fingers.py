"""Fingering printed in other public-domain scores (PDMX: MuseScore MusicXML) → consensus fingers.

Build time only. For each Moonlight movement:
  1. read every candidate MusicXML (branch pdmx-moonlight, fetched by .github/workflows/pdmx.yml),
     keep the ones whose notes match the movement (≥80% of our notes aligned per hand);
  2. per staff → hand, align the onset-ordered pitch sequence to ours (difflib, exact pitch);
  3. collect printed fingering (<fingering>) per aligned note;
  4. a score is used only if it agrees with the Mutopia edition's printed fingers on ≥60% of the
     notes both finger (otherwise it fingers some other way/hand split, or is careless);
  5. consensus for a note without an edition finger: ≥2 independent scores give a finger and
     all of them agree (exact duplicates of one upload are counted once).
Output: JSON {movement: {note id: [finger, "consensus:N scores"]}} + a report.
Usage: pdmx_fingers.py <mxl dir> <assets dir> <out.json> <report.md>
"""
import difflib, glob, hashlib, json, os, sys, zipfile, collections
import music21 as m21

MIN_MATCH, MIN_EDITION_AGREE, MIN_VOTES = 0.80, 0.60, 2


def read_score(path):
    try:
        s = m21.converter.parse(path)
    except Exception as e:
        return None, str(e)[:80]
    parts = s.parts
    out = []
    for pi, part in enumerate(parts):
        staves = {}
        for n in part.recurse().notes:
            if n.duration.isGrace:
                continue
            pitches = list(n.pitches)
            fings = [a.fingerNumber for a in n.articulations if isinstance(a, m21.articulations.Fingering)]
            if n.tie is not None and n.tie.type in ("stop", "continue"):
                continue
            off = float(n.getOffsetInHierarchy(s))   # music21 splits a 2-staff piano part into PartStaffs
            for k, p in enumerate(sorted(pitches, key=lambda p: p.midi)):
                f = None
                if fings:
                    if len(pitches) == 1: f = fings[0]
                    elif len(fings) == len(pitches):
                        # MuseScore stores chord fingering per note in the order written (low→high)
                        f = fings[k]
                staves.setdefault(pi, []).append((off, p.midi, f))
        out.extend(staves.values())
    return out, None


def main(mxl_dir, assets, out_json, report):
    from fractions import Fraction as F
    files = sorted(glob.glob(os.path.join(mxl_dir, "**", "*.mxl"), recursive=True))
    ours = {}
    for m in (1, 2, 3):
        a = json.load(open(os.path.join(assets, f"moonlight_{m}.json")))
        ours[m] = {}
        for h in "RL":
            ns = [n for n in a["notes"] if not n["grace"] and not n["tieContinuation"]
                  and (n["hand"] or ("R" if n["staff"] == "up" else "L")) == h]
            ns.sort(key=lambda n: (F(n["onset"]), n["pitch"]))
            ours[m][h] = ns
    votes = {m: collections.defaultdict(dict) for m in ours}
    rep = ["# PDMX fingering sources", ""]
    seen = set()
    for fpath in files:
        dig = hashlib.sha1(open(fpath, "rb").read()).hexdigest()
        if dig in seen: continue
        seen.add(dig)
        seqs, err = read_score(fpath)
        if not seqs:
            continue
        nf = sum(1 for s in seqs for x in s if x[2])
        for m in ours:
            best = {}
            for h in "RL":
                our = [n["pitch"] for n in ours[m][h]]
                for si, s in enumerate(seqs):
                    s2 = sorted(s, key=lambda x: (x[0], x[1]))
                    sm = difflib.SequenceMatcher(None, our, [x[1] for x in s2], autojunk=False)
                    blocks = sm.get_matching_blocks()
                    matched = sum(b.size for b in blocks)
                    if matched / max(1, len(our)) >= MIN_MATCH and (h not in best or matched > best[h][0]):
                        best[h] = (matched, si, blocks, s2)
            if len(best) < 2:
                continue
            pairs = {}
            for h, (_, si, blocks, s2) in best.items():
                for b in blocks:
                    for k in range(b.size):
                        n = ours[m][h][b.a + k]; f = s2[b.b + k][2]
                        if f: pairs[n["id"]] = (f, n)
            ed = [(f, n["finger"]) for f, n in pairs.values() if (n.get("fingerProvenance") or "").startswith("edition")]
            agree = sum(a == b for a, b in ed)
            ok = len(ed) >= 10 and agree / len(ed) >= MIN_EDITION_AGREE
            rep.append(f"- mvt {m}: `{os.path.basename(fpath)}` match R {best['R'][0]}/{len(ours[m]['R'])} L {best['L'][0]}/{len(ours[m]['L'])}, "
                       f"fingers {len(pairs)}, vs edition {agree}/{len(ed)} → {'USED' if ok else 'not used'}")
            if ok:
                for i, (f, n) in pairs.items():
                    votes[m][i][dig] = f
    res, cov = {}, []
    for m in ours:
        res[m] = {}
        for i, vs in votes[m].items():
            fs = list(vs.values())
            if len(fs) >= MIN_VOTES and len(set(fs)) == 1:
                res[m][i] = [fs[0], f"consensus:{len(fs)} PDMX scores agree"]
        cov.append(f"- mvt {m}: consensus fingers {len(res[m])}")
    json.dump(res, open(out_json, "w"), indent=0)
    open(report, "w").write("\n".join(rep + [""] + cov) + "\n")
    print("\n".join(rep[-40:] + cov))


if __name__ == "__main__":
    main(*sys.argv[1:5])
