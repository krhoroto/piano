# Dynamic levels from real performances

`ExpressiveRenderer.levels` and the styles' `dynRange` come from these numbers.

1. Sparse-checkout the ASAP dataset (github.com/fosfrancesco/asap-dataset, CC BY-NC-SA; used at build
   time only, nothing of it is shipped) for the pieces you want, e.g. Chopin/Ballades/1, Chopin/Ballades/4,
   Chopin/Etudes_op_10/12, Beethoven/Piano_Sonatas/8-2, 8-3, 14-3.
2. From the ASAP root: `python tools/dyncal/measure.py Chopin/Ballades/1 ...` (needs music21, mido, numpy).
   Each performance is mapped to the score bar by bar through ASAP's aligned downbeats; every note gets
   the last printed level (pp … fff) before it; the script prints the median velocity per level and
   per pianist, then the median across pianists.
3. Compare with the renderer: `DYNCAL=<Library dir> swift test --filter DynCalDiag` prints the median
   rendered velocity under each level for every style.

Result (2026-12-06, 44 performances): pp 50, p 63, f 75, ff 78.5, fff 84; p→f per pianist
10/25/50/75/90th percentile = 4 / 7.5 / 12 / 16 / 19.
