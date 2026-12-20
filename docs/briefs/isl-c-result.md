# ISL-C result: the caldera island (Part A, steps 1 to 9)

Branch `island/isl-c-caldera`, worktree `/home/diego/Desarrollo/cpore-wt/isl-c`. Launch gate: owner 2026-12-20, "yes start the island work, 2 km is fine" (A247). Not mine to decide, kept as data: who may climb the wall. The grip band is the one value `wall_band_deg` in `data/islands/caldera.gates.json` (55 to 60 now). Steps 10 to 12 (the shared prologue code on `caldera`, parity) are **not done**; see Handoff.

## 1. What the owner must look at, and the escape-table surprises

**Look at (in this order):**
1. The before/after stills, `docs/evidence/island/isl-c/stills/` (`greybox-*.jpg` before, `caldera-*.jpg` after; grey look, software GL, 2 m or 1.8 m eyes, the game's HUD is in the frame): nest looking N, E, S, W; valley floor; Pass guard looking out; Coloso's view in; the caldera floor looking back; the plug from the gap; the aerial of the crater. Owner's note 153932 viewpoint: **not found** (`notes.py list` says "no notes" in this worktree and `cpore-feedback-backup/` has no such id), so the "owner-note-153932" still is my guess of it (looking across the valley from near the nest toward the north-east rim), not the owner's viewpoint.
2. `caldera-slope-map-seed1.jpg` (green walkable for the plain body, yellow to 55, orange the 55 to 60 band, red above the band, dark red 66 and over; magenta = the three climbing routes, white dots = their crests, green dots = the notches, coloured dots = marks) and `caldera-shaded-map-seed1.jpg`.
3. The question the owner answers: **do the walls still read as walls?** My own answer is in section 6: they read as much less like 40 identical discs, still as a continuous cliff band.

**Decisions waiting on the owner (data in `caldera.gates.json`, nothing blocks):**
- *Who may climb the wall.* With the band at 55 to 60 and the current grip rules, the table in 4.2 says: the plain starter, 2 legs, 3 legs, hoof cannot get out of the crater or the caldera; **six legs, eight legs and four legs with an arm (grip 59.6) can get over all three lines, and all three are reachable in the prologue**; low sprawl (56.6) gets over some; **six legs + arm + low sprawl (grip 70) leaves the caldera almost anywhere in two seeds**. Leaving it open means the wall is "legs and an arm"; closing it means the band above 60 and the claws line below it (a different trade: the starter's 51.6 and the claws' 57.8 are 6 degrees apart, the noise is 15).
- *The falls slot* is reached by every body: it is open as designed (the slot is cut and ISL-E has not built what is beyond it).

**Surprises in the escape table** (details in 4.2): (1) the lines are not claws-only; (2) six legs + arm + low sprawl leaves the caldera nearly everywhere in 2 seeds; (3) `foot_gecko` leaves the crater with the gap sealed in seed 42; (4) **with real moves (GO, sprint) the clawed body does not get over a line in two of three seeds** although the flood says it can: the lines need a C core change (a channel `wobble 0`) or a different design, see 4.3. Nothing else leaks: the crater's door holds for every body in 3 seeds.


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

### 4.1 The bodies (C numbers, `cp_steer_creature`; `make caldera-gate-test` prints them)

Derived by the test, never typed: `line_max_deg` = min(band 60, clawed 4-leg climb 57.8 - 0.5) = **57.3**; `crater_hold_deg` = highest reachable stall 74.1 + 2 = **76.1**. Radius 0.6 m for every row.

### 4.2 The doors, per body type (flood with the FL6a edge rule; seeds 1 / 7 / 42; "P" rows are reachable in the prologue)

The flood admits an edge when the steepest 0.25 m-stencil gradient sampled every 0.5 m is at most min(grip, stall) of the body. Crater: from the nest, gap sealed by a wall (x 190 to 300, |z| < 30). Caldera: from the nest with the gap open and the falls slot closed (a wall across x 1150 to 1370); "upland" is ground of 295 m or more, and the flood does not spread on it, so the count is the cells where the body first stands on it. The falls slot is open in the report and every row reaches its outer end ("falls reached"): it is not an exit while ISL-E has not built what is beyond it.

| body | grip | climb | stall | slide | crater, gap sealed (cells outside, seeds 1/7/42) | caldera: upland cells, flood (seeds 1/7/42) | via lines N/E/S (seed 1) | not via a line |
|---|---|---|---|---|---|---|---|---|
| 4 legs plain (starter) | 51.6 | 45.0 | 54.5 | 51.6 | 0/0/0 | 0/0/0 | 0/0/0 | 0/0/0 |
| 2 legs plain | 51.6 | 28.8 | 37.6 | 40.3 | 0/0/0 | 0/0/0 | 0/0/0 | 0/0/0 |
| 6 legs plain | 59.6 | 59.6 | 68.0 | 59.6 | 0/0/0 | 32/29/28 | 6/13/13 | 0/0/0 |
| 4 legs arm | 59.6 | 55.3 | 61.5 | 59.6 | 0/0/0 | 32/29/28 | 6/13/13 | 0/0/0 |
| 4 legs low sprawl | 56.6 | 51.5 | 58.9 | 56.6 | 0/0/0 | 14/13/0 | 3/0/11 | 0/0/0 |
| 6 legs arm low | 70.0 | 70.0 | 74.1 | 70.0 | 0/0/0 | 3540/48/3555 | 179/172/170 | 3019/0/3020 |
| 4 legs claws (light) | 61.6 | 57.8 | 63.3 | 61.6 | 0/0/0 | 34/34/29 | 8/13/13 | 0/0/0 |
| 2 legs claws | 61.6 | 48.7 | 53.7 | 55.2 | 0/0/0 | 3/0/0 | 3/0/0 | 0/0/0 |
| 6 legs claws | 69.6 | 69.6 | 73.9 | 69.6 | 0/0/0 | 3539/48/46 | 179/171/170 | 3019/0/2 |
| 4 legs tail | 56.6 | 51.5 | 58.9 | 56.6 | 0/0/0 | 14/13/0 | 3/0/11 | 0/0/0 |
| 6 legs arm | 67.6 | 67.6 | 72.6 | 67.6 | 0/0/0 | 42/45/44 | 10/17/15 | 0/0/0 |
| 4 legs arm low | 64.6 | 61.6 | 66.0 | 64.6 | 0/0/0 | 36/40/39 | 9/14/13 | 0/0/0 |
| 4 legs arm low tail | 69.6 | 67.6 | 70.5 | 69.6 | 0/0/0 | 3539/48/46 | 179/171/170 | 3019/0/2 |
| 4 legs claws arm | 69.6 | 67.6 | 70.5 | 69.6 | 0/0/0 | 3539/48/46 | 179/171/170 | 3019/0/2 |
| 8 legs plain | 59.6 | 59.6 | 72.1 | 59.6 | 0/0/0 | 32/29/28 | 6/13/13 | 0/0/0 |
| 3 legs plain | 51.6 | 37.8 | 47.3 | 50.0 | 0/0/0 | 0/0/0 | 0/0/0 | 0/0/0 |
| 4 legs hoof | 51.6 | 45.0 | 54.5 | 51.6 | 0/0/0 | 0/0/0 | 0/0/0 | 0/0/0 |
| foot_gecko (cling) | 75.0 | 75.0 | 75.5 | 75.0 | 0/0/705055 | 3827/418/3856 | 179/224/173 | 3251/319/3261 |


Reading it:
- **Crater door (the gap is the only way out): holds.** With the gap sealed no body of the table reaches a cell outside the rim in any seed, except `foot_gecko` (grip 75, not reachable in the prologue) in seed 42. Gated for the five prologue bodies: 0 cells, 3 seeds. The 72 sprint bots per body from the nest (every 5 degrees outside the pass sector) never leave: highest ground 122 to 125 m, under the 130 m of the bench; no bot is outside.
- **Gap open, the plain starter reaches the caldera floor:** yes, 3 seeds (111 000 to 169 000 cells reached).
- **Caldera door, plain starter and 2-leg plain: never reach the upland.** 0 cells, 3 seeds, and none of the 72 sprint bots reaches 295 m (highest 135 to 157 m).
- **Claws:** the clawed 4-leg light body crosses onto the upland by each of the three lines (8/13/13 cells in seed 1; every line in every seed) and by no other sector.
- **Escape table, not gated: bodies without claws that get out.** These are the surprises:
  1. **Six legs, four legs with an arm, eight legs (grip 59.6): get over all three lines** (28 to 32 cells), and they are reachable in the prologue (a `pata` is a starter part; the arm grasper is on a starter part and a fossil drop). So *the lines are not claws-only*: with the current grip rules any body at 59.6 or more passes a line the sim reads at 55 to 65 degrees. The brief expected 56.6 to 59.6 to pass the 54 to 60 band; it holds.
  2. **Four legs with low sprawl (56.6) passes one or two lines in two seeds** (14 and 13 cells): the noise on the lines puts some tracks under 56.6.
  3. **Six legs + arm + low sprawl (grip 70), reachable in the prologue, leaves the caldera almost anywhere in two of three seeds** (3540 cells in seeds 1 and 42, 48 in seed 7): the wall band is 55 to 60 and the 16 m cliffs are 66 to 77 degrees on the sim grid, both under 70. Raising the cliffs to 70 and over needs rises of 28 m or more per face on the 3.125 m grid; not done.
  4. `foot_gecko` (75) gets out of the crater with the gap sealed in seed 42 and out of the caldera everywhere: expected, not reachable in the prologue.
  5. The falls slot: reached by every body in the table.

### 4.3 Real moves: a GO order along each line (the planner walks at `climb`, refuses ground it cannot hold)

From the wall foot at each line's azimuth to a point 40 m past the crest, 120 s; the highest ground reached in metres (295 or more is the upland). Seeds 1 / 7 / 42; lines north / east / south.

| body | seed 1 | seed 7 | seed 42 |
|---|---|---|---|
| 4 legs plain (starter) | 132/98/124 | 133/98/135 | 132/98/124 |
| 2 legs plain | 132/98/124 | 133/98/135 | 132/98/124 |
| 6 legs plain | 297/263/124 | 133/98/135 | 132/98/124 |
| 4 legs arm | 296/262/124 | 133/98/135 | 132/98/124 |
| 4 legs low sprawl | 132/98/124 | 133/98/135 | 132/98/124 |
| 6 legs arm low | 297/275/292 | 295/307/293 | 141/103/289 |
| 4 legs claws (light) | 296/263/124 | 133/98/135 | 132/98/124 |


**The clawed 4-leg light body does not get over a line with real moves in seeds 7 and 42, and reaches the crest on one line (north) in seed 1.** The flood says it can; the planner (limit: its `climb`, 57.8) and the sprint bot (falls at gradients over `climb`) cannot. Cause, measured (`line-grades.txt`): the sim reads the lines at p90 55 to 61, maximum 62 to 65 degrees, with 7 to 16% of the samples over 57.8 and 1 to 7% over 61.6, because the evaluator's channel centre-line wobble (55 cm at a 1.5 m wavelength) amplifies the slope of the floor profile along the line, and the 3.125 m triangles add the rest. A body whose `climb` is 57.8 needs a route whose every cell is under it, while the plain starter (grip 51.6) must be blocked: a window 6 degrees wide against 15 degrees of noise. The grip-70 body (six legs, arm, low sprawl) does get over (GO reaches 292 to 307 m on most lines).
Not fixed, because the fix is a C core change: a `wobble 0` flag on a channel (core/src/terrain_layouts.inc: `cx`, `cy` take the 55 cm of noise for every channel) would make the lines exact and the window as wide as the brief assumed. Per the rules I stopped there. Data-only options, measured: 20 m wide lines (hw 10) let the planner reach 283 to 307 m on more lines but let the plain starter through in seed 7; 14 m (hw 7) loses the north line in seed 42; 10 m (now) passes every flood gate. Widths and nominal slope (40, 44, 46, 48): 48 and 10 m is the only pair that blocks the starter in all three seeds.

### 4.4 The five wall-likeness numbers, before (greybox) and after (caldera)

Measured on the sim-grid dumps, outside the gap sector, `tools/island/caldera_walls.mjs`. Greybox: `--gap-az 270 --hold 55 --r1 300`; caldera: `--hold 70 --r1 270` (70 is the highest grip a prologue body has; the brief's 76.1 gives the second line of each seed).

| Number (target) | greybox 1 / 7 / 42 | caldera 1 / 7 / 42 | caldera at hold 76.1 |
|---|---|---|---|
| crest height range, m (>= 12) / std, m (>= 4) | 5.6 / 1.3, 3.8 / 0.9, 2.5 / 0.6 | **21.0 / 4.0, 20.3 / 3.9, 19.5 / 3.7** | same |
| crest radius std, m (>= 8) and range | 2.1, 2.4, 4.3 (172 to 191) | **8.8, 8.7, 9.0** (212 to 266) | same |
| largest share of one harmonic above 8 cycles (<= 10%) | 0.3 / 8.2 / 1.1 %, crest height / radius | 4.9 / 2.8, 5.7 / 3.2, 7.5 / 4.1 % | same |
| crest elevation range from the nest (>= 3 degrees) | 2.6, 1.8, 1.6 | **5.3, 4.4, 4.7** | same |
| three zones present (>= 80%) | 0, 0, 0 % | **41, 32, 29 %** (short) | 33, 27, 23 % |
| hold band present / rise min, mean (>= 15 m continuous) | 100, 100, 88 % / 24, 25, 5 m / 35, 35, 30 m | 83, 82, 78 % / 2.8, 5.6, 5.6 m / 21, 21, 20 m (short) | 68, 64, 57 % |
| steepest band cell, min over azimuths | 78.5, 75.1, 76.5 | 74.4, 75.6, 73.7 | same |

Met: crest height range, crest radius std, harmonics, elevation range. Marginal: crest height std (4.0, 3.9, 3.7 against 4). **Short: the three-zone share (29 to 41% against 80), the continuous band (the saddles and slumps break it: rise minimum 3 to 6 m at those azimuths) and the band's steepness against 76.1.** The three-zone detector asks for apron 25 to 42 degrees (6 m of rise), band, and a 30 to 55 degree shoulder of 3 m directly above; my shoulder is a ledge behind a short bench, so it often fails the detector although the profile has one (see the profiles). Slumps: two (the brief asks 3 to 5).

### 4.5 What the player sees (step 8; `tools/island/caldera_sight.mjs`, eye 1.7 m)

| seed | plug summit from the nest | from the Pass guard | hidden from the crater's inner foot (r 172, 360 azimuths; target >= 70%) |
|---|---|---|---|
| 1 | yes | yes | 85.0% |
| 7 | yes | yes | 78.9% |
| 42 | yes | yes | 75.3% |

The plug is 235 m (it was 186 and hidden by the spillway's outer flank; the sill 300 to 320 m east of the nest, 103 to 118 m, hides it from the gap mouth). "No window edge or void visible from the crater floor and caldera floor" and "haze at the notches" are **not verified** and not built (no haze).

### 4.6 Engine limits, time, memory

Features 48 of 96; polyline points 182 of 1024; marks 11 of 32; blob 72 832 bytes. Rim: 14 features (under 15). Native generation, game pipeline, n 1024 (`terrain_cli`): 3.8 to 6 s on a quiet machine, 8 to 13 s with the machine at load 30 (the gate test's own measure per seed); maximum resident 32 MB. Godot, software GL, machine under load 30: the island scene enters in about 19 to 21 s (terrain, meshes, water, flora, nav warm-up included). Greybox is 512 cells; the caldera needs 1024 (3.125 m cells over 3200 m). Cold versus warm cache and the 256 chunks were not measured separately.

### 4.7 The greybox hash proof

Shared code touched: `apps/terrain_cli.c` (the `--warp` option; default unchanged), `godot/game/island/terrain_cache.gd` (a `caldera` branch in `game_params`; the greybox branch untouched), `godot/game/game.gd` (`island_choice` accepts "caldera"), `godot/game/main.gd` (`--island=caldera` sets two settings only when given), `Makefile` (new targets). No C core file, no event, snapshot or stage version, no change to `greybox.island.json`, `greybox.isl` or `greybox.look.json` (`git diff 99040d01 HEAD -- ` those three and `core/` is empty).

| greybox seed | terrain hash before = after | vhash before = after | ground sha before = after |
|---|---|---|---|
| 1 | a3cf584f632226f0 | c1dda4bbb74df8ac | fadf83fbcb25e475 |
| 7 | cb2e7fd26e1b8404 | c4947766f9cf871b | 588b370b449982b3 |
| 42 | 0dbccb25ef7809cc | f4085a082eab5f10 | d1455d2fbbe44359 |

Before: a clean copy of the branch point (`docs/evidence/island/isl-c/baseline-greybox.json`); after: this tree (`facts-greybox-after.txt`, `godot/devtools/tools/look_facts.gd islands=greybox`, and `terrain_cli hash` gives the same three terrain hashes). Equal.

### 4.8 Commands

```
make caldera-build            # derive the crater from greybox, build rim, lines, masks, pack; writes data/islands/caldera.*.json, godot/game/data/islands/caldera.isl and the look file
make island-pack-check        # greybox, caldera (derived part fresh against greybox, blob byte-equal to its json), look file fresh
make caldera-gate-test        # tests/test_caldera_gate.c: floods, sprint bots, GO orders; about 12 min on a loaded machine. CALDERA_NO_BOTS=1 floods only (1 min); CALDERA_BODY="claws (light)" one body
make caldera-metrics          # the wall numbers and the sight check, greybox against caldera, seeds 1 7 42
node tools/island/caldera_map.mjs dump out.ppm bands|shade [--marks m.json --crop cx,cz,size]   # slope and shaded maps
godot ... --script res://devtools/tools/isl_c_stills.gd -- island=greybox|caldera look=grey|dressed out=DIR   # software GL: LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a, --audio-driver Dummy
```
Evidence: `docs/evidence/island/isl-c/` (`gate-test.txt` is the whole table, 3 seeds; `wallness*.txt|json`; `sight.txt`; `line-grades.txt`; `baseline-greybox.json`; the maps and stills as JPG).


## 5. Calibration

- **Evaluator and grid.** A plateau face is a bell: peak slope = 1.5 x rise / width. The sim grid is 3.125 m, so a face cannot exceed about atan(rise / 3.125) (80 to 84° for 20 to 30 m). A band at 76° or more needs one near-vertical step of 18 m or more; that is why the crater band is a 3 m wide hollow plateau and not a slope.
- **Collapse band.** The 150 m cliff of a collapse floor from 96 to 262 m measures 55 to 60° (peak of the bell): `wall_band_deg` follows from it. Change the band and the scallop floors in `caldera_params.json` together.
- **Faces that must hold (claws cannot climb them).** Ledge cliff 16 m wide for 48 m of rise (66° or more). With 22 m wide, the evaluator gave 62 to 66° in some seeds and the clawed body found a way (flood, seed 7); with 16 m it does not. A wider upland (flat 1250 m, not 1050) keeps its own flank from replacing the cliff in some seeds.
- **Climbing lines.** The route's floor follows the lowest ground over six seeds (1, 7, 42, 2, 3, 5), ramped at a nominal 48° where the ground is steeper and flat on the tiers: a channel only lowers ground, so the route is cut in every seed. The sim sees much more than 48°: the evaluator's centre-line wobble (55 cm of noise at 1.5 m wavelength) and the 3.125 m triangles add 10 to 15°. Measured on the routes: p90 55 to 60°, maximum 62 to 65° (`docs/evidence/island/isl-c/line-grades.txt`). Nominal 40° let the plain starter through; 44° let it through in two seeds; 48° blocks it in all three and passes the clawed 4-leg body on all three lines. So **the lines are 48° nominal, 55 to 65° as the sim reads them**; `line_max_deg` (57.3 from C) is the claws' climb, and the peaks above 57.8 (climb) are where a HEADING order falls; the bots' results show how often. A line is 10 m wide (hw 5 m).
- **Seeds.** Everything is checked at seeds 1, 7, 42; faces move by 14 m or more between seeds, which is why the masks and the routes use several seeds.
- **Window edge.** The window fades to sea in its outer 20% (shore smoothstep 0.80 to 0.97), so the outer east flank is steep (about 40° and more). Known compromise: ISL-B and ISL-E own what is beyond.

## 6. What still reads as a wall, and why

I looked at the stills (`docs/evidence/island/isl-c/stills/before-after-*.jpg`, greybox left, caldera right; the greybox renders in the dark grey look and its own light, the caldera in rock, so the material is not comparable, the shapes are). **Plainly: the rim still reads as a wall.** It reads as a much less regular one, not as a different thing.

What changed for the better, and shows in the stills:
- The skyline is no longer one circle at one height: the crest wanders 20 m in height and 54 m in radius (212 to 266), there are two saddles and two slump benches, and from the nest at 2 m (`caldera-nest-S`) the face steps back in layers with fluted chutes and a notch at the right. The 40 identical discs, the 3.5 m scallops and the perfect circle are gone.
- The gap is a canyon with a rock spire at its end (`caldera-pass-guard-out`, `caldera-coloso-in`): that view works, and the plug is visible from the nest and the Pass guard and hidden from 75 to 85% of the inner foot.
- Strata and fluting from the v5 rock look carry the faces.

What still reads as a wall, and why:
1. **The hold band is a wall by definition.** The gate asks for a continuous step of 15 m or more at 74 degrees or more all round, so that no prologue body can climb it. A 20 to 30 m near-vertical face on every side is what a wall is; at 2 m eye height (`caldera-nest-E`, `-W`, `caldera-valley-floor`) the face fills the sky-line as a tall flat slab. The numbers say 78 to 83% of the ring has it. Breaking it (more slumps, talus fans running up to the crest) means somewhere a body can climb: that is the owner's decision, not a tuning detail.
2. **The crest tops are flat.** Each lobe's crest is a plateau shelf (+6 m of noise on 150 m), so the skyline is a horizontal line that ends in a vertical cut (`caldera-caldera-floor-back`: a mesa with a square end). A rounded, ridged crest needs a cone or range feature, and those are suppressed inside plateaus; I did not find a data-only way.
3. **The crest teeth are regular.** The fluting shows as evenly spaced teeth along the crest in `caldera-nest-W`, which reads as battlements. It comes from the v5 visual erosion, not from this island's data.
4. **Long straight stretches.** Between the lobes, the face runs 100 m or more without a re-entrant; slump discs are two (the brief asks 3 to 5) and each is a bench, not a bite.
5. **Close up it is no smaller.** The crater walls stand 50 to 65 m over the floor (crest 146 to 162 m, floor 92 to 105 m) and fill the frame at 2 m; the greybox's equivalent (`greybox-valley-floor`) is the same kind of straight cliff with a gap in it, and the rock texture now makes the caldera's heavier. In the first minutes the walls are the first thing in the frame; the change is in the layers and the skyline, not in how much wall there is.

Not done: dressed-look stills (grass, forest, props); the stills are the grey look with software GL and the game's HUD in frame. The aerial and `owner-note-153932` stills are only as listed in the stills folder (the run was still going when I stopped; whatever is missing is missing).


## Handoff

**State (2026-12-20).** Steps 1 to 9 done as far as the numbers say (section 4); step 4's three-zone and band-continuity targets, step 6's real-move line check and step 8's haze and void checks are short or not verified (sections 4.4, 4.3, 4.5). Everything is committed on `island/isl-c-caldera` (WIP commits). **Steps 10 to 12 are not started**: they wait for `integrate/alpha-rest` (the red-test fixes) to merge into main; then merge main into this branch first. Nothing is merged to main. No event id, snapshot number or stage version was taken; no C core change; `greybox.island.json`, `greybox.isl`, `greybox.look.json` untouched; greybox hashes identical (4.7).

**What exists** (all under the worktree): `data/islands/caldera.gates.json` (the one home of the numbers), `caldera.prologue.json` (derived from greybox by `tools/island/caldera_from_greybox.mjs`; `--check` runs in `island-pack-check`), `caldera.island.json`, `caldera.lines.json`, `godot/game/data/islands/caldera.isl`, `godot/game/data/looks/caldera.look.json`; tools `tools/island/caldera_{from_greybox,rim,masks,look,walls,profile,map,sight,build,try,metrics}`, `check-caldera.mjs`, `terrain_dump.mjs`; `tests/test_caldera_gate.c`; `godot/devtools/tools/isl_c_stills.gd`; `terrain_cache.gd game_params("caldera")`; `Game.island_choice()` accepts "caldera"; `main.gd` reads `--island=caldera` (sets `first_loop` and `island`; `persist_settings` untouched). `caldera.island.json` is generated: edit `tools/island/caldera_params.json` or `caldera.gates.json`, run `make caldera-build`.

**What step 10 needs** (brief step 10, with what I found):
1. `Game.is_prologue_island(id)`, true for `greybox` and `caldera`, replacing the `== "greybox"` tests in `godot/game/stage_setup.gd`, `island/island.gd` (lines 399 and 532), `island/terrain_chunks.gd` (184, 246, 326; the shader "greybox" flag and `use_veg`), `island/look_map.gd` (66; it loads `GREY_PATH` only: add the caldera path and its id), `game.gd`, `main.gd` (three places that set `island = "greybox"`), `valley_props.gd`, `greybox_landmarks.gd` (read the island's own marks). The caldera is **turned**: the pass faces east (+x); Pass guard (174, 5), Pass out (250, 0), Ledge lip (174, 11), Sinkhole (149, 13), Grazer hollow (37.5, -65), Raider hollow (37.5, 65), nest (0, 0). Nothing may say "north", `p.y < -200` or `z < -210`.
2. `ISLAND=greybox|caldera` (default greybox) for `godot/game/tests/test_first_loop_valley.gd` (FL6a: its constants are the greybox's: crest radius 210 to 245, the corridor at z -210 with |x| < 20, needle at (0, -500); on the caldera the crest is 207 to 266 m, seal the corridor x 190 to 300 and |z| < 30 as the gate test does, read the needle from the mark of kind `spire` "Plug" (770, 5)), `first_loop_e2e.gd`, `prologue_lab.gd`/`prologue_eval.gd`, `fast_playtest.gd`, `alpha_bench.gd`; the Make targets `godot-first-loop-e2e`, `godot-first-loop-valley-check`, `eval-clumsy`, `eval-dna`, `alpha-tools-test` take `ISLAND=`.
3. `caldera.look.json` has a `rules` block the zones cannot express (forest only under 40 degrees, bare rock over 45, sparse scrub on aprons, scrub and grass on crest and outer flank): `look_map.gd` must read it, or the forest will cover the faces. This is look only: the sim never reads it.
4. Parity (step 11): the six routes, FL6a, `eval-clumsy` (20 seeds), `eval-dna`, `alpha-tools-test` with `ISLAND=caldera`, case by case against `docs/evidence/island/isl-c/baseline-greybox.json`. Greybox's own baseline already fails the six-route pacing checks (`FL5 first friend / recruit / evolution pacing`, the raider mound, nest broken by 6600) and eval-clumsy (never-dash and wrong-targets lose the lineage); one `e2e` failure was the 1400 s wall-clock guard under load 30 (rerun alone before calling it real). Nest sites and Garfio's home (>= 160 m, `add_first_loop`) on the caldera were **not run**: print the `first_loop sites` lines for both.
5. The game's own start on the caldera (`-- --island=caldera`) loads and renders (the stills): the prologue code that still names greybox falls back to the Star-massif paths (radial fauna, climate veg), so the HUD, the first task and the nest work but nothing about the prologue's pacing was checked.

**Open, in priority order.** (a) The lines fail real moves for the clawed body in 2 of 3 seeds (4.3): a C core `wobble` flag on channels, or a different primitive, then re-tune; ask the owner whether to open a core change. (b) Three-zone share 29 to 41% and the continuous band 78 to 83% (4.4): the detector and the shoulder; two more slump discs. (c) The dressed look and the slope rules of the look file; stills in the dressed look were not taken (software GL: 2 to 8 minutes a frame under load). (d) Haze at the notches, window edge visibility from the floors (step 8): not built, not verified. (e) The notches are visual only now (two trenches in the upland rim, not connected to the wall, so no body reaches them).

**Machine notes.** Gate test about 12 minutes with the machine at load 30; stills one per 3 to 8 minutes. Scratch is in `/tmp/claude-1000/s/510672587245/scratchpad`. I started processes only through recorded pid files (`gate.pid`, `stills/run.pid`, `stills/grey.pid`) and killed them by pid (once through `ps | grep "timeout 3000 xvfb-run"`, a pattern only my own script uses).

