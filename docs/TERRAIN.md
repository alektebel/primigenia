# Eroded terrain (W11–W15, generator version 3 candidate)

The standalone generator lives in `core/include/cpore/terrain.h` and
`core/src/terrain.c`. It produces an island about 3.2 km across inside a
3.6 km square (W14), with a sheltered start valley, lake, river gap, cols,
mountains and coast. It is separate from the game terrain and world simulation.

**W11-A3 is not fully accepted.** Version 3 passes the six-seed W12 guarantees,
its alpine slope checks and native/WASM parity, but fails the strict drainage
requirements: Hack h is 0.457–0.475 and four seeds have Rb above 6. The
`make terrain-test` gate deliberately fails. Cliff bands and cirques are
implemented approximations; their visual readability still needs work.

Evidence: [v2/v3 comparison](evidence/terrain/shape-v3.png),
[slope histogram](evidence/terrain/slopes-v3.png) and
[measurements and open issues](evidence/terrain/metrics.md).
The old [v2 sheet](evidence/terrain/shape-v2.png) and raw evidence remain intact.

## Run and verify

```sh
nice -n 10 make test                  # PASS
nice -n 10 build/terrain_test --heavy # PASS: W12 and slopes on six seeds
source ~/emsdk/emsdk_env.sh
nice -n 10 make terrain-test          # FAIL: strict drainage gate
nice -n 10 make wasm-test             # PASS: terrain and combat parity
nice -n 10 make build/terrain_cli
nice -n 10 build/terrain_cli stats --seed 42 --n 1024
nice -n 10 build/terrain_cli dump --seed 42 --n 1024 --out build/map.bin
nice -n 10 build/terrain_cli hash --seed 1 --n 256 --base
nice -n 10 python3 -m http.server 8031 --bind 127.0.0.1
```

Open `http://127.0.0.1:8031/web/terrain-lab/`. The lab imports the terrain
ES module from a Worker. Serve the repository root; Three.js r128 loads from
the existing CDN. No Node package installation is needed. Make can source the
installed `~/emsdk/emsdk_env.sh`; it does not download an SDK.

`stats` prints height range, land fraction, start-floor flatness, lake bottom
and spill level, and connected flood sills for the river gap and lowest col.
These are terrain guarantees, not creature pathfinding tests.

## Generation

1. **Base geography.** Gradient noise and a warped mountain envelope establish
   the island, protected start floor, lake bowl, sea-level outlet and col.
   A seed chooses **5–9 massifs**, with centres rejection-sampled rather than
   placed in angular slots. Each has a different radius and width. Long axes
   span 1.8–3.0 times the width; odd seeds share a chain direction, while even
   seeds choose individual axes. Crowded placements can merge into ridges.
   A low connecting envelope still encloses the start valley.
2. **Mountain and valley features.** Smooth summit profiles and rounded folds
   in the ridged multifractal avoid the discontinuity in the old signed
   gradient-damping term. Detail is quieter than v2. Every other massif gets
   a bent, parabolic tributary trough, a hanging bowl and a rising back wall.
   A shallow, widening cone adds relief at each mouth. These are deterministic
   geometric glacial/deposition approximations, not a glacier simulation.
   The start floor has low moraine-like noise and a shallow sinuous stream bed
   leading towards the lake. The protected centre remains gently walkable.
