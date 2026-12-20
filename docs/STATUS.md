# Status

Updated 2026-12-20 (night). Rewritten at the end of every session; keep it to one page. **Everything below is pushed to `origin` (owner 2026-12-20: "push all the changes to the repo + the remaining tasks so that i can trigger a cloud job to finish them").** All local agents were stopped after committing; nothing is running on the owner's machine.

**No fixed day for the alpha (A241): private, the valley alone; it ships when the owner has finished the prologue in the package and says go. Do not open the package for a second play until the owner has looked at the nest editor (A243.4).** Agent cap: 6 Claude implementation agents (owner 2026-12-20; `CLAUDE.md`). Claude quota is not a reason to hold back agents (owner 2026-12-20).

## REMAINING TASKS (for the cloud job, or the next session)
Each task: read `AGENTS.md`, its brief, and the **Handoff section of its result note**; continue on its branch; commit as you go; **do not merge into `claude/v0.1-restore`** unless the row says the owner approved it. Do one row at a time or one agent per row.

| # | Task (tracker test) | Branch | Brief | Result note | State and exact next step |
|---|---|---|---|---|---|
| 1 | Backlog merge (owner approved: "si, fusiona") | `integrate/backlog-3` | none (see note) | `docs/briefs/integrate-backlog-result.md` | fossils, movement-label and blobs merged with main; suites equal to main, first-quest hash unchanged. **Next:** finish `make -k test` (only `tests/test_routes.c:79` may be red), merge current main in, then merge into `claude/v0.1-restore` |
| 2 | ALPHA-5 no dead ends (EV-1) | `game/alpha-no-dead-ends` | `alpha-no-dead-ends.md` | `alpha-no-dead-ends-result.md` | grazer rules, health return, steep cell and the eval detector done. **Next:** run the first-loop e2e alone for a valid `after_first_loop`, full suites, `make proof` and the evals, final report. Owner asked for these fixes ("do them", "sigue"): merge after review |
| 3 | EV-3 proof: editor, save / continue | `eval/proof-save-editor` | `proof-save-editor.md` | `proof-save-editor-result.md` | **Part 0 done:** the owner could not leave the editor because Esc and Enter looped with changes pending (keyboard only; reproduced on the played package and on main); fixed, Esc Esc always leaves; test `editor_exit_owner_test.gd`. **Next:** Part 1 (editor in the model), Part 2 (save / continue; a run was in progress) |
| 4 | QA-1 red tests | `fix/red-tests` | `red-tests.md` | `red-tests-result.md` | `test_routes` seed 7 (stale fixture, re-exported) and `test_stats_tile` fixed. **Next:** confirm seed 7 and seed 1 alone; `godot-actions-test` 2 failures (red since before 2026-12-09, not bisected); `nest_family_test` 6 of 36; the six-route `first_loop_e2e` on main and on row 2's branch; is the replay-hash failure a determinism bug? |
| 5 | PARTS-1 audit and species (PART-1) | `art/parts-exemplars` | `parts-exemplars.md` | `parts-exemplars-result.md` | Codex built eye, grip claw, mouth, horn; owner: eye, claw, horn A/B/C "tienen bastante buena pinta, salvo la boca". Audit in progress: Godot renders, eye sink fix, species wearing the new eye, claw and horn (species keep the old mouth). **Next:** finish the species lineup before / after, suites, audit section |
| 6 | PARTS-2 lots A and B audit (PART-2) | `art/parts-valley-ab` (from `-a` + `-b`) | `parts-valley.md` | `parts-valley-A-result.md`, `-B-result.md` | Codex built pua, tail_spike, placa, cresta, romo, jaw_nipper, tail_hammer, leg_sprinter (CPU previews only). Claude's read of the boards: pua, placa, cresta clearly better; `leg_sprinter` unchanged; `jaw_nipper` worse (pincers hidden under a ball); `romo` covers the head. **Next:** render each in the game on three bodies, confirm or contradict, fix integration, suites on the combined branch |
| 7 | PARTS-2 lot C: mouth from a skull | `art/parts-mouth-skull` | `parts-valley.md` | `parts-valley-C-result.md` | half done by Codex (usage limit); board `docs/evidence/parts-valley/C/board-wip.jpg` reads as an animal's muzzle, still flat. **Needs the CC0 scans**, which are not in the repo: fetch them again from the mirror in `docs/RESOURCES.md` (Smithsonian section; baboon cranium and mandible) into a folder outside the repo |
| 8 | ALPHA-6 rest of the play notes (AL-8) | `game/alpha-notes-rest` | `alpha-notes-rest.md` | `alpha-notes-rest-result.md` | **finished**, suites green, not merged, nothing seen on a GPU. Waits for review and the owner's OK to merge |
| 9 | Island ISL-B, ISL-C part A | not created | `isl-b.md`, `isl-c.md` | none | **not launched: waits for the owner** (does "remaining tasks in parallel" lift A241.2, no island code before the alpha?; caldera size; who may climb the wall) |

After rows 1 to 6: merge main into each, run every suite plus `make proof` and `make eval-*`, merge what the owner approved, `make ship`, and tell the owner the editor is ready to look at.

**A cloud machine cannot do:** anything on the owner's RTX (colour, night light, frame rate, `make island-bench`); read the owner's play notes (`~/.local/share/primigenia/feedback/notes/`, never committed) or the reference folder `~/Desarrollo/cpore-refs/`; open Blender for the owner. It needs Godot 4.7.2, a C toolchain and Blender 5.3 already present (no installs without the owner's OK), software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`, `--audio-driver Dummy`). Codex `gpt-6.3-astra` answered on 2026-12-20 and hit its usage limit that night.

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
