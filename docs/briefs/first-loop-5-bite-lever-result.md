# first-loop-5 bite lever: result

Brief: `docs/briefs/first-loop-5-bite-lever.md`. Tracker test M10.1. Branch `sim/first-loop-5`, started from 9e877705.
**Nothing in the code changed.** No option passes every suite without moving an assertion, so only this note and the brief are committed (see "Recommendation").

## 1. Mechanism (traced, not guessed)

`CB_FOE_BITE_DAMAGE` is applied in one place, `foe_bite_k()` in `core/src/combat.c` (called from `move_damage()`): for any fighter with `fo_on`, move BITE, not the stage player (`ctx_on != CB_CTX_STAGE`) and not on the player's team. Raiders are plain team-1 foes, so they get it like a wild Espinodo or Garfio. Raider profile = Espinodo with `charge=5` (`cp_stage_raider_profile`); the wild Espinodo has charge 1. The combat layer has no "raider" flag.

The foe does not only hit harder; it **changes what it throws**. The foe bot picks its move with `best_attack()` in `apps/combat_bots.c`: damage / (windup+active+recovery) from `cp_combat_preview()`, and that preview uses `move_damage()`, so the x factor is inside the bot's score. The raider's other attack is the charge (damage is not scaled).

Counter (`ROW` of FL3 row 4 and the charge-tell counter, 200 seeds, wind-up 6):

| bite x | charges thrown (row 4, lone player, 200 fights) | row 4 wins |
|---|---|---|
| 1.0 | 392 | 101 |
| 1.15 | 288 | 116 |
| 1.3 | 229 | 89 |
| 1.45 | 14 | 191 |
| 1.55 | 14 | 181 |

At 1.45 and above the bite outscores the charge, the raider stops charging (392 to 14) and bites with a 6-tick wind-up. A lone starter that bites every five ticks beats a raider that only bites; it loses half the time to one that charges. That is why row 4 goes from 50 % to 90 %. It is not monotonic because the score is compared each decision at the current gap, arc and stamina, so between 1.15 and 1.45 the move mix is a blend and the win rate wobbles (116, 89), and the pack band has its own cliff at about 1.57 (A223).

The mound deaths come from the same switch, seen from the other side. `first_loop_e2e.gd` answers only the **charge** (`charge_response()` dodges a charging foe; bites are traded). With the raiders biting instead of charging, the route bot never dodges: dodge orders per route at x1.0 are 16 / 10 / 11 / 14 / 13 / 18; at x1.55 on seeds 1 and 7 they are 2 / 1 / 2 / 0. The mound has 4 raiders on the player (trace, seed 7 nest_first, x1.55, tick 1298 to 1518: foes w7, w8, w9, w10 all `tgt=0`; the player goes 60 hp to 26 hp in 10 ticks with two raiders in bite phases at once, and was at 6 hp in the earlier exchange). The fixed bot has no answer to x1.55 bites, so it dies; the FL3 table's 3-foe rows (2 and 3) do not show it because their bot is dodge-aware only in row 5 and the friends share the hits. The trace was taken with a temporary print in the e2e script (reverted).

So the paradox is one effect: x1.55 turns raiders from chargers into biters. A lone player against one biter wins more; a non-dodging player against four biters dies.

## 2. The table (wind-up fixed at 6; nothing committed while measuring)

Knobs: `cp_combat_set_foe_bite_windup` / `_damage` (env `FOE_BITE_WINDUP`, `FOE_BITE_DAMAGE` in `test_faceoff`/`test_pack`; scratch copies of `test_nest.c` / `test_multifight.c` and a temporary env read in `first_loop_e2e.gd` for the routes, all outside the commit). P = pass, F = fail against the existing assertion.

| bite x | faceoff (all bands) | pack (alone 40-60, friend 70-80) | FL3 wins of 200: r0 r1 r2 r3 r4 r5 | FL3 asserts | multifight | six routes (finished, deaths, failing routes) |
|---|---|---|---|---|---|---|
| 1.0 | F test_faceoff.c:719 (species4 ratio, 1.00) | F, 100.0 / 100.0 | 200 200 100 140 101 139 | P | P | 6 finish, 0 deaths, 3 routes fail pacing |
| 1.15 | F test_faceoff.c:731 (kn/ko 1.97) | F, 96.5 / 99.5 | 200 195 102 139 116 199 | F (r3 139 < 140) | P | 1 death (s7 nest_first), 4 routes fail |
| 1.3 | P (223595 checks) | F, 94.5 / 99.5 | 200 188 126 153 89 185 | P | P | 2 deaths (s7 and s42 friend_first), 3 more fail pacing |
| 1.45 | P (223595) | F, 91.0 / 98.0 | 200 197 133 154 191 200 | F (r4 191 > 120) | P | 2 deaths (s42 both), s7 friend_first stalls at the mound (killed after 7 min), 2 more fail |
| 1.55 (main) | P (223595) | P, 45.5 / 79.0 | 200 197 128 148 181 197 | F (r4 181 > 120) | P | 3 deaths (s7 both, s42 friend_first), 3 more fail |

