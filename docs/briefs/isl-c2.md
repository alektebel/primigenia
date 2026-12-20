# ISL-C round 2: a mountain, not a wall (crater rim and caldera wall rebuilt)

**Round 2 of ISL-C part A, on the same branch.** Round 1 (`docs/briefs/isl-c.md`, result `docs/briefs/isl-c-result.md`) gave a working `caldera` island, gate test, metrics and stills. It did not cure the owner's complaint. The agent's own verdict was "it still reads as a wall". The planner agrees after looking at `stills/before-after-valley-floor.jpg`, `before-after-nest-E.jpg` and `-S.jpg`, `caldera-caldera-floor-back.jpg` and the shaded map. From the floor the rim is a flat-topped 20–30 m near-vertical slab that fills the frame. From above, the caldera is a four-lobed blob with a parallel ring line, straight trenches and stamped discs. This round rebuilds the two rims as mountains and keeps every guard of round 1. The prologue port (old step 10) and parity (old steps 11–12) stay out.

Pillars: a world that looks real (5); exploration, things half-seen (4); your body, your rules (6), for who may climb out. Decisions: A245 (crater inside the caldera, two doors), A247 (island work before the alpha; 2 km), A242.4 (terrain identical in every seed, only the life varies), A59, A66 and A117 (grip, slide, visible slip), A154 (half-seen), A204 (keys at the Coloso). Tracker test: **ISL-C** (proposed ISL-3), round 2. The owner watches two orbit videos and the before / round 1 / round 2 sheets, then says whether the walls still read as walls. Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`. Result note: `docs/briefs/isl-c2-result.md`. Evidence: `docs/evidence/island/isl-c2/`.

Rules: `AGENTS.md`.
- Godot only headless or with software GL (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a`, `--rendering-driver opengl3`, `--audio-driver Dummy`), always under `timeout` and `nice -n 10`, with `--check-only` first. Never use the GPU.
- Kill only the pids you recorded. No installs, no pushes. Evidence stills as JPG.
- **No change to `data/islands/greybox.island.json`, `greybox.isl` or `greybox.look.json`.** No C core change unless step 0's owner answer allows the one flag in "If data is not enough". No event id, snapshot number or stage version: if you need one, stop and report.
- The crater floor stays the derived part (`caldera_from_greybox.mjs`, checked by `island-pack-check`).
- The machine is loaded (load about 30). Plan renders accordingly; see Evidence.

## Why round 1 looked like a wall (the planner's reading, from the code; verify each point in step 1)
1. **The gate rule made a wall.** "A continuous band of ≥ 15 m at ≥ 74° all round" was built as a 3 m-wide hollow plateau stepping 20–30 m. It sits at the bottom of the rim: band top 118 m on a floor of about 100 m, under a short apron plateau at 105 m. So the near-vertical part is at eye level, it is 40 to 55 % of the rise, and above it lie flat shelves. Position and proportion matter as much as continuity.
2. **Plateaus erase every mountain feature near them.** In `shape_height` (`core/src/terrain_layouts.inc` 365–372), `peaks *= 1 - plat`, with `plat = 1 - smoothstep(w, w + 2*w2, d)`. Every RANGE, RING and MASSIF is suppressed within a plateau's flat radius plus two cliff widths.
   - The "Caldera upland" plateau (flat radius 1250 m around (250, 50)) suppresses peaks over the whole window.
   - "Volcano foothills" (330 + 2 × 320 m) reaches the crater's west rim.
   - "Pass ledge" (6 + 2 × 36 m) wipes out ridges near the gap.

   That is why no ridged crest, spur or summit was possible ("those are suppressed inside plateaus; I did not find a data-only way"). It is also why every top is flat.
