# Status

Updated 2026-12-20 (night, local session). Rewritten at the end of every session; keep it to one page. **Not pushed since the morning push:** main after c4cdf7e1 and the branches `art/parts-all`, `art/parts-mouth-skull`, `fix/editor-pass-2`, `island/isl-b-measure`, `island/isl-c-caldera`. No agent is running.

**No fixed day for the alpha (A241): private, the valley alone; it ships when the owner has finished the prologue in the package and says go.** Agent cap: 6 Claude implementation agents (`CLAUDE.md`). Claude quota is not a reason to hold back agents. The owner reviews 3D work as rotating videos in a page, not Blender files.

## Finished branches waiting for the owner's OK to merge (3: at the work-in-progress limit)
| Branch (worktree under `cpore-wt/`) | What | Checked | Open |
|---|---|---|---|
| `fix/editor-pass-2` (`editor-pass-2`), brief `editor-pass-2.md`, test ED-2 | Picking order parts > spine, contiguous spine (`_close_chain`), budget refusal (was 835 of 320 DNA), eyes removable, hover names, every wait skippable (`ui/skip_gate.gd`), map marks, never-stuck proof (4,546 states, stages 11-13 of `make proof`) | first-quest 27/0 hash 842cb0e89089d1c4; play 251/0; proof OK; studio 909/0; godot-test 4666 with 1 time-limit failure under load (W13 10.3 s vs 10), not rerun alone | Owner: refuse a body without mouth or legs? (guard panel not built). Nothing seen in a window or with a gamepad |
| `art/parts-all` (`parts-all`, tip a770fa8d), tests PART-1/2 | Twelve parts redone + the skull mouths merged in (off: `Exemplars.NEW_MOUTH`, `exemplars.gd` line 6) + proportion heuristic (`creature/part_proportions.gd`; owner: "ojos demasiado grandes y craneos demasiado pequeños") + draw calls 763 -> 381 (main 515) + seams of romo and jaw_nipper + looks of Rondo, Acechalunas, Garfio, Merodeador (`Exemplars.SPECIES_LOOK`) | All suites pass with the switch off, first-quest hash equal to main | **With the mouth on, one studio test fails**: the editor's `anchor()` does not follow the welded head end (an eye dropped on the head tip lands under the muzzle). Fix after the editor branch merges (same code). Bite, eat, sing never watched with the new mouth. Owner has not chosen a mouth |
| `island/isl-c-caldera` (`isl-c`), briefs `isl-c.md`, `isl-c2.md`, `isl-c3.md` | Caldera with the crater inside, three rounds. Greybox byte-identical (seeds 1, 7, 42). Round 3: starter, 2-leg, 3-leg, hoof bodies reach no crest; crater sealed for every body | island-pack-check, island-test, `make -k test`, proof exit 0 | **Do not merge.** Light clawed 4-leg body fails the zig-zag climb on the north sector (1/5): the 6° gap between the starter (51.6°) and the claw limit (57.8°) is narrower than the terrain noise on the 3.1 m grid. Sealing made the crater crown a fence again (W4 54.8 %, W5 66 %); caldera W5 43 %. Needs an owner decision: grip table, or climbing costs stamina (`isl-c2.md` 3b). Any data edit needs recalibration (Handoff in `isl-c3-result.md`) |

Also finished: `island/isl-b-measure` (`isl-b`): draft island loads behind `--island=draft --flyover`; the nest valley does not survive at n 2048; GPU bench left to the owner (`make island-bench`, read p95 ms <= 20).

