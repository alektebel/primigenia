# Result: self-collision checker (`make eval-collide`)

Branch `tools/self-collision` (from `integrate/batch-2`). Tracker test COLL-1, decision A250.2. Built the instrument only; no creature, part or animation was changed. Every threshold and zone below is a **starting value** (the first full run is the baseline, `tools/eval/collide-baseline.json`).

## How it works
1. `godot/devtools/collide/collide_probe.gd` builds the real `Creature` through the action-test harness (G73 locomotion controller, action layer, scripted feed), and `collide_motions.gd` plays idle, walk, run, sprint, turn L/R in place and moving, back, side steps, 12 % slopes up/down and **every action file** at 30 samples/s, at least 2 cycles, warm-up first.
2. `collide_check.gd` poses real geometry each sample: body skinned on the CPU from the skeleton, parts and leg segments with their live node transforms (the `BoneAttachment3D` globals are stale until a frame is processed, so the transforms are rebuilt by hand). Broad phase = world AABB per component; narrow phase = Godot's `TriangleMesh` BVH rays.
3. Tests: PART vs PART, PART vs BODY (skin), BODY vs BODY (spine capsule folds + skin pinch), BODY/PARTS vs GROUND (+ planted feet floating), MOUTH (tooth vs skin, gum, lip, jaw, by edge crossings), and root-gap (unvalidated, see below).
4. A finding gives class, the two parts, depth (cm and % of body length), motion, time, worst sample. Fault = depth over threshold on **2+ consecutive samples**. Threshold T = clamp(0.5 % of body length, 0.5 cm, 3 cm); ground and foot-float max(T, 1 cm / 1.2 cm); mouth 0.6·T.
5. `tools/eval/eval_collide.py` shards bodies over Godot processes and writes `build/eval-collide/<label>/report.{json,md}` (creature x motion table, totals, top 30). It exits 1 when any body has more faults than `collide-baseline.json`; `--update-baseline` rewrites it on purpose.

### Allowed contact (declared, exact)
- Root zone of a part: points whose axial coordinate from the part's anchor is <= max(55 % of the part length, 2 base radii) may be inside the skin (a fat base sits half-sunk: crests, sacs, beaks). Looked at in renders; the first value, 30 %, flagged crests and sacs wrongly.
- Eyes and stalks (`ojo`, `eye_triad`, `tallo`, `eye_stalk`): the whole part may be buried.
- Leg hip unit and thigh (`upper`) are embedded: not tested against the body. Shin and foot are. Consecutive leg segments are exempt from each other (tendon sheaths run inside the shin by design).
- Part vs part: an overlap whose point is inside the body is ignored (nobody can see it).
- Mouth units (fauces with teeth): skull pieces are not tested against the body; teeth are tested only against their own unit's skin, gum, lip, jaws, and only beyond the first 35 % of the tooth (its root).
- Radial bodies (brujula, corona, cuarteta): no skeleton, so no part-body, no body-body, no ground test, no actions (the action body map cannot be built for them); only part-part and locomotion. The body mesh lands in an `other` unit and is excluded from part-part.

## Proof the checker is right (`make eval-collide-controls`)
Static poses made on purpose, each caught with the right pair named:

| positive control | caught as |
|---|---|
| legs crossed | part-part `pata_1.lower` / `pata_1_m.foot` 3.7 cm, `pata_1.foot` / `pata_1_m.lower` 3.3 cm |
| tail through body (tail bones bent 330 deg) | body-body `spine_3` / `spine_30` 28.6 cm |
| horn pointing into the body (180 deg, 0.6 scale) | part-body `cuerno_3` / body 8.5 cm |
| over-long canine (merodeador, look cat) | mouth `Tooth6` and `Tooth7` / `MaxillaSkin` 6.2 and 6.7 cm |
| neck bent 200 deg | body-body `spine_46` / `spine_67` 15.4 cm |
| foot under ground | ground `pata_1.foot` 6.6 cm |
| leg through belly | part-body `pata_1.lower` 38.2 cm |

Negative controls (clean blob, clean snake, clean table) report 0 faults in static/idle (snake also walk/run/back). The "horn rooted in the opposite side" control is approximated by a horn turned into the body, not a horn moved across it.

Wolves found and fixed in the checker while looking at renders: thigh inside the belly, skull pieces inside the head, tendon sheaths, fat crest/sac bases, a radial body's own mesh, and the radial ground offset.

