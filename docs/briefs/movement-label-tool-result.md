# Result: the movement labelling tool (A224, tracker M10.2)

Branch `tools/movement-label`. Brief: `movement-label-tool.md`. Nothing was labelled by an agent; bot labels went to temp files, never to `owner.jsonl`.

## The command for the owner
```
godot --path godot -- --label                  # the fight deck: 119 clips (7 fight/befriend courses x the 17 player-met bodies)
godot --path godot -- --label=all              # every non-legacy course x the 17 bodies
godot --path godot -- --label=pairs            # two bodies side by side on one course
godot --path godot -- --label --label-seed=N   # another order (default seed 20261208, so two sessions continue the same order)
```
Keys: `G` good, `B` off then `1`-`6` (legs and feet, starting and stopping, turning, speed, body, timing and feel) and `Enter`, `S` cannot tell, `Space` pause, `H` speed 1x/0.5x/0.25x, `R` restart, `Backspace` previous clip (a changed label appends a line with `replaces`), `M` mark the frame (paused), `T` a few words, `Esc` quit. Pairs: `Left` / `Right`, `S`.
Labels append to `user://movement_labels.jsonl` (`~/.local/share/godot/app_userdata/Primigenia/`). Then `python3 tools/loco/labels.py import`, `stats`, `against docs/evidence/loco/movement-eval/<run dir>`.

## Where the code is
- `godot/devtools/zoo/label_core.gd` deck, seeded order, resume, every 10th a repeat, line shape, plain-word courses (no scene access).
- `godot/devtools/zoo/label_store.gd` append-only file, flushed and closed per line, a half-written last line is skipped; build id (git sha, `+dirty`).
- `godot/devtools/zoo/label_mode.gd` + `label_mode.tscn` the window, the keys, camera, bot (`--label-bot=N`), stills (`--label-script=B,1 --shot=<abs jpg>`), timing (`--label-timing`).
- `godot/game/main.gd` one block: `--label` goes to the scene.
- `tools/loco/labels.py`, `tools/loco/test_labels.py`, `tools/loco/labels_check.py` (now also checks the new schema), `godot/devtools/tests/test_label.gd` (registered in the runner).
Bodies and courses are read at run time from `motion_bodies.gd` and `motion_eval_core.gd` (nothing protected was edited). The eval overlay is not used and no check runs, so no check name or count can reach the screen.

## Decisions I made where the brief was silent
- `where` stores the seed's keys where one exists: 1 -> `legs`+`feet`, 2 -> `start_stop`, 3 -> `turn`, 5 -> `body`, 6 -> `timing`; 4 `speed` is a new key (the seed had no key for it).
- Pair lines: `verdict` is `pair` (or `skip`), `pair.choice` is `this` (the body named in `body`), `other`, or `skip`. Left/right placement is shuffled by the seed.
- "clip n of N": N counts the deck plus its repeats (132 for fight) so a repeat does not stand out.
- `seconds_watched` is wall time on the clip (paused time included).
- The eval's foe has no picture in the zoo (the replay never drew it), so the label view draws a plain red capsule at the foe's position as a stand-in.

## Prove
Bot run (`godot --headless --audio-driver Dummy --path godot -- --label --label-bot=12 --label-file=<temp>`), 6 s, 12 lines, `labels_check.py` OK. It includes one changed label (`replaces`), one marked frame, one repeat (line 11 repeats line 7), good/off/skip. Pasted in the agent report. `labels.py stats` on it:
`12 lines, 10 cases with a label now (1 changed after the first answer), 1 repeats` / `verdict: off 5, good 4, skip 1` / `repeats: 1, both decided 1, same verdict 0 (0%)` (the bot's repeat answer is scripted to disagree).
Stills (software GL, JPG): `docs/evidence/loco/labels/tool/clip_playing.jpg`, `where_row_after_B.jpg`, `pairs.jpg`.
Tests: devtools 4240 checks, 0 failures; `make godot-test` 4269 checks, 0 failures; `python3 tools/loco/test_labels.py` 11 ok, 0 failures.

## Watch time (measured with `--label-timing`, frames the eval records at 30 fps)
One loop at 1x: fight_approach 10.5 s, fight_bite 14.0, fight_guard 11.0, fight_dodge 12.0, fight_retreat 10.5, fight_flee 10.0, befriend_approach 16.0 = 84 s per body. 119 clips x one loop = 1428 s = **23.8 min**; 100 clips = 19.9 min. That is clip time only: the M10.2 target (100 clips in 25 min) leaves about 5 min for 100 decisions, so it holds only if the owner decides inside the first loop. Opening a clip takes about 150 ms (the first one 280 ms) and the loop restarts with the same hitch.

## Gate
`eval_gate.py --quick` on this branch says **RULER CHANGED** for four files: `test_motion_eval.gd`, `motion_courses.gd`, `motion_eval_core.gd`, `eval_gate.py`. None is mine: they come from the inherited work-in-progress commit `dedcab6e` of `tools/eval-fight-courses`. My diff against that commit touches no protected file. With `--base dedcab6e` the gate has no RULER CHANGED and prints FAIL on set (a) and (b) regressions (1 newly broken in (a): `zoo:startB fight_retreat far_from_core`; 2 in (b)), which compare that branch's new fight courses with the old baseline; I changed no simulation or eval code.

## Not verified or not done
- Never run in a real window with a GPU and a keyboard by an owner. Keys were exercised by the bot, the window only as stills under software GL. The `T` text field and `Esc` inside it were not exercised (the bot types words directly).
- Pairs: same course, two bodies only. "Same body at two speeds" is not built (the speed is fixed by the eval's course table, protected). Pairs deck is 168 pairs (courses of kind walk/run/turn/stopgo/fight); drop and climb courses are left out because their ground is a per-body static shared by both worlds. Pairs were tested by a 4-label bot run and a still, not in `test_label.gd`.
- `--label=all` uses the non-legacy courses only (the legacy five search for their start frame with the scorecard).
- `labels.py against` was tested on a fixture, not on a real run with real labels.
- The foe stand-in size is a guess (capsule radius 0.25 to 0.9 m from the foe's profile).