3. **Coarse erosion.** Stream power `dh/dt = −K·sqrt(A)·S` runs 48 steps at
   N/4 and 16 at N/2, solved implicitly downstream to upstream
   ([Braun & Willett](https://doi.org/10.1016/j.geomorph.2012.10.008)). Each
   refinement resamples the analytic base and adds the preceding height delta
   and sediment. Hillslopes below about 1,600 m² of catchment erode more slowly.
   Pits half fill each step; thermal transport follows. Rock strength varies
   with both spatial noise and noise-shifted 90 m height bands.
4. **Lowland shaping.** Before fine transport, a smooth hypsometric remap
   compresses low relief, steepens gradually into the upper crown, and adds a
   broad, noise-varied apron under the range. The start floor and lake blend
   back to their original elevations; the river-gap corridor excludes uplift.
   This stage is not mass-conserving. Applying it after coarse erosion is a
   current limitation: it can reorganize the drainage that erosion formed.
5. **Fine transport.** 80,000 deterministic droplets add small gullies and
   deposits ([Beyer](https://www.firespark.de/resources/downloads/implementation%20of%20a%20methode%20for%20hydraulic%20erosion.pdf)).
   Their erosion guard grows with height, protecting meadow approaches.
   Six fine stream-power steps follow; their K also grows with height and
   varies with a catchment-scale noise field. Fine rock relaxation is gentler
   below 300 m. Eight final scree sweeps approach the loose-material angle.
   Hydraulic and thermal transport conserve mass independently; the whole
   generator, including base shaping and stream incision, does not.
6. **Drainage.** Priority flood adds a 1 mm epsilon gradient
   ([Barnes et al.](https://github.com/r-barnes/Barnes2013-Depressions)). D8
   receivers form a DAG and every land cell drains to sea or the edge. Routing
   uses a small positive hashed jitter (up to 4% of a cell) to break flat ties.
   The physical height retains lakes. The completed water level, flow and
   sediment maps drive lab materials.

The strongest current result is the lowland slope distribution. On seed 42,
its 42–192 m median changes from **47.72° in v2 to 26.00° in v3**. The share
of all land above 45° falls from **49.91% to 14.69%**, and 65.95% of those
remaining cliffs are above 192 m. All six evidence seeds pass the same checks.
These numbers do not establish visual W15 acceptance.

## Defaults, units and ownership

| Parameter | Default |
|---|---|
| Seed / N / square width | 1 / 1024 / 3600 m |
| Noise | 5 octaves; wavelength 760 m; warp 240 m; ridge weight 0.60 |
| Start valley | radius 300 m; reference floor 42 m |
| Range | inner/outer envelope 340/1500 m; raw relief parameter 780 m |
| River gap | direction (1, 0.15); half-width 90 m; raw crest-line floor 26 m |
| Col | direction (−0.55, −0.83); raw height parameter 230 m |
| Coast | mean base radius 1600 m; square edge remains sea |
| Lake | centre (−150, 70) m; radius 68 m; depth parameter 34 m |
| Stream power | 48/16/6 steps; raw K·dt 0.60; bedrock angle 62° before strength variation |
| Droplets | 80,000; lifetime 64; brush radius 2 cells |
| Droplet dynamics | inertia .30; capacity 2.5; deposition .25; erosion .30 |
| Water / speed | evaporation .045; gravity 4; minimum capacity slope .01 |
| Scree | 8 sweeps; talus 38° |

Heights and sediment are float32 metres; slope is rise/run. Flow is the
fraction of the square contributing to a cell. Sediment is cumulative
historical deposition, including resampled coarse deposits, not final loose
material thickness. The intervening remap and later erosion can change the
surface under material already counted.

Coordinates sample cell centres: `((i + .5) * size_m / N) - size_m / 2`.
Map +y points south. Work counts and N are part of terrain identity; a smaller
map is not a downsample. Native N is 8–2048; the standalone WASM ABI caps it
at 1024. Small grids skip coarse levels that would be below 16 cells.

Core allocates nothing. The caller supplies three non-overlapping N² float
output arrays (`height`, `flow`, `sediment`), one N² float scratch array and
three N² int32 arrays (`recv`, `ups`, `queue`): **28 MiB at N=1024**. Coarse
passes reuse those buffers. After generation scratch holds the water level,
recv the receivers and queue a topological order.

The synchronous callback is `(stage, done, total, user)`. Stages are base and
coarse erosion (0), droplets (1), fine erosion and scree (2), drainage (3),
done (4). Progress is monotone within a stage; zero-work stages may be skipped.
The WASM ABI remains `ct_config`, `ct_generate`, `ct_map` (height, flow,
sediment, water level), `ct_hash`, `ct_version` and `ct_size`.

CLI overrides include `--stream`, `--droplets`, `--thermal`, `--lifetime`,
`--radius`, `--erosion`, `--capacity`, `--stream-k`, `--talus`, `--cliff`,
`--relief`, `--ridge`, `--octaves`, `--base` and `--out`. `--base` disables all
three erosion passes while retaining the analytic geography and remap.

## Determinism and lab evidence

Canonical floating arithmetic uses only `+ - * / sqrtf`, comparisons, integer
hashing and polynomial fades. Normalized vectors replace angle calculations;
talus angles use a polynomial tangent once. Droplets use their own `CpRng`
seeded by `seed ^ 0xE501D35D`. Native and WASM compile with
`-O2 -std=c99 -fno-fast-math -ffp-contract=off`.

**Generator version is 3.** The three N=32 golden fixtures (seeds 1/7/42,
300 droplets, three scree sweeps) were deliberately re-recorded. FNV-1a hashes
cover version, N, size, height, flow and sediment in little-endian byte order,
with signed zero canonicalized. Tests never regenerate fixtures.

All six seeds match native/WASM at N=256, plus seeds 1 and 42 at N=1024.
Recorded Node/WASM N=1024 times are **4.77 and 4.74 s** under normal load.
See [parity.json](evidence/terrain/v3/parity.json). Smoke coverage is 98.90%
of terrain lines; full six-seed guarantees also pass under ASan/UBSan.

The lab bakes lighting, slope, aspect, cast shadows and materials into a
full-resolution texture. Snow uses height, slope and aspect; deposits drive
scree and gravel; routed water drives channels and standing water. It offers
orbit and valley-floor views, five surface modes and a hillshade map. Queries
include `seed`, `n`, `base=1`, `view=valley`, `map`, `mesh`, and `engine=v1|v2`.

Capture uses only software WebGL, with one page per terrain and three views:

```sh
NODE_PATH=/home/diego/Desarrollo/cpore-wt/_agent/node_modules \
  nice -n 10 node tools/terrain/capture.cjs --no-base
nice -n 10 python3 tools/terrain/sheet.py
UV_PYTHON_DOWNLOADS=never nice -n 10 uv run --no-project --python /usr/bin/python3 \
  --with matplotlib python tools/terrain/plot_slopes.py
```

The v2 row needs its old module in ignored `build/wasm-v2/`. Rebuild
`core/src/terrain.c` and `core/include/cpore/terrain.h` from commit `3757e28`
in a scratch build, with `core/src/rng.c`, `apps/terrain_wasm_api.c` and the
Makefile's terrain emcc flags. Do not replace current tracked files. The
script skips the row if that module is absent; sheet composition requires it.
Chromium is the prescribed `chromium-1254` executable with only
`--use-angle=swiftshader --enable-unsafe-swiftshader`. The script asserts the
renderer and closes the browser in `finally`.

Remaining work: recover Rb 3–5 and Hack .5–.6 without sacrificing the slope
checks, make cliff bands/cirques more readable at eye level, reduce the radial
framework still imposed by the central valley, and add distinct small boulder
bumps. Game integration, traversal, biome placement, islets, caves, W13 cache,
pre-baking and loading story remain outside this branch.
