"""Stamp each built piece.json with source credits, verification result, tempo map and agogic events,
then write the library manifest (build time only; run after build_library.py and the verifiers).

tempoMap  [[t, qpm]]  quarter-notes per minute from t (performance quarters) on. Built from the
          editor's hidden MIDI metronome marks when present, else from tempo words (Lento, Allegro…)
          relative to the meter's beat; then scaled so the whole piece lasts about curated durationSec.
agogic    [[t, kind]] kind in rit | accel | atempo | fermata — shaped by the playback engine.
"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from directions import classify, touch_rows
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LIB = os.path.join(ROOT, "App", "Moonlight", "Resources", "Library")

NOISE = re.compile(r"^(accidentals\.|scripts\.|[-–\s.]+$)")


def header_info(src_dir):
    txt = ""
    for root, _, fs in os.walk(src_dir):
        for f in fs:
            if f.endswith((".ly", ".ily")):
                txt += open(os.path.join(root, f), errors="ignore").read()
    h = {}
    for k in ["source", "mutopiasource", "license", "copyright", "maintainer"]:
        m = re.search(r"\b" + k + r'\s*=\s*"([^"]*)"', txt)
        if m:
            h[k] = m.group(1)
    m = re.search(r"Mutopia-(\d{4}/\d\d/\d\d-\d+)", txt)
    return {
        "edition": h.get("source") or h.get("mutopiasource") or "",
        "license": h.get("license") or h.get("copyright") or "",
        "encoder": h.get("maintainer", ""),
        "mutopiaId": m.group(1) if m else "",
    }


def beat_q(num, den):
    q = F(4, den)
    return q * 3 if den == 8 and num in (6, 9, 12) else q


def build_tempo(d, cur):
    times = d["time"] or [[0.0, 4, 4]]
    def meter_at(t):
        m = times[0]
        for x in times:
            if x[0] <= t + 1e-9: m = x
        return m
    end = d["bars"][-1][0] + 8 if d["bars"] else 8
    if d["perf"]:
        end = max(n[1] + n[3] for n in d["perf"])
    marks = []
    guessed = False
    # One pass over every tempo instruction in score order: metronome marks, tempo words, relative words
    # (meno/più mosso), returns (Tempo I, a tempo after a change). Metronome marks used to switch the words
    # off entirely, so a "Un poco meno mosso" between two marks was never played (Rach op.23/5).
    ev = [(x[0], 0, x[1] or "", x[2] * x[3]) for x in d["tempo"] if x[2]]
    ev += [(x[0], 1, x[1], None) for x in d["tempo"] if x[1] and not x[2]]
    ev += [(x[0], 1, x[1], None) for x in d["text"]]
    ev.sort(key=lambda e: (e[0], e[1]))
    # Hidden metronome marks (an editor's MIDI tempo with no printed text) only count where the score prints a
    # tempo change: a jump of more than 8% with no word near it made Ballade 1 lurch faster and slower like a
    # stalling computer. Small steps (an encoded accelerando/ritardando ramp) stay.
    printed = [e[0] for e in ev if not e[3] and any(x[0] in ("tempo", "rel", "relOrTempo", "tempoI", "atempo")
                                                     for x in classify(e[2]))]
    kept = []; last_q = None; ramp_at = set()
    for e in ev:
        if e[3] and not e[2].strip() and last_q is not None:
            near_word = any(e[0] - 12 <= t <= e[0] + 4 for t in printed)
            if not near_word:
                ramp_at.add(round(e[0], 3))        # glided into over the bars before it, never a jump
        if e[3]: last_q = e[3]
        kept.append(e)
    ev = kept
    counted = [e for e in ev if e[3]]
    counted_at = {round(e[0], 3) for e in counted}
    num0, den0 = times[0][1:]
    guess = float(84 * beat_q(num0, den0))
    first = None; prev = None; base = None
    heading_q = {}      # a tempo word printed with a metronome mark → that mark (a repeat restates the word)
    last_applied = None
    for i, (t, _, text, qpm) in enumerate(ev):
        if qpm:
            marks.append([t, float(qpm)]); prev = qpm; base = qpm; last_applied = None
            if first is None: first = qpm
            continue
        effects = classify(text)
        key = tuple(x for x in effects if x[0] in ("tempo", "rel", "relOrTempo"))
        word = re.sub(r"[^a-zà-ÿ ]", "", text.lower()).strip()
        # the editor's metronome mark realises a word printed at, just before or just after it
        near_count = next((e for e in counted if t - 8 <= e[0] <= t + 4), None)
        if near_count and key:
            heading_q.setdefault(key, float(near_count[3]))
        if round(t, 3) in counted_at:
            continue                                      # a metronome mark at the same place wins
        if key and key in heading_q and not near_count:
            # the same heading again (a written-out repeat, a second staff): the tempo its mark set
            q = heading_q[key]
            if q != prev: marks.append([t, q]); prev = q; base = q
            last_applied = (key, word)
            continue
        num, den = meter_at(t)[1:]
        for e in effects:
            kind = e[0]
            if kind == "relOrTempo":
                e = ("rel", e[1]) if prev else ("tempo", e[2]); kind = e[0]
            if kind in ("tempo", "rel") and near_count:
                continue
            if kind == "tempo":
                q = float(e[1] * (F(cur["wordBeatQ"]) if "wordBeatQ" in cur else beat_q(num, den)))
                marks.append([t, q]); prev = q; base = q; last_applied = (key, word)
                if first is None: first = q
            elif kind == "rel":
                if (key, word) == last_applied:
                    continue                              # "più lento" restated after a rit.: not slower again
                                                          # (a different word, più animato → più mosso, steps on)
                if prev is None:                          # no opening tempo word: the calibration sets the level
                    prev = base = first = guess; marks.append([0.0, guess])
                q = prev * e[1]
                # a slower section followed by "poco a poco accelerando" whose first metronome count is printed:
                # that count is the slower section's tempo (Rach op.23/5 "Un poco meno mosso")
                if e[1] < 1:
                    for t2, _, text2, _q in ev[i + 1:]:
                        if t2 > t + 96 or _q: break
                        if any(x[0] == "accel" for x in classify(text2)):
                            nxt = next((x for x in counted if t2 - 1e-6 <= x[0] <= t2 + 4), None)
                            if nxt: q = float(nxt[3])
                            break
                marks.append([t, q]); prev = q; last_applied = (key, word)
            elif kind == "tempoI" and first:
                marks.append([t, float(first)]); prev = first; base = first; last_applied = None
            elif kind == "atempo" and base and prev != base:
                marks.append([t, float(base)]); prev = base; last_applied = None
    if marks:
        clean = []
        for m in sorted(marks):
            if clean and abs(clean[-1][0] - m[0]) < 1e-6: clean[-1] = m
            elif not clean or abs(clean[-1][1] - m[1]) > 1e-6: clean.append(m)
        marks = clean
    if ramp_at and marks:
        out = []
        for m in marks:
            if out and round(m[0], 3) in ramp_at and m[0] - out[-1][0] >= 1:
                q0 = out[-1][1]
                n = int(min(m[0] - out[-1][0], 2 * meter_at(m[0])[1] * 4 / meter_at(m[0])[2]))   # over ≤ 2 bars
                t0 = m[0] - n
                for j in range(0, n):
                    out.append([t0 + j, q0 + (m[1] - q0) * j / n])
            out.append(m)
        marks = out
    if marks and marks[0][0] > 0 and any(e[3] for e in ev) and not any(e[3] for e in ev if e[0] <= 1e-6):
        marks.insert(0, [0.0, marks[0][1]])
    if True:
        if not marks or marks[0][0] > 0:
            num, den = times[0][1:]
            guessed = not marks
            marks.insert(0, [0.0, marks[0][1] if marks else float(84 * beat_q(num, den))])
    # calibrate to the curated typical duration
    def dur(ms):
        s = 0.0
        for i, (t, q) in enumerate(ms):
            t2 = ms[i + 1][0] if i + 1 < len(ms) else end
            s += max(0.0, t2 - t) * 60.0 / q
        return s
    target = cur.get("durationSec")
    scale = 1.0
    if target:
        lo, hi = (0.25, 4.0) if guessed else (0.6, 1.6)
        scale = min(hi, max(lo, dur(marks) / target))
    tm = [[round(t, 4), round(q * scale, 1)] for t, q in marks]
    return tm, round(dur(tm), 1)


def performance_tempo(perf_dir, end, target):
    """Per-bar tempo from real performances (ASAP: aligned downbeats of many pianists' MIDI recordings).
    Each bar gets the median of the pianists' durations for that bar, so the rubato, the rushed runs and
    the held cadenzas are theirs, not rules; the whole is scaled to the curated typical duration."""
    import glob, statistics
    import mido
    d = os.path.join(HERE, perf_dir)
    m = mido.MidiFile(os.path.join(d, "midi_score.mid"))
    tempos = sorted((t, msg.tempo) for tr in m.tracks for t, msg in _abs(tr) if msg.type == "set_tempo")
    def sec2q(sec):
        acc, prev, cur = 0.0, 0, 500000
        for tick, tempo in tempos + [(10 ** 12, None)]:
            seg = (tick - prev) / m.ticks_per_beat * cur / 1e6
            if acc + seg >= sec:
                return (prev + (sec - acc) * 1e6 / cur * m.ticks_per_beat) / m.ticks_per_beat
            acc += seg; prev = tick; cur = tempo or cur
    def downbeats(f):
        return [float(l.split("\t")[0]) for l in open(f) if l.strip() and l.split("\t")[2].startswith("db")]
    Q = [round(sec2q(s), 3) for s in downbeats(os.path.join(d, "midi_score_annotations.txt"))]
    perfs = [downbeats(f) for f in sorted(glob.glob(os.path.join(d, "*_annotations.txt")))
             if not os.path.basename(f).startswith("midi_score")]
    perfs = [p for p in perfs if len(p) == len(Q)]
    marks = []
    for k in range(len(Q) - 1):
        sec = statistics.median(p[k + 1] - p[k] for p in perfs)
        marks.append([Q[k], (Q[k + 1] - Q[k]) * 60 / sec])
    marks.insert(0, [0.0, marks[0][1]])
    def dur(ms):
        return sum(max(0.0, (ms[i + 1][0] if i + 1 < len(ms) else end) - t) * 60.0 / q for i, (t, q) in enumerate(ms))
    scale = dur(marks) / target if target else 1.0
    tm = [[round(t, 4), round(q * scale, 1)] for t, q in marks]
    return tm, round(dur(tm), 1), len(perfs)


def section_tempo(d, perf_dir):
    """Tempo per section from real performances, changing only where the edition prints a tempo word
    (tempo heading, relative word, a tempo, Tempo I): inside a section the beat stays steady (the user's
    rule: no tempo movement the score does not ask for), and printed rit./accel./fermatas stay with the
    renderer. Each section's tempo is the median of the pianists' median bar tempos there, so their
    ritardandos and held bars do not drag it down (Ballade 4: one Mutopia tempo for the whole piece made
    the introduction ~45% faster than all 12 ASAP pianists)."""
    import statistics
    end = max(n[1] + n[3] for n in d["perf"])
    bars, _, _ = performance_tempo(perf_dir, end, None)
    cuts = sorted({0.0} | {round(t, 4) for t, w in [(x[0], x[1]) for x in d["text"]] + [(x[0], x[1]) for x in d["tempo"] if x[1]]
                           if {e[0] for e in classify(w)} & {"tempo", "rel", "relOrTempo", "tempoI", "atempo"}})
    cuts = [c for c in cuts if c < end] + [end]
    tm = []
    for a, b in zip(cuts, cuts[1:]):
        qs = [bars[i][1] for i in range(len(bars)) if a - 1e-6 <= bars[i][0] < b - 1e-6]
        if not qs:
            continue
        qpm = round(statistics.median(qs), 1)
        if not tm or abs(tm[-1][1] - qpm) > 0.05:
            tm.append([a, qpm])
    return tm


def _abs(track):
    t = 0
    for msg in track:
        t += msg.time
        yield t, msg


def agogic(d):
    ev = []
    for t, text in [(x[0], x[1]) for x in d["text"]] + [(x[0], x[1]) for x in d["tempo"] if x[1]]:
        kinds = [e[0] for e in classify(text)]
        if "accel" in kinds: ev.append([t, "accel"])
        elif "rit" in kinds: ev.append([t, "rit"])
        elif "atempo" in kinds or "tempoI" in kinds: ev.append([t, "atempo"])
    for n in d["perf"]:
        if n[8] & 32:
            ev.append([n[1], "fermata"])
    out = []
    for e in sorted(ev):
        if not out or out[-1] != e:
            out.append(e)
    return out


def main():
    cfg = json.load(open(os.path.join(HERE, "pieces.json"), encoding="utf-8"))
    cur_all = json.load(open(os.path.join(HERE, "curated.json"), encoding="utf-8"))
    refs = json.load(open(os.path.join(HERE, "refs.json")))
    manifest = []
    for p in cfg["pieces"]:
        pid = p["id"]
        path = os.path.join(LIB, pid, "piece.json")
        d = json.load(open(path, encoding="utf-8"))
        cur = cur_all.get(pid, {})
        src = header_info(os.path.dirname(os.path.join(HERE, "sources", p["source"])))
        if pid == "liszt_campanella":
            src = {"edition": "ASAP dataset score (MuseScore user encoding)", "license": "CC BY-NC-SA 4.0",
                   "encoder": "ASAP (Foscarin et al. 2020)", "mutopiaId": ""}
        d["source"] = src
        for k in ("title", "titleEn", "composer", "collection", "order"):   # catalogue edits need no re-engraving
            if k in p: d[k] = p[k]
        vpath = os.path.join(HERE, "out", "verification", pid + ".json")
        cpath = os.path.join(HERE, "corrections", pid + ".json")
        ncorr = len(json.load(open(cpath))["corrections"]) if os.path.exists(cpath) else 0
        if os.path.exists(vpath):
            v = json.load(open(vpath))
            s = v["summary"]
            conf = round(1 - s["unconfirmedNotes"] / max(1, s["notes"]), 4)
            if v.get("method") == "performances":
                against = [f"ASAP 실제 연주 {s.get('performances', 0)}개"]
            else:
                against = [r["name"] for r in refs.get(pid, [])]
            d["verification"] = {"status": "checked", "notesConfirmed": conf, "refCoverage": s.get("refCoverage"),
                                 "against": against, "corrections": ncorr}
        else:
            d["verification"] = {"status": "singleSource", "notesConfirmed": None, "against": [], "corrections": 0}
        d["text"] = [x for x in d["text"] if not NOISE.match(x[1].strip())]
        if p.get("sectionTempo"):
            d["tempoMap"] = section_tempo(d, p["sectionTempo"])
            end = max(n[1] + n[3] for n in d["perf"])
            d["durationHintSec"] = round(sum(max(0.0, (d["tempoMap"][i + 1][0] if i + 1 < len(d["tempoMap"]) else end) - t) * 60.0 / q
                                             for i, (t, q) in enumerate(d["tempoMap"])), 1)
            d["tempoSource"] = "score+sections"
            d["agogic"] = agogic(d)
        elif p.get("performances"):
            end = max(n[1] + n[3] for n in d["perf"])
            d["tempoMap"], d["durationHintSec"], npf = performance_tempo(p["performances"], end, cur.get("durationSec"))
            d["tempoSource"] = f"performances:{npf}"
            d["agogic"] = [e for e in agogic(d) if e[1] == "fermata"]   # the pianists' timing already holds the rest
        else:
            d["tempoMap"], d["durationHintSec"] = build_tempo(d, cur)
            d["tempoSource"] = "score"
            if p.get("tempoOverride"):
                # sections where the edition's tempo is far from what pianists play (measured on the ASAP
                # performances, tools/perfcal; e.g. the Tempest's recitatives, the Pathétique's Allegro):
                # [[q, qpm], …] replace the tempo of the section starting at q
                tm = {round(t, 3): q for t, q in d["tempoMap"]}
                for t, q in p["tempoOverride"]:
                    tm[round(t, 3)] = q
                d["tempoMap"] = [[t, q] for t, q in sorted(tm.items())]
                end = max(n[1] + n[3] for n in d["perf"])
                d["durationHintSec"] = round(sum(max(0.0, (d["tempoMap"][i + 1][0] if i + 1 < len(d["tempoMap"]) else end) - t) * 60.0 / q
                                                 for i, (t, q) in enumerate(d["tempoMap"])), 1)
                d["tempoSource"] = "score+measured"
            d["agogic"] = agogic(d)
        d["touch"] = touch_rows(d)
        d["defaultQPM"] = d["tempoMap"][0][1]
        d["startDyn"] = cur.get("startDyn", "mf")
        d["character"] = cur.get("character", "")
        json.dump(d, open(path, "w", encoding="utf-8"), separators=(",", ":"), ensure_ascii=False)
        manifest.append({k: d[k] for k in ("id", "title", "titleEn", "composer", "collection", "order",
                                           "verification", "durationHintSec", "character", "source")})
        print(f"{pid:22s} {d['durationHintSec']:6.0f}s  qpm0 {d['defaultQPM']:6.1f}  marks {len(d['tempoMap'])}  "
              f"agogic {len(d['agogic'])}  verif {d['verification']['notesConfirmed']}")
    json.dump({"pieces": manifest}, open(os.path.join(LIB, "manifest.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