3. **The lines were designed below the plain body's limit.** The nominal ramp was 48°. The plain body holds 51.6°, so only noise kept the starter off the lines, and that same noise stopped the claws.
   - The wobble is mis-described in the result. At `scale_pm` 100 the channel centre-line wobble (`cx = Xd + 55*noise2(X*0.0065, ...)`, lines 415–416) is ±5.5 m at a wavelength of about 150 m, not 55 cm at 1.5 m. Along the line it changes the grade by only about ±7–10 %.
   - My reading of the movement code is the likelier cause. `cp_stage_can_walk` (`core/src/stage_world.c`, around line 262) refuses any 0.25 m sub-step that rises more than `1.2 × run + 0.04` m. That is about 54–58° along the direction of travel, for every body whatever its grip. A body can only cross steeper ground on a diagonal, and a 10 m line (3 cells) leaves no room to zig-zag.
4. **The terrain changed with the seed.** A242.4 says the island terrain is the same in every seed. The caldera was instead generated per seed, so faces drifted by 14 m or more between seeds. That forced six-seed masks and worst-seed tuning.

**What cannot change with today's sim (said plainly).** Keeping a body in needs a closed loop of something it cannot cross: ground steeper than its limit, water deeper than 0.7 m, or obstacles. It cannot be "not continuous". What can change is:
- where the loop sits: at the top of a big concave slope, not at its foot;
- how much of the rim it is: 10 to 25 % of the rise, not 50 %;
- what it is made of: summit crags, lava-flow fronts, a lake shore;
- how it looks: crest height, saddles and set-back summits break it up.

Real calderas keep their summit cliffs too: Las Cañadas, Santorini and the caprock ledge at Meteor Crater. Barriers that do not need a steep loop (stamina on long climbs, scree) need new sim code; see the owner questions.

## Barriers in the sim today (read from the code; confirm in step 1)
| Barrier | In the code today? | Where | Blocks |
|---|---|---|---|
| Ground steeper than the body's grip | yes | `steep_up`, `walk_ok`, the walk and fall code in `stage_world.c`, and `cp_stage_grip_deg` in `steer.c`. A body cannot walk up past its grip. Click-walk (GO) plans only where the slope is within `min(grip, 1.26 × climb)` and at most `climb` along each 1 m. Keyboard (HEADING) slides above `climb`. | by grip |
| Steepness along the direction of travel (≈ 54–58°) | yes (my reading) | `cp_stage_can_walk`, the `1.2 × run + 0.04` check | every body going straight up |
| Slowing on slopes | yes | `cp_steer_slope`: speed × √(1 − grade/stall). The starter moves at 63 % speed at 40° and 53 % at 45°. | nothing: it is slow, not a barrier |
| Deep water | yes | `cp_stage_water_depth > 0.7` refuses walking and the planner; jumping is refused in water deeper than 0.3 m. There is no swimming in the stage sim. Water comes from the sea and from flooded hollows (the priority flood). | **every body** |
| Placed obstacles (circles, up to 1024) | yes, unused | `setup.obstacles`, set to `[]` in `stage_setup.gd` | every body. Placing them is game code, not core. |
| Tree trunks | yes, but only by climate rule | `flora_place.c`: jungle or dry forest, canopy ≥ 0.3, p ≥ 900 mm, spaced to stay passable | not a tool without a core change |
| Undergrowth slowing | shipped off | `CP_FIELD_COVER_SLOW_SHIP 0` | — |
| Jump | yes | apex ≤ 1.2 m; the landing slope is checked every tick | cannot clear a 3 m step on this grid. Test it anyway (step 8). |
| Stamina on a long climb, scree sliding back, loose ground, cold | **no** | walking costs no stamina (`stage_world.c` around line 3222); there is no substrate map (A66: "no hoof penalty until a substrate map exists") and no temperature in the stage sim | new sim code: owner question 3 |

## The gates as data (`data/islands/caldera.gates.json` stays the one home)
```
wall_band_deg        [54, 57]   the climbable sectors' crux, as the sim reads it. The one grip-band value (owner Q1). The test checks it against C:
                                lower end > plain hold 51.6 + 2, upper end < clawed keyboard climb 57.8 - 0.5.
hold_deg             derived:   highest grip a prologue body reaches (70.0 from C, round 1 step 2) + 2 = 72. Round 1 used stall + 2 = 76.1,
                                but steep_up and the planner stop at grip. Verify; if the bots show a leak between 72 and 76, use 76.
crown_rise_m         crater [10, 25]; caldera [20, 40]
sector_min_width_m   150        each climbable sector, measured along the crest
falls_slot_width_m   6          unchanged
west_scree_open      false      unchanged
terrain              { "seed": 1, "warp_m": 40, "thermal_iters": 16, "talus_deg": 36, "droplets": 120000, "stream_iters": 0 }   starting values
```
- The `terrain` block is read by `game_params("caldera")`, by the C gate test and by every tool. No copy is typed anywhere else; `island-pack-check` fails on a mismatch.
- Greybox's branch of `game_params` is not touched.

