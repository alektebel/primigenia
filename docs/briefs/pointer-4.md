# pointer-4 (T4): escape and hit weight in the C core

Pillar: core loop playable (A227). Decision **A232.2** (escaping is easy), **A231.2** (hits are felt, the fight moves; leaving a wedge opens the foe). Text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md` (T4). Tracker test: PF-2 (owner: escaping works and hits have weight in the real game).
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-4`, branch `combat/pointer-4`, cut from `combat/pointer-2` 634b4138. Read `docs/briefs/pointer-1-result.md` and `pointer-2-result.md` first: reserved fields `CpStagePointer.chase_t`, `giveup_t`, `open_t`, `repo_t`, `wedge` (32 entries each, indexed by wild id), events `CP_STAGE_EV_OPENED` 42 and `CP_STAGE_EV_GAVE_UP` 43. **No snapshot or version change**; if a field is missing, stop and report. A dash hit arrives as a player hit with `move == -1`.
Lab spec (read only): `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/core/chase.gd`, `core/impact.gd`, `data/tunables/impact.json`, `pointer.json`.

Everything below only when pointer mode is on; with it off every suite and golden stays bit-identical. All numbers are lab starting values converted to 10 Hz ticks; mark them so with the test that checks them.

## Scope, in this order (commit after each; the last two are the first to cut if time runs short)
1. **Opening.** When a foe starts a bite wind-up, record in `wedge[foe]` whether its target (the player) is inside the bite's reach and arc. If so and the bite then lands on nobody because the player left the reach/arc (by any means) or was unhittable, set `open_t[foe]` = 12 ticks, stagger that foe 5 ticks, fire event 42 (who, x, z). While `open_t` > 0 the next player hit on that foe (bite or dash) does ×2 damage, counts as heavy, and clears `open_t`. Expose `open_ticks` (already a bridge key) with real values.
2. **Heavy hits interrupt.** A player hit that is heavy (bite level ≥ 3, any dash hit, or an opening hit) on a foe in wind-up cancels the wind-up and staggers it 5 ticks. Light bites do not.
3. **Knockback on every hit** (both directions): start speed 7.2 m/s light, 15 heavy, 24 dash, along the hit direction, with the existing decay (×0.4 per tick); the `CB_KB_MAX` cap is lifted in pointer mode only. Knockback never pushes a body off walkable ground (reuse the put-back).
4. **Chase give-up.** Per foe: `chase_t` counts ticks it is in the fight, out of its own reach of the player and moving toward them, since its last landed hit; at 40 it gives up: `giveup_t` = 20 ticks during which it holds or circles at about 6 m (`CB_FO_CIRCLE_GAP`) and does not attack; event 43. Any hit it lands or takes resets `chase_t`.
5. **Soft push.** In `separate()` the player takes 0.1 of an overlap with a foe and the foe 0.9 (friends unchanged), so a ring of foes cannot pin the player.
6. **Foes move between attacks** (cut first). After a foe's attack ends it steps back or circles for 6–12 ticks (`repo_t`, drawn from the bot's random stream) before attacking again, unless the player is more than 4 m away (then it closes in).
7. **Bump stagger** (cut second): a body knocked into another staggers it 3 ticks.

## Tests (extend `tests/test_pointer.c`)
- Opening: player inside the wedge at wind-up start, walks out → open 12 ticks, event 42 once; next bite ×2 and it clears; expires untouched at 12; a player who was never inside gets none; a dash through the wedge also grants it.
- Interrupt only by heavy hits (levels 0 and 2 do not; 3, 6, dash, opening hit do).
- Knockback distances within ±10 % of 1.2 / 2.5 / 4.0 m on flat ground; not off walkable ground.
- Give-up at tick 40 exactly, 20 ticks of no attacks, event 43; reset by a hit.
- A player surrounded by six foes in a ring leaves it by walking within 3 s.
- Runner: a scripted player that fights 6 s then runs survives 15 s more against Garfio, Espinodo and a raider trio in ≥ 80 % of 20 seeds each.
- Replay and mid-fight snapshot restore give identical hashes. Pointer off: all suites unchanged.

## Suites (counts in the note)
`make -k test` (known `tests/test_routes.c:79`), `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, six routes (expect 410 / 3 pacing / 0 deaths), `python3 tools/loco/eval_gate.py --quick` (no baseline accept, no protected-file edits).

## Rules
AGENTS.md. Critical code, deterministic, floats through + − × ÷ and sqrtf only. Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. Another agent works in `cpore-wt/pointer-3`: do not touch it. No installs, no pushes, no merges. Commit after each item; clean tree at the end.

## Deliver
`docs/briefs/pointer-4-result.md`: functions changed, bridge keys and events with their payloads (T5 draws from them), which items were cut, counts, unverified.
