# World atlas: the island, its sites, its giants and the Low Song (Opus, 2026-11-28)

Status: **plan, 2026-11-28. Nothing here is approved to build.** Opus planner, no code. Queue: `docs/briefs/atlas-queue.md`.
Pillars: **4** (exploration pulls you), **2** (creatures that need a strategy), **1** (befriend or kill), **6** (your body), **7** (real biology, bent).
**Alpha first:** nothing here blocks the alpha (A177, A178). The alpha ships the valley and the desert as `docs/plans/alpha.md` says; the atlas adds to the island after it ships.

Owner, 2026-11-28: "I want the game to feel a little like botw, such that you can spend time and explore, you are not forced to explore, but you can have fun improving your creature in order to deal with the next level"; then "start the atlas for the world building and propose something interesting".

How to read numbers: **[F..]** a planet fact (`lore/worlds/primigenia.json`), **[A..]** an owner decision, **[S]** a starting value checked by the test named in the brief, **[V]** from VISION's budgets. Creature names marked *working* are placeholders; the lore council proposes names and the owner sets canon.

## 1. The hook: the Low Song
Primigenia's air is so thick that low notes carry 1.6-2 times farther on still, foggy dawns [F4]. So **the giants are the island's voices.** Each one is an old, scarred animal, the last of a line that grew huge on the island [F27, A88], and every dawn they call. You learn to find them **by ear**, as a sound on the horizon, not as a marker on a map. Each giant also carries **one phrase of the Low Song**, which the island's life has kept since the second capsule fell into the meteor crater 12,000 years ago [F22]. Beat a giant, befriend it, or answer its call well enough, and your creature learns that phrase: a new piece of your song (A192) that **does something in the world**: it calls the balloon down to carry you, draws the worm where you want it, makes fliers show you the land. Your voice grows from 3 notes into one the whole island answers. At the end you go home to the crater by the valley where you hatched, sing what you have learned, and **every species you befriended comes**. The first herd gathers around you. That is why the creature stage ends: you are no longer one animal with a pack, you are the voice a herd follows (the Band stage, A1).

Why it fits: song is already the befriend verb (A192); dense air is already canon [F4]; giants are already one per biome (A88); the crater is already the stage's mystery [F22]. The hook ties existing pieces together rather than adding a system on top of them.

## 2. Map sketch
North up, about 5 km across [A86]. The westerlies make the west wet and the east dry [F18]. **[n]** = difficulty ring, counted in travel from the valley. Inside a ring there is no fixed order: every ring has 2-4 ways in.

```
                                   N
                  _.-~~~~~~~~~~~~~~~~~~~~~~~~~~-._
             _.-'   TUNDRA [3]          FROST MESA [3]'-._
          .-'    erratic ring, hot spring   (Cierzo)       '-.
        .'   CLIFFS [2]          ^^                            '.
       /   NW coast, gales        ^^  STORM PEAK [3]   CANYON [2] \
      /    Atalaya on the          ^^ (Cegacima Madre)  (Hondero,   \
     |     headland at dusk         ^^  SPINE             Oklo site)  |
     |                               ^^                BADLANDS [1]   |
     |  TALL-TREE FOREST [2]          /\                              |
     |  (Ojal, giant tree      [1]   /  \   >> pass >>  DESERT [1]    |
     |   at the spring)  forest     / ** \   VALLEY [0]   DUNE SEA [2]|
     |                   edge      VOLCANO   meadow, nest  (the worm) |
  W   \   wet, windward   ==>      (Tizon)[3]  * meteor crater   dry  /  E
  ==>  \                                         (the ending)        /
        '.    SOUTH SHORE [1]      REEF / shallows [2]           .'
          '-._        ~~ causeway at spring low tide ~~       _.-'
              '-.     ISLET [3]  (the Coloso herd)        .-'
                 '-~~~~~~~~~~~~ reef drop-off ~~~~~~~~~~~-'
                          TRENCH [4, after v1, gills]

  Sky, any ring: GLOBO, the balloon giant, drifts a loop on the evening wind.
```

- **Ring 0:** the closed valley, the prologue (A167).
- **Ring 1:** the places you can reach with the starter body: desert edge, badlands, south shore, forest edge.
- **Ring 2:** each place costs a little to enter (heat, gales, canopy, breath): dune sea, canyon, tall-tree forest, cliffs, reef.
- **Ring 3:** places you can enter early but where you will suffer: frost mesa, tundra, storm peak, volcano, islet.
- **Ring 4:** the trench, after v1 (W7, A182 (10)).

