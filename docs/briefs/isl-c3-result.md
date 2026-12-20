# ISL-C round 3 result (WORK IN PROGRESS)

Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`. Evidence: `docs/evidence/island/isl-c3/`.

## Status
Started 2026-12-20. Item 1 (gates on the final terrain) in progress.

## Findings so far
- Baseline reproduced on the FINAL eroded dump (`caldera_calibrate.mjs --full --iters 0`): crater 7/30 crown points under 72; caldera 56/88 off their row. Round 2 calibrated on the shape dump.
- New tool `tools/island/caldera_bottleneck.mjs`: minimax ("bottleneck") over all paths of the steepest edge, with the gate test's own edge table. One pass (7 s) gives, per crest azimuth, the smallest grip that reaches the crest, i.e. the flood of every body at once. Baseline: weakest caldera crest points: east sector 33-43 deg, south sector 39-47, az 15 (44), az 35-50 (50.4), north sector 53.2; sealed crater weakest exit 61.7 at az 260-270.
- The north sector is not a crux: it is a 100 m ramp at 50-55 deg with +-4 deg cell noise, so the minimax label is set by noise.

## Handoff
Next: label-driven calibrator on the final dump (`tools/island/caldera_calibrate3.mjs`), then gate test, walls, stills, videos, review.html.
