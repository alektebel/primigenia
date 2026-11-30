# FL3 result: the raider raid

Implemented in `sim/first-loop-3`, on the supplied main + CR-1 base. Work is **uncommitted**, as requested. `docs/STATUS.md` is untouched. Tracker FL3 still needs the owner's playtest and Passed mark; no merge or push was performed.

## Behavior

- HOME + raider worlds draw one departure deadline in ticks 700–1000 from the nest RNG. A living scout uses the existing stage planner and steering to steal one egg within 3 m, protecting the final egg, then returns home.
- Any combat hit on the carrier drops the egg at the hit body's position. The reserved egg target is **3300**; the standard FL4 reed stays **3301**. EAT returns the egg in reach, once. Eggs deposited at the raider mound remain in `eggs_held` and FL2's break returns them.
- After the first departure, grazer sorties start every 2400 ticks. Two living scouts, with guard fallback, chase the herd using the planner. The herd scatters inside 20 m; raid damage cannot reduce a grazer below 70% full HP or heal an already more injured grazer. A sortie has a 600-tick starting limit, then survivors return home. Breaking the mound stops raids.
- Raid parties enter **CR-1's roster together at combat tick zero**. `CP_FOE_NEST_CAP` is now **4** and `CP_FOE_TERRITORIAL_HP` **0.25**, restoring the CR-1 plan's starting rules.
- A victory against raiders within 30 m of the grazer nest sets FL4's help flag. `fl3_consume_grazer_help` consumes it once when the herd settles, completes the current beat, and clears an obsolete call. Defeated raiding parties abandon their sortie so routed survivors cannot resume chasing the herd.
- Raiders use the existing face-off-3 `sidestep_first` option. Fixed a revealed bug: a greedy bot could change its advertised lunge into a bite as the target closed. It now remembers the chosen lunge through the lateral dodge, three-tick hold and approach. The option remains off for ordinary bots. Godot feeds the hold into its existing head-down stalk cue, renders a dropped egg, handles click/EAT pickup, and announces event 35 moves 0–4.

**Formats:** event **35**, snapshot **22**, stage version **7**. No layout or version bump. Reserved nest fields and the existing bot `spam_move` / `side_st` fields hold the new state; hashes and snapshots already include them.

## Spawn tuning and balance

Only first-loop raider spawn profiles changed, via `cp_stage_raider_profile`, exported to Godot's species metadata. Global species and combat move constants are unchanged. HP is scout **45**, guard **81**, leader **90** (previously 45/100/160); radii remain **42/60/84 cm**. Their charge level is **5**, a starting value checked by this table.

`tests/test_nest.c` loads the shipped `e_first.json` genome: mouth 2, carnivore, radius 64 cm, adult HP 100. It runs seeds **1–200** through the real stage roster, tokens and delayed family joins. Two siblings are used for the brief's balance population; A174's three siblings remain at hatch in the actual game and e2e. The three-defender row is **two guards and the leader**. Family IDs stay identical in the paired runs with/without the grazer.

Player policy covers the pack for 20 combat ticks, then bites every five ticks and rests below cost. The dodge policy stops committing attacks during a tell and uses the existing counter policy's contact-time dodge; it reads no future RNG. These are measured starting values, not a claim about every human policy or seed.

| Fight | Wins | Required | Mean siblings killed |
|---|---:|---:|---:|
| Player + 2 siblings vs scout | 100% | >=98% | 0 |
| Player + 2 siblings vs guard | 100% | >=85% | 0 |
| Player + 2 siblings vs 3 defenders | 65% | 50–75% | 0.110 |
| Same + 1 grazer friend | 70.5% | >=70% | 0.100 |
| Player alone vs guard, no dodge | 50.5% | 40–60% | — |
| Player alone vs guard, dodge policy | 68.5% | >=10 points improvement | — |

Dodge improvement: **18 percentage points**. All bands and the <=0.7 mean sibling-loss target are assertions, not just printed numbers.

## Validation

C tests were added first; the initial run failed on the missing raid-hit hook. The committed-tell regression also failed before the bot fix. Coverage includes 50-seed timing/repeatability, protected last egg, theft/drop/pickup/home/break custody, mid-raid snapshot replay, an actual combat hit, repeated grazer raids and their HP floor, moving herd scatter, tick-zero party joins, the real victory/help hook and one-shot consumption, plus the balance assertions.

- `make nest-test`: passed on the final C code.
- Existing face-off test: 1000 fights with the option; **198/198 engage moves** had a lateral dodge and >=3-tick hold. Ordinary-option-off scan unchanged: 130638 orders, 332 engage moves, none preceded by a tell. Full face-off suite passed **218103 checks**.
- `make -o senses-test -k test`: completed. All native suites, world replay goldens, five 10000-tick combat goldens and route fixture generation passed. The only failure is the accepted seed-7 shard-coordinate assertion at `tests/test_routes.c:79` (shard-2 fixture); seeds 1 and 42 each reached 294/294 routes with identical trajectory replays.
- `make GODOT_CPP=/tmp/fl3-godot-cpp GODOT="godot --rendering-driver opengl3" godot-test`: **3095 checks, 0 failures**.
- `make -o godot GODOT="godot --rendering-driver opengl3" godot-first-loop-e2e` after building the final extension: **44 checks, 0 failures on each seed 1/7/42**. No debug operations; all original grazers alive; replay hashes identical. The build was skipped only for this invocation because the preceding Godot gate had already built the same final C/extension code.