The meteor crater sits by the valley [W10, F22]. The 5 shards lie along its bent ejecta ray, which crosses rings 1-3 and leads the eye outward and back home.

## 3. Sites
One site per biome. A site has a landmark you see from far away, an important place in a hollow (A154), an apex or giant, a reward organ, and a **soft gate**. A soft gate never blocks you. It drains you, and the right organ, ally or skill makes the drain go away. Every gate has **at least two keys, and one of them is not an organ** (skill, timing or patience), so no single part ever locks the island.

**Tier** is the intended fight feel (A194): easy / fair / hard-techy / must-flee. **Budget** is play minutes [V: biome 45-75, giant 15-30, legendary organ 15-40]. ★ = legendary organ (A87). Every soft gate runs on one exposure meter (§5.2).

| # | Site (biome) | Landmark seen from afar | Apex / giant | Reward organs | Soft gate (keys) | Tier | Budget min |
|---|---|---|---|---|---|---|---|
| 0 | **Valley** (meadow) | crater rim; the grey needle over the pass | Garfio; **Coloso at the pass** (giant) | +50 DNA, carcass (A170); phrase *Low step* | closed valley, the pass (pit or rocks, A167) | Coloso straight: must-flee; in the pit: hard | 20 (prologue) |
| 1 | **Desert and badlands** (past the pass, alpha biome) | the sand plume of the moving dune; a rock arch | **Vinagrón** *working* (acid sprayer) | water sac (from Odrero); acid spray; tun cyst ★ (badlands) | day heat and thirst (water sac; travel at dusk or dawn; shade under arches) | Vinagrón fair with siblings, hard alone | 60 + ★ 20 |
| 2a | **Dune sea** (desert) | the dune that moves; sand plumes | **Tragarenas** *working* (giant worm, A126/A128) | tremor feet; phrase *Drum* | the worm hunts by vibration (tremor feet; glide; patient stop-go crossing, A128) | must-flee (the named exception, A186) | 15-30 |
| 2b | **Canyon** (badlands) | the dark slit of the canyon mouth; stone towers | **Hondero** *working* (thrower, A104); **Hondero Mayor** (giant, guards the Oklo site, A88 (6)) | sling arm; **lasing crystal ★ (v1)**; hypnotic display ★ (night); infrasound song ★ (echo gorge) | no drain: an open floor under thrown stones (cover; night; glide to the rim) | Hondero hard; Mayor hard | 60 + 25 + ★ 30 |
| 3 | **Tall-tree forest** (jungle, windward) | emergent giants above the canopy; the giant tree at the spring; the dusk rattle | **Ojal** (A176/A183); **Ojal swarm** (dusk boss); Cazanoche (night); **Aguijón** *working* (stinger) | grip arms (brachiate); venom sting; symbiotic swarm ★ | dark, slow floor under canopy drops (go up with grip arms; a sentinel; daytime) | Ojal fair; swarm hard; Aguijón fair | 75 + 25 + ★ 30 |
| 4 | **Cliffs** (NW coast) | a sea stack with a hole; **Atalaya's silhouette on the headland at dusk**; a waterfall into the sea | **Atalaya** *working* (cliff giant); Aceitera *working* (oil seabird); Alariz | anchor hooves; oil gland (A89); glide membrane | gales [F19] push light bodies off ledges, holding on drains stamina (weight; anchor hooves; glide turns the gale into lift) | Atalaya hard; Aceitera easy | 45 + 20 |
| 5 | **Frost mesa and tundra** (north) | a white cap above the orange strata; the erratic ring; hot-spring steam | **Cierzo** *working* (ice organs); **Cierzo Blanco** (giant) | wool-fat layer (from Lanudo); cryo gland (A85); glacier heart ★ | cold burns energy, at night it bites health (wool-fat; cryo gland; hot springs as rest stops) | Cierzo hard; Blanco hard | 60 + 25 + ★ 30 |
| 6 | **Spine and storm peak** (mountain) | the leaning spire by the notch pass; lightning on the peak at evening [F8] | Cegacima (diver); **Cegacima Madre** (giant) | dark hide (UV); storm capacitor ★ | UV above about 1,500 m [F14: 1.4× at 2,000 m] and gales (dark hide or shell; travel under cloud; overhang shelters) | Cegacima fair; Madre hard | 45 + 20 + ★ 25 |
| 7 | **Volcano** | the plume, seen from the whole island; lava glow at night | **Tizón** *working* (fire organs); **Tizón Viejo** (giant); El Resoplido, Sosa | heat pads (from El Resoplido); kaolin gut (from Sosa); fire gland; magma gland ★ | heat, plus sulphur gas by the vents (heat pads; kaolin gut; frost armour from the cryo gland) | Tizón hard; Viejo hard | 60 + 25 + ★ 30 |
| 8 | **Reef, south shore and islet** (Caribbean sea) | the dark drop-off line; the islet; the causeway at spring low tide [F13]; the drowned sea arch | Sombra de la Marea; **Arponera** *working* (harpoon stinger); **Gran Sombra** (giant); the Coloso herd (islet, peaceful) | fins; sonar (A133); regeneration core ★ (drowned-arch cave) | breath, plus turbid water: under 10 m of visibility [F20] (fins; sonar; the tide causeway; an ice bridge, A85) | Sombra fair; Arponera hard without sonar; Gran Sombra hard | 75 + 25 + ★ 30 |
| 9 | **Trench** (after v1) | a glow field below the drop-off; a whale-fall skeleton | to be designed; the whale (easter egg, A132) | gills (W7) | pressure and dark | n/a | after v1 |
| S | **Sky** (any ring) | **Globo**, the balloon, crossing the skyline every evening | **Globo** *working* (giant flyer, A131/A132) | phrase *Hail* (it carries you) | none: it lifts what weighs less than its limit (A133) | must-flee early (it takes a packmate), hard later | 15-20 |
| E | **Meteor crater** (by the valley) | the rim, seen from the nest from the first minute | none | the Low Song sung whole: the herd gathers | none | easy (a gathering) | 15 |

