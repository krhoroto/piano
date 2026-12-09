"""Build the listening library (감상) from LilyPond sources — build time only.

For each piece in pieces.json:
  1. copy the Mutopia source folder, convert-ly to 2.24, apply small legacy fix-ups
  2. LilyPond pass 1 (engraving): SVG with tagged note heads (id nK) and markings (class mk, data-k),
     plus a JSON-lines dump of every note/marking as engraved (tools/engrave/hooks.scm)
  3. LilyPond pass 2 (performance order): repeats unfolded, dump only; each unfolded note is mapped
     back to its engraved note head by source location, so the cursor and the sound always agree
  4. write App/Moonlight/Resources/Library/<id>/score.svg + piece.json

Usage: python build_library.py [piece-id ...]
Sources: tools/library/sources/ (fetched by fetch_library_sources.sh).
"""
import json, os, re, shutil, subprocess, sys, tempfile
from collections import defaultdict
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
HOOKS = os.path.join(ROOT, "tools", "engrave")
OUT = os.path.join(ROOT, "App", "Moonlight", "Resources", "Library")

PAPER = r'''
\paper {
  paper-width = 170\mm
  left-margin = 4\mm
  right-margin = 4\mm
  top-margin = 4\mm
  bottom-margin = 6\mm
  indent = 0
  short-indent = 0
  page-breaking = #ly:one-page-breaking
  print-page-number = ##f
  print-all-headers = ##f
  system-system-spacing = #'((basic-distance . 16) (minimum-distance . 12) (padding . 3) (stretchability . 0))
  ragged-bottom = ##t
  ragged-last = ##f
}
\header { title = ##f subtitle = ##f subsubtitle = ##f composer = ##f arranger = ##f opus = ##f piece = ##f
          dedication = ##f poet = ##f meter = ##f instrument = ##f copyright = ##f tagline = ##f footer = ##f }
#(set-global-staff-size 20)
'''

DYN_WORDS = {"ppp", "pp", "p", "mp", "mf", "f", "ff", "fff", "sf", "sfz", "fz", "rfz", "fp", "sfp", "rf"}


def drop_scheme_forms(text, start):
    """Remove every embedded Scheme form beginning with `start` (balanced parentheses)."""
    while True:
        i = text.find(start)
        if i < 0:
            return text
        depth, j = 0, i + 1
        while j < len(text):
            if text[j] == "(": depth += 1
            elif text[j] == ")":
                depth -= 1
                if depth == 0: break
            j += 1
        text = text[:i] + text[j + 1:]


def legacy_fixups(text):
    text = re.sub(r"#\(set-octavation\s+(-?\d+)\)", r"\\ottava #\1", text)
    # The source's own line/page breaks were made for A4: drop them, leaving `{}` so definitions like
    # `mb = \break` stay valid. (They used to become \noBreak, which forbade a break at every line end of
    # an encoding that marks them all — La Campanella's last section came out as one 7000-px system.)
    text = re.sub(r"\\break\b", " {} ", text)          # spaced: "%\\break" must not become a "%{" block comment
    text = re.sub(r"\\applyMusic\s*#unfold-repeats", r"\\unfoldRepeats", text)  # old syntax; 2.24's unfold-repeats takes 2 args
    text = re.sub(r"\\noBreak\b", " {} ", text)        # the edition's fixed line layout overflows our narrower page
    text = re.sub(r"\\pageBreak\b", " {} ", text)
    text = re.sub(r"(?<![\w-])(systems-per-page|max-systems-per-page|min-systems-per-page|system-count|page-count)\s*=\s*#?\s*\d+", "", text)  # one tall page, our line breaks
    text = re.sub(r"^\s*(line-width|ragged-right)\s*=[^\n]*$", "", text, flags=re.M)
    text = re.sub(r"^\s*#\(set-paper-size[^\n]*$", "", text, flags=re.M)
    text = re.sub(r"^\s*#\(set-global-staff-size[^\n]*$", "", text, flags=re.M)
    for start in ("#(override-auto-beam-setting", "#(revert-auto-beam-setting", "#(if (equal? paper-width"):
        text = drop_scheme_forms(text, start)
    return text


