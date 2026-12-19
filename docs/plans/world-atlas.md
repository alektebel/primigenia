# World atlas: the island, its species, its sites and the Low Song (Opus, 2026-11-28, revision 2, species-first, 2026-11-29)

Status: **plan, revision 2 (2026-11-29). Nothing here is approved to build.** Opus planner, no code. Queue: `docs/briefs/atlas-queue.md`.
Pillars: **4** (exploration pulls you), **1** (befriend or kill), **2** (creatures that need a strategy), **6** (your body), **7** (real biology, bent).
**Alpha first:** nothing here blocks the alpha (A177, A178). The alpha ships the valley alone (A241); the desert is the first place built after it (A242, `docs/plans/island-design.md`). The only possible exception is the info card (§8.3, owner question 5).

Owner, 2026-11-28: "I want the game to feel a little like botw, such that you can spend time and explore, you are not forced to explore, but you can have fun improving your creature in order to deal with the next level".
Owner, 2026-11-29 (A201): "should we focus on giants or perhaps in discovering new species? Maybe giants could be there as well, just not be anything. Otherwise it's much like botw", then "okey this is cool".

**What revision 2 changes (A201, A202, A203):**
- **The spine is discovering species, not beating giants.** Every species is a small discovery: hear it, see it, learn its habits, then befriend it, beat it or learn its song.
- **Field journal (§8):** one entry per species with a sketch, habitat, diet, temperament, behaviour, weakness and how you met it. Each fact reads "?" until you learn it. The A202 info card at the top left reads the same entry.
- **Awakening rises from species understood (§7)**, not from giants beaten.
- **The Low Song comes from species (§6).** Each species has a call and a motif. You learn a motif by befriending it, by close observation or by out-singing it. The world-effect phrases (*Hail*, *Drum*, *Echo*...) belong to **species families**, not to single giants.
- **Ending:** the crater gathering, now gated on species understood plus family phrases learned.
- **Giants become old ones:** rare old individuals of a species, living landmarks, optional, never a gate. Their routes and dawn calls stay as world flavour.
- **The seed varies species (§9):** which species live where, regional variants, rare species and which old ones appear. A per-seed checker keeps every seed fair.
- **Globo lifts and carries you** along its route (A203), an allowed giant stretch (A91).
- **Island size from topography rev 3** (A200): 8.3 × 8.5 km, 52 km² of land, main path about 7.9 h, 100 % about 20 h.
- **The cryo gland is a legendary organ** (A199), so the ice bridge is a shortcut only.

How to read numbers: **[F..]** a planet fact (`lore/worlds/primigenia.json`), **[A..]** an owner decision, **[S]** a starting value checked by the test named in the brief, **[V]** from VISION's budgets, **[T]** from `docs/plans/topography.md` rev 3, **[W]** counted from the food web (`lore/foodweb/primigenia.json`). Creature names marked *working* are placeholders; the lore council proposed lore for them (AT-2, merged) and the owner sets canon.

## 1. The hook: an island of voices you learn one species at a time
You hatch on an island that is **full of species nobody has named**: 62 in the food web today [W], each with its own habits, its own enemies and its own call. Primigenia's air is so thick that sound carries 1.6-2 times farther on still, foggy dawns [F4], so **you meet most of them by ear first**: a call over the next rise puts a "?" in your journal, with a direction and nothing else. Then you go and look.

