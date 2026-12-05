"""Render notation SVGs for each phrase with Verovio (offline, at build time).

Input : app score asset JSON (from build_assets.py) — Mutopia-derived events.
Steps : events -> music21 Score -> MusicXML -> Verovio SVG (measure range per phrase)
        -> map Verovio note ids to our stable noteIDs by (score time, MIDI pitch).
Output: <out>/<movement>/<phraseID>.svg + <out>/<movement>/idmap.json
The app shows these SVGs in a WKWebView and moves a cursor by our noteIDs.
No CDN, no runtime Python.
"""
import json, sys, os
from fractions import Fraction as F
import music21 as m21
import verovio

def build_score(asset):
    L = F(asset["measureLength"])
    pick = F(asset["pickup"]) if asset["pickup"] else None
    shift = (L - pick) if pick else F(0)   # pickup bar is engraved as bar 1 with leading rests
    num, den = asset["timeSignature"].split("/")
    sc = m21.stream.Score()
    for staff in ("up", "down"):
        part = m21.stream.Part(id=staff)
        part.insert(0, m21.clef.TrebleClef() if staff == "up" else m21.clef.BassClef())
        part.insert(0, m21.meter.TimeSignature(asset["timeSignature"]))
        if asset.get("key"):
            t = asset["key"]["tonic"]
            name = t[0].upper() + t[1:].replace("is", "#").replace("es", "-").replace("s", "-")
            if t in ("as", "es"): name = t[0].upper() + "-"
            part.insert(0, m21.key.Key(name, asset["key"]["mode"]).asKey() if False else m21.key.KeySignature(m21.key.Key(name, asset["key"]["mode"]).sharps))
        notes = [n for n in asset["notes"] if n["staff"] == staff and not n["grace"]]
        voices = {}
        for n in notes:
            voices.setdefault(n["voice"], []).append(n)
        # allocate chords (same onset+duration) to up to 4 engraving voices without overlap;
        # original voice order is used first so melody stays in voice 1 where possible
        vkeys = sorted(voices, key=lambda v: (v.count("."), v))
        chords = []
        for rank, v in enumerate(vkeys):
            byon = {}
            for n in voices[v]:
                byon.setdefault((F(n["onset"]), F(n["duration"])), []).append(n)
            chords += [(on, du, rank, ns) for (on, du), ns in byon.items()]
        chords.sort(key=lambda c: (c[2] > 0, c[0]))
        lanes = [[] for _ in range(4)]   # list of (on, end, ns)
        lane_end = [[] for _ in range(4)]
        for on, du, rank, ns in chords:
            # merge into an existing identical-rhythm chord in a lane first
            placed = False
            for li in range(4):
                for item in lanes[li]:
                    if item[0] == on and item[1] == on + du:
                        item[2].extend(ns); placed = True; break
                if placed: break
            if placed: continue
            for li in range(4):
                if all(on >= b or on + du <= a for a, b, _ in lanes[li]):
                    lanes[li].append((on, on + du, list(ns))); placed = True; break
            if not placed:
                print("warn: could not place chord at", on, file=sys.stderr)
        end_all = max(F(n["onset"]) + F(n["duration"]) for n in asset["notes"]) + shift
        for gi, lane in enumerate(lanes):
            if not lane: continue
            vs = m21.stream.Voice(id=str(gi + 1))
            for on, en, ns in sorted(lane, key=lambda x: x[0]):
                sp = sorted({x["pitch"]: x["spelling"] for x in ns}.items())
                names = [v for _, v in sp]
                el = m21.note.Note(names[0]) if len(names) == 1 else m21.chord.Chord(names)
                el.duration = m21.duration.Duration(float(en - on))
                if any(x["tieContinuation"] for x in ns): el.tie = m21.tie.Tie("stop")
                vs.insert(float(on + shift), el)
            # fill gaps with rests split on quarter-note boundaries so every rest is expressible
            cur = F(0)
            def rest_pieces(a, b):
                out = []
                import math
                ca = F(math.ceil(a))
                if a < ca <= b: out.append((a, ca)); a = ca
                fb = F(math.floor(b))
                if fb > a: out.append((a, fb)); a = fb
                if b > a: out.append((a, b))
                return out
            for on, en, ns in sorted(lane, key=lambda x: x[0]) + [(end_all - shift, end_all - shift, None)]:
                if on > cur:
                    for a, b in rest_pieces(cur + shift, on + shift):
                        r = m21.note.Rest(quarterLength=float(b - a))
                        if gi > 0: r.style.hideObjectOnPrint = True
                        vs.insert(float(a), r)
                cur = max(cur, en)
            part.insert(0, vs)
        sc.insert(0, part)
    return sc

