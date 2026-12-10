"""Minimal LilyPond-subset interpreter for the Mutopia Moonlight Sonata sources.

Why this exists (see docs/adr/ADR-003-score-ingest.md):
  * LilyPond itself could not be executed in the build environment, and
    python-ly's MusicXML export crashes on these 2.10-era files.
  * We therefore interpret the *engraving source* directly. Output is a list of
    score events (pitch, rational onset in quarter notes, duration, staff,
    voice, tie, grace, fingering, articulation, source line:col).
  * Correctness is NOT assumed: every measure is cross-checked against an
    independent encoding (Durand 1915 / kernScores) by verify_scores.py, and
    only matching measures are marked verified.

Supported: \\relative, Dutch note names, chords, durations (dots, *n/m),
ties, \\times/\\tuplet, \\grace/\\appoggiatura/\\acciaccatura, << { } \\\\ { } >>,
\\context/\\new Voice|Staff, \\change Staff, \\repeat volta + \\alternative,
\\partial, \\key, \\time, \\clef, fingering (-N ^N _N, text "5 - 4"),
articulations, dynamics, sustain pedal post-events, variables and
user-defined music functions (args skipped).
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from fractions import Fraction as F
from typing import Optional

STEPS = "cdefgab"
STEP_SEMI = [0, 2, 4, 5, 7, 9, 11]
DYNAMICS = {"ppp", "pp", "p", "mp", "mf", "f", "ff", "fff", "sf", "sfz", "fp", "sfp", "rfz", "fz"}
ARTIC_CMDS = {"fermata", "trill", "staccato", "accent", "tenuto", "marcato", "staccatissimo", "turn", "mordent", "prall"}
SHORT_ARTIC = {".": "staccato", ">": "accent", "-": "tenuto", "^": "marcato", "!": "staccatissimo", "_": "portato"}
# commands that take no music argument and produce nothing we care about
ZERO_ARG = {
    "stemUp", "stemDown", "stemNeutral", "slurUp", "slurDown", "slurNeutral", "tieUp", "tieDown",
    "tieNeutral", "phrasingSlurUp", "phrasingSlurDown", "phrasingSlurNeutral", "voiceOne", "voiceTwo",
    "voiceThree", "voiceFour", "oneVoice", "break", "pageBreak", "noPageBreak", "noBreak", "once",
    "dynamicUp", "dynamicDown", "dynamicNeutral", "autoBeamOff", "autoBeamOn", "cresc", "decresc",
    "dim", "major", "minor", "default", "teeny", "bold", "italic", "center", "column", "finger",
}
NOTE_RE = re.compile(r"^([a-g])(isis|eses|ses|is|es|s)?([',]*)([!?]?)(=[',]*)?((?:\d+|\\breve)\.*(?:\*\d+(?:/\d+)?)*)?$")
REST_RE = re.compile(r"^([rsR])((?:\d+|\\breve)\.*(?:\*\d+(?:/\d+)?)*)?$")
DUR_RE = re.compile(r"^((?:\d+|\\breve)\.*(?:\*\d+(?:/\d+)?)*)$")


@dataclass
class Tok:
    t: str
    line: int
    col: int
    raw: str = ""


def tokenize(src: str) -> list[Tok]:
    toks: list[Tok] = []
    i, n, line, lstart = 0, len(src), 1, 0

    def add(s, start):
        toks.append(Tok(s, line, start - lstart + 1))

    while i < n:
        c = src[i]
        if c == "\n":
            line += 1; lstart = i + 1; i += 1; continue
        if c.isspace():
            i += 1; continue
        if src.startswith("%{", i):
            j = src.find("%}", i)
            j = n if j < 0 else j + 2
            line += src.count("\n", i, j); lstart = src.rfind("\n", 0, j) + 1; i = j; continue
        if c == "%":
            j = src.find("\n", i); i = n if j < 0 else j; continue
        if c == '"':
            j = i + 1
            while j < n and src[j] != '"':
                j += 2 if src[j] == "\\" else 1
            add(src[i:j + 1], i); i = j + 1; continue
        if c == "#":
            # scheme: #{ ... #}  | #( ... ) | #'( ... ) | #token
            if src.startswith("#{", i):
                j = src.find("#}", i); j = n if j < 0 else j + 2
                add("#SCHEME", i); line += src.count("\n", i, j); lstart = src.rfind("\n", 0, j) + 1; i = j; continue
            j = i + 1
            while j < n and src[j] in "'`":
                j += 1
            if j < n and src[j] == "(":
                depth = 0
                while j < n:
                    if src[j] == "(": depth += 1
                    elif src[j] == ")":
                        depth -= 1
                        if depth == 0:
                            j += 1; break
                    elif src[j] == '"':
                        j = src.find('"', j + 1)
                    j += 1
            elif j < n and src[j] == '"':
                j = src.find('"', j + 1) + 1
            else:
                while j < n and not src[j].isspace() and src[j] not in "{}<>|":
                    j += 1
            add("#SCHEME", i); toks[-1].raw = src[i:j]; line += src.count("\n", i, j); lstart = src.rfind("\n", 0, j) + 1 if "\n" in src[i:j] else lstart; i = j; continue
        two = src[i:i + 2]
        if two in ("<<", ">>", "\\\\", "\\(", "\\)", "\\!", "\\<", "\\>"):
            add(two, i); i += 2; continue
        if c in "{}<>|~()[]=":
            add(c, i); i += 1; continue
        if c in "-^_":
            # post-event direction marker, possibly with short articulation
            if i + 1 < n and src[i + 1] in ".>-^!_+" and not (i + 2 < n and src[i + 2].isdigit() and src[i + 1] == "-"):
                add(c + src[i + 1], i); i += 2; continue
            add(c, i); i += 1; continue
        if c == "\\":
            j = i + 1
            while j < n and (src[j].isalnum() or src[j] in "-") and not (src[j] == "-" and (j + 1 >= n or not src[j + 1].isalpha())):
                j += 1
            add(src[i:j], i); i = j; continue
        # word / note / number token
        j = i
        while j < n and not src[j].isspace() and src[j] not in '{}<>|~()[]"%#\\-^_' :
            j += 1
        # durations can contain '*' and '/' which are included above; include "\breve"? rare
        if j == i:
            add(c, i); i += 1; continue
        add(src[i:j], i); i = j
    return toks


FINGER_MARKUP_UNMATCHED: list = []


@dataclass
class Note:
    pitch: int  # MIDI
    step: str
    alter: int
    octave: int  # scientific octave
    onset: F  # printed onset, quarter notes
    dur: F
    staff: str
    voice: str
    grace: bool = False
    tie_start: bool = False
    fingers: list = field(default_factory=list)
    finger_text: Optional[str] = None
    artic: list = field(default_factory=list)
    dyn: list = field(default_factory=list)
    line: int = 0
    col: int = 0
    rest: bool = False
    home_staff: Optional[str] = None


@dataclass
class Repeat:
    start: F
    body_end: F
    alts: list  # list[(start,end)]
    times: int


def parse_duration(s: str) -> F:
    m = re.match(r"^(\d+|\\breve)(\.*)((?:\*\d+(?:/\d+)?)*)$", s)
    if not m:
        raise ValueError(f"bad duration {s}")
    base = F(8) if m.group(1) == "\\breve" else F(4, int(m.group(1)))
    d, add = base, base
    for _ in m.group(2):
        add /= 2; d += add
    for mul in re.findall(r"\*(\d+)(?:/(\d+))?", m.group(3)):
        d *= F(int(mul[0]), int(mul[1] or 1))
    return d


class Interp:
    def __init__(self, src: str):
        self.toks = tokenize(src)
        self.vars: dict[str, tuple[int, int]] = {}
        self.func_args: dict[str, int] = {}
        self.notes: list[Note] = []
        self.pedal: list[tuple[F, str, str]] = []
        self.repeats: list[Repeat] = []
        self.keys: list = []
        self.times: list = []
        self.partial: Optional[F] = None
        self.warnings: list[str] = []
        self.hidden: dict = {}
        self.hidden_count = 0
        self._scan_toplevel()

    # ---------- top level ----------
    def _scan_toplevel(self):
        t = self.toks
        i = 0
        self.score_span = None
        depth = 0
        while i < len(t):
            tok = t[i].t
            if tok in ("{", "<<"): depth += 1
            elif tok in ("}", ">>"): depth -= 1
            if depth == 0 and i + 1 < len(t) and t[i + 1].t == "=" and re.match(r"^[A-Za-z]+$", tok) \
                    and (i == 0 or t[i - 1].t not in ("-",)):
                name = tok
                j = i + 2
                if t[j].t == "#SCHEME":
                    # music function: count predicates in source by looking at original line text
                    self.func_args[name] = 1  # every music function in these files takes one arg
                    self.vars.pop(name, None)
                    i = j + 1; continue
                end = self._skip_expr(j)
                self.vars[name] = (j, end)
                i = end; continue
            if tok == "\\score":
                end = self._skip_expr(i + 1)
                has_layout = any(x.t == "\\layout" for x in t[i:end])
                if self.score_span is None or has_layout:
                    self.score_span = (i + 1, end)
                i = end; continue
            i += 1

    def _skip_balanced(self, i, open_, close):
        depth = 0
        while i < len(self.toks):
            if self.toks[i].t == open_: depth += 1
            elif self.toks[i].t == close:
                depth -= 1
                if depth == 0:
                    return i + 1
            i += 1
        return i

    def _skip_expr(self, i):
        t = self.toks[i].t
        if t == "{": return self._skip_balanced(i, "{", "}")
        if t == "<<": return self._skip_balanced(i, "<<", ">>")
        if t == "\\relative":
            j = i + 1
            if self.toks[j].t not in ("{", "<<"): j += 1
            return self._skip_expr(j)
        if t in ("\\markup",):
            return self._skip_markup(i + 1)
        return i + 1

    @staticmethod
    def _finger_markup(mt, notes):
        """Printed fingering written as markup: \\finger "4 - 5" (substitution on one key) or
        \\finger \\column { "3" "1" } (one digit per chord note, top line = highest note)."""
        if "\\finger" not in mt or not notes:
            return
        strs = [t.strip('"').strip() for t in mt if t.startswith('"')]
        if "\\column" in mt and strs and all(x.isdigit() for x in strs):
            ns = sorted(notes, key=lambda n: -n.pitch)
            if len(ns) == len(strs):
                for n, d in zip(ns, strs):
                    if int(d) not in n.fingers: n.fingers.append(int(d))
            elif len(ns) == 1 and len(strs) == 2:      # stacked on one key = finger change while held
                ns[0].finger_text = "-".join(strs)
            else:
                FINGER_MARKUP_UNMATCHED.append((ns[0].src if hasattr(ns[0], "src") else None, strs, len(ns)))
            return
        if len(strs) == 1 and re.match(r"^\d\s*-\s*\d$", strs[0]):
            for n in notes: n.finger_text = strs[0].replace(" ", "")

    def _skip_markup(self, i):
        while i < len(self.toks):
            t = self.toks[i].t
            if t == "{": return self._skip_balanced(i, "{", "}")
            if t.startswith('"'): return i + 1
            if t == "#SCHEME": i += 1; continue
            if t.startswith("\\"): i += 1; continue
            return i + 1
        return i

    # ---------- interpretation ----------
    def run(self):
        if not self.score_span:
            raise ValueError("no \\score")
        self.st = dict(pos=F(0), staff="up", voice="v", tup=F(1), grace=False, ref=None, dur=F(1), relative=False)
        self.last_notes: list[Note] = []
        self.pending_tie: dict = {}
        self._music(self.score_span[0])
        self._merge_unisons()
        return self

    def _merge_unisons(self):
        """Same staff + onset + pitch in different voices = one physical key press
        (shared notehead / engraving-only duplicate). If any copy is a tie
        continuation, the merged note is a continuation (no re-strike)."""
        groups: dict = {}
        for n in self.notes:
            groups.setdefault((n.staff, n.onset, n.pitch, n.grace), []).append(n)
        merged = []
        self.merged_count = 0
        for n in self.notes:
            g = groups[(n.staff, n.onset, n.pitch, n.grace)]
            if g[0] is not n:
                continue
            if len(g) > 1:
                self.merged_count += len(g) - 1
                keep = max(g, key=lambda x: x.dur)
                if any("tie_continuation" in x.artic for x in g) and "tie_continuation" not in keep.artic:
                    keep.artic.append("tie_continuation")
                for x in g:
                    for f in x.fingers:
                        if f not in keep.fingers: keep.fingers.append(f)
                    keep.tie_start = keep.tie_start or x.tie_start
                n = keep
            if all("hidden" in x.artic for x in g):
                continue  # engraving-only (invisible) note
            if "hidden" in n.artic:
                n.artic.remove("hidden")
            merged.append(n)
        self.notes = merged

    def _music(self, i) -> int:
        """Interpret one music expression starting at token i; return next index."""
        toks = self.toks
        tok = toks[i]
        t = tok.t
        st = self.st
        if t == "{":
            i += 1
            while toks[i].t != "}":
                i = self._music(i)
            return i + 1
        if t == "<<":
            start = st["pos"]; base_voice = st["voice"]; ends = [start]
            j = i + 1; depth = 0; has_split = False
            while True:
                tt = toks[j].t
                if tt in ("{", "<<"): depth += 1
                elif tt in ("}", ">>"):
                    if depth == 0: break
                    depth -= 1
                elif tt == "\\\\" and depth == 0: has_split = True
                j += 1
            saved_hidden = dict(self.hidden)
            i += 1; branch = 0
            while toks[i].t != ">>":
                if toks[i].t == "\\\\":
                    branch += 1; i += 1; continue
                st["pos"] = start
                if has_split:
                    st["voice"] = f"{base_voice}.{branch}" if branch else base_voice
                    self.hidden[st["voice"]] = False
                else:
                    k = len(ends) - 1
                    st["voice"] = f"{base_voice}~{k}" if k else base_voice
                i = self._music(i)
                ends.append(st["pos"])
                st["voice"] = base_voice
            if has_split:
                self.hidden = saved_hidden
            st["pos"] = max(ends)
            return i + 1
        if t == "\\relative":
            i += 1
            saved_rel, saved_ref = st["relative"], st["ref"]
            if toks[i].t not in ("{", "<<"):
                m = NOTE_RE.match(toks[i].t)
                st["ref"] = (STEPS.index(m.group(1)), 3 + m.group(3).count("'") - m.group(3).count(","))
                i += 1
            else:
                st["ref"] = (0, 4)
            st["relative"] = True
            i = self._music(i)
            st["relative"], st["ref"] = saved_rel, saved_ref
            return i
        if t in ("\\times", "\\tuplet"):
            a, b = map(int, toks[i + 1].t.split("/"))
            frac = F(a, b) if t == "\\times" else F(b, a)
            saved = st["tup"]; st["tup"] = saved * frac
            i = self._music(i + 2)
            st["tup"] = saved
            return i
        if t in ("\\grace", "\\appoggiatura", "\\acciaccatura", "\\slashedGrace"):
            saved_pos, saved_g = st["pos"], st["grace"]
            st["grace"] = True
            i = self._music(i + 1)
            st["pos"], st["grace"] = saved_pos, saved_g
            return i
        if t == "\\repeat":
            kind, times = toks[i + 1].t, int(toks[i + 2].t)
            start = st["pos"]
            i = self._music(i + 3)
            body_end = st["pos"]; alts = []
            if i < len(toks) and toks[i].t == "\\alternative":
                i += 1
                assert toks[i].t == "{"
                i += 1
                while toks[i].t != "}":
                    s = st["pos"]; i = self._music(i); alts.append((s, st["pos"]))
                i += 1
            if st["staff"] == "up" or not any(r.start == start for r in self.repeats):
                if not any(r.start == start and r.body_end == body_end for r in self.repeats):
                    self.repeats.append(Repeat(start, body_end, alts, times))
            return i
        if t in ("\\context", "\\new"):
            ctype = toks[i + 1].t; i += 2
            name = None
            if toks[i].t == "=":
                name = toks[i + 1].t.strip('"'); i += 2
            if toks[i].t == "\\with":
                i = self._skip_balanced(i + 1, "{", "}")
            saved = (st["staff"], st["voice"], st.get("home_staff"))
            if ctype == "Staff" and name:
                st["staff"] = name; st["home_staff"] = name
            if ctype == "Voice" and name: st["voice"] = f"{st['staff']}:{name}"
            i = self._music(i)
            st["staff"], st["voice"], st["home_staff"] = saved
            return i
        if t == "\\change":
            st["staff"] = toks[i + 3].t.strip('"')
            return i + 4
        if t == "\\partial":
            d = parse_duration(toks[i + 1].t)
            self.partial = d
            return i + 2
        if t == "\\key":
            m = NOTE_RE.match(toks[i + 1].t)
            self.keys.append((st["pos"], st["staff"], toks[i + 1].t, toks[i + 2].t))
            return i + 3
        if t == "\\time":
            self.times.append((st["pos"], toks[i + 1].t))
            return i + 2
        if t == "\\clef":
            return i + 2
        if t in ("\\override", "\\revert"):
            grob = toks[i + 1].t
            if grob.endswith("NoteHead") and toks[i + 2].raw.endswith("transparent"):
                hidden = t == "\\override" and toks[i + 4].raw == "##t"
                self.hidden[st["voice"]] = hidden
            i += 1
            while toks[i].t not in ("=",) and not toks[i].t.startswith("#") and toks[i].t != "#SCHEME":
                i += 1
            # property path tokens consumed; now optional "#'sym" then "= value"
            if toks[i].t == "#SCHEME": i += 1
            if t == "\\override" and toks[i].t == "=":
                i += 1
                i += 1  # value
            return i
        if t == "\\set" or t == "\\unset":
            i += 2
            if t == "\\set" and toks[i].t == "=":
                i += 2
            return i
        if t == "\\tweak":
            return i + 3
        if t == "\\bar":
            return i + 2
        if t == "\\tempo":
            j = i + 1
            if toks[j].t.startswith('"'): j += 1
            if j + 2 < len(toks) and DUR_RE.match(toks[j].t) and toks[j + 1].t == "=":
                j += 3
            return j
        if t == "\\markup":
            return self._skip_markup(i + 1)
        if t in ("\\layout", "\\midi", "\\paper", "\\header", "\\with"):
            return self._skip_balanced(i + 1, "{", "}")
        if t == "#SCHEME" or t == "|" or t.startswith('"'):
            return i + 1
        if t in ("\\sustainDown", "\\sustainUp"):
            self.pedal.append((st["pos"], "down" if t.endswith("Down") else "up", st["staff"]))
            return i + 1
        if t.startswith("\\") and t[1:] in self.func_args:
            i += 1
            for _ in range(self.func_args[t[1:]]):
                i = self._skip_expr(i) if self.toks[i].t != "#SCHEME" else i + 1
            return i
        if t.startswith("\\") and t[1:] in self.vars:
            a, b = self.vars[t[1:]]
            self._music_span(a, b)
            return i + 1
        if t[1:] in DYNAMICS or t in ("\\!", "\\<", "\\>", "\\(", "\\)", "(", ")", "[", "]", "~"):
            # stray post-event (e.g. after a skip). attach to last notes if possible
            return self._post_events(i, self.last_notes)
        if t == "<":
            return self._chord(i)
        if t.startswith("\\") and t[1:] in ZERO_ARG:
            return i + 1
        m = NOTE_RE.match(t)
        r = REST_RE.match(t)
        if r:
            d = parse_duration(r.group(2)) if r.group(2) else st["dur"]
            if r.group(2): st["dur"] = d
            self._advance(d)
            return self._post_events(i + 1, [])
        if m:
            note = self._make_note(m, tok)
            i += 1
            if i < len(toks) and toks[i].t == "\\rest":
                note.rest = True; i += 1
            d = parse_duration(m.group(6)) if m.group(6) else st["dur"]
            if m.group(6): st["dur"] = d
            note.dur = d * st["tup"]
            if self.hidden.get(st["voice"]) and not note.rest:
                note.artic.append("hidden"); self.hidden_count += 1
            if not note.rest:
                self._link_tie([note]); self.notes.append(note)
                self.last_notes = [note]
            self._advance(d)
            return self._post_events(i, [note] if not note.rest else [])
        if DUR_RE.match(t):
            # bare duration = repeat last chord/note? (q not used). treat as skip of last pitch
            self.warnings.append(f"bare duration {t} at {tok.line}:{tok.col}")
            return i + 1
        if t.startswith("\\"):
            self.warnings.append(f"unknown command {t} at {tok.line}:{tok.col}")
            return i + 1
        self.warnings.append(f"unparsed token {t!r} at {tok.line}:{tok.col}")
        return i + 1

    def _music_span(self, a, b):
        i = a
        saved_rel, saved_ref = self.st["relative"], self.st["ref"]
        while i < b:
            i = self._music(i)
        self.st["relative"], self.st["ref"] = saved_rel, saved_ref

    def _advance(self, d):
        self.st["evpos"] = self.st["pos"]
        if not self.st["grace"]:
            self.st["pos"] += d * self.st["tup"]
        else:
            self.st["pos"] += F(0)

    def _make_note(self, m, tok, chord_ref=None) -> Note:
        st = self.st
        step = STEPS.index(m.group(1))
        acc = m.group(2) or ""
        alter = {"": 0, "is": 1, "isis": 2, "es": -1, "s": -1, "eses": -2, "ses": -2}[acc]
        marks = m.group(3).count("'") - m.group(3).count(",")
        ref = chord_ref if chord_ref is not None else st["ref"]
        if st["relative"] and ref is not None:
            rstep, roct = ref
            # choose octave so that diatonic distance <= 3
            best = None
            for o in (roct - 1, roct, roct + 1):
                dist = (o * 7 + step) - (roct * 7 + rstep)
                if -3 <= dist <= 3:
                    best = o
            octave = best + marks
        else:
            octave = 3 + marks
        if chord_ref is None:
            st["ref"] = (step, octave)
        pitch = 12 * (octave + 1) + STEP_SEMI[step] + alter
        return Note(pitch=pitch, step=STEPS[step], alter=alter, octave=octave, onset=st["pos"], dur=F(0),
                    home_staff=st.get("home_staff"), staff=st["staff"], voice=st["voice"], grace=st["grace"], line=tok.line, col=tok.col)

    def _chord(self, i):
        toks, st = self.toks, self.st
        i += 1
        notes = []
        ref = st["ref"]
        first = None
        while toks[i].t != ">":
            m = NOTE_RE.match(toks[i].t)
            if m:
                n = self._make_note(m, toks[i], chord_ref=ref)
                ref = (STEPS.index(n.step), n.octave)
                if first is None: first = ref
                notes.append(n)
                i += 1
                # per-note post events (fingering etc.)
                i = self._post_events(i, [n], in_chord=True)
                continue
            if toks[i].t == "\\tweak":
                i += 3; continue
            i += 1
        i += 1
        if first is not None:
            st["ref"] = first
        d = st["dur"]
        if i < len(toks) and DUR_RE.match(toks[i].t):
            d = parse_duration(toks[i].t); st["dur"] = d; i += 1
        for n in notes:
            n.dur = d * st["tup"]
        if self.hidden.get(st["voice"]):
            self.hidden_count += len(notes)
            for n in notes: n.artic.append("hidden")
        self._link_tie(notes)
        self.notes.extend(notes)
        self.last_notes = notes
        self._advance(d)
        return self._post_events(i, notes)

    def _link_tie(self, notes):
        if not notes:
            return
        v = notes[0].voice
        pend = self.pending_tie.pop(v, None)
        if pend:
            for n in notes:
                if any(p.pitch == n.pitch for p in pend):
                    n.artic.append("tie_continuation")

    def _post_events(self, i, notes, in_chord=False) -> int:
        toks = self.toks
        while i < len(toks):
            t = toks[i].t
            if t == "~":
                for n in notes: n.tie_start = True
                if notes: self.pending_tie[notes[0].voice] = list(notes)
                i += 1; continue
            if t in ("(", ")", "[", "]", "\\(", "\\)", "\\!", "\\<", "\\>"):
                i += 1; continue
            if t in ("-", "^", "_"):
                nxt = toks[i + 1].t
                if nxt.isdigit():
                    for n in notes: n.fingers.append(int(nxt))
                    i += 2; continue
                if nxt.startswith('"'):
                    txt = nxt.strip('"')
                    if re.match(r"^\d\s*-\s*\d$", txt):
                        for n in notes: n.finger_text = txt.replace(" ", "")
                    i += 2; continue
                if nxt == "\\markup":
                    j = self._skip_markup(i + 2)
                    self._finger_markup([x.t for x in toks[i + 2:j]], notes)
                    i = j; continue
                if nxt == "\\tweak":
                    i += 4  # - \tweak #'sym #val <event>
                    continue
                if nxt.startswith("\\"):
                    name = nxt[1:]
                    if name in DYNAMICS:
                        for n in notes: n.dyn.append(name)
                    elif name in ("sustainDown", "sustainUp"):
                        self.pedal.append((self.st.get("evpos", self.st["pos"]), "down" if name.endswith("Down") else "up", self.st["staff"]))
                    elif name in ARTIC_CMDS:
                        for n in notes: n.artic.append(name)
                    i += 2; continue
                if nxt in ("(", ")", "[", "]", "\\(", "\\)", "\\!", "\\<", "\\>", "~"):
                    i += 1; continue
                i += 1; continue
            if len(t) == 2 and t[0] in "-^_" and t[1] in SHORT_ARTIC:
                for n in notes: n.artic.append(SHORT_ARTIC[t[1]])
                i += 1; continue
            if t.startswith("\\") and t[1:] in DYNAMICS and not in_chord:
                for n in notes: n.dyn.append(t[1:])
                i += 1; continue
            if t in ("\\sustainDown", "\\sustainUp") and not in_chord:
                self.pedal.append((self.st.get("evpos", self.st["pos"]), "down" if t.endswith("Down") else "up", self.st["staff"]))
                i += 1; continue
            if t.startswith("\\") and t[1:] in ARTIC_CMDS and not in_chord:
                for n in notes: n.artic.append(t[1:])
                i += 1; continue
            break
        return i


def parse_file(path: str) -> Interp:
    with open(path, encoding="utf-8") as f:
        src = f.read()
    return Interp(src).run()
