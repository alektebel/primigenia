# Island design: from the valley to the island (A241.2)

Draft 1, 2026-12-19, by the planner. **Owner answered the five questions on 2026-12-19 ("si a todo, empieza el paso 1"): recorded as A242; the recommended reading of every row in §5 and every question in §6 stands. Step ISL-A is done (A242, and the corrected lines in VISION, TERRAIN and the atlas).** Steps ISL-B onward are still not approved to build one by one. No island code before the alpha is out (A241.2). Tracker test: ISL-1 (owner reads this page and answers the five questions at the end).

**Finding that changes the task:** the island is already designed. `docs/plans/topography.md` rev 3 (shape, heights, regions, times), `docs/plans/world-atlas.md` rev 2 (sites, species, old ones, organs; A195, A204), `docs/plans/main-path.md` (A237) and the draft data `data/islands/primigenia.island.draft.json` (96 features, 30 marks, 23 regions, 14 trails) cover it. What is missing is not a map. It is (1) the documents disagree in nine places, (2) the engine cannot yet hold that island, and (3) nobody has said which piece comes first. This page does those three. It adds no new region and no new species.

Facts below come from a read-only survey of the repo on 2026-12-19; each has its source. I did not open the terrain code myself.

## 1. The island in one table (as already decided)
Round volcanic island, 8.3 km by 8.5 km, 52 km² of land, wet west and dry east, the valley in its centre with one pass 16 m wide (A200, A211, topography §2). The terrain is the same in every seed; the life varies (A204).

| Ring | Place | Apex species | What the player half-sees first |
|---|---|---|---|
| 0 | Valley (prologue, 20 min); meteor crater on its SE wall (the ending) | Garfio | crater rim, grey needle |
| 1 | East: pass gorge (3.4 km to the coast), desert edge, badlands | Vinagrón | volcano plume, the moving dune |
| 1 | South shore; SW woodland | none | the islet |
| 2 | Dune sea; canyon and tableland (Oklo site, the v1 legendary organ); Ojal basin (giant tree); NW headland; reef | Tragarenas, Hondero, Ojal, Atalaya, Arponera | canyon slit, Oklo glow, giant tree |
| 3 | Frost mesa; spine and storm peak; volcano; islet | Cierzo, Cegacima, Tizón, Sombra de la Marea | |

Only hard door: the pass, held by the old Coloso (pit, rocks or the Low step). After it nothing is required except 30 species understood and 5 of 10 family phrases (A204, A237). Main path about 7.9 h desert-first; everything about 20 h (topography §3).

## 2. Why the valley feels the way the owner said (notes of 2026-12-19)
- **"The mountains here are too wally."** The shipped valley is the grey box: a 1.6 km square with a 600 m island, and 46 of its 54 features are plateaus used as cliff buttresses 100 m high, with erosion switched off (`greybox.island.json`, `terrain_cache.gd:56-59`). They are walls because they were built as walls for a playability test (A177).
- **"We should be able to see the rest of the landscape."** There is no rest: beyond 600 m there is sea. The camera and the terrain detail levels already reach 3.8 km and 12 km (`island.gd:304`, `terrain_chunks.gd:27`), so a far island would be drawn if it existed.
- **"When I get outside the zone, a shot of the landscape like BotW."** Already planned as a 12 s camera rise at the pass (atlas §11, AT-9). It needs the island to exist first.
All three are answered by the same step: the valley stops being its own small island and becomes the centre of the real one.

## 3. What the engine cannot do yet (read from code and plans)
| Limit today | Where | What the island needs |
|---|---|---|
| 32 wild creatures in the whole world; the sim stops at 195 m from the centre | `world.h:12-18`, `stage_world.c:206` | creatures simulated only around the player, the rest stored (a moving bubble). **The largest piece of new core work.** |
| 12 species slots, 8 defined | `world.h:87-89` | about 35 core species (A204); A208 already says to lift the limit |
| Grid at most 2048: on a 16 km square a cell is 7.8 m, so the 16 m pass is two cells wide | `terrain.h:27`, topography §1.1 | finer ground near authored places (the planned "exact slot"), or 4096 (extrapolated 0.8 GB, 2.5 to 4.5 min to generate; not measured) |
| Rock above 275 m and snow above 365 m are fixed numbers | topography §1 | bands from the island's own height (summit 791 m) |
| No dunes, bars, headlands, spits or causeways | topography §1 | TOPO-1/2 features |
| Frame rate on the 16 km island never measured | topography §1.1 | measure before any content (target 60 fps, p95 20 ms) |
| Flora, nests and spawns are all placed by rule around one nest | `stage_setup.gd:434-475`, `paint_forest.gd` | placement by region and by site mark |