## Do
0. **Start.**
   - Merge `claude/v0.1-restore` (which now holds integrate/alpha-rest) into the branch.
   - Rerun the greybox hash proof of round 1 §4.7 (terrain hash, vhash, ground sha; seeds 1, 7, 42). It must equal `baseline-greybox.json`.
   - Commit.
1. **Verify the reading above, then write half a page at the top of the result note.**
   - The plateau suppression: which round-1 features suppress which. Use a 1-line probe: generate with a RANGE inside and outside a plateau's `w + 2*w2`.
   - The channel wobble at `scale_pm` 100, and the round-1 description corrected.
   - **A table per body for the bodies in round 1 §4.2.** Columns: keyboard limit (slope magnitude before it slides), click limit (planner hold), straight-up cap along the direction of travel. Measure the last on a synthetic plane at 50, 52, … 62° with a tiny C check (scratch, not committed) for a walk at jog and at sprint.
   - Whether jumping can beat a step of 1 to 3 cells.
   - Why stream power filled the basin (`stream_power`: the `pond > 0` branch fills closed pits by half the pond depth each step). Report the lowest outlet of the crater and of the caldera.

   If any reading is wrong, say so and say what changes below.
2. **One terrain (A242.4).**
   - `game_params(seed, "caldera")` uses `terrain.seed` whatever the life seed. So do the gate test, metrics, maps and stills.
   - Every gate below is checked on that one terrain.
   - Terrain seeds 7 and 42 are reported as a fragility check only, not gated.
   - Masks and calibration are built from the one terrain, so the six-seed PROTECT widening of round 1 goes.
