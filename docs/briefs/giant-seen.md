# Brief: the giant is seen (alpha ending)

Owner, 2026-12-22 (A257): "seeing the giant for the first time..." and "yes to the terrain proposal, and add the giant". Branch `quest/giant-seen`, from `rules/review-batch` b4676f2a.

**Goal.** After evolving, one last task sends the player to the pass. Reaching the overlook is seeing the giant: the `giant_seen` signal fires once, the cinematic plays (about 3 s of waiting when there is none), then the end card.

**Not in it.** Getting past the giant (the A167 lure) comes after the alpha.

**Rules.**
- Places live only in `godot/game/stage/pass_places.gd`: post = mark "Pass guard" (5, -174); overlook = mark "Overlook", or (0, -103) while the island has none.
- The giant harms nobody, cannot be bitten and cannot be passed. Walking home is always possible.
- No layout, snapshot or stage version change. Event 38, reserved for the giant, is used; the next free id stays 44.
- One visual giant: `cine/cine_giant.gd` of `ui/cinematics`. Its look waits for the owner.

**Starting values** (`core/include/cpore/world.h`), checked by `tests/test_giant.c` and `test_giant_seen.gd`: reach 7 m, guard circle 14 m, front line 1 m, a throw every 20 ticks lasting 5 ticks at 2 m a tick. In `pass_places.gd`: seen within 10 m of the overlook or 45 m of the giant.

**Proof.** `make giant-test`; `test_giant_seen.gd` on seeds 1, 7, 42; goals bot on the same seeds in both orders; stills in `docs/evidence/giant/`.
