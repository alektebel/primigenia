# Water plan: rivers that end, natural ponds, water the sim knows (Opus, 2026-11-25)

Plan only (A150). No code was run for it: everything below comes from reading `core/src/terrain.c`, `core/src/terrain_layouts.inc`,
`core/src/island_desc.c`, `core/src/stage_world.c`, `godot/game/island/rivers.gd` and `water.gd`, `data/islands/star_massif.island.json`,
and the river test on branch `world/river-test` (`tests/test_rivers.c`, `docs/evidence/rivers/README.md`).
Advances tracker test **A125 (7) river test** ("every river reaches sea, lake or river") and **A138** (natural nest-lake shore).
Builders: Sonnet 5.5 or Codex (terrain is critical code, AGENTS.md). Island stays Star massif (A101); only water may move it.

## 0. Summary
- One water definition in C, computed once at the end of generation, read by the sim and drawn by Godot. Today there are three.
- Depressions: **fill tiny, breach shallow, keep big and deep ones as real lakes** (priority-flood with epsilon + least-cost breaching), in integer millimetres.
- Rivers are drawn **from the outlets upstream** (sea or lake), so a drawn river cannot end on dry land; a minimum drainage area and length prune the dashes.
- **Three authored main rivers** follow three of the four existing exit channels (set `river: 1`); they shape the valleys.
- Lake shores follow the terrain contour plus noise, with a shallow shelf; the nest valley floor gets a drainage tilt so it stops ponding.
- The river test becomes gating, with three new checks (pond circularity, dry nest floor, routes).

## 1. Findings and root causes

### 1.1 First: the test reports metres at the wrong scale (the "89 m lake offset")
`tests/test_rivers.c` `island()` builds `RMap` with `cell = p.size_m / n`, where `p` comes from `cp_terrain_params_default` (size 3600 m).
`cp_terrain_generate_desc` applies the desc internally (`cp_island_apply`, terrain.c:2198) and generates over **8000 m** (`size_dm 80000`).
So the real cell is **5.21 m, not 2.34 m**, and every metre the test prints is ×0.45 too small:
- the nest lake pond "(-69, 32)" is really (-153, 71): **the authored centre (-150, 70)**. There is no offset; the cause is the test.
- pond areas are ×4.94 too small (nest lake ~10,500 m², r ~58 m; nest floor pond ~22,500 m², r ~85 m);
- the uphill tolerance (4% of a cell) is really 0.21 m, not 0.094 m; the mouth window is 31 m, not 14 m; `LAKE_MIN_CELLS 9` is 244 m².
Counts (fragments, pits, gaps) do not depend on the cell size and stand. The uphill count will shrink when re-run with the right cell, but steps up to 0.29 m stay above 0.21 m.
**Fix first (step S0):** take the cell from the generated terrain (`f.t.size_m / n`) and re-run before judging anything else.

### 1.2 Three definitions of water that disagree
| Who | Rule | Source |
|---|---|---|
| Router | every closed depression filled to its spill level (+1 mm epsilon) | `flow_accum`, terrain.c:863 |
| River map | river only if `level - h <= 0.3 m` and h > 0.5 m; level then **overwritten** with bed + 0.35/0.6/1.2 m | `river_water`, terrain.c:1590 |
| Sim | water if h <= 0 or `level - h > 0.5 m` | `cp_stage_water_depth`, stage_world.c:205 |
| Godot | ribbons on river cells (chains >= 3); lake quads where `level - h > 0.5` | rivers.gd, water.gd, terrain_data.gd:277 |
Consequences: a fill of 0.3 to 0.5 m is neither river nor pond (GAP); a fill under 0.3 m becomes river with its surface at bed + depth, so the surface climbs (UPHILL, exactly bounded by the 0.3 m); streams (0.35 m) are drawn but are below the sim's 0.5 m, so 4,172 of 6,526 river cells are dry for the sim; the water surface jumps at each class change (up to 0.93 m).

