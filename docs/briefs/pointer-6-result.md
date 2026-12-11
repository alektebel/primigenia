# pointer-6 result (branch combat/pointer-6, from combat/pointer-4 6aa549b0)

Only under `setup.pointer`; pointer off is bit-identical (every suite and golden unchanged). No struct, snapshot (25) or stage version (9) change: `friend_rest` is used as the reserved field, with bit meanings (comment in world.h).

## Functions changed (core/src/stage_world.c)
- New: `pt_friend_slot`, `pt_foe_gap`, `pt_friend_hidden`, `pt_tie`, `friend_pick_pt`, `pt_friend_act`, `pt_friends_post`.
- Changed: `friend_pick` (pointer: `friend_pick_pt`), `pack_foe` and `foe_pick` (skip a hidden resting friend; return `pt_tie`), the companion loop in `fight()` (pointer: `pt_friend_act` every tick instead of the bot), `fight()` (friend pre-step move/phase, `pt_friends_post` after `pt_post`, the permanent 30 % leave only with pointer off), `pack_join` and `pack_leave` (clear `friend_rest[k]`).
- `friend_rest[k]`: bit 24 `CP_PT_FRIEND_REST`, bits 0..15 ticks rested, bits 16..23 ticks to the next bite.
- world.h constants (starting values, tests/test_pointer.c): `CP_PT_FRIEND_BITE_TICKS 9`, `BACK_OFF .25`, `RETURN .5`, `HEAL 1.5` per tick, `CALM_R 6`, `COMMIT_M 0.62` (overridable by -D), `CP_PT_TIE_REACH 2.5`.

## Rules as built
1. Kept target (`pt.target`, the lock = combat 1) while alive: every fighting friend goes for it. Else each friend takes the nearest foe not already taken by another friend (taken costs 100 m), keeps its foe unless another is 3 m better.
2. Tie up: a foe that would go for the player goes for the nearest non-resting friend that is ordered onto it and within 2.5 m (surface), unless the foe is the kept target. The stored pick (25 % hysteresis) is not changed.
3. Friend brain (no bot, every tick): bite when its 9-tick clock is out and the target is within 0.62 m surface gap; between bites hold if in reach, else approach. Its run gait is the sprint gait already (pack_join). The bite's own cycle (wind-up 5, active 1, recovery 3, plus 1-2 ticks to turn) is about 10-11 ticks, so the 9-tick clock rarely binds.
4. Rest: under 25 % of max hp the friend stays in the combat world but flees the nearest foe while one is within 6 m; no foe is ordered onto it while it is more than 6 m from every foe; it heals 1.5 hp per tick while none is within 6 m; at 50 % it fights again. It is not in `left_mask`.
5. A friend that dies stays dead (existing). Losing all friends does not end the fight.

