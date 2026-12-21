# Valley look plan: mountains, flora and water for the alpha (VAL)

Plan for `docs/plans/valley-look.md`, 2026-12-21. Main pillar: 5 (a world that looks real). It also serves pillar 4: the half-seen ridge and the far caldera wall pull the player on.

**In short:** the "mesas" come from the island data, not from the renderer. The valley floor is a flat plateau. The rim is a ring of 40 flat-topped plateau "buttresses" with 3.5 m cliff feathers, and nothing erodes them. For the alpha, the mountains should be look-only: sculpt the ground the player can never reach, add crags from the downloaded cliff scans, put a far caldera ring beyond the grid, and fill the floor with plants and rocks. None of this touches the sim, so every hash stays the same. The real reshape of the terrain waits until the valley is set inside the island (A242.10), because the caldera crater rim gets rebuilt at that point anyway.

## 1. Terrain today (verified by reading)

- **Source.** The terrain comes from `data/islands/greybox.island.json`, packed into `godot/game/data/islands/greybox.isl`. The island is 1,600 m square on a 512 grid, so cells are 3.125 m. `CP_TERRAIN_VERSION` is 5.
- **No erosion.** `terrain_cache.gd:56-60` turns off erosion, thermal, warp, rivers and caves on purpose (FL1).
- **What makes the mesas** (`core/src/terrain_layouts.inc`, `shape_height`):
  - A `PLATEAU` sets the height to a flat top (`top + 6·hills + 4·rd2`) and blends to the ground over its cliff width. It also wipes out every ridge within its radius plus two cliff widths (`peaks *= 1 - plat`).
  - Greybox stacks these plateaus: the "Gentle first ring" (flat top at 45 m out to r 175 m) is the valley floor. The "Cliff crest shelf" is flat at 85 m from r 245 m. The 40 "Cliff buttress" plateaus sit at r 210 m, 25 m across, top 85 m, with a 3.5 m cliff. The `RING` at 210 m is 40 m high.
  - Result: a near-vertical wall about 40 m high with a flat top, as level as a ruler. The ISL-C metrics measured it: crest height range only 6 m, 99 % of the inner rise steeper than 60°, and 85.5 % of rim pixels steeper than 60°.
- **What the sim reads.** The C world uses the 3.125 m height grid:
  - Bodies are limited by their grip (51.6° for plain bodies).
  - `cp_stage_can_walk` refuses steps steeper than about 54–58° along the direction of travel.
  - Water deeper than 0.7 m blocks movement; shallower water can be waded. Nothing swims or drinks.
  - The play area is closed by the wall, and the only way out is the 12 m northern slot. The FL6a flood test proves this.
- **The rendered ground** is a visual heightfield four times finer (2048², 0.78 m cells), made in `godot/extension/visual_terrain.cpp`. It may differ from the sim by tanh-clamped budgets: 0.4 m on walkable ground, 0.06 m near water, 10 m on steep rock. Creature feet, grass, the camera and the pointer use this visual surface. The sim never does.
- **Already dressed:**
  - Ground PBR from I1-2.
  - The PW-1 painted forest ring: about 1.7k pines, 2.1k broadleaf trees and 1.1k bushes at r 95–178 and 184–262 m. Visual only, with camera-occluder proxies.
  - GPU grass.
  - Plants from `flora.json` through `flora_placement.gd` and `island_props.gd`.
  - The FL6a stand-ins: the Coloso silhouette, the sinkhole disc and 8 boulders.
