# pointer-2 (T2): the dash in the C core

Pillar: core loop playable (A227). Decision **A232** (text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`): right click dashes toward the cursor, damaging what it crosses; held, a longer stronger charge; two charges; a short unhittable start. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md` (T2). Tracker test: PF-1.
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-2`, branch `combat/pointer-2`, cut from `combat/pointer-1` d4b84a4c. Read `docs/briefs/pointer-1.md` and `pointer-1-result.md` first: field names there are frozen (`CpStagePointer.dash_charges`, `dash_refill`, `dash_invuln`, `dash_state`; bridge keys `charges`, `refill`, `invulnerable`). **No snapshot or version change** (fields are already reserved; if you find you need a new field, stop and say so in the note instead of adding one). Events 42/43 stay unused here. No merge, no push.
Lab spec (read only): `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/styles/pointer.gd`, `data/tunables/pointer.json` (lunge / dash numbers).

## Scope (all only when pointer mode is on; flag off = every suite and golden bit-identical)
1. **Stage verb 25 `CP_STAGE_DASH`** accepted in a fight: `hx`, `hz` = world heading (as `CP_STAGE_HEADING`), `dir` = charge level 0..6. Outside a fight it is rejected with a clear error (keep `CP_STAGE_ERR_DASH_RESERVED` or rename it; say which).
2. **Tap dash (level 0):** 2 active ticks × 2.5 m = 5 m along the heading, damage 12. **Charged (level 6):** 3 active ticks, 8 m, damage 18; levels between are linear in length and damage, 3 ticks from level 3 up. Starting values from the lab, marked so with the test that checks them.
3. **Passes through bodies:** a dashing body is skipped in `separate()`; at the end of the dash, if it overlaps a body, it is pushed out along the dash direction (no overlap remains one tick after).
4. **Hits each crossed foe once:** crossing test of the tick's path segment against each enemy circle (radius + player radius); a per-dash hit mask. The hit counts as heavy for later tasks (set whatever flag T4 will read; name it in the note).
5. **Charges:** 2, one refills every 16 ticks, shown through the bridge. A third dash is refused (error, no state change). No stamina cost.
6. **Unhittable start:** `dash_invuln` = 2 ticks from the dash's first tick; a hit that would land on the player in that window does nothing (checked in `resolve_hits` before the counter rules), costs the attacker its normal recovery.
7. **Terrain:** the dash never ends in the sea or inside a cliff: reuse the stage's `cp_stage_can_walk` put-back that `fight()` uses, stopping at the last walkable point.
8. **Order interplay (pointer-1):** a dash suspends the auto-bite and keeps the target; biting resumes after. A dash during the player's own bite recovery is allowed and cancels the recovery (starting value; say so). A dash while staggered or stunned is refused.
9. **Text input:** `parse_text` accepts "dash" for the CLI/replay tools if the other verbs have names there.
10. Bridge: `charges`, `refill`, `invulnerable` now carry real values; add `dashing` (0/1) and the dash's start and end points for the tick (T3 draws from them). Adding bridge dictionary keys is fine.

## Tests (extend `tests/test_pointer.c`)
- Distance and timing at levels 0, 3, 6 (±5 %).
- Two dashes, the third refused until 16 ticks after the first; both charges back after 32.
- A foe bite whose active tick falls in the dash's first 2 ticks does no damage; the same bite on tick 3 does.
- One dash through two foes in a line damages each once; a foe beside the path is not hit.
- No overlap one tick after a dash that ends inside a foe.
- A dash toward the sea stops on land.
- Dash suspends and then resumes the auto-bite on the kept target.
- Replay: same log, same hash twice; snapshot mid-dash restores and replays to the same hash.
- Pointer off: verb 25 rejected, every existing suite unchanged.

## Suites (counts in the note)
`make -k test` (known `tests/test_routes.c:79`), `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, the six routes (expect 410 / 3 pacing / 0 deaths), `python3 tools/loco/eval_gate.py --quick` (no baseline accept, no protected-file edits).

## Rules
AGENTS.md. Critical code: keep it deterministic, floats through + − × ÷ and sqrtf only. Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. Other agents work in `cpore-wt/pointer-3` and `cpore-wt/blob-lab`: do not touch them. No installs, no pushes. Commit WIP as you go; clean tree at the end.

## Deliver
`docs/briefs/pointer-2-result.md`: functions changed, the exact input encoding of verb 25 and the bridge keys (T3 is being built against this brief: say loudly if anything differs), counts, unverified.
