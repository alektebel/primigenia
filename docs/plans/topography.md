# Topography: the shape of Primigenia's island, built from the generator we have (Opus, 2026-11-28, revision 2)

Status: **plan, revision 2 (2026-11-28). Nothing here is approved to build.** Opus planner, no code. Pillar **4** (exploration pulls you), with **5** (a world that looks real).
Owner, 2026-11-28: "I need opus to design as well the world topography to later design it with the current terrain generation and stuff. just modifying what we got already."
Owner on revision 1 (A197 took its defaults): "where is the forest? I think the map is too small. Im not asking for something as big as the botw map, but almost?"
**What revision 2 changes:**
- **Size:** the island doubles across, from 5 km to about 9.6 km; land goes from 17 to **60 km²** (BotW's playable land is roughly 60-80 km²).
- **The forest becomes the largest region:** 19 km², a third of the land.
- **Travel and content density** get their own section (§3).
- **Generator limits** at the new size are measured, and the changes needed are listed.

The valley, the crater, the wind and the 3.9 m cells of A197 stay.
Reads with: `docs/plans/world-atlas.md` (A195), `docs/plans/island-realism.md`, `core/include/cpore/island.h`.
**Alpha first:** nothing here touches the grey box, Star massif or the alpha (A177, A182).

Draft data: `data/islands/primigenia.island.draft.json` (revision 2; it packs today with `tools/island/pack.mjs`, not wired in; revision 1 is in git).
Evidence: `docs/evidence/topography/2026-11-28-draft2-10km.jpg` (relief and biomes, the real C generator at n 2048, seed 1). Revision 1's images stay beside it for comparison.
Measured numbers are **[M]**; starting values are **[S]**, checked by the step named.
Coordinates: world metres, the nest at (0, 0), x east, y **south** (north is −y).

## 1. What the generator can do today

| Feature | How it is set | Limits that matter here |
|---|---|---|
| Size and grid | `size_dm`, `island_radius_dm`, `n` (8-2048), `scale_pm` (design units × scale = metres) | n 2048 on the 16 km square = **7.8 m cells**; 3.9 m needs n 4096, which is over today's maximum (§1.1) |
| Coast outline | island radius plus seeded noise (±16 % + ±8 %), centred on the nest | no headland, spit or causeway: nothing can stand beyond the coast line except an islet. Noise size is fixed in C |
| Sea floor | `coast.reef_pm` and `coast.cliff_pm` directions | fixed recipe: reef shelf −4 to −10 m out to 520 m, drop-off to −80 m at 760 m, trench 95 m deeper at 1,150 m, only in the reef sector. Good as it is |
| Nest | `nest` (radius, floor, pond) | always at the origin. The grey box sets radius 1 m to switch the bowl off and builds its own valley from plateaus |
| `massif` | ellipse, axis, height | peaks come out at about 1.3 × h, ±45 % from ridged detail; bent by the domain warp |
| `range` | polyline [x, y, half width, height], `rugged_pm`, `spline` | as massif; **switched off inside any plateau's zone** (radius + 2 × cliff) |
| `ring` | radius, half width, height | centred on the origin only; lobe noise drops it to 22 % in places |
| `plateau` | centre, flat radius, cliff width, top altitude | flat top at an absolute height; radius ±14 % noise; **one cliff width all round** (a gentle side needs stacked plateaus); not warped |
| `terrace` | centre, radius, feather, step, strength | strata steps; risers are about 5 × steeper than the slope, so terraces on a path make it unwalkable |
| `badlands` | centre, radius, amplitude, frequency | buttes and gullies (Star massif's canyon country) |
| `channel` | polyline floor, wall width, `sea` | **only cuts, never fills**; its centre line wobbles ±55 design units (±86 m at scale 1.56) plus the warp, so a 12 m slot does not stay where it was drawn |
| `islet` | centre, radius, peak, bay | always ringed by a 130-230 m moat of −32 m water: cannot join land |
| `cone` | centre, reach, height | a clean surface added under everything (not roughened): the right base for a stratovolcano or a tilted upland |
| Domain warp | `warp_m`, a game parameter (240 m), not in the island file | moves warped features up to ±480 m away from the nest; the grey box runs with 0 |
| Erosion | stream power, droplets, thermal, cliff bands; masks `erosion` (0-1.5 ×) and `protect` | deposition is not masked; steep land was 34 % on the 5 km draft, 15 % on the 10 km one [M] |
| Rivers | from drainage area | **rainfall is ignored**, so the desert gets as many streams as the forest; **every closed hollow fills to its spill level** and becomes a pond or lake |
| Trails | `trails` of kind `game_trail` or `path` are carved and graded to 0.30 within ±40 m | 32 trails, 256 points, n ≥ 512; other kinds are labels only |
| Caves | seeded; cave 0 gets a graded access trail **from the map centre** | on a closed valley that trail builds a 67 m causeway over the valley wall [M]; protect is not applied after it |
| Climate | `wind`, `climate` block, 16 `calib` slots, masks `climate_bias` (±50 % rain) and `canopy` | Whittaker biome on temperature and rain; cliff above 46°; badlands = desert steeper than 24°; snow needs > 400 mm |
| Materials | hard-coded: rock above 275 m, snow above 365 m; volcanic rock only on the old ring island | wrong for an 800 m island (the planned G1 switch moves snow to the climate) |
| Meta | `regions` (24, gate 0-2), `marks` (32), `trails` | labels; the sim does not read regions yet |
| Limits | 96 features, 1,024 points, 4,096 evaluator entries, 4 masks of 128² (125 m texels on 16 km) | revision 2's draft uses 85 features, 77 points, 29 marks (of 32), 23 regions (of 24), 14 trails |
| Hand authoring | `web/gaitlab/island_editor.html`: drag points, paint masks, the same C in WASM, phone layout | needs the WASM build (emsdk) |

### 1.1 Limits at about 10 km (measured on the revision-2 draft; 4096 extrapolated)
| Item | n 2048 (7.8 m) [M] | n 4096 (3.9 m) | Verdict |
|---|---|---|---|
| Cells | 4.2 M | 16.8 M | 4096 keeps A197's 3.9 m cells and the valley's detail; 2048 is too coarse (the pass slot is 2 cells) |
| Generation (native, with climate) | 37-69 s; 12 s at n 1024 | about 2.5-4.5 min | fine for a tool; the game ships the result baked (G3) |
| Peak memory (`terrain_cli`) | 196 MB | about 0.8 GB | fine native; **too large for the browser editor** (its WASM arena is sized for 1536), so the editor previews at ≤ 2048 and bakes run native |
| Height precision | floats in metres; the visual grid is u16 over about 900 m = 1.4 cm | same | fine; 8 km from the origin, a float still resolves about 1 mm |
| Island integers | coordinates up to 80,000 dm, under the 2²⁴ exact-float limit | same | fine |
| Climate grid | 256² = 62.5 m cells | same | fine (it was 31 m); 512² later costs about 4 × 15 ms |
| Godot sim field | height + water: 34 MB | 134 MB | fine |
| Godot render data | `visual_factor(2048)` = 2: a 4096² u16 visual grid (32 MB) + textures | at the current rule `visual_factor(4096)` clamps to 2: an 8192² visual grid (134 MB) + 4096² textures (about 0.4 GB in all) | high tier OK on the RTX; the light tier needs factor 1 (G4) |
| Godot chunks | 32² = 1,024 chunks of 64 cells | 64² = 4,096 chunks | too many nodes and draw calls: chunks of 128 cells (1,024), two more far LOD steps or one far mesh (G4) |
| 60 fps (A172) | not measured | not measured | the near view costs the same; the cost grows in the far field (chunks, impostor forest), so the bench gets far-view spots (TOPO-6) |

## 2. The island's topography

### 2.1 Shape and size
- **Footprint:** a round volcanic island **9.6 km west to east and 8.9 km north to south**, with **59.7 km² of land** [M]. It sits on a 16 km square, so the reef, the drop-off, the trench and the islet fit inside.
- **Centre:** the closed valley is at the centre and **unchanged in size**: floor radius 175 m, walls 125 m, the pass east, and the crater rim as its SE wall.
- **Highlands:** three frame the island, and each is about twice as far from the valley as in revision 1:
  - the **volcano** (Tizón), 2.3 km WSW, summit about 800 m;
  - the **spine**, running north from it to the **storm peak** (3 km NW);
  - the **north uplands**: tundra NW, frost mesa NNE.
- **West: the forest.** The westerlies put a **forest country** there:
  - the **Ojal basin**, a 3 × 3 km lowland between the spine, the volcano and the sea, drained by the **forest river** that starts at the notch pass;
  - the volcano's whole windward skirt;
  - the **SW woodland** along the south river.
- **East: the rain shadow.** It is dry, holding a central plain of meadow and dry woodland, then desert, badlands and the canyon, then the dune sea on the east coast.
- **South:** the shore, reef, causeway and islet.
- **Heights stay on the A99 scale** (canon divided by 2.5: volcano 790-860 m). On a wider island the slopes are gentler: steep ground falls from 34 % to **15 %** of land [M].

### 2.2 Map of the draft (preview n 2048, seed 1)
Left: height in hundreds of metres. Right: biome. One character ≈ 150 m across × 295 m down; `|` marks every km of x.
```
     |      |     |      |      |     |      |      |     |      |      |
-4850 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-4560 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~::00000:~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~:.sssd:~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-4260 ~~~~~~~~~~~~~~~~~~~:::0~~~00:00000000000:~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~#~~~..:mmmm..mmfff:~~~~~~~~~~~~~~~~~~~~~~~~~~~
-3970 ~~~~~~~~~~~~~~~~~45521000000000000010000000~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~#*t###m.mm.mfffff####FFFfm~~~~~~~~~~~~~~~~~~~~~~~~~
-3680 ~~~~~~~~~~~~~~~U555551000000000000234535663100000~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~tttttt#fbsmmffffff##a#t##**##s#bbd~~~~~~~~~~~~~~~~~~~
-3380 ~~~~~~~~~~~~:555555541100000000000245666666640000000~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~##ttttt###bbsmffffFF##at#*****t#ms#bdd.~~~~~~~~~~~~~~~~
-3090 ~~~~~~k~~~1255555433242100000000000116666M6661100000::~~~~~~~~~~~~~~   ~~~~~~~~~~##ttttt#FFF##b#smmffffFFF##*******tfmssbdd~:~~~~~~~~~~~~~~
-2790 ~~~~~~~~0H122232212124S2100000000011116664341111010000~~~~~~~~~~~~~~   ~~~~~~~~#FFFF######F#####smmffffffFFF#***#F#F#####b#bd~~~~~~~~~~~~~~
-2500 ~~~~~~~001100111111114100000000000001111111121122122100~~~~~~~~~~~~~   ~~~~~~~FFFFF##FF#F##Fa#fsssmmffffff#FF#F###F###mmss###b~~~~~~~~~~~~~
-2200 ~~~~~~:0000000000000120000000000000000010112221000000000~~~~~~~~~~~~   ~~~~~~~FFFFFFFF#F#FF##FFfmmmffffffffffFF#F#FF#####s####d~~~~~~~~~~~~
-1910 ~~~~~:0000000000000011000000000000000000012222O2201110000:~~~~~~~~~~   ~~~~~~fF.FFFFFFFFFFF##FFFfmmfffffffffffff#f####F#m####b#b:~~~~~~~~~~
-1610 ~~~~~:00000000000000K10000000000000000000112222222222211000~~~~~~~~~   ~~~~~~fFFFFFFFFFFFFFF#FFFFfsmmmmffffffffff##F#F##fss#b###dd:~~~~~~~~
-1320 ~~~~~0000000000000001100000000000000000000111322222222000000~~~~~~~~   ~~~~~f..FFFFFFFFFFFF#FFFFFfmmmffffffffffff##fFFFF######bbdd.~~~~~~~~
-1020 ~~~~:00000000000000011000000000000000000000112121211100000000~~~~~~~   ~~~~~fFFFFFFFFFFFFFFFFFFFFmffffffffffffffffffff######bddddddd~~~~~~~
 -730 ~~~~~000000G0001111121110000000000000000000000010100000000000:~~~~~~   ~~~~~.FFFFFFFFFFF#FF##FFFffffffffffffffffffmmmm###bbbdddddd.d:~~~~~~
 -440 ~~~~~000000001112234432111100000000000000000000000L00000000:000:~~~~   ~~~~~FFFFFFFF####F#aa####fffffffmmmmmmmmmmmmmmmssddddddbddd:d.d~~~~~
 -140 ~~~~~:000000022234445433221100001V1000N0000000000000000000000000~~~~   ~~~~~~FFFFF##FFFaatttaF#f##fffffmmmmmmmmmmmmmssssbdddddddbd.d.dd:~~~
  150 ~~~~:000001122344566554433211000101000000000A00000000000000000:0:~~~   ~~~~~FFFFFFF#Fat##**tta###fffffmmmmmmmmmmmmmsssssddbddddddd.dd~.:~~~
  450 ~~~~:00000113345667776654332100000C0000000000000000000000000000:~~~~   ~~~~~F.FFFF###ttt****##ta###ffmmmmmmmmmmmmmssssssbbdbdddddddddd:~~~~
  740 ~~~~~:0000124456778T876554321110000000000000000000000000000000:~~~~~   ~~~~~~FFFFFFatt***#***#tta####mmmmmmmmmmmsssssssddddbddddddddd:~~~~~
 1040 ~~~~~~:000023456677777665442211000000000000000000000000000W000:~~~~~   ~~~~~~~FF#F###t#******tttaaf##mmmmmmmmsssssssssdddddddddbddddd~~~~~~
 1330 ~~~~~~~:00121244556666554332110000000000000000000000000000000:~~~~~~   ~~~~~~~~.F#FFF#t#tt#tt#aa####mmmmmmmmmssssssssbddddddddddddd.:~~~~~~
 1620 ~~~~~~~~00011223344444432211000000000000000000000000000000:::::~~~~~   ~~~~~~~~.FFFF#F###aaa#aF#f##mmmmmmmmssssssssdddddbdddddddd:::::~~~~~
 1920 ~~~~~~~~~:0001021222222210000000000000000000000000000000000:::::~~~~   ~~~~~~~~~~FFF##F#F#F####Ffffffmmmmssssssssddddbdbddddddd.dd:::::~~~~
 2210 ~~~~~~~~~~~~000001010010000000000000000000000000000000000::::::~~~~~   ~~~~~~~~~~~~.FFFFFFF##FFFFffffmmmmssssssdbbdddddddddddddd::::::~~~~~
 2510 ~~~~~~~~~~~~~0000000000000000000000000000000000000000000::::::~~~~~~   ~~~~~~~~~~~~~FFFFFFFFFFFFFfmmmmmmsssdddbddddddbdbddddddd::::::~~~~~~
 2800 ~~~~~~~~~~~~~:00000000000000000000000000000000000000000::::::~~~~~~~   ~~~~~~~~~~~~~~.FFFFFFFFFFFFfmmmmssdddddddddddddddddddd.::::::~~~~~~~
 3100 ~~~~~~~~~~~~~~:000000000000000000000000000000000000000:::::::~~~~~~~   ~~~~~~~~~~~~~~~FFFFFFFFFFFffmssssbdddddbdddddddddddddd::::::~~~~~~~~
 3390 ~~~~~~~~~~~~~~~~0000000000000000000000000000000000000::::::~~~~~~~~~   ~~~~~~~~~~~~~~~~f.FFFFFFffffmsssddddddddddddddddddddd::::::~~~~~~~~~
 3690 ~~~~~~~~~~~~~~~~~00000000000000000000000000000000::0::::::~~~~~~~~~~   ~~~~~~~~~~~~~~~~~..ffff.fffffmddddddddddddddddddd~:.::::::~~~~~~~~~~
 3980 ~~~~~~~~~~~~~~~~~~~~~::::00000000000000:00000::000:::::::~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~fffmmsddd.dddd~ddddd::dd.:::::::~~~~~~~~~~~
 4280 ~~~~~~~~~~~~~~~~~~~~~~~~:::::00000:000000:000000::::::~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~..dd.:dddd..:dddd.d::::::~~~~~~~~~~~~~~
 4570 ~~~~~~~~~~~~~~~~~~~~~~~~:::::::::::c~::::::::::::::~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 4860 ~~~~~~~~~~~~~~~~~~~~~~~~~~~:::::~~~~~~~~:::::::::~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 5160 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~0I00~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#mfm~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 5450 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```
**Height:** `~` deep sea, `:` shallows and reef, digits = hundreds of metres. **Letters:**
- **Valley and east:** V valley, C meteor crater, N grey needle, A rock arch, L desert lookout, W worm dune (dune sea), O Oklo site.
- **Mountains and north:** T volcano, K notch pass, S storm peak, U tundra (erratic ring), M frost mesa.
- **West and NW coast:** G giant tree (Ojal basin), H headland, k sea stack.
- **South:** c causeway, I islet.

**Biome:** `:` reef, `.` beach, `m` meadow, `F` cloud forest (tall trees), `f` dry forest and woodland, `s` scrub, `d` desert, `b` badlands, `a` alpine, `t` tundra, `*` snow, `#` cliff (steeper than 46°).

### 2.3 Biome balance
| Biome | km² [M] | Share | Target [S] | Where |
|---|---|---|---|---|
| **Cloud forest (tall trees)** | **10.9** | 18 % | 10-12 | Ojal basin, volcano's west skirt, notch valley; the giant tree at the spring (F21) |
| **Dry forest and woodland** | **8.1** | 14 % | 7-9 | the belt between the wet west and the plain; the SW woodland; the south river and the canyon floor (riparian, by the `climate_bias` mask) |
| *Forest, total* | *19.0* | *32 %* | *≥ 18* | **the largest biome group** |
| Meadow | 6.9 | 12 % | 6-8 | the valley, the central plain, south shore |
| Scrub | 4.3 | 7 % | 3-5 | the dry edge of the plain |
| Desert (with the dune sea) | 11.7 | 20 % | 8-10 | east; the dune sea is about 3 km² of it once `dunes` exists |
| Badlands | 2.4 | 4 % | 3-4 | NE tableland around the canyon |
| Alpine and tundra | 2.8 | 5 % | 3-4 | volcano shoulders, NW tundra |
| Snow | 1.6 | 3 % | 1-2 | volcano cone, storm peak, frost mesa cap |
| Cliff (> 46°) | 9.1 | 15 % | ≤ 12 | ridges, canyon walls, mesa faces, coastal cliffs |
| Beach | 2.0 | 3 % | 1-2 | south and east coasts |
| **Land** | **59.7** | | 55-65 | |

The east is still about 2 km² too dry; TOPO-3 moves the dry edge 500 m east.

### 2.4 The pieces, with numbers
| Piece | Where (x, y) | Design | Draft [M] |
|---|---|---|---|
| **Closed valley** (ring 0) | (0, 0) | the grey-box valley as in revision 1 (A197): floor 78-82 m, walls to 128 m (inner face ≥ 55°), pass slot 16 m wide to the east, hanging about 10 m above the plain | floor 75-77, crest 93-95 at 7.8 m cells (the valley needs the 3.9 m grid, §1.1) |
| **Meteor crater** | (180, 480), rim radius 300 m | unchanged (F22); floor 56 m, rim 90-105 m, SE breach | floor 55.5 |
| **Volcano** | (−2100, 800), base radius 1.8 km | clean `cone`, caldera floor 790 m with a W breach, rim 820-860 m; the 400-year lava flow runs 1.2 km WSW through the forest (the burnt band) | summit 793 |
| **Spine and notch** | (−2000, −300) → (−1950, −3500) | crest 450-650 m; the notch pass (−1850, −1500) at 250-290 m heads the forest river | notch 251 |
| **Storm peak** | (−1700, −2700) | 720-760 m, snow | 535 at the mark (crest higher) |
| **Ojal basin** | x −4300…−2300, y −2700…0 | a lowland 20-150 m: the forest river (a `channel` 80-220 m wide, wall 420 m) from the notch to the west coast; the giant tree in a spring hollow at (−3350, −850) | cloud forest ✓, giant tree at 29 m |
| **SW woodland and south river** | (−3300…−900, 2000…3900) | the volcano's south skirt and a river valley from (−900, 2000) to the south coast | dry forest and cloud forest ✓ |
| **Tundra** (NW) | (−2600, −3450) | a cone upland with two plateau tops at 570-590 m, the erratic ring and the hot spring; sea cliffs to the north | 514-590, tundra ✓ |
| **Frost mesa** (NNE) | (1150, −3150) | top 690 m (white cap); strata on the SE face; a NW stepped ramp 470 → 600 → 690 m | 692, snow ✓ |
| **Tableland, badlands, canyon** (NE) | tableland (2300, −1800), r 900 m; canyon (1300, −2650) → (4800, −2450) | tableland 240 m with buttes; the canyon cuts 100-200 m to the sea; the echo gorge and Oklo alcove branch south | Oklo 247 |
| **Desert and dune sea** (E) | plain (800…3000, −1000…1500); dunes (3500, 850), r 1 km | plain 30-70 m; dunes 10-25 m, 170 m apart; the worm's 45-60 m mega-dune at (3700, 1050) | desert ✓; dunes need `dunes` |
| **Cliffs and headland** (NW) | (−3650, −2700) | Atalaya's headland (`bar`, 160 → 110 m), the sea stack (`bar` + mesh) and the cliff waterfall | headland mark on land at 26 m; bar proposed |
| **South shore, reef, islet** | shore y 3700-4300; islet (400, 5150) | reef shelf, drop-off, trench; causeway `bar` at −1.0 to −1.4 m; islet r 300 m, 120 m high | islet 112 ✓ |

Walk and climb limits, the hollow rule, the soft-gate stressors and the sight-line rule are as in revision 1 (A66, A154). The two numbers to remember: a plain body grips to 51.6°, and every site hollow has an outlet unless it is meant to hold water.

### 2.5 Wind, rain, rivers
- **Wind:** westerlies at 8 m/s (A197).
- **Rain model:** the horizontal scale drops from 8 × to **5 ×** [S]: the island is now twice as wide, which A99 (4) asked for, so less stretching is needed.
- **Calibration** (as A197, plus [S]): dry forest above 650 mm, cloud forest above 1,400 mm, canopy full at 1,500 mm.
- **`climate_bias` mask:**
  - dries only east of x 2.1 km (down to −47 % at the coast);
  - wets the south river, the notch valley and the canyon floor by up to +47 %. These are the riparian woodland belts.
- **Rivers:**
  - the **forest river** (notch → west coast, 4 km);
  - the **south river** (volcano skirt → south shore, 2.7 km);
  - the **canyon river** (frost mesa → east coast, 3.5 km);
  - radial streams off the volcano;
  - the valley's spillway through the pass becomes a dry wash east.

## 3. Travel at this size
### 3.1 Crossing times
Speeds from A164: walk 2, jog 6, sprint 9 m/s. Routes are 1.3 × the straight line; uphill climbs at about 0.6 m/s of height while jogging [S, TOPO-4 measures it].

| From the pass lip to | Route | Climb | Jog | Walk |
|---|---|---|---|---|
| desert edge | 1.4 km | 0 | 4 min | 12 min |
| meteor crater | 0.9 km | 0 | 2 min | 7 min |
| Oklo alcove (canyon) | 2.9 km | 120 m | 12 min | 30 min |
| canyon (Hondero) | 3.4 km | 150 m | 14 min | 34 min |
| dune sea | 4.2 km | 0 | 12 min | 35 min |
| giant tree (Ojal basin) | 5.3 km | 0 | 15 min | 44 min |
| SW woodland | 5.6 km | 0 | 15 min | 46 min |
| south shore | 5.3 km | 0 | 15 min | 44 min |
| islet (causeway) | 6.7 km | 40 m | 20 min | 57 min |
| headland (Atalaya) | 6.6 km | 80 m | 21 min | 58 min |
| frost mesa top | 4.2 km | 620 m | 29 min | 61 min |
| storm peak | 4.7 km | 630 m | 30 min | 65 min |
| volcano rim | 3.7 km | 730 m | 31 min | 61 min |
| tundra hot spring | 5.9 km | 520 m | 31 min | 71 min |

- **Coast to coast west to east:** about 12.5 km of route, **35 min jogging** (27 min in a straight line, 18 min sprinting if stamina allowed).
- **A typical leg** between two neighbouring sites is about 3 km: **9-10 min jogging**, against 4-5 min in revision 1.

### 3.2 Keeping travel fun without fast-travel menus
Everything below is in the world, and nothing is a menu.
1. **Nests are your bases (A145).** Each evolution settles a new nest 1.5-3 km from the last [S, it was 400-700 m on the small island]: the pack respawns there and you rest there. Over a full game you hold 4-6 nests spread over the island, so a trip starts from the nearest one, not from the valley. (A real "sleep here, wake at another nest" jump is not proposed; it would be a menu in disguise.)
2. **Glide (glide membrane).** The thick air makes gliding cheap [F4]: a glide ratio of 4 : 1 at 11 m/s [S].
   - From the volcano rim (790 m), you reach anywhere within 3 km in under 5 min.
   - The volcano, the storm peak and the frost mesa become the island's "towers": climb for 30 min, then glide out.
   - The westerly lifts on the spine's west face, and the evening convection [F8] lifts over the desert.
3. **Globo's evening loop.** About 20 km on the 8 m/s evening wind, so one lap takes about 40 min. It passes over the volcano, storm peak, frost mesa, dune sea, south shore and SW woodland, dipping low at each. With the *Hail* phrase it carries you (A133), so the island can be crossed in 10-12 min by air.
4. **River currents.** You float down the forest river, the south river or the canyon river at 1.5-2.5 m/s [S] without spending stamina, and see the banks change around you.
5. **Slides.** On snow, scree and dune slip faces, a belly or sand slide reaches 10-14 m/s [S]: the volcano's snow skirt, the tundra's edges and the dune faces.
6. **Ridge and game trails.** Carved trails (graded ≤ 17°) cost half the sprint stamina [S]: Rondo and Zanco trails link the plain, the notch, the south shore and the woodland (atlas: migrations).
7. **Ridable befriended giant, later.** The Coloso herd (after the ending, or a late befriending) carries you and the pack at about 8 m/s with no stamina; a young Tragarenas carries you under the dune sea. This is a v1+ question (Q9).

### 3.3 Density and content count
- **Rule (A154):** something interesting every **200-300 m** of travel. "Interesting" means something seen, heard or smelled that changes what you do; a plain sprite does not count.
- **Size from that:** the walkable route network of a 60 km² island, with ways about 700 m apart, is about **85 km** long. One point every 250 m gives about **340 points of interest** (revision 1: about 25 km and 100 points).

| Tier | Count | Examples | Who makes them |
|---|---|---|---|
| Sites (biome hubs) | 11 + the crater | atlas §3 | authored (atlas pipeline) |
| Giants on routes | about 11 | moving landmarks | authored |
| Mid-tier places | about 70 | 12 lava-tube caves, 20 other species' nests (A158), 10 perches and viewpoints, 5 shards, 8 fossils (ring, lone singer), 10 legendary-organ sites, 8 springs, ponds and mineral licks (F23) | authored, placed with the TOPO-4 tools |
| Small finds | about 130 | buried caches, burrows, carcass spots, rock fields with food, small puzzles, secrets | authored in batches; weak models may draft, audited |
| Living moments | about 120 at any time | hunts, herds, scavenger circles, a nest raid (A198), weather on the peaks | systemic: the ecosystem near the player, spawn rules per biome |

- About 220 of the points are authored and about 120 systemic.
- **Per site:** each site area doubles, so a site gets 2-3 mid-tier places and 10-15 small finds around its hub.

### 3.4 Length targets (VISION: main path about 6 h, everything about 20 h)
- **Main path: 6 h → 6.5-7 h.** It runs prologue, 4 sites, 4 giants, one legendary, ending. The bigger map adds 4-5 legs of about 10 min where there were 5 min, plus returns: about +40 min. Nests, glide and Globo win back about 15-20 min. Recommend the target **"about 6.5 h"** (Q6).
- **Everything: 20 h → 28-32 h** at the same density. Biome budgets grow from 45-75 to 70-110 min, because areas double and mid-tier content scales with area.
  - If 20 h must hold, the outer rings (3 and 4) stay sparse in v1, and the density rule applies to rings 0-2 only.
- **Build cost:** the atlas's 126 agent-days grow to roughly **170-190**: the content pipeline scales with the count of mid-tier and small points; the systemic tier is mostly the A198 work already planned.
- **v1 cut:** rings 0-2 dense; ring 3 has its landmarks and giants but few small finds.

## 4. How to build it from what exists
### 4.1 Reachable with today's keys
Everything in the draft except the four pieces of revision 1:
- the exact pass slot;
- dunes;
- the headland and sea stack;
- the causeway and reef crest.

All of the size works today **at n 2048 (7.8 m cells)**, as in the preview, and the forest needs nothing new: wind, calibration and the `climate_bias` mask make it.
The hand layer is the island JSON, the four masks (now 125 m texels over 16 km) and the browser editor.
Star massif stays frozen and lends its recipes; the grey box stays a separate test map and its valley is copied in (A197).

### 4.2 Generator changes
The four small C items of revision 1 stay: the `exact` flag, the `topo` block (with protect after the caves), `bar` and `dunes`. The size adds the items below; §1.1 has the numbers behind them.
| # | Change | Where | Size |
|---|---|---|---|
| G1 | **Grid up to n 4096** (3.9 m cells on 16 km): raise `CP_TERRAIN_N_MAX` to 4096 and check the index and fixed-point arithmetic | `terrain.h`, `terrain.c`, `island_desc.c` | small, plus a 4096 golden (heavy test) |
| G2 | **Limits:** features 96 → 192, marks 32 → 64, regions 24 → 48, trails 32 → 64 with 1,024 points (the blob format is unchanged; counts are already integers) | `island.h`, `pack.mjs` | tiny; `sizeof(CpIslandDesc)` grows about 12 KB |
| G3 | **Ship the island baked:** generating at n 4096 takes about 2.5-3 min, so the game ships the generated, hash-checked terrain cache (compressed) instead of generating it on first start | `terrain_cache.gd`, build scripts | 1 day |
| G4 | **Godot streaming for 16 km:** at n 4096: the visual factor goes 2 on high and 1 on light; chunks grow from 64 to 128 sim cells; two more far LOD steps (128 and 256 cells) or one far mesh for the ground beyond 4 km; aerial haze as the far cut (thick air, F17) | `terrain_data.gd`, `terrain_chunks.gd` | 2-3 days, with the bench |
| G5 | **Forest at scale:** about 4 × the trunks of Star massif (the forest is 19 km²); past 1 km the forest becomes a canopy layer on the terrain plus impostors | `flora_place.c` limits, flora LOD | part of the forest rounds; TOPO-5 checks the C trunk grid limits |

**Tiles: no.** Erosion, drainage, rivers and the rain shadow are whole-island processes, so cutting the island into tiles would break the rivers at the seams. Streaming is tiled already (chunks); only the generation stays whole.

**Lower detail far away: yes, but only for rendering** (G4). The sim stays at 3.9 m everywhere, because creatures live everywhere (A198).

## 5. Determinism and versions
Unchanged from revision 1. Every C item is additive (new kinds, flag bits, larger limits, a larger allowed n), so existing islands keep their bytes, every golden stays, and no `CP_TERRAIN_VERSION` bump is needed.
The new goldens come at the freeze: seeds 1, 7 and 42 at n 1024 (fast), plus seed 1 at n 4096 (heavy, about 3 min).
**Snapshot:** no change. The field is larger (n 4096) but attached by pointer.
**Old saves:** a save made on revision 1's draft cannot exist, because nothing was wired in.

## 6. Preview path
`tools/island/topo_preview.py` (TOPO-0) is unchanged in design: it packs the JSON and runs `terrain_cli maps --desc … --climate --caves 0`. It writes:
- the relief + biome sheet with marks, forest regions named in green, the wind arrow and a 1 km bar (the format of `2026-11-28-draft2-10km.jpg`);
- the ASCII maps;
- the **biome km² table of §2.3**;
- the travel table of §3.1 from the trails;
- sight lines, the valley flood and the pond report.

It runs at n 2048 for shape (37 s, 7.8 m cells) and at n 4096 after G1 for the valley checks (about 3 min). Software only, no GL.

## 7. Build order (after the alpha ships, except TOPO-0)
- **TOPO-0 Preview tool** (1 day; may run before the alpha).
- **TOPO-1 C items:** `exact`, the `topo` block, **G1 grid 4096, G2 limits** (Sonnet 5.5 or Codex; 2 days).
  - Tracker test: all goldens unchanged; a 4096 island generates with the same hash three times; peak memory under 1 GB [S].
- **TOPO-2 `bar` and `dunes`** (2 days, as revision 1).
- **TOPO-3 Island pass 1** (data; 3 days, up from 2 for the size).
  - Targets: the biome table of §2.3 within its ranges; forest ≥ 18 km² and the largest group; cliff ≤ 12 %; the valley checks at n 4096; sight lines.
- **TOPO-4 Routes, sites, gates, travel** (data; 3 days).
  - Carved trails and giant routes; the hollows; the §3.1 times measured by a bot within 20 %; one point of interest per 250 m of route (counting authored and placeholder markers) [S].
- **TOPO-5 Freeze, bake and wire** (G3; 2 days): new goldens, the baked cache, `game_params("primigenia")` behind a setting.
- **TOPO-6 Godot at 16 km** (G4; 3 days): streaming, far LOD and the bench.
  - Tracker test: ≥ 60 fps average and p95 ≤ 20 ms at 1440p on the RTX in the valley, in the Ojal basin and on the volcano rim looking across the island (AL-5 spots plus two) [A172].
- **TOPO-7 Owner walk and editor tuning.**

About **17 agent-days** (revision 1: 10.5). G5 runs with the forest rounds.

## 8. Open questions for the owner (recommended default in bold)
1. Size: **about 9.6 × 8.9 km, 60 km² of land (BotW "almost")**, or stop at about 7 km (35 km²) to keep content cost lower?
2. Forest: **Ojal basin + the volcano's windward skirt + the SW woodland, about 19 km² (a third of the land, the largest biome group)**?
3. Grid: **n 4096 (keeps A197's 3.9 m cells), shipped baked**, or n 2048 (7.8 m, too coarse for the valley and the pass slot)?
4. Godot: **visual detail factor 2 on the high tier and 1 on the light tier; far ground beyond 4 km as one far mesh under the haze**?
5. Lore: the canon island is "3.6 km visible top" [F7] and A86 says "about 5 km". **Update F7 and A86 to a 10 km island (canon divided by 2.5 for heights stays)**?
6. Length: **main path about 6.5 h (from 6), everything 28-32 h (from 20), the v1 cut dense in rings 0-2 only**, or hold 20 h by keeping the outer rings sparse?
7. New nests: **1.5-3 km from the last on this island** (A145; it was 400-700 m)?
8. Travel: **no fast-travel menu; nests, glide, Globo, river currents, slides and trails do it**?
9. Ridable giant: **the Coloso herd carries you after the ending (v1+)**, or earlier, as a late befriending reward?
10. Revision 1's questions 5-11 (moving dune, causeway, caves, TOPO-0 before the alpha, cliff share, the caldera, the crater floor) stand with their defaults.
