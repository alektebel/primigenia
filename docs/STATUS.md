# Status

Updated 2026-11-27, end of session 2 (the owner is shutting the PC down). This file is rewritten at the end of every session and kept to one page. **Resume rule:** stop at 93 % of the weekly Claude quota and resume from this file. Older history: git log of this file.

## Focus: the alpha (A177, A178), `docs/plans/alpha.md`
Prologue on the dressed valley plus the first biome (the desert past the pass, A182), 45-60 min, a private itch.io build after the owner's fast-mode fun gate on Linux. The Windows/mingw build comes only after that gate (A181). Pillars: `docs/VISION.md` (draft for the owner to mark up).

## Look decided this session (A179-A182, A189)
- Trees use **style C, "natural painted"**: B's crown shapes with natural colours and bark. Reference build: `lab/tree-style-approved` 1837b0be (rounds 4+ on lab/tree-style 5fc88fba were not seen by the owner and are not adopted).
- **Grass and ground stay realistic** (the forest round-2 look); painted grass is off.
- Paused: painted-2 (`look/painted-2` be848bb4). Reusable parts: wind gust fronts, tonemap switch, drifts, flowers, tuft mesh, tools.
- Plans on main: `docs/plans/painted-world.md` (Fable, PW-1..6).

## Merged to main (`claude/v0.1-restore`, 17a90306)
Docs only this session: DESIGN A179-A189, painted-world plan, Ojal lore (`lore/creatures/ojal.json`, A183: swarm boss of the tall-tree forest; demo https://claude.ai/artifact/SCwZVtC3jQVEeMVc31UBks).

## In flight: every tree is clean and committed, and no agent processes are running
| Branch / worktree | What | State |
|---|---|---|
| `game/first-loop-2` / first-loop-2 | FL2 breakable raider nest (snapshot 18, event 34); the e2e nest step only prints its result until FL7 (A187) | **done** df99b859, gates green; the owner tries it, then merge |
| `sim/speeds` 34eafd45 + `sim/faceoff` / faceoff | speeds 2/6/9 m/s, face-off rules, stalk layer, faceoff-4: lock-on camera, keys relative to the foe in a lock, S+Shift sprint fix, sideways/back steps, wind-up and flee poses; Garfio hp 80→100.56 (A188): starter alone 49.5 %, one friend 73.5 %, idle 0 % | **WIP 71477b16**. Gates green (make test except the known routes fail; godot 2724, play 251, devtools 1929, actions 489, first-quest and first-loop e2e 1/7/42). Open: soak interrupted, with one failure at step 7 (far-click move marker), so rerun `make godot-soak MINUTES=1`; island checked on the Star massif only. Then the owner tries it on the RTX and **speeds and face-off merge together** |
| `dev/alpha-tools` / alpha-tools | AL-0 `--fast`, AL-5 `make bench` | done 53ba9973; owner tries it, then merge |
| `look/i1-1-tier` / i1-1-tier | I1-1 engine-lit Forward+ tier, grey switch, bench GPU ms, ablation | done 266800a3; owner runs the bench, then merge |
| `look/i1-2-ground` / i1-2-ground (from i1-1-tier) | I1-2 realistic ground PBR (A189) | **WIP bdad13fb**. Steps 0-3 done and tested (godot-test 2757/0, tiling and popping within gates). Steps 4-6 are written in one commit but not checked visually: terrain_lit wiring, wet banks, caustics, far canopy. Left: stills (pond, forest edge, 150 m aerial), first-loop e2e, play and devtools suites, light-tier diff, the heights/hash recheck against `facts-before.txt`, the evidence README, then merging main into it |
| `look/painted-1` / painted-1 | PW-1 painted trees in the game (Codex) | **no output:** the Codex process ended and the tree is clean at main. Restart it as a Sonnet or Codex task built directly on style C (copy from lab/tree-style-approved) |
| `plan/pack-roles` bcd96257 | pack-roles plan (A185, A186: cap 3→5→6→8, automatic roles, Rally call) + briefs PK1-4 | committed, not merged; 13 questions for the owner |
| `plan/i1` 971ae7bd | I1 plan and briefs i1-1..4 | committed; defaults in use |

## Next (in order)
- **Lane A:** soak rerun → the owner tries speeds and face-off → merge them together.
- **Lane B:** FL2 merge → FL4 grazers → FL7 siblings and slots, plus AL-3 (3 allies on every evolution, portraits on the right) → FL3 raid → FL5 → FL6 giant.
- **Lane C:** finish I1-2 → PW-1 trees in style C → I1-3 scatter and I1-4 water (adapted to C) → creature notes → frame fixes → AL-6 suites. After the fun gate: AL-7 Windows build, then AL-8 itch.io.
- **Tracker:** add rows PW-1..6 and PK1-4.

## Waiting on the owner
1. Try FL2 (`cpore-wt/first-loop-2`) and OK the merge.
2. On the RTX, run the bench in i1-1-tier: `make bench BENCH_TIER=high BENCH_LOOK=grey`, then `BENCH_TIER=light`, with the `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only` prefix.
3. Try fast mode, then speeds and face-off together (after the soak rerun).
4. Answer the 13 pack-roles questions and the Awakening-bar progression proposal (5 brain levels up to the hunter-gatherer stage).
5. Mark up `docs/VISION.md`.
6. Older branches to try or close: dev/throw-test, game/fly-click, creator/feel, anim/physics-body, ui/start-planet, ui/stats-tile, sky/h2, plan/diet-energy.
7. After the fun gate: install mingw-w64-gcc and the Godot 4.7.2 export templates, then create the itch.io account.

## Known issues
- `make test`: only routes seed 7 shard-2 (293/294) fails, which is accepted.
- Agents can't see Forward+ (no Vulkan for the CPU), so look values are retuned on the RTX. Software GL stills are slow: about 100 s per frame under load.
- The I1-2 agent killed pid 560488 (a godot `i1_ground_stills.gd` run) believing it was its own. If a run is missing, that is why.

## Next free ids
C events: **34** FL2 (35-36 reserved FL2/FL3), **37** face-off, **38** giant. Snapshot: **17** on main; 18 FL2, 19 face-off, 20 FL6. `CP_STAGE_VERSION`: 4 main, 5 speeds, 6 face-off. Terrain version 5. DESIGN up to **A189**.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path <proj> --rendering-method forward_plus --rendering-driver vulkan`. Record the real godot pid (from ps) in `cpore-wt/_agent/owner-*.pid`.
- Codex can't commit, so a Sonnet agent commits its work. Opus "Plan" agents are read-only, so Claude writes their files.
- Lab stills: drive `veg._process()` by hand (it settles in about 2 s). The capture settle loop never settles.
- Reference reel: `~/Desarrollo/cpore-refs/videos/painted-world-2026-11-27/` (never commit).
