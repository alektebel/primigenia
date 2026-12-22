# Wings: result (2026-12-22, stopped: owner moved the priority to the alpha)

Branch `art/wings`. Not merged; wings are not in the alpha's valley. Look only. Owner page (Spanish): `build/parts-review/alas/index.html` in the worktree (not committed); stills in `docs/evidence/wings/`.

## What is in the branch
- Three wings in code (`godot/creature/wing_looks.gd`, `shaders/feather.gdshader`): membrane, feathered, flipper (Aceitera). Folded / half / spread blend shapes, partial fold on the upstroke. Numbers and sources: `wings.md`.
- Planeador second pass (`godot/creature/planeador_look.gd`, commit 94976c16), **on by default**: keeled chest, neck, hooked beak with gape line, tail fan, feathered thighs, feathered wing. It was built before the cancel arrived and the owner has not seen or accepted it. To drop it: revert 94976c16 (the Planeador goes back to the membrane wing on its old body; not tested after a revert).
- `CPORE_OLD_WINGS=1` shows the old wings and old Planeador. `CPORE_PLAN_WING=membrane`, `CPORE_PLAN_BEAK=long` show the other options.

## Checks
| Suite | Result |
|---|---|
| godot-test, godot-studio-test (944), godot-play-test (251), godot-actions-test (555) | exit 0, 0 failures |
| godot-first-quest-e2e | exit 0, tick 7398, hash 842cb0e89089d1c4 (unchanged) |
| godot-creature-test | exit 2: creature 1598/0, realism 64/0, radial 286 with the 2 old failures (Babosa, Zancuda); make stops there, so test_fit and test_joint_fold (1392/0) were run by hand, both exit 0 |

No mesh fixture was re-recorded.

Self-collision (`eval_collide.py`, changed bodies only, not the full corpus), old looks → new:
- review:flyer (Planeador): 1759 → 758 faults (baseline 1759).
- bank:20688833: 383 → 383.
- canon:aceitera: **231 → 290, worse** (not in the baseline). The extra faults are flipper against body. Likely cause, not proven: the checker reads only the folded base mesh, so in poses where the action layer rotates and opens the wing it rotates the folded shape into the body. The blend-aware check (`wing_clearance.gd`) finds at most 4.2 cm at the top of the beat and 1.9 cm in the display pose.
- `wing_clearance.gd`: starter with feathers up to 8.6 cm into the back at the top of the beat; Planeador about 2 cm at the root (3 cm at beat top). Standing with a beating wing puts the tip under the ground (the game beats in the air).

Triangles per wing side / creature draw calls: Planeador 3888 (12 meshes) / 59 → 1992 (2) / 44; with membrane 5016 (2) / 44. Aceitera 1848 / 30 → 864 / 27.

## Handoff
Waiting on the owner: whether to take the branch at all after the alpha; membrane or feathers and which beak on the Planeador; flipper size.

Not verified: any in-game capture of real takeoff, flight or landing; the studio editor view (it may show wings folded); `wing_insect` (untouched); the full 275-body collision run; the landing clip on the page is a scripted sequence, not the game's flight.

## Later (after the alpha)
- Planeador rework (cancelled): folded wing reads as a smooth saddlebag with a shoulder lump; folded membrane looks like two rolled tubes on the back; four legs plus wings reads as a griffin; legs thin and thigh feathers barely visible; long beak option and 1.5x size undecided (bigger in game changes what the sim reads).
- Reconcile the Aceitera collision count (make the checker apply blend shapes, or fix the flipper).
- Starter feathered wing: inner feathers in the back at the top of the beat.
- Studio view: decide whether wings show spread.
- Aceitera legs (another job). Insect wings.
