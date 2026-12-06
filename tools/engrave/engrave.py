"""Engrave each movement with LilyPond from the Mutopia source (build time only).

Why: the earlier events→music21→Verovio route dropped slurs, staccato, fingering and
other markings (ADR-004). Engraving the *original* LilyPond source keeps every marking
the edition prints. See docs/adr/ADR-006-lilypond-engraving.md.

Steps per movement
  1. take the patched Mutopia .ly (tools/ingest/apply_errata.py: corrections decided by 3-source vote)
  2. convert-ly 2.10 → 2.24, drop obsolete layout lines and the original \\paper/\\score/\\book
  3. append our own \\score: same music variables, a note-head engraver that writes
     data-t (onset, whole notes), data-g (grace), data-p (MIDI pitch), data-m (bar) into the SVG,
     one tall page, narrow line width for an iPad held at the piano
  4. lilypond -dbackend=svg → map note heads to app noteIDs by (onset, pitch) → idmap.json
Output: App/Moonlight/Resources/Notation/<movement>/score.svg + idmap.json
"""
import json, os, re, subprocess, sys, tempfile
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))

ENGRAVER = r'''
#(define moonlight-dump-path "%(dump)s")
\include "hooks.ly"
%% the shared hooks (hooks.scm) tag note heads (class nh, id nK, data-t/g/p/m), staves (st) and every
%% marking (class mk, data-k kind:key) for tap-to-explain; the old per-movement engravers become no-ops
#(define (moonlight-nh-engraver context) (make-engraver))
#(define (moonlight-bar-engraver context) (make-engraver))
#(define (moonlight-staff-engraver context) (make-engraver))
'''


PAPER = r'''
\header { title = ##f subtitle = ##f composer = ##f opus = ##f piece = ##f copyright = ##f tagline = ##f footer = ##f }
\paper {
  paper-width = %(width)s\mm
  left-margin = 4\mm
  right-margin = 4\mm
  top-margin = 4\mm
  bottom-margin = 6\mm
  indent = 0
  page-breaking = #ly:one-page-breaking
  print-page-number = ##f
  system-system-spacing = #'((basic-distance . 16) (minimum-distance . 12) (padding . 3) (stretchability . 0))
  ragged-bottom = ##t
  ragged-last = ##f
}
#(set-global-staff-size %(staff)s)
'''

def prepare(src_text, music_block, width, staff, errata, dump="dump.jsonl"):
    lines = src_text.split("\n")
    # 1. errata on the ORIGINAL file (line/col refer to the Mutopia source, like the app's note `source` field)
    for e in sorted(errata, key=lambda e: (e["line"], e["col"]), reverse=True):
        ln = lines[e["line"] - 1]
        c = e["col"] - 1
        assert ln[c:c + len(e["from"])] == e["from"], (e, ln[c:c + 20])
        lines[e["line"] - 1] = ln[:c] + e["to"] + ln[c + len(e["from"]):]
    text = "\n".join(lines)
    with tempfile.TemporaryDirectory() as td:
        p = os.path.join(td, "x.ly")
        open(p, "w").write(text)
        subprocess.run(["convert-ly", "-e", p], check=True, capture_output=True)
        text = open(p).read()
    # 2. cut the original book/score/paper blocks (everything from the first of them that follows the music)
    cut = min(m.start() for m in re.finditer(r"^\s*\\(book|score|paper)\b", text, re.M) if m.start() > text.find("\\relative"))
    text = text[:cut]
    text = re.sub(r"^.*override-auto-beam-setting.*$", "", text, flags=re.M)
    text = re.sub(r"\\(break|pageBreak|noBreak)\b", "", text)
    return text + ENGRAVER % {"dump": dump} + PAPER % {"width": width, "staff": staff} + music_block

def map_ids(svg, asset):
    """Return (svg with element ids, {elementId: [noteIDs]}, coverage)."""
    L = F(asset["measureLength"])
    pick = F(asset["pickup"]) if asset["pickup"] else F(0)
    by = {}
    for n in asset["notes"]:
        by.setdefault((F(n["onset"]), n["pitch"], bool(n["grace"])), []).append(n["id"])
    vmap = {}
    k = 0
    def repl(m):
        nonlocal k
        attrs = dict(re.findall(r'(data-[a-z]+)="([^"]*)"', m.group(0)))
        t = F(attrs["data-t"]) * 4   # whole notes → quarter notes
        g = F(attrs["data-g"]) != 0
        p = int(attrs["data-p"])
        ids = by.get((t, p, g))
        k += 1
        mid = re.search(r'id="([^"]+)"', m.group(0))
        eid = mid.group(1) if mid else f"h{k}"
        if ids: vmap[eid] = ids
        return m.group(0) if mid else m.group(0).replace('class="nh"', f'class="nh" id="{eid}"', 1)
    svg2 = re.sub(r'<g[^>]*class="nh"[^>]*>', repl, svg)
    mapped = {i for v in vmap.values() for i in v}
    scorable = [n["id"] for n in asset["notes"] if not n["grace"] and not n["tieContinuation"]]
    cover = sum(1 for i in scorable if i in mapped) / max(1, len(scorable))
    return svg2, vmap, cover