Faceoff at 1.0 and 1.15 stops at the first failing check (the program aborts), so the later bands were not evaluated there.

Routes, per seed and order, evolve tick (floor 5400, band 5400-7200) and what failed:

| bite x | s1 friend | s1 nest | s7 friend | s7 nest | s42 friend | s42 nest |
|---|---|---|---|---|---|---|
| 1.0 | 5662 ok | 5716 ok | 6268 recruit 5121 (band 3000-4800) | 5244 evolve | 5411 ok | 4732 evolve |
| 1.15 | 5820 ok | 6460 friend, recruit | 5786 ok | died at mound | 5097 evolve | 4825 evolve |
| 1.3 | 5060 evolve | 6113 friend, recruit | died | 5016 evolve | died | 6262 friend, recruit |
| 1.45 | 4423 evolve | 5150 evolve | stalled at mound | 4901 friend, evolve | died | died |
| 1.55 | 4438 evolve | 5518 friend, recruit | died | died | died | 4270 evolve |

Not one value gives six clean routes. Only 1.0 has no deaths, and it still has three pacing failures.

Check counts at 1.0 (checks/failures per route): 69/0, 66/0, 70/1, 66/1, 70/0, 69/1 (checks/failures) = 410 checks, 3 failures.

## 3. Narrower lever: raiders at x1.0, everyone else at x1.55

Measured by temporarily making `foe_bite_k()` return 1.0 for fighters with `prof.charge >= 5` (the marker `cp_stage_raider_profile` sets; no wild species has it, they are 0 or 1). Everything else stays on main's values (wind-up 6, x1.55).

- Touches: `core/src/combat.c` (`foe_bite_k`, a few lines) and the comment of A223 in `combat.h`. No snapshot version change (snapshot 24 stays), no event id, no `CpCombatCreature` field. Snapshot hash of fights with raiders changes; fights without raiders are unchanged.
- A cleaner marker (a per-fighter flag the stage sets) would add a field to `CpCombatCreature` and bump the snapshot (next free number is not mine to take). I did not do that.
- Results with it on (`RAIDER_EXEMPT=1`):
  - `make -k test`: exit 2, only the known `tests/test_routes.c:79`; `nest: all passed` (FL3 rows 0-5: 200 200 100 140 101 139, i.e. x1.0 row for the raiders), `pack: all passed` (45.5 % / 79.0 %), `faceoff: all passed (223595 checks)`, `test_multifight: all passed`, `world_cli replays match the golden hashes`, `song: all passed`, `all tests passed` at the end of the C block. Seeds 1 and 42 routes_test: 294/294 reached and replayed identically.
  - `godot-test` 4313 checks, 0 failures; `godot-devtools-test` 4339 / 0; `godot-play-test` 251 / 0; `godot-first-quest-e2e` 27 / 0.
  - `eval_gate.py --quick` against baseline-f05a9d86: GATE PASS, 442 cases compared, 68 s (nothing accepted, eval untouched). `decisions/check.py check`: OK 229 decisions, 790 rules, 0 stale citations.
  - Six routes: all finish, **0 deaths**, mound breaks on all six, but **3 pacing failures** (identical to the bite x1.0 row, since in the routes only the raiders bite): s7 friend_first recruit 5121 (band 3000-4800), s7 nest_first evolve 5244, s42 nest_first evolve 4732 (floor 5400).

Second variant tried and rejected: raiders also keep the old wind-up 3 (not just x1.0). FL3 row 3 falls to 139 (needs 140), and the routes are no better (s1 friend_first never breaks the mound; s7 friend_first 3 failures; four routes fail in all).

## 4. Why the pacing failures remain, and what that means

Control: **wind-up 3 and bite x1.0 for every foe** (A222 and A223 both off) gives six clean routes: evolve 5655 / 5492 / 5625 / 5481 / 5860 / 6332, 0 failures, identical to the numbers before the second merge. So the pacing failures are not the bite factor: they appear as soon as the foe wind-up is 6 for the foes in the route (grazer-herd fights, the scouts), at any bite value. They cannot be fixed with the damage lever.

## Recommendation

No option satisfies "every suite passes with no assertion changed". Nothing is committed except this note and the brief.