## 4. Proposed order of work (each step is one tracker test, playable or measurable by itself)
1. **ISL-A, papers agree (planner, no code, can start now).** Settle the nine contradictions of §5 in DESIGN.md and correct `VISION.md`, `TERRAIN.md` and the atlas line that still says the alpha ships valley and desert.
2. **ISL-B, the island exists and is measured (after the alpha).** Wire `primigenia.island.draft.json` as a world you can load and fly over, with nothing living in it. Numbers: generate time, memory, frame time on the owner's RTX at four fixed viewpoints. This is the go / no-go for grid 2048 versus finer slots.
3. **ISL-C, the valley sits inside the island.** The prologue plays the same, but the walls are the crater rim and eroded slopes, and from the pass the player sees the plume and the dune. Pass: the first-quest e2e and the six routes still pass; the owner says the walls no longer read as walls; the 12 s reveal shot plays once.
4. **ISL-D, the moving bubble.** Creatures live around the player anywhere on the island; the 32 cap and the 195 m bound go. Pass: a bot walks 3 km and meets creatures all the way with a fixed frame time; replays stay identical.
5. **ISL-E, the first place past the pass: the pass gorge and the desert edge, with Vinagrón** (A182.1 already names the desert as the first biome). One site, one apex species, about 60 min. Pass: a bot and the owner reach it, understand Vinagrón and come back.
6. Then one site at a time in ring order, each as its own test: badlands, south shore, canyon with the Oklo organ (v1's legendary), and so on.
v1 by VISION:25 is the prologue, the island, 2 or 3 old ones and one legendary organ, about 3 to 5 h: that is steps 1 to 6 with the canyon included.

## 5. Contradictions to settle (my recommended reading first)
| # | Documents disagree on | Recommend |
|---|---|---|
| 1 | Island size: 3.6 km (F7), 5 km (A86, A197), 8.3 by 8.5 km (A200, A211) | 8.3 by 8.5 km; it is the latest and the owner asked for it ("map is too small") |
| 2 | Valley at the east (F8, F18) or at the centre (A197) | centre |
| 3 | Crater rim 10 m (F22) or 90 to 105 m (topography) | 90 to 105 m; it is the valley's SE wall |
| 4 | "Hand-drawn home island" (VISION:33, atlas §9, A163) though A211 dropped it | authored as data features, not drawn; fix the two lines |
| 5 | Who guards the lasing crystal: a giant (A88.6) or Hondero Mayor (atlas) | Hondero Mayor |
| 6 | 11 giants, about 10 old ones, or 6 to 8 per seed | 10 candidates, 6 to 8 per seed, Coloso always (A204); "11" counts the Ojal swarm and the whale |
| 7 | New nest every 400 to 700 m (A158) or 1.2 to 2.5 km (topography Q7) | owner's call, see question 3 |
| 8 | The pass faces north in the shipped valley (mark at 5, -174) and east in the island draft (174, 5) | owner's call, see question 2 |
| 9 | Biome time 45 to 75 min (VISION) or 40 + 22 (atlas) | 40 + 22 (about 62 min); inside VISION's range |

## 6. Questions for the owner
1. **Is the order of §4 right, with the desert edge as the first place past the pass?** (Recommended: yes.)
2. **The pass direction.** Turn the valley so its pass faces east like the island plan (recommended: the island's sight lines, wind and gorge are all drawn that way; cost: the prologue's tests are rerun), or turn the island plan to match the valley's north pass?
3. **Distance between nests on the island:** 400 to 700 m or 1.2 to 2.5 km? (Recommended: 1.2 to 2.5 km on the island, because at 6 m/s that is 3 to 7 minutes of travel, and 400 to 700 m in the valley only.)
4. **May step ISL-A start now** (documents only)?
5. **Do you still want the island terrain identical in every seed, with only the life changing** (A204)? Everything above assumes yes.

## 7. Owner notes of 2026-12-19, recorded, not decided
### 7.1 The valley's mountains read as walls (note 153932)
Not fixed for the alpha as things stand: the cure in §4 (ISL-C, the valley inside the island) comes after it. Options put to the owner: (1) leave it for ISL-C; (2) a short trial on the shipped valley: erosion on, the buttresses most visible from the nest replaced by slopes with a foot, before and after stills from the note's viewpoints, the owner decides whether to go on (my recommendation; estimate 1 to 2 agent-days, not measured; every prologue test reruns because erosion can move ground under nests and routes); (3) bring ISL-B and ISL-C before the alpha (weeks). Owner: "anota". No trial launched.

### 7.2 A ring of mountains after the valley that only claws can climb (owner idea)
Owner: "podriamos hacer tambien que despues del valle estes dentro de un circulo de montañas que solo puedas escapar consiguiendo la parte de garras de otra criatura que te de el agarre suficiente para trepar (algo como pendiente +70%".
What it is: past the valley the player is inside a second ring; its slopes are steeper than a body without claws can hold (about 70 % and up); the claws part, taken from another creature, gives the grip to climb out.
What already exists that it can use: slope grip as a body trait and wildlife fall state (A59, snapshot 13); parts won from creatures by fighting, befriending or bones (G37, A25).
Where it meets earlier decisions (to settle before any build):
- "The pass is the only hard door; after it nothing is required except 30 species and 5 phrases" (A204, A237). A claws-only ring is a second hard door.
- "Each site has a soft gate with at least 2 keys, at least one of them not an organ" (atlas §3). One part as the only key breaks it.
- "The island must not feel like a clearing ringed by mountains" (A83), and note 7.1 above: a second ring is one more wall around the player.
Planner's proposal, not decided: keep the idea, change where it sits. (a) Make it the valley's own way out instead of a new ring: the crater rim is climbable with claws (slopes of 70 % and more need the part), so the pass now has two keys, the old Coloso or the climb, and the player who climbs comes out high on the rim with the whole island below (the reveal shot). (b) Then use "this slope needs this much grip" as the island's general soft gate: mesas, the frost mesa, the spine, each with a second way round. That keeps the fantasy (I took its claws and now I can go where I could not) without a second wall. Needs: which species carries the claws in the valley (Garfio is the apex there), the exact slope a clawless body holds and a clawed one holds (numbers with a test), and a climbing motion (movement references: Muybridge and papers only, A217).

## 8. The caldera: the centre of the island redrawn (A245, owner 2026-12-19/20)
Owner: "realmente es un volcan apagado bastante grande, y sales del volcan no?"; "sera primero crater, apartar al gigante, y luego volcan y salir trepando"; to the sequence below: "si, registra la caldera y redibuja el centro de la isla". This replaces §7.2 and the one-door reading of §1. It is a design on paper: the draft data file is not changed yet (its 96 feature slots are full, 40 of them the valley's buttresses; see 8.7). Coordinates are metres, x east and y south, as in topography rev 3.

### 8.1 The sequence the player lives
1. **The crater** (today's valley, unchanged in size: floor radius 175 m). It is the meteor crater: the meteor fell inside the old volcano. Prologue, 20 min.
2. **The giant.** The old Coloso stands in the crater's only gap, 16 m wide, facing east. Keys as decided: pit, rocks, the Low step (A204).
3. **The caldera.** Outside the crater the player is on the floor of a much older, dead volcano, about 2 km across, walled all round. About 40 to 60 min. New species, and the first part that changes where the body can go.
4. **The way out.** Three keys (8.4). The climb tops out on the rim with the island below: the reveal shot (12 s, atlas §11).
5. **The island**, with no further required door. 6. **The ending**: home, in the crater where the player hatched.

### 8.2 Shape (a somma: an old caldera with a young cone on its flank, as at Somma-Vesuvius and Las Cañadas-Teide)
| Piece | Where | Numbers (starting values) |
|---|---|---|
| Caldera rim | ellipse centred (250, 50), 1,000 m east-west radius, 900 m north-south | crest 260 to 340 m, highest on the north; floor 85 to 125 m, so 150 to 230 m of wall. Floor area about 2.8 km², about 30 times the crater's |
| The crater (valley) | (0, 0), west of the caldera's centre | as today; its outer wall stands 40 to 50 m over the caldera floor, so from the caldera it is a low ring, not a mountain |
| West side | x about -750 | here the old rim is buried under the young volcano's lava and scree (the volcano's base already reaches x -250 in topography §2.4). No wall to climb: loose scree and old flows, the hard way |
| The plug (was the "grey needle") | (770, 5) | now inside the caldera: the dead volcano's neck, about 90 m tall. Seen from the crater's gap behind the Coloso: the first thing half-seen (A154) |
| Caldera lake | about (650, 450), 250 by 150 m | fed by the crater's spillway stream and the rain; shallow |
| The falls | east rim at about (1240, 320) | the lake's outlet: a slot 6 m wide cut through the rim, then a 60 m drop into a plunge pool at the head of the pass gorge. The gorge to the east coast stays as planned; it now starts here |
| Fumarole flat | about (-350, 350), under the western scree | warm ground, steam, mud pots. Warm at night |
| Lava tube | mouth about (300, -550), under the north wall | a cave; one of the "lava-tube caves, any ring" of the atlas |
| Windows in the rim | east notch above the falls; south-west notch at about (-300, 800) | two V notches hanging 80 to 100 m over the floor: through the east one the dune sea, through the south-west one the young volcano's plume. Seen, not walked |
Relief inside (so it is not a bowl): the plug, two old lava ridges 25 to 40 m high running from the west scree toward the lake, the crater's outer ring, a wooded hollow on the wet west side and scrub on the east in the rim's rain shadow.

### 8.3 The wall and the grip numbers
The owner's figure was "about 70 %". **In the game's own numbers that would not stop anybody:** 70 % is 35 degrees, and a plain body already holds 51.6 degrees; claws add 10 (A66). So the gate has to sit between the two: **the wall has a continuous band of 54 to 60 degrees (about 140 to 170 %), at least 60 m high, all round the caldera except the western scree.** A plain body slides off it (A59, with the visible slip of A117); a body with claws (61.6 degrees) holds. Above and below the band the wall is ordinary steep ground or cliff. Three climbing lines are less sheer than the rest and marked by rib-like buttresses: north (tops out facing the uplands and the frost mesa), east (beside the falls, facing the desert and dunes), south (facing the sea and the islet). Which one the player takes chooses their first view and their first region. Check when built: a plain-body bot cannot leave by any path; a clawed bot leaves by each of the three lines.

### 8.4 The three keys (the rule of two keys, one not an organ, kept: atlas §3)
| Key | Kind | How |
|---|---|---|
| **Claws** | a part | from the wall-climbing species (8.5), got the three usual ways: beat it, befriend it, or find the bones of a fallen one at the foot of the wall (G37, A25). Then climb any of the three lines |
| **The falls** | nerve and health | ride the outlet over the 60 m drop into the pool. One way: you arrive hurt and cannot come back up without claws. Health needed to survive is shown before the jump |
| **A climbing friend** | a phrase | a befriended climber carries the player up a line when called with its motif |
So the fantasy the owner asked for is the main road (take another creature's claws and go where you could not), and nobody is stuck behind one part.

### 8.5 Who lives in the caldera
| Species | State today | Role here |
|---|---|---|
| **Saltarroca** (rock jumper) | planned, not in the sim | lives on the walls; the player watches it go where they slide off. **Carries the claws.** One new species to build |
| Acechalunas | defined in the core, used only on the old island | night ambusher at the lava tube's mouth |
| Babosa | defined in the core, used only on the old island | dusk digger on the fumarole flat; a prey and a grazer for the pack |
| Rondo, Zanco, Garfio, Espinodo | in the alpha | stay in the crater; a few grazers wander out once the gap is open |
Two of the three caldera species already exist in the core, so the caldera needs one new species, not a roster.

### 8.6 What moves on the map and which decisions change
- **The separate meteor crater at (180, 480) goes.** The crater is the valley itself; the ending is sung at home (changes atlas §7's "the crater by the valley" and A242.3: the rim that mattered there is now the valley's own wall).
- **The five shards** start in the crater and their ray leaves through the east notch; shard 1 moves from (650, 742) to the caldera floor near the plug.
- **Herd ridge** (1.1 to 1.4 km north of the valley) would sit on the north rim: it moves out to 1.6 to 1.9 km, or is dropped; the rim does its job as the skyline.
- **Knoll chain**: its middle third is now caldera floor relief (the lava ridges).
- **Plain gorge** (west of the valley): runs in the trough between the old rim and the young cone.
- **Desert edge (1300, 300), butte (1395, -605), rock arch (1580, 232)** stay: they are just outside the east rim, which is what the east climb looks down on.
- **Cliff share** was already 16 % of land against a target of 12 %; the rim adds about 1 km². To recount when drawn.
- **Two required doors instead of one** (changes A204 and A237's "the pass is the one hard door"): both are in the first 80 minutes; after the rim nothing is required except the ending's counts.
- **First place after the prologue is the caldera**, not the desert edge (changes A182.1 and A242.10's step ISL-E). The desert becomes the first region for those who climb out east.
- **The alpha is not affected**: it is the crater alone.

### 8.7 Order of work, revised (replaces §4 steps 3 to 5; nothing built before the alpha)
ISL-B island loads empty and is measured, as before. **ISL-C the crater inside the caldera**: the valley's 40 buttress features are replaced by one eroded ring (this also frees feature slots and is the cure for "the mountains are too wally"), the caldera rim, plug, lake and falls are added; the prologue plays the same; from the gap the plug is seen. ISL-D creatures around the player anywhere. **ISL-E the caldera as a place**: Saltarroca and its claws, Acechalunas and Babosa placed, the three keys, the reveal shot. ISL-F onward: one region at a time, starting with whichever side the rim opens to.

### 8.8 Open with the owner
1. The wall at 54 to 60 degrees instead of "70 %" (8.3): right reading?
2. The falls as a one-way second key: wanted, or should claws and the carrying friend be the only ways?
3. Saltarroca as the claws carrier, or Garfio (whose name already means hook) moved out of the crater to the caldera?
4. Caldera 2 km across and 40 to 60 min: the right size for "bastante grande"?
