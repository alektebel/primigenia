# Brief: dev switches (playtest P3: 299e28, 79d9ea)
Owner: "infinite stamina for now as well"; "let me x2 or x5 the speed in order to debug it easily".
Files: godot/devtools/**, the options/settings entry, docs/godot/DEVTOOLS.md. Do not edit player_input.gd, terrain or shaders (other agents).
1. Time scale x1 / x2 / x5 with one key and an on-screen chip. devtools/time_control.gd exists: read it first, extend it, do not duplicate.
   The sim stays at fixed tick: run more ticks, never a bigger dt. Pick a key that is free and state it.
2. Infinite stamina dev toggle, DEFAULT ON for now in dev builds, visible in the dev options. Must cover run stamina and move stamina.
   Try the existing debug order first (DBG_HEAL, console "give stamina"). Recorded sessions must replay to the same hash. No silent effect in
   tests, scenarios, soak, e2e or the loop bot: it must be off there. If the C core has to change, STOP and report instead.
3. Tests for both (incl. replay hash equality, off by default headless). Suites: devtools, godot-test, play-test.
