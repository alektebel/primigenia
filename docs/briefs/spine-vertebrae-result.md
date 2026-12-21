# SPINE-V result: short vertebrae, drag-to-bend, no rotation handle

Branch `fix/spine-vertebrae` (from main `claude/v0.1-restore`). Tracker test: ED-2. Not merged.

## What Codex's WIP had right and wrong
Right: the genome keeps its few control nodes (`doc.nodes`, unchanged format, so saves and the sim are untouched); the editor draws short vertebrae from them (`godot/studio/vertebrae.gd`, an editor-only resampling of the Hermite curve through the controls, never serialized); a drag works on a fractional address on that curve (`model.pull`) with inextensible links and joint limits, so neighbours follow and change angle; the blue sphere handles are gone (the spools are picked directly); picking order parts > spine kept; its tests passed (`make godot-studio-test` exit 0 before my changes).
Wrong / unfinished: the vertebra spacing was `.35 x local body radius` (clamped .045..22), so vertebrae grew, shrank and changed in number with thickness (my brief said so; the owner's third point says the opposite); the "Añadir/Quitar vértebra" buttons had been deleted without being asked for (restored); no test for fixed size, for old saves, or for "no rotation handle".

## What changed
- `vertebrae.gd`: `PITCH := .08` genome units, fixed. `pitch(radius)` ignores its argument. Why .08: the starter spines are 1.0..1.4 long, so the starters show 13..18 vertebrae (measured: Starter E 18, A 14, B 18, C 16, D 13, Hatchling 14), the 6.2-long Merodeador 78. Starting value; the tracker test (ED-2) is where the owner checks it. Vertebra size (spool scale) is the pitch times a taper at the two ends only: it no longer depends on thickness.
- `studio.gd`: add/remove vertebra buttons restored (they act on the control node under the pointer).
- `test_spine_v.gd` (new, in `make godot-studio-test`): see tests below.
- `spine_clips.gd`: scripted-input clip and timing recorder for the evidence page.

## Not changed on purpose: the part rotation bead
The owner's "circle cursor" on the spine was the row of blue spheres on main (see `docs/evidence/editor/spine-vertebrae/columna-antes-main.jpg`); the WIP already removed them and nothing circular is left on the spine. The green "rotation bead" in `creature_view_real.gd` / `studio.gd _handles()` belongs to a selected PART (it turns an eye, a horn...) and does not touch the spine. I did not remove it, because removing it would delete part rotation, which nobody asked for. Test: with no part selected `_handles()` is empty, and pressing a vertebra starts a drag (`kind == "node"`) and never a rotation. If the owner meant the part bead too, say so; it is a small removal.

## The "nest_edit refused: code -11" lines
Code -11 is "you have not discovered that part yet" (`_nest_refusal_text`). The monkey test (`editor_monkey_test.gd`) confirms random bodies, including undiscovered parts, so the refusals are expected. The same test on a clean checkout of main prints the same lines (main: 36, this branch: 25 in one run); exit code 0 on both. Not caused by this branch and not a fault.

## Tests (all fixed seeds)
`test_spine_v.gd`: every `godot/game/data/*.json` with a spine imports and exports with the same control nodes (outline difference 0, tolerance 1e-6 genome units), its vertebrae lie on the body curve within .002, spacing within .45..1.55 pitch, count = length / pitch +-1; a synthetic old save of three 1.2-long segments resamples to 40..50 vertebrae; 4 seeds x 40 random thickness edits change neither the vertebra count nor any vertebra's size; 700 random drag sequences x 8 steps: total spine length changes < 1e-3, `chain_violations` empty, vertebra gaps .4..1.6 pitch, and a drag turns at least two links in > 600 of the 700; scroll over a vertebra thickens/thins the body there and leaves count and sizes; no handle on the spine. (A mutation putting the radius back into the pitch makes it fail.)
Existing: `test_spine_chain.gd` (600 sequences), `test_picking_order.gd` (parts > spine; every vertebra, 24 px reach, with the new count), `test_vertebrae.gd`, `test_budget.gd`, editor monkey.

## Speed (software GL, 1280x720, machine under heavy load by other agents, so noisy)
One editor frame while a vertebra is dragged (model edit + rebuild + draw), best of two runs: Starter E 130 ms before / 216 now; Merodeador 203 / 310; Hatchling 87 / 161. The CPU part (`_apply_model`) is .1..0.5 ms in both. `test_vertebrae` times a 32-control solve + sample. Under software GL the extra vertebrae cost about 1.5x per frame; on a real GPU the 18..78 instanced spools are not a cost. Not measured on a GPU (rule).

## Evidence
`build/parts-review/columna/index.html` (Spanish; five clips, scripted input, no real mouse; git-ignored like the other review pages) and JPG stills in `docs/evidence/editor/spine-vertebrae/`. In the clip of the head the press lands on vertebra 16 of 18 (near the head): the last vertebra and the end arrow sit under the head, off the top of the frame at that zoom; the end drag is covered by the tests, not by a clip.

## Unconfirmed by the owner
Reading of point 3 (scroll = body thickness only, vertebrae constant). Also: pitch .08; part rotation bead kept; add/remove vertebra buttons restored.

## Suites
See the Handoff.

## Handoff
Done, committed on `fix/spine-vertebrae`, not merged, no push. Suites run with `make -o godot <target>` (extension already built, core identical to main and to `all-fixes`; no second scons run), software GL / headless, Dummy audio:
- `godot-studio-test` exit 0 (studio 944/0, editor pass 300/0, spine chain 72000/0, vertebrae 12002/0, spine-v 187774/0, picking order 88/0, budget 425/0, bar names 58/0)
- `godot-nest-edit-test` exit 0 (20/0, eye 16/0; run after the pitch change)
- `godot-editor-exit-test` exit 0 (exit 37/0, owner case 10/0, monkey 60267 inputs, 446 sessions, worst case 4 Esc, 0 failures, skip 62/0)
- `godot-play-test` exit 0 (251/0); `godot-test` exit 0 (M0 4848/0)
- `godot-first-quest-e2e` exit 0, tick 7398 hash 842cb0e89089d1c4 (equals main)
- `make proof` exit 0 (stage 11: 4546 states, a..e PROVED, tie 185 checks 0 failures; seeded regressions fail as required)
Not verified: a real mouse; a GPU; frame timings are noisy (shared loaded machine); the last-vertebra / end-arrow drag has no clip (tests only); the Spanish page was not read by the owner.
Open for the owner: reading of point 3; pitch .08; keep the part rotation bead (it is not on the spine); the restored add/remove vertebra buttons.
Next free ids: unchanged (no event id, no snapshot).