3. **The crater rim as a mountain** (`tools/island/caldera_rim.mjs` rewritten; numbers in `caldera_params.json`). The floor (r < 175 m, the derived part) is unchanged. The target profile, at every azimuth outside the gap sector (east ± 15°), reads from the floor edge outward:
   | Zone | Rise above the local floor (m) | Horizontal (m) | Grade as the sim reads it | Who walks it |
   |---|---|---|---|---|
   | apron and fans | 0 → 15–25 | 40–70 | 10–30° | everyone |
   | mid slope: ribs and gullies | → 40–65 | 35–60 | 30–45° (gully floors ≤ 45) | the starter, slowed to 53–70 % |
   | upper slope | → crown foot | 8–25 | 45–60° | the starter stops at 51.6 (click) or 45 (keyboard) |
   | **crown** | +10 to +25, up to the crest | 3–8 | the steepest cell on every downhill line ≥ `hold_deg` (72; aim for 74) | no prologue body |
   | crest | 155–200 m (+55 to +100 over the floor) | 0–8 wide, a cusp or rounded | — | — |
   | outer flank | down to the caldera floor (96–120 m) | 80–220 | 18–35° | — |

   Plan targets:
   - crest radius 260–330 m;
   - inner width (floor edge to crest) 85–155 m;
   - the rim belt (floor edge to outer foot) 170–350 m;
   - at least 4 saddles 12–25 m lower than their neighbours (the crown continues through each, as a hanging notch);
   - at least 3 summits 15–35 m above the crest line, set back 20–60 m outside it.

   Recipe (data only; the features exist):
   - **No plateau on the rim.** Delete the rim shelves, shoulders, bands, slumps and the "Rim apron". Keep the floor's own plateaus.
   - **Two closed RANGE spline loops around the origin, both with the SPLINE flag and 12–16 control points.** Each point carries its own `hw` and `h`; that per-point control is what calibration (step 5) turns.
     - The **body** loop: wide, `hw` 90–140 m, ruggedness `k` 400–800 permille, peak `h` 45–70 m. It makes the apron, the mid and upper slopes, and the outer flank.
     - The **crown** loop: narrow and tall, `hw` 20–40 m, `k` 0, `h` 10–25 m above the body loop's crest.

     The crest profile `(1-q)²(1+0.5q)` is steepest at the crest and the two loops combine by max. So the crown sits where the narrow loop rises above the wide one: on top. Put the loop seam inside the gap sector.
   - **Saddles.** Lower `h` and `hw` together at 4–6 control points, so the crown keeps its angle while the crest dips. Where a crown cannot reach `hold_deg`, cut a short CHANNEL notch across the crest whose inner end stops above the crown (a hanging notch).
   - **Summits.** 3–5 MASSIFs centred 20–60 m outside the crest, axis tangent, across 60–140 m, along 80–200 m, `h` 15–35 m above the crest. Their angular spurs give radial ribs on the outer flank; they raise the skyline without touching the inner crown.
   - **Ribs into the floor.** 3–5 short straight RANGEs from the crown foot down to r 185–200, `h` 6–15 m, `hw` 15–30 m. Do not end a rib inside the floor (r < 175).
   - **The gap.** It is the one place where a cliff is right.
     - Two gate buttresses flank the narrows: PLATEAUs, each two overlapping discs of unequal radius (12–30 m). Their suppression radius stays inside the gap sector.
     - The narrows keeps its 12 m floor from r 165 to 205. Its walls hold `hold_deg` from the floor up to the crown on both sides. That is where the crown loop is closed by the Coloso.
     - Beyond r 205 the breach opens to 50–120 m wide at the outer foot, with walls at 35–55°.
     - Keep the pass ledge, goat path and sinkhole exactly. The ledge's suppression (78 m) is why the buttresses are plateaus.
   - **Warp.** `terrain.warp_m` (starting value 40) warps feature coordinates. It fades from zero at the nest to full at 700 m (`wfade`), so the crater rim gets about a third of it.
     - After warp, every prologue mark is within 2 m of where its feature puts it.
     - The narrows floor is still ≥ 12 m wide at the Pass guard (174, 5).

     If not, lower `warp_m`; or, since there is one terrain, move the gap features by the measured offset.
