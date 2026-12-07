"""Stamp each built piece.json with source credits, verification result, tempo map and agogic events,
then write the library manifest (build time only; run after build_library.py and the verifiers).

tempoMap  [[t, qpm]]  quarter-notes per minute from t (performance quarters) on. Built from the
          editor's hidden MIDI metronome marks when present, else from tempo words (Lento, Allegro…)
          relative to the meter's beat; then scaled so the whole piece lasts about curated durationSec.
agogic    [[t, kind]] kind in rit | accel | atempo | fermata — shaped by the playback engine.
"""
import json, os, re, sys
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
LIB = os.path.join(ROOT, "App", "Moonlight", "Resources", "Library")

WORDS = [("prestissimo", 200), ("presto", 172), ("vivace", 150), ("allegro", 128), ("allegretto", 108),
         ("moderato", 96), ("andantino", 84), ("andante", 76), ("larghetto", 64), ("adagio", 58),
         ("lento", 52), ("largo", 48), ("grave", 44), ("alla marcia", 100)]
WORDS.sort(key=lambda w: -len(w[0]))
RIT = re.compile(r"\b(rit|riten|ritard|rall|rallent|slentando|calando|smorz|morendo|allargando|retenu|cédez|cedez)", re.I)
ACC = re.compile(r"\b(accel|stretto|stringendo|più mosso|piu mosso|animato|agitato)", re.I)
ATEMPO = re.compile(r"\b(a tempo|tempo i|tempo primo|in tempo)", re.I)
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


def word_tempo(text):
    s = text.lower()
    for w, bpm in WORDS:
        if w in s:
            if "con moto" in s or "mosso" in s and "meno" not in s: bpm *= 1.1
            if "sostenuto" in s or "non troppo" in s or "assai" in s and bpm < 80: bpm *= 0.93
            if "molto" in s and bpm > 100: bpm *= 1.08
            return bpm
    if "meno mosso" in s: return "meno"
    if "più mosso" in s or "piu mosso" in s or "animato" in s or "più animato" in s: return "piu"
    return None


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
    counted = [x for x in d["tempo"] if x[2]]
    if counted:
        for t, text, count, unit in counted:
            marks.append([t, count * unit])
        if marks[0][0] > 0:
            marks.insert(0, [0.0, marks[0][1]])
    else:
        events = [(x[0], x[1]) for x in d["tempo"] if x[1]] + [(x[0], x[1]) for x in d["text"]]
        events.sort()
        first = None; prev = None
        for t, text in events:
            w = word_tempo(text)
            num, den = meter_at(t)[1:]
            if isinstance(w, (int, float)):
                # curated "wordBeatQ": the beat a tempo word refers to, where the meter misleads (Rêverie's
                # "Andantino" in cut time is a quarter-note andantino, not a half-note one)
                qpm = float(w * (F(cur["wordBeatQ"]) if "wordBeatQ" in cur else beat_q(num, den)))
                marks.append([t, qpm]); prev = qpm
                if first is None: first = qpm
            elif w in ("meno", "piu") and prev:
                prev = prev * (0.87 if w == "meno" else 1.15); marks.append([t, prev])
            elif re.search(r"tempo i\b|tempo primo", text.lower()) and first:
                marks.append([t, first]); prev = first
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


def _abs(track):
    t = 0
    for msg in track:
        t += msg.time
        yield t, msg


def agogic(d):
    ev = []
    for t, text in [(x[0], x[1]) for x in d["text"]] + [(x[0], x[1]) for x in d["tempo"] if x[1]]:
        s = text.lower()
        if ATEMPO.search(s): ev.append([t, "atempo"])
        elif RIT.search(s): ev.append([t, "rit"])
        elif ACC.search(s) and not word_tempo(text): ev.append([t, "accel"])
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
        if p.get("performances"):
            end = max(n[1] + n[3] for n in d["perf"])
            d["tempoMap"], d["durationHintSec"], npf = performance_tempo(p["performances"], end, cur.get("durationSec"))
            d["tempoSource"] = f"performances:{npf}"
            d["agogic"] = [e for e in agogic(d) if e[1] == "fermata"]   # the pianists' timing already holds the rest
        else:
            d["tempoMap"], d["durationHintSec"] = build_tempo(d, cur)
            d["tempoSource"] = "score"
            d["agogic"] = agogic(d)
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
