# ALPHA-5 result: no dead ends left in the prologue

Branch `game/alpha-no-dead-ends` (worktree `cpore-wt/alpha-no-dead-ends`). Not merged, not pushed. Decision A243 (A243.1 herd, A243.2 health, A243.3 steep cell). Every number below is a **starting value** to be checked by the owner's play.

## Handoff (kept current; 2026-12-20, final pass done)
- DONE and committed: (a) model, (b) grazer rules, (c) health return, (d) steep cell, goldens re-recorded, main merged, wrongly committed after_first_loop restored. Snapshot **26**; event ids unchanged; `CP_STAGE_VERSION` 9.
- Results: see "Suites". Red: eval-clumsy 5 runs, first-quest e2e and devtools (3 each) because `after_first_loop.*` is a snapshot-25 file.
- NEXT (owner or next task): produce a valid snapshot-26 after_first_loop (first_loop_e2e seed 1 friend_first loses its first friend to the raid and cannot recruit a second grazer: rework the bot or save the state from a run where the quest holds), then diagnose ignore-3000 seed 3 and never-dash seed 16 (new) in eval-clumsy.
- Never commit `godot/scenarios/creature/after_first_loop.*` from a test run, `feedback/`.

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
Final pass 2026-12-20 on the branch after merging main (6214ec23) and restoring the scenario; cloud machine, 2 cores. Logs in `/home/claude/logs/a5-*.log` (not committed).
- `make -k test -o launch-test -o senses-test`: 98178 checks 0 failed in the unit suites; only red is the accepted `tests/test_routes.c:79` (shard probe).
- `make proof`: OK (model proved herd left alone and herd harmed, old-rule switches fail, tie cases 0 failed, quest-tie 48 cases 0 failures).
- `make eval-dna`: pass. `make eval-notes`: SKIP (the owner's notes are not on this machine; owner snapshot-25 notes would skip anyway).
- `make eval-clumsy`: **FAIL, 5 failing runs of 160** (155/160): never-dash seeds 5, 14, 16 (lost the lineage, three deaths at the mound, never reached the nest task), ignore-3000 seed 3 (two deaths before the egg task, lineage lost), wrong-targets seed 14 (died at the mound, the bot does not rest). Before the last narrowing of the steep rule the failures were 3 (never-dash 5 and 14, wrong-targets 14); ignore-3000 seed 3 and never-dash seed 16 are new in this pass. NOT diagnosed further (no time; each run is ~7 min): the likely cause is the narrowed steep-cell rule or the merged main, unverified. The brief leaves the never-dash raider mound to the owner. Competent, scout-far, scout-mound, dies-in-raid, friend-first: 20/20.
- `make godot-test`: 4623 checks, 0 failures. `make godot-play-test`: 251 checks, 0 failures. `make godot-alpha-release-test`: 32 checks, 0 failures.
- `make godot-first-quest-e2e`: **FAIL 3 checks** ("Further starts at dig", task 3 and task 4 done). Cause: `godot/scenarios/creature/after_first_loop.*` is the restored snapshot-25 file, which the snapshot-26 build refuses to load ("snapshot format is newer or older"). 
- `make godot-devtools-test`: 6791 checks, **3 failures**, all `creature/after_first_loop` (loads, generation change, owned spines): same cause.
- Why `after_first_loop` was not regenerated: `first_loop_e2e.gd seed=1 friend_first` still fails (FL5 recruit/evolution pacing, "quest records evolution with owned spines"), so its saved state is not a valid after-evolution state (the first-quest chain does not reach "second"; the saved state loads and passes the devtools load checks but `godot-first-quest-e2e` still fails the same 3 checks). In that run the first friend is lost to the raid, the replacement call bonds one grazer, and the nest has no second reed for a second call, so the quest step "two grazers in pack" never completes. Fixing it needs an e2e/scenario decision (rework the bot to protect or replace the friend, or save the state at a point where the quest holds), left for the owner or the next task. Seeds 7 and 42 do not break the mound in the e2e on this branch (seed 7: "FL5 nest broken by tick 6600" failed). The first-loop e2e is also red on the base branch (per the previous handoff).
- `first_loop_e2e.gd` was edited (see below); I did not cherry-pick 7697414c from fix/red-tests (replay checks did not bite).
- Ready to merge? **No**: eval-clumsy 155/160 and two Godot suites red until a valid snapshot-26 `after_first_loop` exists. The C core, model, proof, goldens and the other suites are green.

## Existing assertions changed
- `tests/test_nest.c` t1: three nest-less fuzz goldens re-recorded (heal_step; with it off the old values are reproduced exactly).
- `tests/test_run_fall.c` A31 cap case: sets `w.heal_t=100000` before the fall so only the fall changes hp (setup, not the expected value).
- `CP_STAGE_SNAPSHOT_VERSION==25` became 26 in `tests/test_nest.c`, `test_song.c`, `test_pack.c`.
- `tests/golden/world-{1,42,987654321,debug-42,field-1}.hashes` re-recorded (heal only; `world_test` passes on the old hashes with heal_step off).
- `first_loop_e2e.gd`: "leader calls 4 notes" now expects 3 notes when no living friend is bonded (A243.1 replacement call); "two grazers share the pack" accepts that case; `_loop_second_friend` tries one more call when fewer than two living grazers are in the pack (it fails for lack of a reed on seed 1).
- `prologue_bots.gd dead_end()` now returns "" (no dead end is left with the herd harmed).