### 1.3 Every pit is filled, none is removed
Priority-flood (Barnes 2014) only routes over depressions; it never changes the ground. Erosion and `stream_power`'s half-fill leave ~2,600 closed hollows (836 of them 1-8 cells, up to 2 m deep). Then several passes **make new ones after the routing that classified the rivers**:
- `carve_rivers` max-merges a radial bank profile per cell (terrain.c:1548); a deep channel's banks cut across the mouth of a tributary and lower a cell below its downstream neighbour, and `keep = min(h, 0.3)` at the coast leaves a sill at the mouth;
- `apply_protect` after carving clamps cells back up inside protected areas (a dam where a river enters one);
- trails (`desc_trails`, `trail_carve`), cave entrances and the **ford rule** (bed raised to level - 0.55 m, terrain.c:1611) raise beds after the last routing; `river_water` runs on the last `flow_accum` but the fords edit heights after it;
- delta **terraces** (`"delta terraces"`, step 24 m) are flat treads: the deep river crosses one, the tread is a filled flat over 0.3 m deep, the river is cut and ends "on dry land" short of the sea (the evidence's class 3 river at ~(+1220, +1390) real metres).
Rivers are therefore classified from drainage area alone (`river_class`, any cell with A >= 30,000 m²) with no notion of a connected tree: every break restarts a "source", hence ~1,300 fragments per seed and only 27-30 reaching the sea.

### 1.4 Why the two ponds are circles
- **Nest lake** (pond B): `h -= depth * (1 - smoothstep(0.2r, r, dist))` (terrain_layouts.inc:437 and terrain.c:574): a radially symmetric 34 m bowl, unwarped, held out of erosion (`erode_scale_at`, radius 1.25r-1.9r) and river carving. Nothing can roughen it. Only the part below the spill level holds water, which is why it is not centred on the bowl in plan view either.
- **Nest floor** (pond A): `floor_h = vf + 11 u²`, u = r / nest_r, blended in with `1 - smoothstep(0.55 vr, 1.25 vr, r)`, unwarped and unerodable: a paraboloid dish whose flat centre fills 0.5-2.7 m. It is not authored as a lake; it is an accident of the shape.

## 2. Algorithm choices

All new hydrology works on **integer millimetres** (`int32`, heights converted once with `lrintf(h * 1000)` and back exactly: |h| < 16 km fits a float's 24-bit mantissa). Comparisons, the heap, breaching and levels are integer, so results do not depend on float evaluation order; with `-ffp-contract=off` (Makefile:7) the float part before it is already reproducible, and the new pass adds no float maths. Ties break on cell index. Native == WASM is checked by hash (§7).

### 2.1 One final pass: `hydro_final()` (new, after `cave_entrances`, replaces `river_water`)
Runs once, after every height edit (rivers, protect, trails, caves). Order:
1. **Priority-flood with epsilon** (Barnes, Lehman, Mulla 2014, "Priority-Flood", improved +ε variant; already in `flow_accum`) on integer heights, ε = 1 mm, recording for each depression its pit cell, spill cell, area, volume and max depth (one union of the flood's "plateau" cells per pit).
2. **Classify each depression:**
   - *tiny* (area < 16 cells = 434 m², or depth < 0.3 m): **fill** the ground to the spill level (physical: sediment, not ghost water). Removes the 836 puddles and most PIT/GAP.
   - *shallow, not authored* (depth <= `BREACH_MAX` 2.0 m, area < `LAKE_MIN` 1,500 m²): **breach** (Lindsay 2016, "Efficient hybrid breaching-filling sink removal"): from the pit follow the flood's parent chain to the spill and beyond to the first cell lower than the pit; lower the sill cells to a strictly descending profile (each cell >= 1 mm below the previous). Breach length capped at 40 cells (208 m); longer → fill instead. A breach never lowers a protected cell (protect mask > 128) by more than its band; there it falls back to fill.
   - *lake* (area >= 1,500 m² and depth >= 1.0 m, or authored): **keep**, water level = spill level, flat. Its outlet is the spill cell, and the river leaving it starts there.
   Breaching vs filling: filling alone makes flat dead floors and lakes where nobody wants them (the nest floor); breaching alone cuts trenches through ridges and the frozen macro. The hybrid with small caps keeps the island's look (A101) and removes the dashes. Numbers are starting values; S2 measures what they move.
3. **Re-route** once on the corrected heights (D8 on the ε-flooded levels; same `flow_accum`, which is now exact because no pit is left except lakes).
4. **Rivers from the outlets upstream:** a cell is river if its drainage area >= `RIVER_DRAW_M2` **and** its receiver is river, sea or lake. Built by walking the receiver tree backwards from every outlet (sea cell, lake cell), so connectivity holds by construction. Then prune: a tributary whose length from its head to the junction is < 30 cells (156 m) is dropped (a gully, not a river). Starting values: `RIVER_DRAW_M2` = 60,000 m² (twice today's stream), shallow 250,000, deep 1,500,000. Expected: tens of trees per seed, not 1,300 fragments (S3 measures).
5. **Width and depth by discharge** (Leopold & Maddock 1953 hydraulic geometry, Q ∝ drainage area with uniform rain; later Q from the M-climate rain map): half width `w = clamp(0.6 + 0.0045 A^0.5, 1, 18) m`, depth `d = clamp(0.15 + 0.0011 A^0.4 ... )` as an integer lookup table of 64 area bins (log-spaced) so no `powf` runs in the pass. Starting values; the check is that the widest river (exit 1 near the mouth, A ~ 4 km²) is 25-35 m wide and about 1.5 m deep, and a stream 3-4 m wide.
6. **Water surface monotone downstream:** surface[i] = bed[i] + d(A_i), then one pass in topological order (sources first, `queue` from flow_accum) sets `surface[recv] = min(surface[recv], surface[i])` and, where that would put water under the bed, lowers the **bed** instead (`bed = surface - d_min 0.15 m`). Then the bed is carved to `surface - d` only where it is higher (no bank max-merge any more: banks are a smooth ramp of `w` cells applied with `min`, so no cell rises). Result: no uphill water, no uphill bed beyond ε, and no step at class changes (depth grows continuously with area).
7. **Fords last, but routed:** where a trail corridor crosses water deeper than 0.7 m, the bed rises to surface - 0.55 m over the corridor width **and the surface downstream is kept**: a ford raises the bed, never the water, so it cannot dam the river. Checked by step 6 being re-run over the ford cells (local).
8. Write `CpTerrain.river` (class + receiver, unchanged layout) and a new **`water_cm` map** (`int16`, water depth in cm, 0 = dry; sea included) plus `water_kind` bits in `river` bits 6-7 (0 dry, 1 river, 2 lake, 3 sea). `ws->scratch` keeps the surface level for the renderer.

### 2.2 Authored main rivers (macro, the owner's "few deliberate rivers")
Star massif already has four exit channels from the nest to the sea, all `river: 0` (island_desc.c:330 flag `CP_ISL_F_RIVER`). island-realism §3.1 already specifies the river flag: the channel floor is cut 2 m below the valley floor so drainage follows it.
- Set `river: 1` on **exit 1 (SE river valley → delta)**, **exit 2 (north pass → forest vale → sea)** and **exit 3 (south pass → canyon → sea)**. Exit 4 (west saddle to the mesa) stays dry: a pass should be a dry walk.
- The flag carves a **monotone authored thalweg** along the spline: floor height at each control point, linearly interpolated, clamped to be non-increasing downstream (the sea end at -0.5 m so the river reaches the sea, not a 0.3 m sill), with a meander offset from 1D noise along the spline (amplitude 0.6 × channel half width, wavelength 6-10 × width) so it is not a ruler line.
- The nest valley's outlet is exit 1: the nest floor tilts toward it (§2.4), so the nest drains into the main river.
- Through the delta terraces the thalweg cuts a gorge through each tread step (the terrace feature is lowered under the channel mask), which is the one macro change water needs. Owner question Q3.
This is a change to the frozen island (A101) in data only: three flags and an optional `meander_pm` per channel. The shapes of ranges, massif, canyon, mesa do not move.

### 2.3 Lake shores
Replace the radial bowl for the authored nest lake with a **terrain-following basin**:
- distance `r` is measured in a domain-warped frame (fbm warp, amplitude 0.35 R, two octaves, seeded) and the radius varies with angle: `R(θ) = R (1 + 0.22 n1(θ) + 0.10 n2(2θ))` (periodic noise on the circle, so it closes);
- the bowl profile is a littoral shelf then a drop: depth 0-0.8 m over the outer 15% of R (wadeable edge, reeds later), then the steep part to the authored depth; the deepest point is offset toward the steeper bank (lakes are deeper under cliffs);
- the **water level is the spill level** of the result (§2.1), so the shoreline is a contour of the real terrain, not a drawn circle; the spill is forced to the side facing the nest floor's drainage (a small outlet stream joining exit 1) by lowering one rim cell sector by 0.5 m.
- Natural lakes found by §2.1 already have contour shores (median circularity 0.27 today). They keep them.
Target: circularity `4πA/P²` (with P = edge count × π/4, as the test) **< 0.6 for every lake over 40 cells (1,086 m²)**, the nest lake about 0.35-0.5.

### 2.4 Nest valley floor
`floor_h = vf + 11 u²` becomes `vf + 11 u² + tilt·(x·ex + y·ey) + 0.6 m · fbm` where (ex, ey) points to exit 1 and `tilt` gives at least **0.8% slope** toward it (2.4 m over 300 m). Then §2.1 breaches whatever micro-hollow remains. The floor stays flat enough to build on (A97 nest valley rule: the gentle check is normal.y >= 0.9, i.e. slope < 48%). Result: no pond on the floor unless authored; the nest site may move back toward the origin (`StageSetup.find_nest` picks it).

## 3. What the sim treats as water, and what it does
One query, `cp_stage_water_depth(x, z)` = `water_cm[k] / 100` (nearest cell, as today), so the sim and the picture agree by construction.
| Depth | Name | Effect (now) | Later |
|---|---|---|---|
| 0 | dry | — | — |
| 0.01-0.30 m | wet / splash | can drink here; dig refused (stage_dig.c:27 already refuses > 0); secrets and nest refuse > 0.3 (unchanged thresholds) | footprints wash out |
| 0.30-0.70 m | **ford / shallow** | walkable at 0.6 × speed (starting value, check: route crossing time in S7), no jump take-off, no fight charge (sprint, A138) inside | swimmers faster |
| > 0.70 m | **deep** | blocks walking (existing 0.7 m rule at stage_world.c:258, 326, 411, 1107, 2470 unchanged) | swim (part-gated, A83 islet) |
| sea | sea | as deep | as deep |
- **Drinking** needs any water > 0.01 m within reach (1 m); streams count now. There is no thirst stat yet; this plan only makes the query true. Thirst is a separate design question (Q8).
- **Crossing**: every authored trail that meets a river gets a ford (§2.1 step 7), so routes stay certifiable without swimming.
- The 0.3 / 0.7 thresholds already used by the stage code are kept; only the source of the depth changes (it was `level - h > 0.5`, which hid the streams). Changing what the sim treats as water changes gameplay: **`CP_STAGE_VERSION` 4 → 5**. No new saved state (slowdown is derived each tick), so **snapshot stays 16**. Check STATUS.md for the next free numbers before bumping (today: event 32, snapshot 16, terrain 5, stage 4); no new event id is needed (wading is not an event).

## 4. Renderer (Godot)
- `rivers.gd`: chains built the same way, but every river cell is now part of a tree that ends at sea/lake/junction; **drop the "chains < 3 cells" rule** (no stubs exist after pruning), ribbon width from the new half-width table (export it from C with the map, one byte per cell `width_dm`, so Godot does not duplicate the formula), surface from `ws->scratch` (monotone). Mouths: the ribbon runs 2 cells into the sea and fades by depth.
- `water.gd`: lake quads from `water_kind == lake` instead of `level - h > 0.5`; one quad per lake cell plus one-cell dilation as today; the shader's shoreline foam and depth tint read `water_cm` (already has `level_tex`/`height_tex`). The shallow shelf shows as lighter water automatically.
- Fords: the river shader already reads bed drop (COLOR.g); add a ripple term where depth < 0.7 m.
- No new draw calls; the lake mesh shrinks (836 puddles gone).

## 5. Fixtures, goldens, saves: what changes and the re-record order
New hydrology applies **only to desc islands** (`d != NULL`): the ring and layout terrains (`terrain-1/7/42.hash`, `terrain-v2-maps.json`, F0's layout-1 equivalence check) do not change. Bump **`CP_TERRAIN_VERSION` 5 → 6** (the hash mixes it; terrain caches in the user folder miss by hash and regenerate; terrain_cache.gd keys on the hash).
Re-record in this order, one commit each, each after the previous is green:
1. `tests/golden/island-star-{1,7,42}.hash` (terrain hash).
2. `tests/golden/island-climate.hashes` (climate reads heights) and the gcc/clang/-O0/-O2 climate hash check.
3. Flora placement (trunks, cover; `flora_version` in the cache) — positions near water move.
4. Route certification `tests/routes/star-seed{1,7,42}.{json,txt}` (`make routes-test`): expect fords added, lengths within ±10%.
5. `tests/test_nav.c`, `test_first_quest.c`, `test_secrets.c` fixtures (nest site, dig spots, shard spots near water).
6. `tests/golden/world-field-1.{log,hashes}` (carries the terrain hash; the "edited hash is refused" check stays).
7. Godot scenarios and e2e (B1's re-recorded star scenarios) and the review camera path P0 sheet.
8. Evidence pictures (§8).
**Saves:** a snapshot records stage version and layout/terrain hash; old saves (stage 4, terrain 5) are refused with the existing version message. There are no player saves in the wild (desktop builds unreleased), so no migration (AGENTS.md: exact-version POD). Q9 confirms.

## 6. Tests (the river test becomes gating)
`make river-island` joins `make test` once S3 passes. Checks on Star massif, seeds 1, 7, 42, n 1536, cell taken from the generated terrain:
1. Every river cell's receiver is river, sea, a mouth or a lake (no PIT, GAP, BLOCKED, LOOP, OFFMAP, NOWATER, UNDRAWN, CHAIN_END): **0** each.
2. **Uphill: water surface never rises downstream (0 mm tolerance); bed rises at most ε = 1 mm.**
3. Every drawn chain ends at sea, lake or another drawn chain; fragments (river trees) <= 60 per seed, and >= 95% of river cells drain to the sea through rivers and lakes.
4. Main rivers: each `river: 1` channel has one unbroken river from its first point to the sea, class deep for the last 40% of its length.
5. **Ponds: circularity < 0.6 for every lake of >= 40 cells**; no standing water deeper than 0.3 m inside 0.8 × nest radius except the authored lake.
6. Sim == picture: for every cell, `cp_stage_water_depth > 0` iff the renderer would draw water there (computed from the same maps in C; a Godot headless check samples 10,000 cells).
7. **Route regressions:** every certified route still certifies, length change <= 10%, every river crossing on a route is a ford (depth <= 0.7 m), the nest is dry and gentle, first quest and secrets placements valid.
8. Synthetic cases (kept from the branch) plus new ones: a 1 m pit is breached, a 3 m deep 2,000 m² basin stays a lake with its outlet river, a ford does not dam, a terrace tread does not cut a river.
9. Determinism: terrain hash equal for gcc and clang, -O0 and -O2, and the WASM build (`make wasm` + node hash run; emsdk is allowed, A99 (12)).

## 7. Performance budget
Generation must stay inside W13 (~10 s total on a mid-range machine; fixed work). `flow_accum` already runs 5-6 times at 1536² (2.36 M cells). The new pass adds one integer priority-flood with depression bookkeeping, a breach walk per shallow pit (capped 40 cells), one routing, a backward tree walk and one topological pass. **Budget: +0.5 s native at n 1536, +1.0 s WASM**, memory: reuse `ws->recv/ups/queue`, plus `water_cm` (4.7 MB int16) and a 2.36 M int32 height copy (9.4 MB, workspace). Measure the baseline in S0 on an idle machine (not while the owner plays), and the pass in S2. Removing the separate `river_water` and one `flow_accum` call pays back part of it.

## 8. Pictures the owner must see (JPG, `docs/evidence/water/`)
1. Whole island top-down, before/after, seed 1: rivers coloured by how they end (green sea/lake/junction, red failure).
2. The three main rivers, top-down, with valleys shaded; and a ground view at each mouth.
3. Nest valley top-down before/after (the two circles), and a ground view of the new nest-lake shore from the nest.
4. A ford on a trail, ground view, creature for scale.
5. Seeds 7 and 42 thumbnails (micro detail only differs).
6. The P0 review-camera sheet before/after (the island must still read as Star massif).
Captured with software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a … --rendering-driver opengl3`, `nice -n 10`, `timeout`), when the owner is not playing.

## 9. Build steps (small to large, each with its number)
| Step | What | Done when | Size |
|---|---|---|---|
| S0 | Fix the test's cell size; add pond circularity, nest-floor and fragment counts to the analyser; re-run; baseline generation time | report re-issued with real metres; offset explained in the README | small, test only |
| S1 | One water definition without changing terrain: `cp_stage_water_depth` reads level - h for river cells too; Godot reads the same | streams wet for the sim (0 of 4,172 dry); terrain hash unchanged; stage version 5 | small |
| S2 | `hydro_final` fill/breach/lake in integer mm; fords that do not dam | PIT + GAP = 0, uphill surface 0, terrain v6, +≤0.5 s | medium, critical |
| S3 | Rivers from outlets, pruning, monotone surface, discharge width/depth | fragments ≤ 60, every drawn chain ends legally; `river-island` gating | medium |
| S4 | Authored main rivers on exits 1-3, meander, terrace gorge | test 4 passes; P0 sheet still Star massif | medium, data + core |
| S5 | Nest lake shore and nest floor tilt | circularity < 0.6 all lakes ≥ 40 cells; nest floor dry | small-medium |
| S6 | Renderer: width map, lake kind, ford ripples | sim == picture check; owner pictures 1-4 | medium, Godot |
| S7 | Gameplay: ford slowdown, no take-off/charge in fords, drink query | route crossing times measured; nav/first-quest/secrets green | small |
| S8 | Re-record in §5 order; WASM parity | all suites green; tracker test added | medium |
S0 and S1 can run in parallel; S2 → S3 → S4/S5 are sequential (same file). S6 waits for S3's maps.

## 10. Risks
- **Breaching cuts the frozen macro.** Caps (2 m, 40 cells) and the protect mask limit it; the P0 sheet shows any visible change. If the owner sees a difference, lower `BREACH_MAX` and fill more.
- **Routes and placements shift** (fords, nest site, Babosa/Garfio homes, shards). Expected; S8 re-records with the ±10% rule; a larger change is reported, not accepted silently.
- **Climate and flora move** a little where heights change; the climate golden is re-recorded, not "fixed".
- **The main rivers may not want to follow the channels** if a massif's drainage is bigger elsewhere: the thalweg is forced, so they will, but a side river may join oddly. S4 pictures catch it.
- **Float before, integer after:** the earlier float passes still decide most heights; parity rests on `-ffp-contract=off` and IEEE in WASM. The WASM hash check in S8 is the proof; if it fails, the fallback is quantising heights right after `fill_base`.
- **Performance on WASM** (no longer the ship target since G76 but kept for the editor): the 1.0 s budget may be tight; measured in S2.
- **Ponds the owner liked disappear** (gully lakes under 1,500 m²). Q4.
- **Stage version bump** invalidates every scenario at once; done in S1 and S8 only, not in between.

## 11. Owner questions (recommended default in bold)
1. Main rivers: which exits carry one? **Exits 1 (SE, to the delta), 2 (north, forest vale) and 3 (south, canyon); exit 4 stays a dry pass.**
2. Minimum drawn river: **drainage ≥ 60,000 m² and ≥ 156 m long**; smaller gullies are dry ground with a wet material.
3. May the main river cut gorges through the delta terraces (the only macro change)? **Yes, only under the channel.**
4. Smallest lake kept: **1,500 m² and 1 m deep**; smaller hollows are breached or filled.
5. Nest lake: keep its place and size, natural shore, shallow wadeable edge, outlet stream to the main river? **Yes.**
6. Nest valley floor: drain it (tilt to exit 1) so it is meadow, not a shallow pond? **Yes, drain it.**
7. Fords: walkable 0.3-0.7 m at 0.6 × speed, no jump or charge inside; deeper than 0.7 m blocks until swimming exists. **Yes.**
8. Thirst/drinking as a need: **not now**; the query exists, design later with diet-energy.
9. Old saves and scenarios are refused (stage 5, terrain 6), no migration. **Yes** (no player saves exist).
10. Water applies to Star massif only; old ring/layout terrains untouched. **Yes.**
11. Pictures before merge: the six in §8, and the owner plays the nest valley once. **Yes.**

## 12. Sources
- Barnes, Lehman, Mulla 2014, "Priority-Flood: An optimal depression-filling and watershed-labeling algorithm", Computers & Geosciences 62 (the +ε variant already used in `flow_accum`).
- Lindsay 2016, "Efficient hybrid breaching-filling sink removal methods for flow path enforcement in digital elevation models", Hydrological Processes 30.
- Leopold & Maddock 1953, "The hydraulic geometry of stream channels", USGS PP 252 (width ∝ Q^0.5, depth ∝ Q^0.4).
- Montgomery & Dietrich 1988 (channel heads at a drainage-area threshold) for the drawn-river minimum.
- Not fetched for this plan; cited from memory, to be checked by the S2/S3 builders against the papers (A22).
