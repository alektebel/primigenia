# Result: rule cards (DR-2a), branch devtools/rule-cards

**Not run:** the owner stopped all Godot runs for this task. Everything below that needs Godot is written but untested; see "Unrun checks".

## What exists
- `data/rule-cards/cards.json`: 35 cards (18 live, 7 differs, 10 not_built). Text copied from the register; `evidence` names the file that proves the state.
- `godot/devtools/arena/rule_cards.gd`: deck loader and filter, stage locator, marks file, read-only probes, card panel. `arena_scene.gd` only dispatches (the `rules` kind, Tab, Y, X, G, the rule id in the note meta).
- `Game.goto_arena` now maps `gallery`, `grid` and `rules` (with their `:args`) to `matrix_arena.tscn`. Before, `-- --arena=gallery` and `-- --arena=grid:...` looked for scenes that do not exist.
- `check.py owner-marks <file>` and its tests; `tools/decisions/tests/test_rule_cards.py` (deck test).

## Open the deck
`godot --path godot -- --arena=rules` (or `rules:A211`, `rules:combat`, `rules:A211.14`). G also cycles matrix, gallery, grid, rules.
Keys: Tab / Shift+Tab walk, Y holds (refused on differs and not_built), X does not hold, N note (meta has `rule`). Marks: `user://rule_checks.json`; then `python3 tools/decisions/check.py owner-marks <that file>`.

## Cards
A211: live 1, 6, 9, 11, 13, 14; differs 4, 5, 10; not_built 2, 3, 7, 8; A211.12 no card. Corrections to the brief's guesses: A211.10 is `differs` (the stage throws every spit as a lob, no distance choice, range not tied to the gland: core/src/combat.c move_reach and proj_spawn); A211.1 is staged on matrix sm_002.
Others: live A108.1, A164.2, A164.5, A62.1, A21.3, A69.3, A72.5, A192.1, A192.3, A82.3, A137.2, A137.4; differs A69.1, A72.3 (no jet on the stage), A203.1 (one wild foe per fight), A188.2 (pre-pass win rates are 0/0/40 % alone and 60/95/95 % with one friend, rule says 45-50 and 75); not_built A85.2, A89.1, A90.1, A124.2, A128.1, A132.1 (gallery cards that say NOT BUILT).
Only 35 cards, short of the aimed 30 to 50 only in spirit: all stageable combat and social rules whose state I could verify by reading are in; the rest of the 182 have no existing stage or could not be verified without running.

## Probes (live values)
pack_size (A211.1), gait_speeds (A211.13, best m/s per gait from the player's position per tick), spit_gap_m (A211.14, approximate: centre distance less the foe's radius_cm), fo_on (A164.2), loadout_slots (A21.3). No probe, because the extension does not expose it: momentum on a hit (A211.9: the fighter's ctx is exposed but not the damage multiplier), the spit reach constant itself, the look, trust slope (A82.3).

## Unrun checks (need Godot)
```
cd godot && nice -n 10 timeout 120 godot --headless --check-only --script res://devtools/arena/rule_cards.gd
nice -n 10 timeout 120 godot --headless --check-only --script res://devtools/arena/arena_scene.gd
nice -n 10 timeout 120 godot --headless --check-only --script res://devtools/arena/tests/test_rules.gd
make godot-devtools-test            # includes test_rules.gd, test_matrix.gd, test_gallery.gd, test_arena.gd
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 120 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot -- --arena=rules:A211   # stills for docs/evidence/rule-cards/ (JPG)
```
New `.uid` files for rule_cards.gd and the tests are created by Godot on the first run and should be committed then. The sprint key mapping in the arena was not verified by reading (the probe shows whatever gait C reports).
