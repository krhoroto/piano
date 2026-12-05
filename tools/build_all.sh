#!/usr/bin/env bash
# Rebuild score assets + notation SVGs (Python 3.11+, run from tools/). Not needed at app runtime.
set -euo pipefail
cd "$(dirname "$0")/ingest"
python -I verify_scores.py movements.json ../out
python -I build_assets.py movements.json ../out/verification.json ../../MoonlightCore/Sources/MoonlightCore/Resources/Scores
for i in 1 2 3; do
  python -I ../render/render_svg.py ../../MoonlightCore/Sources/MoonlightCore/Resources/Scores/moonlight_$i.json ../../App/Moonlight/Resources/Notation
done
cp ../out/VERIFICATION_REPORT.md ../../docs/