def prepare_dir(piece, td):
    src = os.path.join(HERE, "sources", piece["source"])
    sdir = os.path.dirname(src)
    work = os.path.join(td, "src")
    shutil.copytree(sdir, work, ignore_dangling_symlinks=True,
                    ignore=lambda d, fs: [f for f in fs if not (f.endswith((".ly", ".ily", ".lyi")) or os.path.isdir(os.path.join(d, f)))])
    for f in os.listdir(work):
        if f.endswith((".ly", ".ily", ".lyi")):
            p = os.path.join(work, f)
            r = subprocess.run(["convert-ly", "-e", p], capture_output=True, text=True)
            t = open(p, encoding="utf-8", errors="replace").read()
            t = legacy_fixups(t)
            for fx in piece.get("fixups", []):
                if fx.get("file", os.path.basename(src)) == f:
                    n = t.count(fx["from"])
                    assert n == fx.get("count", 1), (piece["id"], fx, n)
                    t = t.replace(fx["from"], fx["to"])
            open(p, "w", encoding="utf-8").write(t)
    main = os.path.join(work, os.path.basename(src))
    return work, main


def make_pass(main, original, dump, unfold, text_unfold=False, free_breaks=False):
    """Write the pass into the main file itself (same name and line numbers in both passes,
    so source locations match between the engraved and the unfolded dump)."""
    t = original
    if unfold and text_unfold:
        # some sources make unfold-repeats abort ("Moment is not increasing"); unfolding the text instead
        # works. Same length, so every source location (line:col) stays identical to the engraved pass.
        t = re.sub(r"\\repeat volta (\d) \{", r"\\repeat unfold \1{", t)
    pre = f'#(define moonlight-dump-path "{dump}") \\include "corrections.ly" '
    pre += ('#(define moonlight-tag-svg #f) \\include "unfold.ly" ' if unfold else '')
    pre += '\\include "hooks.ly"'
    # (top-level \layout must come before the \score to apply.) Notes held across a bar line and tuplets
    # written across bars forbid a line break there; a bar longer than a line (written-out cadenza) has
    # none: both made over-wide systems on our narrow page. Allow those breaks, as editions do.
    lay = '\\context { \\Score \\remove "Forbid_line_break_engraver" } \\context { \\Voice \\override TupletBracket.breakable = ##t }'
    if free_breaks:   # only inside the bars that did not fit: elsewhere lines still end at bar lines
        bars = " ".join(str(b) for b in free_breaks)
        lay += (' \\context { \\Score \\override Beam.breakable = ##t '
                f'\\consists #(moonlight-free-breaks (list {bars})) }}')
    pre += ' \\layout { ' + lay + ' }'
    m = re.search(r'\\version\s+"[^"]*"', t)
    t = (t[:m.end()] + " " + pre + t[m.end():]) if m else pre + " " + t
    t += PAPER
    open(main, "w", encoding="utf-8").write(t)
    return main


def load_corrections(pid):
    p = os.path.join(HERE, "corrections", pid + ".json")
    if not os.path.exists(p):
        return []
    out = []
    for c in json.load(open(p))["corrections"]:
        a = F(c["alter"])
        out.append({**c, "alter": f"{a.numerator}/{a.denominator}" if a.denominator != 1 else str(a.numerator)})
    return out


STAFF_GROUP = re.compile(r'<g class="st">((?:\s*<g transform="translate\([^)]*\)">\s*<line [^>]*/>\s*</g>)+)')
STAFF_LINE = re.compile(r'<g transform="translate\(([\d.\-]+), [\d.\-]+\)">\s*<line [^>]*x2="([\d.]+)" y2="0"\s*/>')


def overflow_of(svg):
    """How far (staff spaces) the widest system runs past the page's right margin; 0 if none does."""
    vb = re.search(r'viewBox="[\d.\-]+ [\d.\-]+ ([\d.]+)', svg)
    right = [float(x) + float(x2) for g in STAFF_GROUP.findall(svg) for x, x2 in STAFF_LINE.findall(g)]
    if not vb or not right:
        return 0.0
    return max(0.0, max(right) - (float(vb.group(1)) - 1.5))