- **Never built:** I1-3 (scatter and clutter), I1-4 (forest and water) and painted-4 (water). Their briefs are still on main.
- **What pins the terrain:**
  - `island-pack-check`: the blob bytes plus the FL6a asserts in `check-greybox.mjs`.
  - Terrain hashes a3cf584f632226f0, cb2e7fd26e1b8404 and 0dbccb25ef7809cc (from `look_facts`, `after_first_loop.json`, `fl6a-metrics.json`).
  - The first-quest e2e: tick 7398, hash 842cb0e89089d1c4.
  - The first-loop e2e replay hashes for each seed.
  - `godot-first-loop-valley-check`: inner face at least 55°, the only crossing of the ring is the northern slot, the needle is visible from the nest and hidden from at least 70 % of the inner foot, the goat path grade is at most 0.35, and the ledge is at least 14 m above the guard.
  - `make proof`.
  - Note: `routes_test` and the C `first-quest-test` run on Star massif and the flat arena only, not on greybox.

**Can change without the sim:**
- Terrain shading, texture blends by slope, height and exposure, and detail normals.
- The visual heightfield within its budgets. New in this plan: a large budget inside an authored zone that is proven unreachable.
- Props, trees and grass with no collider.
- Meshes outside the 1.6 km grid.
- Fog, sky, light, sound and the water shader.

**Cannot change without a new first-quest baseline:**
- Sim heights, slopes, walkable area, pond cells and depth.
- Nest and mark positions.
- The C trunk records. Greybox has exactly one; its species is unverified.
- The grazer reed site, which the sim places (`stage_nest.c:205`).
- Anything that collides.

## 2. Mountains instead of mesas

**(a) Look-only. Recommended for the alpha.**
- **Backdrop zone.** Add a "backdrop" zone to `greybox.look.json`: a ring from r ≥ 222 m out to the grid edge, minus the pass corridor (±25 m around the pass line) and the needle's sight cone from the nest. A test proves the zone has no cell in common with the reachable flood (grip of the most capable body in the alpha, can_walk step rule, seeds 1, 7 and 42), with a margin of at least 6 m.
- **Sculpt the zone.** In `visual_terrain.cpp`, an opt-in `backdrop` option gives that zone a budget of +120 m / −5 m and a ridged-mountain function: summits of 110–170 m, saddles, spurs, and a talus flank going down onto the 85 m shelf. The inner face keeps its 10 m cliff budget but gets strata ledges and gullies. Inside the valley, the wall stays steep exactly as the sim has it. Behind it, the skyline becomes mountains.
- **Far caldera ring.** One generated ring mesh at r 900–1,500 m, standing in the sea plane and drawn with the terrain material and stronger haze. It is the caldera wall of A245, seen in the distance and from the menu fly-in (A190).
- The PW-1 trees should follow the new flanks and thin out above 38° (to check: they must sample `visual_ground` after the sculpt).
- **Limit, stated plainly:** the floor cannot gain real relief this way. It stays inside 0.4 m. Plants and rocks have to break it up instead.

**(b) Reshape the real terrain.** Erosion on; ridged crowns instead of plateaus, or a `PLATEAU` that does not erase ridges (a core change, terrain version 6).
- **What it costs:** a new greybox blob, new terrain hashes, a new first-quest baseline and first-loop replays. The tests for the wall face, the slot and the needle have to be rewritten as W1–W5 targets. The goat path, the sinkhole leash (+4 m), the 75 m nests, the EV-1 proof and the bots all need to be checked again.
- **Evidence from the caldera branch:** `island/isl-c-caldera` did this with data alone, rotated 90° and lifted 60 m. Round 3 looks like mountains, but erosion is chaotic: any data edit needs the gates recalibrated (about 25 minutes per gate run). The zig-zag gate for clawed bodies still fails, and the owner's decision on it is pending.
- **Recommendation:** none of this before the alpha. Do it once, when the valley moves into the island, by adopting the caldera's crater crown (VAL-6).

## 3. Flora

**What exists.**
- Recipes and placement: `flora.json` (31 recipes) placed by `flora_placement.gd`, either by habitat or by climate (on the greybox, the climate maps are generic and `use_veg` is off).
- Rocks: three procedural kinds.
- Trees: PaintTree style C, with three LODs. Triangle counts: pine 918 / 152 / 6; broadleaf 1,304 / 380 / 6; bush 200.
- Grass: GPU MultiMesh in a torus around the player.
- No plant collides or feeds the sim. The only sim "food" is the grazer reed: the sim places it and `nest_markers.gd` draws it.
- **Food:** the downloaded fruit is not needed for the quest. Improve the reed's look instead (it is drawn by `nest_markers.gd`, so this stays look-only).

