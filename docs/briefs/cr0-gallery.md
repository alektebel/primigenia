# CR-0: the attack gallery and the combat grid

Plan: `docs/plans/combat-roles.md` sections 4, 5.3 and 6 (on branch `plan/combat-roles`, merged into main by the plan merge). Pillar 2 (some creatures need a strategy), with 7 (real biology) in the weakness table. Owner decisions: A203 (cap of 4 foes with 2 wind-ups, weak x1.5, very weak x2, resist x0.5, Globo lifts) and A194 (difficulty tiers). Tracker test **AG1**: Tab through every card; each built attack shows its tell and status.

CR-0 is tools only. It adds no rule to the C core and does not touch `core/src/stage_world.c` (CR-1, multi-fighter, edits `fight()` in another worktree). Today's moves are real; everything planned is a marked STAND-IN.

## What it adds
| Piece | Where |
|---|---|
| The rows of the attack table (47 cards, 25 of them grid rows) | `data/combat-grid/attacks.json` |
| The 38 creatures of the weakness table, with their type rows, plus two helper bodies | `data/combat-grid/creatures.json` |
| One grid column per process (`--grid-column ID`) | `apps/fight_matrix.c` |
| The grid driver: columns in parallel, flags, heat map, report | `tools/combatgrid/grid.py` |
| Grid tests (data, flag rules, same bytes twice) | `tools/combatgrid/test_grid.py` (`make combat-grid-test`, part of `make test`) |
| Gallery and grid in the arena | `godot/devtools/arena/matrix_data.gd`, `arena_scene.gd`, `matrix_watch.gd` |
| Godot tests and the evidence script | `godot/devtools/arena/tests/test_gallery.gd`, `gallery_evidence.gd` |
| Evidence | `docs/evidence/combat-grid/` (`grid.jpg`, `grid.json`, `grid.md`, `gallery_sheet.jpg`, `grid_sheet.jpg`) |

## The gallery (`ag_<attack>`)
- Open it: `godot --path godot -- --arena=gallery` (or the matrix, then **G**).
- **Tab / Shift+Tab** walk the cards in the plan's table order. **V** switches run (a), the attack on a standing dummy, and run (b), against the creature the weakness table names for the attack. **W** watches (the decent bot attacks; against the dummy it presses the move), **P** plays. **Enter** the question card, **R** restarts, **N** writes a note with the card id.
- The card shows BUILT (a move row exists in C), STAND-IN (the plan says "part": the card runs today's move) or NOT BUILT (no move: the planned tell, counter, status and type are text, and only the dummy is in the scene). The spit card throws the jet, lob or glob: hold the key for the glob.
- The spine volley is gated in C by the bone-spines recipe, which the arena cannot grant; the grid grants it in its own runs.

## The grid
- **25 attacks x 38 creatures = 950 cells**: 13 built attacks (bite, claw swipe, peck, pounce, charge, tail strike, stomp, roar, spit jet, spit glob, quill volley, spine volley, flame) and 12 planned ones on today's move with the planned type; 8 real species (species 0..7) and 30 planned creatures with planned values [S]. **104 real cells, 846 stand-in cells** (`si_` in the id, hatched in the image).
- A cell: an attacker body with only that attack (plus dodge and guard) against the creature with its own card (its species AI), 2 bots (decent, skilled) x 20 seeds. It records the time to kill, the damage multiplier seen (per hit, over the same attack against a standing neutral body), win % and the statuses landed.
- Flags: **contradiction** (a weak cell not at least 1.4x faster than neutral; a resist or immune cell faster than neutral; an immune cell that lands its status), **unmodelled** (the table gives a modifier and the sim's multiplier is within 20 % of 1: C has no damage-type rows before CR-4), **dead** (no contact in 20 s), **one-hit** (median kill under 3 s), **no_hits**.
- `make combat-grid` writes `docs/evidence/combat-grid/grid.json`, `grid.jpg`, `grid.md`. `make combat-grid-test` runs three columns twice and compares the bytes (CG-2).
- Play any cell: `godot --path godot -- --arena=grid:ATTACK:CREATURE`, for example `--arena=grid:flame:babosa`. In the grid, Tab and Shift+Tab walk the cells, **F** jumps to the next flagged cell, **G** switches lists. `grid.md` lists every flagged real cell with its exact command.

## Stand-ins
A missing creature or attack runs its planned values and is marked. To replace one, edit its row in `data/combat-grid/` (a creature row points at a species row; an attack row at a move): nothing else changes. The team setups (300 pairwise teams) need several foes in one fight and wait for CR-1.

## Not done here
Multi-fighter fights, damage types and type rows in C (CR-4), statuses beyond today's, flight. The grid's contradictions and unmodelled counts are CR-4's work list; CR-4 accepts at zero flags on the built rows.
