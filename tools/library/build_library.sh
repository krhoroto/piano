#!/usr/bin/env bash
# Rebuild the listening library (build time only): engrave → verify → correct → re-engrave → stamp.
#   sudo apt-get install lilypond ; pip install music21 mido ; ./fetch_library_sources.sh (once)
set -euo pipefail
cd "$(dirname "$0")"
python3 build_library.py
python3 verify_library.py
python3 verify_performances.py liszt_campanella refs/asap/Liszt/Gran_Etudes_de_Paganini/2_La_campanella
python3 apply_corrections.py
python3 build_library.py          # with the accepted corrections
python3 verify_library.py
python3 stamp_library.py          # credits, verification, tempo map, manifest