**Every species is a small discovery.** You watch it eat, see how it reacts to you, catch it doing the thing it is known for, and find its weak spot. Each fact fills one line of its journal entry. Once you **understand** a species, you choose what it means to you: befriend it, beat it, or simply learn from it. Each species pays something: a part or organ (kill drop, carcass, an ally's signature part, A25), a packmate, or **its motif**, a few notes of the Low Song.

**The Low Song** is what the island's life has kept since the second capsule fell into the meteor crater 12,000 years ago [F22]. Every species sings its piece of it. Related species share a **family phrase**: learn two motifs of a family and your creature can sing that family's phrase, which **does something in the world** (§6): the grazer family's *Low step* leads a herd, the drifters' *Hail* brings a Globo down to carry you, the diggers' *Drum* draws the worm. Your voice grows from 3 notes and no motifs into a song the whole island answers.

**The ending:** you go home to the crater by the valley where you hatched and sing what you have learned. **Every species you befriended comes.** The first herd gathers around you, and the creature stage ends: you are no longer one animal with a pack, you are the voice a herd follows (the Band stage, A1).

**Old ones** are part of nature, not the point of the game. A few species have one rare, ancient, oversized individual: the old Coloso at the pass, the great worm under the dune sea, the lantern Globo. They walk routes, call at dawn and are worth a detour, and you can meet, avoid, befriend or fight them. **No gate, no phrase and no ending condition ever needs one** (A201).

Why it fits: song is already the befriend verb (A192); dense air is already canon [F4]; the observation chains (A22) already have `observe` cues and journal lines in every lore file; the A198 ecosystem gives you things to watch (hunts, herds, scavengers); the crater is already the stage's mystery [F22]. The hook ties existing pieces together. Why not giants: a giant per region with a reward is BotW's divine beasts (A201); a journal of species is ours, and it pays the player for **looking**, which is pillar 7's real biology.

## 2. Map sketch
Schematic only. The real shape, sizes and coordinates are topography rev 3 [T]: a round island 8.3 km west to east and 8.5 km north to south, 52 km² of land, the valley at the centre, the forest the largest biome group (33 %). The westerlies make the west wet and the east dry [F18]. **[n]** = difficulty ring, counted in travel from the valley. Inside a ring there is no fixed order: every ring has 2-4 ways in. Names in brackets are each site's **apex species**.

```
                                   N
                  _.-~~~~~~~~~~~~~~~~~~~~~~~~~~-._
             _.-'   TUNDRA [3]          FROST MESA [3]'-._
          .-'    erratic ring, hot spring   (Cierzo)       '-.
        .'   CLIFFS [2]          ^^                            '.
       /   NW headland, gales     ^^  STORM PEAK [3]   CANYON [2] \
      /    (Atalaya)               ^^ (Cegacima)        (Hondero,   \
     |                              ^^  SPINE            Oklo site)  |
     |  OJAL BASIN, tall-tree       ^^                BADLANDS [1]   |
     |  forest [2] (Ojal)            /\                              |
     |  giant tree at the    [1]    /  \   >> pass >>  DESERT [1]    |
     |  spring             forest  / ** \  VALLEY [0]  (Vinagron)    |
     |                     edge   VOLCANO  meadow, nest  DUNE SEA [2]|
  W   \   wet, windward   ==>     (Tizon)[3] * meteor   (Tragarenas)/  E
  ==>  \                                     crater (the ending)   /
        '.  SW WOODLAND [1]   SOUTH SHORE [1]  REEF [2]         .'
          '-._        ~~ causeway at spring low tide ~~       _.-'
              '-.     ISLET [3]  (the Coloso herd)        .-'
                 '-~~~~~~~~~~~~ reef drop-off ~~~~~~~~~~~-'
                          TRENCH [4, after v1, gills]

  Sky, any ring: GLOBO drifters ride the evening wind corridor (about 18 km a lap [T]).
```

- **Ring 0:** the closed valley, the prologue (A167).
- **Ring 1:** the places you can reach with the starter body: desert edge, badlands, south shore, forest edge, SW woodland.
- **Ring 2:** each place costs a little to enter (heat, gales, canopy, breath): dune sea, canyon, Ojal basin, cliffs, reef.
- **Ring 3:** places you can enter early but where you will suffer: frost mesa, tundra, storm peak, volcano, islet.
- **Ring 4:** the trench, after v1 (W7, A182 (10)).

The meteor crater sits by the valley [W10, F22]. The 5 shards lie along its bent ejecta ray, which crosses rings 1-3 and leads the eye outward and back home.

## 3. Sites
One site per biome. A site is **a place with an apex species**: a landmark you see from far away, an important place in a hollow (A154), the species that live there (the apex is the one that needs a strategy, pillar 2), a reward organ, and a **soft gate**. A soft gate never blocks you. It drains you, and the right organ, ally or skill makes the drain go away. Every gate has **at least two keys, and one of them is not an organ** (skill, timing or patience), so no single part ever locks the island.

**Species** is the count of species whose habitat the site holds [W, counted 2026-11-29]; a seed keeps most of them and swaps some (§9). **Old one** is the optional rare individual that may live there in a given seed (§4.2). **Tier** is the intended fight feel (A194): easy / fair / hard-techy / must-flee. **Budget** is play minutes on the main path, as topography rev 3 counts it [T]: site 40 + apex 22 (the 22 min that rev 3 gave to "the giant" now belong to the apex species, so the 7.9 h total does not move). Old ones and legendary organs are counted in the 100 % time only [T: old ones 20 min each, legendaries 25]. ★ = legendary organ (A87). Every soft gate runs on one exposure meter (§5.2).

| # | Site (biome) | Landmark seen from afar | Apex species | Species [W] | Old one (optional, §4.2) | Reward organs | Soft gate (keys) | Tier of the apex | Budget min |
|---|---|---|---|---|---|---|---|---|---|
| 0 | **Valley** (meadow, spring) | crater rim; the grey needle over the pass | Garfio | 16 + 8 | **the old Coloso at the pass** (every seed, §4.2) | +50 DNA, carcass (A170); motifs of Rondo, Zancuda | closed valley, the pass: pit, rocks, or lure it off with *Low step* (owner question 1) | Garfio hard alone, fair with a friend (A188); old Coloso straight: must-flee, in the pit: hard | 20 (prologue) |
| 1 | **Desert and badlands** (alpha biome) | the sand plume of the moving dune; a rock arch | **Vinagrón** (acid kiter) | 8 | none | water sac (from Odrero); acid spray; tun cyst ★ (badlands) | day heat and thirst (water sac; travel at dusk or dawn; shade under arches) | fair with siblings, hard alone | 40 + 22 |
| 2a | **Dune sea** (desert) | the dune that moves; sand plumes | **Tragarenas** (worm) | shared with desert | the great worm | tremor feet | the worm hunts by vibration (tremor feet; glide; patient stop-go crossing, A128) | must-flee (the named exception, A186) | inside site 1; great worm 20 in 100 % |
| 2b | **Canyon** (badlands) | the dark slit of the canyon mouth; stone towers | **Hondero** (thrower, A104) | 6 | Hondero Mayor (guards the Oklo site, A88 (6)) | sling arm; lasing crystal ★ (v1); hypnotic display ★ (night); infrasound song ★ (echo gorge) | no drain: an open floor under thrown stones (cover; night; glide to the rim) | hard | 40 + 22 + ★ 30 |
| 3 | **Ojal basin** (tall-tree forest, windward) | emergent trees above the canopy; the giant tree at the spring; the dusk rattle | **Ojal** (A176, A183); the Ojal **dusk swarm** is a species event, not an old one | 15 | none | grip arms (brachiate); venom sting (Aguijón); symbiotic swarm ★ | dark, slow floor under canopy drops (go up with grip arms; a sentinel ally; daytime) | Ojal fair; dusk swarm hard; Aguijón fair | 40 + 22 |
| 4 | **Cliffs** (NW coast) | a sea stack with a hole; the headland at dusk; a waterfall into the sea | **Atalaya** (tall browser, Zancuda line) | 7 | the old Atalaya on the headland | anchor hooves; oil gland (A89, Aceitera); glide membrane (Alariz) | gales [F19] push light bodies off ledges, holding on drains stamina (weight; anchor hooves; glide turns the gale into lift) | Atalaya hard; Aceitera easy | 40 + 22 |
| 5 | **Frost mesa and tundra** (north) | a white cap above the orange strata; the erratic ring; hot-spring steam | **Cierzo** (frost stalker) | 7 | Cierzo Blanco | wool-fat layer (from Lanudo); cryo gland ★ (A199); glacier heart ★ | cold burns energy, at night it bites health (wool-fat; hot springs as rest stops; travel at midday) | hard | 40 + 22 + ★ 30 |
| 6 | **Spine and storm peak** (highlands) | the leaning spire by the notch pass; lightning on the peak at evening [F8] | **Cegacima** (diver) | 12 | Cegacima Madre | dark hide (UV); storm capacitor ★ | UV above about 1,500 m on the canon scale [F14: 1.4× at 2,000 m] and gales (dark hide or shell; travel under cloud; overhang shelters) | fair | 40 + 22 + ★ 25 |
| 7 | **Volcano** (vents) | the plume, seen from the whole island; lava glow at night | **Tizón** (fire sprayer) | 4 | Tizón Viejo | heat pads (from El Resoplido); kaolin gut (from Sosa); fire gland; magma gland ★ | heat, plus sulphur gas by the vents (heat pads; kaolin gut; travel the cool night flank) | hard | 40 + 22 + ★ 30 |
| 8 | **Reef, south shore and islet** (shore, shallows) | the dark drop-off line; the islet; the causeway at spring low tide [F13]; the drowned sea arch | **Sombra de la Marea**; **Arponera** (harpoon stinger) | 12 + 12 | Gran Sombra | fins; sonar (Sifón line, A133); regeneration core ★ (drowned-arch cave) | breath, plus turbid water under 10 m of visibility [F20] (fins; sonar; the tide causeway; the cryo-gland ice bridge as a shortcut only, A199) | Sombra fair; Arponera hard without sonar | 40 + 22 + ★ 30 |
| C | **Lava-tube caves** (any ring, under the volcano and the valley) | steam vents in the ground; a cave mouth in a hollow | Merodeador (ambush) | 12 | none | photophore (Ecolumbre) | dark (photophore; Ecolumbre allies; daylight shafts) | fair | mid-tier places, inside biome time |
| S | **Sky** (any ring) | **Globos** crossing the skyline every evening | **Globo** (drifter) | 4 | the lantern Globo | the *Hail* phrase (it carries you, A203) | none: Globo lifts and carries you along its route (A203, A91 stretch) | must-flee early (it takes a packmate), hard later | 15 in 100 % |
| 9 | **Trench** (after v1) | a glow field below the drop-off; a whale-fall skeleton | to be designed; the whale (rare, §9.4) | n/a | n/a | gills (W7) | pressure and dark | n/a | after v1 |
| E | **Meteor crater** (by the valley) | the rim, seen from the nest from the first minute | none | n/a | none | the Low Song sung whole: the herd gathers | the ending gate (§7) | easy (a gathering) | 15 |

Mimic skin ★ (befriend 5 species) has no site: it can be earned anywhere.
**Totals:** topography rev 3 carries the arithmetic [T §3.2]: **main path about 7.9 h** (prologue, 4 sites at 40 + 22, one legendary at 30, the ending, plus travel and stops), **100 % about 20.2 h** (8 biomes, 11 big encounters at 20, 10 legendaries at 25, travel). Revision 2 changes no number: the 11 "giants" of the 100 % sum are now the old ones plus the Ojal dusk swarm and the whale. Understanding species happens inside the site budgets (§7.3 checks that it fits).

## 4. Species roster
**Status:** *sim* = a species row in C today; *lore* = a lore file on `primigenia` (draft unless the owner marked it canon). All 15 atlas creatures now have lore (AT-2, merged ac8d84d6).
**Matrix role** = the fight-matrix axis in `loop-lab.md` §12.1; **family** = its Low Song family (§6.2). Each new creature **replaces its stand-in** (`si_` id) when it is built.

### 4.1 The owner's list, as species
| Species | Status | Site | Role in the world | Tier | Matrix role | Family | Real basis (A91) |
|---|---|---|---|---|---|---|---|
| **Ojal** | lore (A176, A183) | Ojal basin | canopy hunter; drops on you; anchored while it feeds (a strike window); gathers in the giant tree at dusk as a swarm | fair; swarm hard | Ojal (swarm ambusher) | canopy | gibbon brachiation, octopus reach, digestion outside the body |
| **Atalaya** | lore | cliffs | tall stilt-legged browser of the Zancuda line; its stomp brings down andesite ledges [F9]; stands on the headland at dusk | hard | defender (big) | sentinels | giraffe and okapi necks; island gigantism [F27] |
| **Globo** | lore (A131-A133, A203) | sky | gas-bag drifter on the evening wind corridor; snares fliers; **lifts and carries the player** along its route (A203) | must-flee early, hard later | + diver | drifters | siphonophore float; lift in 1.6 bar air [F4]; carrying the player is the A91 stretch |
| **Tizón** | lore | volcano | sprays hot chemical jets; with an oil gland it shows the flamethrower recipe (A90) | hard | spitter (cone) | fire | bombardier beetle; fulmar oil (A89) |
| **Cierzo** | lore (A199) | frost mesa | frost stalker; its cryo gland is a legendary organ (freeze, ice bridge) | hard | spitter (slow) | stalkers | ice-nucleation frostbite; the full freeze is the stretch (A199) |
| **Vinagrón** | lore | desert | kiter: sprays acid, then runs, stops, turns and sprays again (A165) | fair / hard alone | spitter (replaces the kiter + spit stand-in) | stalkers | vinegaroon (acetic-acid spray) |
| **Aguijón** | lore | forest floor | waits under the leaf litter; a stinging tail delivers Venom I-III (A124) | fair | + poisoner | canopy | scorpion, giant centipede |
| **Arponera** | lore | reef | fires a venom harpoon at whatever moves in the murk | hard without sonar | + poisoner | sea | cone snail |
| **Hondero** | lore (A104) | canyon rim | slings stones from long arms; you reach it through cover | hard | thrower (replaces the Espinodo-lob stand-in) | stone | chimp and Egyptian-vulture stone throwing |
| **Tragarenas** | lore (A126, A128, A130) | dune sea | hunts by vibration; swallows whole; you are not meant to kill it; a young one can be befriended | must-flee | big (swallow) | diggers | sandfish and mole-rat tremor sense; scale = stretch |
| **Underwater arc** | read as the drowned sea arch | reef | a chain of 3 underwater places: reef, arch, cave; Gran Sombra (old one) may guard the regeneration core | hard | big (water) | sea | ambush rays and moray-like lunges |
| Odrero, Trampero, Saltarroca, Lanudo, Aceitera, Tejedora | lore | desert, desert, canyon, tundra, cliffs, forest | the producers' grazers and the habitat predators AT-2 added | easy to fair | grazer / trap / defender / flier | §6.2 | lore files |

### 4.2 Old ones (were "giants", A201)
An **old one** is a rare, ancient, oversized individual of a species that lives on the island, **not a separate species**. It is the same species row, with an old-one flag that sets size ×1.8-2.5 [S, AT-5], scars and a deeper voice (its motif an octave down). It keeps A196's entrance (heard far off, a 2-4 s entrance and name card at first close contact, a theme built from its species' motif, escape always allowed) and A88's route and time, so it is **a living landmark**: you see it moving, you plan around it, and you can come back later.

