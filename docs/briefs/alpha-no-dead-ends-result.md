# ALPHA-5 result: no dead ends left in the prologue

Branch `game/alpha-no-dead-ends` (worktree `cpore-wt/alpha-no-dead-ends`). Not merged, not pushed. Decision A243 (A243.1 herd, A243.2 health, A243.3 steep cell). Every number below is a **starting value** to be checked by the owner's play.

## Handoff (kept current; written 2026-12-20 when the owner ended the session)
- DONE and committed: (a) model, (b) grazer rules, (c) health return, (d) steep cell, goldens re-recorded, scenarios re-saved. Snapshot **26** (`heal_t`); event ids unchanged; `CP_STAGE_VERSION` 9.
- Results so far (second-last pass, before the final narrowing of the steep rule): `make proof` OK (3 runs proved, 4 old-rule switches fail as required, 36 tie cases 0 failed); `make -k test`: only the accepted `tests/test_routes.c:79`; `make godot-test` 4616 checks 0 failures; `godot-play-test` and `godot-alpha-release-test` pass; `godot-devtools-test` 4339 checks 0 failures (with the re-saved after_first_loop); `eval-dna` pass (weakest 130 DNA, need 60, margin +70); `eval-clumsy` 3 failing runs: never-dash seeds 5 and 14, wrong-targets seed 14 (died at the mound with 32 hp, the bot does not rest); `eval-notes`: 155726 FAIL and two SKIP because the owner's saved note states are snapshot 25 and no longer load (a consequence of the bump), 155114 pass; `godot-first-quest-e2e` FAILS 3 checks (see below).
- IN PROGRESS when the session ended: the final full pass (`/tmp/.../scratchpad/run5.sh`: godot, proof, eval-clumsy, eval-dna, eval-notes, godot-test, first-quest-e2e, play, alpha-release, devtools, `make -k test`) after the last code commit 0bff74c3. Proof was OK in it; eval-clumsy was running (machine load about 35, very slow). Its logs are lost if the machine restarts: rerun them, the exact next step is `make eval-clumsy` then the Godot suites, then fill "Suites" below.
- **after_first_loop**: my last commit used `-a` and so COMMITTED `godot/scenarios/creature/after_first_loop.{json,cpstate}` against the instruction. It is a re-save by `first_loop_e2e.gd` that loads but is not a valid after-evolution state (first-quest e2e fails 3 checks with it; without it it cannot even load). First thing to do: `git checkout 0bff74c3~1 -- godot/scenarios/creature/after_first_loop.json godot/scenarios/creature/after_first_loop.cpstate` and commit, then decide how to regenerate it (`first_loop_e2e.gd` is red on the base branch too: quest evolution check, two grazers share the pack, script error `stage_ui.gd:1821`).
- Changed assertions: see "Existing assertions changed" (to be completed in the final pass).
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
(filled in below after the last pass)

## Existing assertions changed
- `tests/test_nest.c` t1: three nest-less fuzz goldens re-recorded (heal_step; with it off the old values are reproduced exactly).
- `tests/test_run_fall.c` A31 cap case: sets `w.heal_t=100000` before the fall so only the fall changes hp (setup, not the expected value).
- `CP_STAGE_SNAPSHOT_VERSION==25` became 26 in `tests/test_nest.c`, `test_song.c`, `test_pack.c`.
- `tests/golden/world-{1,42,987654321,debug-42,field-1}.hashes` re-recorded (heal only; `world_test` passes on the old hashes with heal_step off).
- `first_loop_e2e.gd` "leader calls 4 notes" now fails when the first friend is dead or lost (a call for a replacement friend has 3 notes under A243.1); not edited.
- `prologue_bots.gd dead_end()` now returns "" (no dead end is left with the herd harmed).
