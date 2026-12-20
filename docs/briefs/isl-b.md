# ISL-B: the island exists and is measured (load the draft, fly over it, numbers for the grid decision)

Pillar: exploration pulls you (4), and a world that looks real at 60 fps (5). Decisions A242.10 (order of island work: "island loads empty and is measured" comes first), A245 (the caldera; it does not change this step), A241.2 (no island code before the alpha: see the launch gate). Tracker test: **ISL-B** (new; proposed id ISL-2): the owner runs one command on the RTX (about 3 min), reads the table in the result note and decides the grid: the whole island at n 2048, or a finer grid where the valley is (an "exact slot" or n 4096, topography §1.1 and G1). Branch `island/isl-b-measure`, worktree `/home/diego/Desarrollo/cpore-wt/isl-b`, cut from `claude/v0.1-restore`.

**Launch gate (Claude, before launching):** A241.2 says no island code before the alpha. The owner's "sube a mas agentes en paralelo, para las remaining tasks" (2026-12-20) is read as allowing it for this step. That reading holds because this step adds a new island only behind an explicit dev choice and changes nothing the alpha loads. Confirm with the owner if in doubt.

**Why:** the draft island (`data/islands/primigenia.island.draft.json`: 8.3 by 8.5 km of land on a 16 km square, n 2048, 7.8 m cells) has never been loaded in the game. Topography §1.1 measured only `terrain_cli` (37 to 69 s, 196 MB peak at n 2048). Nobody knows what Godot costs for 1,024 chunks, the climate and flora maps and a 12 km far plane (`island.gd:304`, `terrain_chunks.gd` LOD thresholds up to 3.8 km). Nobody knows either whether the valley survives at 7.8 m cells. The order of island work (A242.10) needs these numbers before ISL-C part B and ISL-D.

**Scope, exactly as island-design §4 step 2 and §8.7 define it:** the draft loads as a world you can fly over, with nothing living in it. You measure generation time, memory, and frame time at four fixed viewpoints. You do not fix what the numbers show: no G1 (n 4096), no G4 (streaming), no new features, no edits to the draft's shape. If something blocks loading, make the smallest fix behind the dev choice and write it down.

Rules: `AGENTS.md`. Godot only headless or software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`, `--audio-driver Dummy`), always `timeout` and `nice -n 10`, `--check-only` first for new scripts. **Never run on the GPU: the RTX numbers come from the owner.** Kill only pids you recorded. No installs, no pushes. Evidence as JPG. No C core change, no snapshot, event or stage-version change (next free ids are in `docs/STATUS.md`; you should need none; if you do, stop and report).

## First: read how an authored island reaches the screen (half a page in the result note)
`core/include/cpore/island.h` (`cp_terrain_generate_desc`, limits), `tools/island/pack.mjs`, `godot/game/island/terrain_cache.gd` (`game_params`, `grey_blob`, the cache key), `godot/game/game.gd` (`island_choice`, `enter_island`, `persist_settings`), `godot/game/island/terrain_data.gd` (`visual_factor`), `terrain_chunks.gd`, `island.gd` (what it builds when `wild`, `herds`, `secrets`, `first_loop` and the pack are off), `godot/devtools/tools/alpha_bench.gd` (AL-5 bench, the model for step 4). Write down what is sized for a 1.6 or 3.2 km island and might break at 16 km.

## Do
1. **Pack the draft.** Add to `make island-pack` and `island-pack-check`: `node tools/island/pack.mjs data/islands/primigenia.island.draft.json godot/game/data/islands/primigenia-draft.isl`, committed like `greybox.isl`. Keys starting with `proposed` stay ignored. Check the blob parses (`CporeTerrain.island_info`, `terrain_cli hash --desc`).
2. **A dev-only way in.** `TerrainCache.game_params(seed, "draft")` loads that blob with the draft's own erosion (the caller's defaults: do not zero erosion as greybox does). Accept `"draft"` in `Game.island_choice()` only when chosen explicitly; the default stays as it is. CLI: `-- --island=draft --flyover` sets `Game.persist_settings = false`, so the owner's saved settings never point at the empty island. It also turns off wild, herds, secrets, first_loop, the pack and the ambient fliers. **No creatures; plants and grass stay**: they are part of the frame cost. The player body may exist but is hidden. A free fly camera: WASD, mouse look, Shift fast; dev builds only.
3. **Generation and memory numbers (you measure these; CPU only).**
   - Native: `/usr/bin/time -v build/terrain_cli ... --desc <draft .isl> --n 2048 --seed 1`: wall time and peak RSS. Run it 3 times.
   - Godot, cold cache: time from `enter_island` to the first rendered frame. Break it down as terrain, climate, visual maps (`visual_factor(2048)`), flora/trunks, chunk build. Also give peak and resident RSS (`/proc/self/status` VmHWM / VmRSS) and the cache file size in `user://terrain`.
   - Godot, warm cache: cache-hit load time and resident RSS.
   - Counts: chunks, sim-field bytes, visual-grid bytes, trunk records, grass instances.