## Baseline (first full run)
286 bodies: 26 named review looks, 200 editor random, 60 bank; 4583 body x motion runs. 24 of 26 named bodies and 284 of 286 bodies have at least one fault (clean: cuarteta, corona, which are only partly covered). Faults (body x motion x pair): **71 360** = mouth 35 742, part-part 16 583, part-body 11 286, ground 5 861, body-body 1 831, foot-float 57.
Worst review creatures by fault count: garfio 4 068, rondo (bear look) 3 591, espinodo 2 744, d_knuckle (bear look) 2 457, acechalunas (croc) 2 136, babosa (rodent) 2 123, b_runner (wolf) 1 937, merodeador 1 888.
Commonest pairs: pata lower/foot vs body (6.8 k), cheek and canine teeth vs gum/skin/lip/jaw, thigh vs foot of another leg, eye vs horn and eye vs ear, foot vs foot and shin vs shin, spine skin pinch, thigh/shin/body vs ground, wings vs ground in death.

The 10 worst (one per creature, class-capped) were rendered and looked at (`docs/evidence/collide/`, owner page `build/parts-review/colisiones/index.html`): **8 are clearly real** (flyer wing and zanco legs under the ground on death, babosa and rondo feet through the belly, espinodo horn into the body, acechalunas lure through a foot, a_grazer front shins crossing, merodeador canine through the lip). **2 are not decidable by eye** (d_knuckle death and garfio roar-move body-body folds): the numbers say the spine folds through itself, the stills do not show it.

## Runtime
`--quick` (6 bodies, 10 motions): 35 s. Full run: named 18.5 min (8 workers) while random+bank (4 workers) ran at the same time and took 25.1 min, on a machine at load 12 to 18 shared with other agents. So the full run is **over the 20 min target** (about 25 min wall); random and bank use a reduced set of 10 motions, at most 100 samples each. Cost per sample is 12 to 40 ms for complex creatures.

## Fixes by visibility (not done here; first fix wins most)
1. **Ground faults on death and in actions** (`ground`, 5.9 k): legs and wings go 0.5 to 1.9 m under the ground. For zanco and a_grazer:horse the action layer logs `Invalid access of index '-1000'` in `godot/actions/action_body_map.gd:54` (`bone_ring` has no ring for some bone) when the body map is built, so the ground clearance in `action_solver.gd::_ground_clear` never runs. Fix the body map, then clamp wing/leg targets in the death action.
2. **Feet and shins through the belly** (`part-body`, 11 k): legs cross the body in turns, gallop and sprint. Where: leg solver in `godot/locomotion/` (stance/swing foot targets) and `godot/creature/creature.gd::solve_legs`; keep the foot target out of the body's capsule chain.
3. **Teeth through gum, skin and lip** (`mouth`, 35 k, 97 bodies): cheek and canine teeth poke through the jaw pieces. Where: `godot/creature/fauces.gd` tooth placement; reuse the check from branch `art/mouth-teeth` (`tri_intersect.py`) as the build-time gate.
4. **Eye vs horn / ear, horn vs horn** (`part-part`): part placement on the same ring. Where: part placement by `t` and `ang` (`godot/studio/model.gd::place_part`, and the build in `creature.gd`), or reject at editor placement. (Function names in this list are my best reading, not all opened.)
5. **Leg vs leg** (shin/foot crossing at turns): leg spacing in `creature.gd` hip placement and the swing path in locomotion.
6. **Spine folds** (`body-body`, death and tight turns): bend limits per bone in `godot/locomotion/loco_rig_adapter.gd::_bend_spine` and the death action.
7. Low: skin pinch on tight turns, foot-float on slopes.

## Not covered or weak
- Shader skin deformation and skin thickness are not geometry; only the CPU skin is tested.
- Radial bodies: part-part and locomotion only (see above).
- At most 40 surface points per component; depth is the min over 14 ray directions, an approximation; thin parts can slip between points.
- **root-gap (the base rim visible outside the skin) is computed but unvalidated and noisy; it never counts as a fault.** The owner's rim rule is therefore **not** enforced yet.
- Death, stagger, hit and others are forced states in a scripted feed, not game-driven.
- The mouth rule is my own GDScript implementation (edge crossings through `TriangleMesh.intersect_segment`, depth = the shorter side, as in `tri_intersect.py`); the branch's routine is numpy-only and runs under Blender, so it could not be reused. To unify at merge.
- Two of the ten worst were not confirmed by eye.

## Handoff
- Run: `make eval-collide` (all), `make eval-collide-quick`, `make eval-collide-controls`. Output `build/eval-collide/<label>/report.md`. Gate exits 1 when a body gets worse than `tools/eval/collide-baseline.json`; refresh deliberately with `--update-baseline`.
- Rendering and the owner page: `python3 tools/media/colisiones.py pick|render|page` (software GL, clips and stills; frame sequences are deleted after encoding). Verdicts by eye live in `docs/evidence/collide/verdicts.json`.
- Combine separate runs with `--merge named,radial,randbank --label full`.
- Owner to look at: the page, and decide whether the 55 % root zone and the thresholds are right. COLL-1 is **not** Passed until the owner confirms; A250.2's rim check needs root-gap validated first.
- No event ids, snapshot versions or C core touched.
