# DR-2 plan: proving that rules hold in the game

**Tracker test:** DR-2, which follows DR-1. **Pillar:** none (process). This is a plan only: nothing here is built yet.

**Baseline (register of 2026-12-06):** 686 rules, 651 of them active. Of the 558 active `number` and `behaviour` rules, 62 have a test (11 %), 11 have an owner check, and 485 have nothing. DR-2 raises the number of rules with a test, and shows that each of those tests really guards its rule.

## 1. Where proofs run
A new target `make decisions-proof` runs the number proof and the behaviour index. A second target `make decisions-mutate` runs the guard proof. Neither joins `make test`. Both run with `nice -n 10` and `timeout`, Godot headless with `--audio-driver Dummy`, and software GL when anything renders. When to run them: before merging a branch whose diff touches a rule's `source` (the `impact` list says which rules), and once a week on main.

## 2. Numbers: one generated test
`tools/decisions/prove_numbers.py` (Python standard library only) reads the register. It needs one optional field per value, `check.bind`, which adds to the schema without changing any existing field:

```json
"values": {"dig_soft_s": 2, "dig_hard_s": 3.5, "dig_rock_s": 5},
"check": {"type": "test", "ref": "tests/test_first_quest.c",
          "bind": {"dig_soft_s": "c:core/include/cpore/world.h:CP_DIG_TICKS/10",
                   "dig_hard_s": "c:core/include/cpore/world.h:CP_DIG_TICKS_HARD/10",
                   "dig_rock_s": "c:core/include/cpore/world.h:CP_DIG_TICKS_ROCK/10"}}
```

Three kinds of binding:
- `c:<header>:<SYMBOL>[<op><k>]`: a `#define` parsed with a regex (numbers and `f` suffixes only). An optional `/k` or `*k` converts units, for example ticks to seconds at 10 Hz. Example: `CP_STAGE_DAY_TICKS 12000` /10/60 gives the 20 min day of A27.5. If a symbol is an expression, the script compiles a one-line C probe against `libcpore` (`cc -I core/include probe.c`).
- `json:<file>:<path>`: a field in data, such as `godot/game/data/quests/first.json:tasks[2].dna` for A38.1's 5 DNA dig, `godot/actions/data/*.json` for move timings, or `godot/game/data/*.json` for species.
- `run:<cmd>:<key>`: a headless measurement printed as `key=value`, such as `build/speeds_test --print` for walk, run and sprint speeds (A164.3), or `build/world_cli` for a seed's nest distances (A158.4). Each measuring tool needs a `--print` flag, a small change made in the DR-2 build branch.

Comparison: a plain number must be equal. `~x` must be within ±10 %. A range `a-b` must contain the value, or match both ends when two symbols are bound. A failure prints the rule id, the register's value, the game's value and the binding.

**The first run will fail on purpose in three places**, because DESIGN is older than the code: A174.4 (spit 11 m against `CB_SPIT_RANGE` 18), A166.2 (`jog_k` 1.87 against `CP_STAGE_GAME_K` 2.16), and A108.1 against a pack cap that A185 may change. Each failure becomes a DESIGN entry or a code fix. This is the tool doing its job.

## 3. Behaviour: an existing suite names the assertion
A behaviour rule gets `check.type: test` only when an assertion message contains the rule id, for example `"A156.3: both nests 60-90 m (seed 7)"`. The checker can then grep for the id instead of trusting a note. Existing citations use the decision id only (`A54`). The DR-2 build branch rewrites the cited ones to the rule id, one suite at a time.

| Suite (target) | Carries | Examples |
|---|---|---|
| C unit tests (`make test`: `test_combat`, `test_pack`, `test_faceoff`, `test_run_fall`, `test_first_quest`, `test_steer`, `test_speeds`, `test_song`, `test_nest`, `test_flee`) | Combat rules, movement law, pack, dig, grip, song | A65.2, A72.2, A59.1, A164.4, A136.1 |
| Fight matrix (`make fight-matrix-test`, `build/fight_matrix --seeds 12`) | Win-rate and difficulty rules, measured across seeds | A188.2 (45-50 % alone, 75 % with a friend), A194.1 tiers, A153.1, A196.4 escape ≥ 70 % |
| Combat grid (`make combat-grid-test`) | Damage types and role edges | A203.2 multipliers (after CR-4), A124.2 venom levels |
| Routes (`make routes-test`, seeds 1/7/42) | Reachability and the world layout | A154.5 bot paths cover the island, A195.5 every gate has 2 keys, A199.3 islet keys |
| Loop bot and score (`make godot-loop-test`, `tools/loop/score.py`) | Pacing | A156.10 (first fight 1-2 min, first friend ~5, evolution 10-12), A205.5, A167.3 |
| First-loop e2e (`godot/game/tests/first_loop_e2e.gd`, `test_first_loop.gd`) | The prologue's order and counts | A156.3, A174.3, A159.2 (the egg is never destroyed), A204.1 (the no-fight way past) |
| Godot UI and camera tests (`godot/tests/ui_test.gd`, `test_camera.gd`, `editor_exit_test.gd`) | HUD and editor behaviour | A142.1, A143.1, A54.1, A73.3 |

Pacing and win-rate rules are statistics. Their assertion gives the seeds and the band, and they run in `decisions-proof`, not on every commit.

## 4. Taste: the owner's tracker test
A taste rule is proven by a tracker test that the owner marks Passed, with evidence in `docs/evidence/<area>/`. The register stores `check.type: owner` and a `note` of `tracker AL-2 passed 2026-11-27`. A taste rule whose source changes after that date goes back to "to re-confirm" in COVERAGE.md. It is never failed automatically.

