# ISL-C round 2 result

Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`. Evidence: `docs/evidence/island/isl-c2/` (`review.html` is the page to publish). Status: PARTIAL. The look is much better; the caldera is not sealed against the starter.

## 1. Verdict per view
Views were judged on CPU height-field renders of the sim-grid dumps (`tools/island/orbit_render.mjs`), not on Godot stills (not made). Seen in `triptychs/`, `sheets/`, `maps/`.
- Crater from the nest (N, E, S, W): **reads as a mountain**, with one defect: the narrow crown has regular sawtooth teeth, which look like a fence from the floor.
- Crater from above (orbit): **unclear**: still a clean ring with a dark inner band, but the crown is ridged and uneven.
- Pass guard out / Coloso in: the pass is a canyon (**still reads as a wall** for its 3.5 m slot walls, by design); the plug now shows at the end of it.
- Caldera from above and outside (orbit): **reads as a mountain**.
- Caldera floor towards the climb and hold sectors: **unclear**. Slopes are noisy and steep, inner faces look like scree-covered mountainside, but the shaded "discs" of the floors are visible.
Overall: round 1 was terraced brown steps; round 2 is a rugged mountain mass. The crater is mostly a mountain with a toothed crown. The caldera is a mountain but fails its seal (below).

## 2. Owner decisions waiting, and surprises
Decided by the planner, owner to confirm: (1) every body the grip table lets up the three sectors may climb them, the starter never; grip table unchanged. (2) Bigger, less sheer crater rim (rim 45 to 100 m above the floor here). (3) No core change; the channel flag (3a) was not needed in the end (the noise comes from the detail/spur modulation, not the channel wobble). 3b (climb stamina) and 3c (scree) not touched: they would not fix the holes below.
Surprises:
- The starter reaches the caldera crest at holes outside the sectors (flood 647 cells beyond, first at az 47). Cause: many hold crown points stay at 64 to 70 deg (target 72), calibration plateaued.
- 6-leg arm-low (grip 70) leaks the crater with the gap sealed (flood at 72 reaches the floor), jump bot j30 gets out.
- Caldera W3, W4 and W5 are missed; crater W4 is 26.7 % (target 20).
- Crater needed 30 crown points (brief 20 to 40) and hw floor 15, rise cap 28 (brief 10 to 25): a departure. Caldera has 88 crown points.

## 3. Step 1 (half page)
Details in `step1-movement.txt`. Plateaus suppress every range within flat radius + 2 cliff widths (a range inside a plateau reaches 151 m vs 190 free), so no rim landform is a plateau. Wobble of a channel centre line is about +-5.5 m at ~150 m wavelength (not 55 cm). Movement: keyboard limit is `climb` (starter 45); click-walk hold = min(grip, climb x stall x slide). Straight-up cap 53 to 54 deg jogging, 56 sprinting; diagonals 59 to 62. Jumps do not beat the cap (apex <= 1.2 m). Stream-power fill and lowest outlets: NOT measured (stream_iters 0 in the terrain block, so no fill).

## 4. Tables
Commands: `node tools/island/caldera_walls.mjs <dump> --mode crater|caldera [--turn-greybox]`; gate test `tools/island/caldera_gate_par.sh` (`gate-test.txt`).
| | greybox crater | round 1 crater | round 2 crater | round 1 caldera | round 2 caldera | target c / k |
|---|---|---|---|---|---|---|
| W1 crest range m / sd | 5.9 / 1.4 | 115.7 / 27.8 | 58.8 / 11.0 | 202 / 34 | 518 / 84 (incl. west volcano) | 35 / 9 ; 70 / 18 |
| W2 crest r sd m | 2.1 | 63.3 | 19.5 | 60.5 | 44.2 | >= 12 / 40 |
| W3 steep>60 median / p90 | .99 / 1.0 | .56 / .72 | .27 / .39 | .33 / .65 | .42 / .89 | <= .30/.40 ; .25/.35 |
| W4 mean % | 85.5 | 51.1 | 26.7 | 29.1 | 35.8 | <= 20 ; 15 |
| W5 three zones % | 0 | 48 | 81 | 1.9 | 43.6 | >= 80 |
Caldera W1/W2 are inflated by the west volcano sector (not excluded: not done). Pass/miss: crater W1, W2, W3, W5 pass, W4 misses; caldera W1, W2 pass, W3, W4, W5 miss.
Gate test (`gate-test.txt`): PASS: crater sealed for every body except 6-leg arm-low; claws 4-leg reaches each climb sector crest by GO and zig-zag (north 5/5 and 3/5, east 5/5 and 2/5, south 4/5 and 5/5); crater bots sprint/GO/jump 0 except 6-leg arm-low jump 1. FAIL: plain starter, 2-leg, 3-leg, hoof reach the caldera crest outside the sectors (flood and GO ring bots); 6-leg arm-low crater leak. Door table per body (GO / zig-zag / sprint / jump per sector) is in the file; 2-leg claws gets 0/5 north. Fragility seeds 7 and 42: report-only, in the file.
Sight (`caldera_sight.mjs`): plug top 227 m (target 235), seen from nest, pass guard and gap mouth; crest seen from nest in 7 arcs, saddles ok; no void leaks in 10 views. Calibration: crater all 30 points >= 72 on the shape dump; caldera 52 of 88 points off their row at the last iteration (hold 67, climb 21 windows: medians 55 to 58 in band, minima 50 to 54). Calibration measures the shape dump, not the eroded final; the crater leak above shows the difference matters. Build: ~45 s per pipeline run, base dump ~27 s; engine limits 55 features (of 96), 228 points (1024), 2830 evaluator entries (4096), 11 marks (32). Memory not measured.
Greybox hash proof (terrain_cli hash, seeds 1/7/42): a3cf584f632226f0, cb2e7fd26e1b8404, 0dbccb25ef7809cc = baseline. `git diff` of `core/`, `greybox.isl`, `greybox.island.json`, `greybox.look.json` since the merged main: empty. Godot `look_facts` was not rerun at the end (it was equal at step 0).

## 5. What changed
Data: `data/islands/caldera.*`, `godot/game/data/islands/caldera.isl`, `caldera.terrain.json`, gates json (band 54 to 57, hold 72, terrain block). Tools: `tools/island/caldera_{rim,pipe,masks,calibrate,walls,sight,gen,build,profiles}.mjs`, `make_triptychs.mjs`, `make_review.mjs`, `orbit_render.mjs`, `tests/test_caldera_gate.c`. Shared code: `godot/game/island/terrain_cache.gd` only in the caldera branch of `game_params` (reads `caldera.terrain.json`). Greybox is unaffected: its branch, data and core are untouched (hashes above).

## 6. Handoff
Remaining work, in order: (1) raise the 67 hold points of the caldera crown to >= 72 on the eroded dump (the calibrator at hw_min 12 / rise 60 did not converge; hold points sit at their body-noise limit: try measuring `--full`, a second crown ridge, or a steeper body) and the crater points under the 6-leg arm-low leak (`caldera_calibrate.mjs --full --only crater`); (2) crown teeth: reduce the spur modulation in the evaluator or use fewer, wider crown points; (3) rerun `tools/island/caldera_gate_par.sh`, `make island-pack-check`, `make island-test`, `make -k test`, `make proof`: NOT run in this session; (4) Godot software-GL stills and `look_facts` for greybox. Rebuild: `node tools/island/caldera_build.mjs build/island/caldera --write`. Videos are in `build/isl-c2/videos/` (not in git); regenerate with `build/isl-c2/vids.sh` (kept only locally; recipes in `orbit_render.mjs` header).