def main():
    cfg = json.load(open(os.path.join(HERE, "engrave.json")))
    out_root = os.path.join(ROOT, "App/Moonlight/Resources/Notation")
    for mv in cfg["movements"]:
        src = open(os.path.join(ROOT, "tools/ingest", mv["ly"]), encoding="utf-8").read()
        # the edition's tempo heading (the source keeps it in \header piece, which we do not print)
        mv = dict(mv, score=mv["score"].replace('\\new Staff = "up" <<', '\\new Staff = "up" << { \\tempo "%s" }' % mv["tempo"], 1))
        td_keep = tempfile.mkdtemp()
        with tempfile.TemporaryDirectory() as td:
            ly = prepare(src, mv["score"], cfg["paperWidthMM"], cfg["staffSize"], [],   # errata already applied (sources/patched)
                         os.path.join(td_keep, "dump.jsonl"))
            lp = os.path.join(td, mv["id"] + ".ly")
            open(lp, "w").write(ly)
            r = subprocess.run(["lilypond", "-I", HERE, "-dbackend=svg", "-dno-point-and-click", "-o", os.path.join(td, "out"), lp],
                               capture_output=True, text=True)
            errs = [l for l in r.stderr.splitlines() if re.search(r"(^|: )(fatal )?error:", l)]
            for l in r.stderr.splitlines():
                if "programming error" in l: print("  note:", mv["id"], l.strip())
            if r.returncode != 0 or errs:
                print(r.stderr[-3000:]); sys.exit(f"lilypond failed for {mv['id']}")
            svgs = sorted(f for f in os.listdir(td) if f.endswith(".svg"))
            assert len(svgs) == 1, svgs
            svg = open(os.path.join(td, svgs[0])).read()
        asset = json.load(open(os.path.join(ROOT, "MoonlightCore/Sources/MoonlightCore/Resources/Scores", mv["id"] + ".json")))
        svg, vmap, cover = map_ids(svg, asset)
        sys.path.insert(0, os.path.join(ROOT, "tools", "library"))
        from build_library import minify_svg      # same number rounding + finger/pedal tap kinds as the library
        svg = minify_svg(svg)
        # markings with their score time (quarters) for the expressive playback engine (ADR-007)
        from build_library import read_dump, hand_of_staff, extract_marks
        rows = read_dump(os.path.join(td_keep, "dump.jsonl"))
        hands = hand_of_staff([r for r in rows if r["kind"] == "note"])
        marks = extract_marks(rows, hands)
        from stamp_library import agogic, word_tempo, NOISE
        marks["text"] = [x for x in marks["text"] if not NOISE.match(x[1].strip())]
        marks["agogic"] = agogic({"text": marks["text"], "tempo": [], "perf": []})
        # tempo words inside the movement (mvt.3 "Adagio" … "Tempo I") as factors of the heading tempo
        head = word_tempo(mv["tempo"]); fac = [[0.0, 1.0]]
        for t, text in marks["text"]:
            w = word_tempo(text)
            if isinstance(w, (int, float)) and head: fac.append([t, round(w / head, 3)])
            elif re.search(r"tempo i\b|tempo primo", text.lower()): fac.append([t, 1.0])
        marks["tempoFactors"] = fac
        marks["startDyn"] = mv.get("startDyn", "p")
        d = os.path.join(out_root, mv["id"]); os.makedirs(d, exist_ok=True)
        for f in os.listdir(d): os.remove(os.path.join(d, f))
        open(os.path.join(d, "score.svg"), "w").write(svg)
        json.dump({"movement": mv["id"], "engraver": "LilyPond " + subprocess.run(["lilypond", "--version"], capture_output=True, text=True).stdout.split("\n")[0].split()[2],
                   "noteIdCoverage": round(cover, 4), "elementToNoteIDs": vmap}, open(os.path.join(d, "idmap.json"), "w"))
        json.dump(marks, open(os.path.join(d, "marks.json"), "w"), separators=(",", ":"), ensure_ascii=False)
        print(mv["id"], "bytes", len(svg), "heads", svg.count('class="nh"'), "coverage", round(cover, 4))

if __name__ == "__main__":
    main()