## Main (`claude/v0.1-restore`)
- DESIGN up to **A247** (island code may start before the alpha, caldera 2 km).
- Merged 2026-12-20: backlog, ALPHA-5, EV-3 (cloud job; its "owner OK" is unverified), `integrate/alpha-rest` (QA-1 red tests + ALPHA-6 notes), `fix/eval-notes` (QA-2: eval-notes 4/4 without the owner's files, a skip now fails, compiler-order fixes in aqua.c, land.c, world.c with hashes unchanged).
- Suites on main: `make -k test` exit 0; godot-test 4666/0; play 251/0; first-quest 27/0 (tick 7398, hash 842cb0e89089d1c4); alpha-release 32/0; devtools 6791/0; studio 909 + 300/0; actions 555/0; proof OK; eval-dna OK; eval-notes 4/4. Launch hash gcc 839990135bd3ecbe; clang not installed here.
- Package: `cpore-wt/alpha-rest/build/ship/primigenia-linux/` (and `-windows`, never run), built from `integrate/alpha-rest`. It has none of: QA-2, the editor second pass, the new parts.

## Media for the owner (local, not committed)
- Turntable page: `cpore-wt/parts-all/build/parts-review/turntables/index.html` (mouths first, parts, species, "Proporciones", "Especies con la boca nueva"); `make parts-turntables`.
- Clips for X: `cpore-wt/parts-clip/build/x/` (`x-piezas`, `x-criaturas-valle`, `-4x5`, `x-antes-ahora`); script `tools/media/x_clips.py` and `godot/devtools/tools/parts_clip.gd` are uncommitted in worktree `parts-clip`. Claude's read: `x-piezas` best; the valley shows flat ground and the wall; antes/ahora does not show the difference (redo as close-ups on the clean stage).
- Caldera review pages: `cpore-wt/isl-c/docs/evidence/island/isl-c3/review.html`.

## Next, in order
1. Owner OK, then merge `fix/editor-pass-2`, then `art/parts-all` (merge main into it first; expect conflicts around the studio and `creature_view_real.gd`).
2. Fix the editor anchor for the welded mouth; watch bite, eat, sing with it; then build the package "with every fix" the owner asked for, new mouths ON in a test build only.
3. Caldera: owner decision above, then round 4; step 10 (prologue on the caldera) after that.
4. Push (the repository is public; the owner has not said whether to make it private).

## Waiting on the owner
- **Merge OK** for the editor and the parts branches. **Mouth**: is the `starter` (dog-skull) mouth accepted, and the other seven looks?
- **GPU power cap**: the RTX 5060 is held at 15 W of 60 (`nvidia-powerd` disabled and inactive), which explains the stutter. Owner runs `sudo systemctl enable --now nvidia-powerd`; then re-measure frame rate (the 23 fps figure may be this cap).
- A relative's first run (2026-12-20): "it must be skippable" (done on the branch), "confusing where to go" (two map fixes on the branch), bars, budget, eyes. Which build they played is unknown.
- Caldera: who may climb; stamina cost for climbing; the old Coloso has no body.
- X clips: which to post, redo or not.
- Older: body without mouth or legs; starter two or four legs; what eyes give; raider mound without dashing (A243.5); first-loop pacing windows; design notes (three verbs, timeline, cold at night, after-prologue view, grass density); repository public or private; `ci/actions` branch; menu images' origin; name in credits; itch account; Windows tester; feedback address; CBMC and rcedit installs; the other 39 parts.

## What nobody has checked
- Nothing since the owner's play of 2026-12-19 has been judged on the GPU at full power. No new part or mouth has been seen in the running game. No real Windows PC has run the package.

## Leftovers to remove (`git worktree remove --force`)
`cpore-wt/_ev3-pkg-dbc582f1`, `turn-base`, `prop-base`, `parts-all-base`, `parts-clip-main` (keep `parts-clip` until the X clips are settled).

## Next free ids
Decision **A249**. Events next free **44**; snapshot on main **26** (taken), next free 27. CP_STAGE_VERSION 9. Terrain version 5. Tracker tests: ED-1, EV-1, EV-3, QA-1, PART-1, PART-2, AL-8, ISL-B, ISL-C exist; **ED-2 still to add**, and results to write on PART-1/2, ISL-B/C, QA-1.

## Session gotchas
- Owner launch (only when asked), package: `cd <package dir> && DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only ./primigenia.x86_64` (it relaunches itself on Vulkan Forward+). Notes land in `~/.local/share/primigenia/feedback/notes/`.
- Software renders are slow under load (0.18 fps at 1080p with load 30); two `make godot` builds at once break the shared godot-cpp build.
- A suite failure under load is rerun alone before it counts. Capture exit codes and the "checks, failures" line, not `tail`.
- Kill only recorded pids. Tracker artifact slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests`. Run `python3 tools/decisions/check.py check` before committing the register.