4. **The caldera as a mountain.** The §8.2 numbers stand (ellipse centred (250, 50), radii 1000 m east-west and 900 m north-south, crest 260–345 m, highest on the north, floor 85–125 m). Inner profile:
   | Zone | Rise (m) | Horizontal (m) | Grade as read |
   |---|---|---|---|
   | apron, fans, scree | 0 → 25–45 | 60–120 | 12–32° |
   | mid slope: ribs and gullies | → 90–150 | 80–140 | 32–45° |
   | upper slope | → crown foot | 25–60 | 45–52° (up to 60 in hold sectors) |
   | **crown, hold sectors** | +20 to +40 | 6–14 | ≥ `hold_deg` on every downhill line |
   | **crown, the three climbable sectors** (north; east beside the falls; south) | +15 to +30 | 10–25 | ≥ 95 % of cells inside `wall_band_deg` ± 0.5, none above 61, and no path of cells ≤ 51.6 across it (the flood decides); each ≥ 150 m wide along the crest |
   | crest | 260–345 abs; ≥ 6 saddles 20–50 m deep; ≥ 5 summits 20–60 m above, set back 50–150 m | | |
   | outer flank | down to 130–200 m | 250–500 | 12–30° |

   The inner width (crest to floor) is 200–330 m. Recipe:
   - **Delete** the "Caldera upland", "Northern crest" and the five ledge plateaus: they make the ring line and the flat tops and suppress everything.
   - The **young volcano** becomes a CONE (h 480 m, reach 550–650 m, at (−1010, 130)). The **foothills** become a MASSIF. Cones add height and suppress nothing.
   - **Crest:** two closed RANGE spline loops as in the crater: a body loop with `hw` 250–400 m and a crown loop with `hw` 40–80 m, 18–24 control points each. Their control points are not on one ellipse: radius residual ± 30–80 m, varied irregularly.
   - **Floor:** 4–6 collapse PLATEAUs of unequal radius (the nested collapse floors 92–120 m of round 1). Each plateau's suppression radius (`w + 2*w2`) stays ≥ 60 m in plan from the crown loop and from every summit massif; the build script checks it. The half-suppressed ring this leaves is what makes the concave apron.
   - **Climbable sectors:** each is a broad rib (a RANGE from crest to floor, 150–250 m wide at the base). Its crest line is ≤ 42° except one crux of 10–20 m rise at `wall_band_deg` that spans the full width of the sector and joins the crown on both sides. They are ramps along a spur, not channels up a face: there is room to zig-zag, and there are no trench walls. Round 1's three CHANNEL lines go.
   - **West:** the rim is buried under the young volcano. Close the loop with 3–5 lava-flow lobes (PLATEAU discs of unequal radius; flat tops are right for lava flows) whose fronts are 12–25 m at ≥ `hold_deg`.
   - **The plug:** a MASSIF (aspect 1.3–1.8, axis rotated), not a 10 m disc. It keeps its position (770, 5), its 235 m summit and the round-1 sight results.
   - **Lake:** 2–3 overlapping hollows of unequal radius, not one disc. Its sill is still the falls slot at 85 m.
   - **Optional, half a day at most: a lake sector.** Let the lake reach the inner foot of the south-east wall for 200–400 m, with ≥ 1.0 m of water at the foot. Two ribs at ≥ `hold_deg` run from the crown down into the water at the ends. Above the lake the wall then needs no crown: it is the one stretch of wall the owner sees without crags. Skip it if it costs more, and say so.
   - **Spillway:** a spline CHANNEL with 6–10 points meandering 15–40 m sideways at a 150–250 m wavelength.
   - **Notches** and the falls slot stay where they are (V windows, spline, irregular).
   - **Window:** the east crest is at the window's sea fade (edge 0.80). If the fade bends the east crest or outer flank, report it. The fix, a 4.0 km window at n 1280 (still 3.125 m cells), is the planner's call.
5. **Calibrate on the one terrain** (`tools/island/caldera_calibrate.mjs`). Run the real pipeline (`terrain_cli` with the `terrain` block, about 5–13 s each) and measure every crown control point's sector as the sim reads it: the steepest cell per downhill line, and the crux share in band. Then adjust that point's `h` and `hw` proportionally. Stop when every sector meets its row above, or after 25 iterations.
   - Keep each change inside the table ranges. If a sector cannot reach `hold_deg` inside them, use a hanging notch, a rib into water, or a lava lobe there, and list the sector.
   - Record the final per-point numbers and the iteration log in the script's output (`docs/evidence/island/isl-c2/calibration.txt`).
6. **Erosion for a closed basin.**
   - Stream power stays off (`stream_iters 0`) unless step 1 shows both basins drain: crater through the gap and spillway to the lake, lake through the falls slot to the sea. Even then, trying it at 8–16 is one hour at most.
   - Thermal talus does the aprons: `thermal_iters` 12–24, `talus_deg` 34–38. Note: the plain thermal pass has no rock-strength noise, so a uniform angle is a look risk; judge it in the stills.
   - Droplets (80 000–200 000) cut gullies and fans; EROSION mask 1.0–1.5 on the apron, mid and outer slopes, 0 on the crown and floor.
   - PROTECT 255 on the crater floor (r < 172) and on a strip over each crown loop: 25 m texels, so it also covers about 20 m of upper slope; the calibration sees that. Nothing else.
   - No change to v5 visual erosion (shared presentation code); judge its flutes in the stills.
7. **Authored-look checks** (the build script prints them; each fails the build):
   - no plateau used as a visible rim landform;
   - no two features of one kind repeated at a constant offset or radius;
   - no straight CHANNEL longer than 60 m on the rim or floor except the gap narrows;
   - features ≤ 96, polyline points ≤ 1024, evaluator entries ≤ 4096 (a spline span costs 16), marks ≤ 32.
