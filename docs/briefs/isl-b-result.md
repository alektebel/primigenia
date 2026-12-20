# ISL-B result: the draft island loads, nothing lives in it, and it is measured

Branch `island/isl-b-measure` (worktree `cpore-wt/isl-b`), from `claude/v0.1-restore` (not behind it, nothing to merge in). Not merged. Pillars: exploration pulls you (4), a world that looks real at 60 fps (5). Launch gate: A247 (owner 2026-12-20).

## Decision table (starting values from the brief; the owner decides)

Every CPU number below was taken on a machine with load average 12 to 15 on 16 cores (other agents), so times are upper-ish bounds. **No GPU frame number exists yet: that is the owner's run (bottom of this note).**

| Number | Measured | Target | Verdict |
|---|---|---|---|
| Frame p95 at V1..V4, RTX high tier | **not measured** (agents never use the GPU) | <= 20 ms each | open: owner's run |
| Draw calls / triangles in frame (hardware independent) | V1 858 / 1.14 M, V2 599 / 0.96 M, V3 1025 / 1.04 M, V4 1137 / 0.94 M (greybox valley, same spots' analogues: 117 / 1.5 M, 34 / 1.2 M, 46 / 1.5 M, 238 / 1.8 M) | none given | the island has 5 to 30 times the draw calls of the valley and fewer triangles; the cost to watch on the RTX is draw calls (CPU side) |
| Cold generation, C (terrain + climate + trunks), n 2048, default erosion | 108 s and 123 s in Godot; native `terrain_cli` 112 / 122 / 130 s (hash only) and 174 s with `--climate` | <= 120 s on the owner's desktop, else ship baked (G3) | **borderline on this loaded machine; probably under 120 s on an idle desktop, not proven.** Baked is cheap: the cache file is 33 MB |
| Cold total in Godot (generate + maps + save) | 132.7 s (generate 123.1, surface maps 1.1, visual maps 3.2, save 0.9) | same | as above |
| Island build after terrain (cache hit, llvmpipe) | 19.3 s of build (water 6.2, **props_flora 11.5**, rivers 0.7, nav_warm 5.0 on a worker, grass 0.15, terrain meshes 0.07, stage 0.2, player 0.3); 26 s from `set_island` to first frame | none | not a gate, but water and flora are the two phases that scale with the island |
| Warm load (cache hit, `load_entry`) | 0.33 to 0.65 s | <= 5 s | **pass** (the island build above is the other part of "load") |
| Resident RAM after the island is built | 2,440 MB under llvmpipe (greybox valley under llvmpipe: 1,724 MB); **716 MB headless** (no renderer copies); cold generation peak 976 MB | <= 2 GB | **unknown on the RTX**: llvmpipe keeps GL buffers in RAM, headless has none. The owner's run prints the real `rss_after_island` |
| Valley probe at 7.8 m cells | **fails** (table below) | passes | **fail in all three variants and 3 seeds**, for two different reasons |

Counts: 32 x 32 = **1,024 chunks** (500 m each); sim fields 135 MB (height, flow, sediment, water, material, river, surface, relief, climate, biome, veg, trail, trunks); visual grid 4096 x 4096 (factor 2), 50 MB; **34,801 trunk records**; grass 252,000 blades (the default); 39,219 nodes in the scene (rendered run); cache file 32.8 MB (zstd).

### The options (what each costs; I recommend none)
- **(a) Whole island at n 2048 as is.** Costs nothing more to build. The island loads, looks like an island (stills below) and runs at 1,000 draw calls. It does not hold the nest valley: see the probe. Cold generation ~2 min on a busy machine (ship baked: 33 MB).
- **(b) 2048 plus a finer grid for the crater (the ISL-C window, or the exact slot).** Keeps the outside at 7.8 m and gives the valley its 3.1 m cells. Costs the window machinery of ISL-C and a second field for the sim; topography §1.1 and §4.2 are the source of the cost estimate. The probe says this is where the valley needs the resolution (pass floor 1 to 2 cells; ledge of 6 m authored).
- **(c) G1: n 4096 baked.** 3.9 m cells everywhere; four times the maps. The terrain tool limit is `CP_TERRAIN_N_MAX 2048` today (`terrain.h:27`), so this also needs the C change (TOPO-1). Memory scales by 4: the sim fields alone would be ~540 MB, the visual grid 200 MB at factor 1.

## How an authored island reaches the screen (half a page)

`tools/island/pack.mjs` turns the island JSON into an ISL1 blob (integers only; limits 96 features, 32 marks, n <= 2048 in C). `TerrainCache.game_params(seed, id)` loads that blob (`greybox`, `star`, now `draft`) into the generator params; `resolve()` puts the blob's id and hash into the key and `cache_path` names the file `island-<seed>-t<ver>-r<prep>-g<generator stamp>-i<id>-d<hash>-c<climate ver>-<digest>.bin`. A miss calls `CporeTerrain.generate` (one C call: terrain with erosion, climate maps, biome, veg, game trails, flora trunks) and then `TerrainData.prepare` (surface and relief maps, then the visual height grid at `visual_factor(n)`: 4096/n clamped to 2..4, so 2 at n 2048). The entry is saved (zstd) and `Game.set_island` builds `TerrainData` (textures). `island.gd` then builds, per phase: terrain chunks (a `cps x cps` grid of 64-cell chunks sharing five LOD grid meshes, height read in the vertex shader), water, rivers, grass (252,000 blades around the player), the stage (C world, nest search, setup), flora and props (`props.records_for` over the sim trunks), creatures, UI, shader warm-up. `Game.island_choice()` picks the id from `settings.island` (`auto` means greybox for the first loop, else Star massif).

Sized for a 1.6 or 3.2 km island and likely to strain at 16 km (found by reading, then confirmed where noted):
- `StageSetup.BOUND = 195 m`: the nest search box and the encounter radius. Fine for the valley, wrong for anything else; the C world's own bound is `half - 2 cells` (~7,984 m).
- `camera.far = 12000` (`island.gd`): from V4 (-3000, 3000) the far corner is 15.5 km away, so far ground is clipped. Not seen in the stills (haze) but real.
- LOD thresholds top out at 3.8 km (`terrain_chunks.gd`), so beyond that every chunk is LOD 5/6: with 1,024 chunks that is 1,000+ draw calls at V3/V4 (measured).
- `chase.strategic_distance = size_m * 0.85` = 13.6 km.
- Water (6 s) and flora (11.5 s) build phases are serial and scale with area; `Rivers.chains` and `Water.lake_arrays` walk the full n x n grid.
- Generation time: erosion at 48 stream iterations, 80,000 droplets, 8 thermal passes on 4 M cells.

## What I built (all dev-only, default game unchanged)

- `make island-pack` and `island-pack-check` now pack and verify `godot/game/data/islands/primigenia-draft.isl` (79,440 bytes, crc f4b01c53). The blob parses (`CporeTerrain.island_info` through `TerrainCache.draft_blob()`, and `terrain_cli hash --desc`: hash `77a9d40e95d6cbd9`, identical in 4 runs).
- `TerrainCache.game_params(seed, "draft")` (no params overridden, so the caller's erosion tuning applies: see "What broke"); `Game.island_choice()` accepts `draft`; `Game.flyover`; `Game.pack_enabled()` is false in flyover.
- CLI `-- --island=draft --flyover` (`main.gd`): `persist_settings = false`, wild, herds, secrets, first_loop, pack and the ambient fliers off. The player's body exists, hidden; the HUD layer is hidden. `godot/devtools/fly_camera.gd`: WASD along the view, Q/E down/up, mouse look (click captures, Esc releases), Shift x6, Ctrl x0.15, wheel changes speed. Release exports drop `--flyover` and `--island` (`cli_args.gd`) and `install()` refuses a non-debug build.
- `island.gd`: two one-line guards (`player_pos` follows the fly camera in flyover so grass and flora focus follow it; no visual family). `greybox_landmarks.gd`: `read(blob_path)` takes an optional path (default unchanged).
- `godot/devtools/tools/island_bench.gd` (the four viewpoints are the `SPOTS` table, reusable), `island_valley_probe.gd`, `island_stills.gd`.
- Makefile: `island-bench` (owner), `island-bench-sw`, `island-valley-probe`.

No C change, no snapshot, event or stage-version change. **No existing assertion changed.**

## Generation and memory numbers (commands)

```
node tools/island/pack.mjs data/islands/primigenia.island.draft.json godot/game/data/islands/primigenia-draft.isl
python3 <time wrapper> build/terrain_cli hash --desc godot/game/data/islands/primigenia-draft.isl --n 2048 --seed 1     (3 runs)
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 640x360 \
  --script res://devtools/tools/island_bench.gd -- island=draft tier=sw seconds=6 warmup=1 cold=1 cache_dir=build/island/cache-cold
```
(`/usr/bin/time` does not exist here; a Python `resource` wrapper gave wall and peak RSS.) Native `terrain_cli hash`: 121.9 s, 130.4 s, 112.0 s wall; peak RSS 122 MB; with `--climate` 173.8 s wall, 147 MB. Godot cold, one process: RSS 359 MB at start, 534 MB peak after generate, 814 MB after the maps, 976 MB peak after the cache save, 2,440 MB after the island is built (llvmpipe). Headless (no renderer): 159 MB at start, 716 MB after the island. Cache file 32.8 MB. Warm `load_entry`: 646 ms (the cold process), 325 ms and 462 ms (later processes). The generate step is one C call; I did not split terrain, climate and flora inside it (the native `--climate` run suggests climate adds roughly a third on top of terrain, but the machine was too noisy to claim it).

## The valley at 7.8 m cells (`make island-valley-probe`, JSON and flood maps in `docs/evidence/island/isl-b/`)

Three variants of the draft because the draft's `erosion` block is `{stream_iters 0, droplets 0}`, which the C generator reads as "not set" (the desc overrides only non-zero values), so the game's defaults run: **stream 48, droplets 80,000, thermal 8, coordinate warp 240 m, rivers, caves, sea cliffs.** `topography.md` §1 says a warp moves a channel "so a 12 m slot does not stay where it was drawn" and the greybox runs with warp 0 for that reason.
- `default`: what the flyover and the bench load.
- `nowarp`: only `warp_m = 0`.
- `shape`: the greybox recipe (warp, rivers, caves, sea cliffs, every erosion pass off): only the grid resolution is tested.
The ring is the draft's "V Cliff crest shelf" (r 1571 dm x 0.156 = 245.1 m), the pass direction is nest to Pass out (east), both read from the island, not guessed. The greybox row is the same code on the greybox (n 512, 3.125 m) and reproduces FL6a (face 72 to 78 deg, ledge 19 to 21 m, pass walks, sealed = 0).

| | greybox (s1/7/42) | draft `shape` (s1/7/42) | draft `nowarp` | draft `default` |
|---|---|---|---|---|
| pass floor, cells at the 7 stations guard→out (s1) | 3,3,3,3,4,4,5 | 1,1,4,7,13,15,19 | same as shape | 2,3,7,9,13,15,19 |
| `can_walk` guard→out and back (r 0.85) | yes, yes, yes | **no** x3 | **no** x3 | **no** x3 |
| flood from the nest, exterior cells reached, pass open / sealed | 3 / 0 (all seeds) | **0 / 0** (the nest cannot leave: the pass does not walk) | 0/0, 37/37, 23/23 | 35/35, 0/0, 51/51 (**leaks that sealing does not stop**) |
| crossings off the pass | 0 | 0 | 0, 3, 35 | 4, 0, 16 |
| inner face minimum (FL6a wants >= 55 deg) | 77.6, 74.4, 71.9 | 66.1, 64.2, **2.4** | 65.2, **13.2**, **3.4** | **1.1**, 43.3, **2.4** |
| ledge rise (>= 14 m) | 19.1, 20.0, 21.2 | **0.8, 0.0, -2.1** | 0.8, 0.4, -1.9 | 4.4, -0.2, -0.2 |
| goat path walks / max grade (<= 0.35) | yes / .23 .23 .30 | yes / **1.15**, .33, .26 | yes / **1.08**, .33, .29 | **no** / **1.37**, .26, .29 |
| nest sites found | 2, 2, 2 | 2, 2, 2 | 2, 1, 2 | 1, 2, 2 |

Reading it, with the two causes kept apart:
1. **Resolution.** In `shape` (no warp, no erosion) the cliff ring holds on two seeds (66 and 64 deg) but the pass is 1 to 2 cells wide for its first ~60 m and the C walk rule refuses it both ways: a 12 m slot is 1.5 cells. The 12 m ledge (authored r 38 dm = 6 m) is one cell: the ledge rise reads 0 to 1 m.
2. **Authored content, not resolution.** The draft's ledge top is 9100 cm over a gentle ring of 8500 cm: **6 m**, below FL6's 14 m even on a perfect grid. And with the default tuning (warp 240 m, erosion on) the ring leaks on seeds 1 and 42 and the goat path does not walk on seed 1: the same blob does not make the same valley twice.
So 2048 is **not** enough for the valley as drawn; the greybox's 3.125 m cell is. Whether a window of 3 m cells (b) or 4096 (c, 3.9 m) is enough is not measured here (3.9 m is still above the greybox's 3.1 m).

## What broke, and the fixes behind the dev flag

- Nothing blocked loading. The first cold run needed only the loader fixes below.
- `fly_camera.gd` cannot name the `Game` autoload when a `--script` loads it (compile error); `install(island, game)` takes it as a parameter.
- `stage_ui` is a `Node`; the HUD hide uses its `ui` CanvasLayer.
- The draft **loads with the caller's erosion and warp** (above). I kept that because the brief says to; the owner may want the draft's params to zero warp (the greybox does). This changes what the owner sees, not the cost.

## Stills (`docs/evidence/island/isl-b/`, software GL, JPG; I looked at each)

`draft-V1-nest.jpg` .. `draft-V4-aerial.jpg` (1280x720), `relief-map.jpg` (hill-shaded, 32 x 32 chunk grid, four spots), `flypath-sheet.jpg` (8 frames, V1 out through the pass, over the gorge, up to V4). What I saw, plainly:
- The island reads as an island: sea edge, two craters, the snow-capped volcano, lakes, the rock-wall valley at the nest. No holes, no seams at chunk borders, no missing far ground in these views.
- **V3 is badly framed as specified:** the eye 30 m over the summit, looking east at (2000, 0), stares into the volcano's own white slope: a wall of snow texture, no island in view. The summit mark sits on a rim or the cone blocks the view. The spot table needs another look-at or a point on the lee side before the owner's run means "worst far field".
- The snow cap has dark zigzag streaks (V4, flypath 5 to 8) and the mid slopes show long terraces (flypath 3): texture/material artefacts of the terrain shader at this scale, not geometry.
- Flypath frame 2 has a large dark wedge at the right edge near the pass (a rock or a trunk very close to the camera, not identified).
- Water in the middle distance is a pale milky white-green (llvmpipe; judge on the RTX).
- Pop of LODs, grass distance and the sky were not judged (stills only).
The Handoff below lists what I did not verify.

## Other checks

- **The alpha's valley is byte for byte unchanged.** Before/after: `first_loop_e2e` seed 1 world hash `216b5a005d5a84f4` both times; `first_quest_e2e` seed 1 hash `842cb0e89089d1c4` both times; `docs/evidence/first-loop/fl6a-metrics.json` (terrain hashes of the greybox at seeds 1, 7, 42) unchanged by `make godot-first-loop-valley-check`; greybox `terrain_cli` hashes b59d5bb28b92f0cf, 6f9cb5608470ac1a, f7e7642010767b23. Seed 7 "before" did not finish (see Handoff).
- Suites: `make island-pack-check` ok; `make island-test` ok; `make godot-test` 4623 checks, 0 failures; `make godot-first-loop-valley-check` 388 checks, 0 failures; `make alpha-tools-test` ok; the alpha `make bench` smoke (BENCH_SECONDS=0.5, 640x360) runs, exit 0; `make -k test` (C suites) had passed everything up to `routes_test` when I stopped waiting (no failure printed; it was still running; no C file changed on this branch, so the known `tests/test_routes.c:79` is the only expected red). The real flyover path `-- --island=draft --flyover` under xvfb entered the island ("island entry (flyover): 125746 ms" on a loaded llvmpipe, no errors) and left `~/.local/share/primigenia/settings.cfg` byte-identical (run with `XDG_DATA_HOME` in scratch for the cache).

## The owner's RTX run (about 6 minutes the first time, 3 after)

```
cd <repo>   # the isl-b worktree, or main once merged
DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only make island-bench
```
Forward+, Vulkan, 1920x1080, 10 s per viewpoint after 2 s warm-up. The first run generates the island (~2 min) and caches it in `~/.local/share/primigenia/terrain` (33 MB); it also writes one JPG per spot. Output: `docs/evidence/island/isl-b/bench-draft-high-<host>.json` and `.md`.
**Read:** the `p95 ms` column of the four rows V1..V4 in the `.md` table (target <= 20 ms each; also look at `GPU ms`). Then in the JSON: `load.cold_total_ms` (target <= 120,000), `load.warm_load_ms` (<= 5,000) and `load.rss_after_island.vm_rss_mb` (<= 2,048). Fly it yourself with `godot --path godot -- --island=draft --flyover` (same launch variables, plus `--rendering-method forward_plus --rendering-driver vulkan`).
Caveats: V3 is mis-framed (above): read its number as "snow slope in front". Do not use the llvmpipe numbers in `bench-*-sw-*` as frame rates; use their draw call and triangle counts.

## Handoff

State: all work committed on `island/isl-b-measure` (two WIP commits plus the final one); nothing running that I own except possibly the flyover smoke test (timeout 600 s). Not merged, not pushed.
- Done: steps 1 to 7 of the brief; table, probe, stills, bench, command.
- Not verified: any GPU frame time, real RTX RAM, Forward+ rendering at all (Compatibility/llvmpipe only); the flyover with a real mouse and keyboard (the input path in `fly_camera.gd` was only compiled, the scripted path was run); `first_loop_e2e` seed 7 and 42 before/after (my seed 7 baseline run stalled on a loaded machine and I stopped it); whether generation is under 120 s on an idle desktop; the three variants beyond seeds 1, 7, 42; V3 as a far-field test; ISL-C's window (not started).
- Known leftovers: the V3 look-at; the draft's default params (warp, erosion) are a choice for the owner; ledge of 6 m is draft content.
- If the machine was off: `git status` in `cpore-wt/isl-b`; caches are in `build/island/cache*` (ignored) and the scratch ones are disposable.
