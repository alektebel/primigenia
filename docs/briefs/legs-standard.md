# Proper legs for the starter and every standard leg (LEG-1)

Owner 2026-12-22, looking at the starter in Blender: "yes give the starter proper legs". Tracker test PART-1 (legs). Pillar: creatures that look alive. Look-only: the C sim owns movement; hashes of the sim must not change.

## Problem
The starter (`godot/game/data/starters/e_first.json`: parts `fauces`, `pata`, `pata`) uses the standard leg `pata`: straight tubes with a ball at each joint, no thigh muscle, no real ankle. It fails the leg rules written from real animals in the feet work (`tools/eval/eval_legs.py`, `docs/briefs/` of branch `art/feet`, now on main): the new `zanca` leg passes them but only Zanco uses it. The starter is the creature the player looks at all game.

## Task
Rebuild the standard leg's LOOK so it passes the leg rules, for a four-legged walker, keeping its skeleton, joint positions, foot contact points, reach and the animation hooks exactly (the leg solver, the collision fixes merged on 2026-12-22 and the gaits must not notice):
- thigh with muscle volume tapering to the knee, narrower shin, a real ankle (hock) and a foot with toes and claws that sits flat; no ball joints showing; skin continuous from body to thigh (no ring at the hip);
- front and hind legs differ (shoulder/elbow vs hip/knee/hock) where the genome says front or hind;
- thickness follows the creature's mass and the part's own width setting (the editor's leg width control keeps working over its whole range, min and max);
- the look tuner keys and overrides keep working; triangle and draw budgets not above today's leg.
Applies to every creature using `pata` (list them with before/after); creatures the owner approved as they are (Rondo's legs: "rondo running was much better before", restored on main) must not move worse: show them first.

## Proof
- `eval_legs` before → after per creature (old leg fails, new passes; do not tune limits).
- `make eval-collide --quick` and per-body runs for the starter and the four valley species: no body worse than `tools/eval/collide-baseline.json`.
- Movement scorecard (cpore-motion skill): no regression in foot slip or penetration.
- Suites exit 0: godot-test, godot-creature-test (test_creature 1598/0 on main), godot-studio-test, godot-nest-edit-test, godot-play-test, godot-actions-test, godot-look-tuner-test, godot-first-quest-e2e (tick 7398, hash 842cb0e89089d1c4 unchanged). Mesh hash fixtures re-recorded only for creatures with `pata`, listed old → new.
- Owner page (Spanish, plain): `build/parts-review/patas-estandar/index.html`, antes | ahora, side / three-quarter / front / walking clip, starter first, then each creature with `pata`.