def overflow(td):
    return max([overflow_of(open(os.path.join(td, f), encoding="utf-8").read())
                for f in os.listdir(td) if f.startswith("out1") and f.endswith(".svg")] or [0.0])


NOTE_HEAD = re.compile(r'<g class="nh"[^>]*data-m="(\d+)"[^>]*>\s*<g transform="translate\(([\d.\-]+), ([\d.\-]+)\)">')


def wide_bars(td):
    """Bar numbers printed on systems that run past the right margin."""
    out = set()
    for f in os.listdir(td):
        if not (f.startswith("out1") and f.endswith(".svg")):
            continue
        svg = open(os.path.join(td, f), encoding="utf-8").read()
        vbw = float(re.search(r'viewBox="[\d.\-]+ [\d.\-]+ ([\d.]+)', svg).group(1))
        staves = []
        for g in STAFF_GROUP.findall(svg):
            ys = [float(y) for y in re.findall(r'translate\([\d.\-]+, ([\d.\-]+)\)', g)]
            right = max(float(x) + float(x2) for x, x2 in STAFF_LINE.findall(g))
            staves.append([min(ys), max(ys), right])
        staves.sort()
        merged = []
        for st in staves:
            if merged and abs(merged[-1][0] - st[0]) < 0.5:
                merged[-1][1] = max(merged[-1][1], st[1]); merged[-1][2] = max(merged[-1][2], st[2])
            else:
                merged.append(st)
        systems = [(merged[i][0], merged[i + 1][1], max(merged[i][2], merged[i + 1][2]))
                   for i in range(0, len(merged) - 1, 2)]
        for m, x, y in NOTE_HEAD.findall(svg):
            y = float(y)
            s_ = min(systems, key=lambda s: 0 if s[0] <= y <= s[1] else min(abs(y - s[0]), abs(y - s[1])))
            if s_[2] > vbw - 1.5:
                out.add(int(m))
    return sorted(out)


def fit_width(svg):
    """Last resort for a bar that cannot be broken: widen the page so nothing is cut off (scales it down)."""
    ex = overflow_of(svg)
    if ex <= 0:
        return svg
    m = re.search(r'width="([\d.]+)mm"(.*?)viewBox="([\d.\-]+) ([\d.\-]+) ([\d.]+) ([\d.]+)"', svg, re.S)
    w_mm, vbw = float(m.group(1)), float(m.group(5))
    nw = vbw + ex + 0.5
    return (svg[:m.start()] + f'width="{w_mm * nw / vbw:.2f}mm"{m.group(2)}viewBox="{m.group(3)} {m.group(4)} {nw:.2f} {m.group(6)}"'
            + svg[m.end():])


def run_ly(path, outdir, backend):
    r = subprocess.run(["lilypond", "-I", HOOKS, f"-dbackend={backend}", "-dno-point-and-click",
                        "-o", outdir, path], capture_output=True, text=True, cwd=os.path.dirname(path))
    errs = [l for l in r.stderr.splitlines() if re.search(r"(^|: )(fatal )?error:", l) and "output-stencils" not in l
            and "init.ly:65" not in l and "failed files" not in l]
    return r, errs


def read_dump(path):
    """The dump of the piece's score. A \\score inside a \\markup (a chord quoted in a text) is engraved
    as a score of its own; its notes start at time 0 and were played at the start of the piece (Ballade 1).
    Each score's section begins with a {"kind":"score"} line: keep the one with the most notes."""
    sections = [[]]
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.strip()
        if not line:
            continue
        r = json.loads(line)
        if r.get("kind") == "score":
            if sections[-1]: sections.append([])
            continue
        sections[-1].append(r)
    rows = max(sections, key=lambda rows: sum(1 for r in rows if r.get("kind") == "note"))
    attach_articulations(rows)
    return rows


