# pointer-2 result (branch combat/pointer-2, from combat/pointer-1 d4b84a4c)

## Functions changed
- `combat.c/.h`: new `cp_combat_pt_dash`, `cp_combat_pt_dash_stop`, `cp_combat_pt_dashing`, `cp_combat_pt_invuln`, `cp_combat_dash_len/_damage/_ticks`, static `dash_pass` (called in `cp_combat_step` before `separate`); `separate()` skips pairs with a dashing body; `resolve_hits()` zeroes a hit on an unhittable dasher before the counter rules (after the variance draw, attacker still marks the hit spent and recovers).
- `stage_world.c`: new `dash_order` (verb 25), `order_apply`, `start()` (charges = 2), `fight()` (refill clock, `dash_tick`, mirror of `dash_state`/`dash_invuln`, terrain put-back bisects the dash path and ends it), `parse_text` ("dash hx hz [level]"), error string.
- `world.h`: constants `CP_PT_DASH_CHARGES 2`, `CP_PT_DASH_REFILL 16`. No struct, snapshot (25) or stage version (9) change.
- Bridge `cpore_world.cpp`: see keys below. `tests/test_pointer.c`: old verb-25 test rewritten (dash is now accepted), 8 new dash tests.

## Verb 25 encoding (as the brief, nothing differs)
`verb=CP_STAGE_DASH(25)`, `hx`,`hz` = world heading exactly as CP_STAGE_HEADING (int16, not both 0), `dir` = level 0..6 (outside it: -1, no state change). Instant like LOCK: never replaces `w.order` or the kept target. Text: `dash hx hz [level]`.
Errors: `CP_STAGE_ERR_DASH_RESERVED` (-30, name kept, message now "the dash needs pointer mode and a running fight") = pointer off or no fight; `CP_STAGE_ERR_ON_COOLDOWN` = no charge; `CP_STAGE_ERR_STAGGERED` = stunned or staggered; `CP_STAGE_ERR_BUSY` = already dashing or own bite in wind-up/active.

## State mapping (reserved fields, no new ones)
`dash_charges` (2 at fight start, 0 outside a fight), `dash_refill` (16 from the first spent charge, ticks to next), `dash_invuln` (2 at the order, 1, 0), `dash_state` = 1 for every tick that moved the player along the dash including its last tick, 0 otherwise. The dash itself lives in the combat creature: move NONE, phase ACTIVE, ptick/plen, `pt_mlvl` = level, `dash_x/dash_y` = unit direction, `hit_mask` = per-dash hit mask.
Numbers (starting values, from the lab, tests/test_pointer.c): len 5 + 0.5*level m; 2 ticks below level 3, 3 from level 3; damage 12 + level; invuln first 2 ticks; refill 16 ticks.
Heavy flag for T4: a dash hit is a `CB_EV_HIT` (and stage `CP_STAGE_EV_HIT`) from the player with `move == -1` (CB_MOVE_NONE), value = damage. Direct damage (no variance, no counter rules, mineral applies); no stagger or open effect yet.
A dash during a bite's RECOVERY cancels it (verb spent); in wind-up/active it is refused (BUSY) (starting value).

## Bridge keys (per fighter; zero on every other fighter / pointer off)
`charges`, `refill`, `invulnerable` (real now), new: `dashing` (bool, as dash_state), `dash_dir_x/_z`, `dash_from_x/_z`, `dash_to_x/_z` (world metres of the last tick's path; from = to - dir * metres moved, derived from `player.speed`, so a cut-short tick is drawn at its real length). CHANGED: `heavy` is now the bite level only while `move == BITE` (pt_mlvl carries the dash level during a dash).

## Counts
- `make -k test`: exit 2, only the known `tests/test_routes.c:79`; test_pointer all passed (new dash tests included); all other suites passed.
- godot-test 4313/0; godot-devtools-test 4339/0; godot-play-test 251/0; godot-first-quest-e2e 27/0 (replay same hash).
- Six first-loop routes: 69+66+70+66+70+69 = 410 checks, 3 failures (same pacing failures), 12/12 deaths=0 lines.
- eval_gate --quick: GATE PASS (442 cases, baseline-f05a9d86, nothing accepted). decisions check OK 229/790/0 stale.
- A first `make godot-test` run segfaulted inside the headless `--import` step (Godot, not our code); rerun passed.

## Unverified
- No GDScript/bridge caller exercised the new keys (T3); the bridge was compiled and loaded by the Godot suites only.
- The terrain stop was tested on a synthetic FIELD island (land/sea step), not the real island; companions (pack) never tested as dash targets/bodies; water-medium fighters ignored.
- The bite-invulnerability test places the foe's bite in its active tick by hand (a walking foe cannot keep the player in reach for 3 dash ticks).
- No real-GPU run; godot-actions-test and the soak not run.
