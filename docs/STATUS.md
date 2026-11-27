# Status

Updated 2026-11-27 (session wrap-up, owner shutting the PC down). Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 93 % of the weekly Claude quota and resume from this file. Older history: git log of this file.

## Focus: the alpha (A177, A178), `docs/plans/alpha.md`
Prologue on the dressed valley + first biome, 45-60 min, Windows and Linux, private itch.io page after the owner's fast-mode fun gate. Pillars: `docs/VISION.md` (new, draft for the owner to mark up; length targets: main path 6 h, everything 20 h, v1 3-5 h). Lanes and dates: alpha.md "Queue and timeline" (itch.io alpha about 2026-12-10..14).

## Merged this session (main `claude/v0.1-restore`)
fix/fl1-suites b7f02f69 (A173), game/first-loop-6a e57f2078 (closed valley, pass, ledge, sinkhole; A174; godot-test 2700/0 after merge). Docs: DESIGN A173-A178, VISION.md, plans/alpha.md, AGENTS.md points to VISION.

## In flight (each agent was told to commit WIP; restart fresh agents from the brief if a report never arrived)
| Branch / worktree | What | State |
|---|---|---|
| `game/first-loop-2` / first-loop-2 | FL2 breakable raider nest (snapshot 18, event 34) | WIP 61342fe6 committed by Claude at wrap-up (agent gone); needs final e2e rerun seeds 1/7/42, then owner tries it |
| `sim/speeds` / speeds | faceoff-1: speeds 1.98/6.01/9.01 m/s, M 2.16, path speed cap (`cp_steer_path_speed`); routes 294/293/294 | done; 1 play-test fail (pounce impact 6 frames early) handed to faceoff-2; merges **together** with face-off |
| `sim/faceoff` / faceoff (from sim/speeds) | faceoff-2: face-off rules in C (snapshot 19, CP_STAGE_VERSION 6, event 37 unused; flag CP_STAGE_FLAG_NO_FACEOFF = old rules), spit 16 m, charge from 20 m (A174), Garfio hp 1.088 + join base 24: alone 47.5 %, 1 friend 76.5 %, idle+friend 8.5 %; FO1 player facing-away 0 %, backward 0 %, edge exits 0; `make faceoff-test` in make test | **WIP 5eb39fa4** (libcpore builds). Open: expose `cp_combat_move_ticks` in cpore_world.cpp → action_feed.gd; pounce fix (hold impact tau for dash moves until the C hit, action_layer.gd); full gates; Golden change (world-* hashes, 9 scenarios); mirror balance (starter bite ~10 % weaker without momentum damage: owner decides); wild spitters still face away 14-57 % (faceoff-3) |
| `lab/biome-look-1` / biome-look-1 | mesa/canyon lab (Codex), not alpha | committed bd23277b..9e0c00ba; shape within 0.03 mm, 409.6 px/m; no rendered stills (Xvfb failed in Codex); 20 commits behind main; owner: `godot --path godot/labs/forest_real --rendering-method forward_plus res://bl_play.tscn`, keys 1-6, F3 |
| `dev/alpha-tools` / alpha-tools | AL-0 `--fast` (2x, beat timers, `fast hatch/befriend/raider/pass`), AL-5 `make bench` (old core bench is `make core-bench`) | committed 53ba9973; godot-test 2700/0, devtools 1876/0, alpha-tools-test 0 fails; counters real under a renderer; owner tries fast mode and runs the bench, then merge |
| `look/i1-1-tier` / i1-1-tier (from dev/alpha-tools) | I1-1: engine-lit Forward+ tier, grey switch, bench GPU ms | worktree ready 49f89b47 (plan merged, .so copied); steps 0-7 not started: next agent starts here |
| `plan/i1` / plan-i1 | I1 plan + briefs i1-1..4, frame budget 14.5 ms of 16.6 | committed 971ae7bd; 10 owner questions, defaults used |
| `lab/forest-real-2` / forest-real-2 | forest round 2 (water, banks, grass, clutter, bark) b6965f9b | owner: "pretty good"; lab only, source for I1 |

## Next (alpha.md order)
Lane A: finish faceoff-2 (open list above) → faceoff-3 → faceoff-4, then merge speeds+faceoff. Lane B: FL4 → FL7 (+ AL-3: 3 allies on every evolution, portraits right) → FL3 → FL5 → FL6 giant. Lane C: I1-1..4 → creature notes (#85e0f1 textures, #12807c spine beads) → AL-7 Windows build → frame fixes → suites. Codex: prologue bot run, failing suites, export/butler scripts. Grey box kept as playability map (`--grey`).

## Waiting on the owner
1. Run the bench on the RTX (once committed): `cd ~/Desarrollo/cpore-wt/alpha-tools && __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only make bench BENCH_GODOT_ARGS='--rendering-method forward_plus --rendering-driver vulkan --resolution 2560x1440'`. Gate for I1: bare valley was 45 fps / p95 32 ms.
2. Install `mingw-w64-gcc` (owner said yes) and the Godot 4.7.2 export templates (AL-7). Optional: `vulkan-swrast`.
3. Mark up `docs/VISION.md`; answer or accept the 10 I1 defaults (`docs/plans/i1-forward-plus.md` §7).
4. Try and merge/close: dev/throw-test, game/fly-click, creator/feel, anim/physics-body, ui/start-planet (52 MB > 40 MB), ui/stats-tile, sky/h2, plan/diet-energy (18 questions).
5. Later: create the free itch.io account (only after the fun gate).

## Known issues
- `make test`: only routes seed 7 shard-2 (293/294) fails. Still failing after fl1-suites: render x2, heights timing, one lineage case, rock-stretch medium tier, wasm (needs emsdk).
- Agents can't see Forward+ (no Vulkan ICD for CPU); every look value is retuned on the RTX.
- Mesa forest lab is heavy: 2,000-3,800 draw calls, +130 MB textures.

## Next free ids
C events: **34** used by FL2 (35 raid, 36 beat reserved FL2/FL3), **37** face-off, **38** giant (FL6). Snapshot: **17** on main; 18 FL2, 19 face-off, 20 FL6. `CP_STAGE_VERSION`: 4 main, 5 speeds, 6 face-off. Terrain version 5. DESIGN up to **A178**.

## Session gotchas
- Owner launch: `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path <proj> --rendering-method forward_plus --rendering-driver vulkan`; record the real godot pid (ps), not the bash wrapper, in `cpore-wt/_agent/owner-*.pid`.
- Codex can't commit (read-only index): a Sonnet agent reviews and commits its work. Opus "Plan" agents are read-only: Claude writes their files.
- In-game notes of the valley walk live in `cpore-wt/first-loop-6a/feedback/notes/` (git-ignored).
- Ojal creature concept page: https://claude.ai/artifact/SCwZVtC3jQVEeMVc31UBks (A176).
