#!/usr/bin/env bash
# Rebuild score assets + engraved notation (Python 3.11+, LilyPond 2.24). Not needed at app runtime.
#   sudo apt-get install lilypond ; pip install -r requirements.txt ; ingest/fetch_sources.sh (once)
set -euo pipefail
cd "$(dirname "$0")/ingest"
python -I apply_errata.py                       # Mutopia + corrections agreed by both references
python -I verify_scores.py movements.json ../out  # 3-source per-measure check
python -I build_assets.py movements.json ../out/verification.json ../../MoonlightCore/Sources/MoonlightCore/Resources/Scores
python -I fingering.py ../../MoonlightCore/Sources/MoonlightCore/Resources/Scores/moonlight_{1,2,3}.json | tee ../out/fingering_eval.txt
python -I check_fingering.py ../../MoonlightCore/Sources/MoonlightCore/Resources/Scores ../../docs/FINGERING_REPORT.md  # printed = shown, playability
python3 ../engrave/engrave.py                   # LilyPond engraving + note-id map (ADR-006)
cp ../out/VERIFICATION_REPORT.md ../../docs/
