# ISL-C: the crater inside the caldera (the cure for "too wally")

**Split. ISL-C can be done without changing the alpha's valley, but not all of it before the alpha:**
- **Part A (safe now, this brief):** a new island `caldera` beside `greybox`. Its crater is the prologue valley, turned east and lifted. Its rim is rebuilt as one eroded ring, set inside the caldera (rim, plug, lake, falls slot). The prologue runs on it only when chosen (`-- --island=caldera`). `greybox` stays the alpha's island, byte for byte; every shared code change is proved neutral on greybox by identical world hashes.
- **Part B (after the alpha ships, owner's go):**
  - make `caldera` the first-loop default and keep `greybox` as a legacy island for old saves and the owner's notes;
  - re-record what names greybox (list in part B);
  - port the caldera into the whole-island draft once ISL-B has decided the grid.

Pillar: a world that looks real (5); exploration, things half-seen (4). Decisions: A245 (crater inside the caldera, two doors), A242.8 (the valley is turned so the pass faces east), A66 and A59 (slope grip), A117 (visible slipping), A154 (half-seen), A177 (why the grey box was built as walls), A241.2 (see the launch gate). Tracker test: **ISL-C** (new; proposed id ISL-3). The owner looks at the before/after sheet, may launch the caldera prologue once, and says whether the walls still read as walls. Numbers that must hold: the prologue suites on `caldera` match `greybox` case by case; the plain body cannot leave the crater except by the gap; the escape table (step 9) passes. Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`, cut from `claude/v0.1-restore`.

**Launch gate (Claude):**
- A241.2 and island-design §8.7 say nothing is built before the alpha. The owner's 2026-12-20 request to run the remaining tasks in parallel is read as allowing Part A, because Part A leaves the alpha's island untouched.
- Start step 10 (shared game code) only after QA-1 (`fix/red-tests`, the six-route e2e) has merged. Both touch `first_loop_e2e.gd` and the valley tests.

**Why:** owner, note 153932 (2026-12-19): "the mountains here are too wally". The grey box was built for a playability test (A177). Its wall is 40 identical plateau discs (25 m radius, 3.5 m cliff, all topped at 85 m) on a perfect 210 m circle. Behind them sit a 245 m crest shelf and a ring feature, on a 33 to 45 m floor, with erosion, warp and rivers off (`data/islands/greybox.island.json`, `terrain_cache.gd` `game_params`). The skyline is a level line with a 40-cycle ripple. A245 makes the valley a meteor crater inside a 2 km caldera, and island-design §8.7 names this step as the cure.

Rules: `AGENTS.md`. Godot only headless or software GL with `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Never the GPU. Kill only recorded pids. No installs, no pushes. Evidence as JPG. **No change to `data/islands/greybox.island.json`, `greybox.isl` or `greybox.look.json`.** No C core change, no snapshot, event or stage version (if you need one, stop and report). Every number below is a starting value unless it cites a source. Coordinates are world metres, x east, y south (as topography rev 3), crater centre (0, 0).

## First: read and write half a page in the result note
- How the island evaluator combines features: `core/src/island_desc.c`, `core/src/terrain_layouts.inc`, `core/src/terrain.c`. Write down what PLATEAU, RANGE, RING, CHANNEL and CONE do where they overlap, which wins, and the shape of a plateau's cliff profile (its steepest slope against its average).
- What the EROSION and PROTECT masks and `stream_iters`, `droplets`, `thermal_iters` (scree at 38°) and the bedrock angle (62°) do to a 55 to 65° face.
- How the slope rule works (`core/src/steer.c` `cp_steer_body`, `cp_steer_creature`, `cp_stage_grip_deg`; motion constants `CP_STAGE_MOTION` in `stage_world.c`; the escape flood in `godot/game/tests/test_first_loop_valley.gd`).

My reading of the slope rule, to verify. Grade = rise/run. A light body is radius ≤ 0.6 m. `climb` is what the planner routes over; above `stall` the body cannot walk up; above `slide` it slides.
| Body | climb | stall | slide |
|---|---|---|---|
| 4 legs, plain (the starter `e_first`) | 45.0° | 54.5° | 51.6° |
| 4 legs, claws (+10) | 57.8° | 63.3° | 61.6° |
| 2 legs, plain | 28.8° | 37.6° | 40.3° |
| 2 legs, claws | 48.7° | 53.6° | 55.1° |
| 6 legs, plain (+8) | 59.6° | 67.9° | 59.6° |
| 4 legs, arm grasper (+8) | 55.3° | 61.5° | 59.6° |
| 4 legs, low sprawl (+5) | 51.5° | 58.9° | 56.6° |
| foot_gecko or leg_sucker | 75 to 80° | | |
Between `slide` and `stall` a body walks up and slides back at once. Whether it gains height depends on speed (sprint included), so the gate is checked with real moves, not one angle.

## The gates as data (one home: `data/islands/caldera.gates.json`, read by the rim builder and by every check)
```
wall_band_deg        [54, 60]   Claude's proposal (A245, §8.3), NOT confirmed by the owner. The only place the band lives.
wall_band_min_m      60         §8.3
cliff_margin_deg     6          sectors that are not climbing lines also carry a face >= wall_band_deg[1] + margin, >= 15 m tall
line_max_deg         derived:   min(wall_band_deg[1], clawed 4-leg climb - 0.5), computed from C, never typed
crater_hold_deg      derived:   highest stall reachable in the prologue (step 2) + 2
falls_slot_width_m   6          §8.2; 1.5 (no body fits) if the owner answers no to the falls as a key (§8.8 Q2)
west_scree_open      false      §8.3 check ("no plain exit"); see the owner questions
```
Changing a number means: edit the file, run `make caldera-build`, then `make caldera-gate-test`. No hand edit of terrain.

## Do
1. **Baseline on greybox, before any change.** Record on the branch point:
   - `make godot-first-loop-e2e` (3 seeds × 2 orders): every `e2e final` line (tick, world hash) and pass/fail;
   - `make godot-first-loop-valley-check` (`docs/evidence/first-loop/fl6a-metrics.json`);
   - `make eval-clumsy SEEDS=20`, `make eval-dna`, `make alpha-tools-test`;
   - the island and terrain hashes of greybox seeds 1, 7, 42.
   Save these to `docs/evidence/island/isl-c/baseline-greybox.json`. They are the "no change to the alpha" proof (step 12) and the parity target (step 11).
2. **Which grips can the prologue player reach?** From the parts catalogue and unlock rules (`core/src/stage_parts.c`, `godot/game/data/parts.json`, the nest shop and part-found rules, what Garfio and the valley species drop), list every grip trait combination a player can have before passing the Coloso, with the C numbers above. If `excavadora`, `foot_gecko`, `leg_sucker`, `arm_grasper` or six legs are reachable, say so at the top of the result note; `crater_hold_deg` follows from it.
3. **The crater, derived from greybox (one home for the prologue geometry until Part B).** `tools/island/caldera_from_greybox.mjs` reads `data/islands/greybox.island.json` and writes the prologue part of `data/islands/caldera.island.json`:
   - turn 90° so the pass faces east: (x, y) → (−y, x); the Pass guard (5, −174) becomes (174, 5), as in the draft;
   - lift all heights +60 m, so the crater floor is about 100 m: §8.2's caldera floor is 85 to 125 m, the spillway must run down to the lake, and the floor must stay above the caldera floor at the gap mouth or the crater fills with water;
   - copy the home, grazer and raider hollows, the gentle first ring, the half-see knoll, the grazer and raider channels, the pass channel, the pass ledge, the goat path, the sinkhole approach, the nest and its pond, every mark;
   - **do not** copy the valley cliff ring, the cliff crest shelf, the 40 buttresses or the far grey needle;
   - cut the pass channel at its point at r 285 m; from there the caldera's spillway (step 6) takes over instead of the sea.
   Use `scale_pm` 100 as greybox, so the copy is exact (no rounding). `island-pack-check` fails when the derived part is stale against greybox; that keeps fixes made to greybox during the alpha flowing into the crater.
4. **The crater rim: one eroded ring instead of 40 discs.** Target radial profile on the sim grid (3.125 m), at every azimuth outside the gap:
   | Zone | From the floor edge (r ≈ 175 m) outward | Target |
   |---|---|---|
   | floor | r < 175 | unchanged, PROTECT mask full |
   | talus apron | 12 to 20 m of rise | 28 to 38°, scree, fans below chutes |
   | hold band | ≥ 15 m of rise, continuous | ≥ `crater_hold_deg` (≥ 55° and FL6a's inner face test) |
   | shoulder | to the crest | 35 to 50°, convex |
   | crest | | rounded, 4 to 10 m wide; floor + 44 to 56 m (greybox: + 45 to 50) |
   | outer flank | down to the caldera floor | 15 to 30°, 40 to 50 m below the crest (§8.2) |
   The wall stops reading as a wall when these hold:
   - **Shape:** the crest radius wanders 200 to 240 m with 2 to 4 lobes, and the crest height changes along the ring. Add 3 to 5 slump scallops: arcuate bites 40 to 120 m across, each a different size, where the face stands back and a bigger talus cone fans onto the floor. Add 2 or 3 false breaks: crest saddles 8 to 15 m deep with the hold band intact below them. The gap stays the only real break.
   - **Erosion:** EROSION mask 1.0 to 1.5 on the shoulder, crest and outer flank, so gullies and chutes cut down to the band top; 0 on the band and the floor. Thermal scree makes the aprons. Rivers, caves, sea cliffs and warp stay off (as greybox).
   - **Look:** the v5 visual erosion and the photographic rock and strata (`docs/TERRAIN.md` v5) carry the detail of the band, because the sim band is protected. Write `godot/game/data/looks/caldera.look.json` from greybox's zones turned with the same transform, plus: no forest on faces steeper than 40° (bare rock and strata show), sparse scrub on the aprons, scrub and grass on the crest and outer flank, scattered boulders on the aprons (visual props only, as `valley_props.gd`).
   - **Features:** one rim feature set, no feature repeated around a circle. Fewer than 15 features for the whole crater rim.
   - **Wallness numbers.** Measure them on greybox ("before") and the caldera ("after"); targets are starting values, the owner judges the look:
     - crest height range ≥ 12 m and standard deviation ≥ 4 m (greybox: about 0);
     - crest radius standard deviation ≥ 8 m;
     - no harmonic above 8 cycles per turn holds more than 10 % of the crest-height variance (greybox: the 40-cycle buttress ripple);
     - the crest's elevation angle seen from the nest varies by ≥ 3° around the horizon;
     - ≥ 80 % of azimuths show the three slope zones (apron, band, shoulder).
5. **The caldera around it** (§8.2, every number a starting value from there; the window and the parts it does not build are fixed here). The island is a **window**: a 3.2 km square at n 1024 (3.125 m cells, the same as greybox), centred on the crater. It holds the caldera from x −750 to 1250 and y −850 to 950 with its rim's outer slopes.
   - Rim: ellipse centred (250, 50), radii 1,000 m east-west and 900 m north-south; crest 260 to 340 m, highest on the north; floor 85 m at the lake, rising to 125 m at the north-west foot. Use 4 to 7 overlapping collapse scallops of unequal radius and floor height, not one ellipse; Las Cañadas is scalloped the same way.
   - West: x about −750; the rim is buried under the young volcano. Copy the draft's `Volcano cone` and `Volcano foothills` features at the window's scale. Scree and old flows, closed while `west_scree_open` is false (the scree's top meets the band).
   - Plug at (770, 5), 90 m over the floor; it replaces the grey needle.
   - Two old lava ridges, 25 to 40 m high, from the west scree toward the lake.
   - The lake about (650, 450), 250 by 150 m: a closed hollow whose sill is the falls slot at 85 m, so the priority flood makes its water. Shallow.
   - Spillway: from the gap mouth (about 91 m: greybox's 31 m + 60) down to the lake.
   - Falls slot through the east rim at about (1240, 320): `falls_slot_width_m` wide, sill 85 m, a 60 m drop to a plunge pool outside. Build the terrain only; no water mesh or riding (ISL-E).
   - Two notches as V windows: east, above the falls; south-west, at (−300, 800). Floor 80 to 100 m above the caldera floor, with the band intact below.
   - Lava-tube mouth: a mark only, at (300, −550).
   - Fumarole flat: a gentle warm terrace at (−350, 350), look zone only.
   - Wooded hollow on the west, scrub on the east (look zones).
   - Do not build what §8.6 moves out: the herd ridge, the separate meteor crater, the knoll chain's middle third, the shards.
6. **The climbing lines and the wall band (door 2).** Three lines, north, east (beside the falls) and south, each a rib-like buttress that stands out of the wall, with a continuous route 6 m wide or more at `[wall_band_deg[0], line_max_deg]` from the floor to the crest. Elsewhere the wall has the band (≥ `wall_band_min_m` tall, inside `wall_band_deg`) **and** a face ≥ `wall_band_deg[1] + cliff_margin_deg`, at least 15 m tall, so claws do not climb it. PROTECT mask on the band and lines, because thermal scree at 38° would eat them. `tools/island/caldera_rim.mjs` builds the rim, lines and notches from `caldera.gates.json` and writes them into `caldera.island.json`. Calibrate it by measuring (feature width against measured face angle) and record the calibration in the script.
7. **Pack and load.** Add `caldera` to `make island-pack` and `island-pack-check`, and `make caldera-build` (derive, rim, pack). `TerrainCache.game_params(seed, "caldera")` sets erosion from the island's own block with warp, rivers, caves and sea cliffs off. `Game.island_choice()` accepts `caldera` only explicitly, and so does `-- --island=caldera`, which sets `first_loop`; `persist_settings` stays untouched. Engine limits, checked and written down:
   - features ≤ 96 and points ≤ 1024;
   - evaluator entries ≤ 4096: a spline span costs 16;
   - marks ≤ 32;
   - the sim bound is `half − 2 cells` = 1,593.75 m (`stage_world.c:206`); the prologue stays inside `stage_setup.gd` BOUND 195 m;
   - 32 wild slots, unchanged roster;
   - 256 chunks; generation time and memory (native and Godot, cold and warm).
8. **What the player sees.** The plug's summit is visible from the nest and from the Pass guard through the gap, and hidden from ≥ 70 % of the crater's inner foot (FL6a's needle test, A154). From the crater floor and the caldera floor, no window edge or void is visible. Where the notches show the void, put far haze there and write it down: the far island is ISL-B and ISL-E.
9. **`make caldera-gate-test`**: a native C test, `tests/test_caldera_gate.c`. It loads `caldera.isl`, generates at n 1024 for seeds 1, 7 and 42, and checks two things for each body of the table above plus every grip step 2 found, using that body's own climb, stall and slide from `cp_steer_creature`:
   - a flood with the same edge rule as `test_first_loop_valley.gd`;
   - a straight-up sprint bot every 5° of azimuth, 60 s, reporting the height reached.
   Gates:
   - **crater:** with the gap sealed, no body reachable in the prologue reaches a cell outside; with the gap open, the plain starter reaches the caldera floor;
   - **caldera:** the plain starter (and 2-leg plain) never reaches the outside of the rim; the falls slot is reported separately and is not an exit while ISL-E has not built it;
   - **claws:** the clawed 4-leg light body reaches the crest by each of the three lines and by no other sector.
   The other bodies are reported in an **escape table**, not gated. Columns: body, grip, climb, stall, slide, crater exit, caldera exit and where. Any body without claws that gets out is listed at the top of the result note for the owner.
10. **Make the shared game code island-neutral** (after QA-1 merged). Replace the `== "greybox"` tests in game code with one helper, `Game.is_prologue_island(id)`, true for `greybox` and `caldera`:
    - code: `stage_setup.gd`, `island.gd`, `terrain_chunks.gd`, `look_map.gd`, `game.gd`, `main.gd`, `valley_props.gd`, `greybox_landmarks.gd` (read the island's own marks);
    - tests: port `test_first_loop_valley.gd`, `first_loop_e2e.gd`, `prologue_lab.gd` / `prologue_eval.gd`, `fast_playtest.gd` and `alpha_bench.gd` to take an `island=` argument and read every direction from marks (Pass guard → Pass out), never "north" or `p.y < -200`;
    - the check-only and Make targets take `ISLAND=greybox|caldera`, default greybox.
    The FL6a checks run on both islands, with the needle read by mark kind `spire`.
11. **Parity on caldera.** On the same tree, run the six routes, the FL6a check, `eval-clumsy` (20 seeds), `eval-dna` and `alpha-tools-test` with `ISLAND=caldera`. The gate is case by case against the step 1 baseline: every route, seed and bot that passes on greybox passes on caldera, and the same counts hold. Anything that differs is explained: nest sites moved, a route, a pacing band. Known failing cases on greybox stay "same as greybox". Nest sites and Garfio's home (≥ 160 m, `add_first_loop`) are found on all seeds; print the `first_loop sites` lines for both islands.
12. **No change to the alpha.** With `ISLAND=greybox` every `e2e final` line, island hash and terrain hash equals the step 1 baseline. `make proof` passes untouched; its tie test runs on FLAT terrain, so nothing is re-recorded. `make eval-notes` passes untouched: the owner's notes are greybox states.
13. Merge `claude/v0.1-restore` into the branch, rerun steps 11 and 12, commit; do not merge.

## Part B (after the alpha; a short brief of its own then; listed so nothing is forgotten)
- Flip the default in `Game.island_choice()` for `first_loop` to `caldera`. `greybox` stays loadable for `godot/scenarios/creature/after_first_loop.json` (the one saved scenario on greybox), the owner's notes and `eval-notes`.
- Re-record:
  - `docs/evidence/first-loop/fl6a-metrics.json` for caldera;
  - a caldera twin of `after_first_loop`;
  - the four alpha beats (`creature/alpha_*`, generated from marks: check);
  - the eval-clumsy baseline in STATUS;
  - the package.
- `caldera_from_greybox.mjs` is retired: `caldera.island.json` becomes the home of the crater.
- Port the window into `primigenia.island.draft.json` with the grid ISL-B chose: drop features 0 to 55 except those kept, add the caldera at scale 1560, and move the herd ridge, knoll chain and shards as §8.6 says. Count the feature slots (expected about 80 of 96, or use G2).

## Evidence (JPG, `docs/evidence/island/isl-c/`; look at each image yourself and say plainly when one is not clearly better)
- Before/after stills, same cameras, greybox turned −90° so the views match:
  - the owner's note 153932 viewpoint: find it with `python3 tools/feedback/notes.py list` in the worktree where it was saved, or in `/home/diego/Desarrollo/cpore-feedback-backup/`; if not found, say so;
  - the nest looking N, E, S and W at 2 m;
  - the Pass guard looking out; the Coloso's view in;
  - the caldera floor looking back at the crater; the plug from the gap.
- A slope map, top-down, coloured by the gate bands (< 51.6, plain-walkable; band; line; ≥ cliff), with lines, notches and marks drawn.
- Radial profiles at 8 azimuths, greybox against caldera.
- The wallness numbers table; the escape table; the parity table.
- Generation, memory and a software bench ratio against greybox; the owner's RTX command for `make bench ISLAND=caldera`.

## Suites
`make island-pack-check`, `make island-test`, `make caldera-gate-test`, `make -k test` (known: `tests/test_routes.c:79`), `make proof`, `make eval-notes`, `make eval-dna`, `make eval-clumsy` and `make godot-first-loop-e2e` and `make godot-first-loop-valley-check` and `make alpha-tools-test` with both `ISLAND` values, `make godot-test`, `make godot-play-test`, `make godot-first-quest-e2e` (Star massif; must be unchanged). List every existing assertion changed.

## Report
`docs/briefs/isl-c-result.md`, in this order:
1. what the owner must look at, and the escape-table surprises;
2. the half-page on features and erosion;
3. the grips reachable in the prologue;
4. each table, with the commands;
5. the calibration;
6. what still reads as a wall and why.
Keep a **Handoff** section current: the machine may be turned off at any time. If you cannot commit, leave the work in the tree and say so.

---
## Planner's notes (for Claude; not for the agent)
- **Assumed:**
  - erosion with PROTECT and EROSION masks can make gullies and aprons without moving the protected floor (TERRAIN.md and island.h say so; not measured on a crater);
  - a 128² mask over 3.2 km gives 25 m texels, fine enough for a 39 m wide band;
  - feature combination allows scalloped calderas from overlapping plateaus;
  - the prologue's placement is all by search and marks (`add_first_loop`, `valley_props.gd`), so a turned, lifted crater places the same way;
  - the alpha beats are generated from marks.
- **Open questions of §8.8 that block it:**
  - **Q4 (2 km, 40 to 60 min) blocks steps 5 and 6** (the caldera rim's place and size). Steps 1 to 4 and 7 to 12 do not depend on it, so launch now and the rim takes the answer when it comes. A change of size is about one day of rework.
  - Q1 (band) and Q2 (falls) do not block: each is one value in `caldera.gates.json`.
  - Q3 (Saltarroca or Garfio carries claws) does not block, but if Garfio carries claws in the crater, `crater_hold_deg` rises to about 65°; step 2 catches it.
- **Risks:**
  - Bodies with six legs, arms or low sprawl get 56.6 to 59.6° without claws, so they may climb the 54 to 60° lines. The table shows it; the gate is leaky by design unless the owner says otherwise.
  - The band's low end, 54°, is below a plain 4-leg body's stall (54.5°), and sprinting may gain height on it; expect the check to push it to 55°.
  - foot_gecko or leg_sucker (75 to 80°) climb anything a 3.125 m grid can hold as a band; if they are reachable in the prologue, the crater needs near-vertical steps.
  - Thermal scree and the bedrock sweep may still flatten protected faces.
  - The window's edges may show through the notches.
  - Six-route e2e pacing already fails on greybox (STATUS), so parity, not absolute pass, is the gate.
  - Generation at n 1024 with erosion and climate is about 12 s natively (topography §1.1), against the alpha's erosion-free n 512: first load is slower.
  - Merge conflicts with QA-1, ALPHA-6 and ISL-B in the shared files.
- **Size:**
  - Part A: about 25 files (8 new). 4 to 5 agent-days for steps 1 to 9 (terrain and gate), 3 to 4 for steps 10 to 12 (prologue port and parity). Better as two agents in sequence on the same branch.
  - Part B: about 1 to 2 days, plus the draft port after ISL-B.
- **Contradictions and what I followed:**
  1. island-design §2 says the buttresses are "100 m high" and that 46 of 54 features are buttresses. greybox has 40 buttresses topped at 85 m over a 33 to 45 m floor (walls of about 45 m) and 6 other plateaus; I followed the data.
  2. island-design §3 "the sim stops at 195 m": that is the FLAT bound and the nest search box; a heightfield world's bound is `half − 2 cells`; I followed the code.
  3. The gap is "16 m wide" in the docs but its floor is 12 m (`check-greybox.mjs`, "12m grid-safe slot"). I kept the data.
  4. The crater floor is 80 m in the draft and topography, but §8.2's caldera floor is 85 to 125 m, and the crater must drain into the lake. So the crater is lifted to about 100 m. Only absolute heights change; nothing relative.
  5. §4's ISL-C (plume, dune and the 12 s reveal at the pass) is replaced by §8.7's ISL-C (the plug from the gap; the reveal moves to ISL-E). I followed §8.7, the later and A245-backed text.
  6. "the first-quest e2e still passes" (§4): that e2e runs on the Star massif, not the valley. The valley's real suites are the six routes, FL6a, the evals and the alpha tools, so I gated on those.
  7. A66's "plain body holds 51.6°" is true only for light bodies with four or more legs; a 2-leg clawed body slides at about 55° and cannot climb the lines.
  8. §8.3 says "no plain exit" and §8.4 lists three keys, but §8.2 calls the west "the hard way". I kept the west closed (`west_scree_open` false) and asked the owner.