4. **The bench: four fixed viewpoints** (world metres, x east, y south as the draft; eye heights are above the ground there). Make them a table in the script so later steps reuse them:
   | id | position | looks at | what it stresses |
   |---|---|---|---|
   | V1 nest | (0, 0), eye +2 m | the pass, east (250, 0) | near detail, valley walls |
   | V2 pass out | (250, 0), eye +2 m | the rock arch (1581, 232) | mid field along the gorge |
   | V3 volcano | summit (-1953, 744), eye +30 m | (2000, 0) | the whole island in view, worst far field |
   | V4 aerial | (-3000, 3000) at 1,200 m altitude | (0, 0, 0) | every chunk at once, fly-over |
   At each spot: 2 s warm-up, then 10 s of a fixed slow lateral sweep as in AL-5. Record frame ms mean, p95 and p99; CPU process ms; draw calls, primitives and objects in frame (`RenderingServer.get_rendering_info`); video memory. Write JSON to `docs/evidence/island/isl-b/bench-<tier>-<host>.json` and one JPG per spot.
   - `make island-bench`: the owner's run. Forward+, Vulkan, 1920x1080, high tier, the owner launch variables from `docs/STATUS.md` "Session gotchas", printed in the Makefile comment. **You do not run it.**
   - `make island-bench-sw`: your smoke under xvfb/llvmpipe at 640x360, 0.5 s per spot. It proves the script runs and gives relative ratios. Run it also on greybox (`island=greybox`) so the owner sees the ratio to the alpha valley. Never quote llvmpipe ms as a frame-rate result.
5. **The valley at 7.8 m cells (measure only).** Write `godot/devtools/tools/island_valley_probe.gd`, which takes an island id and reads directions from its marks, never from hard-coded north. On the draft (seed 1, 7, 42) report:
   - the pass floor width in cells;
   - `can_walk` Pass guard → Pass out and back (radius 0.85);
   - a flood from the nest at the plain grip (tan 51.6°, as `test_first_loop_valley.gd`), with the pass open and sealed: how many exterior cells it reaches, and where the crossings are;
   - the inner face minimum (FL6a wants ≥ 55°);
   - ledge rise (≥ 14 m), goat path grade (≤ 0.35), whether the nest sites are found.
   The same numbers on greybox (n 512, 3.125 m) go beside them. This is the evidence for "is 2048 enough for the valley". Do not change `test_first_loop_valley.gd` (ISL-C ports it).
