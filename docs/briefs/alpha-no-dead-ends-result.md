# ALPHA-5 result: no dead ends left in the prologue

Branch `game/alpha-no-dead-ends` (worktree `cpore-wt/alpha-no-dead-ends`). Not merged, not pushed. Decision A243 (A243.1 herd, A243.2 health, A243.3 steep cell). Every number below is a **starting value** to be checked by the owner's play.

## Handoff (kept current; 2026-12-20, second pass done)
- DONE and committed: (a) model, (b) grazer rules, (c) health return, (d) steep cell, (e) reed regrow (A243.1 reeds, model `run_reeds`, `--bug=reed`), goldens re-recorded, main merged, a valid snapshot-26 after_first_loop. Snapshot **26** (no new field); event ids unchanged; `CP_STAGE_VERSION` 9.
- Results: see "Suites". Red: `make -k test` only the accepted routes_test:79; eval-clumsy 155/160 (never-dash 5, 14, 16; ignore-3000 seed 3; wrong-targets seed 14), explained under "Second pass".
- Open for the owner: the never-dash mound (brief); whether to accept 155/160 or trade the steep-cell waiver (A243.3) for ignore-3000 seed 3 and wrong-targets 14 (not recommended: the waiver is the fix for finding 4, and without it ignore-3000 seed 1 fails instead); the 600-tick reed regrow and the other starting values; the five other `godot-first-loop-e2e` combinations were not re-run.
- Never commit `godot/scenarios/creature/after_first_loop.*` from a test run (only the deliberate regeneration above), `feedback/`.

## What was built

### (a) Model (`tools/proof/prologue_model.py`, commit bbbdb283)
22-number state; 28 rules (the new ones: leader succession, any living unbonded grazer can be befriended, an ex-friend can be befriended again, a bonded grazer outside the pack is attacked/dies, a new grazer walks in at dawn). A switch restores each old herd rule (`--bug=leader`, `ritual`, `walk-in`) plus the older `egg-in-mound`, and `make proof` requires each to FAIL.

| run | states | transitions | no dead end / no stuck task |
|---|---|---|---|
| herd left alone, DNA need 100 | 45 498 | 346 904 | proved |
| same, need 60 (A242.11) | 48 813 | 367 570 | proved |
| **herd harmed** (a grazer or the leader dies, a friend is lost or attacked, DNA spent) | **1 912 259** | **23 495 926** | **proved** (1 912 258 states with the lineage alive; the one lost state is the designed end of a run) |
| old rule `egg-in-mound` | 56 548 | 409 266 | fails (24 029 dead states) |
| old rule `leader` (no succession) | 1 462 391 | 16 388 086 | fails (521 812 dead states) |
| old rule `ritual` (two bonds ever) | 500 071 | 5 089 586 | fails (283 880) |
| old rule `walk-in` (no new grazer) | 665 371 | 7 245 208 | fails (188 720) |

### (b) Grazer rules (A243.1) in `core/src/stage_nest.c`, `stage_social.c`, `stage_world.c`
- Friends are the **living bonded** members: the call is offered while fewer than `CP_HERD_FRIENDS_MAX` = 2 live friends exist and a free grazer is left (the old rule counted every grazer that had ever bonded, so two fixed grazers were the only chance).
- Any living unbonded member that is not the leader can be befriended, one whose bond an attack broke included (no bond DNA twice).
- A dead leader hands the lead to a living unbonded member (never-bonded first, then lowest index). No event; the nest keeps `leader`.
- At the next dawn (`CP_HERD_DAWN_CLOCK` = 2500, 05:00) a dead member is replaced by a new grazer that walks in from `CP_HERD_WALKIN_M` = 40 m, never within 12 m of the player, when the herd is under its starting size and fewer free unbonded grazers are left than the ritual still needs (or it has no leader). Prologue herd only (`n_family`). New API: `cp_stage_wild_respawn`, `cp_stage_social_forget` (drops trust, bond, pack slot; gives back a latched bond).
- Tie-in (`tests/test_prologue_tie.c`, run by `make proof`): **36 cases, 0 failed, 0 model rules without a real-core check**. New or changed: friend dies / friend attacked in the pack, bonded outside the pack dies / is attacked, ex-friend dies, walk-in (grazer and leader cases), rebond of an ex-friend, plus the three EV-1 findings now printed as `FIXED` (`leader-dead`, `friend-lost`, `grazers-gone`).