def main(asset_path, out_dir):
    asset = json.load(open(asset_path))
    mid = asset["id"]
    os.makedirs(f"{out_dir}/{mid}", exist_ok=True)
    sc = build_score(asset)
    xml_path = f"/tmp/{mid}.musicxml"
    sc.makeNotation(inPlace=True)
    L = F(asset["measureLength"]); pick = F(asset["pickup"]) if asset["pickup"] else None
    for part in sc.parts:
        for meas in part.getElementsByClass("Measure"):
            if pick:
                meas.number = meas.number - 1   # pickup bar = 0, matching the edition
            for k, v in enumerate(meas.voices):
                v.id = str(k + 1)   # MusicXML voices must be 1-based for Verovio
    sc.write("musicxml", fp=xml_path)
    tk = verovio.toolkit()
    tk.setOptions({"pageWidth": 2400, "adjustPageHeight": True, "scale": 45, "breaks": "none", "header": "none", "footer": "none"})
    tk.loadFile(xml_path)
    L = F(asset["measureLength"]); pick = F(asset["pickup"]) if asset["pickup"] else None
    shift = (L - pick) if pick else F(0)
    bar_offset = 1 if pick else 0   # Verovio measureRange is 1-based position, not @n
    # global id map via timemap on the full render
    tk.redoLayout()
    tm = tk.renderToTimemap({"includeMeasures": False})
    by_pitch = {}
    for n in asset["notes"]:
        by_pitch.setdefault(n["pitch"], []).append((float(F(n["onset"]) + shift), n["id"]))
    def find(q, pitch):
        c = [i for t, i in by_pitch.get(pitch, []) if abs(t - q) < 0.02]
        return c or None
    vmap = {}
    for ent in tm:
        q = float(ent["qstamp"])
        for vid in ent.get("on", []):
            pitch = tk.getMIDIValuesForElement(vid).get("pitch")
            ids = find(q, pitch)
            if ids: vmap[vid] = ids
    mapped = set(i for v in vmap.values() for i in v)
    scorable = [n["id"] for n in asset["notes"] if not n["grace"] and not n["tieContinuation"]]
    cover = sum(1 for i in scorable if i in mapped) / max(1, len(scorable))
    total = 0
    index = []
    # Phrase pages wrap to ~2 bars per system so notes are large enough to read at the piano.
    tk.setOptions({"breaks": "auto", "pageWidth": 1500, "pageHeight": 60000, "adjustPageHeight": True})
    for p in asset["phrases"]:
        a, b = p["measures"]
        tk.select({"measureRange": f"{a + bar_offset}-{b + bar_offset}"})
        tk.redoLayout()
        svg = tk.renderToSVG(1)
        fn = f"{out_dir}/{mid}/{p['id']}.svg"
        open(fn, "w").write(svg); total += len(svg)
        index.append({"phraseID": p["id"], "file": os.path.basename(fn)})
        tk.select({})
    json.dump({"movement": mid, "verovioVersion": tk.getVersion(), "noteIdCoverage": round(cover, 4),
               "verovioToNoteIDs": vmap, "phrases": index}, open(f"{out_dir}/{mid}/idmap.json", "w"))
    print(mid, "svgs", len(index), "bytes", total, "id coverage", round(cover, 3))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
