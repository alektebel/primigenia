# Brief: friends defend you (playtest 89e156, confirmed by the owner 2026-11-25: A106)
Owner: "my friends should attack with me if somebody attacks me, in some distance".
1. First report what exists: which creatures count as friends (befriended, own species, family), whether C knows it, whether they follow, what AI state they have, how many may fight at once
   (w->active is one fight at a time). If defending needs more than one simultaneous fighter in combat.c, or a snapshot/layout change, STOP after writing the smallest design with 2 options; do not build it.
2. If it fits: when a wild creature starts a fight with the player (or the player with it) friends within R join against that creature; they stop when it dies, flees, the player flees out of R2, or their hp is low.
   Timid species may flee instead. Nobody attacks other friends. Starting values with a test each: R 25 m, R2 60 m, hp threshold 30 %.
3. Determinism: no RNG outside the existing streams; next free event id is 32; snapshot stays 16; CP_STAGE_VERSION 4 is taken by climate/m3-sim (in flight, edits stage_world.c steering): keep the diff small and
   local, and report whether goldens or scenarios change. With no friends, everything stays bit-identical.
Tests that fail before; make test, godot-test, play-test, actions, devtools, e2e 1/7/42, soak 2 min. Visual: existing animations only.