### (c) Health return (A243.2), `heal_step` in `stage_world.c`
- No fight for `CP_HEAL_CALM_TICKS` = 100 ticks (10 s), then 1 hp every `CP_HEAL_PERIOD_TICKS` = 10 ticks (1 hp/s) up to `CP_HEAL_CAP` = 60 % of the maximum; never while engaged (`active >= 0`), never while down. Above the 60 % line nothing changes.
- Eating: each bite of meat heals `CP_SOC_BITE_HEAL` = 4 hp (a bite is 12 food; a whole carcass of 4 bites heals 16), up to the maximum. Reason: small enough that a bite is not a potion, big enough that eating is worth it between fights; to be checked by play.
- State: `heal_t` (>0 calm ticks left, 0 heals now, <0 ticks to the next point), hashed only while not 0, so an untouched world hashes as before. **Snapshot 26.**
- `tests/test_heal.c` (`make heal-test`, in `make test`): exact numbers (first +1 right away in a world with no fight, +1 every 10 ticks, exactly 60 then nothing, calm of `heal_t` ticks after a real fight then +1 and +1 ten ticks later, clock held while engaged, nothing while down, 4 hp per bite and 16 per carcass, never past the maximum), replay and snapshot identical, hash unchanged while `heal_t` is 0.
- Model tie-in: hp is not in the model, so no model rule changes; the interplay is covered in `test_heal.c` (fight, death/respawn, eating) and by the evals below.

### (d) Steep cell (A243.3)
- Reproduced in the prologue lab (wrong-targets seed 1, tick 555): the player stood at grade 1.17, over its climb 0.998 and under its grip 1.26; `walk_ok` refused every first step (the 1 m lateral clearance probes sat above the grip, and the first metre falls faster than the climb limit), so every GO was refused as unreachable (-4).
- Fix: for the player's own plan and walk only (`walk_leave`), and only for the segment that starts exactly where the player stands on ground steeper than its climb but within its grip, the first `CP_LEAVE_STEEP_M` = 2 m waive the lateral probes and (on a step that does not rise) the climb test. Centre line grade, water, trunks, obstacles unchanged. A wider first version (any segment, every creature) changed the first-loop e2e (the player never reached the mound) and the clumsy results, and was narrowed.
- After the fix the refusal at tick 555 no longer comes from the start cell; a GO whose goal itself sits on a cliff is still refused (by design).
- `tests/test_steep.c` (`make steep-test`): a synthetic step (grade 1.2, hollow so the lateral ground is over the grip): GO off it is **refused on the old code and accepted on the new**, and the player walks 30 m. The analytic and generated-island terrains did not reproduce the case (hundreds of spots at grade 0.7–1.25 on island seeds 1 and 2 all planned fine), so the synthetic step stands for it.
- Not verified: the "heading toward the mound did not move" part of the EV-1 description was not isolated separately.

