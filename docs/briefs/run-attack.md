# Brief: controls (playtest P2: 2d7828, 51d0b8, 4f8fe4)
Owner: "if I select a place to go, I want to keep going or sprinting at that place while I'm able to select creatures... right now, if I select a
creature, my creature stops"; "if I select a creature and attack it, I cant sprint to it"; "it just goes walking slowly".
Files: godot/game/player/**, the island.gd / stage_ui.gd input and selection code. Do not edit devtools, terrain, shaders or flora.
First reproduce each with a test that fails on the current code and write the real cause in the report; nothing is diagnosed yet.
1. Selecting a creature (any click path) never cancels the current GO / heading / sprint order. An explicit verb order still replaces it.
2. Approach-to-attack runs by default and honours the sprint keys; it stops running in reach so the strike lands as today.
   Same for approaching to other verbs ONLY if sprint/run keys are held (befriending should not charge by default).
3. C changes: if the order struct has no run flag for attack approach, STOP and report the smallest C change (event ids, stage version, goldens hit);
   do not make it. Note CP_STAGE_VERSION 4 is reserved by climate/m3-sim.
89e156 (pack defends) is out of scope: the owner has not confirmed the reading.
Suites: actions, godot-test, play-test, e2e seed 1.
