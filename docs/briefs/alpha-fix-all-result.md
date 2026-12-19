# alpha-fix-all: result (integration of the alpha fixes)

Branch `game/alpha-fix-all` (worktree `/home/diego/Desarrollo/cpore-wt/alpha-fix-all`). Not merged into main, not pushed.

## Handoff (kept current)
- Merges and fixes are committed. The suite table below is being filled by `/tmp/.../rest.sh` (a background chain); if the table says "pending", rerun that row alone.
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
PENDING
