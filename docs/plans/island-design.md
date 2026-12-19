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
