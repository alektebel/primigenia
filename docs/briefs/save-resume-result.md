# Saving and resuming in the alpha: result

Brief: `docs/briefs/save-resume.md`. Branch `fix/save-resume`. Tracker test ALPHA-PLAY.

**Verdict: yes. A tester can close the window, press Alt+F4 or have the game killed at any moment and go on from there. A kill loses at most 5 s; closing loses nothing but a creator draft not yet applied. Not yet seen on Windows.**

## What the game does now
- It saves by itself: every 5 s of play (STARTING VALUE), after each task, on a new friend, on a new body, on leaving to the menu and on closing the window. Nothing is shown.
- One file, written beside the old one and then swapped; the one before it stays as a backup, and the last safe point (last finished task, or the player's own Save) stays too.
- The start screen opens on Continue. Start over a save asks once, on the button itself; the discarded game stays on disk as `slot1.prev.json`.
- Core, snapshot layout, event ids, raid logic, quest flow and combat: not touched. One function added to the extension (`CporeWorld.sync_file`).

## Hard cases (seed 1; each: play, save, SIGKILL, new process, Continue, compare)
"Same" = same tick, same world hash, same tasks, body, knowledge, camera, noticed plants; and 100 ticks later the same world hash as the run nobody interrupted.

| Moment | Resumes | Why it is right | Result |
|---|---|---|---|
| Thief running with the egg | Same | The chase is still winnable from there | pass |
| Egg dropped, to be brought back (the player never carries it itself: E sends it home) | Same | | pass |
| Mid-fight, wounds taken or given | Same, still in the fight | A safe point would make quitting a way out of a lost fight | pass |
| Herd's reed being carried | Same | | pass |
| During a song with the herd, some notes in | Same note | | pass |
| Pack full and a sibling sent home | Same pack, the sibling at the nest | | pass (`sent_home`, `pack_full`) |
| Creator open, a part added and another in the hand | Same place, **creator closed, draft dropped, body as before** | A half-made body is nobody's; nothing was paid | pass |
| Creator open after a free change (moved part) | Same place, the change kept | It was applied | pass |
| Hatch sequence | Same, **after** the sequence | The new body is already real; the show is not replayed | pass |
| Giant's look, before the end card | Same; the card then comes | | pass |
| Dead, waiting to hatch | Same, the fall still on screen | Quitting does not undo a death | pass |
| Lineage over (no eggs) | **Safe point**: the last finished task (here tick 1910, 3 eggs) | The only other save would be the second before the last death | pass |
| End card open | Same; the card comes back | It was not answered | pass |
| Free play after the card | Same, no second card | | pass |
| Night | Same hour | | pass |
| Esc menu open, window closed | Same, menu closed | | pass |

`python3 tools/save_resume/run.py cases`. All pass on the final code; `fight` and `dead` needed their trigger corrected and a rerun after the bot's pace was fixed. "Thief running" was tested on the opening of alpha-candidate-5.

## Files
| Test | Result |
|---|---|
| A program that only saves, killed 60 times at random moments (17,900 saves before the disk fix, 10,700 with it, 60 kills each): `run.py hammer` | Each time the last finished save, or the one after it, was there and whole |
| Kill after each step of a write; cut file; empty file; one wrong letter in the world: `save_slot_test.gd` | The backup is used, the damaged file is set aside |
| Save from another version | Renamed `slot1.old-<time>.json`. The start screen has Start and no Continue, no message. Nothing crashes, nothing is deleted |
| Two-file save of packages 4 to 8 | Same world version: still read. Another version: set aside as above (packages 8 and 9 were not themselves run) |
| A save that passes every check and still does not load | Back to the start screen, file set aside (before: a new world built around the old save's settings) |
| **A real power cut** (the machine went down at 03:28 on 2026-12-25 with a trip running) | Before the fix: the save and its backup were both 0 bytes; the safe point was whole. That folder now resumes at tick 130 and plays to the end card; the game had reached tick 563, so 43 s were lost |
| The fix: each save is forced to the disk before it takes its place | `filefrag`: the same write had no blocks on the disk before, and has them now. **Not proved by a second power cut** |
| Settings | Same safe write |

Cost of a save on the main thread: median 5.6 ms, worst of 40 29.5 ms (load about 20; 9.4 and 144 ms at load about 50); 12 kB. The disk write (about 14 ms) is on another thread.

## Words
Added: "¿Borrar y empezar de cero?" / "Erase and start over?" (on the Start button, only over a save; `docs/evidence/save-resume/`), and "No se pudo guardar la partida." / "The game could not be saved." (only if the player's own Save fails).
Removed: the two lines about an old save and a save that does not load.

## Round trip: 30 runs, 5 seeds (1, 2, 7, 13, 42), a kill at a random moment of each of the six tasks
**30 of 30 reach the end card with six tasks done.** 180 kills, none with a save made for the occasion: only the autosave. 19 fell in a fight. Play lost per kill: median 2.3 s, worst 5.0 s.
Against the same 10 seed and order pairs uninterrupted: same tasks, same pack, no lineage lost, same eggs except one run (2 instead of 3). Length -50 to +70 s: the bot replays the lost seconds and fights them differently.
DNA within 3, except one run with 36 less: its bot killed one raider fewer before the mound fell.
Two false alarms on the way, both in the test and not in the game: the bot ran the last wait at 16x or 8x depending on whether it had been restarted (so the wait after the giant looked doubled and 12 DNA went missing); now it has one pace.
A test script edited during a run stopped one trip; redone. The trips were run in two parts around the power cut: the first 20 before the disk fix, the last 10 with it.

## Continue waits for the first press (owner, 2026-12-25: A275.2, D-58)
After Continue the world stands still until the first key, click or pad button (`game/stage/hold.gd`). No text, no screen, no sound. `docs/evidence/save-resume/continue-held.jpg`.

| First press | What it does | Why |
|---|---|---|
| W A S D, Shift, Ctrl | Starts the world and also walks or runs | Harmless, and the player is already moving off |
| Esc | Opens the menu; the world stays still until it closes | In a fight Esc first drops the target, and the fight would run on |
| Click, any other key, pad button | Starts the world and nothing else; the release of that click is ignored too | On a foe the press alone already charges the bite; E, U and the numbers would act |
| Wheel, Alt, system key, Alt+F4, Alt+Tab | Nothing | They do not mean "go on" |

- Only Continue on the start screen. Not a new game, Load in the Esc menu, "back to the last save", or dev scenarios.
- Off when nobody is at the keyboard: headless, `--script` or `CPORE_TEST=1`. Bots never wait.
- Nothing is written during the wait, closing the window included. The wait is not counted as time played.
- Presses made behind the loading screen do not count.
- Grass and leaves still sway: their wind runs in the shaders. Creatures and the camera are still. I left it, because it shows the game has not hung.

Test: case `held` (saved in a fight): no tick, no bone and no camera movement in 600 frames; then a click on the foe, and 100 ticks later the world hash is that of the run nobody interrupted.
With the wait in: all 18 cases pass (every other case also checks that a bot does not wait), save-slot, save-fixes, alpha-release, start-screen, song-load, goals (seed 1) and play pass, first-quest golden unmoved. The 30-run trip was not repeated. The wait was only seen in tests that switch it on: nobody has yet pressed Continue in a normal launch.

## Other suites
Green: save-slot, save-fixes, alpha-release, start-screen, song-load (soak 4's dead keys), nest-edit, editor-exit, goals (seeds 1 and 7), first-quest e2e with its golden (4152 d8ed229c5fdfc50f, the base's).
Play test: 252 of 252.
`save_fixes_test` passes but prints script errors from the dev tuning tool (`registry.gd:100`), which keeps the island before; dev builds only.
Devtools (before the last merge): 3 failures of 6791, all in `test_feedback.gd` because `build/world_cli` is not built in this tree (exit 127).
Tests changed to the new behaviour: `save_fixes_test`, `alpha_release_test`, `test_start_screen`, `play_test` (which also put the save folder back to the player's real one instead of its own: fixed).

## Windows (read, not run)
- Folder: `%APPDATA%\primigenia\saves`. Godot uses wide-character paths, so accents in the user name should hold.
- Swap: Godot's rename on Windows deletes an existing target and then calls `MoveFileW` (its source, `dir_access_windows.cpp`). That is not atomic, so the save never renames onto an existing file: old to `.bak`, then new to its name. A kill in between leaves `.bak`, which is read.
- Forcing to disk uses `_commit` there. It compiles with the mingw of `tools/ship`; it was not run.
- Locks: a virus scanner or OneDrive may hold a file for a moment. Each rename is tried 5 times, 20 ms apart (STARTING VALUES); if it still fails, the old save stays and the next one is 5 s later.
- Closing the window and Alt+F4 send the same notice as on Linux. Task Manager and logging off count as a kill: up to 5 s lost.

**To try on a real machine:** Alt+F4 and the X in mid-chase; End task in Task Manager in mid-fight; log off with the game open; a user name with accents; Defender on, 10 minutes of play, then look for "slot1.json.tmp" left behind; unzip a newer package over an older one and start.

## Limits
- A kill loses up to 5 s of play. With the creator open nothing is saved, so its draft is lost.
- The Esc menu has no Quit: Main menu saves and leaves.
- The new thief opening and the combat pass must run `run.py cases` again after they merge; any change to the core's snapshot makes older saves "another version".
- Everything ran headless on the debug extension. No exported package was built or run; `tools/ship/build.sh` must rebuild the release extension, or saving fails there for want of `sync_file`.
- Closing the window was tested by sending the game its close notice, not with a real window and mouse.
- Cinematics: `ui/cinematics` is not in this base. A cinematic there needs its own case (`run.py`) when it merges.