- **Optional, always.** No soft gate, phrase or ending condition needs an old one; the per-seed checker fails any seed where one does (§9.5, rule R9).
- **What it pays:** its species' motif in a deep form (counts as that species' motif, plus a low drone layer on the family phrase: cosmetic), a large carcass or a strong packmate (befriending an old one is the late, high-tier duel, A88 (5)), and a journal page of its own (its scars, its route). Beating, befriending and out-singing it pay the same (pillar 1).
- **Per seed:** an old one appears only if its species is present in that seed, in a habitat of its species (§9). 6-8 of the 10 candidates per seed [S, AT-5]; the old Coloso at the pass is in every seed (the prologue, A167).

| Old one | Species | Where and when you see it | Old-one flavour |
|---|---|---|---|
| **the old Coloso** | Coloso | stands at the pass (every seed); its herd lives on the islet | an exile from the islet herd (A195 default kept) |
| the great worm | Tragarenas | its dune moves a little each day; sand plumes at dusk | befriend a young worm first, then it tolerates you |
| the old Atalaya | Atalaya | grazes the cliff top by day; stands on the headland at dusk | carries worm-bite scars: it once crossed the desert |
| the lantern Globo | Globo | leads the evening corridor, larger and brighter than the rest | can carry your whole pack (Hail with 3 allies) |
| Hondero Mayor | Hondero | heard before it is seen: boulders crack in the canyon | guards the Oklo site (A88 (6)) |
| Cierzo Blanco | Cierzo | on the mesa rim at dawn | white with age |
| Cegacima Madre | Cegacima | circles the storm peak before each evening storm | |
| Tizón Viejo | Tizón | its glow walks the old lava flow at night | |
| Gran Sombra | Sombra de la Marea | crosses the causeway at spring low tide | may sit in the drowned arch |
| the old Garfio | Garfio | patrols the valley rim at night in some seeds | the valley's own old one for a second playthrough |

The **Ojal dusk swarm** is a species behaviour (a dozen Ojal gather in the giant tree at dusk), not an old one. **The whale** is a rare species (§9.4), not an old one.
**Raids (A88 (4)):** an old one whose species you have not understood sometimes walks past your nest on its route: a reminder, not a quest.

