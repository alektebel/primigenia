# review-rules: result

Brief: `review-rules.md`. Branch `rules/review-batch`. Not merged: the owner decides.
All six fixes are in. Every claim of the review was right.

## Before and after, per fix
| | Before | Now | Checked by |
|---|---|---|---|
| R1 | 81 s of waiting; the scout appears far away | The scout is in sight at 35 m on the first tick. With nobody at the keys the egg is taken at 11 s | `r1_opening`, first-steps test |
| R2 | Reeds 98 s, song 3.2 s | Reeds 36 s (most of it is the walk to the herd), song 12.6 s | goals bot, `r2_song` |
| R3 | One wrong key: about 40 s lost | The phrase is repeated at once; after 5 misses the leader rests 5 s and calls again. 40 wrong keys: a friend 5.7 s after playing right | `r3_missed`, `h_wrong_keys` |
| R4 | One grazer a dawn, up to an hour | The herd is back in 34 s, a friend 22 s later | `h_kill_herd` (bound 40 s) |
| R5 | 60 % health for two minutes; the third death ends the lineage | Full adult health and never the last egg while the mound stands; the eggs left are drawn | `h_die_at_mound` (six deaths) |
| R6 | Enter a fight tired, stay tired | The maximum is the body's own, for everybody | `test_heal` `tired_entry` |

## Fight balance
Entering rested (the FL3 table): 100/100/63/77/51.5/70, unchanged. Starter against Garfio 45.5 %, with a friend 75.0 %, unchanged.
Entering tired (20 stamina), wins % before → after R6:

| | Player tired | Raiders tired | Both tired |
|---|---|---|---|
| 1 foe, alone | 3 → 51.5 | 100 → 100 | 99 → 100 |
| 3 foes, 2 friends | 48 → 61 | 85 → 74.5 | 73 → 75 |
| 3 foes, 3 friends | 70.5 → 77.5 | 92.5 → 88.5 | 83 → 88.5 |
| 1 foe, 2 friends | 98 → 100 | 100 → 100 | 100 → 100 |

## Pacing (seconds, 12 seeds × 2 orders, means)
| Step | Before | Now |
|---|---|---|
| Wait at the start | 81.4 | **0.2** |
| Getting the egg back | 29.8 | 15.0 |
| Raider mound | 115.0 | 123.2 |
| Approaching the herd | 46.7 | 8.6 |
| Reeds, walks included | 98.1 | **36.0** |
| Song | 3.2 | **12.6** |
| Making room, joining | 3.5 | 1.2 |
| Growing | 13.9 | 13.8 |
| **Total, one task after another** | **391.7** | **210.6** |

By order: friend first 391.7 → 208.9, nest first 391.8 → 212.2. (`goals_test`: a bot that does what the card says.)
Mound broken: 24 of 24 before, 24 of 24 now. Runs with a death: 2 of 24 before, **4 of 24 now**. All four went on and finished.

Loop bot (`first_loop_e2e`, eats and rests too), minutes from the start:

| | Friend first, before → now | Nest first, before → now |
|---|---|---|
| Raid leaves | 1.36 → 0.0 | 1.36 → 0.0 |
| Egg back | 1.85 → 0.26 | 1.85 → 0.26 |
| First friend | 3.64 → 1.29 | 5.30 → 2.91 |
| Mound broken | 6.00 → 3.72 | 3.77 → 2.28 |
| Second friend | 8.55 → 4.36 | 7.01 → 2.99 |
| First growth | 10.58 → 6.47 | 9.04 → 5.01 |
| Deaths | 0 → 0 | 0 → 0 |
| Siblings lost at the mound, per run | 0.25 → 0.25 | 0.17 → 0.50 |

The prologue is **shorter**. The bot never hesitates; a person takes longer.

### The loop test's pacing limits are obsolete. They are NOT edited; proposal:
| Check | Limit today (ticks) | Seen now | Proposed |
|---|---|---|---|
| first raid fight | 600–1200 | 120 | 50–300 |
| first friend | 1800–3600 | 741–1918 | 600–2400 |
| recruit | 3000–4800 | 1689–3005 | 1500–3600 |
| evolve | 5400–7200 | 2920–5213 | 2700–5400 |

These limits are the only checks that fail in the 24 runs.

## Goldens re-recorded
| What | Old → new | Cause |
|---|---|---|
| world-1, world-42, world-debug-42 finals | bfbadf352253e1de → e82f39262375d6cc; aded64037b81b3d1 → 514b13d06fd47897; a8144fe4212ddf31 → 7385ba4c4f3b225d | R6 only (proved with an R6-only library). world-987654321: same final |
| test_nest t1 fuzz (seeds 1, 7, 42) | in the R6 commit | R6 |
| Creature scenarios (11 files) | snapshot 26 → 27, stage 10 → 11 | layout; `after_first_loop` also R1, R2, R4, R5: a7c2e0e4eed4e091 → 372f769672f3c0ce |
| First-quest e2e | tick 8371 `70589d78ff8dd7a9` → tick 4182 `b90c926938b0b4c9` | It starts from `after_first_loop` (R1 to R6) |

## Test expectations changed
- `first_steps_test`: the start is one step (walk); `look` may be skipped when the view was turned unasked; zoom, slow walk and goal steps gone.
- `goals_test`, `first_quest_e2e`, `first_loop_e2e`: the bots walk to a far reed, sing two phrases in Befriend, forget Alt until warned (the `meet` run).
- `first_loop_e2e`: closes the end card before it saves `after_first_loop` (it saved the finished prologue).
- `social_any_test`: a creature behind the verb bar is not clickable.

## Suites
| Suite | Result |
|---|---|
| godot-test | pass, 4876 checks |
| godot-first-steps-test | pass, 6 runs |
| godot-goals-test | pass, 7 runs |
| godot-first-quest-e2e | pass, both runs the same hash |
| godot-social-any-test | pass, 183 checks |
| godot-play, actions, studio, nest-edit, save-fixes, alpha-release, first-loop-valley-check | pass |
| devtools | pass with a longer time limit; the target's own 600 s ran out on the loaded machine, with no failure |
| godot-social-test | 1 failure, the same as the base |
| godot-ui-test | 1 failure, the same as the base |
| godot-verb-target-test | 4 failures, the same as the base |
| first-loop e2e (24 runs) | only the obsolete pacing limits fail |
| creature, camera | not run (known red, not touched) |

`make -k test`: pass, `bot_reach` 199552 checks, 0 failures. `make proof`: pass (no dead end in 1.9 million states with the herd harmed; the old rules still fail as they must).

## Known, not fixed here
- The "task done" line covers the second friend's notes for a moment, because the second friend now sings 5 s after the first. The card still shows the keys. For the text agent.
- More runs die once at the mound (4 of 24, was 2) and nest-first loses more siblings there (0.5 a run, was 0.17). Few runs, so it may be chance. The rested fight table did not move.
- The leader stands inside the drawn herd nest (art).
- Health has the same cap as stamina had, and wild creatures do not regain stamina outside fights. Not touched.
- Click-walk cannot leave a pocket at (-11.5, -21) on seed 1. Older than this branch.

## Not verified
Real GPU, a person playing, sound of the missed note (another agent's), any island but the prologue valley for R1 to R5.

## Questions for the owner
1. The last egg cannot be lost until the mound breaks. Right?
2. The prologue is shorter. Keep it, or make it longer?
3. Two phrases per friend: enough?
4. New pacing limits as in the table?
