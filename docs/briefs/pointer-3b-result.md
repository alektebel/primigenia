# pointer-3b result (branch game/pointer-3, merged combat/pointer-2 634b4138; tracker PF-1, decision A232)

GDScript only; the extension was rebuilt after the merge (`make godot`). Pointer mode is still off unless `-- --pointer` or `-- --arena=pointer[:N]`.

## Done
1. Merged `combat/pointer-2` into this branch (local merge, no conflicts). Suites below.
2. Dash from the game: pips read the real `charges` / `refill` (the forced-charges `override` is gone from `pointer_fx.gd` and from `pointer_arena_run.gd`); the lunge now plays on the rising edge of the bridge's `dashing` (`stage_ui._on_social`, level from the order); a streak (`pointer_fx.gd _ribbon`: camera-facing ribbon from the first `dash_from` to the latest `dash_to`, fades ease-out in 0.25 s after the dash).
3. Refusals quiet: `stage_ui.dash_refusal(reason, tick)` hides `dash_reserved`, and `on_cooldown` / `staggered` / `busy` within 2 ticks of a dash order; the pips shake instead (0.15 s, damped, ease-out). Tested against the real core: a third dash gives one refusal and no "Blocked" toast.
4. Heavy bite hold: NOT possible in GDScript, left as is (see below).
5. Click picking: pointer mode uses only the ray pick against the foe's body (radius, min 0.6 m, plus `POINTER_PICK_MARGIN` = 0.2 m, a starting value); the 44 px generous screen pick is gone from the pointer path. A ground point 1 m beside a foe picks nothing and is a move. `Pointer.pick_entity` got an optional `margin` (default 0: every other caller unchanged).
6. `--arena=pointer` clears `Game.pending_scenario` and always builds a fresh world; a loaded snapshot elsewhere keeps its own flag (unchanged).
7. `--arena=pointer:N`, N 1..3 (clamped): Espinodo, then a Garfio, then a second Espinodo, 3.5 m apart across the view (`ARENA_SPREAD`, starting value). Default 1.

## Item 4: what the core would need
The auto-bite is in `core/src/stage_world.c` `fight()`: `bite_order || (p->repeat && (in->verb == CONTINUE || in->verb == WAIT))` sends a bite whenever `bite_cd == 0`. The only things that suspend it are a move order (GO/HEADING/GO_NEST, which move the player) or a different verb (GUARD, DODGE, APPROACH, which change combat state). GO to the player's own spot zeroes `w->order` to CONTINUE, which bites. A bite order without the repeat bit clears `repeat` but bites at once if `bite_cd == 0`. So no neutral "hold" exists.
Smallest core change: a bit in `dir` of the bite order (e.g. bit 4 = 16, "charging"): `pointer_order` keeps `repeat/target` but sets a `p->charging` flag; `fight()` skips the auto-bite while it is set; it clears on the next bite order (the release, which carries level + repeat) or a flee. GDScript would send `dir = 8|16` on press of the kept target and the normal `8|level` on release. Snapshot: `charging` can live in a reserved CpStagePointer field, no version change expected.

## Tests and counts
- `pointer_fight_test.gd`: 62 checks (was 37), 0 failures. New: right tap moves the player 5 m (level 0) and drops `charges` to 1; `dashing` with `dash_from/to` along the dash; second dash empties; third dash refused with one refusal and no toast; pips refill (`refill` <= 16, back to 2); a level 6 dash through the foe hurts it once (18 damage); heavy hold sends nothing before release, one bite at release (level 6 + repeat); 1 m beside a foe picks nothing, inside body+margin picks it; `--arena=pointer:1/2/3` foe lists and cap.
- godot-test 4375/0 (4313 + 62); godot-devtools-test 4339/0; godot-play-test 251/0; godot-first-quest-e2e 27/0 (replay identical); `make -k test`: exit 2, only `tests/test_routes.c:79`, 98178 checks 0 failed in the rest.
- Scripted software-GL arena run (`game/tests/pointer_arena_run.gd`, about 4.5 min wall, 1280x720): 0 script errors, exit 0, dash seen (charges 2 -> 1), three dash taps leave 0 charges, foe 100 -> 0 HP (outcome 1) from clicks and a heavy charge. Mid-run the sim is frame-bound, so wall time is long; ticks are the same.

## Evidence (`docs/evidence/fight/pointer/`)
`4-mid-dash-streak-pips.jpg` (stage paused on the first `dashing` tick: streak, one pip empty), `2-dash-line-and-pips.jpg` (real charges, two full pips, replaces the forced one). Others unchanged.

## Unverified
- Feel on a real GPU and mouse: pick margin (0.2 m), streak look and length, shake size, lunge timing against the 2-3 tick dash.
- Pip position (it floats above the head; at the low chase camera it reads high).
- `--arena=pointer:2/3` was tested at setup level (foe lists), not played; foe spacing 3.5 m is a starting value and whether the second foe joins the fight as a roster foe is the core's recruit rule (aggressive foes close by), not checked in play.
- The defeat still was not retaken (this run won the fight); the previous one stands.
- Refusal toast check runs through `dash_refusal` against the real core's route events; `_on_social`'s toast branch itself was not run in a scene.

## Launch lines (from the repo root)
- `godot --path godot -- --arena=pointer:3`  (starter against Espinodo, Garfio, Espinodo; `:1` or no number: one Espinodo)
- `godot --path godot -- --pointer`  (the normal game with pointer mode)
