# creator-solid: result

Goal: no weird behaviour in the creature creator opened at the nest. Branch `fix/creator-solid`, base 1a940657. Pictures: `docs/evidence/creator-solid/`.

## How it was hunted
- **Bot** (`godot/game/tests/editor_fuzz.gd`): plays the real game with real pointer and key events, in the real valley, with a seed. 22 kinds of action (add, move, swing over the midline, wheel, bend, stretch, joints, turn and tilt, orbit, undo, redo, keys, delete, every button, sliders, name, window size, leave, double clicks, drags over the panels) and 16 things that go wrong in the middle of a drag (second button, Delete, undo, Esc, Enter, arrows, wheel, resize, pointer outside, focus lost, mode change, press again, save).
- **Rules checked after each step**: clean log, valid document, no edit left open, nothing glued to the pointer, body on screen = document, price, the world does not move, camera outside the body, panels on screen. Every 12 steps also: the core accepts the body, a fresh build is identical, pairs mirrored, parts on the skin, undo to the start and redo to the end.
- **Cases** (`creator_solid_test.gd`): each fixed bug as a small test. `make godot-creator-solid-test` runs cases and 20 seeds of 300 steps (slow, hours).

## Fixed
| What the player saw | Test |
|---|---|
| A right or middle click while dragging left the edit open | second_button |
| Keys reached the game behind the creator | keys_behind |
| Esc or a click in the name field kept the keyboard | name_escape |
| A long name or odd characters made the body impossible to accept | name_text |
| Ctrl+Z in a creator just opened swapped the body for the starter's | undo_at_open |
| The paint drawer covered Done and Cancel | drawer |
| The details drawer ran off the right edge of the screen | drawer_side |
| Each price sat on the next tile | badge |
| The chosen zoom was lost after moving a part | zoom_kept |
| The closest zoom went inside the body | zoom_inside |
| A green ball covered the part just placed | bead |
| Maces grew 1.8 times after being dropped | drop_size |
| Delete while turning or tilting a part turned another one; Delete while carrying removed two | delete_in_hand |
| A part led on, off and on the body again left the edit open: from there undo stopped working | on_off_on |
| A leg thrown far out of the window left a body the game refuses | leg_thrown |
| Undo with a slider held broke the history | undo_in_hand |
| A second press over a panel left the drag held | pressed_twice |
| Pulling the foot of a sprinter, sucker, spring, hoof or gecko leg threw an error at each step | fitted_legs |
| Ctrl+Z did not undo a level-up, nor its price | level_undo |
| Changing window during a drag left the part glued to the pointer | focus_lost |
| Any change in the wing drawer made the body impossible to accept, and it offered wings not found yet | wing, `test_parts_nest` |
| Error in the log when leaving with the pointer on the palette | leave_from_palette |

