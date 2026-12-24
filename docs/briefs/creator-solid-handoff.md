# creator-solid: handoff before the reboot of 2026-12-24

The task is in `docs/briefs/creator-solid.md`. Worktree `/home/diego/Desarrollo/cpore-wt/creator-solid`, branch `fix/creator-solid`, from 1a940657.
**State: steps 1 and 2 done, step 5 begun. The by-hand pass, the leak test, the long run, the suites and the report are not started.**

## Done
| Commit | What |
|---|---|
| cb47e412 | the brief |
| 161608ba | `godot/game/tests/editor_fuzz.gd` (the bot) and `godot/game/tests/creator_solid_test.gd` (one small case per bug; extends the bot, same real input) |
| 1147c780 | second mouse button during a drag |
| 718ae580 | keys stay in the editor; Esc after the name field |
| 9e52a2f4 | names with `<` `>`, names over 79 bytes |

No make target yet. No suite has been run on the changed code. Before any change, the first-quest e2e gave 4015 `013f320e700c9997` in this worktree.

## Bugs fixed (each case failed before its fix, except where said, and passes now)
| Bug | Case |
|---|---|
| A right or middle click while the left button held a part (or releasing the camera button) left the edit open for ever: undo stopped recording | `second_button` |
| E in the editor opened a second editor; J the journal, T the tree; B, U, 1-4 armed verbs in the paused world | `keys_behind` |
| Esc with the name field focused opened the pause menu behind the editor (seen by the bot, seed 2; the case was written with the fix and not run without it) | `name_escape` |
| A name with `<` froze the body: the view refused every later change; the core refused such names and names over 79 bytes | `name_text` |

## Bugs found, NOT fixed
1. **Undo in an editor just opened replaces the body with the starter's**, when the player's body is not the starter (after the first evolution). `studio.gd _ready()` imports `nest_genome` as a recorded edit. Bot: seeds 15 and 19 of the first survey (`undo: there is something to undo`). Intended fix: `model.clear_history()` and `model.dirty = false` after that import, before `_baseline`. Case `undo_at_open` is written, **never run**.
2. **The details drawer covers Done at 1280x720** (seeds 13 and 17, after a button click). My reading, unconfirmed: paint mode, where `_fit_drawer()` makes the drawer as tall as its content. Intended fix: cap that height above the exit bar. Case `drawer` is written, **never run**.
3. **An edit is still left open**, or a drag goes on with nothing held, after the first fixes: second survey, seed 5 step 25 (`add_drag`, no upset in the middle) and seed 4 step 40 (`arrow`, chaos .7369 = "stats", drag kind "part"). Cause unknown; shrink them first.

## Breaks that may be the bot's own mistake (check before calling them bugs)
- `same: a fresh body has other bounds`, seeds 2, 3, 6, 7: probably `rest_aabb()` measured while the head turns or flexes after a drop. Make the deep check wait for calm (`view._pose_t < 0`, `_yaw` near 0, no pulses).
  If so, a lead: `studio.gd _on_model_changed` compares that same animated box with `_framed_bounds`, so the camera may reframe by the pose. Not checked.
- `seat: part 3 (oreja) is 0.52 m from its place`, seed 1: the ear has its own placing (`creature.gd _ear_place`), so the rule may be too strict. Look at a still.

## Suspects from reading the code (not tested)
- Delete during a rotate, tilt or knee drag: `model.selected` becomes -1 and `doc.parts[-1]` is the LAST part, so another part may turn. Delete during a part drag, then letting go off the body, may remove a second part.
- Ctrl+Z while a slider or colour picker is held: undo runs inside an open edit.
- Losing the window's focus while dragging from the palette: the ghost may stay until the next click.
- Wings: `stage_genome.c` does not list the `wing` key, so a wing changed in the wing panel would be refused with "Esa combinación de piezas no encaja". Also a body text over 16,384 bytes (many parts).
- Level plans (`nest_plan`) are outside undo. "Aplicar" in the drawer does not refresh `_baseline`, so leaving afterwards still asks to discard.
- The actuator ring stays put while the idle camera turns (6 s).