Mimic skin ★ (befriend 5 species) has no site: it can be earned anywhere.
**Totals [C]:** biomes 480 min, giants about 210, legendaries about 270 (the three with no budget in the table at about 25 each), prologue and ending 35, which comes to about 16.6 h. Secrets and fossils fill the rest of VISION's 20 h. **Main path (about 6 h):** prologue 20, then 4 sites in any order at about 55 min each, their 4 giants at about 22 each, one legendary at 30 and the ending at 15, which comes to about 6.2 h [C].

## 4. Creature roster
**Status:** *sim* = a species row in C today; *lore* = a lore draft on `primigenia`; *new* = proposed here, goes to the lore council.
**Matrix role** = the fight-matrix axis in `loop-lab.md` §12.1. Each new creature **replaces its stand-in** (`si_` id) when it is built. New matrix roles are marked +.

### 4.1 The owner's list
| Creature | Status | Site | Role in the world | Tier | Matrix role | Real basis (A91) |
|---|---|---|---|---|---|---|
| **Ojal**, single | lore (A176, A183) | forest | canopy hunter; drops on you; anchored while it feeds (a strike window) | fair | Ojal (swarm ambusher) | gibbon brachiation, octopus reach, digestion outside the body |
| **Ojal swarm** | lore (A183) | giant tree, dusk | swarm boss: a dozen shells ricochet between trunks | hard | Ojal, pack v pack | mobbing; spider-wasp group hunts are a stretch |
| **Atalaya**, cliff giant | new | cliffs headland | old stilt-legged giant of the Zanco line (×4); its stomp-dance brings down andesite ledges [F9]; it stands at dusk, a living landmark | hard | giant | giraffe and okapi necks; island gigantism [F27] |
| **Globo**, giant flyer | new (A131, A132, A133) | sky | gas-bag giant on a fixed wind loop; long tentacles lift anything under its weight limit; it can carry you | must-flee → hard | + diver | siphonophore float and tentacles; lift in 1.6 bar air [F4]; giant, so stretch allowed |
| **Tizón**, fire organs | new | volcano | sprays hot chemical jets; with an oil gland it shows the flamethrower recipe (A90) | hard | spitter (cone) | bombardier beetle (spray near 100 °C); fulmar oil (A89) |
| **Cierzo**, ice organs | new | frost mesa | cryo gland: ice spike, frost breath, ice bridge (A85) | hard | spitter (slow) | antifreeze proteins (Arctic fish); endothermic gland = stretch |
| **Vinagrón**, acid | new | desert | kiter: sprays acid, then runs, stops, turns and sprays again (A165) | fair / hard alone | spitter (replaces the kiter + spit stand-in) | vinegaroon (whip scorpion, acetic-acid spray) |
| **Aguijón**, stinger ("pointy stuff") | new | forest floor | waits under the leaf litter; a stinging tail delivers Venom I-III (A124) | fair | + poisoner | scorpion, giant centipede |
| **Arponera**, sea stinger | new | reef | fires a venom harpoon at whatever moves in the murk | hard without sonar | + poisoner | cone snail |
| **Hondero**, thrower | new (A104) | canyon rim | slings stones from long arms; you reach it through cover | hard | thrower (replaces the Espinodo-lob stand-in) | chimp and Egyptian-vulture stone throwing; octopus whip (A122) |
| **Tragarenas**, giant worm | new (A126, A128, A130) | dune sea | hunts by vibration; swallows whole; you are not meant to kill it; a young one can be befriended | must-flee | giant (swallow) | sandfish and mole-rat tremor sense; scale = stretch |
| **Underwater arc** | new (read as the drowned sea arch; Q7) | reef | a chain of 3 underwater places: reef, arch, cave; Gran Sombra guards the regeneration core | hard | giant (water) | ambush rays and moray-like lunges |

