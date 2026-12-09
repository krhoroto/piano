#!/usr/bin/env python3
"""Whole-library playback audit (build time): flags anything that would make 감상 start in the wrong
place, play bars out of order, double notes, stall, or run far from a typical performance length.
    python3 audit_library.py [Library dir]   → one line per finding, exit 1 if any ERROR."""
import json, os, re, sys
from collections import Counter, defaultdict
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from directions import classify

LIB = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "../../App/Moonlight/Resources/Library")
SRC = os.path.join(os.path.dirname(__file__), "sources")
pieces = json.load(open(os.path.join(os.path.dirname(__file__), "pieces.json")))["pieces"]
curated = json.load(open(os.path.join(os.path.dirname(__file__), "curated.json")))
errors = 0

def report(level, pid, msg):
    global errors
    if level == "ERROR": errors += 1
    print(f"{level:5} {pid}: {msg}")

def source_text(piece):
    """the piece's LilyPond source and the files beside it (includes)."""
    src = piece.get("source", "")
    d = os.path.dirname(os.path.join(SRC, src))
    if not src or not os.path.isdir(d): return ""
    out = ""
    for f in sorted(os.listdir(d)):
        if f.endswith((".ly", ".ily", ".lyi")):
            out += open(os.path.join(d, f), encoding="utf-8", errors="replace").read()
    return out

def seconds(d, end_q):
    """performance length at the printed tempi (quarters → s)."""
    if d.get("tempoMap"):
        pts = sorted((a, b) for a, b in d["tempoMap"])
        s = 0.0
        for i, (q0, qpm) in enumerate(pts):
            q1 = pts[i + 1][0] if i + 1 < len(pts) else end_q
            if q1 > q0: s += (min(q1, end_q) - q0) * 60 / qpm
        return s
    tempo = sorted((r[0], r[2] * (r[3] or 1) * 4 / 4) for r in d.get("tempo", []) if r[2])
    qpm0 = d.get("defaultQPM") or (tempo[0][1] if tempo else 80)
    pts = [(0.0, tempo[0][1] if tempo and tempo[0][0] < 0.01 else qpm0)] + [t for t in tempo if t[0] >= 0.01]
    s = 0.0
    for i, (q0, qpm) in enumerate(pts):
        q1 = pts[i + 1][0] if i + 1 < len(pts) else end_q
        if q1 > q0: s += (min(q1, end_q) - q0) * 60 / qpm
    return s

