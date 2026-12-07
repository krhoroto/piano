#!/usr/bin/env bash
# Rebuild the listening library (build time only): engrave → verify → correct → re-engrave → stamp.
#   sudo apt-get install lilypond ; pip install music21 mido ; ./fetch_library_sources.sh (once)
#   Pieces are engraved and verified in parallel (one LilyPond run per piece). PY overrides the interpreter.
set -euo pipefail
cd "$(dirname "$0")"
PY=${PY:-python3}
JOBS=${JOBS:-$(nproc)}
ids=$($PY -c 'import json;print(" ".join(p["id"] for p in json.load(open("pieces.json"))["pieces"]))')
par() { printf '%s\n' $ids | xargs -P "$JOBS" -n 1 $PY "$@"; }
par build_library.py
par verify_library.py
$PY verify_performances.py liszt_campanella refs/asap/Liszt/Gran_Etudes_de_Paganini/2_La_campanella
$PY apply_corrections.py
fixed=$(ls corrections | sed 's/\.json$//')
printf '%s\n' $fixed | xargs -P "$JOBS" -n 1 $PY build_library.py          # with the accepted corrections
printf '%s\n' $fixed | xargs -P "$JOBS" -n 1 $PY verify_library.py
$PY stamp_library.py          # credits, verification, tempo map, manifest
$PY ../perfcal/apply.py ../../App/Moonlight/Resources/Library   # phrasing, voicing, timing learned from real performances
$PY audit_library.py      # whole-library playback audit: start, repeats, order, length (fails on errors)