## Bridge keys (per fighter, in `fighters`; false / -1 with pointer off)
`resting` (bool, the friend's rest flag), `friend_target` (world id of the foe it is ordered onto; -1 for any non-friend, a resting friend, or pointer off).

## Item 7 table (scripted player: kept target + auto-bite; "dashes" also dashes level 0 sideways when a foe's wedge wind-up begins and a charge is left; real 100 hp player, Garfio friends (101 hp), real join delay, 20 seeds each; seconds = fight length)
Trio = scout, raider, guard. Raid = two scouts and a raider (my reading of the first-loop raid party; not the real route).

| scenario | friends | win | s (wins) | player died (mean s) | friend damage share | friends dead |
|---|---|---|---|---|---|---|
| trio, dashes | 0 | 45 % | 11.2 | 11 of 20 (8.3 s) | 0 | 0 |
| trio, dashes | 1 | 85 % | 8.0 | 3 (5.8 s) | 26 % | 0 |
| trio, dashes | 2 | 95 % | 6.5 | 1 (7.0 s) | 44 % | 4 |
| raid, dashes | 0 | 70 % | 9.9 | 6 (7.1 s) | 0 | 0 |
| raid, dashes | 1 | 95 % | 7.3 | 1 (10.6 s) | 31 % | 1 |
| raid, dashes | 2 | 100 % | 6.6 | 0 | 48 % | 0 |
| trio, no dash | 0 | 20 % | 3.5 | 16 (4.4 s) | 0 | 0 |
| trio, no dash | 1 | 60 % | 5.0 | 8 (5.0 s) | 10 % | 1 |
| trio, no dash | 2 | 85 % | 5.2 | 3 (4.8 s) | 28 % | 0 |
| raid, no dash | 0 | 35 % | 4.5 | 13 (3.9 s) | 0 | 0 |
| raid, no dash | 1 | 60 % | 4.9 | 8 (3.7 s) | 9 % | 0 |
| raid, no dash | 2 | 80 % | 4.7 | 4 (3.6 s) | 24 % | 0 |

The pointer-4 number reproduced: a 100 hp player that only bites dies to the trio in about 4.4 s (3.9 s vs the raid), 16 of 20 times. Two friends take that to 85 % wins and 3 deaths; with dashes 95 % and 1 death. The 1 + 2 vs trio share is 44 % with dashes (inside 30-50) and 28 % without (just under; no tuning done beyond the one round). Friends arrive 2.0-4.4 s into the fight, which is why the no-dash share is low.

## Tests (tests/test_pointer.c: friends_follow, friends_spread, friends_rest, friends_off, friends_replay, friends_table)
- Follow: 2 friends vs 3 foes, 8 seeds: 14, 15, 13, 11, 16, 13, 14, 14 hits on the clicked foe in 10 s (every seed >= 10). Switch (LOCK): both friends ordered onto the new foe after 0 ticks, first friend hit on it 17 ticks later (limit 20). Note: with a first commit gap of 1.0 m the mean was 9.9 and one seed 3; the commit gap 0.62 fixed it (swept 0.1-3.0, in world.h).
- Spread, no kept target (5 seeds): two friends on two different foes 500 of 500 ticks; a foe a friend is on within 2.5 m goes for it 84 % of 925 friend-ticks.
- Rest: rests below 25 %, 51 ticks far from every foe, healed 1.5 hp a tick on all 50, 0 foes ordered onto it, 0 hits on it, fights again at tick 53 with 150 of 300 hp; then bites again.
- Pointer off: `friend_rest` zero over 200 ticks with two friends fighting.
- Replay: snapshot taken while a friend rests restores and replays to the same hashes (seeds 1 and 2 reached a rest; the other four did not).
- No existing assertion changed.

## Counts
- `make -k test`: exit 2, only the known `tests/test_routes.c:79`; test_pointer, pack, multifight, faceoff (223595 checks), nest, song, goldens all passed.
- godot-test 4313/0; godot-devtools-test 4339/0; godot-play-test 251/0; godot-first-quest-e2e 27/0 (replay same hash).
- Six routes: 69+66+70+66+70+69 = 410 checks, 3 failures (seed 7 both orders, seed 42 nest_first: the same pacing failures), deaths=0 everywhere. (Seed 1 was rerun alone because the make log was truncated.)
- eval_gate --quick: ran, nothing accepted, no protected file edited; the last rows show 0 newly broken and 0 fixed in every set (the "GATE PASS" line itself was cut off by my `tail`; baseline columns equal the current ones).

## Unverified
- Never seen in the real game or from GDScript: the bridge keys are not read by any caller; no real-GPU run; godot-actions-test and the soak not run.
- The "first-loop raid" is my own party (2 scouts + raider, no nest, flat arena), not the real route; friends are Garfio, not the grazers of the first loop.
- Non-multi (single foe) fights with friends under pointer mode got the new brain and the tie rule but no dedicated test.
- A resting friend flees with FLEE (50 ticks) and may be cornered at the arena edge; not tested. Pack companions as dash/knockback bodies still untested.
- The friend brain drops the bot's defence (dodges, spits, roars): friends only bite.
