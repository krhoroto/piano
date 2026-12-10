"""Build app score assets (JSON) + manifest from Mutopia sources and the
verification result. Usage:
    python -I build_assets.py movements.json verification.json OUT_DIR

Every number that is a teaching choice (phrase length, overlap) is a product
hypothesis (grade D) and is written into the asset so the app can show it.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
from datetime import date
from fractions import Fraction as F

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ly_parser import parse_file  # noqa: E402
from verify_scores import ly_measure_table  # noqa: E402

PARSER_VERSION = "ly-subset-0.3"
OK = ("match", "edition_variant")
ERRATA = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "errata.json")))
import fingering  # noqa: E402
MOVEMENT_META = {
    "moonlight_1": {"movement": "I", "tempo_text": "Adagio sostenuto", "time": "2/2", "beat_unit": "half",
                    "phrase_measures": 4, "skills": ["voicing", "velocity_control", "pedal", "timing", "phrasing"]},
    "moonlight_2": {"movement": "II", "tempo_text": "Allegretto", "time": "3/4", "beat_unit": "quarter",
                    "phrase_measures": 4, "skills": ["hand_sync", "legato", "staccato", "chord_octave", "timing"],
                    # Allegretto D.C.: after the Trio the Allegretto (to the end of the first
                    # repeated section) is played again, conventionally without repeats.
                    "da_capo_end_repeat_index": 0},
    "moonlight_3": {"movement": "III", "tempo_text": "Presto agitato", "time": "4/4", "beat_unit": "half",
                    "phrase_measures": 2, "skills": ["arpeggio", "scale", "fast_notes", "transition", "leap", "endurance", "hand_sync"]},
}


def fr(x: F) -> str:
    return f"{x.numerator}/{x.denominator}"


def sha256(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def unfold_segments(interp, end: F, meta):
    """Printed-time segments in performance order (repeats unfolded)."""
    reps = sorted(interp.repeats, key=lambda r: r.start)
    segs, cur = [], F(0)
    for r in reps:
        if r.start > cur:
            segs.append((cur, r.start))
        for k in range(r.times):
            segs.append((r.start, r.body_end))
            if r.alts:
                a = r.alts[min(k, len(r.alts) - 1)]
                segs.append(a)
        cur = r.alts[-1][1] if r.alts else r.body_end
    if cur < end:
        segs.append((cur, end))
    dc = meta.get("da_capo_end_repeat_index")
    if dc is not None:
        segs.append((F(0), reps[dc].body_end))
    return segs


def main():
    cfg = json.load(open(sys.argv[1]))
    ver = json.load(open(sys.argv[2]))
    out = sys.argv[3]
    os.makedirs(out, exist_ok=True)
    manifest = {"schema_version": 1, "generated": str(date.today()), "parser_version": PARSER_VERSION, "assets": []}
    for mv in cfg["movements"]:
        mid = mv["id"]; meta = MOVEMENT_META[mid]
        interp = parse_file(mv["ly"])
        L = F(mv["measure_len"])
        rows = ly_measure_table(interp, L)
        per_measure = ver[mid]["per_measure"]
        mstatus = {int(k): v["status"] for k, v in per_measure.items()}
        notes = []
        seen = {}
        for m, off, n in sorted(rows, key=lambda r: (r[2].onset, r[2].staff != "up", -r[2].pitch, r[2].grace)):
            base = f"{mid[-1]}.{m}.{n.staff}.{fr(off)}.{n.pitch}{'.g' if n.grace else ''}"
            k = seen.get(base, 0); seen[base] = k + 1
            nid = base if k == 0 else f"{base}#{k}"
            hand = None
            if n.home_staff and n.staff == n.home_staff:
                hand = "R" if n.staff == "up" else "L"
            notes.append({
                "id": nid, "measure": m, "onset": fr(n.onset), "offsetInMeasure": fr(off), "duration": fr(n.dur),
                "pitch": n.pitch, "spelling": n.step.upper() + {2: "##", 1: "#", 0: "", -1: "-", -2: "--"}[n.alter] + str(n.octave),
                "staff": n.staff, "voice": n.voice, "hand": hand,
                "handProvenance": "home_staff" if hand else "ambiguous_cross_staff",
                "grace": n.grace, "tieContinuation": "tie_continuation" in n.artic, "tieStart": n.tie_start,
                "finger": n.fingers[0] if len(n.fingers) == 1 else None,
                "fingerText": n.finger_text or (" ".join(map(str, n.fingers)) if len(n.fingers) > 1 else None),
                "fingerProvenance": "edition:Berners1908/Winterberger via Mutopia" if (n.fingers or n.finger_text) else None,
                "articulations": [a for a in n.artic if a not in ("tie_continuation",)],
                "dynamics": n.dyn, "source": f"{os.path.basename(mv['ly'])}:{n.line}:{n.col}",
                "measureVerified": mstatus.get(m) in OK,
            })
        finger_stats = fingering.assign(notes)
        end = max(F(n["onset"]) + F(n["duration"]) for n in notes)
        if interp.partial:
            nmeas = int((end - interp.partial + L - 1) // L)
        else:
            nmeas = int((end + L - 1) // L)
        segs = unfold_segments(interp, end, meta)

        # phrases: fixed-length chunks over printed measures (auto boundary, pending review)
        first_m = 0 if interp.partial else 1
        last_m = max(n["measure"] for n in notes)
        plen = meta["phrase_measures"]
        phrases = []
        starts = list(range(1, last_m + 1, plen))
        for idx, s in enumerate(starts):
            e = min(s + plen - 1, last_m)
            ms = list(range(s if not (idx == 0 and first_m == 0) else 0, e + 1))
            ids = [n["id"] for n in notes if n["measure"] in ms]
            ver_ok = all(mstatus.get(m) in OK for m in ms)
            phrases.append({
                "id": f"{mid}.p{idx + 1:02d}", "scoreID": mid, "measures": [ms[0], ms[-1]], "kind": "music",
                "occurrencePolicy": "printed_first", "noteIDs": ids, "skillIDs": [],
                "boundary": "auto_fixed_length_pending_review",
                "targetTempo": None, "beatUnit": meta["beat_unit"],
                "fingeringStatus": "edition_plus_auto",
                "verificationStatus": "notes_verified" if ver_ok else "pending",
                "neighborIDs": [],
            })
        for i, p in enumerate(phrases):
            nb = []
            if i > 0: nb.append(phrases[i - 1]["id"])
            if i + 1 < len(phrases): nb.append(phrases[i + 1]["id"])
            p["neighborIDs"] = nb
        # connection phrases: last measure of p_i + first measure of p_{i+1}
        conn = []
        for i in range(len(phrases) - 1):
            a, b = phrases[i]["measures"][1], phrases[i + 1]["measures"][0]
            ms = [a, b]
            conn.append({**phrases[i], "id": f"{mid}.c{i + 1:02d}", "measures": ms, "kind": "connection",
                         "noteIDs": [n["id"] for n in notes if n["measure"] in ms],
                         "verificationStatus": "notes_verified" if all(mstatus.get(m) in OK for m in ms) else "pending",
                         "neighborIDs": [phrases[i]["id"], phrases[i + 1]["id"]]})
        # automatic skill-tag candidates per phrase (rule-based, flagged as candidates)
        for p in phrases + conn:
            pn = [n for n in notes if n["id"] in set(p["noteIDs"]) and not n["grace"] and not n["tieContinuation"]]
            tags = set()
            onsets = {}
            for n in pn:
                onsets.setdefault((n["staff"], n["onset"]), []).append(n["pitch"])
            chords = [v for v in onsets.values() if len(v) >= 2]
            if len(chords) >= 3: tags.add("chord_octave")
            if any(max(v) - min(v) == 12 for v in chords): tags.add("chord_octave")
            short = [n for n in pn if F(n["duration"]) <= F(1, 4)]
            if len(short) >= 8: tags.add("fast_notes")
            ups = {}
            for n in pn: ups.setdefault(n["staff"], set()).add(F(n["onset"]))
            if len(ups) == 2 and len(ups["up"] & ups["down"]) >= 4: tags.add("hand_sync")
            if any("staccato" in n["articulations"] for n in pn): tags.add("staccato")
            for t in meta["skills"]:
                if t in ("voicing", "pedal", "phrasing", "timing", "legato"): tags.add(t)
            p["skillIDs"] = sorted(tags)
            p["skillTagStatus"] = "auto_candidate"
        verified_measures = sum(1 for s in mstatus.values() if s in OK)
        asset = {
            "schema_version": 1, "id": mid, "composer": "Ludwig van Beethoven", "work": "Piano Sonata No.14 Op.27 No.2",
            "movement": meta["movement"], "tempoText": meta["tempo_text"], "timeSignature": meta["time"],
            "beatUnit": meta["beat_unit"],
            "key": {"tonic": interp.keys[0][2], "mode": interp.keys[0][3].lstrip("\\")} if interp.keys else None,
            "pickup": fr(interp.partial) if interp.partial else None,
            "measureLength": fr(L), "measureCount": nmeas,
            "edition": "Berners, 1908 (ed. A. Winterberger)", "sourceID": "S01",
            "sourceURL": "https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=276",
            "sourceFile": os.path.basename(mv["ly"]), "sourceSHA256": sha256(mv["ly"]),
            "license": "CC BY-SA 2.5", "attribution": "Mutopia Project #276 (typeset by Mutopia contributors); derived data CC BY-SA 2.5",
            "parserVersion": PARSER_VERSION,
            "verification": {"method": "per-measure (onset,pitch) set vs two independent encodings (kernScores Durand 1915; DCML ABS); Mutopia corrected where both agree against it",
                             "verifiedMeasures": verified_measures, "totalMeasures": len(mstatus),
                             "pendingMeasures": sorted(m for m, s in mstatus.items() if s not in OK),
                             "editionVariantMeasures": sorted(m for m, s in mstatus.items() if s == "edition_variant"),
                             "correctedMeasures": sorted({e["measure"] for e in ERRATA.get(mid, [])})},
            "verificationStatus": "verified" if verified_measures == len(mstatus) else "partially_verified",
            "fingering": {"edition": "Berners/Winterberger via Mutopia (printed)", "auto": "tools/ingest/fingering.py v2 (printed fingers kept; same figure as a printed one follows it; Parncutt-style DP elsewhere)",
                          "stats": finger_stats},
            "performanceSegments": [[fr(a), fr(b)] for a, b in segs],
            "pedal": [{"onset": fr(p), "type": t} for p, t, _ in interp.pedal],
            "notes": notes, "phrases": phrases + conn,
            "phraseParameters": {"phraseMeasures": plen, "evidenceGrade": "D"},
        }
        path = os.path.join(out, f"{mid}.json")
        json.dump(asset, open(path, "w"), ensure_ascii=False, separators=(",", ":"))
        manifest["assets"].append({
            "id": mid, "file": f"{mid}.json", "sha256": sha256(path), "license": asset["license"],
            "attribution": asset["attribution"], "sourceSHA256": asset["sourceSHA256"],
            "verificationStatus": asset["verificationStatus"],
            "verifiedMeasures": verified_measures, "totalMeasures": len(mstatus),
            "notes": len(notes), "phrases": len(phrases), "connections": len(conn),
            "phrasesNotesVerified": sum(1 for p in phrases if p["verificationStatus"] == "notes_verified"),
        })
        print(mid, "notes", len(notes), "measures", nmeas, "phrases", len(phrases), "verified phrases",
              manifest["assets"][-1]["phrasesNotesVerified"], "segments", len(segs))
    manifest["reference_only_not_bundled"] = [{
        "source": "craigsapp/beethoven-piano-sonatas (kernScores) sonata14-1/2/3.krn",
        "edition": "Durand 1915, ed. Paul Dukas", "use": "build-time verification only", "license": "not stated in repository -> not bundled"},
        {"source": "DCMLab/beethoven_piano_sonatas notes/14-1..3.notes.tsv", "edition": "DCML Annotated Beethoven Sonatas",
         "use": "build-time verification only", "license": "CC BY-NC-SA 4.0 -> not bundled"}]
    json.dump(manifest, open(os.path.join(out, "manifest.json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
