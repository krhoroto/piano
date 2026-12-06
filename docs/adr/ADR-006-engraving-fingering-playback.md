# ADR-006: LilyPond engraving, automatic fingering, score playback

Date: 2026-12-06. Status: accepted.

## Context
After a day of use on the YDP-164 the user reported: missing slurs/ties/staccato, "검토중" bars,
no finger numbers, no sense of rhythm, the score not following the music, a weak position
highlight, and a wish to hear the score through the piano itself.

## Decisions
1. **Engrave with LilyPond 2.24** (`tools/engrave/engrave.py`) from the patched Mutopia sources
   instead of the in-house SVG renderer. Slurs, ties, staccato, dynamics, pedal and edition
   fingerings come from the edition. Scheme engravers tag each note head with
   `data-t/p/m` so the app can map heads to note IDs (coverage 100%).
2. **Verify every bar against three sources** (Mutopia, kern/Durand, DCML ABC notes).
   9 Mutopia errors corrected in `tools/ingest/errata.json`; 4 bars in mvt III are documented
   edition variants. No bar is "pending" any more. kern and DCML are build-time references only.
3. **Automatic fingering** (`tools/ingest/fingering.py`, Parncutt-style DP) fills the gaps
   between edition fingers, which are kept as hard constraints. Agreement with held-out edition
   fingers is about 60%, so the UI calls the numbers a suggestion and a setting can hide them.
4. **Rhythm lane**: notes as blocks on a beat grid with a "now" line, finger digits and bar labels,
   plus a hand diagram showing which fingers are active.
5. **Playback** (`PlaybackEngine`): a 4 ms timer sends rendered note-on/off and pedal either to the
   piano over CoreMIDI (when a destination exists) or to the iPad sampler. Expression is rule-based
   (dynamics, melody voicing, staccato, fermata, edition pedal).

## Not verified (NOT RUN)
- MIDI-out to a real YDP-164 (CI has no MIDI device).
- Timing precision of the 4 ms pump on a 9th-gen iPad.