## For the owner's list so far (design; do not change; no stills yet)
- The nest's drawer offers whole other bodies ("Merodeador", "Al azar"), file import/export, "Copiar genoma" and free growth regions during normal play.
- After 6 s without input over the stage the creature starts turning by itself.

## Survey numbers
- First survey, before any fix: seeds 3-26 x 80 steps, 23 of 24 broke (268 s).
- Second survey, after the fixes: `seeds=1-24 steps=80 noshrink`, stopped by me for the reboot during seed 8: seeds 1-7 all broke, as listed above.
- Time rule: the world is paused while editing (`open_nest_editor`). In the bot's checks so far the tick never moved.

## The bot does not cover yet
Opening during a fight, the egg theft, death or the tutorial (`start.steps_on` is drawn but unused); loading a save mid-edit; the picture hash; feet and `eval-collide` after evolving; singing; first click after closing; 200 openings.
`_live()` calls `world.command("go ...")` and queues a verb: no evolution has happened in a survey, so that code has never run. It is the only place besides `begin()` that does not use window events.

## Next steps, in order
1. Set up (below), then run the cases `undo_at_open,drawer`: see them fail, fix bugs 1 and 2, one commit each.
2. Fix the bot's two doubtful rules, then shrink seeds 4 and 5 and fix bug 3. Write cases for the suspects.
3. Repeat survey, case, fix until 24 seeds x 80 steps are clean; add the missing coverage.
4. `make godot-creator-solid-test` (cases + 20 seeds x 300 steps).
5. By-hand pass on xvfb, stills, owner's list.
6. Two-hour run, suites, result note, owner page.

## Set up and resume
`build/` and `godot/bin` are in the worktree on disk, untracked, and survive the reboot; so does the import. If `build/` is gone, copy it again as the brief says and re-create the two scripts below.
- `build/guard/godot` goes first in `PATH`. It is alpha-candidate-4's `build/guard/godot` with the path changed: it forces `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` into `build/`, the Dummy audio driver and software GL.
- `build/base.sh`: import, CporeWorld probe, first-quest e2e.
- `build/f.sh <log> <timeout s> <args>`: one headless run, pid in `build/pids/<log>`, log in `build/<log>.log`; `S=<script name>` picks another test. Its core:
```
W=/home/diego/Desarrollo/cpore-wt/creator-solid; cd $W; export PATH=$W/build/guard:$PATH TMPDIR=$W/build/tmp XDG_DATA_HOME=$W/build/fs-user XDG_CONFIG_HOME=$W/build/fs-user
timeout $t nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/${S:-editor_fuzz}.gd -- "$@" > build/$l.log 2>&1 & p=$!; echo $p > build/pids/$l; wait $p
```
Run from the worktree:
```
build/base.sh                                               # optional: verify the copy again
S=creator_solid_test build/f.sh s1 300                      # all cases; case=name,name for some
build/f.sh f4 580 seeds=1-24 steps=80 noshrink              # survey
build/f.sh f5 580 seeds=5 steps=80 out=$PWD/build/fuzz      # one seed, shrunk, written to build/fuzz/seed-5.json
build/f.sh f6 300 replay=$PWD/build/fuzz/seed-5.json        # play that list again
grep -a "^FAIL\|^  ok\|shrunk\|fuzz:\|rules" build/f4.log
```
The valley opens in about 8 s; 80 clean steps took 56 s with the machine shared. Suites: `make -o godot <target>` with the same `PATH` and `XDG_*`.
Godot leaves two untracked `.uid` files (`clutch.gd.uid`, `test_clutch.gd.uid`): not ours, delete them before committing.

## Lost by the reboot
Nothing needed. No xvfb session, nothing in /tmp, no background run to restart (the second survey was stopped; run it again after the fixes).
