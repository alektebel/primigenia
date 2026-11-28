# Topography: the shape of Primigenia's island, built from the generator we have (Opus, 2026-11-28, revision 3)

Status: **plan, revision 3 (2026-11-28). Nothing here is approved to build.** Opus planner, no code. Pillar **4** (exploration pulls you), with **5** (a world that looks real).
Owner, 2026-11-28: "I need opus to design as well the world topography to later design it with the current terrain generation and stuff. just modifying what we got already."
Owner on revision 1 (A197 took its defaults): "where is the forest? I think the map is too small. Im not asking for something as big as the botw map, but almost?"
Owner on revision 2: "why would you make it a big plain", and "remember that distances, taking into account the stoppings and stuff, should make the game take from 6-10 h as we talked".

**What revision 3 changes:**
- **Size is set by the length targets.** The main path with real travel and stops comes to **about 7.9 h** (6-10 h band), and 100 % to **about 20 h** (VISION). The largest island that keeps 100 % at about 20 h with VISION's piece budgets is about 52 km², so the island is now **8.3 × 8.5 km with 52 km² of land** [M]. That is about 70 % of BotW's playable land; revision 2's 60 km² gave 21.4 h. The arithmetic is in §3.
- **The lowland is no longer a plain** (§2.6):
  - five low ridge and hill chains that keep hiding the horizon;
  - two river gorges;
  - two buttes and two rock outcrops;
  - eight woodland islands.
  - A **featureless check** (open ground with under 25 m of relief across about 340 m, and no landmark) is drawn in red on the preview. It went from 7.0 km² (largest patch 4.7 km²) to 2.5 km² (largest 1.3 km²); TOPO-3 removes the rest.
- **The forest stays the largest biome group:** 17.1 km², 33 % of the land.
- **The desert surplus is fixed:** 7.7 km² of desert plus the dune field (target 8-10 km²).
- **The 28-32 h estimate of revision 2 is withdrawn.** It scaled every biome's time with its area. Now small finds count as stops along the way, and only mid-tier places are hunted for 100 %.

The valley, the crater, the wind and the 3.9 m cells of A197 stay.
Reads with: `docs/plans/world-atlas.md` (A195), `docs/plans/island-realism.md`, `core/include/cpore/island.h`.
**Alpha first:** nothing here touches the grey box, Star massif or the alpha (A177, A182).

Draft data: `data/islands/primigenia.island.draft.json` (revision 3; it packs today with `tools/island/pack.mjs`, not wired in; revisions 1 and 2 are in git).
Evidence: `docs/evidence/topography/2026-11-28-draft3-9km.jpg` (relief with the featureless overlay in red, plus biomes; the real C generator at n 2048, seed 1). Earlier revisions' images stay beside it.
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
| Limits | 96 features, 1,024 points, 4,096 evaluator entries, 4 masks of 128² (125 m texels on 16 km) | revision 3's draft uses **96 of 96 features**, 132 points, 30 marks (of 32), 23 regions (of 24), 14 trails: G2 is needed for TOPO-3 |
| Hand authoring | `web/gaitlab/island_editor.html`: drag points, paint masks, the same C in WASM, phone layout | needs the WASM build (emsdk) |

### 1.1 Limits on the 16 km square (measured on the revision-2 draft; revision 3 uses the same square and grid; 4096 extrapolated)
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
- **Footprint:** a round volcanic island **8.3 km west to east and 8.5 km north to south**, with **52.1 km² of land** [M], on a 16 km square (reef, drop-off, trench and islet inside). Revision 2's layout is scaled by 0.93 about the nest.
- **Centre:** the closed valley is at the centre and **unchanged in size** (floor radius 175 m, walls 125 m, pass east, the crater rim as its SE wall).
- **Highlands:** three frame the island:
  - the **volcano** (Tizón), 2.1 km WSW, summit 791 m [M];
  - the **spine** north from it to the **storm peak**;
  - the **north uplands** (tundra NW, frost mesa NNE).