**The downloads.** I opened each one in Blender headless; sizes are in each file's own units.

| File | What it really contains | Verdict |
|---|---|---|
| peak_cliff_mountain_rock | 20 scanned peak and cliff chunks, 48–63k triangles each, one shared 1024 texture | **Adopt 8.** Decimate to ≤ 3k (near) and ≤ 600 (far), bake normals at 1024, use our rock material. Crest crags and backdrop peaks. |
| desert rocks pack | 15 rocks, 264–5k triangles, 1024 textures | **Adopt the shapes** (≤ 1.5k triangles), with our rock shader; the desert colours would clash. |
| lowpoly rocks | 84 rocks at 150 triangles each (LOD4 only), 256 px each | **Adopt 12–16** for stones and scree. |
| simple_grass_chunks | 8 scanned plant clumps, about 10k triangles each | **Adopt 2–3** at ≤ 600 triangles as accent tussocks within 25 m, then check against A161. |
| cloudy_mountain | Mountain scan, 120k triangles in 4 pieces | Possible single far landmark at ≤ 8k; otherwise reference. |
| snowy_mountain, lakeside | A 260k heightfield tile with snow; an 850k whole scene | Reference only. |
| big banyan | 262k triangles, 4,008 objects | Reference for a PaintTree "madre de agua" landmark at the pond. |
| big_old_tree, tree_scene, tree_low_poly | 31k triangles of leaf planes; 2,775-triangle low-poly trees; a 1.6k stylised tree | Reference only: they clash with the approved style C (A189). |
| realtime_grass | Card grass, 2,013 objects | No: the owner already approved the current grass. |
| fruits | 100 supermarket scans (apple, banana, pepper, cabbage…), 1k triangles each | **No.** Cultivated produce does not belong on a wild island. |
| cobwebs, ice | — | Not for the valley. |

Derived meshes go in the repo with a line in `tools/ship/CREDITS.txt`. The source files are never committed.

**Species target.** The valley needs about 8 plant kinds visible within 40 m of the nest, plus 3 rock sizes and logs:
- grass plus 2 accent clumps;
- *hierroflor* (its habitat is "crater") and *velilla* in the hollows;
- *vetirroja* on disturbed ground;
- *perlilla* and *trenza_de_ribera* at the pond;
- *jara_de_risco* on rock.

**Placement rules.**
- **Slope:** grass and herbs below 25°; shrubs below 35°; rock clusters at slope breaks and above 35°; crags only on unreachable cells.
- **Moisture:** mud with no tall plants within 0–3 m of water; bank plants at 3–12 m.
- **Clustering:** Poisson-disc patches using `patch_count` and `patch_radius`, with 60/30/10 % large/medium/small.
- **Clearings:** the existing keep-outs (nest r 15, marks r 12, guard r 20, lanes ±4 m), plus quest-route corridors.
- **Paths:** anything taller than 0.45 m stays at least body radius + 1.5 m from every quest route.
- **Marks:** each mark's top stays visible from the hatch camera and from 15 m before it along its route.

## 4. Water

**What exists (verified).**
- The nest lake is at (0, 40) m, r 6 m, carved 10 m deep. It has 34–37 pond cells, at depths given by the routing water level.
- The sim reads its depth (`cp_stage_water_depth`): deeper than 0.7 m blocks. No swimming or drinking.
- `water.gd` draws quads on the pond cells. `water.gdshader` has depth colour from the exact ground, a foam band, sine normals and an alpha of 0.6–0.96. It has no refraction or absorption through the water, so anything underwater barely shows.