8. **`make caldera-gate-test`, extended** (`tests/test_caldera_gate.c`). One terrain, every body of round 1 §4.2.
   - **Crater, gap sealed:** no prologue body reaches a cell outside the rim (flood). No sprint bot (every 5°), no GO bot to a point 40 m past the crest (every 10°) and no **jump bot** (sprint and jump every time the cooldown allows, every 10°) reaches the crest.
   - **Crater, gap open:** the plain starter reaches the caldera floor.
   - **Caldera:** the plain starter, 2-leg, 3-leg and hoof bodies never reach the outer side of the crest: flood, sprint, GO and jump bots, every 5°.
   - **Keys:** the clawed 4-leg body reaches the crest in each climbable sector by GO **and** by a new **zig-zag keyboard bot**: HEADING at ± 40° off the fall line, switching every 6 m, sprint on, 180 s.
   - **Report, not gated:**
     - which other bodies pass, and where. Expected: arm, six legs and low sprawl pass the sectors by click;
     - the straight-up sprint bot per sector;
     - the fragility seeds 7 and 42.

   The derived numbers (`hold_deg`, the `wall_band_deg` bounds) come from C and are printed.
9. **Wall-likeness numbers** (`tools/island/caldera_walls.mjs` extended; greybox, round 1 rebuilt from commit d89b0257 into scratch, and round 2; crater and caldera; outside the gap, falls and lake sectors). Targets are honest starting values, worked out from the profile tables; the owner judges the look.
   | # | Number | Crater target | Caldera target |
   |---|---|---|---|
   | W1 | crest height range / standard deviation; the crest's elevation-angle range from the nest (crater) or the caldera floor centre (caldera) | ≥ 35 m / ≥ 9 m; ≥ 7° | ≥ 70 m / ≥ 18 m; ≥ 6° |
   | W2 | crest plan: radius standard deviation (caldera: residual after the §8.2 ellipse); largest harmonic share at 2–5 cycles per turn (the four-lobed blob); largest share above 8 cycles | ≥ 12 m; ≤ 45 %; ≤ 10 % | ≥ 40 m; ≤ 45 %; ≤ 10 % |
   | W3 | share of the inner rise steeper than 60° (median, p90), and the height of its middle as a fraction of the rim height | ≤ 30 %, ≤ 40 %; ≥ 0.75 at ≥ 80 % of azimuths | ≤ 25 %, ≤ 35 %; ≥ 0.80 |
   | W4 | **what fills the view:** share of rim pixels steeper than 60° in a 360° panorama ray-cast on the sim grid at 2 m eye height (crater: from the nest and the floor edge at r 150 in 8 directions; caldera: from 5 floor points) | ≤ 20 % | ≤ 15 % |
   | W5 | three zones in order from the bottom (apron ≤ 32°, mid 32–50°, crown ≥ 60° on top) | ≥ 80 % of azimuths | ≥ 80 % |

   W3 and W4 measure what the owner complained of. Round 1 will likely score about 45–55 % on W3 with its middle near 0.2 of the rim height; measure it, do not assume it.
10. **Sight** (`caldera_sight.mjs`):
    - the plug summit is visible from the nest and the Pass guard (through the narrows), and hidden from ≥ 70 % of the crater's inner foot;
    - the caldera crest shows from the nest through at least 2 saddles: half-seen, A154, and the owner's 2026-12-19 note "we should be able to see the rest of the landscape";
    - no window edge or void shows from the crater floor or the caldera floor.
11. **Evidence** (see below), then the verdict (Report §1).
12. **Guards.**
    - The greybox hash proof is equal to `baseline-greybox.json`.
    - `make island-pack-check`, `island-test`, `caldera-gate-test`, `make -k test` (known: `tests/test_routes.c:79`), `make proof`.
    - Commit. Do not merge.

## If data is not enough
- If a climbable sector cannot meet its row after calibration because of the channel wobble or the noise terms, stop and report. Give the measured share in band and the best sector. The smallest core addition is a CHANNEL flag `CP_ISL_F_STEADY = 8` (no centre-line wobble: `cx = Xd, cy = Yd` for that entry). It needs:
  - the flag mask in `island_desc.c` parse (line 330), and the flag carried into `CpIslandEval`;
  - one branch in `terrain_layouts.inc`.

  Greybox and Star massif carry no such flag, so their hashes stay identical (prove it). This is shared core code: build it only if the owner answered yes to Q3a.
