# Package 8 (candidate 6): result

Branch `integration/alpha-candidate-6`, worktree `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5`. Brief: `package-8.md`. Nothing pushed, nothing handed out.

## State (2026-12-26, afternoon): continue from here

**In and tested**
- 1 save-resume, 2 alpha-shell, 3 start-galaxy, 4 combat pass (e363d29c), 5 creator limits (81c6fcbc), 6 second combat pass (b1e50b28) and its test commit (6bd411c2).
- 7 cinematics f6c7303c. Queue `build/m7.sh`: golden 3136 1a1596cce38fdeb5 twice (the films do not move it); `fight_edge` 80 runs, 0 hits by a raider that had given up; suites goals, first-loop, first-steps, opening-chase, pause, godot-test, actions, creature, studio, nest-edit, nest-family, save-fixes green. `cine-test` was red there and is green since f5448f1b (below). The queue ran on 20668191, before the core line of ca563b22.
- After it, on the working tree: `cine_test` seeds 1 and 7, record/play/skip/off, 0 failures; `cine_play_test` seed 1 play 54 checks, esc 41, none 5, 0 failures (before f5448f1b); C tests `exit 0` with ca563b22.

**Fixed after merge 7**
- ca563b22 The world starts with the player looking at the thief (the coordinator's choice, A). Before, the body snapped 135 degrees when the opening film ended. Same start with the film, with Esc and with no film at all: 0.00, 1.26 (read at tick 4) and 0.00 degrees off. The golden moves: the one above is not the final one.
- f5448f1b The films' bodies stepped to the world's speed multiplier (2.16) once a tick had passed, and to 1.0 before it. The later raid's film closed the tusks 0.258 m and 0.251 m from the egg (seeds 1 and 7); now 0.017 and 0.018 m, the check as tight as it was. The first-friend and evolution films now walk in play as `cine_film.gd` films them.
- 11452275 The package lacked raw files the game opens by itself: eight part meshes and the far island of the closing image. Export filter, `tools/ship/check_pack.py` and `pack_probe.gd` (red on package 7's pack, green on the trial one). **Its commit message says the raiders had no jaw in the packages: that is wrong.** `jaw_nipper` and `eye_stalk` are built in code. The table below is what the bodies really had.
- 5eae8d6e A part whose mesh is missing says so in the log.
- 41b2b053 Opening chase: the first-timer's band is judged on the three seeds together (how the test counts, not what the game must do).

**Left**
1. The 21 save cases of `build/m7.sh` (`m7 done` in `build/m7.out`).
2. `build/sync6.sh`, then again what ca563b22 and f5448f1b touch: cine-test, cine-play-test, opening-chase, first-loop, first-steps, goals, save cases.
3. Once, at the end: `CP_STAGE_VERSION` 11 to 12; final golden and every stored scenario in one commit; the full suite list of the brief with `make proof`, `alpha` of `combat_pass_test`, `mound_blows_test` and the four suites with old reds (ui 1, verb-target 4, social 1, heights 2; camera 1).
4. 100 bot runs of the whole alpha, the creator bot, save/quit/resume per task, 15 min of memory with an evolve.
5. `df -h /` (stop under 10 GB), then `tools/ship/build.sh`: Linux and Windows, paths and sha256 here. The Windows package has never been run anywhere. With over 15 GB free, one smoke test under wine with `WINEPREFIX` inside `build/`.

## Known, left as it is
- After the first-friend film the player stands 1.87 m from, and turned 93 degrees against, the film's last picture. It happens behind the shut eyelid and is a cut by design (coordinator, 26-12); the owner's play judges whether it is felt. When the eyelid opens every body is where the world has it (0.000 m) and does not move in the next 10 pictures; the same for the evolution and the closing image.
- The thief's mouth goes up to 0.235 m into a steep bank by the nest in 6 of 396 ticks; older than merge 7.
- `alone_guards` (combat pass, 3 lines) and the old reds named above.
- The readme of the package still says where the author's address goes (D-52, D-46).

## The opening chase, before and after the player starts facing the thief
60 runs a seed, seeds 1/7/42, `opening_chase_test.gd`.

| Player | caught before | caught after | first bite, median, before | after |
|---|---|---|---|---|
| first-timer | 85 / 62 / 77 % (74 % of 180) | 88 / 68 / 80 % (142 of 180, 79 %) | 21.2 / 18.4 / 20.0 s | 20.2 / 18.4 / 19.1 s |
| used to games | 100 % | 100 % | about 10.8 s | about 10.3 s |
| practised | 100 % | 100 % | about 4.7 s | about 4.3 s |

Who stands still loses the egg after 28.3 / 28.8 / 28.3 s, before and after. Candidate 5's note says 23 s: that is the C test's flat ground (still tick 231 there); the way through the valley is longer. The last start that still catches the thief on flat ground went from 9 s to 10 s. The thief's speed (`CP_RAID_CARRY_K` 0.9) is unchanged.

## What the bodies had in package 7
Vertices of each part, package 7's own pack against the tree: the same for every animal of the valley but one.

| Animal | Parts (vertices) |
|---|---|
| Espinodo (raiders) | jaw_nipper 1416, ojo 954 x2, cuerno 1208 x2, pua 399 or 430 x14, tail_hammer 1346 |
| Babosa | antena 487 x2, eye_stalk 1080 x2, sac_spitter 4064 x2, cresta 952 |
| Acechalunas | jaw_nipper 1416, ojo 954 x2, oreja 773 x2, cresta 952 x3, lure_lantern 1353, tail_spike 996 |
| Rondo, Zanco, Garfio, starter, hatchling | the same in both |
| Coloso | romo 1398 in package 7, 636 now: its mouth was redone since |

Six parts had 0 vertices on a player's creature in package 7 (the lantern is built in code only for the Acechalunas, the other five for nobody): Corona ósea, Escudo dorsal, Mandíbula tijera, Hocico trompeta, Lengua elástica, Señuelo linterna. The "Creador" button of the start screen offers all six, so a player could put them on and see nothing. In a new game none can be earned: five are in no loot or fossil list, and the lantern is only in the loot of the Acechalunas, which the first valley's setup does not add (read in the code). Still: `docs/evidence/alpha-candidate-6/six-parts-package-7-and-fixed.jpg`.
