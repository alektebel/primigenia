# Brief: remove the visible self-collisions on the alpha creatures

Tracker test **COLL-1**; decision **A250.2** (owner: "we should validate that when a creature moves, it doesn't collide with itself"). Pillar: the creatures must look solid (VISION: a creature the owner built should not clip through itself). Branch `fix/self-collision-alpha` = `tools/self-collision` + main. Agent: Sonnet 5.5, worktree `cpore-wt/collide-fix`.

## Scope
Creatures: starter (`starters/e_first`), Rondo, Zanco, Espinodo, Garfio, Merodeador (and their swap looks bear/horse that the checker runs). Visual layer only: the C sim, `core/`, root motion, gait timing, event ids and snapshots are untouched. Out of scope: mouth/teeth (`godot/creature/fauces.gd`, `craneo.gd`).

## Numbers that prove it (all starting values from the checker, see `docs/briefs/self-collision-result.md`)
- Checker faults per creature and class, before → after (`build/eval-collide/before6` → `after6`); no body gets worse; baseline lowered only for bodies that improved.
- `make eval-collide-controls` still catches every positive control.
- `eye_position_guard.py` passes. `godot-first-quest-e2e` stays tick 7398, hash 842cb0e89089d1c4.
- `make -o godot godot-creature-test`: the 114 `zanca` foot-height failures gone or listed with cause.

## Order
1. Ground faults on death and actions (legs/wings under ground). Find the real cause (the `-1000` index report), not a guard.
2. Feet/shins through the belly in turns, gallop, sprint (foot targets outside the body capsule chain; no gait timing change).
3. Leg vs leg at turns.
4. Part placement overlaps on the six creatures (move the part, never the eye; list silhouette-changing moves for the owner).
5. Spine folds, only if seen in a render.
6. Zanca legs 1–3 cm under the ground (godot-creature-test).

## Evidence
Before | after stills/clips (software GL), page `build/parts-review/colisiones/index.html` top section "Arreglos" (Spanish), result note `docs/briefs/self-collision-alpha-fix-result.md`.
