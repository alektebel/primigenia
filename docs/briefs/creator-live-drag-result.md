# Creator package 1: result

Branch `ui/creator-live-drag` from f38cd2bc. Brief: `creator-live-drag.md`. Nothing merged, nothing pushed.

**Verdict: the held part now moves alone, at about 2 ms a step instead of a whole build, and nothing in the 3D view covers it. Legs and mouths still rebuild the body at each step. One blue dot of the studio's overlay is left for package 2.**

## Numbers
Headless, on this shared machine (load 17 to 25 on 16 threads). `test_live_drag.gd`, 20 steps, new place and new size in each. Before = plan, section 2 (same machine, load 14 to 16).

| | Before | Now: hatchling | Now: Merodeador | Target |
|---|---|---|---|---|
| step, median (spike / horn / plate) | 88 / 105 ms | 2.0 / 1.4 / 2.5 ms | 1.1 / 1.4 / 1.1 ms | under 8 |
| step, worst | 163 ms | 3.2 / 2.8 / 5.1 ms | 2.2 / 2.4 / 1.8 ms | under 16 |
| first contact | 126 to 136 ms | 8.9 / 5.4 / 10.4 ms | 3.0 / 2.8 / 4.6 ms | under 33 |
| full build in the same run | - | 73 to 97 ms | 76 to 78 ms | at least 8 times the step: it is 38 to 69 times |
| whole mouse event in the studio, median / worst | not measured | 8.2 / 9.3 ms | 8.3 / 9.8 ms | - |
| release (the one full build) | - | 76 ms | 143 ms | - |

- The table is the last run, on the final code. The whole event varies with the load: 7 to 13 ms at the median over four runs, worst 31 ms once. In a profile most of it was `studio.gd _update_dna` (2.7 ms, run twice per event), not the step.
- Other parts: 15 more types, all under 5 ms at the median. Two miss the first-contact target: the ear (18 to 60 ms, by load) and, once, the spitter sacs (34 ms).

## How
- `creature.gd`: new functions at the end (`live_ok`, `live_place`, `live_drop` and helpers); one line in `_clear()`. `build()` itself is not changed.
- `creature_view_real.gd set_genome`: while the left button is really down (`Input`), a step that changes one part moves that part. With the button up, every change builds whole at once, as before (keys, wheel, undo, scripts).
- Whole build on release; also at Esc with the button down, and on the next frame if the release is lost.
- In the hand the size is a scale of the drawn mesh by the builders' own size laws: spike and plate 0 % off, horn 3 %, eyes up to 18 %. The collar's pattern is the one from where the part was drawn. Release corrects both.
- `hit_body` no longer searches the skull for a point on the torso (3 ms to 0.1 ms); same picks on 960 points.

## After release against a fresh build
Every mesh box within 0.1 mm, same count: spike, horn, plate on both bodies; mirrored pairs, a pair that became a centre part, one-sided, over the hips and shoulders, turned and tilted, Esc, lost release, let go off the body, undo; and 15 other types. During the drag: same place within 2 mm, same side and same bone.
A wrong sink of 15 mm put in on purpose gave 63 failures.

**Not covered: parts mounted on a limb.** Our parts attach to the body's surface only; the test drags over the leg roots instead.

## Drawn over a held part
| | Before | Now |
|---|---|---|
| carried | green ring, two gold rings, ball, yellow wash, vertebrae, arrows, blue dot | the blue dot |
| off the body | the same, around nothing | the blue dot |
| turned or tilted | all | the ball in the hand, the blue dot |
| after the drop | all | one ring on the side facing the camera, the ball, the dot |

- The selected part no longer has the yellow wash, also when it is not held. My choice: it hid the part just placed.
- Stills (before, now): `docs/evidence/creator-live-drag/hatchling_antes_ahora.jpg`, `merodeador_antes_ahora.jpg`. Top to bottom: in the hand, off the body, 1 s after the drop.

## The blue knee and foot balls (added on request)
- They were fixed in metres: 33 px in radius on the starter, 7 px on Merodeador. Now `JOINT_PX` = 9 px in radius, the green bead's size (starting value), at any zoom.
- The area that answers is 14 px in radius (`HANDLE_PX`, 28 px wide), so it covers the ball with 5 px to spare. No change in `studio.gd`.
- Checked at 1280x720 and 1920x1080, both bodies, three distances: 9.0 px on the canvas, 13.5 on the 1920 window (answers 21). The check gave 160 failures on the old balls.
- The F10 option `joints` no longer changes these balls, only the vertebrae.
- Before and after: `docs/evidence/creator-live-drag/rodillas_antes_ahora.jpg`.

## Suites
All after the last code change, except those marked (1), which ran before the blue-ball change only.

| Suite | Result |
|---|---|
| `test_live_drag.gd` | 2408 checks, 0 failures |
| studio (weld 1667, picking order 103, studio 944 and the rest), interaction 202, nest-edit | 0 failures |
| `creator_solid_test` | 179 checks, 0 failures |
| fuzz bot | 18 seeds x 80 steps, 0 broke (14 of them (1)) |
| first-quest e2e | 4015 `013f320e700c9997`, unchanged |
| creature (1), symmetry (1), first-steps 6 runs (1), goals 12 runs (1) | 0 failures |
| collide, quick set (1) | red, and red the same way on the base: `bank:20261207` 282 faults, baseline 208 |

The full `make eval-collide` was not run: hours on this loaded machine, and `build()` is not changed.

## Needed from package 2 (`studio.gd`)
1. The blue dot: in `_handles()`, add to the first condition `or (view.has_method("held_part") and view.held_part() >= 0)`. `held_part()` is new in the view: the part in the hand, or -1.
2. `_update_dna()` at most once a frame: it runs on every `changed`, twice per mouse event.
3. `place_part` then `refit_part` send two changes per event; one would halve the step.

## Not checked
A real graphics card, a person's hand, frame rate. No clip: at a fixed frame rate it would not show the difference in speed.

## Left
- Legs and mouths: still a whole build per step, by the plan. Their marks do go away.
- `ui/cinematics` also edits `creature.gd`: the change here is one block at the end plus one line in `_clear()`.

## Follow-up: legs without joints
- `fix/creator-solid` merged up to 7c76dbdd. `leg_handles` returns nothing for a leg part without `f` (sprinter, sucker, spring, hoof, gecko), so no ball is drawn there.
- `todo_fitted_balls` and `todo_joint_balls` pass (17 checks; the balls are 9 px). Rerun after it: `test_live_drag` 2408, studio, interaction, `creator_solid_test` 208: 0 failures; first-quest e2e unchanged.
- For the bug hunt: `editor_fuzz.gd` line 194 (`aim`, "under a foot") takes `leg_handles(...)[1]`, which is now an error when the first leg is one of those five. Not run into here: the fuzz bot was not rerun.