### 4.2 Giants (about 11, VISION)
Coloso (pass), Tragarenas, Ojal swarm, Atalaya, Globo, Hondero Mayor, Cierzo Blanco, Cegacima Madre, Tizón Viejo, Gran Sombra, and the whale (easter egg, befriend only). The old ones (Mayor, Blanco, Madre, Viejo) are giant forms of the site's apex (A88 (1)). Each one has a **route and a time**, so it is a moving landmark (§6).

### 4.3 Already on the island (sim or lore)
| Creature | Status | Site | Tier | Matrix role |
|---|---|---|---|---|
| Rondo, Zanco | sim | valley, spine | easy | support (Rondo spit) |
| Espinodo, raiders | sim | valley, spine | easy (scout) / fair | melee, defender stand-in |
| Garfio | sim | valley | hard alone, fair with a friend (A188) | melee |
| Acechalunas | sim | night, all rings | fair at night | ambusher |
| Babosa, Brujula, Corona | sim | forest floor, shore, caves | easy | defender |
| Merodeador | lore | forest, caves | fair | melee (ambush) |
| Cazanoche | lore | forest at night | hard | melee (apex) |
| Cegacima | lore | spine | fair | + diver |
| Sombra de la Marea | lore | reef | fair | melee (water) |
| Coloso (herd) | lore | islet | easy, peaceful | n/a |
| El Resoplido, Sosa | lore | volcano | easy | support, poisoner |
| Alula, Alariz | lore | forest, cliffs | easy | flier |
| Ecolumbre, Ciegotela, Albinos, Cascarudo | lore | lava-tube caves | easy | ambient |
| and about 20 small species | lore | per food web | ambient | n/a |

### 4.4 What the food web needs
The web (`lore/foodweb/primigenia.json`) has habitats meadow, forest, shore, shallows, caves, spring, highlands and vents. **Desert, canyon, tundra, cliffs and sky are missing.** Each new habitat needs a producer, a grazer, a predator and a decomposer, so the apex has something to eat and something to fight over. Proposed (all *new*, lore council):

| Habitat | Producer (flora) | Grazer | Predator | Decomposer |
|---|---|---|---|---|
| desert / badlands | succulents D1/D2 (painted-world §3.1) | **Odrero** (stores water; its part is the water sac) | Vinagrón; **Trampero** (antlion pit, the trap-digger note in A137) | Pelotero (extend its habitats) |
| canyon | cliff shrubs, lichen | **Saltarroca** (rock-hopper) | Hondero | Alariz (extend) |
| tundra / frost mesa | tussock, lichen | **Lanudo** (wool and fat; its part is the wool-fat layer), Zanco (extend) | Cierzo | Gusano Ceniza (extend) |
| cliffs | salt grass | Zanco (extend) | **Aceitera** (oil-vomit seabird, A89) | Garra marea (extend) |
| sky | air plankton | n/a | Globo (eats what it lifts and drops) | Alariz (eats the drops) |

`python3 tools/lore/foodweb.py check` must stay at 0 errors after the batch (AT-2).

