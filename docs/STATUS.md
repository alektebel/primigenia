# Status

Updated 2026-11-28, end of session 3 (resume tomorrow). Rewritten at the end of every session; keep it to one page. Older history: git log of this file. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file.

## First thing tomorrow: finish the big merge into main
`lab/loop-lab-1` **4c2932a0** holds everything finished, and the owner approved merging all of it into main ("merge everything that could be needed to merge"). It contains:
- FL2 nest, FL4 grazer beats and FL7 siblings, slots, recruit/disband and the right-side portrait panel (AL-3);
- the loop lab, LL-1: fight arena, song arena (sing a 3-note echo, Tab, keys 1-3), recruit with U;
- own-species recruiting (a sent-home sibling recalled with U; kin join on U without a song);
- the C trees (`look/painted-1`, style C, A189) around the arenas and in the valley;
- I1-2 realistic ground (which carries `dev/alpha-tools` --fast and `make bench`, `look/i1-1-tier`, and plan/i1);
- plan/pack-roles.

**Steps:**
1. Rerun the gates on 4c2932a0: make test (accepted failure: routes seed 7 shard-2), make godot-test, devtools, actions, play-test, alpha-tools-test, first-loop e2e 1/7/42, test_arena.gd. Only song-test and part of make test ran before the stop.
2. Take software-GL stills: the valley with C trees on realistic ground, plus each arena. The trees are not yet confirmed on screen after the merge.
3. Merge `--no-ff` into `claude/v0.1-restore`, then open the build on the RTX for the owner.

## Merged to main this session
speeds + face-off 1-4 (89f4354b; owner happy, A191); plans: loop-lab (A191-A194), world-atlas (A195), topography (A197). DESIGN A190-A197.

## Decisions this session (A190-A197)
| Row | Decision |
|---|---|
| A190 | world loads behind the main menu, with a camera fly-in to start |
| A191 | face-off tried and liked; an isolated loop lab next |
| A192 | befriending is singing: pitched notes, Tab song mode, more notes from vocal organs |
| A193 | separate fight and song arenas; a fight matrix with owner labels and A/B |
| A194 | intended difficulty tiers (easy, fair, hard/techy, must-flee) and the encounter mix; late game = almost herd stage; Tab cycles scenarios, N notes |
| A195 | world atlas: the Low Song, moving giants, one exposure meter, Awakening bar default |
| A196 | giant entrances (discover far, name at contact, 2-4 s), themes from Low Song phrases, escape always allowed |
| A197 | topography: westerlies, a new `primigenia` island with the valley in the centre, 2048 grid |

## In flight / paused
| Item | State |
|---|---|
| Lore council batch (AT-2), runs in `cpore-wt/_agent/lore-atlas-runs/got/species/`, script `_agent/lore-atlas.sh` | 12 of 14 done: Vinagrón, Odrero, Trampero, Saltarroca, Hondero, Aguijón, Atalaya, Aceitera, Lanudo, Cierzo, Tizón, Arponera. **To run:** Tragarenas (stopped mid-run), Globo, then Tejedora (the web-building trapper, `_agent/lore-atlas2.sh`). Then turn the runs into lore/creatures/*.json in worktree `lore-atlas` (branch lore/atlas-batch): validate, foodweb weights, render, make lore-check. The owner marks canon. Needs NAN_API_KEY (`bash -ic`). |
| `look/painted-2` be848bb4 | paused (painted grass not chosen) |
| `lab/tree-style-approved` 1837b0be | reference for style C |

## Next after the merge
- **Owner tries:** the song and fight arenas (with C trees and own-species recruit), the prologue FL2-FL7, the RTX bench (`make bench BENCH_TIER=high BENCH_ABLATE=1`).
- **LL-2:** the fight matrix (docs/briefs/loop-lab-2-matrix.md).
- **FL3** raid, then FL5, then FL6 giant.
- **I1-3** scatter (undergrowth under the C trees) and **I1-4** water.
- **A190** menu fly-in.
- **TOPO-0** preview tool (may start before the alpha).
- After the alpha: the atlas queue AT-0..7 (docs/briefs/atlas-queue.md), the rest of topography TOPO-1..6, and the Tejedora web mechanic.
- The FL4 first-friend pacing bound is stale at A164 speeds: LL-1 moved it to 400-3600 ticks, and the owner retunes it after playing.

## Waiting on the owner
1. Play the merged build (arenas, prologue); say what feels off in the singing and fights.
2. Answer the loop-lab questions, now running on defaults: tap Tab = song mode, planted while singing, the prologue tiers.
3. Mark canon on the new atlas creatures once the lore is written.
4. Older branches, untried: dev/throw-test, game/fly-click, creator/feel, anim/physics-body, ui/start-planet, ui/stats-tile, sky/h2, plan/diet-energy.
5. After the fun gate: mingw-w64-gcc and the Godot export templates, then itch.io.

## Next free ids
C events: 34 nest, 35 raid (FL3 reserved), 36 beat (FL4), 37 face-off, 38 giant (FL6 reserved), **39 song (LL-1)**; next free **40**. Snapshots: 18 FL2/FL7 (extended), 19 face-off, 20 FL6 reserved, **21 song**; next free **22**. CP_STAGE_VERSION 6 (face-off). Terrain version 5. DESIGN up to **A197**.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan [-- --arena=song|fight]`. Record the real godot pid (from ps) in `cpore-wt/_agent/owner-*.pid`.
- Codex can't commit and can't run X, so Claude or a Sonnet agent commits its work and takes its stills.
- Lore council: run through `bash -ic` (the key is in .bashrc), with planet_canon.md and ctx/cmap json copied into the runs dir first.
- Merge trap fixed in LL-1: main's `w->running` is the gait; use `cp_stage_player_runs()`.