- **West: forest country.** The **Ojal basin** (a lowland about 2.8 × 2.5 km between the spine, the volcano and the sea, drained by the forest river from the notch pass), the volcano's windward skirt and the **SW woodland**.
- **Middle and east:** no longer a plain but **rolling country** (§2.6): low ridges, hill chains, gorges, buttes and woodland islands. Past it lie the desert, badlands and canyon, then the dune sea on the east coast.
- **South:** the shore, reef, causeway and islet.
- **Heights** stay on the A99 scale (canon divided by 2.5). Cliff (> 46°) is 16 % of land [M].

### 2.2 Map of the draft (preview n 2048, seed 1)
Left: height in hundreds of metres. Right: biome. One character ≈ 150 m across × 295 m down; `|` marks every km of x.
```
     |      |     |      |      |     |      |      |     |      |      |
-4850 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-4560 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-4260 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~:::000:~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~...:~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-3970 ~~~~~~~~~~~~~~~~~~~00::~~~:000000000000:~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~FF:::~~:.smm.mmsssf.:~~~~~~~~~~~~~~~~~~~~~~~~~~~~
-3680 ~~~~~~~~~~~~~~~~~45553000000000000010100000:~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~##tt##Fmmmmmffffff#F#FFFfs:~~~~~~~~~~~~~~~~~~~~~~~~
-3380 ~~~~~~~~~~~~~~~5U55555110000000000245566663110000~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~ttttttt#msmm.fffff####t##**#mssdbd~~~~~~~~~~~~~~~~~~~
-3090 ~~~~~~~~~~~~~~4555555321000000000014566666661110000:~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~#ttttt###bssmfffffF##a#*******##sbdbd:~~~~~~~~~~~~~~~~
-2790 ~~~~~~~~k~~01355554323211000000000001666M66601000000~~~~~~~~~~~~~~~~   ~~~~~~~~~~~###tttt#FF###smmfffff#F#FF*****t#Fm##bdd.~~~~~~~~~~~~~~~~
-2500 ~~~~~~~~~~H11111212124S210000000000011464321111210100~~~~~~~~~~~~~~~   ~~~~~~~~~~F###FF##F#####msmmfffffffFFF#*#F#Ffmm#s##bb~~~~~~~~~~~~~~~
-2200 ~~~~~~~~:000000100000310000000000000110111211100122220~~~~~~~~~~~~~~   ~~~~~~~~~FFFFFFF#FFFF##FFmmmmffffffffF#FFFFFF#m######d~~~~~~~~~~~~~~
-1910 ~~~~~~~::0000000000002100000000000000001012211211000000:~~~~~~~~~~~~   ~~~~~~~~~FFFFFFFFFF#F##FFFffffffffffffff######f##msbbdb:~~~~~~~~~~~~
-1610 ~~~~~~~:0000000000000110000000000000000011222O22211221000~~~~~~~~~~~   ~~~~~~~~..FFFFFFFFFFF##FFFFffffffffffffff####F#####b##bdd~~~~~~~~~~~
-1320 ~~~~~~:00000000000000K100000001100010000012123222221210000~~~~~~~~~~   ~~~~~~~.f.FFFFFFFFFFF##FFFFfffffffffffffff#ffFFFf###bbbdbd~~~~~~~~~~
-1020 ~~~~~~:000000000000001100000010000000100001111221221000000:~~~~~~~~~   ~~~~~~~f..FFFFFFFFFFF#FFFFFffffffffffffffff##fff#ss##bdddd:~~~~~~~~~
 -730 ~~~~~~:00000G0000111121100010010001000000000001111000000000:~~~~~~~~   ~~~~~~~FF.FFFFFFF##F##FFFFffffffffffffffffffmmm#s##dbdddddd:~~~~~~~~
 -440 ~~~~~~~:00000000212334211110000000000001000000000L000000000::~~~~~~~   ~~~~~~~~FFFFFFFF###Faa#F#F#fffffmmmmmmmmffmmmmmsssbbbbbbbdb:::~~~~~~
 -140 ~~~~~~~:0000000233444443221000001V1000N00001000000000000000:00~~~~~~   ~~~~~~~~FF.FF###F#t#ta###ffffffmmmmmmmmmffmmmsssssdbbbbdddd:d.~~~~~~
  150 ~~~~~~~:00010123345665544331000010100000000A00000000000000000:~~~~~~   ~~~~~~~~FFFF####att*tttaa#f#ffmmmmmmmmmmmmmmssssssdbbdddddd.d:~~~~~~
  450 ~~~~~~~000002234566777665431010000C00000000000000000000000000:~~~~~~   ~~~~~~~.FFF####at******#ta###fmmmmmmmmmmmsssssmmssbbbdddddddd:~~~~~~
  740 ~~~~~~~~:00113456677T8766542111000000000000000000000000000000~~~~~~~   ~~~~~~~~~F##F#att******#tt####mmmmmmmmmmsssssssssbbdbdddddddd~~~~~~~
 1040 ~~~~~~~~~00023445666776665431110000000100000000000000000W000:~~~~~~~   ~~~~~~~~~.FF###t#t****t#taa#f##mmmmmmmmmsssssssddddddddddb..:~~~~~~~
 1330 ~~~~~~~~~:0112233555565544321110000000000000000000000000000:~~~~~~~~   ~~~~~~~~~~F##F#Fatt##tt#a####m#mmmmmmmmsssssssbdddbdddddddd:~~~~~~~~
 1620 ~~~~~~~~~~:00012123243332210000010000000000000000000000000:::~~~~~~~   ~~~~~~~~~~~FFF#FF######F####ffmmmmmmssssssssdbdbbddbbdddd.:::~~~~~~~
 1920 ~~~~~~~~~~~~:0010110111111000000000110000000000000000000:0:::~~~~~~~   ~~~~~~~~~~~~~FFFF##F#F#F##fffffffmmsssssssbddbbdbdddbdbb~.:::~~~~~~~
 2210 ~~~~~~~~~~~~~~000000000000000000000000000000000000000000::::~~~~~~~~   ~~~~~~~~~~~~~~.FFFFF#FFFFFFffffffmmsssmmmsbbdddddbbddddb::::~~~~~~~~
 2510 ~~~~~~~~~~~~~~:0000000000000000000000000000000000000:00::::~~~~~~~~~   ~~~~~~~~~~~~~~~FFFFFFFFFFFFffmmmmssssddddbdsdddddbd.~dd::::~~~~~~~~~
 2800 ~~~~~~~~~~~~~~~:00000000000000000000000000000000000000:::::~~~~~~~~~   ~~~~~~~~~~~~~~~~FFFFFFFFFFFffmmmmsssdddddddbbbddbdddd.:::::~~~~~~~~~
 3100 ~~~~~~~~~~~~~~~~:000000000000000000000000000000000000:::::~~~~~~~~~~   ~~~~~~~~~~~~~~~~~FFFFFFFFFfffssmmsssdddddddddbdbdb.dd:::::~~~~~~~~~~
 3390 ~~~~~~~~~~~~~~~~~~:00000000000000000000000000000000::::::~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~fffFfffff.msssssdddddddddddd..d.::::::~~~~~~~~~~~
 3690 ~~~~~~~~~~~~~~~~~~~~~~:::000000000000000000000000:::::::~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~.ff.fmsssddddddddddddbbd:::::::~~~~~~~~~~~~
 3980 ~~~~~~~~~~~~~~~~~~~~~~~~:::::000000:000000000::::::::~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~..ssd.~dbdddbbbd::::::::~~~~~~~~~~~~~~~
 4280 ~~~~~~~~~~~~~~~~~~~~~~~~~:::::::::~c~:::::::::::::~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 4570 ~~~~~~~~~~~~~~~~~~~~~~~~~~::::::~~~0~~~::::::::::~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#~~~~::::::::~~~~~~~~~~~~~~~~~~~~
 4860 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~0I0~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#mm~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 5160 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 5450 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
```
**Height:** `~` deep sea, `:` shallows and reef, digits = hundreds of metres. **Letters:**
- **Valley and east:** V valley, C meteor crater, N grey needle, A rock arch, L desert lookout, W worm dune (dune sea), O Oklo site.
- **Mountains and north:** T volcano, K notch pass, S storm peak, U tundra (erratic ring), M frost mesa.
- **West and NW coast:** G giant tree (Ojal basin), H headland, k sea stack.
- **South:** c causeway, I islet.

