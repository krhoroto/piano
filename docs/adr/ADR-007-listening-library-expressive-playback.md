# ADR-007 — Listening library, expressive playback, tap-to-explain markings, teacher tips

Date: 2026-12-06 · Status: accepted

## Context

Round-3 requests: (1) the score must look like a published edition, with every marking explained on tap;
(2) the left hand was too soft in two-hand 감상; (3) playback should sound played by a person, with
approximations of well-known pianists' styles; (4) many more listening pieces; (5) a teacher's tips popup in
the lesson and teacher-style feedback after each attempt; (6) an easier 감상 UI with auto-advance.

## Decisions

**Library pipeline (tools/library).** Pieces are engraved by LilyPond from Mutopia sources (public domain /
CC BY-SA) or, for La Campanella, from the ASAP MusicXML (CC BY-NC-SA 4.0). Shared hooks (tools/engrave/hooks.scm)
tag every note head (`id="nK"`) and every marking (`class="mk" data-k="kind:value"`) in the SVG and dump all
notes and markings with musical time. A second LilyPond pass unfolds repeats; notes are matched between the
passes by source location. Verification aligns bars with independent encodings (NIFC first editions for
Chopin, CCARH kern + ASAP for Bach, 29 recorded ASAP performances for La Campanella) and applies only
corrections every reference agrees on (docs/VERIFICATION_LIBRARY.md). The Moonlight movements are re-engraved
with the same hooks and gain their tempo headings and a marks.json for playback.

**Expressive renderer (MoonlightCore/Expressive.swift).** One engine for all 감상 playback:
tempo map × phrase arcs (4-bar groups; push to the middle, relax into the cadence) × rit./accel./a tempo ×
fermatas × final ritardando; a dynamics envelope *shared by both hands* (fixes the weak left hand: dynamics were
tracked per staff and the left hand was lowered by 4), hairpins and cresc./dim. as ramps to the next printed level;
balance roles (melody lift scaled by note length so running figuration is not treated as a tune, supported bass,
softer inner voices), metric weight, accents/sf, legato overlap in slurs, staccato/tenuto, melody lead,
rolled chords, trills/mordents/turns, deterministic human jitter; syncopated pedal from the edition's marks or a
harmony pedal with the bass where romantic music prints none. Styles are parameter presets: 악보대로, and
approximations of Kissin, Seong-Jin Cho, Nobuyuki Tsujii, Rubinstein, Gould, Horowitz built from publicly described
traits. The UI always labels them as approximations, not recordings.

**iPad sound.** The system sampler's default instrument sounded electronic. We bundle only the grand piano preset
of GeneralUser GS (2.2 MB, licence allows use in software; tools/sound/extract_sf2_preset.py) and add a light hall
reverb. With a connected piano the piano's own sound is used (MIDI out).

**Tap-to-explain.** ScoreWebView finds the nearest tagged marking to a tap (small marks win over long slurs) and the
app shows MarkingCard from MarkingGlossary (dynamics, articulations, ornaments, pedal, slurs, fingering, meters,
octave lines, repeats, ~150 Italian terms and phrases). A test checks every engraved marking key has an explanation.

**Teacher.** TeacherCoach.tip: section-level notes for the Moonlight form (feel / technique / focus) plus tips derived
from the phrase (staccato, sf, leaps, skills) and the printed markings in the phrase. TeacherCoach.afterPlay turns
the measured attempt (missed groups → bars, timing tolerance, IOI evenness, hand sync, velocity spread, loudness vs.
a soft marking, trend) into praise, at most two fixes, concrete practice and a direction (tempo +5 %, hands together,
musical shaping, or accuracy first).

**감상 UI.** A 감상 tab: library list by collection (sidebar on wide screens, sheet on narrow), previous/next,
auto-advance within a collection (Moonlight I→II→III, prelude→fugue…), bar display, style menu, piece info with
credits and verification. The 연주 tab's listening row opens the same view on a Moonlight movement.

## Not done / limits

- Ballades 2 and 3, Rachmaninoff Concerto No.2 and the Paganini Rhapsody are excluded (see VERIFICATION_LIBRARY.md).
- Op.72-1 and Rachmaninoff Op.23-5 have no second open encoding: shown as "단일 출처".
- Style presets are rules, not learned from the pianists' recordings.
- Piano MIDI-out playback and the iPad piano sound are NOT RUN on the user's hardware until the user tries them.