**Cheap improvements (look-only):**
- Depth absorption and a visible bed. On the lit tier this uses the screen depth (Forward+); the light tier keeps today's water.
- A soft shore rim and a wet band on the bank.
- Fresnel reflection on the lit tier.
- Ripple rings from up to 8 creatures in or near the water.
- Bank plants and rocks, and the landmark tree.
- One 3D water-lap loop through `audio_manager.play_at`. This needs a CC0 sound.

**Needs the sim (not in the alpha):** swimming, drinking, rivers, a bigger pond.

**What the octopus (OCT-1) needs:**
- At least 6 cells 1.5 m deep or more (step 0 checks this).
- The absorption, so its body darkens with depth.
- The ripple input, for when it surfaces.
- A perching rock.

## 5. Performance without a GPU

Agents cannot measure frame times; software GL only gives counts. So every stage is bounded by numbers the bench gives on software GL:
- draw calls, objects and primitives at the bench spots (`alpha_bench.gd`);
- MultiMesh instance counts;
- shadow-casting instances inside the shadow distance;
- texture MB;
- the light-tier ratio against the previous commit, which must stay ≤ 1.10.

Caps:
- **Overall:** at most 1,500 draw calls on the high tier and 600 on the light tier (i1 plan §4). An old smoke run already showed 1,510 at the nest, so stage 0 of VAL-1 measures again before adding anything.
- **Grass overdraw:** no more cards within 20 m than the current `grass` setting.
- **Shadows:** no shadows from clutter, or from anything under 1 m.

**The owner, once:** fix the power cap (`sudo systemctl enable --now nvidia-powerd`), then run `make bench BENCH_TIER=high BENCH_LOOK=dressed BENCH_ABLATE=1` (about 15 minutes) after VAL-3 and after VAL-4. The target is an average of 60 fps or more and p95 ≤ 20 ms at 1440p.

## 6. Stages

| Test | Alpha | Pillar | Content | Main files | Who | Numbers that prove it | Days |
|---|---|---|---|---|---|---|---|
| **VAL-1** | yes | 5, 4 | Stage 0: baseline, 8 fixed cameras, fly-through path. Backdrop zone and proof of no overlap. Visual crest and face sculpt. Far caldera ring. Distance haze. | `visual_terrain.cpp` (option, off by default), `terrain_data.gd` (`RENDER_PREP_VERSION` 6), `greybox.look.json`, new `backdrop_ring.gd`, `environment.gd`, new `devtools/tools/valley_stills.gd`, new `tests/test_valley_backdrop.gd` | Sonnet 5.5 or Codex (terrain is critical code) | Unchanged: the three terrain hashes and ground_sha, `island-pack-check`, first-quest 7398/842cb0e8 twice, first-loop replays, the valley check, Star massif's vhash. Zone ∩ flood = 0 cells. On the visual surface: crest range ≥ 60 m (was 6) and W4 ≤ 50 % (was 85.5). Needle visible by visual ray. Reachable cells: p99 \|visual − sim\| ≤ 0.5 m. Nest draw calls +≤ 6, primitives +≤ 150k. | 2.5 |
| **VAL-2** | yes | 5 | Crags (peak scans) on the crest and face; talus only on unreachable cells; floor boulders ≤ 0.45 m. New path-clearance checker. | new `valley_rocks.gd`, `tools/blender/valley_rocks.py`, `tests/test_valley_clearance.gd`, `CREDITS.txt` | Sonnet 5.5 | Hashes as in VAL-1. Clearance violations 0 on 3 seeds. Marks visible 100 %. Five checks written up. ≤ 20 draw calls, ≤ 120k triangles in view. | 2 |
| **VAL-3** | yes | 5, 4 | Floor flora and clutter (I1-3 revised): ≥ 8 kinds, clumps, logs, reed look. | `flora_placement.gd`, `island_props.gd`, `flora.json`, `grass.gd` | Sonnet 5.5 | Hashes unchanged. Clearance 0. ≥ 8 kinds within 40 m of the nest. Share of 5×5 m floor cells with nothing taller than 0.2 m ≤ 60 %. ≤ 60 draw calls and ≤ 300k primitives added. ≤ 300 new shadow casters. Light-tier ratio ≤ 1.10. | 2.5 |
| **VAL-4** | yes, if the owner passes it | 5, 4 | Pond look, ripples, bank, landmark tree (visual mesh only, same trunk), sound. Clears the way for OCT-1. | `water.gdshader`, `water.gd`, `paint_tree.gd`, `audio_manager.gd` | Sonnet 5.5 | Hashes unchanged. ≥ 6 cells ≥ 1.5 m deep on each seed. Bed-to-deep luminance gap ≥ 20 % in a fixed still. Water draw calls +≤ 2. | 2 |
| **VAL-5** | yes | 5 | The owner's one GPU bench; trims applied in the i1 §4 lever order. | — | Owner (20 min); Sonnet applies the trims | ≥ 60 fps average, p95 ≤ 20 ms at 1440p. | 0.5 |
| **VAL-6** | no (island) | 5, 6 | Real crater crown from the caldera work, erosion on, new baseline. | `core/`, island data, valley tests | Sonnet 5.5 (Opus plans it) | W1–W5 targets of ISL-C. Gates pass. New hashes recorded. Prologue e2e passes. | 6–8 |