- If W3 or W4 cannot reach their targets with the gate passing, after 1.5 days of steps 3–6, stop with the best version. Give its numbers and say which of the core options (Q3b, Q3c) would solve it.

## Evidence (`docs/evidence/island/isl-c2/`; look at every image yourself)
- **Triptych stills**, greybox | round 1 | round 2, same cameras (greybox turned −90°). JPG, 1280 × 720 per panel, joined with ffmpeg `hstack`.
  - Nest looking N, E, S and W at 2 m.
  - The round-1 "valley floor" view.
  - Pass guard out, the Coloso's view in, caldera floor looking back at the crater, the plug from the gap.
  - Round 2 only: from the caldera floor toward each climbable sector, and toward a hold sector.
  - Grey look for all; dressed look (`look=dressed`) for nest E, nest S, the valley floor and the caldera floor back. If a dressed frame takes more than 10 minutes, take those four only, and say so.
  - Hide the HUD if `isl_c_stills.gd` can; otherwise say so.
- **Orbit videos** (the owner reviews 3D work as rotating video). Software GL at 3–8 min a frame cannot do 240 frames, so write `tools/island/orbit_render.mjs`.
  - Node, CPU only, no installs: a height-field ray-marcher over the sim dump (`terrain_dump.mjs`). Sun plus sky light, distance haze, slope-and-sediment palette (rock above 45°, scree where thermal or droplets deposited, grass below).
  - 960 × 540, 240 frames, 24 fps, ffmpeg H.264 CRF 28, ≤ 6 MB each.
  - Crater orbit: radius 650 m, eye 330 m, looking at (0, 0, 120). Caldera orbit: radius 2300 m, eye 900 m, looking at (250, 50, 150). Render each for greybox (crater only), round 1 and round 2, plus a side-by-side round 1 | round 2 video of each.
  - One more caldera orbit in the gate-band colours, to show the sectors.
  - If one Godot terrain-only orbit frame (no flora, no creatures, 960 × 540) takes under 60 s, add a 72-frame Godot crater orbit as a check that the ray-marcher does not flatter.
  - If you think MP4s must not be committed, leave them in the scratch and list the paths.
- **`review.html`** in the evidence folder: a static page with relative links to the triptychs, videos, the W1–W5 table (greybox, round 1, round 2), the escape table and the verdict. Claude publishes it for the owner.
- Maps: shaded and gate-band slope maps for the crater and the caldera, before and after; radial profiles at 8 azimuths, round 1 against round 2.

## Report (`docs/briefs/isl-c2-result.md`, in this order)
1. **The verdict, in plain words, written after looking at the triptychs and videos.** For each view: "reads as a mountain", "still reads as a wall" or "unclear", with one line on why. Then one paragraph overall. Say plainly where it still reads as a wall.
2. The owner's decisions waiting, and the escape-table surprises.
3. Step 1's half page: suppression, wobble, the movement limits per body, jumps, the stream-power fill.
4. Tables, with the commands:
   - W1–W5;
   - the escape table;
   - the GO, zig-zag, sprint and jump bot results;
   - calibration;
   - sight;
   - engine limits, generation time and memory;
   - the greybox hash proof.
5. What changed in data, tools and shared code (list every shared file and why greybox is unaffected).

Keep a **Handoff** section current: the machine may be turned off at any time. Commit WIP often.