**Biome:** `:` reef, `.` beach, `m` meadow, `F` cloud forest (tall trees), `f` dry forest and woodland, `s` scrub, `d` desert, `b` badlands, `a` alpine, `t` tundra, `*` snow, `#` cliff (steeper than 46°).
The low ridge and hill chains show as the `1` and `2` runs that snake through the middle and east.

### 2.3 Biome balance
| Biome | km² [M] | Share | Target [S] | Where |
|---|---|---|---|---|
| **Cloud forest (tall trees)** | **9.3** | 18 % | 9-11 | Ojal basin, the volcano's west skirt, the notch valley; the giant tree at the spring (F21) |
| **Dry forest and woodland** | **7.8** | 15 % | 7-9 | the belt between the wet west and the plain, the SW woodland, the river belts, and the woodland islands of §2.6 |
| *Forest, total* | *17.1* | *33 %* | *≥ 16* | **the largest biome group** |
| Meadow | 6.0 | 11 % | 5-7 | the valley, the rolling middle, south shore |
| Scrub | 4.6 | 9 % | 3-5 | the dry edge of the middle |
| Desert | 7.7 | 15 % | 7-9 | east; the dune field (about 2.7 km²) lies inside it once `dunes` exists |
| Badlands | 3.1 | 6 % | 3-4 | NE tableland, the canyon rims |
| Alpine and tundra | 2.6 | 5 % | 2-3 | the volcano's shoulders, NW tundra |
| Snow | 1.3 | 3 % | 1-2 | the volcano's cone, the storm peak, the frost mesa cap |
| Cliff (> 46°) | 8.3 | 16 % | ≤ 12 | ridges, canyon walls, mesa faces, coastal cliffs |
| Beach | 1.5 | 3 % | 1-2 | south and east coasts |
| **Land** | **52.1** | | 50-55 | |

