# ISL-C result: the caldera island (Part A, steps 1 to 9)

Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`. Launch gate: owner 2026-12-20, "yes start the island work, 2 km is fine" (A247). Not mine to decide, kept as data: who may climb the wall. The grip band is the one value `wall_band_deg` in `data/islands/caldera.gates.json` (55 to 60 now). Steps 10 to 12 (the shared prologue code on `caldera`, parity) are **not done**; see Handoff.

## 1. What the owner must look at, and the escape-table surprises

@@LOOK@@

## 2. Features and erosion, in half a page

**The crater rim is one eroded ring, not 40 discs.** `tools/island/caldera_rim.mjs` builds it from 14 features (limit: under 15): three lobes, each a *shelf* (the crest, 146 to 158 m, centred 14 to 18 m off the nest so the crest radius wanders 212 to 266 m), a *shoulder* a little lower, and a narrow hollow *band* (top 118 m, 3 m wide, so the face is a near-vertical step of 20 to 30 m: 74 to 85° on the sim grid); two *slump* discs (benches where the face stands back); two *crest saddles* (channels that cut the crest down to 140 m and leave the band intact below); one *apron* ring under the band. The thermal pass (8 iterations, 38° talus) turns the loose cells above and below the band into scree: the shoulder and the apron come from erosion, not from a feature. Seeds 1, 7, 42 give different crest heights and lobe edges because the evaluator wobbles every plateau by about 14% of its radius.

**The caldera around it** is 12 more features: the upland (310 m, flat radius 1250 m so its own flank never meets the wall), five collapse scallops (floors 92 to 120 m, each 150 m of 55 to 60° band), five ledge discs above them (262 m, a 16 m cliff to the upland: 66° or more), the lake (72 m), the plug (235 m, a spire 100 m wide), the volcano and foothills to the west, a spillway from the gap mouth down to the lake, the falls slot (6 m wide, floor 85 m, to the window's east edge), two notches (trenches cut into the upland rim, not connected to the wall), and three climbing lines.

**Erosion.** Island block: `stream_iters 0, droplets 30000`. Stream-power erosion on a closed basin fills the caldera back up to its rim (measured: floor 96 m became about 306 m), so it is off; the game params pass `stream_iters 0` too (`terrain_cache.gd game_params("caldera")`; greybox's branch is untouched). Rivers, caves, sea cliffs and warp are off, as greybox. Masks (128 x 128, 25 m texels): PROTECT 255 on every cell within 22 m of a face steeper than 55° **in any of six seeds** (the faces move tens of metres between seeds and the mask cannot), within 14 m of each climbing route, and on the crater floor (r < 172 m); EROSION 0 there and 1.25 on the crater's shoulder, crest and outer flank (r < 420 m), 0.5 on the caldera floor (< 130 m). Without PROTECT, thermal scree ate the claws-only cliffs in some seeds and gave the clawed body a second way out.

## 3. The grips the prologue player can reach (step 2)

The player can reach more than the table at the top of the brief assumed. This sets `crater_hold_deg`.

| Source | Reachable before the Coloso? | Evidence |
|---|---|---|
| Six or more legs (`pata`) | **yes** | a starter part; `stage_genome.c cp_stage_grip_project` has no leg cap (the editor's own cap was not checked here) |
| `arm_grasper` | **yes** | starter `d_knuckle` carries one; fossil beds drop it (`stage_parts.c fossils[]`); Garfio's body has one |
| low sprawl | yes | a shape, not a part |
| TAIL | not set by `grip_project` | |
| `excavadora` (claws) | **no**: no wild drop, fossil or shop rule found | claws are the key to the three lines |
| `leg_sucker` | no: Brujula's drop, a coastal species; the crater has no coast | |
| `foot_gecko` | no source found | |

The best reachable body is six legs + arm + low sprawl: grip 70.0° (the cap), stall 74.1°. So `crater_hold_deg` = 74.1 + 2 = **76.1°** from C (the gate test prints it). The binding limit is really the grip: `steep_up` refuses uphill ground above 70°, so a band of 74° or more already holds every reachable body; the sealed-gap flood below confirms it. The crater band's steepest cell is 73.7 to 75.6° (min over azimuths, seeds 1/7/42), under the 76.1 rule but over the 70 limit; I report both.

## 4. Tables and the commands that make them

@@TABLES@@

## 5. Calibration

- **Evaluator and grid.** A plateau face is a bell: peak slope = 1.5 x rise / width. The sim grid is 3.125 m, so a face cannot exceed about atan(rise / 3.125) (80 to 84° for 20 to 30 m). A band at 76° or more needs one near-vertical step of 18 m or more; that is why the crater band is a 3 m wide hollow plateau and not a slope.
- **Collapse band.** The 150 m cliff of a collapse floor from 96 to 262 m measures 55 to 60° (peak of the bell): `wall_band_deg` follows from it. Change the band and the scallop floors in `caldera_params.json` together.
- **Faces that must hold (claws cannot climb them).** Ledge cliff 16 m wide for 48 m of rise (66° or more). With 22 m wide, the evaluator gave 62 to 66° in some seeds and the clawed body found a way (flood, seed 7); with 16 m it does not. A wider upland (flat 1250 m, not 1050) keeps its own flank from replacing the cliff in some seeds.
- **Climbing lines.** The route's floor follows the lowest ground over six seeds (1, 7, 42, 2, 3, 5), ramped at a nominal 48° where the ground is steeper and flat on the tiers: a channel only lowers ground, so the route is cut in every seed. The sim sees much more than 48°: the evaluator's centre-line wobble (55 cm of noise at 1.5 m wavelength) and the 3.125 m triangles add 10 to 15°. Measured on the routes: p90 55 to 60°, maximum 62 to 65° (`docs/evidence/island/isl-c/line-grades.txt`). Nominal 40° let the plain starter through; 44° let it through in two seeds; 48° blocks it in all three and passes the clawed 4-leg body on all three lines. So **the lines are 48° nominal, 55 to 65° as the sim reads them**; `line_max_deg` (57.3 from C) is the claws' climb, and the peaks above 57.8 (climb) are where a HEADING order falls; the bots' results show how often. A line is 10 m wide (hw 5 m).
- **Seeds.** Everything is checked at seeds 1, 7, 42; faces move by 14 m or more between seeds, which is why the masks and the routes use several seeds.
- **Window edge.** The window fades to sea in its outer 20% (shore smoothstep 0.80 to 0.97), so the outer east flank is steep (about 40° and more). Known compromise: ISL-B and ISL-E own what is beyond.

## 6. What still reads as a wall, and why

@@WALL@@

## Handoff

@@HANDOFF@@