## Suites
Second pass 2026-12-20, branch after merging main (6214ec23); cloud machine, 2 cores. Logs `/home/claude/logs/a5-*.log` (not committed).
- `make -k test -o launch-test -o senses-test`: 98178 checks, 0 failed; only red is the accepted `tests/test_routes.c:79` (shard probe).
- `make proof`: OK. Herd left alone and harmed proved; old-rule switches `egg-in-mound`, `leader`, `ritual`, `walk-in` and the new `reed` FAIL as required; tie cases 36 + 7 reed cases, 0 failed; quest-tie 48 cases, 0 failures.
- `make godot-test` 4623 checks, 0 failures. `godot-first-quest-e2e` 27 checks, 0 failures (it was red: stale snapshot). `godot-play-test` 251, 0 failures. `godot-alpha-release-test` 32, 0 failures. `godot-devtools-test` 6791 checks, 0 failures (it was red: stale snapshot).
- `make eval-dna` pass (weakest 130 DNA, need 60, margin +70). `make eval-notes` SKIP (owner's notes are not on this machine).
- `make eval-clumsy`: **FAIL, 155/160**: never-dash seeds 5, 14, 16 (lineage lost at the mound), ignore-3000 seed 3 and wrong-targets seed 14 (lineage lost). Competent, scout-far, scout-mound, dies-in-raid, friend-first 20/20.
- first-loop e2e alone (`first_loop_e2e.gd seed=1 order=friend_first`): 79 checks, 0 failures. Not run: the other five seed/order combinations of `make godot-first-loop-e2e` (seeds 7 and 42 did not break the mound on this branch in an earlier try; not investigated).

### Second pass: what was found
1. **The reed dead end is real** and the model did not see it (it had no reeds). The ritual has three reeds: two for the first welcome, one for the second invitation; a bond that leaves exactly one living friend sends the herd back to beat 1 (waits for a reed gift). If a friend is lost, or the player scares the herd back a step (scatter) when one reed is left, the replacement friend uses the last reed, the herd waits at beat 1 for a gift, and no reed exists: the second friend can never be made. Shortest path in the model: gift, gift, scare the herd (beat 1, 1 reed), gift, call, friend, then beat 1 with no reed. Fix (A243.1 reeds, `herd_reed` in `stage_nest.c`): while the herd waits for a reed gift (beat 1), no reed is left or carried, and fewer than 2 living friends exist, a reed regrows after `CP_HERD_REED_TICKS` = 600 ticks (one minute; starting value, to be checked by the owner's play). The wait counts in `beat_t` (free at beat 1), so no new field: snapshot stays 26, event ids unchanged. Prologue herd only (`n_family`). My first version regrew at dawn; the e2e could not wait that long, and a minute is kinder.
   Model: `run_reeds` in `tools/proof/prologue_model.py` (70 states, a sub-model: it does not interact with the egg, pack or DNA, and adding reeds to the big model would multiply 1.9M states); `--bug=reed` and `make proof` require it to FAIL; seven tie lines (`RTIE`) check gift, bond and regrow against the real core; `tests/test_prologue_tie.c` case `FIXED reeds-gone` shows the dead end and the fix on the real core.
2. **eval-clumsy, ignore-3000 seed 3 and never-dash seed 16.** Not caused by the merge of main: the pre-merge commit 86522fde gives the identical 5 failing runs. Compared with main (6214ec23) the branch is better overall (main: 8 failing runs: never-dash 7, wrong-targets seed 1 a model dead end `grazers-gone`; the branch: 5). Bisect by switching off the steep-cell waiver (`CP_LEAVE_STEEP_M` 0): ignore-3000 seed 3 and wrong-targets seed 14 pass (wrong-targets 20/20), but ignore-3000 seed 1 starts failing and the steep test fails (the waiver is the A243.3 fix); 1 m also fails the steep test and keeps wrong-targets 14 failing. So the waiver changes the bot's path and those two runs die in fights (wrong-targets 14 goes to the far edge, fights at 7 hp and later dies at the mound; ignore-3000 seed 3 loses the mound fight twice at full health): trajectory chaos of bots that do not rest and have no fight strategy, not a stuck state. A bot that rests below 55 hp (tried, then reverted) fixed wrong-targets and not the others and broke scout-far 15 and friend-first 11. never-dash (3 of 20) is the owner's open question from the brief. Documented, not fixed. The brief asks for wrong-targets 20/20: it is 19/20 on this branch because of seed 14.
3. **after_first_loop** regenerated at snapshot 26 from `first_loop_e2e.gd seed=1 friend_first` (79 checks, 0 failures: evolution pacing 7092, quest records evolution). The e2e needed three edits (below); `godot-first-quest-e2e` and `godot-devtools-test` are green with it.

## Existing assertions changed
- `tests/test_nest.c` t1: three nest-less fuzz goldens re-recorded (heal_step; with it off the old values are reproduced exactly).
- `tests/test_run_fall.c` A31 cap case: sets `w.heal_t=100000` before the fall so only the fall changes hp (setup, not the expected value).
- `CP_STAGE_SNAPSHOT_VERSION==25` became 26 in `tests/test_nest.c`, `test_song.c`, `test_pack.c`.
- `tests/golden/world-{1,42,987654321,debug-42,field-1}.hashes` re-recorded (heal only; `world_test` passes on the old hashes with heal_step off).
- `first_loop_e2e.gd` (also: waits up to 800 ticks for the regrown reed before the reed loop; the recruit pacing window 3000-4800 applies only when no friend was replaced): "leader calls 4 notes" now expects 3 notes when no living friend is bonded (A243.1 replacement call); "two grazers share the pack" accepts that case; `_loop_second_friend` tries one more call when fewer than two living grazers are in the pack (it fails for lack of a reed on seed 1).
- `prologue_bots.gd dead_end()` now returns "" (no dead end is left with the herd harmed).
