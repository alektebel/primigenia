# Blob lab stage 2: result (LAB-2, A226/A227)

Branch `lab/blobs-modes`. GDScript only; no C core, rig, or protected eval files touched.

## Keys
Run: `godot --path godot -- --blob-lab=melee:biter:fly:ground` (style:kit:mode:foemode; the scene is `res://lab/blobs/blob_lab.tscn`).
- `M` your mode (ground, fly, canopy, dig, swim, climb). `Shift+M` the foes' mode. `Shift+I` adds a foe in the next mode (up to 4, mixed).
- `Space` up / jump / take off / stick to the wall. `X` down / dig in and surface / dive under water / let go / step off. `Q` `E` lean (canopy only).
- The mode panel line names the keys for the mode you are in. `[ ]` also lists the mode's numbers.

## Built
- Modes: fly, canopy, dig, swim, climb (files in `godot/lab/blobs/modes/`, numbers in `data/tunables/`).
- Attacks: dive and swoop_grab (fly), drop_attack (canopy), ambush (dig), lunge_from_water (swim), leap_off (climb). Each has a test with damage numbers (printed as `[modes]` lines).
- Foe brains: flyer, burrower, percher, climber. Arena: tree with six branches (tops 4 to 7 m, widths 0.5 to 1.8 m), soft-ground disc, cliff wall.
- View: blobs drawn at height with a ground shadow and a thin line down; bank roll; dug-in blob as a dashed outline (yours) or ring/mound (foe); dive and leap lanes end where they land.
- Marks carry `foe_mode`; `blob_marks.py stats` prints the mode x foe mode x style table. Tests: `test_blob_lab_modes.gd`.

## Not built
- `pull_under` (swim) is NOT built.
- Fly has no hover (unless `fly.hover` = 1). Fly vs dig bot fight is a deliberate stalemate: a flyer cannot see or hit a dug-in foe and an ambush cannot reach the air; the test asserts nobody is hurt.

## Tests
- Devtools suite: 4734 checks. First run had 3 failures, all in test_feedback.gd because `build/world_cli` was missing (exit 127); after `make build/world_cli build/terrain_cli`, test_feedback passes 19/19 and test_blob_lab_modes passes 105/105, test_blob_lab 610 total (0 failures). I did not re-run the whole suite a second time.
- Godot game tests (`run_m0_tests.gd`): NOT run.
- `python3 tools/loco/eval_gate.py --quick`: GATE PASS, 442 cases, newly broken 0, no RULER CHANGED.

## Stills (`docs/evidence/lab/blobs/modes/`, software GL, 1280x720 JPG)
- `still_fly.jpg`: a blue blob well above the red foe, thin line to its ground spot, yellow dive lane on the ground, label "up 5.5 m". The label overlaps the health bar a little.
- `still_canopy.jpg`: blue blob on a narrow red branch beside a brown trunk, balance bar with a green marker, label "6.2 m bal +0.45", drop circle on the ground under it with the foe inside.
- `still_dig.jpg`: dashed white outline and brown mound on the brown soft ground, label "UNDERGROUND 11 s", yellow ambush circle around it, foe just behind.
- `still_swim.jpg`: blue blob in the pond labelled "swimming", yellow lunge lane running onto the shore toward the foe.
- `still_climb.jpg`: grey wall seen from the front, label "on the wall 4.0 m", yellow lane down the wall. The foe is far behind the wall, so the lane does not reach it.
- `still_mixed_foes.jpg`: four foes: one on the ground, one flying ("up 6.0 m"), one on a branch, one "UNDERGROUND 9 s" shown as a ring and mound.
- Evidence script: `godot/lab/blobs/tests/blob_lab_modes_evidence.gd`.

## Unverified
- Nobody has played it with a keyboard; feel, the fly bank rate and the canopy balance difficulty are starting values.
- The separate bottom "mode line" I added in `hud.gd` does not show in the stills; the mode text visible is the panel line `mode you: ...`. I did not find out why.
- Bot fights: some pairs are lopsided (e.g. ground vs dig lost, canopy vs ground lost); the test only asserts nobody errors and someone is hurt.

## Shared files edited
`core/sim.gd`, `core/blob.gd`, `core/arena_def.gd`, `core/factory.gd`, `core/tuning.gd`, `blob_lab.gd`, `modes/ground.gd`, `view/view3d.gd`, `view/hud.gd`, `tests/test_blob_lab.gd` (one line), `README.md`, `tools/lab/blob_marks.py`, `godot/devtools/tests/run_devtools_tests.gd` (one line). Not edited: `core/brain_util.gd` (planned threat() skip of hidden foes was not done).