**Evidence for every stage:**
- Before/after stills from the same 8 fixed cameras: hatch, nest N/E/S/W at creature eye height, valley floor toward the wall, pass guard, pond close-up, a 150 m orbit.
- A 60 s fly-through MP4 with before and after side by side.
- One web page (open it and check every media path before sending), plus the counts table.

**Risks:**
- Raised crests lengthen shadows at dawn and dusk.
- The camera may clip into sculpted rock near the wall.
- Mixing scanned and procedural rocks can look inconsistent. Mitigation: use our own material only.
- The WIP limit in `AGENTS.md`: with more than 3 finished branches waiting, VAL-1 must wait.

**Kill criteria:**
- VAL-1: if the crest range cannot reach 40 m without hiding the needle or clipping the camera, after 1.5 days, drop the sculpt and keep the crags and the far ring.
- VAL-3 and VAL-4: any clearance violation that cannot be fixed, or a light-tier ratio above 1.10 after the trims, means the content is cut.

## 7. Questions for the owner

1. **Mountains for the alpha:** look-only behind the rim, which you can see but not climb? The real reshape comes when the valley goes into the island. *Recommended: yes.*
2. **Trees:** keep the approved painted trees and use the downloaded trees only as references (the banyan as the model for one big tree at the pond)? *Recommended: yes.*
3. **Fruits:** the download is supermarket produce. Leave it out and improve the grazers' reed instead? *Recommended: leave it out.*
4. **Water in the alpha:** a better look, ripples and sound, but no swimming? *Recommended: yes.*

## 8. Verified and assumed

**Verified by reading:** the feature evaluator, the greybox data, the cache parameters, the visual budgets, the water shader and its mesh, the sim's water and grip rules, the tests and hashes listed above, and the ISL-C round 3 numbers. The contents of the downloads were checked in Blender.

**Assumed, not checked:**
- that PW-1 trees sample the visual ground;
- the species of the one C trunk;
- that the 1,510 draw-call smoke run is out of date;
- that no current alpha body grips steeper than 60° (VAL-1's flood check confirms or refutes this).

### Critical files for implementation
- /home/diego/Desarrollo/cpore/godot/extension/visual_terrain.cpp
- /home/diego/Desarrollo/cpore/godot/game/data/looks/greybox.look.json
- /home/diego/Desarrollo/cpore/godot/game/island/island.gd
- /home/diego/Desarrollo/cpore/godot/game/island/flora_placement.gd
- /home/diego/Desarrollo/cpore/godot/game/tests/test_first_loop_valley.gd