def attach_articulations(rows):
    """LilyPond 2.24 reports articulations (staccato, accent, fermata …) as events of their own ("art" rows,
    from the script grobs) rather than inside the note event: put each into the "a" list of the notes of the
    same voice at that instant, or, for one on a rest (a fermata over a rest), the notes that end there.
    Before this every library piece played without its staccatos, accents and fermatas."""
    notes = [r for r in rows if r.get("kind") == "note"]
    at, ends = defaultdict(list), defaultdict(list)
    for n in notes:
        n.setdefault("a", [])
        at[(n["t"], n["g"], n["s"], n["v"])].append(n)
        if F(n["g"]) == 0:
            ends[(F(n["t"]) + F(n["d"]), n["s"], n["v"])].append(n)
    for r in rows:
        if r.get("kind") != "art":
            continue
        hit = at.get((r["t"], r["g"], r["s"], r["v"])) or (ends.get((F(r["t"]), r["s"], r["v"]), []) if r["a"] == "fermata" else [])
        for n in hit:
            if r["a"] not in n["a"]:
                n["a"].append(r["a"])


def repeat_segments(rows):
    """Performance order from the repeat structure as engraved (folded pass): [(a, b)] score-time spans
    (whole notes). Volta repeats with alternatives, repeat bar lines; None when there are no repeats."""
    ev, seen = [], set()
    for r in rows:
        if r.get("kind") not in ("rep", "repbar"):
            continue
        key = (r["kind"], r["t"], r.get("cmd"), r.get("dir"), r.get("nums"), r.get("bar"))
        if key in seen:
            continue
        seen.add(key)
        ev.append(r)
    if not ev:
        return None
    # repeat events (\repeat volta) and Score.repeatCommands (set by the same repeats, or by hand in
    # older sources): both are read, duplicates collapse
    starts, ends, voltas, open_v = [], [], [], {}
    for r in ev:
        t = F(r["t"])
        c = r.get("cmd", "")
        if c in ("start", "end", "volta"):
            if c == "start": starts.append(t)
            # return-count 0 (\repeat volta 1): old sources (2.6) wrote that for a printed repeat sign
            elif c == "end": ends.append((t, max(1, int(r.get("n", 1)))))
            elif c == "volta":
                nums = tuple(int(x) for x in re.findall(r"\d+", r.get("nums", "")))
                if r.get("dir") == -1: open_v[nums] = t
                elif r.get("dir") == 1 and nums in open_v: voltas.append((open_v.pop(nums), t, nums))
        else:
            if r["kind"] == "repbar":
                b = r.get("bar", "")
                if b.endswith(":") : starts.append(t)
                if b.startswith(":"): ends.append((t, 1))
            else:
                if "start-repeat" in c: starts.append(t)
                if "end-repeat" in c: ends.append((t, 1))
                for m in re.finditer(r'\(volta\s+("[^"]*"|#f)', c):
                    for k in list(open_v): voltas.append((open_v.pop(k), t, k))
                    nums = tuple(int(x) for x in re.findall(r"\d+", m.group(1)))
                    if nums: open_v[nums] = t
    if not ends:
        return None
    ends = sorted({t: n for t, n in sorted(ends)}.items())
    starts = sorted(set(starts))
    voltas = sorted(set(voltas))
    segs, cur, last_end = [], F(0), F(0)
    for e, n in ends:
        if e <= cur:
            continue
        s0 = max([x for x in starts if last_end <= x < e], default=last_end)
        mine = [v for v in voltas if s0 <= v[0] <= e]
        if s0 > cur: segs.append((cur, s0))
        if mine:
            a1 = min(v[0] for v in mine)
            after = max(v[1] for v in mine)
            # alternatives that follow the end sign (2nd ending) belong to this repeat too
            mine += [v for v in voltas if e <= v[0] <= after + F(1, 1000000) and v not in mine]
            after = max(v[1] for v in mine)
            for k in range(1, n + 2):
                segs.append((s0, a1))
                alt = [v for v in mine if k in v[2]] or [max(mine, key=lambda v: v[0])]
                segs.append((alt[0][0], alt[0][1]))
            cur = max(after, e)
        else:
            for _ in range(n + 1):
                segs.append((s0, e))
            cur = e
        last_end = cur
    segs.append((cur, None))
    return [(a, b) for a, b in segs if b is None or b > a]