for piece in pieces:
    pid = piece["id"]
    path = os.path.join(LIB, pid, "piece.json")
    if not os.path.exists(path):
        report("ERROR", pid, "piece.json missing"); continue
    d = json.load(open(path))
    eng = {r[0]: r for r in d["engraved"]}          # k, t, pitch, hand, bar, flags
    perf = d["perf"]                                 # k, t, grace, dur, pitch, hand, voice, bar, flags
    if not perf:
        report("ERROR", pid, "no notes"); continue
    # 1. start: the first notes played are the first notes printed
    t0 = min(r[1] for r in perf)
    first = [r for r in perf if r[1] - t0 < 1e-6]
    first_eng_t = min(r[1] for r in d["engraved"])
    for r in first:
        e = eng.get(r[0])
        if e and e[1] - first_eng_t > 1e-6:
            report("ERROR", pid, f"first sound k{r[0]} p{r[4]} is printed at q={e[1]} bar {e[4]} (not the opening)")
    if t0 > 0.01: report("WARN", pid, f"performance starts at q={t0}")
    # 2. engraved: every note sits inside its own bar (a stray score dumped at t=0 does not)
    barq = defaultdict(list)
    for r in d["engraved"]: barq[r[4]].append(r[1])
    starts = {b: min(v) for b, v in barq.items()}
    order = sorted(starts, key=lambda b: starts[b])
    for i in range(1, len(order)):
        if order[i] < order[i - 1] and order[i] > 0:
            report("ERROR", pid, f"bar {order[i]} printed before bar {order[i-1]} (q={starts[order[i]]})"); break
    # 3. every printed note is played (at least once)
    played = Counter(r[0] for r in perf)
    missing = [k for k in eng if not played[k]]
    if missing: report("ERROR" if len(missing) > 3 else "WARN", pid, f"{len(missing)} printed notes never played (e.g. k{missing[:5]})")
    # 4. bar order while playing: forward by one, or back to a repeat start
    seq = []
    for r in sorted(perf, key=lambda r: r[1]):
        if not seq or seq[-1][1] != r[7]: seq.append((r[1], r[7]))
    back = [(a, b, t) for (ta, a), (t, b) in zip(seq, seq[1:]) if b < a]
    skips = [(a, b, t) for (ta, a), (t, b) in zip(seq, seq[1:]) if b > a + 1]
    rep = d.get("repeats")
    src = source_text(piece)
    has_alt = bool(re.search(r"\\alternative|\\volta|repeatCommands", src))
    has_repeat = bool(re.search(r"\\repeat\s+volta", src)) or has_alt or bool(re.search(r'\\bar\s*"[^"]*:', src))  # repeat barlines (\bar ":|") without \repeat
    if rep == "none" and has_alt:
        report("ERROR", pid, "repeats with 1st/2nd endings could not be unfolded: both endings play in a row")
    elif rep == "none" and has_repeat:
        report("WARN", pid, "repeat signs not taken (played once as printed)")
    taken = len(perf) > len(eng) * 1.02 or back
    if has_repeat and rep != "none" and not taken:
        report("WARN", pid, f"source has repeats but playback never jumps back (repeats={rep})")
    if back and not has_repeat and not re.search(r"\\repeat", src):
        report("ERROR", pid, f"jumps back without a repeat: {back[:3]}")
    big = [s for s in skips if s[1] - s[0] > 2]
    if big: report("WARN", pid, f"{len(big)} forward bar jumps (volta skips?) e.g. {big[:3]}")
    # 5. doubled strikes: same pitch struck twice at the same instant
    strikes = Counter((round(r[1] + r[2], 4), r[4]) for r in perf if not (r[8] & 2))
    dup = sum(c - 1 for c in strikes.values() if c > 1)
    if dup > 20: report("INFO", pid, f"{dup} unisons between voices (played as one strike by the renderer)")
    # 6. silence: gaps with nothing sounding
    ev = sorted((r[1], r[1] + r[3]) for r in perf)
    end = ev[0][1]; gaps = []
    for a, b in ev[1:]:
        if a - end > 4: gaps.append((round(end, 2), round(a - end, 2)))
        end = max(end, b)
    if gaps: report("WARN", pid, f"{len(gaps)} long silences (q, length): {gaps[:3]}")
    # 7. length vs a typical performance
    endq = max(r[1] + r[3] for r in perf)
    sec = seconds(d, endq)
    typ = curated.get(pid, {}).get("durationSec") or d.get("durationHintSec")
    if typ:
        ratio = sec / typ
        if ratio < 0.6 or ratio > 1.6:
            report("ERROR" if ratio < 0.45 or ratio > 2.2 else "WARN", pid, f"length at printed tempo {sec:.0f}s vs typical {typ:.0f}s (x{ratio:.2f}, repeats={rep})")
    # 8. tempo map
    for r in d.get("tempo", []):
        if r[2] and not (20 <= r[2] <= 330): report("WARN", pid, f"odd tempo {r}")
    # 9. every written direction must be played (user rule 2026-12-07: tempo words, meno mosso, legatissimo …)
    measured = str(d.get("tempoSource", "")).startswith("performances")
    tm = sorted(d.get("tempoMap", []))
    ag = d.get("agogic", []); tc = d.get("touch", [])
    counted = [r[0] for r in d.get("tempo", []) if r[2]]
    def near(rows, t, k=None, lo=0.01, hi=0.01):
        return any(t - lo <= r[0] <= t + hi and (k is None or r[1] == k) for r in rows)
    dirs = [(x[0], x[1]) for x in d.get("text", [])] + [(x[0], x[1]) for x in d.get("tempo", []) if x[1]]
    for t, txt in dirs:
        eff = classify(txt)
        if not eff:
            report("ERROR", pid, f"direction not understood by playback (add it to tools/library/directions.py): {txt!r} at q{t}"); continue
        for e in eff:
            if e[0] == "touch" and e[1] != "trecorde" and not near(tc, t, e[1]):
                report("ERROR", pid, f"{txt!r} at q{t}: no '{e[1]}' touch row")
            elif e[0] in ("cresc", "dim") and not near(tc, t, e[0]):
                report("ERROR", pid, f"{txt!r} at q{t}: no {e[0]} ramp")
            elif e[0] in ("rit", "accel", "atempo", "tempoI") and not measured:
                kind = "atempo" if e[0] == "tempoI" else e[0]
                # "a tempo" where the tempo never left needs nothing; a tempo point there counts too
                if not near(ag, t, kind) and not near(tm, t, None, 0.01, 4) and kind != "atempo":
                    report("ERROR", pid, f"{txt!r} at q{t}: no {kind} in playback")
            elif e[0] in ("tempo", "rel", "relOrTempo") and not measured:
                if not near(tm, t, None, 8, 4) and not any(t - 8 <= c <= t + 4 for c in counted):
                    again = any(t2 < t and t - t2 <= 64 and classify(x2) == eff for t2, x2 in dirs)
                    level = "WARN" if e[0] == "rel" and not again else "INFO"   # restated heading: same tempo again
                    report(level, pid, f"{txt!r} at q{t}: tempo map does not change here")
    print(f"ok    {pid}: {len(perf)} notes, {len(seq)} bar visits, back-jumps {len(back)}, repeats={rep}, ~{sec:.0f}s" + (f" (typ {typ:.0f}s)" if typ else ""))
print(f"\n{errors} errors")
sys.exit(1 if errors else 0)
