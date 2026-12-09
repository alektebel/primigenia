# Brief: movement-eval fight courses follow the foe, and the gate's print crash

Branch `tools/eval-fight-courses`, worktree `/home/diego/Desarrollo/cpore-wt/eval-fight-courses`, cut from `combat/bite-beat-1` (60f4e10d). It merges after that branch.
Pillar: the fight loop must be readable (A219, A222). Tracker test: **M7.2** (the gate tells a real regression from noise) and **BITE-1**.
This is an **eval change** (A216): it edits protected files on purpose. Run the gate with `--eval-change`.

## Why
The foe's bite wind-up went from 3 to 6 ticks (A222) and its bite hits x1.55. The quick gate now fails on five fight cases. The diagnosis (`docs/briefs/bite-windup-length-result.md`, section "Movement-eval gate: the failure settled") shows none is a worse movement: the scripted fights press by tick number and no longer line up with the foe. A ruler that fails for that reason hides real regressions.

## Do
1. `godot/devtools/zoo/motion_courses.gd`
   - `fight_dodge`: replace each fixed `{"k":"dodge","ticks":14}` by one dodge per foe wind-up: wait for the foe's wind-up phase, press 2 to 3 ticks after its first tick, one press. Give the op a time-out so a foe that never winds up cannot hang the course (fall back to a single press after the time-out and record that it happened).
   - `fight_retreat`: fire the `hurt` op on the foe's first hit, not on a tick number (same time-out rule).
   - `fight_dodge` and `fight_retreat`: the scripted player must survive the course. Use the god flag the way `godot/tests/test_beats.gd` does. A KO and stage reset must never appear as a movement fault.
2. `godot/devtools/zoo/motion_eval_core.gd`, `face_foe`: do not count the ticks of a dodge and the 3 ticks after it, as `tests/test_faceoff.c` `excluded()` does. Everything else about the check stays.
3. `tools/loco/eval_gate.py:260`: the sort key reads `n[5]`; the tuple has five items, so it is `n[4]["frames"]`. Add a test that feeds the printing code a newly-broken list and checks it prints (put it where the existing eval tool tests are; if there are none, a small `tools/loco/test_eval_gate.py` run by the same make target as the other tool tests).
4. Tests: extend `godot/devtools/tests/test_motion_eval.gd` so that (a) a dodge frame with the body 45 degrees off the foe is not a `face_foe` fault, and a non-dodge frame with the same angle still is; (b) the new course ops wait on the foe and time out.
5. Check the ruler still bites. With `--fault=face_foe` and `--fault=fight_slide` on one fight case each, the check must still fire. Show the output.

## Do not
- Do not change any limit, any other check, any body, any other course.
- Do not touch `core/`, combat numbers, or the visual layer. If a case still fails after the course change because the creature really moves worse, leave it failing and report it.
- Do not run `--accept`. The baseline is re-taken only on the owner's word (A216.2). Instead run the full eval once (`make movement-eval`, about 10 minutes) and report what a new baseline would contain next to the current one: cases, share tripping a check, plausibility, worst five, per set.

## Prove
- `python3 tools/loco/eval_gate.py --quick --eval-change`: paste the verdict and the newly-broken list (it must print without a crash). Expected: the five cases of the diagnosis are gone; say so case by case.
- The numbers of the non-fight courses are identical to the baseline (the change must not move them). Show the comparison.
- Devtools tests and the Godot test suite pass; paste the counts.
- Result note `docs/briefs/eval-fight-courses-result.md`: what changed, numbers, what is unverified.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first on changed scripts. Kill only by the pid you recorded; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Evidence as JPG. Commit to this branch before stopping; never leave a dirty tree. Work only in this worktree.
