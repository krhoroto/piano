# Performance shaping learned from real pianists

Why: rule-based shaping (phrase arcs, fixed melody boost) measured far from real performances — tempo
flexibility 1/5–1/10 of real pianists, the left hand louder than the right, too little melody lift
(perfstats.py, 2026-12-07). Users heard it as "mechanical".

1. `dataset.py <nasap root> train.npz` — (n)ASAP note alignments (github.com/CPJKU/asap-dataset, CC BY-NC-SA;
   build time only): per score, the pianists' consensus of local tempo deviation, phrase loudness,
   voicing (velocity vs local loudness) and chord timing, with score features (features.py).
   Needs partitura (2 numpy-2 fixes: `np.row_stack`→`np.vstack`; `unfold_part_alignment` best_idx).
2. `train.py train.npz model/` — gradient boosting per target; 5-fold CV by piece. Unseen pieces:
   tempo r≈0.48, loudness 0.42, voicing 0.68, chord timing 0.34 (model/report.json).
3. `apply.py <Library>` (run by build_library.sh after stamp_library) writes `shapeG`/`shapeN` into every
   piece.json; `apply_movements.py <Scores> <Notation>` does the Moonlight movements' marks.json
   (re-run after tools/engrave regenerates marks.json).
4. The renderer (Expressive.swift) uses them instead of its rule phrasing when present; printed
   rit./accel./fermatas stay rule-driven (hidden from the model at prediction time). Gains:
   tempo ×2.0 soft-limited to ±27 %, onset ×2.0, style `shaping`.
5. Check: `RenderDump` diag (RENDERDUMP/RENDEROUT/RENDERIDS/RENDERSTYLES[/NOTATION]) then
   `perfstats.py <nasap piece dir> <render json>` compares against each real performance.

Derived files (model, shapeG/shapeN) are CC BY-NC-SA 4.0 (see ATTRIBUTION.md).
