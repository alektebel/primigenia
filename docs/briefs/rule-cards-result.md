# Result: rule cards (DR-2a), branch devtools/rule-cards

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

## What was run (2026-12-06, after merging claude/v0.1-restore; snapshot 23, register 212 decisions / 710 rules)
- `make godot` rebuilt the extension (core/ changed in the merge) and `make build/world_cli` rebuilt the stale CLI (test_feedback's replay failed on the old binary).
- `--check-only`: rule_cards.gd passes. arena_scene.gd reports "Identifier not found: Game" at line 99; main's own arena_scene.gd gives the same message, so it is the autoload being absent in --check-only mode, not new.
- Devtools suite (`godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://devtools/tests/run_devtools_tests.gd`): **3982 checks, 0 failures** (includes test_rules.gd). test_gallery.gd's G cycle now reads gallery, grid, rules, matrix, gallery; each list keeps its place.
- `make decisions-check`: OK, 212 decisions, 710 rules, 0 stale citations. `make decisions-check-test`: 23 + 6 tests OK.
- `godot/devtools/arena/tests/rules_evidence.gd` (xvfb, software GL): Y on A211.2 (not_built) and A211.10 (differs) wrote nothing; X on A211.10, Y on A211.14, A211.13, A211.6 and X on A211.6 wrote the file and printed `RULE_CHECK <rule> <mark>`. `check.py --register <copy> owner-marks docs/evidence/rule-cards/rule_checks.json` set A211.13 and A211.14 to `{"type": "owner", "ref": "", "note": "live 2026-12-06 55f0335a"}`, listed A211.6 and A211.10 as not holding, and left the real register untouched.
- Probe in the still: after one spit at the dummy 14 m away, `spit_gap_m` reads 13.1 m (approximate; the dummy is closer than 18 m, so it does not test the limit).
- Stills (JPG, read and checked: rule id, text, look_for, state and probe are all on screen): `docs/evidence/rule-cards/a211_14_live_probe.jpg`, `a211_10_differs.jpg`, `a211_02_not_built.jpg`. The first still showed long lines running off the screen, so the panel now wraps at 115 characters, and a card with no arena stage no longer shows the last card's scene header.

## Still unverified
- The sprint key in the arena and the A211.13 probe against a real run of all three gaits (only walk and the formula-free per-gait reading are in code; not exercised here).
- The 18 m limit itself (A211.14): the still has one lob at 13 m only.
- The `island` cards (A211.6, A211.11) open only with `-- --fast` on the real island; not launched.
