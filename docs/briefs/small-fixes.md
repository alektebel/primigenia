# Brief: small fixes (one commit each, owner A106 and review findings)
1. Slope material, softened (e1a940). Start from commit 4921f15a on world/foliage-fade (cherry-pick, then change). Owner: soften. It turned every scree face above 30 degrees (normal.y 0.866) dark blue-grey.
   Aim: mixed rock and scree in patches on 38-50 degree faces, brown-grey close to the surrounding ground, full rock only above about 50 degrees; scree on 30-38 stays. Day and night, e1a940 view plus four more steep views.
   Mean luminance of the e1a940 slope within 15 % of before; say what you measured. No new taps.
2. godot/game/tests/run_attack_test.gd: with --fixed-fps 60 it gives up before the island is built, then hangs. Wait by wall clock (60 s), fail cleanly and quit. Add it to the Makefile next to the other godot tests. Commit its .uid.
3. "E:" prompts over finds and shards (part_nodes.gd, shard_nodes.gd): smaller and lower, anchored just above the find; readable day and night at 1280x720 and 1920x1080.
4. Striped leaves (horizontal line pattern on big close leaves, see 70bc78's screenshot; also in older builds). Find the cause (shadow acne, leaf veins, alpha_to_coverage?) and fix it or report it.
5. click_peck_test fails 6 checks on main ("starter B has the peck in its loadout" and downstream): find out whether the test or the game is wrong; fix the test only if the game is right, otherwise report.
Not in scope: C core, player_input, dig, creature posture. Suites: godot-test, play-test, ui_test, look tests; rock stretch on low and medium against main (40/42 fails there under software GL: report equal or not).
