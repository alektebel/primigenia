# Brief: bring first-loop-5 up to date with main

Branch `sim/first-loop-5`, worktree `/home/diego/Desarrollo/cpore-wt/first-loop-5`. Owner un-parked it on 2026-12-09 (A227: the alpha needs a goal; the quest bar and the raid live only here). Tracker tests: the First loop ones (FL3 raid, FL5 quest bar), and SHIP-3.
This branch contains `sim/first-loop-3` and `sim/cr1-multifight`. It is 111 commits behind main `claude/v0.1-restore`, with 26 conflicted files, among them `core/src/stage_world.c`, `core/include/cpore/world.h`, `tests/test_pack.c` and the scenario snapshots.

## Do
1. Read `docs/briefs/first-loop-5-result.md`, `docs/STATUS.md` ("Next free ids", "Session gotchas") and AGENTS.md ("Determinism").
2. `git merge claude/v0.1-restore`. Resolve every conflict keeping both sides' behaviour:
   - main added since the split: species-id snapshot 23, the open-world song duel (`game/song-world`), movement-eval and its protected files, rule cards and beat cards in the arena, `make ship`, the `--ship-check` hook, decision tooling.
   - this branch added: CR-1 multi-fighter roster (snapshot 22), the raid (event 35), help hook, quest bar, call glyphs, raid ping, CP_STAGE_VERSION 7.
   - **Snapshot numbers:** main owns 23. This branch's 22 (CR-1 roster) stays 22 if main never used 22; the combined format becomes the next free number, **24**, if a single struct now carries both changes. Snapshots are exact-version POD, no migration: regenerate every scenario snapshot and golden with the repo's own tools, never hand-edit them. CP_STAGE_VERSION: one number above both sides. Say in the report which numbers you ended on; I update STATUS.
   - For `docs/DESIGN.md`, `docs/decisions/*`, `docs/STATUS.md`, `docs/plans/alpha.md` take main's side.
   - Files in `tools/loco/eval_protected.txt` take main's side untouched.
3. If a conflict in `core/` is not clear after reading both sides' commits, stop on that file and report the two readings; do not guess in the sim.
4. `make godot` and the C build; then run and paste count lines: `make test` (known: only the seed-7 routes assertion `tests/test_routes.c:79` fails), `make godot-test`, `make godot-devtools-test`, `make godot-play-test`, the six grey-box first-loop routes this branch's result note names, `python3 tools/decisions/check.py check` (last line), `python3 tools/loco/eval_gate.py --quick`.
   - The gate compares with main's baseline. CR-1 changes fights, so fight courses may differ. Report the verdict and the newly-broken list; do not accept a baseline and do not change the eval.
   - Balance bands asserted by FL3 (raid) and by main's pack tests: paste the numbers. Do not loosen an assertion to make it pass; report it.
5. One still of the prologue with the quest bar visible, and one of the raid ping (software GL, JPG, `docs/evidence/first-loop/update/`). Look at them and say what you see.
6. `docs/briefs/first-loop-5-update-result.md`: conflicts and how each was resolved (one line per file), the snapshot and version numbers, every count, what changed in behaviour, what is unverified. Commit; clean tree. Do not merge into main.

A second merge of main will follow when `combat/bite-beat-1` lands there (foe wind-up 600 ms, foe bite x1.55, both knobs in `core/include/cpore/combat.h`): note in the report which of this branch's balance tests you expect that to move.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`. Others are using this machine: kill only processes you started, by recorded pid; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Never bare `git stash`. Commit work in progress before stopping (a merge in progress: finish or `git merge --abort` and say so). Work only in this worktree.
