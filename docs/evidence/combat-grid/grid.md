# Combat grid (CR-0)

Made by `make combat-grid` (tools/combatgrid/grid.py, apps/fight_matrix.c `--grid-column`). 25 attacks x 38 creatures = **950 cells**, 2 bots (decent, skilled) x 20 seeds, 39000 fights in 33 s on 14 parallel jobs. Numbers: `grid.json`; picture: `grid.jpg`.

## Summary

- **Real cells: 104** (a built attack against a species that exists in C). **Stand-in cells: 846** (96 a planned attack on today's move against a real species, 390 a real attack against a planned creature, 360 both planned). Stand-ins carry `si_` in the id and are hatched in the image; they switch to the real thing when the brief that builds it merges (one row in `data/combat-grid/`).
- **Contradictions with the weakness table: 96** (16 on real cells): a weak cell not at least 1.4x faster than neutral, a resist or immune cell faster than neutral, an immune cell that lands its status.
- **Unmodelled: 158** (27 on real cells): the table gives a modifier (weak, very weak, resist, immune) and the sim's multiplier is within 20 % of 1.0. Today's C has no damage-type rows (CR-4 adds them), so these are expected; the count is the size of CR-4's job, and CR-4's acceptance is zero flags on the built rows.
- **Dead cells** (no contact in 20 s): 0 (0 real). **One-hit cells** (median kill under 3 s): 0 (0 real). Cells with no kill at all: 469 (a control move such as the roar is not meant to kill).
- Team setups (the 300 pairwise teams of plan 5.3) need several foes in one fight: CR-1. Not in this grid.

## How to read a cell

- `dmg_mult`: damage per landed hit over the same attack's per-hit damage against the neutral reference (a plain Garfio). 1.0 is neutral.
- `rate_ratio`: hp lost per second of contact over the reference's; `ttk_rel` is its inverse. `ttk_col_rel`: the time to kill over the median of the column's neutral cells (those the table gives no modifier): the heat map's colour, below 1 is faster.
- `ttk_kill_s`: the median kill time of the runs that won; `ttk_est_s`: the foe's hp over the hp it lost per second (defined when nobody won).
- Flags use `dmg_mult`: a weak (x1.5) or very weak (x2) cell flags below x1.4; a resist or immune cell flags above x1.10; an immune cell flags when it lands a status.

## Play any cell

In the fight arena's matrix mode: `godot --path godot -- --arena=grid:ATTACK:CREATURE` opens that cell (Tab and Shift+Tab walk the grid in order, F jumps to the next flagged cell, G switches between the matrix, the gallery and the grid). N writes a note with the cell id. Example: `godot --path godot -- --arena=grid:bite:rondo`.

## Flagged real cells (38)

| cell | flags | detail | open it |
|---|---|---|---|
| gc_bite__espinodo | unmodelled | table: R physical (x0.5); the sim gives x0.95: no type row in C yet | `godot --path godot -- --arena=grid:bite:espinodo` |
| gc_bite__babosa | contradiction, unmodelled | table: R physical (x0.5); the sim gives x1.10, faster than neutral; table: R physical (x0.5); the sim gives x1.10: no type row in C yet | `godot --path godot -- --arena=grid:bite:babosa` |
| gc_bite__brujula | unmodelled | table: R physical (x0.5); the sim gives x0.94: no type row in C yet | `godot --path godot -- --arena=grid:bite:brujula` |
| gc_claw_swipe__espinodo | unmodelled | table: R physical (x0.5); the sim gives x1.01: no type row in C yet | `godot --path godot -- --arena=grid:claw_swipe:espinodo` |
| gc_claw_swipe__babosa | unmodelled | table: R physical (x0.5); the sim gives x0.99: no type row in C yet | `godot --path godot -- --arena=grid:claw_swipe:babosa` |
| gc_claw_swipe__brujula | unmodelled | table: R physical (x0.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:claw_swipe:brujula` |
| gc_peck__zanco | no_hits | in contact, but not one hit landed | `godot --path godot -- --arena=grid:peck:zanco` |
| gc_peck__garfio | no_hits | in contact, but not one hit landed | `godot --path godot -- --arena=grid:peck:garfio` |
| gc_peck__babosa | contradiction | table: R physical (x0.5); the sim gives x1.34, faster than neutral | `godot --path godot -- --arena=grid:peck:babosa` |
| gc_peck__brujula | contradiction | table: R physical (x0.5); the sim gives x1.42, faster than neutral | `godot --path godot -- --arena=grid:peck:brujula` |
| gc_peck__corona | contradiction | table: W pierce (x1.5); the sim gives x1.33 | `godot --path godot -- --arena=grid:peck:corona` |
| gc_pounce__espinodo | unmodelled | table: R physical (x0.5); the sim gives x0.92: no type row in C yet | `godot --path godot -- --arena=grid:pounce:espinodo` |
| gc_pounce__babosa | unmodelled | table: R physical (x0.5); the sim gives x1.09: no type row in C yet | `godot --path godot -- --arena=grid:pounce:babosa` |
| gc_pounce__brujula | no_hits | in contact, but not one hit landed | `godot --path godot -- --arena=grid:pounce:brujula` |
| gc_charge__espinodo | unmodelled | table: R physical (x0.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:charge:espinodo` |
| gc_charge__babosa | contradiction, unmodelled | table: R physical (x0.5); the sim gives x1.17, faster than neutral; table: R physical (x0.5); the sim gives x1.17: no type row in C yet | `godot --path godot -- --arena=grid:charge:babosa` |
| gc_charge__brujula | no_hits | in contact, but not one hit landed | `godot --path godot -- --arena=grid:charge:brujula` |
| gc_tail_strike__espinodo | unmodelled | table: R physical (x0.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:tail_strike:espinodo` |
| gc_tail_strike__babosa | unmodelled | table: R physical (x0.5); the sim gives x0.90: no type row in C yet | `godot --path godot -- --arena=grid:tail_strike:babosa` |
| gc_tail_strike__brujula | unmodelled | table: R physical (x0.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:tail_strike:brujula` |
| gc_stomp__espinodo | unmodelled | table: R physical (x0.5); the sim gives x1.02: no type row in C yet | `godot --path godot -- --arena=grid:stomp:espinodo` |
| gc_stomp__babosa | unmodelled | table: R physical (x0.5); the sim gives x1.02: no type row in C yet | `godot --path godot -- --arena=grid:stomp:babosa` |
| gc_stomp__brujula | unmodelled | table: R physical (x0.5); the sim gives x0.99: no type row in C yet | `godot --path godot -- --arena=grid:stomp:brujula` |
| gc_spit_jet__rondo | contradiction | table: R acid (x0.5); the sim gives x1.21, faster than neutral | `godot --path godot -- --arena=grid:spit_jet:rondo` |
| gc_spit_jet__espinodo | contradiction, unmodelled | table: W acid (x1.5); the sim gives x1.00; table: W acid (x1.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:spit_jet:espinodo` |
| gc_spit_jet__brujula | contradiction, unmodelled | table: W acid (x1.5); the sim gives x0.99; table: W acid (x1.5); the sim gives x0.99: no type row in C yet | `godot --path godot -- --arena=grid:spit_jet:brujula` |
| gc_spit_glob__rondo | unmodelled | table: R acid (x0.5); the sim gives x1.01: no type row in C yet | `godot --path godot -- --arena=grid:spit_glob:rondo` |
| gc_spit_glob__espinodo | contradiction, unmodelled | table: W acid (x1.5); the sim gives x0.84; table: W acid (x1.5); the sim gives x0.84: no type row in C yet | `godot --path godot -- --arena=grid:spit_glob:espinodo` |
| gc_spit_glob__brujula | contradiction, unmodelled | table: W acid (x1.5); the sim gives x0.86; table: W acid (x1.5); the sim gives x0.86: no type row in C yet | `godot --path godot -- --arena=grid:spit_glob:brujula` |
| gc_quill_volley__espinodo | unmodelled | table: R physical (x0.5); the sim gives x0.99: no type row in C yet | `godot --path godot -- --arena=grid:quill_volley:espinodo` |
| gc_quill_volley__babosa | contradiction, unmodelled | table: R physical (x0.5); the sim gives x1.18, faster than neutral; table: R physical (x0.5); the sim gives x1.18: no type row in C yet | `godot --path godot -- --arena=grid:quill_volley:babosa` |
| gc_quill_volley__brujula | unmodelled | table: R physical (x0.5); the sim gives x1.00: no type row in C yet | `godot --path godot -- --arena=grid:quill_volley:brujula` |
| gc_quill_volley__corona | contradiction, unmodelled | table: W pierce (x1.5); the sim gives x1.16; table: W pierce (x1.5); the sim gives x1.16: no type row in C yet | `godot --path godot -- --arena=grid:quill_volley:corona` |
| gc_spine_volley__espinodo | unmodelled | table: R physical (x0.5); the sim gives x0.97: no type row in C yet | `godot --path godot -- --arena=grid:spine_volley:espinodo` |
| gc_spine_volley__babosa | contradiction | table: R physical (x0.5); the sim gives x1.44, faster than neutral | `godot --path godot -- --arena=grid:spine_volley:babosa` |
| gc_spine_volley__brujula | contradiction, unmodelled | table: R physical (x0.5); the sim gives x1.17, faster than neutral; table: R physical (x0.5); the sim gives x1.17: no type row in C yet | `godot --path godot -- --arena=grid:spine_volley:brujula` |
| gc_spine_volley__corona | contradiction | table: W pierce (x1.5); the sim gives x1.37 | `godot --path godot -- --arena=grid:spine_volley:corona` |
| gc_flame__babosa | contradiction | table: W fire (x1.5); the sim gives x0.56 | `godot --path godot -- --arena=grid:flame:babosa` |

## Flagged stand-in cells (175)

All of them are in `grid.json` (`flags`, `flag_detail`). Per creature:

| creature | contradictions | dead | one-hit |
|---|---|---|---|
| Rondo | 2 | 0 | 0 |
| Zanco | 0 | 0 | 0 |
| Espinodo, raiders | 3 | 0 | 0 |
| Garfio | 0 | 0 | 0 |
| Acechalunas | 0 | 0 | 0 |
| Babosa | 8 | 0 | 0 |
| Brujula | 5 | 0 | 0 |
| Corona | 6 | 0 | 0 |
| Ojal, swarm (stand-in) | 3 | 0 | 0 |
| Merodeador (stand-in) | 0 | 0 | 0 |
| Cazanoche (stand-in) | 0 | 0 | 0 |
| Cegacima (stand-in) | 0 | 0 | 0 |
| Sombra de la Marea (stand-in) | 2 | 0 | 0 |
| El Resoplido (stand-in) | 0 | 0 | 0 |
| Sosa (stand-in) | 0 | 0 | 0 |
| Alula (ally) (stand-in) | 9 | 0 | 0 |
| Alariz (ally) (stand-in) | 9 | 0 | 0 |
| Vinagron (stand-in) | 5 | 0 | 0 |
| Hondero (stand-in) | 0 | 0 | 0 |
| Aguijon (stand-in) | 0 | 0 | 0 |
| Arponera (stand-in) | 0 | 0 | 0 |
| Tejedora (stand-in) | 2 | 0 | 0 |
| Aceitera (stand-in) | 4 | 0 | 0 |
| Tizon (stand-in) | 4 | 0 | 0 |
| Cierzo (stand-in) | 3 | 0 | 0 |
| Trampero (stand-in) | 0 | 0 | 0 |
| Odrero (stand-in) | 5 | 0 | 0 |
| Saltarroca (stand-in) | 0 | 0 | 0 |
| Lanudo (stand-in) | 3 | 0 | 0 |
| Atalaya (stand-in) | 1 | 0 | 0 |
| Tragarenas (stand-in) | 0 | 0 | 0 |
| Globo (stand-in) | 7 | 0 | 0 |
| Coloso (pass) (stand-in) | 0 | 0 | 0 |
| Hondero Mayor (stand-in) | 2 | 0 | 0 |
| Cierzo Blanco (stand-in) | 3 | 0 | 0 |
| Cegacima Madre (stand-in) | 4 | 0 | 0 |
| Tizon Viejo (stand-in) | 4 | 0 | 0 |
| Gran Sombra (stand-in) | 2 | 0 | 0 |
