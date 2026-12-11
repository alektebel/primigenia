# pointer-3 result (branch game/pointer-3, from combat/pointer-1 d4b84a4c)

GDScript only. Pointer mode is off unless `-- --pointer` or `-- --arena=pointer`; with it off every branch below is today's code.

## Where the input branches (map)
- `island.gd` `_unhandled_input` -> `_on_button` / `_on_motion`: the whole mouse. New first lines of `_on_button`: when `stage_ui.pf.enabled`, left press on a foe and right press in a fight are taken by `pointer_fight.gd` (return); everything else falls to the old code. Old code: left = `gesture` (click at release -> `_click` -> `_click_ground`; hold >= 0.15 s -> follow via `_follow_clock` in `_process`), right/middle = `_orbit_btn` bits -> `chase.orbit`, middle click = `lock_next` / recentre, right click = `cancel_verb`.
- `island.gd` `_click_ground`: three branches: verb armed (pick_for_verb + `lock_target`), no verb (`Pointer.pick_entity` -> `Game.creature_clicked` -> `stage_ui._on_clicked`: select / card / eat), ground (nest, reed, then `set_destination` / `follow_to`). Only change: in pointer mode inside a fight the ground click no longer clears the selection.
- `stage_ui.gd`: verb-first branch = `arm_verb` / `_engage` / `lock_target` / `_pending_attack` / `_pursuit` in `provide()`; selection = `_on_clicked` / `select_id` / `_fight_selection`; fight start auto-selects the attacker. New: `pf` + `_setup_pointer`, `pointer_pick_foe`, `is_foe`, `pointer_orders` (queue, one order per tick, popped in `provide()` before `_oneshot`), `kept_target`; `_refuse` and the route-event toast stay quiet for a refused dash; outcome 2 shows the defeat line with `show_moment`.
- `provide()` -> `player_input.sample()`: keys/GO/WAIT unchanged; a ground click is `VERB_GO` in a fight as outside it (the C core of pointer-1 does the free movement).
- Camera: `chase_camera.gd` untouched; middle drag already orbited (in a locked view it moves `lock_off` / `view_yaw`, not `yaw`).

## What was added
- `game/player/pointer_fight.gd` (pure input logic: hold levels, LOCK + ATTACK `dir = 8 | level`, DASH `verb 25, hx, hz, dir = level`), `game/island/pointer_fx.gd` (target ring, charge ring, dash pips, dash line), `actions/action_layer.gd` `lunge()` / `lunge_scale()` (existing strike clip + stretch, ease-out 0.3 s), `Game.pointer_mode/pointer_arena`, `main.gd` flags, `StageSetup.apply_pointer`, string `pointer_defeat` (en/es).
- Hold table: tap < 0.15 s = level 0; level 1 at 0.15 s, +1 every 0.09 s, level 6 at 0.6 s. Dash line length 5 m (level 0) to 8 m (level 6): pointer-2 starting values.
- Interpolation: already covered. `stage_world.gd sample()` Hermite falls back to a straight chord when a tick moves > 2.5 m (`JUMP`), it never snaps; tested at 2.5 and 2.67 m per tick. The camera cut threshold is 25 m. Nothing added.
- Kept target ring reads `fighters[0].kept_target` (locked foe as fallback).

## Launch lines for the owner (from `godot/`)
- `godot --path godot -- --pointer` : the normal game with pointer mode on (menu, new game).
- `godot --path godot -- --arena=pointer` : straight into the greybox valley with the starter and one Espinodo 14 m away, no menu. Note: "flat ground" is the flattest dry spot within 14 m of the nest on the greybox island, not a flat plane; the arena runs the real island, not `devtools/arena`.
- Mouse: left on a foe = lock + repeating bite (hold up to 0.6 s = heavy); left on ground = move (hold = follow); right = dash toward the cursor (hold = charge); middle drag = camera; keys unchanged.

## Tests and counts
- New `game/tests/pointer_fight_test.gd` in `run_m0_tests`: 37 checks (the file alone under `only=pointer_fight`), 0 failures.
- Scripted run `game/tests/pointer_arena_run.gd` (software GL, 1280x720): no script error; foe HP 100 -> 26.1 (previous run 27.1) from the repeating bite; 6 pointer orders sent; verb 25 refused quietly by the core.
- godot-test 4350/0 (4313 + 37 new), godot-devtools-test 4339/0, godot-play-test 251/0, godot-first-quest-e2e 27/0 (both runs, replay identical).

## Unverified
- Feel on a real GPU and mouse (hold timing, foe pick radius: the screen pick is the 44 px generous pick of `pick_for_verb`, a ground click within that of a foe attacks it).
- Dash pips and the dash itself: the core of this branch keeps `charges`/`refill` at 0 and rejects verb 25 (`dash_reserved`) until pointer-2 lands; the pips were forced to 2 charges in the still `2-dash-line-and-pips.jpg`. Pip fill and `refill` timing (16 ticks) are untested against the real T2 numbers. Field names follow pointer-2's brief (`charges`, `refill`); `dashing` and start/end points are not used.
- A loaded save or scenario keeps the snapshot's own pointer flag: `--pointer` only sets it for a new game.
- Heavy bite while the core auto-bites: the bite hold is not suspended in C during the charge.
- A fight started by a click took many wall seconds under software GL (sim is frame-bound there), the run is long but ticks are the same.

## In the core
Nothing blocked the work. Observed: a refused verb 25 arrives as a `route_events` "blocked" toast (`dash_reserved ...`), which the UI now filters; pointer-2's refusal text must start with "dash" or arrive within 2 ticks of a dash to stay quiet.