- **Closest: raiders at x1.0 (section 3).** It makes FL3 pass (it is the x1.0 row), keeps main's pack and faceoff bands untouched (they need x1.55 on non-raider foes: pack passes only in a narrow window near 1.55, faceoff needs at least 1.3), removes every death at the mound, and passes all Godot and C suites except the known failures. It still fails 3 of 6 route pacing checks (seed 7 friend_first recruit, seed 7 and seed 42 nest_first evolve), which belong to A222 (wind-up 6), not to A223.
- A global lower value is worse: 1.0 and 1.15 fail faceoff, all of 1.0 to 1.45 fail pack, 1.15 / 1.45 fail FL3, and every value in the table has either a death or pacing failures in the routes.
- What it needs from the owner (gate decision, not mine): either accept re-banding the three pacing checks for wind-up 6 (they were set for wind-up 3), or accept the raiders keeping the old pacing by some other means. If the raider exemption is wanted it would be recorded as a change to A223 ("a foe's face-off bite does x1.55; raiders are exempt, they keep x1.0 and charge"), with the marker choice (`prof.charge >= 5` now, a stage-set flag with a snapshot bump later).

## Not measured

- The row 4 effect was shown by counters (charges 392 to 14) and the score formula, not by an isolated run that forces a bite-only foe at x1.0 (that would prove the "bite-only is easier" half directly).
- Faceoff bands after the first failing check at x1.0 and x1.15 (the test aborts).
- Pack with raiders exempt was re-run only through `make test` (it has no raiders).
- Route runs are single seeds per cell and the routes are chaotic (small changes move evolve by hundreds of ticks); the death cells at 1.15 and 1.3 may move with other seeds.
- Runs that hung after the lineage ended (no summary line) were killed by pid after their nest line showed `deaths=1`; the one at 1.45 (s7 friend_first) stalled with no death and was killed after 7 minutes, so its check count is unknown.
- `godot-actions-test` not run (the two known failures are not mine); no real-GPU run; the 5-minute soak not run.
- The Godot suites above were run with the temporary exemption on; I did not re-run them with it off (the second-merge note has 4313 / 4339 / 251 / 27 for the committed tree).
- Raw logs of this session are in the agent scratchpad only, not committed.

## Committed: the raider exemption (coordinator decision)

Marker: `cp_combat_is_raider_profile(const CpCombatProfile *)` in `core/src/combat.c`, declared in `combat.h` with the constant `CB_RAIDER_CHARGE` (5). No clean per-fighter marker exists without a new `CpCombatCreature` field (snapshot bump), so the helper still tests `prof.charge >= CB_RAIDER_CHARGE`; `cp_stage_raider_profile` now sets `charge = CB_RAIDER_CHARGE` from the same constant, so the two cannot drift apart silently. A later profile with charge 5 would be exempt; none exists (wild species have 0 or 1). `foe_bite_k()` returns 1.0 for it. No snapshot, event id or struct layout change (snapshot 24, stage 8).
Test: `fl3_raider_bite_factor` in `tests/test_nest.c`: same body, same target, same distance, preview damage of a raider-profile bite vs a charge-1 bite differs by exactly the A223 factor (and the helper accepts the guard profile, refuses charge 1).
No assertion changed; the three route pacing checks still fail and are not re-banded (owner's call).

Counts on the committed tree (software GL / headless, Dummy audio):
- `make -k test`: exit 2, only the known `tests/test_routes.c:79`. nest all passed (incl. the new test; FL3 rows 100 / 100 / 50.0 / 70.0 / 50.5 / 69.5 %), pack all passed (45.5 % / 79.0 %), faceoff all passed (223595 checks), test_multifight all passed, world_cli replays match, "all tests passed" at the end of the C block.
- godot-test 4313 checks, 0 failures. godot-devtools-test 4339 / 0. godot-play-test 251 / 0. godot-first-quest-e2e 27 / 0.
- Six routes (`make godot-first-loop-e2e`, exit 2): 69/0, 66/0, 70/1, 66/1, 70/0, 69/1 = 410 checks, 3 failures, 0 deaths. Failures: s7 friend_first recruit pacing 5121 (3000-4800), s7 nest_first evolution 5244 and s42 nest_first evolution 4732 (floor 5400).
- `eval_gate.py --quick`: GATE PASS, 442 cases, baseline-f05a9d86, 68 s (nothing accepted). `decisions/check.py check`: OK 229 decisions, 790 rules, 0 stale, 605 warnings.
- Differs from the earlier measurement: none. The routes reproduce the earlier raider-exempt run tick for tick (same hashes), now without the temporary env hack.

Prologue timing (evolution tick, ticks at 10 Hz; band 5400-7200):

| route | pre-merge (wind-up 3, x1.0) | main values (wind-up 6, x1.55) | committed (raiders x1.0) |
|---|---|---|---|
| seed 1 friend_first | 5655 | 4438 | 5662 |
| seed 1 nest_first | 5492 | 5518 | 5716 |
| seed 7 friend_first | 5625 | died at mound | 6268 |
| seed 7 nest_first | 5481 | died at mound | 5244 |
| seed 42 friend_first | 5860 | died at mound | 5411 |
| seed 42 nest_first | 6332 | 4270 | 4732 |