### 4.3 Already on the island (sim or lore)
| Species | Status | Site | Tier | Matrix role | Family |
|---|---|---|---|---|---|
| Rondo, Zancuda, Alfombrilla | sim / lore | valley | easy | support (Rondo spit) | grazers |
| Zanco | sim | spine, tundra, cliffs | easy | support | grazers |
| Espinodo, raiders | sim | valley, spine, canyon | easy (scout) / fair | melee, defender stand-in | stone |
| Garfio | sim | valley, desert, cliffs | hard alone, fair with a friend (A188) | melee | stalkers |
| Acechalunas | sim | night, many rings | fair at night | ambusher | stalkers |
| Babosa, Brujula, Corona | sim | forest floor, shore, caves | easy | defender | diggers, sea, sea |
| Merodeador | lore | meadow, forest, caves | fair | melee (ambush) | stalkers |
| Cazanoche | lore | forest at night | hard | melee (apex) | stalkers (rare, §9.4) |
| Cegacima | lore | spine | fair | + diver | fliers |
| Sombra de la Marea | lore | reef | fair | melee (water) | sea |
| Coloso (herd) | lore | islet, spring | easy, peaceful | n/a | grazers |
| El Resoplido, Sosa | lore | volcano | easy | support, poisoner | fire |
| Alula, Alariz | lore | forest, cliffs, sky | easy | flier | canopy, fliers |
| Ecolumbre, Ciegotela, Albinos, Cascarudo | lore | lava-tube caves | easy | ambient | stone, stone, stone, diggers |
| and about 25 small species | lore | per food web | ambient | n/a | §6.2 |