---
## Planner's notes (for Claude; not for the agent)
- **Assumed:**
  - A242.4 (terrain fixed in every seed) applies to the caldera now; the life seed still varies.
  - My reading of `cp_stage_can_walk` (≈ 54–58° along the direction of travel for every body) is right; step 1 checks it.
  - 70.0 is the highest grip a prologue body reaches (round 1 step 2; the editor's own leg cap was not checked).
  - `scale_pm` 100 stays, so the crater copy stays exact; at that scale the RANGE crest modulation runs at about 38 m and the spur flutes at about 26 m, which is fine for a rim this size.
  - PROTECT's 25 m texels can hold a crown strip.
  - A CPU ray-marched orbit is acceptable review material if a Godot check frame is shown beside it.
  - The 3.2 km window is kept.
- **Deliberate departures:**
  - The crater rim grows from 45–65 m to 55–100 m over its floor (§8.2 said its outer wall is 40–50 m over the caldera floor; here 40–100 m). Without size there is no apron and no mid slope.
  - The caldera's flat floor shrinks: crest-to-floor width 200–330 m and the crater's footprint leave about 0.9–1.2 km² of flat floor plus about 0.5 km² of walkable apron. That is short of §8.2's "about 2.8 km²", which counted inside the crest.
  - Round 1's "hold band ≥ 15 m continuous" and its three-zone detector are replaced by the crown rule and W3–W5.
- **Owner questions (few, concrete):**
  1. **Who climbs out of the caldera.** With today's grip table (A66) no band can let claws through and stop the other adaptations: low sprawl holds 56.6°, an arm or six legs 59.6°, claws 61.6° by click and 57.8° by keyboard. So the three climbable sectors (crux 54–57°) are climbed by claws (keyboard and click) and also by arm, six-leg and low-sprawl bodies (click only). The plain body never gets out. Accept (recommended: one grip threshold is the key, which is "your body, your rules"), or open a core change to the grip table so claws stand clearly apart?
  2. **The crater rim gets bigger and less sheer:** 55–100 m over the floor, an inner slope 85–155 m wide you can walk up to near the top crags, and the caldera wall seen only through saddles. Accept?
  3. **Core changes, each its own go:**
     - (a) in this round, only if the data cannot do it, the small channel flag without wobble (greybox hashes unchanged);
     - (b) after the alpha, a climbing-stamina rule: climbing above about 35° costs stamina, claws halve the cost, an empty bar slides you. Walls then keep you in by their length, not their angle; this is the real cure for "wally";
     - (c) a scree substrate that slides you back on talus.
- **Risks:**
  - The crown may not reach 72° everywhere inside the profile ranges after thermal erosion. Calibration, hanging notches, ribs into water and lava lobes are the fallbacks; the gate test decides.
  - In the caldera's climbable sectors the band is about 6° wide (51.6 to 57.8) against the evaluator's noise. Broad sectors and the flood help, but expect some cells out of band.
  - Thermal talus has no rock-strength noise, so aprons may come out at one uniform angle and look authored.
  - The crown may read as a ring line from the air.
  - New walkable slopes inside the crater will change the prologue (nest searches in the 195 m box reach r 275 at its corners; fights and routes on slopes) when old steps 10–11 run.
  - Warp may shift marks near the gap.
  - The lake sector can leak along the slope above the water.
  - The east crest sits at the window's sea fade.
  - The renders are slow under load.
  - The node orbit may flatter the terrain.
- **Size:** about 25 files, mostly the rewritten `caldera_rim.mjs` and `caldera_params.json`, plus new `caldera_calibrate.mjs` and `orbit_render.mjs`.
  - Terrain recipe and calibration: 2–2.5 agent-days.
  - Gate-test extension (jump and zig-zag bots, one terrain): 0.5–1.
  - Metrics W3–W4, renderer, videos and review page: 1–1.5.
  - **Total 4–5 agent-days**, one Sonnet 5.5 agent.
  - The core flag, if allowed: +0.5.
- **Contradictions and what I followed:**
  1. The round-1 result says the wobble is "55 cm at 1.5 m". The code gives about 5.5 m at about 150 m at this scale. I followed the code and asked the agent to verify.
  2. Round 1 derived `crater_hold_deg` from stall (76.1); the code stops bodies at grip (70). I used grip + 2 and kept 76 as the fallback.
  3. §8.3 "three climbing lines … marked by rib-like buttresses": kept as three broad sectors on ribs, since a 10 m line cannot be zig-zagged.
  4. §8.2's crater "low ring, 40–50 m over the caldera floor" against a mountain rim: I chose the mountain (owner Q2).
