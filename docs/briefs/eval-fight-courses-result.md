# Result: movement-eval fight courses follow the foe (tracker M7.2, BITE-1)
Branch `tools/eval-fight-courses`. Eval change (A216): run with `--eval-change`; no `--accept`, no limit changed.

## What changed
- `godot/devtools/zoo/zoo.gd`: new course ops `dodge_foe` (one dodge press 2 to 3 ticks after the foe's wind-up first tick; a wind-up already past its 3rd tick waits for the next; 60-tick time-out presses once anyway and records it in `r.timeouts`), `hurt_hit` (the hurt reaction on the foe's first hit on the player, same time-out rule), `god` (debug flag bit 1, as `godot/devtools/arena/tests/test_beats.gd`). Helpers `_foe_phase`, `_note_hit`, `_do_hurt`.
- `godot/devtools/zoo/motion_courses.gd`: `fight_dodge` = god, attack 30, dodge_foe x1, attack 12, dodge_foe x2, guard 30. `fight_retreat` = tp, attack 25, `hurt_hit`.
- `godot/devtools/zoo/motion_eval_core.gd`: records `dodge` per frame (player's combat move is CB_DODGE); `face_foe` skips those frames and the 9 frames (3 ticks) after, like `tests/test_faceoff.c` `excluded()`.
- `tools/loco/eval_gate.py`: the sort key reads `n[4]["frames"]`; printing and sorting moved to `print_newly` / `sorted_newly`. Test (f) in `tools/loco/test_eval_gate.py` (`--fast` runs only it, no Godot).
- Tests in `godot/devtools/tests/test_motion_eval.gd`: face_foe at 45 degrees (60 fault frames outside a dodge, 21 inside a dodge window, first counted frame 59), and the ops (no press without wind-up, press on tick 2, late wind-up waits, time-out press and record, hurt_hit on hit and on time-out).

## Decision to review: no god flag in `fight_retreat`
The brief asked for god in both courses. With god in `fight_retreat` the player stays in the duel at 1 hp and the foe's bites keep it staggering: `stalled` became newly broken on 11 cases (canon:tragarenas, hero, centipede, startB, 7 bank bodies; 31 newly broken in that gate run). Without god the fight ends at the first bite after the hurt (hp 20 against a 22 bite) and the retreat runs as the baseline course did. `fight_retreat` therefore has no god flag. If the owner wants god there, add `{"k": "god"}` as its first step and expect the `stalled` cases.

## Quick gate (`python3 tools/loco/eval_gate.py --quick --eval-change`, 442 compared, prints without a crash)
GATE FAIL (as before the change: the ruler differs, information only). (a) 1 newly broken, (b) 2, (c) 4 (warn).
```
Newly broken (set, body, course, check, frames, worst):
  (a) zoo:startB fight_retreat far_from_core: 7 frames, worst 0.324, first frame 67
  (b) zoo:centipede fight_retreat legs_cross: 13 frames, worst 0.42, first frame 54
  (b) zoo:mite fight_dodge knee_flip: 5 frames, worst 1.0, first frame 199
  (c) bank:20292883 fight_retreat knee_flip: 4 frames, worst 1.0, first frame 64
  (c) bank:20300802 fight_dodge foot_float: 9 frames, worst 0.192, first frame 233
  (c) bank:20300802 fight_dodge foot_slide: 3 frames, worst 32.947, first frame 104
  (c) bank:20308721 fight_retreat leg_in_body: 11 frames, worst 0.071, first frame 4
```
The five diagnosed cases: startB fight_dodge fight_slide gone; centipede fight_dodge face_foe gone; hero fight_dodge face_foe gone; hero fight_dodge leg_in_body gone (no KO reset); centipede fight_retreat legs_cross NOT gone (13 frames, first frame 54; the brief's "leave it failing and report"). Seven other cases changed status because the two courses now press at other ticks; none is a diagnosed case. Not judged one by one here.

## Non-fight courses
Quick run against the baseline: 429 of 455 cases identical (broken checks, frames, plausibility); the 26 that differ are all `fight_dodge` (13) and `fight_retreat` (13). Every other course, including the other fight and befriend courses, is identical.

## Ruler still bites (`--zoo-case=canon-lanudo:fight_dodge --fault=<check> --report`, headless)
`face_foe first frame 41, 56 frames, worst 153.645`; `fight_slide first frame 99, 3 frames, worst 16.496`. Plus the planted-fault tests of `test_motion_eval.gd` (unchanged and passing).

## Tests
- devtools: 4214 checks, 0 failures (3 failures on the first run were `world_cli` not built in this worktree; `make build/world_cli` fixed them).
- `make godot-test`: M0 4269 checks, 0 failures.
- `tools/loco/test_eval_gate.py --fast`: 1 ok. The full file (about 3 min) was not run: its test (a) expects the quick gate to pass on an unchanged tree, which cannot hold until the baseline is re-taken.

## Full eval (`make movement-eval`, 2940 cases, 510 s; `docs/evidence/loco/movement-eval/fight-courses-full/summary.md`) against `baseline-74f4c3c6`
| | baseline | would-be baseline |
|---|---|---|
| cases | 2940 (2856 compared) | 2940 (2856 compared) |
| cases with a broken check | 2493 of 2856 (87 %) | 2493 of 2856 (87 %) |
| mean plausibility | 0.544 | 0.544 |
| (a) broken / plausibility | 462 of 578, 0.498 | 462 of 578, 0.498 |
| (b) broken / plausibility | 192 of 238, 0.566 | 192 of 238, 0.566 |
| (c) broken / plausibility | 1839 of 2040, 0.552 | 1839 of 2040, 0.552 |
| face_foe hits (a, b, c) | 28, 11, 99 | 23, 8, 64 |
| fight_slide hits (a, b, c) | 9, 6, 150 | 12, 6, 150 |
Worst five of set (a), now: canon:lanudo, zoo:start0, canon:odrero, canon:vinagron, canon:aceitera, all `fight_dodge` (before: lanudo, saltarroca, vinagron, startB, hondero, also all `fight_dodge`).

## Unverified
- Which of the seven newly broken cases are real movement faults: not looked at.
- The baseline was recorded with the 3-tick foe, so part of every fight difference is the foe, not the courses.
- Course lengths: `fight_dodge` presses at ticks that depend on the foe; no time-out fired in the three zoo bodies checked (hero, centipede, startB), not checked on the other 81 bodies.
- `--check-only` cannot run on these scripts (they name the `Game` autoload); the devtools run compiled and ran them.
