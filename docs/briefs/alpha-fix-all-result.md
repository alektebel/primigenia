# alpha-fix-all: result (integration of the alpha fixes)

Branch `game/alpha-fix-all` (worktree `/home/diego/Desarrollo/cpore-wt/alpha-fix-all`). Not merged into main, not pushed.

## Handoff (kept current)
- Everything is committed on `game/alpha-fix-all`; all suites below were run on the final tree. Nothing is running. Nothing waits on the owner except the merge decision and the two EV-1 game findings.
- Build products (`build/`, `godot/bin/`) are ignored. Never commit `godot/scenarios/creature/after_first_loop.*`, `feedback/`.

## What was merged
- `game/alpha-fix-editor` (ALPHA-3 B), then `look/alpha-fix-night` (ALPHA-3 C). Quest branch (A) was already in.
- Conflict, only `godot/game/stage/first_quest.gd` `_refresh`: kept both. The hint is `_with_dna(s.hint)` (editor: the core's `social.first_growth_dna`); for the `egg_back` step the hint is then replaced by `egg_hint_<phase>` (quest); then the `dna_gap` line `quest_dna_missing` is appended when the step needs DNA.

## EV-1 brought in line
- `tools/proof/prologue_model.py`: `NEED` is parsed from `CP_STAGE_FIRST_GROWTH_DNA` in `core/include/cpore/world.h` (60), not typed. `tools/proof/proof_run.py` checks the model at the core's value and at the old 100 (stricter regression). `tests/test_prologue_tie.c` uses `CP_STAGE_FIRST_GROWTH_DNA` (it had `100`); the tie-in bisection now finds 60. `make proof` passes.
- `make eval-dna` reads the need from the core by bisection (`prologue_threshold.gd`), no change needed; it now sees 60.
- `tools/eval/notes_rules.json`: note 155114 is a new rule type `godot-suite` (runs `run_m0_tests.gd -- only=test_paint_forest`, passes on "0 failures"); `eval_notes.py` got the runner. Result: PASS (47 checks, 0 failures), no longer skipped.
- Note 154752 (refusal in words): re-evaluated on the merged tree: PASS. On the note's saved creature the core now answers 0 (the owner had 63 DNA, the need is 60), so there is no refusal at all; the rule also checks `studio.gd`: no refusal text prints a code. Below the need the player sees the words from `_nest_refusal_text` ("llevas N de 60 ADN"); this is covered by `nest_edit_test.gd`, not by the note rule. No line shows a number code to the player (console prints do not count).

## Item 3: `Scenario.state_is_old` on a save made by the same build
Answer: YES, it was wrong, a release blocker. Probe on a fresh `CporeWorld.snapshot()`: `layout()` is a 16-digit hex String (`b17482e22e7b1122`); `int()` of it is `174822271122`, never equal to the u64 in the header, so `state_is_old` returned true for every save made by the current build (Continue would always say "This save is from an older version"). The old unit test hid it: it built its "current" header with the same `int(layout())`.
- Fix (`godot/devtools/scenario.gd`): compare the header's u64 as a `%08x%08x` hex string with `str(layout())`.
- Check (`godot/game/tests/alpha_release_test.gd`): the "current" header is built correctly, plus a real snapshot is not old, and a flipped fingerprint bit is old. Before the fix: 32 checks, 2 failures; after: 32 checks, 0 failures.
- Not verified: the owner's 24 note states in the real Continue screen.

## Suites
| suite | result |
|---|---|
| `make -k test` | 98178 checks 0 failed (C suites) + 973122 checks 0 failures (another suite); the only failure is `routes_test` at `tests/test_routes.c:79` (accepted). Run alone, about 15 min. |
| `make godot-test` | 4616 checks, 0 failures (first run, no timing failures) |
| `make godot-first-quest-e2e` | 27 checks, 0 failures |
| `make godot-play-test` | 251 checks, 0 failures |
| `make godot-alpha-release-test` | 32 checks, 0 failures (2 new checks; 2 failures before the item 3 fix) |
| `make godot-nest-edit-test` | 20 checks, 0 failures |
| `make godot-devtools-test` | 4339 checks, 0 failures |
| `make proof` | PASS (need 60 and old 100; 31 tie checks, 0 failed; quest tie 48 cases, 0 failures) |
| `make eval-dna` | PASS: need 60 read from the core; weakest player at the body change 130 DNA, margin +70 |
| `make eval-clumsy` | FAIL as expected, 8 of 160 runs: never-dash seeds 1, 2, 5, 7, 10, 12, 13 (lineage lost) and wrong-targets seed 1 (grazers-gone). The set is identical to EV-1's (same seeds). |
| `make eval-notes` | OK: 4 pass, 0 fail, 0 skipped |
| `python3 tools/decisions/check.py check` | OK: 242 decisions, 843 rules, 0 stale citations (651 warnings, partly-replaced rules) |

## Still failing / not verified
- `routes_test` line 79 (accepted); `eval-clumsy` findings above (game decisions, not patched).
- Not run here: `nest_family_test` (6 failures on base per part B), `first_loop_e2e` pacing checks, `make godot-studio-test`, `test_stats_tile` (3 failures on untouched code, per part B). Not verified visually: night light, bush placement, editor eyes (software GL, no screenshots taken here).
- `after_first_loop.*` was not regenerated in the tree (git status clean of it).
- The 24 owner note states were not loaded through the Continue screen after the `state_is_old` fix.