### 4.4 The food web
AT-2 added the desert, canyon, tundra, cliffs and sky habitats; `foodweb.py check` reports 0 errors (one warning: the sky has plants but no decomposer, which is fine, since Alariz eats Globo's drops on the ground). Every habitat now has a producer, a grazer, a predator and a decomposer. The per-seed checker runs the same check on each seed's roster (§9.5, rule R6), so a seed can swap species but never empty a niche.

## 5. Organs: the web and the exposure meter
### 5.1 Which organ opens which place
Each normal organ comes from one species (a kill drop, an ally's signature part, or a carcass, A25), **opens at least one place**, and **helps against at least one apex somewhere else**. That makes the crossovers: what you take from the north helps you in the south. In a seed where an organ's source species is absent, the organ must have a second source or its places must have a non-organ key (§9.5, R1).

| Organ | From (site, species) | Opens | Helps against | Real basis |
|---|---|---|---|---|
| water sac | desert, Odrero | desert by day | Vinagrón (you can chase in the heat) | camel, thorny devil |
| tremor feet | dune sea, Tragarenas young or Trampero | the dune sea (feel the worm coming); buried caches | Tragarenas, Trampero, Aguijón (hears its step) | sand-swimming lizards, elephant feet |
| grip arms | forest, Ojal | the canopy road; cliff faces | Atalaya (climb behind it), Ojal (fight in its own trees) | gibbon, octopus |
| glide membrane | cliffs, Alariz | turns cliff gales into lift; crosses the canyon and the dune sea (A128) | Hondero (dive on the rim), Globo | colugo, flying squirrel |
| anchor hooves | cliffs, Atalaya | gale-proof on cliffs and the storm peak | Globo (too heavy to snatch), knockback foes | mountain goat |
| oil gland | cliffs, Aceitera | an oiled gorge as a fire trap | Hondero (lure it into a lit gorge, A89), the Ojal dusk swarm | fulmar (A89) |
| wool-fat layer | tundra, Lanudo | tundra by day | Cierzo (cold slows you less) | musk ox |
| fire gland | volcano, Tizón | melts the ice wall of the glacier-heart cave; burns the webs of the canopy nests | Cierzo, the Ojal dusk swarm | bombardier beetle |
| heat pads | volcano, El Resoplido | the volcano slopes | Tizón (stand your ground in its heat) | fire-adapted beetles |
| kaolin gut | volcano, Sosa | the vent gas | Aguijón and Arponera Venom I | clay-eating parrots |
| dark hide | spine, Cegacima | above 1,500 m (UV) | Cegacima (no glare penalty) | melanin, alpine animals |
| photophore | caves, Ecolumbre (normal organ, A87) | lava tubes, the forest floor at night | Acechalunas (blinds it) | firefly squid |
| sonar | reef, Sifón line (A133) | turbid reef, the drowned arch | Arponera, Sombra, Merodeador in fog | dolphins |
| fins | reef | the shallows | Sombra de la Marea | n/a |
| acid spray | desert, Vinagrón | etches the soft rock seal of a buried cache | armoured foes (Espinodo, Brujula), Ojal shell pores | vinegaroon |
| venom sting | forest, Aguijón | none (a weapon) | big foes (damage over time ignores armour, A124) | scorpion |
| sling arm | canyon, Hondero | knocks fruit and Ojal out of trees | big foes (artillery, A104), Globo (cut a tentacle) | chimp |
| gills | trench (after v1) | the trench | n/a | n/a |

**Legendary organs (A87, one carried at a time, high upkeep):** lasing crystal (canyon Oklo site, **v1**), tun cyst (badlands), hypnotic display (canyon at night), infrasound song (canyon echo gorge: the deep lane and two-note chords, `loop-lab.md` §4.1), symbiotic swarm (forest belt), **cryo gland** (frost mesa, Cierzo; freeze and the ice bridge to the islet, A199), glacier heart (frost mesa summit), storm capacitor (storm peak), magma gland (volcano), regeneration core (drowned-arch cave), mimic skin (befriend 5 species). **Rule: no legendary is ever needed to reach a place.** They are power you choose, never keys.

### 5.2 One exposure meter for every soft gate
Unchanged from revision 1. The C core gets **one exposure meter** with five stressors: **heat, cold, thirst, UV and gale**. The biome and the hour set the stressor; organs, shade, water, time of day and rest stops resist it.
- Drain order: stamina regeneration slows, then energy burns faster, then health ticks. From full health it never kills in under 90 s [S, AT-7].
- Shown **on the body**, not as a new bar: frost on the skin, panting, a heat shimmer, squinting in the UV, a wind-braced crouch. Plus one small icon when it starts to bite health.
- **The volcano's gate waits until the owner lifts A173** (A195 default: lift it at W4).

### 5.3 Organs and phrases that change how you see and travel
- **Tremor feet:** stand still and the ground shows ripples where things move, the worm included.
- **Sonar:** in the murk a ping draws the reef in pale lines for 2 s [S].
- **Glide:** the cliff gale that pushed you off now lifts you; the canyon becomes a shortcut.
- **Grip arms:** the forest gets a second floor; you travel the canopy like Ojal.
- **Family phrases (§6.2):** *Echo* shows hollows, *Wind call* shows the land from above, *Hail* gives you a ride on a Globo.

## 6. The Low Song: species calls, motifs and family phrases
### 6.1 Calls and motifs
Every species has **a call** and **a motif**.
- **The call** is how it sounds in the world: the dawn chorus, alarm calls, a herd's contact calls, a predator's challenge. It carries far in the thick air [F4] and comes from the species' direction (the audio plan's voice synth; a C event with position). **Hearing a call you do not know opens a "?" journal entry** with the direction and the hour: you find species by ear first, then go and look (§8). Old ones call loudest and lowest, which keeps revision 1's "find the giants by ear" as flavour.
- **The motif** is its piece of the Low Song: 3-5 notes on the pentatonic lanes (`loop-lab.md` §4.1), at the species' beat and favourite lane (the `PREF` table, loop-lab §4.6). It is the same phrase the species sings in the echo duel, so the befriend system already plays it. Motifs are drawn from a hash of (seed, species id), not from an RNG stream [as loop-lab §4.3], so a seed can vary them without moving any other stream.

You learn a motif in one of **three ways**, so a peaceful player, a watcher and a fighter all get there (pillar 1):

| Way | What you do | Starting rule [S, AT-4] | Fits |
|---|---|---|---|
| **Befriend** | win the echo duel and bond (A192) | at bond, the motif is learned | grazers, drifters, most small species |
| **Close observation** | stay within 15 m of it **unnoticed** (it has not fled from you or attacked you) while it calls 3 times, then echo the motif once with no trust at stake | an echo with at least 2 of 3 notes Good or better | shy and dangerous species: Tragarenas (from the dune edge), Cierzo, Globo high up |
| **Out-sing** | answer its challenge call in a song duel: its threat phrase, then yours, longer or faster | you hit at least 80 % of its phrase plus one extra note; it backs off and you learn its motif; fail and it attacks | species that dislike being sung to (Garfio, A192 heckler), stalkers, old ones |

**Killing teaches no motif** (owner question 6). It pays parts, organs, DNA and the journal's weakness and diet lines instead, so a fighter is never short of power, and the song stays the thing you earn by listening. That keeps the two paths equal in reward (pillar 1) without making a dead animal sing.

### 6.2 Families and their phrases
Related species share a family, set by body plan and niche from the food web. **A family phrase needs any 2 motifs of that family** [S, AT-4]. Each phrase is played in song mode like any melody (loop-lab §4.4) and does one thing in the world. Phrase effects are the revision-1 giant phrases, now owned by families [S, all].

| Family | Phrase | What the phrase does | Members [W] (bold = present in every seed, §9.1) |
|---|---|---|---|
| **Grazers** | *Low step* | grazers within 30 m follow you (the lure motif, LL-5); lures the old Coloso off the pass | **Rondo**, **Zancuda**, Alfombrilla, **Zanco**, **Odrero**, **Lanudo**, Saltarroca, **Coloso** |
| **Diggers** | *Drum* | burrowers come to your drumming; Tragarenas comes too: lure it onto your enemies (A88 (2)) | **Tragarenas**, **Trampero**, **Pelotero**, Gusano Ceniza, Enterrador, **Babosa**, Cascarudo, Cenizuela |
| **Canopy** | *Rattle* | every hidden Ojal and litter ambusher within 30 m shows itself | **Ojal**, **Alula**, **Aguijón**, Tejedora, Mantohoja, Brincaniebla, Pellizcador |
| **Sentinels** | *Alarm* | sentinel warning range +50 %; wild herds near you warn you too | **Atalaya**, Zancuilla, Llorona, Bello Pico |
| **Drifters** | *Hail* | a Globo comes down, **lifts you and carries you** along its route if you are calm (A203, A91 stretch) | **Globo**, **Alasucena**, **Chispilla** |
| **Stone** | *Echo* | for 5 s, hollows, caves and caches within 60 m show | **Hondero**, **Espinodo**, **Ecolumbre**, Albinos, Ciegotela, Zancarril |
| **Stalkers** | *Hush* | the calm motif works on predators your own size | **Garfio**, **Vinagrón**, **Cierzo**, Merodeador, Acechalunas, Cazanoche |
| **Fliers** | *Wind call* | fliers circle you and show the land around (perch view anywhere, A154: land, not contents) | **Cegacima**, **Alariz**, **Aceitera** |
| **Fire** | *Ember* | creatures smaller than you back off (intimidate, A82) | **Tizón**, **El Resoplido**, **Sosa** |
| **Sea** | *Tide* | sea creatures within 20 m ignore you for 10 s | **Sombra de la Marea**, **Arponera**, **Sifón**, Corona, Cuarteta, Morrudo, Brujula, Garra Marea, Lengua de Marea, Pataosca, Hilachuela, Limosilla, Aguijuela, Rastrón |
| *(secret)* | *Harmony* | your pack sings with you: two voices, chords | the whale (rare, §9.4); its own motif is enough |

That is 10 family phrases plus *Harmony*. Every one of the 62 web species has a family (AT-0 checks it). Families with exactly 3 members (drifters, fliers, fire) keep all 3 in every seed, so their phrase is always reachable.

### 6.3 Calendar and rhythm
Unchanged in spirit from revision 1: the moon's spring-tide cycle [F6, F13: every 14.9 days] is squeezed to **every 4 in-game days** [S], and the evening storms follow the day [F8]. Species keep rhythms you can learn: Rondo herds drink at the spring at dawn, Globos ride the corridor in the evening, Ojal gather at dusk, Gran Sombra (if present) crosses at spring low tide. That gives BotW's "I'll come back when..." without a quest log: the journal's behaviour line records the time ("seen at the spring at dawn").

## 7. Progression: from hatching to ready for the herd
### 7.1 Awakening from species understood
A species is **understood** when its journal entry has all five learnable facts: **habitat, diet, temperament, behaviour and weakness** (§8.1). Sketch, name, call and "how you met" fill on their own and do not count.
The brain part's levels (A82: 1-3) grow into **5 Awakening levels**, filled only by understanding, never by DNA (A195 default, now counted in species):

| Level | Species understood [S, AT-3] | Gives |
|---|---|---|
| 1 | 0 | the starter: 3 notes, 3 siblings |
| 2 | 5 | +1 pack capacity; the 5-note voice is possible (with a voice organ) |
| 3 | 12 | rule cards read faster; one fact shows on first sight (temperament) |
| 4 | 20 | compose your own motifs (the rally signature) |
| 5 | 30 | **ready for the herd**: the crater accepts your song |

Befriending, observing, shards and fossils no longer fill the bar directly: they fill **facts** and **motifs**, and the bar reads the journal. One number to grow, earned by looking.

### 7.2 The ending gate
**The crater gathering needs Awakening 5 (30 species understood) and any 5 of the 10 family phrases** [S]. It is never gated on an old one, a legendary organ or a rare species. Species you befriended come to the gathering; species you only understood watch from the rim.
**Why 30 and 5:** the main path (prologue, desert, canyon, Ojal basin, south shore [T §3.2]) passes about 50 species' habitats [W: meadow 16, spring 8, desert 8, canyon 6, forest 15, shore 12, shallows 12, with overlaps], so 30 is about 60 % of what you walk past. The main path reaches at least 6 families with 2 members (grazers and stalkers in the valley, diggers in the desert, stone in the canyon, canopy in the forest, sea on the shore, drifters overhead), so 5 phrases leave one spare.

### 7.3 The arc in time
| Time (main path, 7.9 h [T]) | Where | You are | Understood [S] | Phrases | Pack (A185, A186) | Fights (A194 mix) |
|---|---|---|---|---|---|---|
| 0:00-0:20 | valley | legs and a mouth, 3 notes | 2-4 (Rondo, Zancuda, Garfio...) | *Low step* possible | 3 siblings | early: 45/35/15/5 |
| 0:20-2:00 | ring 1: desert, badlands | first new organs (water sac, acid spray); first evolution and resettling (A145) | 8-12 | 1-2 | 3-4 | early |
| 2:00-5:00 | ring 2: canyon, Ojal basin | 5 notes; glide or tremor changes how you travel; one legendary | 13-22 | 3-4 | 4-5, roles | mid: 30/40/22/8 |
| 5:00-7:40 | ring 1-2: south shore, reef; detours | 8 notes; Globo rides | 23-30 | 5-6 | 6, synergies | late: 20/35/35/10 |
| 7:40-7:55 | crater | the song sung whole | 30+ | 5+ | the army, 8 | end: 60/25/10/5 |

**Does understanding fit the budget?** 30 species × about 4 min of attention each [S] is about 2 h, inside the 4 × 40 min site time plus the 66 min of stops [T]: most facts are learned while doing something else (a hunt you witness, a fight, a befriending). AT-3's bot run and the owner's playtests check it; if 30 does not fit, the threshold moves, not the island.

## 8. The field journal and the info card
### 8.1 The entry and its facts
One entry per species (and one page per old one met). Each fact starts as **"?"** and fills when you learn it. Every rule is [S], tested in AT-3. "In view" means on screen and not behind terrain.

| Fact | Shown as | Learned when | Kill path | Befriend path |
|---|---|---|---|---|
| **Call** | a waveform and the direction it came from | you hear it (opens the entry as "?, heard to the north at dawn") | yes | yes |
| **Sketch and name** | a pencil portrait; the name replaces "Unknown species" | in view within 25 m for 1.5 s, or any contact | yes | yes |
| **How you met** | one line: day, place, what happened ("day 3, desert edge: it sprayed me and ran") | the first contact, written once | yes | yes |
| **Habitat** | biome icons and a time of day | seen at its nest or den, or seen in 2 spots ≥ 100 m apart | yes | yes |
| **Diet** | carnivore / herbivore / omnivore / scavenger (+ what) | seen it eat (A198 eat event within 30 m), or you eat its carcass (stomach contents) | carcass | it eats beside you |
| **Temperament** | timid / neutral / aggressive | it reacts to you within 20 m (flees, approaches, threatens) | yes | yes |
| **Behaviour** | its signature skill, in one line from its lore chain | you witness one of its lore `observe` cues within 30 m, or it is bonded and shows you | in the fight | when bonded |
| **Weakness** | the damage type it fears, as a hint, never a table (A203) | your first weak hit on it (combat-roles hint), or you see its readable cue (Aceitera backing off from flame), or a bonded packmate of that species | first weak hit | shown by a friend |
| **Motif** | its notes on the lane bar; playable from the journal | §6.1 | no (owner question 6) | at bond |
| **Forms** | small sketches of the regional variants you have seen | each variant seen (§9.2) | yes | yes |

- **Journal lines from the lore:** each lore chain already has a `journal.en` line ("A living balloon, warm and slow."). A line unlocks when you see that chain's `observe` cue, so reading the journal reads the real biology (pillar 7) one discovery at a time.
- **Understood** = habitat, diet, temperament, behaviour and weakness (§7.1). An understood entry gets an ink border, and its species name shows on the info card from any distance.
- **Old ones** get a page under their species: scars, route, time, and how you met.

### 8.2 The journal screen
- Opened with a free key (the brief proposes **J** after checking the input map) or from the pause menu. Whether the sim pauses behind it follows the existing pause rules (the brief checks them).
- **Index:** a grid of entries grouped by family, then by habitat; heard-but-unseen entries show a silhouette "?" with an arrow towards where the call came from; the header counts understood species against Awakening's next threshold ("12 / 20 to the next Awakening").
- **Entry page:** sketch, the fact lines with "?" where unknown, the journal lines unlocked so far, the motif with a play button, forms, how you met.
- **Song book tab:** families and phrases: which motifs you have, which phrase each family still needs ("Diggers: 1 of 2 motifs").
- **No quest markers and no map pins** (A154): the closest it gets is "heard to the north at dawn".
- UI motion follows the Emil rules: ease-out, ≤ 250 ms, press scale 0.97, no animation on keyboard actions, never from scale 0.

### 8.3 The info card (A202)
When the player looks at or targets a creature, a card at the **top left** shows, from the same entry:
- **name** ("Unknown species" until sketched) and a small "Old one" badge when it is one;
- **diet** (carnivore / herbivore / omnivore / scavenger) or "?";
- **friendship**: the trust ring (0-60 to bond), "Bonded", or "In your pack";
- **temperament** (timid / neutral / aggressive) or "?";
- **weakness hint** once learned (one icon), and a "✓ understood" mark;
- a variant name when it is a regional form ("Garfio, dune form").

It sits under the Tasks card, or replaces it while a creature is targeted (A202 starting layout, owner judges). It updates the moment a fact is learned and shows a short ink-fill on that line (≤ 250 ms, ease-out). It never covers the pack column on the right (pillar 3).

### 8.4 What lives in C and what in Godot
- **C owns the facts**, because Awakening and the ending gate read them (gameplay, replays, saves): a fact mask per species (one byte: call, seen, habitat, diet, temperament, behaviour, weakness, motif), a variant-seen mask, and the first-met record (day, site, verb). About 96 species × 6 bytes ≈ 0.6 kB in the snapshot (one bump, AT-1). A C event fires once per fact learned (id taken from STATUS at launch).
- **Godot presents**: the card, the journal screen, the sketch render (a portrait from the pack-slot portrait path, FL7, with a pencil shader), the text from the lore files.

## 9. Species variety per seed
The island's shape is the same in every seed (one home island authored as data features, not drawn by hand: A211, A242.4; topography rev 3). **The seed varies the life on it**, so a second playthrough is a new journal, not the same map with the same answers.

### 9.1 Which species live where
Each species in the atlas data has a **presence class** and a list of the sites (habitats) it may live in:
- **Core:** present in every seed, at every site its food-web habitats allow. Core = the prologue's species (Rondo, Zancuda, Espinodo, Garfio, Coloso, Babosa), the source species of every organ that opens a place (§5.1), each site's apex, Globo, and the families' anchors (bold in §6.2). About 35 species [S].
- **Swing:** present in a seed at some of their sites. Each site has 2-4 swing slots [S], filled by a hash of (seed, site, slot) weighted by the food-web spawn weights. A swing species absent from one site may be common at another. About 22 species.
- **Rare (§9.4):** 2-4 per seed [S], each at one mid-tier place.

So in seed A the canyon has Saltarroca and Tejedora; in seed B it has Saltarroca and Zancarril, and Tejedora lives only in the Ojal basin. Spawn counts inside a site keep using the food-web weights (A198: steady numbers far from the player).

### 9.2 Regional variants, built cheaply from the same creature
A **variant** is the same species with a short override record, never a new creature:

| Field | Range [S, AT-5] | Cost |
|---|---|---|
| palette | one of the site's biome palettes (desert tan, cloud-forest green banding, tundra pale, cave pallid) | a palette id (cpore-assets); no new texture |
| part swaps | at most 2, from the species' own allowed list (crest ↔ frill, short ↔ long ears, plates ↔ bristles) | creator parts that already exist; procedural motion handles any body (cpore-motion) |
| scale | × 0.85-1.15 | one number |
| temperament | one step (timid ↔ neutral ↔ aggressive) | one number |
| motif | same notes, tempo ± 15 % | one number |
| weakness | at most one modifier changed, and only when a swapped part explains it (plates resist physical; combat-roles §3.2) with a readable cue | one modifier and a cue line |
| name | a form name for the journal ("dune form", "pale form") | text |

- **No new rig, move, animation or lore file.** The variant shares the species' C row, moves and lore chains; the C wild record carries a variant index (one byte, AT-1). A variant that needs a new move is a new species and goes through the full pipeline (§12).
- **Where:** species living in 2+ habitats get one variant per region [S]; about 40 variants in all [S], all data. A seed picks per (species, site) the base form or one variant by hash; at least one visible variant per site [S].
- **In the journal:** a variant is the **same entry** (understanding counts once per species); it adds a sketch to the Forms row, and a changed weakness or temperament is noted on that form. Collecting forms is a 100 % extra, never part of the ending.
- **Real basis:** regional forms are what island radiations look like [F27]: the Galápagos finches and Hawaiian honeycreepers differ in beak, colour and size, not body plan.

### 9.3 Old ones per seed
6-8 of the 10 candidates (§4.2) per seed [S], chosen by hash, each only if its species is present, placed on a route in a habitat of that species. The old Coloso at the pass is in every seed (the prologue, A167; owner question 1).

### 9.4 Rare species
2-4 per seed [S], each at one mid-tier place (a cave, a hidden spring, a far perch) with a low spawn count, marked "rare" in the journal. Starting pool [S, owner question 7]: **Tejedora** (canopy web-weaver), **Cazanoche** (forest night apex), **Morrudo** (reef), **Ciegotela** (caves), and **the whale** (far offshore, a "rock" that breathes; *Harmony*). The lore council may propose 3-4 more after v1. A rare species never counts towards a gate or the ending (§9.5, R8), but it does count as understood if you find it.

### 9.5 The per-seed checker
It extends AT-0's atlas checker (`tools/lore/atlas.py check`) with `--seeds N`: it builds each seed's roster from `lore/atlas/primigenia.json` and `lore/atlas/variants.json` with the same hash rules the C core uses, then checks it. **A seed fails if any rule fails; CI runs 1,000 seeds [S] and allows 0 failures**, printing the seed and the rule.

| Rule | Checks |
|---|---|
| **R1 gates keyed** | every soft gate has ≥ 2 keys present in the seed, ≥ 1 of them not an organ; an organ key counts only if its source species is present at a site of the same or a lower ring |
| **R2 no forbidden key** | no legendary organ, old one or rare species is a key to any place |
| **R3 ending reachable** | in rings 0-2, ≥ 36 understandable species present (30 + 20 % slack) [S], and ≥ 6 families with ≥ 2 members present (5 + 1 spare) |
| **R4 songs coverage** | all 10 family phrases are learnable somewhere in the seed (≥ 2 members present); every family has ≥ 1 member learnable without a fight (befriend or observe) and ≥ 1 by out-sing (pillar 1); *Hail* (drifters) is present in every seed (A203 travel) |
| **R5 tier mix (A194)** | over the hostile species present in rings 0-1, the intended tiers are within ± 10 points of 45/35/15/5; ≥ 1 must-flee species in rings 1-2 |
| **R6 food web** | `foodweb.py check` on the seed's roster: every habitat keeps a producer, a grazer, a predator and a decomposer; no predator without prey present |
| **R7 variants** | each variant changes ≤ 2 parts and ≤ 1 weakness modifier, has a cue for any changed weakness, and never removes the species' only learnable weakness |
| **R8 rares** | 2-4 present; R1-R4 still pass with every rare removed |
| **R9 old ones** | 6-8 present, each of a species present in that seed and in that species' habitat; R1-R4 still pass with every old one removed |
| **R10 one roster** | the C core's roster dump for 100 seeds equals the checker's, byte for byte (a golden, AT-5) |

It also writes a **seed sweep report** (`docs/evidence/atlas/seed-sweep.md`): presence rate per species, variants per site, rares and old ones per seed, and the 5 most and 5 least varied seeds for the owner to try.

### 9.6 Later, after v1: wild species evolve (A198, A201)
Between your evolutions, the species near your old nests shift: each time you evolve and resettle (A145), species that you hunted hard move one variant step towards a defence against you (armour, timid temperament), and species you befriended drift towards you (calmer, an extra liked note). Built on the variant record and the checker (R7 limits the drift). Not in v1.

## 10. Story told by the world
**Frame:** you are the newest voice on an island of old voices. **No dialogue and no narrator** (A195 default). The only words are the journal's lines (A22).

| Beat | What you see or hear | What it says |
|---|---|---|
| Hatch | fog; the crater rim on the skyline; one low hum from the pass | something old is out there |
| First "?" | a call you do not know, from the valley rim; the journal opens a page with only an arrow | there is more to meet than you can see |
| The pass | the old Coloso is scarred and alone; later you find its herd on the islet | it was cast out (old ones are loners for a reason, A88) |
| First dawn past the pass | the island's species call one after another from every direction; the old ones lowest; no camera cut, only direction ripples | the island is big and alive, and you can learn every voice |
| The shards | 5 along the ejecta ray; each **hums back** when you sing a family phrase near it | the song and the sky are linked |
| The fossil ring | skeletons of many species in a circle around the crater, all facing in | every species came here to sing |
| The lone singer | at the centre, a small fossil with a big braincase, **alone** | someone tried before you and had no herd: the ending's lesson |
| The burnt band | a 400-year-old lava flow [F7] cuts the forest; dead snags; the Ojal moved to the giant tree | the volcano shaped who lives where |
| Regional forms | a Garfio with sand-pale fur at the desert edge, a dark one in the forest | the island shapes its species, as it shapes you |
| Migrations | Rondo and Zanco trails worn into the ground; the Coloso herd crosses on spring tides | the world goes on without you |
| X-flare night | once in a playthrough, after 3 phrases: auroras, the shards glow, the A92 secret glimpse of space | the sky is the next question |
| Cousins | every nest you left is now a village of your old forms (A13, A145) | your own history, drawn on the map |
| Ending | you sing at the crater; species arrive in the order you befriended them; the camera rises | the herd: Band stage |

## 11. Cinematics
**In the engine, never pre-rendered video.** A clip = **a C replay** (seed plus logged inputs) **+ a camera track** (keys: time, position, look-at a creature id or a point, field of view, ease) **+ overrides** (hour, weather, letterbox). The same clip plays live in the game and renders offline for the trailer.

**Cinematic lab** (`-- --cinema=<clip>`): play, scrub, pause; set camera keys from the free camera; save the track. Agents preview it in software GL at low resolution (machine rules). **Final renders: Godot Movie Maker** (`--write-movie`, fixed 60 fps) **on the RTX, run by the owner**, then ffmpeg (cpore-media skill) for the trailer.

**Rules [S]:** an old one's entrance is ≤ 6 s (A196: 2-4 s at first close contact); you lose control for ≤ 3 s, except in the reveal and the ending; any key skips within 100 ms; replays must hash the same 3 times. **A new species gets no cutscene:** its first sighting is gameplay, marked only by the journal's ink-fill on the info card.

| Clip | Where | Length [S] | When |
|---|---|---|---|
| Menu fly-in | menu → nest | 3-4 s | exists as A190 (AL-6) |
| Hatch | nest | 5 s | alpha polish |
| **The pass reveal** | the pass: the camera rises over the whole island | 12 s | first after the alpha (AT-9) |
| First dawn chorus | the first morning past the pass | 10 s, playable | AT-4 |
| Old one entrance and end (×10) | each old one's route | 4-6 s each | with each old one |
| Ojal dusk swarm gathers | giant tree, dusk | 8 s | with the swarm |
| Worm first surfaces | dune sea | 5 s | with Tragarenas |
| Globo lifts you | anywhere on its route | 4 s | with Globo (A203) |
| Legendary organ grant | its site | 5 s | with each ★ |
| Evolve and resettle | old nest → new nest | 6 s | with A145 |
| X-flare aurora | night | 8 s | late |
| Ending: the herd gathers | crater | 45-60 s | last |
| itch trailer | clips cut together | 60-90 s | after 4+ clips exist |

## 12. Content pipeline ("task preparing")
Every species and every site goes through the same steps. A species is "done" only when the owner marks its tracker test Passed.

| # | Step | Who | Output | Gate |
|---|---|---|---|---|
| 1 | Atlas row | Opus | its rows in this file and in `lore/atlas/primigenia.json`: site, presence class, family, tier, journal facts (what each `observe` cue teaches) | atlas checker green |
| 2 | Lore council | qwen council (`got.py species`), Opus merges | `lore/creatures/<id>.json`: pressure → trait → skill or weakness (A22); `observe` cues and journal lines; no numbers (A102) | `foodweb.py check` 0 errors; owner sets `canon` |
| 3 | Brief | Opus | `docs/briefs/<id>.md`: pillar, tracker test, moves, numbers [S], tier, motif and how it is learned, matrix scenarios, site layout | names its tracker test |
| 4 | Move picks | Sonnet builds a gaitlab page | 2-4 variants per signature move (A60) | owner picks (an A number) |
| 5 | Build | Sonnet 5.5 or Codex (the C core is critical code) | species row, profile, moves, body and animation, its motif and call, its journal fact triggers | suites green |
| 6 | Fight matrix | Sonnet | stand-in replaced; pre-pass at its intended tier (MT4) | owner labels looks / feels / felt; felt = intended |
| 7 | Variants | Sonnet, or weak models for palettes (audited) | its variant rows (§9.2) | per-seed checker green (R7) |
| 8 | Site | Sonnet | grey-box placement: landmark, hollow, approach, gate, nest; bot route heat map | A154 checks (AT-6) |
| 9 | Art | weak models allowed (cpore-assets), audited by Codex or Claude | palette, body, props, journal sketch check | audit passed |
| 10 | Placement | Sonnet | presence class, spawn weights from the food web; old-one route and calendar if it has one | per-seed checker green; e2e bot run |
| 11 | Clip | Sonnet; owner renders | old-one entrance, if any | owner |
| 12 | Playtest | owner | tracker Passed | then merge |

WIP rule (AGENTS.md): no new species starts while more than 3 finished branches wait to merge. Steps 2, 7 and 9 can run in parallel with builds.

## 13. Build order after the alpha (rough agent-days)
| Phase | What | Agent-days |
|---|---|---|
| **W0 enablers** | atlas data and checker (AT-0); species table, part mask, variant index, journal storage (AT-1); **field journal and info card (AT-3)**; **species calls and first motifs (AT-4)**; **variants and per-seed checker (AT-5)**; grey-box atlas (AT-6); exposure meter (AT-7) | 19 |
| **W1 ring 1** | Vinagrón (AT-8), Odrero, Trampero; Tragarenas and the dune sea; cinematic lab and the pass reveal (AT-9) | 18 |
| **W2 forest and cliffs** | Ojal (brachiation), the dusk swarm, Aguijón; Atalaya, Aceitera, glide membrane | 22 |
| **W3 canyon, sky and the v1 legendary** | Hondero (needs the artillery plan), lasing crystal; Globo and *Hail* (A203) | 16 |
| **W4 cold and fire** | Lanudo, Cierzo, the cryo gland and glacier heart; Tizón, magma gland (after A173 is lifted) | 20 |
| **W5 sea** | reef site, fins, sonar, Arponera, drowned arch and regeneration core, islet and causeway | 18 |
| **W6 old ones** | entrances, routes and old-one flags for the 10 candidates (optional content, any order, after their species exist) | 10 |
| **W7 the ending** | crater, fossil ring, the gathering, ending clip, trailer | 6 |
| **After v1** | trench, gills, the whale, the remaining legendaries, wild species evolving (§9.6) | n/a |

About **129 agent-days**. Old ones moved from every phase into W6, since none is on the critical path any more.
**v1 cut (VISION):** W0 + W1 + W3 + the Ojal and dusk swarm from W2, the ending from W7, and 2-3 old ones (the old Coloso at the pass, the great worm, Hondero Mayor). About 70 agent-days. v1's seeds vary the species of the valley, desert, canyon and forest.

## 14. Open questions for the owner (recommended default in bold)
Answered by A195, A199, A201-A203 and no longer open: the Low Song as backbone (now species-based), the Awakening bar, the exposure meter, the frost mesa, Globo, the drowned arch, the 4-day tide calendar, the Coloso exile story, the Oklo site in the canyon, in-engine cinematics, journal-only words, working names.

1. **The old Coloso at the pass.** A201 says no old one is a gate, but the prologue's pass fight is A167. **Keep it as the prologue's one scripted meeting with an old one, and add a third key that needs no fight: lure it off the pass with *Low step* (Rondo + Zancuda motifs, both in the valley).**
2. **Ending thresholds:** **Awakening 5 = 30 species understood (of about 50 on the main path), plus any 5 of the 10 family phrases.**
3. **A family phrase needs** **any 2 motifs of the family.**
4. **"Understood" means** **habitat, diet, temperament, behaviour and weakness all learned** (sketch, call and how-you-met fill on their own).
5. **The info card before the alpha?** **Yes, the card for the valley species before the alpha (STATUS item 4, AT-3 part 1); the journal screen after the alpha.**
6. **Killing teaches no motif:** **yes; killing pays parts, organs, DNA and the weakness and diet facts; motifs come from befriending, observing or out-singing.**
7. **Rare pool:** **Tejedora, Cazanoche, Morrudo, Ciegotela and the whale; 2-4 per seed.**
8. **What a seed varies:** **species presence, variants, rares and old ones; the island's terrain stays the same in every seed** (new islands are the New Game+ idea, still undecided).
9. **Old ones per seed:** **6-8 of 10, the old Coloso always.**
10. **The Ojal swarm** is **a species event at dusk, not an old one.**
11. **Variant forms** are **a journal collectible for 100 %, never counted for the ending.**
