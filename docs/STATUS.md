# Status

Updated 2026-12-20 (cloud job, morning). Rewritten at the end of every session; keep it to one page. **Everything below is pushed to `origin` (owner 2026-12-20: "push all the changes to the repo + the remaining tasks so that i can trigger a cloud job to finish them").** All local agents were stopped after committing; nothing is running on the owner's machine.

**No fixed day for the alpha (A241): private, the valley alone; it ships when the owner has finished the prologue in the package and says go. Do not open the package for a second play until the owner has looked at the nest editor (A243.4).** Agent cap: 6 Claude implementation agents (owner 2026-12-20; `CLAUDE.md`). Claude quota is not a reason to hold back agents (owner 2026-12-20).

## REMAINING TASKS: cloud job 2026-12-20 result
Cloud machine: Godot 4.7.2 official (checksum verified), godot-cpp 2a4c066e, SCons 4.11 in a venv, gcc 13, clang 18, software GL, 2 cores. Toolchain-only reds there, not branch bugs: `senses-test` (no `-m32` libc headers) and `launch-test` (clang 18 `-O0` launch hash 5c500e11b70750bc vs gcc 839990135bd3ecbe: **check on the owner's clang, may be a real portability gap in `launch.c`**).

| # | Task (tracker test) | Branch (tip) | State | Next |
|---|---|---|---|---|
| 1 | Backlog merge | `integrate/backlog-3` | **merged into main** (6214ec23) | none |
| 2 | ALPHA-5 no dead ends (EV-1) | `game/alpha-no-dead-ends` (7a1a72d1) | finished. New: **reed dead end found and fixed** (reed regrows after 600 ticks, starting value; reed sub-model + `--bug=reed`), `after_first_loop` regenerated at snapshot 26 from a passing e2e. All suites green; `eval-clumsy` 155/160 (main 152/160) | **merged into main 2026-12-20** (owner OK, eval-clumsy 155/160 accepted). Open: never-dash 5/14/16 = owner's mound question; wrong-targets 14 and ignore-3000 3 = bots that never rest |
| 3 | EV-3 proof editor, save/continue | `eval/proof-save-editor` (0592f56f) | finished, contains row 2. Five findings fixed with `godot-save-fixes-test` 26/0; editor and save models wired into `make proof` (7 min on 2 cores) | **merged into main 2026-12-20**; owner: play Esc Esc, decide core refusal of a body without mouth/legs, proof runtime |
| 4 | QA-1 red tests | `fix/red-tests` (8c9536b1) | finished: routes seeds 1/7 pass, actions 555/0 (A222 wind-up coil 20 % -> 10 %, bisected to 47c1e569), nest-family 36/0, first_loop_e2e replay double-record fixed | owner OK to merge; first_loop_e2e pacing windows red on 6 routes (re-fit windows or change the loop?) |
| 5 | PARTS-1 audit | `art/parts-exemplars` (eba57c82) | audit and species written. Eye, claw clear gains; horn side-only; mouth kept off. Rondo's eye nearly hidden after the sink fix. Valley species: Rondo, Zanco, Espinodo, Garfio, Acechalunas, Babosa, Brujula, Corona. **Old Coloso has no body** (lore only) | owner verdicts |
| 6 | PARTS-2 lots A+B | `art/parts-valley-ab` (f2d7c01f) | lot B second-pass audit: romo does not cover the head but reads as a small cap (size from head width); jaw_nipper pincers visible (board read contradicted); tail_hammer clear club, pale, wide on thin bodies; leg_sprinter unchanged | owner verdicts, shape round |
| 7 | PARTS-2 lot C skull mouth | `art/parts-mouth-skull` | **not done**: cloud proxy blocks data.source.coop and there is no Blender | local machine |
| 8 | ALPHA-6 play notes (AL-8) | `game/alpha-notes-rest` | unchanged, finished, waits for review and owner OK | |
| 9 | ISL-B, ISL-C | not created | waits for the owner | |

## Main (`claude/v0.1-restore`)
- DESIGN up to **A246**; register 246 decisions, 860 rules, 0 stale citations.
- Merged 2026-12-19/20: ALPHA-3 fixes from the owner's play and EV-1 (`make proof`, `make eval-clumsy|notes|dna`); ALPHA-4 editor pass (continuous spine, eye stays where dropped, category bar with names, starter = mouth and legs, far marks fixed); the caldera decision A245 and `docs/plans/island-design.md` §8; A246 parts redone; nine CC0 Smithsonian scans recorded in `docs/RESOURCES.md`; Creature Creator licence note (MIT snapshot ported; the original is GPL-3.0 today, port nothing more from it).
- Suites last run on main's code: godot-test 4622/0, studio 909 + 300/0, nest-edit 20/0, editor-exit 37/0, play 251/0, first-quest e2e 27/0 (hash a57d2965db48b3a6), alpha-release 32/0, devtools 4339/0, proof pass, eval-dna pass, eval-notes 4/4, eval-clumsy 152 of 160.
- Package: last built 2026-12-19 before all of this (`cpore-wt/ship-credits/build/ship/`, local only); rebuild before any play.

## What nobody has checked
- Nothing merged since the owner's play (2026-12-19, 20 min, stuck on task 1) has been seen on a real GPU: night light, marks, editor, bar tips, mound label, Continue with a real save.
- No new part has been judged in the game by the owner; Codex's images are CPU previews. The owner saw the first four in Blender only.
- The valley's species: only a lineup from 2026-11-19 exists; which species spawn in the alpha's valley and what body the old Coloso uses were asked of row 5 and not yet answered.
- Causes still inferred, not reproduced: attacking an ally by mistake (note 154854), unclear death (154825).
- No real Windows PC has run the package.

## Waiting on the owner
- Island: permission to start (row 9); caldera questions in `island-design.md` §8.8 and in `isl-c.md` (band starts at 55° not 54°; six-legged or sprawling bodies climb without claws; two-legged heavy bodies cannot climb even with claws; can claws be had before the Coloso?).
- Parts: verdict on lots A and B once rendered; wait for Codex or let Claude finish the skull mouth; the other 39 parts wait.
- Editor: is the spine acceptable or should the body itself be the handle; two legs or four on the starter; what eyes should give.
- Design notes left as options in `alpha-notes-rest-result.md`: three verbs (F, B, O), progress timeline, cold at night, something to see after the prologue; grass 252000 or 400000 (judge on the RTX).
- Still open from before: the raider mound for a player who never dashes (A243.5); night brightness and 60 DNA on the RTX; who made the 6 menu card images; their name in `CREDITS.txt`; itch account; Windows tester; feedback address; CBMC install (A241.4); rcedit; PF-1..3; D-12, D-04, D-03, D-22.
- **The GitHub repository is public.** The alpha is meant to be private (A241): say if the repository should be made private.

## Parked
`look/fix-1128` (trees by the water float), `anim/body-first-b1`. Local scratch worktree `cpore-wt/_ev3-pkg-dbc582f1` (the played package, built) can be removed with `git worktree remove --force`.

## Known failures
`tests/test_routes.c:79` (fixed on `fix/red-tests`, not on main); `godot-actions-test` 2 of 555; `godot-ui-test` 1 ("Befriend keeps the petals around the target"); four creatures have no jaw (arponera, globo, tejedora, trampero).

## Next free ids
Decision **A247**. Events next free **44** and snapshot next free **26** on main: `game/alpha-no-dead-ends` took some, read its result note before taking another. Stage verb 25 DASH taken. CP_STAGE_VERSION 9. Terrain version 5. Tracker tests added 2026-12-20: ED-1, EV-1, EV-3, QA-1, PART-1, PART-2, AL-8, ISL-B, ISL-C.

## Session gotchas
- Owner launch (only when the owner asks): `DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- <args>`. User dir `~/.local/share/primigenia/`; package notes land in `~/.local/share/primigenia/feedback/notes/`.
- Parts for the owner in Blender (they asked: "enseñame las piezas luego en blender"): each lot keeps `build/parts-review/*.blend` in its worktree (ignored, local only).
- Kill only recorded pids. Judge colour and feel on the RTX, not software GL.
- Tracker artifact slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests`. Run `python3 tools/decisions/check.py check` before committing the register.
