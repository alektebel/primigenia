# Brief: UI (playtest P2: b8dde2, 990d7d, 870702)
Owner: "I still see the zanco tag"; "what do you mean E spined fossil"; "stamina should ideally go next to the creature like a circular bar, like botw".
Open the three notes' screenshots first. Files: godot/ui/** (names, quiet signs, strings). Branch ui/run-attack is editing island.gd, player_input.gd,
stage_ui.gd and devtools/speed-stamina is editing strings.gd and project.godot: keep edits there to the fewest lines, and list them in the report.
1. b8dde2: no species/name label over any creature, the player's "Starter B: Lean runner gen 1" included, unless it is selected, hovered or observed.
   Respect the existing names_always setting (that keeps them on). The selection marker stays.
2. 990d7d: find that text and its context; rewrite it as a plain action ("E: dig up the fossil"-style, English and Spanish). Check sibling prompts.
3. 870702: an original round stamina ring beside the player's creature, following it in screen space; visible only while stamina drains or refills, fades out
   (ease-out, at most 250 ms, honours reduced_motion). It shows the run bar (player.stamina 0..1000), and the corner bars stay until the owner decides.
   Palette and line style from docs/godot/UI-DIEGETIC.md. No copy of any game's art. Stays on screen at the edges and at every zoom; hidden in the map view.
Evidence: JPG at 1280x720 and 1920x1080, day and night, docs/evidence/godot/ui-tags/. Suites: ui_test, godot-test, play-test, devtools. Tests must fail before.