def unfold_rows(rows, segs):
    """Rows of the folded dump laid out in performance order (score-time segments)."""
    out, t0 = [], F(0)
    end_all = max((F(r["t"]) + F(r.get("d", "0")) for r in rows if "t" in r), default=F(0))
    for a, b in segs:
        b = end_all + 1 if b is None else b
        for r in rows:
            if "t" not in r or r.get("kind") in ("rep", "repbar"):
                if "t" not in r and t0 == 0: out.append(r)          # ties etc. (by note id)
                continue
            t = F(r["t"])
            if not (a <= t < b):
                continue
            c = dict(r)
            c["t"] = str(t0 + t - a)
            if c.get("t2") not in (None, "null"):
                c["t2"] = str(t0 + min(F(c["t2"]), b) - a)
            out.append(c)
        t0 += b - a
    return out


def q(x):
    """whole-note rational string → quarter notes (Fraction)."""
    return F(x) * 4


def classify_text(r):
    """→ (kind, value) for a text-script: finger / dyn / pedal_down / pedal_up / tempo-ish text."""
    raw, txt = r.get("raw", ""), r.get("text", "").strip()
    if "pedal.Ped" in raw:
        return "pedal", 1
    if "pedal.*" in raw:
        return "pedal", 0
    if re.fullmatch(r"[0-5](\s*[-–]?\s*[0-5])*", txt) or "finger-markup" in raw:
        return "finger", txt
    dm = re.search(r"dynamic-markup[^\"]*\"([a-z]+)\"", raw)
    words = txt.split()
    if dm and dm.group(1) in DYN_WORDS:
        return "dyn", dm.group(1)
    if words and words[0] in DYN_WORDS and len(words) == 1:
        return "dyn", words[0]
    return "text", txt


def hand_of_staff(notes):
    """staff id → 0 (R, upper) / 1 (L, lower) by mean pitch."""
    by = defaultdict(list)
    for n in notes:
        by[n["s"]].append(n["p"])
    ranked = sorted(by, key=lambda s: -sum(by[s]) / len(by[s]))
    return {s: (0 if i == 0 else 1) for i, s in enumerate(ranked)}


ART_BITS = {"staccato": 4, "accent": 8, "tenuto": 16, "fermata": 32, "staccatissimo": 64,
            "marcato": 128, "trill": 256, "prall": 1024, "mordent": 2048, "turn": 4096, "portato": 8192}


def extract_marks(rows, hands_):
    """Markings from a dump (engraved or unfolded), times in quarters."""
    dyn, hp, ped, slur, tempo, text, time, trill, arp, breath, finger = [], [], [], [], [], [], [], [], [], [], []
    for r in rows:
        k = r["kind"]
        if k == "dyn":
            if r["text"].strip() in DYN_WORDS:
                dyn.append([float(q(r["t"])), r["text"].strip(), hands_.get(r["s"], 0)])
        elif k in ("hp", "hptext"):
            t2 = float(q(r["t2"])) if r.get("t2") not in (None, "null") else None
            dirn = r["text"]
            if k == "hptext":
                w = r["text"].lower()
                dirn = "cresc" if w.startswith("cresc") else "dim" if (w.startswith("dim") or w.startswith("decresc")) else w
            hp.append([float(q(r["t"])), t2, dirn])
        elif k == "pedal":
            if r.get("type") == "sustain":
                ped.append([float(q(r["t"])), 1 if r["dir"] == -1 else 0])
        elif k == "slur":
            t2 = float(q(r["t2"])) if r.get("t2") not in (None, "null") else None
            slur.append([float(q(r["t"])), t2, r["x"], 1 if r["text"] == "PhrasingSlur" else 0])
        elif k == "tempo":
            tempo.append([float(q(r["t"])), r["text"], r["count"], float(F(r["unit"]) * 4) if r["unit"] else None])
        elif k == "text":
            kind, val = classify_text(r)
            t = float(q(r["t"]))
            if kind == "pedal": ped.append([t, val])
            elif kind == "dyn": dyn.append([t, val, hands_.get(r["s"], 0)])
            elif kind == "finger": finger.append([t, val])
            elif val: text.append([t, val])
        elif k == "time":
            time.append([float(q(r["t"])), r["num"], r["den"]])
        elif k == "trill":
            trill.append([float(q(r["t"])), float(q(r["t2"])) if r.get("t2") not in (None, "null") else None])
        elif k == "arp":
            arp.append([float(q(r["t"])), hands_.get(r["s"], 0)])
        elif k == "breath":
            breath.append(float(q(r["t"])))
    def dedup(xs):
        seen, out = set(), []
        for x in xs:
            key = json.dumps(x)
            if key not in seen: seen.add(key); out.append(x)
        return sorted(out, key=lambda x: x[0] if isinstance(x, list) else x)
    return {k: dedup(v) for k, v in dict(dyn=dyn, hairpin=hp, pedal=ped, slur=slur, tempo=tempo, text=text, time=time,
                                          trill=trill, arpeggio=arp, breath=breath).items()}