## 5. Proof that the test guards the rule (mutation)
For each number rule that has a binding and a `check.ref`, `tools/decisions/mutate.py` does the following:
1. Makes a throwaway copy with `git worktree add --detach /tmp/dr-mut-<rule>`. The real tree is never touched.
2. Moves the bound value outside its tolerance: ×1.5, or +1 for small integers, or past the end of a range.
3. Builds only the named test's target and runs it under `timeout`.
4. Requires the test to **fail**. A test that still passes is reported as "does not guard A54.6", and the rule's `check.type` drops to `none` until the test is fixed.
5. Removes the worktree.

**Cost:** a C test is about 5-30 s to rebuild plus run. A Godot headless test is 60-300 s (the current timeouts). The first 20 rules (below) take about 15 min on C and about 25 min with the Godot ones, so `decisions-mutate` runs weekly or by hand, never per commit. Behaviour rules get no automatic mutation. Their guard check is a review question: does the assertion fail if the behaviour is removed?

## 6. The first 20 rules to prove
These are chosen because the value is readable today, a test already exists, and the rule matters to the alpha loop.

| # | Rule | Value source | Test |
|---|---|---|---|
| 1 | A54.6 dig 2 / 3.5 / 5 s | `CP_DIG_TICKS*` | tests/test_first_quest.c |
| 2 | A38.8 dig stamina 12 | `CP_DIG_STAMINA` | tests/test_first_quest.c |
| 3 | A31.6 fall cap 60 % | `CP_FALL_CAP_PERMILLE` | tests/test_run_fall.c |
| 4 | A66.1 plain grip 51.6° | steer.c constant | tests/test_run_fall.c |
| 5 | A66.2 claws +10, suckers 75-80 | steer.c table | tests/test_run_fall.c |
| 6 | A21.3 4 loadout slots | `CB_LOADOUT_SLOTS` | tests/test_combat.c |
| 7 | A108.1 3 friends | `CP_PACK_MAX` | tests/test_pack.c |
| 8 | A174.3 3 allies on evolve | first-loop family data | godot/game/tests/test_first_loop.gd |
| 9 | A174.4 spit reach | `CB_SPIT_RANGE` | tests/test_combat.c (expected to fail first: see §2) |
| 10 | A164.3 walk / run / sprint 2 / 6 / 9 | `run: build/speeds_test --print` | tests/test_speeds.c |
| 11 | A39.3 Froude scaling | `walk_fr`, `CP_STAGE_GAME_K` | tests/test_speeds.c |
| 12 | A54.8 run Froude 2.2 | `motion.sprint_k` default | godot/game/tests/feel_test.gd |
| 13 | A71.1 bite 3/1/2 ticks | combat move table | tests/test_combat.c |
| 14 | A71.3 galloping peck 3/3/3, 14 dmg, 6 s | combat move table | tests/test_combat.c |
| 15 | A188.1 Garfio health ×1.257 | `godot/game/data/garfio-combat.json` or the C species table | tests/test_pack.c |
| 16 | A188.2 Garfio win rates | fight matrix scenario | build/fight_matrix |
| 17 | A156.3 / A158.4 nests 60-90 m | `run: world_cli` per seed | godot/game/tests/test_first_loop.gd |
| 18 | A38.1 quest DNA 10/10/5/20/25 | `json: quests/first.json` | tests/test_first_quest.c |
| 19 | A27.5 day of 20 min | `CP_STAGE_DAY_TICKS`/600 | (new assertion in test_world.c) |
| 20 | A25.4 three eggs at the start | world.h | tests/test_parts_nest.c |

## 7. Gameplay numbers with no readable source today
These rules fix a number that no C symbol or data field holds yet. They stay `check: none` until their feature is built, and the build brief must name the symbol.
- Not built yet: A84 (fauces), A85.2 (cryo), A87.1 (legendary calorie burn), A89.1-2 (oil), A121.4 (snapjaw), A124.2 (venom), A183.1 (Ojal pores), A186.1 (army caps), A196.2 (giant entrance), A198.1 (100 m ecology radius), A203.1-2 (multi-foe and damage types, on unmerged branches), A204.2 (30 species to the ending), A205.1 (stage budgets), A207.2 (DNA table, plan/gl0-curve only), A208.5 (herd of up to 5), A210.1-5 (social organs).
- Design-time targets measured only by bots: A156.10, A167.3, A200.1-2 and A203.4 (play hours), A194.2 (fight mix).
- In code but not cited, so not yet bindable without a search: A27.4 shard DNA (`CP_STAGE_SHARDS` holds only the count), A137.1 kin 2-4, A153.3 the 390 kg thrower, A170.2 the giant's +50 DNA, A82.2 species tiers.

## 8. Order of work (one branch, Sonnet)
1. Add `check.bind` to the checker's schema check (optional field).
2. Write `prove_numbers.py` with the three binding kinds, and bind rules 1-20.
3. Rewrite the cited assertions of rules 1-20 to carry the rule id.
4. Write `mutate.py`, and run it on rules 1-20.
5. Write the result note: which rules passed, which failed, which tests do not guard their rule.

**Numbers that prove DR-2:** 20 number rules bound and passing, or failing with a written reason. All 20 mutations make their test fail, or the test is listed as a gap. COVERAGE.md shows the new share of `number` and `behaviour` rules with a test, against the 11 % baseline.
