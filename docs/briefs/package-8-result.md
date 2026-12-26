# Package 8 (candidate 6): result

Branch `integration/alpha-candidate-6`, worktree `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5`. Brief: `package-8.md`. Nothing pushed, nothing handed out.

## State (2026-12-26, 01:05): continue from here

**In and tested**
- 1 save-resume, 2 alpha-shell, 3 start-galaxy, 4 combat pass (e363d29c).
- 5 creator limits 81c6fcbc (+ 6fe9f696, 70e09780, b3bd4e56). Golden then: 3431 b26a2921e0b2df2c.
- 6 second combat pass b1e50b28 (+ 17f5092c, c38893f8, 28ea0df3): whole queue done. Golden 3136 1a1596cce38fdeb5. Reds: `alone_guards` (3 lines) and camera 1 (0.813 m), both known. Saves 20 of 21: `pack_full` was the test's own rounding (8.5 in the file, 8 against 9 when compared); fixed in f6c7303c, rerun in merge 7's queue.
- 6bd411c2 combat test commit f71d5b4c (tests only): the full C run ends with `exit 0`; its new test 466 give-ups, 0 later hits. `fight_edge.gd` runs in merge 7's queue.

**In, not tested (or only partly)**
- 7 cinematics f6c7303c. Passed on this tree: `cine_play_test.gd` seed 1 `mode=play` (50 checks) and `mode=esc` (40 checks), before the last small edits (bench switch, test files). Checked: 0 of 18 unusable versions of the licence files in the tree (`build/licence.sh <tree>`); giant's head equal to the branch's picture; walking raiders the same before and after (`docs/evidence/alpha-candidate-6/`).
  Known, older than this merge: the thief's mouth goes up to 0.235 m into a steep bank by the nest in 6 of 396 ticks.
  Not run on it: `make godot-cine-test`, golden, saves, creature/action/studio suites, everything else.

**Running when this was written**
- `build/m7.sh` (pid in `build/pids/m7`): copies the committed tree to `build/c6`, then golden x2, `fight_edge`, `cine_film` check on seeds 1/7/42, the suites in `build/st-m7/summary.txt` (from `godot-cine-test`), the 21 save cases. Ends with `m7 done` in `build/m7.out`.

**Left**
1. Read merge 7's queue; fix what is red.
2. Once, at the end: `CP_STAGE_VERSION` 11 to 12; final golden and every stored scenario in one commit; the full suite list of the brief with `make proof`, `alpha` of `combat_pass_test`, `mound_blows_test` and the four suites with old reds (ui 1, verb-target 4, social 1, heights 2; camera 1).
3. 100 bot runs of the whole alpha, the creator bot, save/quit/resume per task, 15 min of memory with an evolve.
4. `df -h /` (stop under 10 GB), then `tools/ship/build.sh`: Linux and Windows, paths and sha256 here. The Windows package has never been run anywhere. With over 15 GB free, one smoke test under wine with `WINEPREFIX` inside `build/`.

Known reds: `alone_guards` (combat pass, 3 lines) and the old ones named above.