| Seed | Raid departure | First fight | Egg returned | Mound broken | Siblings killed | Dodge input orders | Final/replay hash |
|---|---:|---:|---:|---:|---:|---:|---|
| 1 | 837 | 997 | 1104 | 3547 | 0 | 54 | `5947482c19e68eb8` |
| 7 | 949 | 1077 | 1127 | 4252 | 0 | 42 | `3939e8a75bdd6d04` |
| 42 | 940 | 1112 | 1205 | 3422 | 1 | 24 | `6ae7975d319c5319` |

All three final runs had **zero player deaths**. The C balance target concerns the mean sibling loss, not an individual seed's guaranteed survival. E2e logs are `/tmp/fl3-e2e-pass.log`, Godot `/tmp/fl3-godot-pass.log`, native gate `/tmp/fl3-gates-final.log`; these are local diagnostic files, not committed artifacts.

Sandbox accommodations: the shared `godot-cpp` tree is read-only, so the existing 50 MB dependency was copied to `/tmp/fl3-godot-cpp`; no installation. Godot uses isolated XDG config/data/cache directories under `/tmp/fl3-xdg`, software GL, headless mode, `--audio-driver Dummy`, `nice -n 10` and `timeout`. The 32-bit senses run produced an empty hash in this sandbox; the permitted `make -o senses-test test` fallback is used (with `-k` to collect remaining prerequisite failures).

## Determinism and handoff

No golden files were regenerated. The three legacy no-nest fuzz worlds retain exact pre-FL3 final / accumulated 10000-tick hashes:

| Seed | Final | Accumulated |
|---|---|---|
| 1 | `008a20a6a2ea1a09` | `d2e34deadd9f0e77` |
| 7 | `a571d9df0e54dcf9` | `e6efa8d60192e172` |
| 42 | `7d4bd97b06ea5eaf` | `485815fc34f78481` |

Intended state/hash differences are the authored first-loop raid schedule (including its nest-RNG draw before FL4 reed placement), raider profiles/tells, eggs, help and grazer raids, and CR-1's nest cap / grouped territorial leave threshold. Every e2e replays player input from its initial snapshot and checks the final hash.

Main advanced during this session by three documentation-only commits through `620519bc` (A205 / growth-loop plan / STATUS). They are not merged into this uncommitted branch: the committing agent should commit these edits and merge main before review. No upstream STATUS changes were applied here.

## Captured test-agent failure and recovery

The first tuned end-to-end pass exposed a **harness policy failure** on seed 7: the mound remained at 286.8 HP after 6055 ticks, with no deaths and no sibling losses. The raid, egg return and replay checks passed. This was not treated as an accepted failure or fixed by loosening a gate.

A bounded `capture-long-fight` option saved the exact world, terrain and observation under `/tmp/fl3-stall.*` at tick 3184. It showed player HP **19.538**, stamina **0.7**, a surviving leader at **3.962 HP**, and a standing FLEE order. The old harness unconditionally overrode attacks with FLEE below 25 HP; doing nothing while exhausted sent CONTINUE, which preserved the flee and its stamina drain. Replaying that snapshot with CONTINUE reproduced the loop for 1500 ticks. Explicit WAIT followed by a bite ended it in **21 ticks**.

Contained recovery: `fight_verb` explicitly waits below the existing stamina threshold, finishes a foe below half the public level-one bite damage (a conservative one-bite margin), and keeps the existing escape policy against a stronger foe. Three Godot assertions cover those choices. No combat constants, spawn profiles, pacing bounds, mound HP, replay checks or success conditions were changed to make this pass. The snapshot capture remains opt-in for future diagnosis. Final gates below exercise the corrected policy.

The debug workflow prevented further speculative tuning and repeated full runs without evidence. Owner follow-up remains the visual tracker FL3 test; the automation is evidence, not owner approval.

The first rest-policy recovery cleared seed 7, but seed 42 still suffered a genuine lineage loss; that failure was retained. The harness now keys termination off C's `parts.lost` flag rather than an animation pause, and also performs the brief's dodge behavior: reserve its action during a visible raider hold, estimate charge contact from observed positions/radii and the public move table, and send an ordinary forward dodge in its active window. Imminent off-lock charges take priority over another raider's hold. This is test-agent policy only, with ordinary logged game inputs; C combat and the population-table profiles remain unchanged. Unit assertions cover the lost flag, charge timing and off-lock priority.

## Final review

- Build / C linkage: passed; GDScript `--check-only`: passed.
- Native checks and deterministic goldens: passed, with only the explicitly accepted routes failure and permitted 32-bit senses exception above.
- `git diff --check`: passed. No secrets, external endpoints or outbound actions were added; changes are limited to raid logic, its existing combat option, presentation, tests and this result brief.
- `test_nest` rebuilt with GCC `-O0 --coverage` passes, including the same legacy hashes and balance assertions. Gcov coverage of **added executable C lines** is **129/137 (94.2%)**: stage_nest 100/101, stage_world 25/32, combat_bots 4/4. This is changed-line coverage, not whole-project coverage. Instrumentation and JSON reports are isolated in `/tmp/fl3-coverage`; no build flags were changed in the project.
- Owner tracker confirmation and the committing agent's main merge remain required before merge approval.
