# Brief: the owner labels movement clips good or off

Branch `tools/movement-label`, worktree `/home/diego/Desarrollo/cpore-wt/movement-label`, cut from `tools/eval-fight-courses` with `data/movement-labels` merged in.
Pillar: creatures must read as alive (VISION). Decision A224. Tracker test: **M10.2**.

## Why
The movement eval counts geometric faults. Nothing ties those counts to what the owner finds off. The seed set (`docs/evidence/loco/labels/README.md`) shows the owner's most frequent complaints (speed, gallop, starts and stops, turns) have no check, and seven checks have no complaint behind them. The owner will label clips; the labels then decide which checks count.

## What to build
A labelling mode on top of the existing replay (`godot/devtools/zoo/motion_replay.gd`, `--zoo-case=`). New code goes in new files (`godot/devtools/zoo/label_mode.gd`, `label_store.gd`, a core without scene access `label_core.gd`); `main.gd` gets one more argument. **Do not edit any file in `tools/loco/eval_protected.txt`.** If you cannot do it without that, stop and report why.

Launch: `godot --path godot -- --label[=<deck>] [--label-seed=N]`. Decks: `fight` (default: the 7 fight and befriend courses x the 17 player-met bodies of set (a), 119 cases), `all` (every course, set (a)), `pairs` (see below).

1. **One clip at a time.** The case plays in a loop at normal speed from a camera that shows the whole body and, in fight courses, the foe. The eval overlay is OFF and no check name or count is on screen (the owner must not be led by the checks). Top left: clip n of N, creature name, course in plain words ("dodging a bite"), and the keys.
2. **Keys** (keyboard actions: no animation on them; a short flash of the chosen word is enough):
   - `G` good, `B` off, `S` skip (cannot tell), `Space` pause, `H` speed 1x / 0.5x / 0.25x, `R` restart the clip, `Backspace` back to the previous clip (its label can be changed), `Esc` quit (everything is already saved).
   - After `B`: a row of six choices, one or more, then `Enter`: `1` legs and feet, `2` starting and stopping, `3` turning, `4` speed, `5` body, `6` timing and feel. `Enter` with none chosen is allowed (off, cannot say where).
   - `M` while paused marks "it is here": stores the current frame as the moment that looks off (several allowed).
   - `T` opens a one-line text field for a few words (optional).
3. **Order.** Shuffled with the seed (default: fixed seed so two sessions continue the same order); cases already labelled at this build are skipped, so the owner can stop and resume. Every 10th clip is a repeat of an earlier one (to measure how consistent the labels are); repeats are stored as their own lines with `"repeat_of"`.
4. **Pairs deck.** Two cases side by side (same course, two bodies; or the same body and course at two speeds), keys `Left` / `Right` for the better one, `S` cannot tell. Use two SubViewports or two instances side by side; if that costs more than a day, leave the deck out and say so.
5. **Storage.** Append-only `user://movement_labels.jsonl`, one line per label, flushed at once:
   `{"schema":"primigenia.movement_label/1","id","time","build"(git commit, and "dirty" if the tree is dirty),"body","course","deck","verdict":"good|off|skip","where":[...],"marks":[frames],"text","speed_seen","loops_seen","seconds_watched","repeat_of","pair":{"other_body","other_course","choice"}}`.
   A changed label appends a new line with the same case and `"replaces": <id>`; nothing is rewritten.
6. **Import.** `python3 tools/loco/labels.py import` copies new lines from the user file into `docs/evidence/loco/labels/owner.jsonl` (sorted, de-duplicated by id); `labels.py stats` prints counts by verdict / where / course / body and the agreement on repeats; `labels.py against <eval label dir>` joins the labels with a movement-eval run (`cases.json.gz`) at the same build and prints, per check: how many good clips trip it, how many off clips trip it, how many off clips trip nothing. If the builds differ it says so and still prints, marked as mismatched. `tools/loco/labels_check.py` learns the new schema.

## Tests (devtools test suite)
- `label_core`: the deck has 119 cases for `fight`; the order is the same for the same seed; labelled cases are skipped; every 10th is a repeat; a changed label appends with `replaces`.
- Store: a label written is read back equal; a crash between labels loses nothing (flush per line).
- A headless bot run `--label-bot=<n>` that plays n clips, presses a fixed key script and quits; the file has n lines. This is what agents run; the window mode is the owner's.
- `labels.py`: import, stats, against, with a fixture.

## Prove
- Headless bot: 12 labels written, pasted.
- One still per state (clip playing, the where-row after `B`, pairs if built), software GL, JPG, in `docs/evidence/loco/labels/tool/`.
- Time one loop of each fight course and report total watch time for 119 clips at one loop each (target: 100 clips in under 25 minutes, M10.2).
- `python3 tools/loco/eval_gate.py --quick` must not say RULER CHANGED (you edited no protected file).
- Devtools tests and Godot tests: counts pasted.
- Result note `docs/briefs/movement-label-tool-result.md` with the exact command for the owner and what is unverified.

## Do not
- Do not show check results to the owner during labelling.
- Do not label anything yourself; bot labels go to a temp user dir (`--label-file=`), never into `owner.jsonl`.
- Do not change courses, checks, bodies, `core/`, or the visual layer.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first on new scripts. Kill only by the pid you recorded; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Evidence as JPG. UI motion: ease-out, at most 250 ms, none on keyboard actions. Commit before stopping; never leave a dirty tree. Work only in your worktree.