### 2.4 The pieces, with numbers
| Piece | Where (x, y) | Design | Draft [M] |
|---|---|---|---|
| **Closed valley** (ring 0) | (0, 0) | the grey-box valley as in A197: floor 78-82 m, walls to 128 m (inner face ≥ 55°), pass slot 16 m wide to the east, hanging above the plain | floor 75-77 at 7.8 m cells (needs the 3.9 m grid, §1.1) |
| **Meteor crater** | (180, 480), rim radius 300 m | unchanged (F22): floor 56 m, rim 90-105 m, SE breach | floor 55.5 |
| **Volcano** | (−1950, 745), base radius 1.7 km | `cone` + caldera (floor 790 m, W breach), rim 820-860 m; the 400-year lava flow through the forest | summit 791 |
| **Spine and notch** | (−1860, −280) → (−1810, −3255) | crest 450-650 m; the notch (−1720, −1395) heads the forest river and the plain gorge | notch 228 |
| **Storm peak** | (−1580, −2510) | 720-760 m, snow | 478 at the mark (crest higher) |
| **Ojal basin** | x −4000…−2140, y −2510…0 | lowland 20-150 m along the forest river; the giant tree in a spring hollow (−3115, −790) | cloud forest ✓, giant tree at 21 m |
| **SW woodland and south river** | (−3070…−840, 1860…3630) | the volcano's south skirt and the south river | dry and cloud forest ✓ |
| **Tundra** (NW) | (−2420, −3210) | cone upland with two plateau tops at 570-590 m; the erratic ring and the hot spring | 582-591, tundra ✓ |
| **Frost mesa** (NNE) | (1070, −2930) | top 690 m (white cap), strata on the SE face, a NW stepped ramp | 693, snow ✓ |
| **Tableland, badlands, canyon** (NE) | tableland (2140, −1675), radius 840 m; canyon (1210, −2465) → (4465, −2280) | tableland 240 m with buttes; the canyon cut 100-200 m; the echo gorge and Oklo alcove | Oklo 212 |
| **Desert and dune sea** (E) | dunes (3255, 790), radius 930 m | plain 30-70 m between the east ridge and the coast; dunes 10-25 m, 170 m apart; the worm's mega-dune at (3440, 975) | desert ✓; dunes need `dunes` |
| **Cliffs and headland** (NW) | (−3395, −2510) | Atalaya's headland (`bar`), sea stack, cliff waterfall | headland ground 82 m |
| **South shore, reef, islet** | islet (370, 4790) | reef shelf, drop-off, trench; causeway `bar`; islet radius 280 m | islet 108 ✓ |

