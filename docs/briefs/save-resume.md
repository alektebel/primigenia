# Saving and resuming in the alpha

Owner, 2026-12-24: "asegurate de que guardar y reanudar sea posible". Branch `fix/save-resume`, from `integration/alpha-candidate-5` at 4b379ce4.
Tracker test advanced: ALPHA-PLAY. Pillar 3 (the pack is yours: what you made is not lost), and through it every other: a 5 to 15 minute prologue that a closed window erases is not one.

## Facts before this branch (4b379ce4)
| Question | Today | Where |
|---|---|---|
| When does it save | **Only** when the player picks Save in the Esc menu. No autosave; nothing on closing the window, on "Main menu", on a finished task | `stage_ui.gd:178`, `island.gd:704` |
| Where | `user://saves/slot1.json` + `slot1.cpstate`. `user://` is `~/.local/share/primigenia` (Linux), `%APPDATA%\primigenia` (Windows) | `scenario.gd:21`, `project.godot:15` |
| How it is written | Two files, each truncated and rewritten in place. A kill in between leaves half a save, or two halves of different saves; no backup | `scenario.gd:132` |
| C state in it | The whole world: `cp_stage_snapshot`, exact version (stage 11, snapshot 27, layout fingerprint), 351 kB, 2.8 kB compressed. Body, pack, friends, siblings, eggs, raid, fight, song, DNA, clock, respawn | `stage_world.c:4245` |
| GDScript state in it | Genome and name, quest (tasks, flags, minutes, free play), camera, noticed plants, cell legacy, dev tuning | `island.gd:688`, `first_quest.gd:451` |
| Not in it | What the player knows of each species (`known_facts.gd`), which fall and recipe were already told (both are told again) | `game_ui.gd:92`, `stage_ui.gd:57` |
| Kept elsewhere, by player | Settings, graphics tier, language, tutorial steps done: `user://settings.cfg` (also rewritten in place). Notes: `user://feedback/notes` | `game.gd:90`, `first_steps.gd` `_end` |
| Resume | "Continue" on the start screen, already the default action when the file exists | `start_screen.gd:193`, `:251` |
| New game over a save | Nothing asked; the save stays until the next Save | `main_menu.gd:530` |
| Save of an older build | "Continue" is offered, then a line says to start a new game, every time. If only the island differs: a fresh world built with the old save's settings, without its starting jaws | `main_menu.gd:553`, `island.gd:656` |
| Lineage over | "Back to the last save"; without one, the menu | `stage_ui.gd:2381` |

## What changes
1. **One file per save**, `slot1.json`, the world inside it (zstd, base64, md5). New `game/stage/save_slot.gd`. Written to `.tmp`, then the old one becomes `slot1.json.bak`, then `.tmp` takes its place; it is forced to the disk first (`CporeWorld.sync_file`).
   No step needs "replace existing" (Windows), and at every instant one whole save is on disk. Settings go through the same write.
2. **Autosave** (`game/stage/autosave.gd`): every **5 s of play** (STARTING VALUE: a save costs about 5.5 ms on a machine under load 34, so 5 s is 0.1 % of the time and less than one line of a song is lost; `save_resume_test cost` measures it),
   on each finished task, on a new friend, on a new body, on closing the end card, on leaving to the menu, on closing the window. A kill loses at most 5 s. The file write is on a worker thread. It shows nothing on screen.
3. **A safe point** besides: `slot1.safe.json`, at the start, after each finished task (once out of a fight and alive) and on the player's own Save. "Back to the last save" (lineage over) and Load in the Esc menu use it, or an autosave
   taken one second before the last death would be a trap. When the lineage ends, the safe point also becomes the save.
4. **Full snapshot everywhere**: every case resumes at the same tick. The only exceptions: an open creator (the draft is dropped, the body is as before) and the end of the lineage (safe point).
5. **Not saved, on purpose:** selection, where a click was sending you, keys held, a cinematic's position (you resume after it).
6. **Start screen:** the save is checked when the screen opens. One this build cannot read is renamed `slot1.old-<time>.json` and there is simply no Continue. Damaged: the backup, then the safe point.
   Start with a save asks once, on the button itself. The game it replaces is kept as `slot1.prev.json`.
7. Only games started from the start screen are autosaved: `--play`, `--agent`, `--scenario`, the arena and dev beats never write the player's save.
8. **Continue waits for the first press** (A275.2): see the result note.

## Words
| Text | Why |
|---|---|
| "Erase and start over?" / "¿Borrar y empezar de cero?" (replaces "Start" on its button after one press, until the focus leaves it) | The one act that destroys a game. The button cannot say it by itself |
| "The game could not be saved." / "No se pudo guardar la partida." (only after the player's own Save, when the disk refused it) | Without it the player would trust a save that does not exist |
| Removed: "This save is from an older version. Start a new game." and "That save could not be loaded. Your file is intact." | The screen without Continue says it |

## Proof
`save_resume_test.gd` (one process saves and is killed with SIGKILL, another resumes and compares), driven by `tools/save_resume/run.py`: the hard cases, then 30 runs over 5 seeds with a kill in each of the six tasks.
Same world hash 100 ticks later as the run that was not interrupted. Not changed: C core, snapshot layout, event ids. The extension gains one function.