## Numbers
- Last runs, with the bot in its final shape or close to it: 83 seeds without a break (26 of 60 steps, 57 of 150), about 10,100 steps, over 2 h of machine time. 3 more seeds broke: two fixed (pressed_twice, fitted_legs), one listed (hips 7 m up). The last stretch ran on one commit: 40 clean seeds, 252 openings, 55 evolutions, 509 deep checks, 1 break.
- Before the fixes, 23 of 24 seeds of 80 steps broke (part of that was the bot's own mistakes).
- 200 openings and closings in a row: 0 nodes left behind, .021 MB each, 0.6 to 0.7 s from E to usable in headless on a loaded machine, first and last alike.
- Suites on the final code: studio, nest-edit, nest-family, editor-exit, review-feel, goals, first-steps, first-quest e2e (4015 / 013f320e700c9997), `make proof`: pass. Cases: 208 checks, 207 passed in the last full run; the memory check failed because 12 openings are too short a sample (.026 MB each over 80). It now does 40 and passes; the full list was not run again after that one change.
- By hand, with pictures: every tab, 16 parts at a sensible and at a silly place, the three modes, both panels, the part, leg and spine handles. Not every button, and not every one of the 49 parts.

## Not checked
- The owner's GPU and a real mouse: everything ran headless or with software drawing.
- Opening the creator in a fight, during an egg theft, after dying, or in the tutorial; loading a saved game in the middle of an edit; the pause menu in the middle of a drag.
- How the changed bodies walk afterwards (`eval-collide`); singing after evolving.
- The bot's wild animals stand still, so nothing attacks the nest while it edits.
- The bot's openings during the hatch: headless skips the hatch.

## For the owner, not touched (what hurts most first)
1. Rings and yellow wash over the part just placed (package 1).
2. Blue balls hide knees and feet (fixed on package 1).
3. A part put on the tail shrinks to a speck (A73 sizes it to the body there).
4. The nest's drawer offers whole other bodies, "Al azar", files and "Copiar genoma": tools for us, not for the player.
5. A body can be stretched until it is absurd (hips 7 m up) and it is accepted.
6. Red placeholder balls while the part pictures load.
7. The creature starts turning after 6 s without touching anything.
8. "Grip: 52°" in English in the Spanish drawer; "8.0 ADN" with a decimal; the file name "Starter E: First loop" as the creature's name.

## Core changes
- `stage_genome.c`: a wing part may carry the `wing` block the drawer writes (same limits as `genome.gd`). Look only.
- `stage_world.c`: debug grant with `v=1` gives a part found but not paid. For tests.
- No snapshot, event or hash change: first-quest e2e still 4015 / 013f320e700c9997.

## Starting values
`BEAD_PX` 9 px (test bead), `CLEAR_M` .15 m (test zoom_inside). `LEG_REACH` 20 is the genome's own limit.

## For the integrator

### Running the bot
From the worktree, after `make godot`, with user data kept out of the home folder (`XDG_DATA_HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME` pointing into `build/`):

    timeout 14400 nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 --path godot \
      --script res://game/tests/editor_fuzz.gd -- seeds=1-30 steps=300 noshrink out=$PWD/build/fuzz

- Time: 0.6 to 1.2 s a step on the shared machine, so 30 x 300 is 1.5 to 3 hours. The totals print only at the end: give `timeout` room.
- Output: `ok seed N` or `FAIL seed N step K [action, a, b, c, d, chaos]: rule: what`. It goes on to the next seed after a break. Exit 1 if any seed broke. The engine's "leaked at exit" lines are normal.
- `out=` writes `seed-N.json` (start, steps up to the break, reason) for each seed that broke.
- `verbose` prints each step. `only=add_drag,leave` limits the actions.
- **One seed again:** `-- seeds=N steps=K+1 noshrink verbose`. **From the file:** `-- replay=<absolute path>/seed-N.json` (runs the deep check at every step).
- **Shrink:** the same command without `noshrink`, one seed at a time: `-- seeds=N steps=K+1 out=...`. Up to 60 replays, so 10 to 60 minutes. It needs a break that repeats. I used it little: reading the last three steps with `verbose` and writing a small case was quicker.
- **A seed does not always repeat.** The step list is fixed, but the click / drag limit (`CLICK_MS`) uses the real clock and breeds differences. If a break does not come back, read what the message says and write the case by hand.
- **A crash (signal 11) with `do` at the top of the GDScript trace is probably the bot**, using an editor its own click has just closed (freed objects are not checked in headless). Add `if not is_open(): return` after that click.

### Rules to doubt first
1. `seat` (a part near its place on the skin): the limit, .25 m + .8 x size, is my guess. Ears use `_ear_place`; eyes and stalks on odd skulls may sit elsewhere on purpose.
2. `same`, bounds of a fresh body: only compared when the view is still (`calm()`), up to 300 frames of waiting. Any new idle motion or carried part in the view must be added to `calm()`.
3. `same`, document = screen: ignores `level` and `tier`. It compares `view.genome` with the document after every step, also in the middle of nothing: if package 1 moves only the held part and rebuilds on release, a step that ends with a drag open will break it without being a bug.
4. `tx` after "press again", "focus" and "outside": physically rare. Real, but not what a player meets first.
5. `price` after leaving: allows for DNA the world gives in the moments after closing (`dna_total`).
6. `camera`: only the body's skin counts, not wings or horns. If package 2 changes the closest zoom, `_clear_dist` must still be used.

### Seeds that broke, and why
Numbers up to 60 were 60 or 80 steps long, from 100 on 150 steps. Step lists changed when the bot's weights changed (last at "Bot: buys something before Done"), so an old seed number does not replay the same steps.

| Seed | What it showed | Cause |
|---|---|---|
| 1, 19, 24, 33 | part .4 to .5 m from its place | bot: ears, and the ground offset was missing |
| 2, 3, 6, 7 | a fresh body has other bounds | bot: compared while the head was turning |
| 4, 22, 115 | nothing held and still dragging | game: pressed_twice (4 not proved, it never came back) |
| 5, 17, 20 | an edit still open after adding a part | game: on_off_on |
| 12 | mace 1.38 times too big | game: drop_size |
| 16 | camera inside the body | game: zoom_inside |
| 17 (another run) | evolving "took -3" DNA | bot: the world gave DNA after closing |
| 19 (another run) | crash, signal 11 | bot: used a closed editor |
| 21, 23 | timer error on leaving | game: leave_from_palette |
| 31 | body refused, `parts.k` | game: leg_thrown |
| 11, 32 | body on screen is not the document (level) | bot's rule; the level was also outside undo |
| 101 | undo to the start is another body (level) | game: level_undo |
| 101 (another run) | index past the end | bot: a random 1.0 |
| 143 (150 steps) | "hip height 7.220 m is outside 0.02..5 m" once in the world | game, NOT fixed: see below |
| 118 | script error on `f` in `leg_drag` | game: fitted_legs |

### Findings left for the combined tree
- `todo_joint_balls`, `todo_fitted_balls`: fail here, pass on package 1. Rename to `case_`.
- By-hand check still owed there: on the five fitted legs the ring of actuators now centres on the hip (`_limb_centre`).
- **A body can be stretched until its hips are 7 m up.** The core accepts it and the walking code then warns that the legs are outside its limits (.02 to 5 m, `loco` rig contract). Not a crash. A limit is a design decision; the bot counts the warning as a break, so expect it about once in 60 long seeds.
- **Memory across world reloads, not examined:** in the case suite (about 45 scenario loads) memory went from 226 to 570 MB and loose nodes from 476 to 1261. Opening the creator does not cause it. Evolving also reloads the world, so it deserves a look by whoever owns the reload.
