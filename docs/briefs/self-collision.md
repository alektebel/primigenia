# Brief: self-collision checker (`make eval-collide`)

Branch `tools/self-collision`, worktree `/home/diego/Desarrollo/cpore-wt/self-collision`. Tracker test **COLL-1**, decision **A250.2**. Pillar: creatures that look alive and believable (`docs/VISION.md`).

## Owner's words (2026-12-21)
- "we should validate that when a creatures moves, it doesnt collide with itself."
- "merodeador teeth canines still are perforing the skin."
- Standing rule: a part's base and inner borders stay inside the body, not out.

Nothing tests any of this today. This task builds the instrument; it does **not** fix creatures, parts or animation.

## What it does
For every creature and every motion the game can play on it, sample the animated pose at a fixed step and test, on the real posed meshes:
1. PART vs PART (not attached to each other).
2. PART vs BODY: a part enters the skin only at its own root zone; at the root there is no gap and no rim outside the skin.
3. BODY vs BODY: spine sections passing through each other (coils, tight turns, humps, long necks).
4. BODY/PARTS vs GROUND: nothing below the ground plane except foot contact; no planted foot floating.
5. MOUTH: no tooth through skin, lip or the opposite jaw at any jaw angle (reuses the routine of `art/mouth-teeth` if it exists, else our own).

## Method (starting values, marked; this test is their check)
- Meshes as the game builds them: body skinned on the CPU from the skeleton pose, parts and leg segments with their node transforms. Broad phase: world AABB per component. Narrow phase: Godot's `TriangleMesh` BVH (C++) with ray queries; sampled surface points of one component against the other's closed solid; depth = distance from the point to the exit triangle (min over 14 ray directions). Details and limits in `self-collision-result.md`.
- Fault = depth over `clamp(0.5 % of body length, 0.5 cm, 3 cm)`, on 2+ consecutive samples.
- Allowed contact zones (declared, never "everything near"): root ball of a part, joint ball of a leg chain, consecutive spine sections by arc length. Rules in the result note.
- Samples: >= 30 per second of motion, >= 2 full cycles, flat ground plus 12 % up and down slopes plus a tight turn for locomotion.
- Creatures: the 15 review creatures, every creature file in `godot/game/data`, the starters, 200 seeded editor random bodies (`StudioModel.random_doc`) and the 60 movement-eval bank bodies.
- Runs headless, sharded; under 20 minutes for everything; `--quick` for a handful.

## Proof the checker is right
- 6+ positive controls (legs crossing, tail through body, horn rooted in the opposite side, over-long canine, neck bent 180 degrees, foot under ground), each caught with the right pair named.
- 3+ negative controls reported clean.
- The 10 worst real faults rendered (software GL, two angles, parts highlighted) into `docs/evidence/collide/`, looked at, and counted: real or wolf. If it cries wolf, fix the checker before reporting numbers.

## Deliver
`build/eval-collide/report.json` + `report.md` (creature x motion table, totals, top 30); `tools/eval/collide-baseline.json` (the run is the baseline; `make eval-collide` exits non-zero when faults exceed it; `--update-baseline` rewrites it); owner page `build/parts-review/colisiones/index.html` (Spanish); fix classes ordered by visibility; `docs/briefs/self-collision-result.md` with a Handoff section.

## Rules
`AGENTS.md` in full. Software GL or `--headless`, `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. No pkill. No installs, no pushes, no merges. Evidence as JPG; frames deleted after encoding. Do not loosen thresholds to flatter the baseline.
