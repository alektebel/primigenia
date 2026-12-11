# pointer-1 result (branch combat/pointer-1, from sim/first-loop-5 f185d75f)

## What changed
- `combat.c/.h`: `CpCombatCreature` gains `pt_on`, `pt_lvl`, `pt_mlvl` (hashed only while `pt_on`). New `pt_move()` (free movement, hooked in `plan()` CB_V_MOVE when `pt_on`), `cp_combat_escape_speed`, `cp_combat_chase_speed`, `cp_combat_heavy_dmg_k`, `cp_combat_heavy_recovery`; `walk_speed` split into `base_speed` (+ slow); `move_damage`, `fo_recovery`, `begin_move`, `cp_combat_order`, `cancel_move`, `finish_move` carry the heavy level. Constants `CB_PT_REACH_M 2.5`, `CB_PT_ESCAPE_K 1.1`, `CB_PT_HEAVY_MAX 6` (starting values, tests/test_pointer.c).
- `world.h`: `CP_STAGE_VERSION 9`, snapshot 25; `CpStageSetup.pointer`; `CpStagePointer pt` in the world; verb `CP_STAGE_DASH` 25; `CP_STAGE_ERR_DASH_RESERVED` -30; events `CP_STAGE_EV_OPENED` 42, `CP_STAGE_EV_GAVE_UP` 43.
- `stage_world.c`: `pointer_order`, `order_apply` (verb 25 rejected), `fight()` (kept target, 8-tick auto-bite, heavy level), `start()` (sets `pt_on`), `finish_by` (clears `pt`), hash, layout fingerprint. `stage_fight.c`: `cp_stage_pointer_hash`.
- Bridge `cpore_world.cpp`: setup key `pointer` (read and written); per-fighter keys `charges`, `refill`, `invulnerable`, `open_ticks`, `repeat`, `kept_target`, `bite_cd`, `heavy`, `pointer`. `stage_setup.gd` untouched (pointer is not turned on in the game).

## Frozen names (T2-T6)
Setup: `pointer`. Input encoding for ATTACK with move BITE under pointer: `dir` bits 0..2 = heavy level 0..6, bit 3 (8) = repeat flag. `CpStagePointer`: `repeat, target, bite_cd, heavy, moving, dash_charges, dash_refill, dash_invuln, dash_state, chase_t[32], giveup_t[32], open_t[32], repo_t[32], wedge[32]` (per-foe arrays indexed by wild id, not fight slot), `friend_rest[CP_PACK_MAX]`. Reserved (zero): everything except repeat/target/bite_cd/heavy/moving. `CP_PT_BITE_TICKS 8`.

## Differs from the brief
- Events 40/41 are already CR-1's FOE_JOINED/FOE_LEFT: reserved 42 and 43 instead. STATUS "next free event 40" is stale; next free is 44.
- Heavy: level 0 = plain; damage x(6+L)/6, recovery 3+(L+1)/3 ticks.
- Non-repeat bite orders under pointer are spent after the bite starts; non-bite attacks keep the old persisting order.
- "No slow" is implemented as ignoring `slow_t` for the player's pointer move; stun and fear still apply.
- Outside reach the escape speed is free of stamina.

## Measured answers
1. Wild fighters do not run in at sprint: `ctx_on` is 0 for them, so they chase at their run gait (prof.speed). Garfio 5.82 m/s, Espinodo 5.82, raider scout 4.87, raider 5.82, raider guard 6.88; player run 5.82, sprint 8.72. 1.1 x chase is at most 7.57, so the floor (sprint 8.72) always wins today; the gap grew 7.5-8 m -> 16.7-27 m in 5 s.
2. No input-log version gate needed: log entries carry the whole input and `dir` bits 3..6 are read only when `setup.pointer` is on; `CP_STAGE_VERSION` 9 already refuses old snapshots.
3. The setup struct is in the snapshot (raw POD copy); the new field is in the layout fingerprint.

## Counts
- `make -k test`: exit 2, only known `tests/test_routes.c:79`. test_pointer all passed; pack, multifight, faceoff (223595 checks), nest, song, replay goldens, combat goldens unchanged (no golden regenerated; pins moved 24->25 in test_nest/test_song/test_pack).
- godot-test 4313/0 (pin 8->9); godot-devtools-test 4339/0; godot-play-test 251/0; godot-first-quest-e2e 27/0.
- Six routes: 69+66+70+66+70+69 = 410 checks, 3 failures (same pacing failures), 0 deaths, evolve ticks and hashes identical to the first-loop-5 result.
- eval_gate --quick: GATE PASS, 442 cases, baseline-f05a9d86 (nothing accepted). decisions check OK 229/790/0 stale.
- Scenarios: ten creature scenarios re-saved with regen_scenario.gd; after_first_loop re-saved by the e2e.

## Unverified
- No real-GPU run; pointer mode never exercised from GDScript (T3). godot-actions-test and the soak not run.
- The 8-tick auto-bite had 2 of 11 gaps longer than 8 (stagger from foe hits) in the test.
- Hit stagger on the pointer player is untouched; only the slow status is bypassed.