6. **Stills for the owner.** Software GL, JPG, in `docs/evidence/island/isl-b/`: the four viewpoints, a relief map of the island with the four spots and the chunk grid drawn, and a sheet of 8 frames along a fly path from V1 out of the pass to V4. Look at each image yourself before going on; say plainly what looks broken (holes, seams, pop, sea edge, missing far ground).
7. **The decision table** at the top of the result note. One row per number, with source, target and verdict. Targets are starting values:
   - frame p95 ≤ 20 ms at every viewpoint on the RTX high tier (A172 60 fps; island-design §3);
   - cold generation ≤ 120 s on the owner's desktop, else the island ships baked (topography G3);
   - warm load ≤ 5 s;
   - resident RAM ≤ 2 GB;
   - the valley probe passes at 7.8 m.
   Then the three options with what each costs, from topography §1.1 and §4.2; recommend none: the decision is the owner's. The options: (a) whole island at 2048 as is, (b) 2048 plus a finer grid for the crater (the window approach of ISL-C, or the exact slot), (c) G1 n 4096 baked.
8. Merge `claude/v0.1-restore` into the branch before review; commit; do not merge.

## Files
New: `godot/game/data/islands/primigenia-draft.isl` (generated), `godot/devtools/tools/island_bench.gd`, `godot/devtools/tools/island_valley_probe.gd`, `docs/evidence/island/isl-b/*`, `docs/briefs/isl-b-result.md`. Changed: `Makefile` (island-pack, island-pack-check, island-bench, island-bench-sw, island-valley-probe), `godot/game/island/terrain_cache.gd`, `godot/game/game.gd`, `godot/game/main.gd` (the CLI flag), and any fly-camera node under `godot/devtools/`. ISL-C edits the same two functions in `terrain_cache.gd` and `game.gd` (adding `caldera`); whoever merges second resolves the conflict.

## Suites
`make island-pack-check`, `make island-test`, `make -k test` (known: `tests/test_routes.c:79`), `make godot-test`, `make godot-first-loop-valley-check` (greybox unchanged), `make alpha-tools-test`, `LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a make bench BENCH_SECONDS=0.5 BENCH_WARMUP=0.2 BENCH_GODOT_ARGS='--rendering-driver opengl3 --resolution 640x360'` (the alpha valley's bench still runs), `make island-bench-sw`. List every existing assertion you changed (expected: none).

## Report
`docs/briefs/isl-b-result.md`: the decision table first, then the half-page on the pipeline, the numbers with commands, the valley probe at 2048 next to greybox, what broke and the fixes behind the dev flag, the stills, and the exact command for the owner's RTX run. Keep a **Handoff** section current: the machine may be turned off at any time. If you cannot commit, leave the work in the tree and say so.

---
## Planner's notes (for Claude; not for the agent)
- **Assumed:**
  - the draft packs and parses at n 2048 as its `_comment` says;
  - `island.gd` can start on an authored island without the first-loop setup (it does for Star massif);
  - a fly camera can be a devtools node.
- **Open questions of §8.8 that block it:** none. ISL-B measures the draft as it is (its 40 buttresses, no caldera). The caldera adds features, but on a 16 km island it hardly changes cost.
- **Risks:**
  - 1,024 chunks at the far LODs may not load, or may stall the loading screen (topography §1.1 calls them "too many"). If so, the result is "no-go at 2048 without G4", and the step still counts.
  - The cold generation in Godot may hit the 900 s test timeout on the agent's CPU; measure natively first.
  - The cache file for 2048 may be 150 MB or more (extrapolated from 38 MB at n 1024, v5) and goes to the owner's user dir.
  - The owner's RTX run is the only real frame number. Without it the step is not done.
- **Size:** about 10 files; 2 to 3 agent-days plus one owner run.
- **Contradictions:**
  - island-design §3 says "the sim stops at 195 m from the centre". In the code that is the ANALYTIC/FLAT bound and `stage_setup.gd` BOUND (the nest search box). A heightfield world's bound is `half - 2 cells` (`stage_world.c:206`), about 7,984 m on the draft. I followed the code; nothing in ISL-B depends on it.
  - island-design §4 asks for "frame time on the owner's RTX", but agents may not use the GPU (AGENTS.md). So the agent builds the bench and the owner runs it, as with AL-5.