def build(piece, verbose=True):
    with tempfile.TemporaryDirectory() as td:
        work, main = prepare_dir(piece, td)
        for f in ("hooks.ly", "hooks.scm", "unfold.ly"):
            shutil.copy(os.path.join(HOOKS, f), work)
        corr = load_corrections(piece["id"])
        with open(os.path.join(work, "corrections.ly"), "w") as fh:
            fh.write("#(define moonlight-corrections (list\n")
            for c in corr:
                fh.write(f'  (cons "{c["o"]}" (list {c["octave"]} {c["step"]} {c["alter"]}))\n')
            fh.write("))\n")
        d1, d2 = os.path.join(td, "engrave.jsonl"), os.path.join(td, "unfold.jsonl")
        original = open(main, encoding="utf-8").read()
        p1 = make_pass(main, original, d1, False)
        r1, e1 = run_ly(p1, os.path.join(td, "out1"), "svg")
        ex1 = overflow(td) if not e1 else 0.0
        if not e1 and ("cannot find line breaking" in r1.stderr or ex1 > 0):
            # a bar wider than the page (written-out cadenza): try again allowing breaks inside bars; keep
            # whichever engraving overflows less (some encodings break worse that way)
            wide = wide_bars(td) or [0]
            keep = os.path.join(td, "keep1"); os.makedirs(keep, exist_ok=True)
            first = [f for f in os.listdir(td) if f.startswith("out1")] + ([os.path.basename(d1)] if os.path.exists(d1) else [])
            for f in first: shutil.move(os.path.join(td, f), os.path.join(keep, f))
            p1 = make_pass(main, original, d1, False, free_breaks=wide)
            r1b, e1b = run_ly(p1, os.path.join(td, "out1"), "svg")
            ex2 = overflow(td) if not e1b and os.path.exists(d1) else float("inf")
            if ex2 < ex1:
                r1 = r1b
                print(f"{piece['id']}: a bar wider than the page; breaks allowed inside bars {wide[:12]} (overflow {ex1:.1f} -> {ex2:.1f})")
            else:
                for f in [f for f in os.listdir(td) if f.startswith("out1")] + ([os.path.basename(d1)] if os.path.exists(d1) else []):
                    os.remove(os.path.join(td, f))
                for f in first: shutil.move(os.path.join(keep, f), os.path.join(td, f))
                make_pass(main, original, d1, False)
                print(f"{piece['id']}: a bar wider than the page; kept bar-line breaks (overflow {ex1:.1f}, free {ex2:.1f})")
        if e1 or not os.path.exists(d1):
            print(r1.stderr[-4000:]); raise SystemExit(f"engraving failed: {piece['id']}")
        # Performance order: unfold the repeats. Some sources defeat LilyPond's unfold (measurePosition
        # tricks in volta endings, "Moment is not increasing"); then try unfolding the text, and as a last
        # resort play the music once as printed (repeats not taken) — recorded as piece["repeats"].
        A0 = read_dump(d1)
        nA = sum(1 for r in A0 if r["kind"] == "note")
        B0, repeats = None, "none"
        for tu in ([True] if piece.get("textUnfold") else [False, True]):
            if os.path.exists(d2): os.remove(d2)
            p2 = make_pass(main, original, d2, True, tu)
            r2, e2 = run_ly(p2, os.path.join(td, "out2"), "null")
            if e2 or not os.path.exists(d2):
                continue
            cand = read_dump(d2)
            if sum(1 for r in cand if r["kind"] == "note") >= nA * 0.98:
                B0, repeats = cand, ("textUnfold" if tu else "unfold")
                break
        # The repeat structure as engraved. LilyPond's unfold misses repeats written only in a separate
        # skip voice (both endings then play in a row, or the repeat is silently dropped); lay the
        # folded music out in that order ourselves when the two disagree.
        segs = repeat_segments(A0)
        if segs and len(segs) > 1 and not piece.get("noStructuralUnfold"):
            S0 = unfold_rows(A0, segs)
            nS = sum(1 for r in S0 if r["kind"] == "note")
            nB = sum(1 for r in B0 if r["kind"] == "note") if B0 is not None else nA
            if B0 is None or abs(nB - nS) > 0.02 * nS:
                spans = ", ".join(f"{float(a)*4:g}-{'end' if b is None else f'{float(b)*4:g}'}" for a, b in segs)
                print(f"{piece['id']}: repeats laid out from the engraved structure ({repeats}: {nB} notes -> {nS}); quarters {spans}")
                B0, repeats = S0, "structure"
        if B0 is None:
            print(f"{piece['id']}: repeats could not be unfolded; played once as printed")
            B0 = A0
        svgs = sorted(f for f in os.listdir(td) if f.startswith("out1") and f.endswith(".svg"))
        if not svgs:
            print(sorted(os.listdir(td)), r1.stderr[-1500:])
        if len(svgs) != 1:
            raise SystemExit(f"{piece['id']}: expected one SVG page, got {svgs}")
        svg = open(os.path.join(td, svgs[0]), encoding="utf-8").read()
        svg = fit_width(svg)
        if os.environ.get("LYKEEP"): shutil.copytree(td, "/tmp/keep", dirs_exist_ok=True)
        warnings = [l for l in r1.stderr.splitlines() if "warning" in l]
        if os.environ.get("LYWARN"): print("\n".join(warnings))
        A, B = A0, B0

    notesA = [r for r in A if r["kind"] == "note"]
    notesB = [r for r in B if r["kind"] == "note"]
    hands = hand_of_staff(notesA)
    handsB = hand_of_staff(notesB)

    # ties (engraved): continuation notes
    tie_cont = {r["to"] for r in A if r["kind"] == "tie"}
    tie_contB = {r["to"] for r in B if r["kind"] == "tie"}

    # unfolded → engraved note mapping by (source location, pitch), occurrence order within each
    byorigin = defaultdict(list)
    for n in notesA:
        byorigin[(n["o"], n["p"])].append(n["k"])
    used = defaultdict(int)
    kmap = {}
    unmapped = 0
    occ = {}
    for n in notesB:
        if repeats == "structure":           # copies of the engraved notes themselves
            kmap[n["k"]] = n["k"]; continue
        key = (n["o"], n["p"])
        ks = byorigin.get(key)
        if not ks:
            unmapped += 1
            continue
        # the same source note can be engraved more than once (variables reused): cycle through
        i = occ.get(key, 0)
        kmap[n["k"]] = ks[i % len(ks)]
        occ[key] = i + 1

    # articulations per note from note events + scripts
    def flags(n, tc):
        f = 0
        if F(n["g"]) != 0: f |= 1
        if n["k"] in tc: f |= 2
        for a in n["a"]:
            f |= ART_BITS.get(a, 0)
        return f

    # performance notes (unfolded time, quarters)
    perf = []
    for n in notesB:
        if n["k"] not in kmap:
            continue
        t = q(n["t"]); g = q(n["g"])
        perf.append([kmap[n["k"]], float(t), float(g), float(q(n["d"])), n["p"], handsB[n["s"]], n["v"], n["b"], flags(n, tie_contB)])
    perf.sort(key=lambda x: (x[1], x[2], -x[4]))



    mB = extract_marks(B, handsB)
    # bars in performance time: first onset of each (unfolded) bar number occurrence
    bars, last = [], None
    for n in sorted(notesB, key=lambda n: F(n["t"])):
        if n["b"] != last:
            bars.append([float(q(n["t"])), n["b"]]); last = n["b"]

    # engraved notes (for the cursor / hand lookup): k → bar, hand, pitch
    engraved = [[n["k"], float(q(n["t"])), n["p"], hands[n["s"]], n["b"], flags(n, tie_cont)] for n in notesA]

    # svg: minify numbers, retag fingering/pedal markups
    svg = minify_svg(svg)
    mapped = sum(1 for n in notesB if n["k"] in kmap) / max(1, len(notesB))
    if len(notesB) < 0.98 * len(notesA):
        raise SystemExit(f"{piece['id']}: performance pass has {len(notesB)} notes but {len(notesA)} were engraved "
                         "(unfold aborted? try textUnfold)")
    info = {
        "id": piece["id"], "title": piece["title"], "titleEn": piece.get("titleEn", ""), "composer": piece["composer"],
        "collection": piece["collection"], "order": piece.get("order", 0), "durationHintSec": None,
        "source": piece.get("sourceInfo", {}), "verification": piece.get("verification", {"status": "pending"}),
        "defaultQPM": piece.get("qpm"), "character": piece.get("character", ""),
        "engraved": engraved, "perf": perf, "bars": bars, "repeats": repeats, **mB,
        "stats": {"engravedNotes": len(notesA), "performedNotes": len(notesB), "mappedRatio": round(mapped, 4),
                  "unmapped": unmapped, "warnings": len(warnings)},
    }
    od = os.path.join(HERE, "out", "origins"); os.makedirs(od, exist_ok=True)
    json.dump({"origins": {n["k"]: n["o"] for n in notesA}, "ties": [[r["from"], r["to"]] for r in A if r["kind"] == "tie"]},
              open(os.path.join(od, piece["id"] + ".json"), "w"))
    d = os.path.join(OUT, piece["id"]); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, "score.svg"), "w", encoding="utf-8").write(svg)
    json.dump(info, open(os.path.join(d, "piece.json"), "w"), separators=(",", ":"), ensure_ascii=False)
    if verbose:
        print(f"{piece['id']}: engraved {len(notesA)} notes, performed {len(notesB)}, mapped {mapped:.4f}, "
              f"svg {len(svg)//1024} KB, dyn {len(mB['dyn'])} hp {len(mB['hairpin'])} ped {len(mB['pedal'])} "
              f"slur {len(mB['slur'])} tempo {len(mB['tempo'])} text {len(mB['text'])}, warnings {len(warnings)}")
    return info, A


def minify_svg(svg):
    svg = re.sub(r"(?<![\d.])([1-9]\d*\.\d{2})\d+", r"\1", svg)   # keep small scale factors exact
    svg = re.sub(r">\s+<", "><", svg)
    # fingering digits and pedal glyph markups become their own tap kinds
    svg = re.sub(r'data-k="text:([0-5](?:\s*[-–]?\s*[0-5])*)"', r'data-k="finger:\1"', svg)
    svg = svg.replace('data-k="text:pedal.Ped ."', 'data-k="pedal:sustain"').replace('data-k="text:pedal.*"', 'data-k="pedal:release"')
    svg = svg.replace('data-k="text:pedal.Ped"', 'data-k="pedal:sustain"')
    return svg


def main():
    cfg = json.load(open(os.path.join(HERE, "pieces.json"), encoding="utf-8"))
    want = set(sys.argv[1:])
    manifest = []
    for p in cfg["pieces"]:
        if want and p["id"] not in want:
            continue
        info, _ = build(p)
        manifest.append({k: info[k] for k in ("id", "title", "titleEn", "composer", "collection", "order", "verification")})
    if not want:
        json.dump({"pieces": manifest}, open(os.path.join(OUT, "manifest.json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
