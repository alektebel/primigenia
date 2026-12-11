# pointer-6 (T6): friends in the pointer fight (C core)

Pillar: befriend and fight are the core loop (A218, A227). Decision **A232.3**: friends attack the foe the player clicks and each ties up a different foe otherwise; a hurt friend backs off, recovers and returns. Text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`. Plan: `/home/diego/Desarrollo/cpore/docs/plans/pointer-fight.md` (T6). Tracker test **PF-3** (owner: friends are useful in a fight in the real game).
Worktree `/home/diego/Desarrollo/cpore-wt/pointer-6`, branch `combat/pointer-6`, cut from `combat/pointer-4` 6aa549b0. Read `docs/briefs/pointer-1-result.md`, `pointer-2-result.md`, `pointer-4-result.md` first. Reserved field: `CpStagePointer.friend_rest[CP_PACK_MAX]`. **No snapshot or version change**; if you need more state than is reserved, stop and report.
Lab spec (read only): `/home/diego/Desarrollo/cpore-wt/blob-lab/godot/lab/blobs/data/tunables/friend.json`, the friend brain, and `docs/briefs/blob-lab-move-dash-result.md` ("why the friends were weak").

Only in pointer mode; pointer off: `test_pack.c`, `test_nest.c`, `test_multifight.c` and everything else bit-identical. Numbers are lab starting values in ticks; mark them with the test that checks them.

## Scope
1. **Follow the click:** `friend_pick()` returns the player's kept target (`CpStagePointer.target`) while it is alive and in the fight; otherwise the existing spreading rule (each friend on a different foe where possible).
2. **Tie up:** a foe whose current attacker is a friend within reach of it, and which the player is not attacking, targets that friend instead of the player (say how this interacts with the existing foe target choice; keep it minimal).
3. **Steady bite:** a friend in reach of its target bites every 9 ticks; it runs in at its sprint when ordered onto the clicked target.
4. **Back off, recover, return:** below 25 % health a friend leaves the melee (rest state in `friend_rest`), is not chosen as a target while more than 6 m from every foe, heals 1.5 hp per tick while no foe is within 6 m, and rejoins at 50 %. Today's permanent leave at 30 % (`CP_PACK_HP_MIN`, `left_mask`) stays as it is with pointer off.
5. **A friend that dies** stays dead (existing rule); losing all friends does not end the fight.
6. **Bridge:** per friend expose `friend_target` (world id or −1), `resting` (0/1) so the Godot side can draw target lines and a rest mark. Dictionary keys only.
7. **Measure for the owner (no tuning beyond one round):** with pointer mode on, a scripted player (kept target + auto-bite, dashes out of wedges) against a raider trio and against the first-loop raid: win %, seconds, friend share of damage, with 0, 1 and 2 friends, 20 seeds each. pointer-4 found that a 100 hp player dies to a raider trio in about 3 s alone: report the same number here and what two friends change.

## Tests (extend `tests/test_pointer.c`)
- Friends land ≥ 10 hits on the clicked foe in 10 s; switching the kept target moves them within 2 s.
- With no kept target, two friends are on two different foes ≥ 70 % of ticks, and those foes target the friends.
- Rest at 25 %, heal, return at 50 %; a resting friend is not attacked while far.
- Friend damage share 30–50 % in a 1 + 2 vs 3 fight (20 seeds); if it lands outside, report the number, do not tune past one round.
- Replay and snapshot restore identical. Pointer off: all suites unchanged.

## Suites (counts in the note)
`make -k test` (known `tests/test_routes.c:79`), `godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`, six routes (410 / 3 pacing / 0 deaths expected), `python3 tools/loco/eval_gate.py --quick` (no baseline accept, no protected-file edits).

## Rules
AGENTS.md. Critical code, deterministic. Software GL or headless, `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only by recorded pid; never pkill/killall. Another agent works in `cpore-wt/pointer-3`: do not touch it. No installs, no pushes, no merges. Commit as you go; clean tree at the end.

## Deliver
`docs/briefs/pointer-6-result.md`: functions changed, bridge keys, the table of item 7, counts, unverified.