## 5. Organs: the web and the exposure meter
### 5.1 Which organ opens which place
Each normal organ comes from one creature (a kill drop, an ally's signature part, or a carcass, A25), **opens at least one place**, and **helps against at least one apex somewhere else**. That makes the crossovers: what you take from the north helps you in the south.

| Organ | From (site, creature) | Opens | Helps against | Real basis |
|---|---|---|---|---|
| water sac | desert, Odrero | desert by day | Vinagrón (you can chase in the heat) | camel, thorny devil |
| tremor feet | dune sea, Tragarenas young or Trampero | the dune sea (feel the worm coming); buried caches | Tragarenas, Trampero, Aguijón (hears its step) | sand-swimming lizards, elephant feet |
| grip arms | forest, Ojal | the canopy road; cliff faces | Atalaya (climb behind it), Ojal (fight in its own trees) | gibbon, octopus |
| glide membrane | cliffs, Alariz | turns cliff gales into lift; crosses the canyon and the dune sea (A128: wings) | Hondero (dive on the rim), Globo | colugo, flying squirrel |
| anchor hooves | cliffs, Atalaya | gale-proof on cliffs and the storm peak | Globo (too heavy to lift), knockback giants | mountain goat |
| oil gland | cliffs, Aceitera | an oiled gorge as a fire trap | Hondero Mayor (lure it into a lit gorge, A89), Ojal swarm | fulmar (A89) |
| wool-fat layer | tundra, Lanudo | tundra by day | Cierzo (cold slows you less) | musk ox |
| cryo gland | frost mesa, Cierzo | ice bridge to the islet (A85 (5)); frost armour gives a short stay in the volcano's heat | Tizón (fire and ice cancel), Gran Sombra (freeze the surface) | Arctic-fish antifreeze; the gland itself is a stretch (A85) |
| fire gland | volcano, Tizón | melts the ice wall of the glacier-heart cave; burns the webs of the canopy nests | Cierzo, Ojal swarm, Cierzo Blanco | bombardier beetle |
| heat pads | volcano, El Resoplido | the volcano slopes | Tizón (stand your ground in its heat) | fire-adapted beetles |
| kaolin gut | volcano, Sosa | the vent gas | Aguijón and Arponera Venom I | clay-eating parrots |
| dark hide | spine, Cegacima | above 1,500 m (UV) | Cegacima Madre (no glare penalty) | melanin, alpine animals |
| photophore | caves, Ecolumbre (normal organ, A87) | lava tubes, the forest floor at night | Acechalunas (blinds it) | firefly squid |
| sonar | reef, Sifón line (A133) | turbid reef, the drowned arch | Arponera, Gran Sombra, Merodeador in fog | dolphins |
| fins | reef | the shallows | Sombra de la Marea | n/a |
| acid spray | desert, Vinagrón | etches the soft rock seal of a buried cache | armoured foes (Brujula giant), Ojal shell pores | vinegaroon |
| venom sting | forest, Aguijón | none (a weapon) | giants (damage over time ignores armour, A124) | scorpion |
| sling arm | canyon, Hondero | knocks fruit and Ojal out of trees | giants (artillery, the fourth way, A104), Globo (cut a tentacle) | chimp |
| gills | trench (after v1) | the trench | n/a | n/a |

**Legendary organs (A87, one carried at a time, high upkeep):** lasing crystal (canyon Oklo site, **v1**), tun cyst (badlands), hypnotic display (canyon at night), infrasound song (canyon echo gorge: the deep lane and two-note chords, `loop-lab.md` §4.1), symbiotic swarm (forest belt), glacier heart (frost mesa summit), storm capacitor (storm peak), magma gland (volcano), regeneration core (drowned-arch cave), mimic skin (befriend 5 species). **Rule: no legendary is ever needed to reach a place.** They are power you choose, never keys, so swapping one never locks you out.

### 5.2 One exposure meter for every soft gate
Rather than one rule per biome, the C core gets **one exposure meter** with five stressors: **heat, cold, thirst, UV and gale**. The biome and the hour set the stressor; organs, shade, water, time of day and rest stops resist it.
- Drain order: stamina regeneration slows, then energy burns faster, then health ticks. From full health it never kills in under 90 s [S, AT-4]. You always have time to turn back.
- Shown **on the body**, not as a new bar: frost on the skin, panting, a heat shimmer, squinting in the UV, a wind-braced crouch. Plus one small icon when it starts to bite health.
- The volcano's heat is a mechanic, and A173 says the volcano is a look only for now. So **the volcano's gate waits until the owner lifts A173** (Q4). The other four stressors do not touch A173.

### 5.3 Organs that change how you see and travel, not just your numbers
- **Tremor feet:** stand still and the ground shows ripples where things move, the worm included (the senses plan's tremor sense, one sense in focus at a time).
- **Sonar:** in the murk a ping draws the reef in pale lines for 2 s [S].
- **Glide:** the cliff gale that pushed you off now lifts you; the canyon becomes a shortcut.
- **Grip arms:** the forest gets a second floor; you travel the canopy like Ojal.
- **Cryo gland:** you make your own bridge to the islet.
- **Phrases (§6):** *Echo* shows hollows, *Wind call* shows the land from above, *Hail* gives you a ride.

## 6. The Low Song and the living landmarks
Each giant has a **dawn call**. Low sound comes from its direction across the island (the audio plan's voice synth; a C event with the giant's position). It also has **a route and a time**, so it is seen moving, not standing in a boss room. You learn its phrase in one of three ways, so befriending and killing pay the same (pillar 1):
1. **beat it**: its last call teaches you the phrase;
2. **answer its dawn call**: a hard song duel at its site, with no fight;
3. **befriend it**: the late, high-tier duel (A88 (5)).

| Giant | Where and when you see it | Phrase | What the phrase does [S, all] |
|---|---|---|---|
| Coloso | stands at the pass; its exiled herd lives on the islet | *Low step* | grazers within 30 m follow you (the lure motif, LL-5) |
| Tragarenas | its dune moves a little each day; sand plumes at dusk | *Drum* | the worm comes to your drumming: lure it onto your enemies (A88 (2)) |
| Ojal swarm | gathers in the giant tree at dusk (A183) | *Rattle* | every hidden Ojal within 30 m shows itself |
| Atalaya | grazes the cliff top by day; stands on the headland at dusk | *Alarm* | sentinel warning range +50 %; wild herds near you warn you too |
| Globo | a clockwise loop on the evening wind | *Hail* | it comes down and carries you along its loop if you weigh less than its limit (A133) |
| Hondero Mayor | heard before it is seen: boulders crack in the canyon | *Echo* | for 5 s, hollows, caves and caches within 60 m show |
| Cierzo Blanco | on the mesa rim at dawn | *Hush* | the calm motif works on predators your own size |
| Cegacima Madre | circles the storm peak before each evening storm | *Wind call* | fliers circle you and show the land around (perch view anywhere, A154: land, not contents) |
| Tizón Viejo | its glow walks the old lava flow at night | *Ember* | creatures smaller than you back off (intimidate, A82) |
| Gran Sombra | crosses the causeway at spring low tide | *Tide* | sea creatures within 20 m ignore you for 10 s |
| the whale (secret) | far offshore, a "rock" that breathes | *Harmony* | your pack sings with you: two voices, chords |

**Calendar:** the moon's spring-tide cycle [F6, F13: every 14.9 days] is squeezed to **every 4 in-game days** [S], and the evening storms follow the day [F8]. Giants therefore keep a rhythm you can learn and plan around ("Gran Sombra crosses tomorrow at low tide"). That gives you BotW's "I'll come back when..." without a quest log.
**Raids (A88 (4)):** a giant whose phrase you lack sometimes walks past your nest on its route. That is the reminder that it is still out there.

## 7. Progression: from hatching to ready for the herd
| Time (main path) | Where | You are | Pack (A185, A186) | Fights (A194 mix) |
|---|---|---|---|---|
| 0:00-0:20 | valley | legs and a mouth, 3 notes | 3 siblings | early: 45/35/15/5 |
| 0:20-1:30 | ring 1 | first new organs (water sac, fins or grip arms); first evolution and resettling (A145) | 3-4 | early |
| 1:30-3:30 | ring 2 | 5 notes; 2-3 phrases; glide or tremor changes how you travel | 4-5, roles | mid: 30/40/22/8 |
| 3:30-5:30 | ring 3 | one legendary; frost or fire; 8 notes | 6, synergies | late: 20/35/35/10 |
| 5:30-6:00 | crater | the song sung whole | the army, 8 | end: 60/25/10/5 |

**The Awakening bar (an option; the owner has not answered it yet, STATUS item 4).** The brain part's levels (A82: 1-3) grow to **5 Awakening levels**, filled by **understanding**, not DNA: observing a trait's full chain (A22), learning a phrase, finding a shard, befriending a new species.
- Level 2: +1 pack capacity, the 5-note voice.
- Level 3: rule cards read faster, a new field-cap step.
- Level 4: compose your own motifs (the rally signature).
- **Level 5: ready for the herd.** The crater accepts your song.

**The ending needs Awakening 5 and any 5 of the 10 phrases** [S]. The main path reaches it in about 6 h, and the rest is there for the 20 h player.
**Without the bar (option B):** brain levels stay a part bought with DNA, and the ending needs only the 5 phrases. Recommended: **A**, because it pays you for exploring and observing (BotW's spirit orbs, but earned by understanding), and it gives the herd ending a visible goal from the first hour.

## 8. Story told by the world
**Frame:** you are the newest voice on an island of old voices. **No dialogue and no narrator.** The only words are the journal's observation chains (A22), which are already designed. Text would break the BotW feel, and every beat below reads without it.

| Beat | What you see or hear | What it says |
|---|---|---|
| Hatch | fog; the crater rim on the skyline; one low hum from the pass | something old is out there |
| The pass | the Coloso is scarred and alone; later you find its herd on the islet | it was cast out (giants are loners for a reason, A88) |
| First dawn past the pass | the giants call one after another from the horizon; no camera cut, only a direction ripple | the island is big and alive; the chain of interest (A154) |
| The shards | 5 along the ejecta ray; each **hums back** when you sing near it | the song and the sky are linked |
| The fossil ring | huge skeletons in a circle around the crater, all facing in | the giants' ancestors came here to sing |
| The lone singer | at the centre, a small fossil with a big braincase, **alone** | someone tried before you and had no herd: the ending's lesson |
| The burnt band | a 400-year-old lava flow [F7] cuts the forest; dead snags (X1); the Ojal moved to the giant tree | the volcano shaped who lives where |
| Migrations | Rondo and Zanco trails worn into the ground; the Coloso herd crosses on spring tides | the world goes on without you |
| Scars | Atalaya carries worm-bite scars | it once crossed the desert; giants meet each other |
| X-flare night | once in a playthrough, after 3 phrases: auroras, the shards glow, the A92 secret glimpse of space | the sky is the next question |
| Cousins | every nest you left is now a village of your old forms (A13, A145) | your own history, drawn on the map; you walk past it on the way home |
| Ending | you sing at the crater; species arrive in the order you befriended them; the camera rises | the herd: Band stage |

## 9. Cinematics
**In the engine, never pre-rendered video.** A clip = **a C replay** (seed plus logged inputs; the fight ring's session already replays bit for bit) **+ a camera track** (keys: time, position, look-at a creature id or a point, field of view, ease) **+ overrides** (hour, weather, letterbox). The same clip plays live in the game and renders offline for the trailer.

**Cinematic lab** (`-- --cinema=<clip>`): play, scrub, pause; set camera keys from the free camera; save the track. Agents preview it in software GL at low resolution (machine rules). **Final renders: Godot Movie Maker** (`--write-movie`, fixed 60 fps) **on the RTX, run by the owner**, then ffmpeg (cpore-media skill) for the trailer.

**Rules [S]:** a giant intro is ≤ 6 s; you lose control for ≤ 3 s, except in the reveal and the ending; any key skips within 100 ms; replays must hash the same 3 times.

| Clip | Where | Length [S] | When |
|---|---|---|---|
| Menu fly-in | menu → nest | 3-4 s | exists as A190 (AL-6) |
| Hatch | nest | 5 s | alpha polish |
| **The pass reveal** | the pass: the camera rises over the whole island | 12 s | first after the alpha (AT-7) |
| First dawn chorus | the first morning past the pass | 10 s, playable | AT-6 |
| Giant intro and end (×10) | each site | 4-6 s each | with each giant |
| Ojal swarm gathers | giant tree, dusk | 8 s | with the swarm |
| Worm first surfaces | dune sea | 5 s | with Tragarenas |
| Globo lifts you | anywhere | 4 s | with Globo |
| Legendary organ grant | its site | 5 s | with each ★ |
| Evolve and resettle | old nest → new nest | 6 s | with A145 |
| X-flare aurora | night | 8 s | late |
| Ending: the herd gathers | crater | 45-60 s | last |
| itch trailer | clips cut together | 60-90 s | after 4+ clips exist |

## 10. Content pipeline ("task preparing")
Every creature and every site goes through the same 11 steps. A step is not skipped. A creature is "done" only when the owner marks its tracker test Passed.

| # | Step | Who | Output | Gate |
|---|---|---|---|---|
| 1 | Atlas row | Opus | its row in this file | owner OK on the atlas |
| 2 | Lore council | qwen council (`got.py species`), Opus merges | `lore/creatures/<id>.json`: pressure → trait → skill or weakness (A22); food web members; no numbers (A102) | `foodweb.py check` 0 errors; owner sets `canon` |
| 3 | Brief | Opus | `docs/briefs/<id>.md`: pillar, tracker test, moves, numbers [S], tier, matrix scenarios, site layout | names its tracker test |
| 4 | Move picks | Sonnet builds a gaitlab page | 2-4 variants per signature move (A60) | owner picks (an A number) |
| 5 | Build | Sonnet 5.5 or Codex (the C core is critical code) | species row, profile, moves, body and animation, in its own worktree | suites green |
| 6 | Fight matrix | Sonnet | stand-in replaced; pre-pass at its intended tier (MT4) | owner labels looks / feels / felt; felt = intended |
| 7 | Site | Sonnet | grey-box site: landmark, hollow, approach, gate, nest; bot route heat map | A154 checks (AT-3) |
| 8 | Art | weak models allowed (cpore-assets), audited by Codex or Claude | palette, body, props | audit passed |
| 9 | Placement | Sonnet | spawn weights from the food web; giant route and calendar | e2e bot run; foodweb check |
| 10 | Clip | Sonnet; owner renders | intro and end tracks | owner |
| 11 | Playtest | owner | tracker Passed | then merge |

WIP rule (AGENTS.md): no new creature starts while more than 3 finished branches wait to merge. Steps 2 and 8 can run in parallel with builds, because weak models do them.

## 11. Build order after the alpha (rough agent-days)
| Phase | What | Agent-days |
|---|---|---|
| **W0 enablers** | atlas data and checker; species table and part mask grow; grey-box atlas; exposure meter; lore batch | 12 |
| **W1 ring 1 + the first voice** | Vinagrón, Odrero, Trampero; dawn chorus and phrases; cinematic lab and pass reveal; Tragarenas and the dune sea | 20 |
| **W2 forest and cliffs** | Ojal (brachiation), Ojal swarm, Aguijón; Atalaya, Aceitera, glide membrane | 24 |
| **W3 canyon and the v1 legendary** | Hondero (needs the artillery plan's steps), Hondero Mayor, lasing crystal; Globo | 18 |
| **W4 cold and fire** | Lanudo, Cierzo, Cierzo Blanco, glacier heart; Tizón, Tizón Viejo, magma gland (after A173 is lifted) | 24 |
| **W5 sea** | reef site, fins, sonar, Arponera, Gran Sombra, drowned arch and regeneration core, islet and causeway | 20 |
| **W6 the ending** | crater, fossil ring, Awakening, the gathering, ending clip, trailer | 8 |
| **After v1** | trench, gills, the whale, the remaining legendaries | n/a |

About **126 agent-days**. With 3 Claude agents plus Codex in parallel, about 6-8 calendar weeks, with owner gates as the real limit.
**v1 cut (VISION: the island, 2-3 giants, one legendary):** W0 + W1 + W3 + the Ojal swarm from W2, which gives Coloso, Tragarenas, Hondero Mayor and the Ojal swarm, plus the lasing crystal. That is about 62 agent-days (W2's Ojal and swarm at about 12).

## 12. Open questions for the owner (recommended default in bold)
1. Is the **Low Song** the backbone: giants' phrases, the ending at the crater, the herd gathering? **Yes.**
2. Progression: **the Awakening bar, 5 levels filled by understanding (A)**, or brain levels bought with DNA (B)?
3. What does the ending need? **Awakening 5 and any 5 of 10 phrases.**
4. Soft gates: **one exposure meter (heat, cold, thirst, UV, gale)**, with the volcano's heat waiting until you lift A173. Lift it for W4? **Yes, at W4.**
5. Is the creature with ice organs **on the frost mesa top (a cold high mesa above the desert strata, bordering the tundra)**? **Yes.**
6. Is the giant flyer **Globo, a balloon that can carry you**, or a giant soaring scavenger? **Globo.**
7. Did "underwater arc" mean **the drowned sea arch and its chain of 3 underwater places**, or a story arc under water? **The arch.**
8. Giants' calendar: **spring tides every 4 in-game days.**
9. Story: **the Coloso at the pass is an exile from the islet herd.**
10. Does the **Oklo site (lasing crystal, v1) go in the canyon, guarded by Hondero Mayor**? **Yes.**
11. Cinematics: **in-engine clips only; Movie Maker only for the trailer, run by you on the RTX.**
12. Words: **no dialogue, journal only.**
13. Names: **every new name is a working name; the lore council proposes and you set canon.**