Walk and climb limits, the hollow rule, soft gates and sight lines are as in revision 1 (A66, A154).

### 2.5 Wind, rain, rivers
- **Wind:** westerlies at 8 m/s (A197).
- **Rain model:** horizontal scale 5 × [S].
- **Calibration:** dry forest above 650 mm, cloud forest above 1,400 mm, canopy full at 1,500 mm [S].
- **`climate_bias` mask:**
  - dries only east of x 2.5 km (down to −47 % at the coast): this is what fixed the desert surplus;
  - wets the river belts and the eight woodland islands.
- **Rivers:**
  - the **forest river** (notch → west coast);
  - the **plain gorge** (notch east side → south river → south coast);
  - the **pass gorge** (the valley's spillway → east coast);
  - the **canyon river** (frost mesa → east coast);
  - radial streams off the volcano.

### 2.6 Breaking up the lowland (Central Hyrule, not a plain)
- **Rule:** from anywhere in the open middle, the next thing is half hidden. Rises 30-80 m high every 600-1,200 m break the skyline at three scales (A154's triangle rule):
  - landmark: the volcano, the mesa, the buttes;
  - view-blocker: the ridges and downs;
  - tempo: knolls, outcrops and woodland islands.

| Feature | Kind (existing keys) | Course | Height over the ground [S] | What it does |
|---|---|---|---|---|
| **Herd ridge** | `range` spline, 7 points | an arc 1.1-1.4 km north of the valley, from the spine's foot east to the badlands | 50-80 m, 450-500 m wide | the skyline seen from the valley crest; Rondo and Zanco cross it at its saddles |
| **South downs** | `range` spline, 13 points | from the SW woodland across the south of the plain, then back along the shore behind the beaches | 45-90 m | hides the sea and the islet until you top it |
| **East ridge** | `range` spline, 8 points | from the canyon mouth south along the desert's edge to the SE coast | 50-90 m | the wall between the desert and the dune sea; the pass gorge cuts through it |
| **Knoll chain** | `range` spline, 10 points | snakes from north of the valley through the SE middle to the south | 35-65 m | tempo: short climbs and a view every 600 m |
| **Volcano foothills** | `range` spline, 5 points | south of the crater toward the SW woodland | 40-50 m | ties the volcano's skirt into the middle |
| **Pass gorge** | `channel` spline, sea | the valley's spillway east, 3.4 km to the coast through the east ridge | 20-40 m deep, 30-80 m wide | a sheltered way east, with water at the bottom in the wet season |
| **Plain gorge** | `channel` spline | from the notch's east side, west of the valley, to the south river | 20-60 m deep | the middle's river, with woodland along it |
| **Butte** (Hondero lookout) | `plateau` | (1395, −605), radius 70 m, top 110 m | about 45 m of cliff | a minor landmark and a perch |
| **Twin butte** | `plateau` | (1765, 1905), top 80 m | about 40 m | a minor landmark in the SE |
| **Rock outcrops** | `cone` | (−280, 2465) and (2000, −140) | 40 m | tempo landmarks |
| **Woodland islands** | `climate_bias` mask spots (+45-60 %) | 8 patches, 150-650 m across, in the middle and south | trees | view-blockers that also feed the forest share |

- **Featureless check:** see §6.
  - The definition: on a 31 m grid, an open (non-forest) land cell below 450 m and outside the dune field, whose surrounding ~340 m window has under 25 m of relief and no mark.
  - The 25 m threshold [S]: a 25 m rise hides the ground behind it from a creature's eye at 1-2 m within a few hundred metres.
- **Measured [M]:** revision 2 had 6.95 km² of such ground, with a largest patch of 4.7 km² (the whole middle). Revision 3 has **2.47 km²**, largest patch **1.3 km²**:
  - the south coastal basin behind the beaches;
  - pockets on the NE and N coasts.
- **TOPO-3 removes these** with one more hill chain and two woodland islands. That needs G2's larger feature limit, since the draft uses 96 of 96.
- **Gate [S]:** no patch over 0.1 km² (about 300 × 300 m).

## 3. Travel, stops and length
### 3.1 The model
- **Speed:** jog 6 m/s (A164).
- **Route factor 1.3** [S]: real ways against the straight line.
- **Detour factor 1.5 on the main path** [S]: the triangle rule (A154) is built to pull you sideways toward half-seen things. Revision 2 had no detour factor.
- **Stops along the way: 2 min per km of route** [S]. From A154's density (one point every 250 m, 4 per km), with half of them taken at about 1 min each: eating, a skirmish, a look, a befriending try.
- **On-site times:** VISION's budgets (prologue 20, giant 15-30, legendary 15-40, biome 45-75 min).
- **100 %:** the tour through about 25 targets (sites, giants, legendaries) follows the Beardwood-Halton-Hammersley estimate for a shortest tour through N scattered points in an area A: **0.7124 × √(N·A)** (Beardwood, Halton and Hammersley, 1959). It gets × 1.3 for routes and × 1.3 for backtracking to gated places once you have the organ. A biome's own time is its internal route network (area / 0.7 km of ways) walked with stops, plus 6 mid-tier places at 3 min.
- **Checks:** the bot measures the route factor in TOPO-4. The detour and stop factors are checked by AL-0's beat timers in the owner's fast-mode playtests and by atlas playtests. Each one moves the totals as shown in the sensitivity row.

### 3.2 The arithmetic
**Main path** (a typical order: desert, canyon with the v1 legendary, forest, south shore, then home to the crater):

| Leg | Straight | Route (× 1.3 × 1.5) | Moving at 6 m/s | Stops (2 min/km) | On-site |
|---|---|---|---|---|---|
| prologue (valley) | | | | | 20 |
| pass lip → desert edge | 0.95 km | 1.9 km | 5 | 4 | site 40 + giant 22 |
| desert → canyon (Hondero, lasing crystal) | 2.33 km | 4.6 km | 13 | 9 | site 40 + giant 22 + legendary 30 |
| canyon → Ojal basin | 5.05 km | 9.9 km | 27 | 20 | site 40 + giant 22 |
| Ojal basin → south shore | 5.33 km | 10.4 km | 29 | 21 | site 40 + giant 22 |
| south shore → crater | 3.27 km | 6.4 km | 18 | 13 | ending 15 |
| **Total** | 16.9 km | 33.0 km | **92** | **66** | **313** |

- **Main path: 92 + 66 + 313 = 471 min ≈ 7.9 h**, inside the 6-10 h band.
- **Sensitivity:**
  - a fast player (detour 1.2, stops 1 min/km, low budgets, some gliding) takes **5.3 h**;
  - a slow one (detour 1.8, stops 3 min/km, high budgets) takes **10.7 h**.
  - The band's middle holds at any island size from about 40 to 60 km². Travel is about a third of the main path.

**100 %** (all 8 biomes, 11 giants, 10 legendaries):

| Part | How | Minutes |
|---|---|---|
| Prologue and ending | VISION | 35 |
| 8 biomes, explored | internal ways 52 / 8 / 0.7 = 9.3 km each: moving 26 + stops 19 + 6 mid-tier places × 3 = 62 min each | 499 |
| 11 giants | 20 min each (VISION 15-30) | 220 |
| 10 legendary organs | 25 min each (VISION 15-40) | 250 |
| Travel between them | tour 0.7124 × √(25 × 52) × 1.3 = 33.4 km → moving 93 + stops 67, × 1.3 backtracking | 207 |
| **Total** | | **1,211 min ≈ 20.2 h** |

- **Size check:** the same sum gives **19.2 h at 45 km², 20.2 h at 52 km², 21.4 h at 60 km² (revision 2), 23.5 h at 75 km²**.
- **52 km² is the largest island that keeps 100 % at about 20 h** with VISION's piece budgets. So the island is about 8.3-8.5 km across (owner: "if that means about 8 km, say so"): yes, about 8.5 km.

### 3.3 Content count (sized from the same model)
The way network is about 52 / 0.7 ≈ 74 km; at one point every 250 m that is about **300 points of interest**.

| Tier | Count | In the time model as | Who makes them |
|---|---|---|---|
| Sites (biome hubs) | 9 + the crater | site / biome time | atlas pipeline |
| Giants on routes | 11 | giant time | atlas pipeline |
| Legendary-organ sites | 10 | legendary time | atlas pipeline |
| Mid-tier places (caves, other species' nests, perches, shards, fossils, springs and licks) | **48** (6 per biome) | 3 min each inside the biome time | authored, placed with TOPO-4's tools |
| Small finds (caches, burrows, carcass spots, food rocks, little puzzles) | about 130 | stops (half are taken) | authored in batches; weak models may draft, audited |
| Living moments (hunts, herds, scavengers, raids; A198) | about 100 at any time | stops | systemic: the ecosystem near the player |

This replaces revision 2's 340 points and 70 mid-tier places.

### 3.4 Keeping travel fun without menus
As revision 2:
- nests as bases 1.2-2.5 km apart [S] (A145);
- glide from the volcano, storm peak and mesa (4 : 1 at 11 m/s);
- Globo's evening loop (about 18 km, 40 min a lap);
- river currents on the forest river, the plain gorge and the canyon (1.5-2.5 m/s);
- snow, scree and sand slides (10-14 m/s);
- carved trails at half sprint stamina;
- later, a ridable befriended giant.

None of these are counted in the 7.9 h. The fast-player row (5.3 h) shows how far they can cut it.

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
| G5 | **Forest at scale:** about 4 × the trunks of Star massif (the forest is 17 km²); past 1 km the forest becomes a canopy layer on the terrain plus impostors | `flora_place.c` limits, flora LOD | part of the forest rounds; TOPO-5 checks the C trunk grid limits |

**Tiles: no.** Erosion, drainage, rivers and the rain shadow are whole-island processes, so cutting the island into tiles would break the rivers at the seams. Streaming is tiled already (chunks); only the generation stays whole.

**Lower detail far away: yes, but only for rendering** (G4). The sim stays at 3.9 m everywhere, because creatures live everywhere (A198).

## 5. Determinism and versions
Unchanged from revision 1. Every C item is additive (new kinds, flag bits, larger limits, a larger allowed n), so existing islands keep their bytes, every golden stays, and no `CP_TERRAIN_VERSION` bump is needed.
The new goldens come at the freeze: seeds 1, 7 and 42 at n 1024 (fast), plus seed 1 at n 4096 (heavy, about 3 min).
**Snapshot:** no change. The field is larger (n 4096) but attached by pointer.
**Old saves:** a save made on revision 1's draft cannot exist, because nothing was wired in.

## 6. Preview path
`tools/island/topo_preview.py` (TOPO-0) is unchanged in design: it packs the JSON and runs `terrain_cli maps --desc … --climate --caves 0`. It writes:
- the relief + biome sheet with marks, forest regions named in green, the wind arrow, a 1 km bar and the **featureless overlay in red** (§2.6), as in `2026-11-28-draft3-9km.jpg`;
- the featureless area and its largest patch;
- **the length tables of §3.2** from the trail legs and the area (route, detour and stop factors as flags);
- the ASCII maps;
- the **biome km² table of §2.3**;
- sight lines, the valley flood and the pond report.

It runs at n 2048 for shape (37 s, 7.8 m cells) and at n 4096 after G1 for the valley checks (about 3 min). Software only, no GL.

## 7. Build order (after the alpha ships, except TOPO-0)
- **TOPO-0 Preview tool** (1 day; may run before the alpha).
- **TOPO-1 C items:** `exact`, the `topo` block, **G1 grid 4096, G2 limits** (Sonnet 5.5 or Codex; 2 days).
  - Tracker test: all goldens unchanged; a 4096 island generates with the same hash three times; peak memory under 1 GB [S].
- **TOPO-2 `bar` and `dunes`** (2 days, as revision 1).
- **TOPO-3 Island pass 1** (data; 3 days, up from 2 for the size).
  - Targets: the biome table of §2.3 within its ranges; forest ≥ 16 km² and the largest group; cliff ≤ 12 %; **no featureless patch over 0.1 km²** (§2.6); the valley checks at n 4096; sight lines.
- **TOPO-4 Routes, sites, gates, travel** (data; 3 days).
  - Carved trails and giant routes; the hollows; the route factor measured by a bot (1.3 ± 0.2); one point of interest per 250 m of route (counting authored and placeholder markers) [S]; the §3.2 main path at 6-10 h with the measured factors.
- **TOPO-5 Freeze, bake and wire** (G3; 2 days): new goldens, the baked cache, `game_params("primigenia")` behind a setting.
- **TOPO-6 Godot at 16 km** (G4; 3 days): streaming, far LOD and the bench.
  - Tracker test: ≥ 60 fps average and p95 ≤ 20 ms at 1440p on the RTX in the valley, in the Ojal basin and on the volcano rim looking across the island (AL-5 spots plus two) [A172].
- **TOPO-7 Owner walk and editor tuning.**

About **17 agent-days** (revision 1: 10.5). G5 runs with the forest rounds.

## 8. Open questions for the owner (recommended default in bold)
1. Size: **about 8.3 × 8.5 km, 52 km² of land (the largest that keeps 100 % at about 20 h; about 70 % of BotW)**, or revision 2's 60 km² with 100 % at about 21.5 h?
2. Forest: **Ojal basin + the volcano's windward skirt + the SW woodland + woodland islands, about 17 km² (a third of the land, the largest biome group)**?
3. Grid: **n 4096 (keeps A197's 3.9 m cells), shipped baked**, or n 2048 (7.8 m, too coarse for the valley and the pass slot)?
4. Godot: **visual detail factor 2 on the high tier and 1 on the light tier; far ground beyond 4 km as one far mesh under the haze**?
5. Lore: the canon island is "3.6 km visible top" [F7] and A86 says "about 5 km". **Update F7 and A86 to an 8.5 km island (canon divided by 2.5 for heights stays)**?
6. Length model: **jog 6 m/s, route × 1.3, main-path detours × 1.5, stops 2 min per km, VISION's piece budgets: main path about 7.9 h (6-10 h band), 100 % about 20 h**; all factors re-measured in playtests?
7. New nests: **1.2-2.5 km from the last on this island** (A145; it was 400-700 m)?
8. Travel: **no fast-travel menu; nests, glide, Globo, river currents, slides and trails do it**?
9. Ridable giant: **the Coloso herd carries you after the ending (v1+)**, or earlier, as a late befriending reward?
10. Revision 1's questions 5-11 (moving dune, causeway, caves, TOPO-0 before the alpha, cliff share, the caldera, the crater floor) stand with their defaults.
11. The lowland: **five low ridge and hill chains, two gorges, buttes and outcrops, and woodland islands, with a featureless check (no open patch over 0.1 km² with under 25 m of relief)**?
