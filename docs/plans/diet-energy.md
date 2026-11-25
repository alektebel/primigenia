# Diet and energy plan: speed, metabolism, diets, photosynthesis, void (A118, A119)

Status: **design, 2026-11-25. Nothing is approved to build.** The owner asked for this document (A119) and will tune it step by step (A118). Section 9 holds the questions.

How to read the numbers:
- **[V]** verified in this study: a source was opened or its abstract/table read; the link is in §10.
- **[V-sec]** verified only in a secondary source (a search extract), not in the original paper.
- **[U]** unverified: from memory or a guess. It is a **starting value** and the named test checks it (T1..T9, §8.4).
- **[C]** computed here from the formulas in this document. A [C] number is only as good as its inputs.
- **[code]** read from the code at 49627074.

## 1. What exists today
| Topic | Today | Where |
|---|---|---|
| Walk and run speed | `sqrt(Fr·9.81·h)`, `h = 0.56 × body radius`; walk Fr 0.24, player run Fr 2.2, wild run Fr 1.5. No leg length, leg count, muscle or mass | `stage_world.c:851-856`, `:1445-1447`, `:1602` |
| Body radius | Half the spine length in z (or max radius), clamped 0.40..4.00 m. A long tail makes you faster | `stage_genome.c:167`, `combat.h:162` |
| Profile `speed` (m/s) | Constant 4 from the genome; per-species constant. Used only when speed-by-size is off | `stage_genome.c:111`, `stage_world.c:1445` |
| Acceleration and braking | 7 m/s² divided by `1+acc_mass·max(r−0.6,0)` | `steer.c:33-54`, `stage_world.c:858` |
| Turning | `turn0 = clamp(0.9·sqrt(9.81/r), 0.6, 4.5)`; lateral grip 11.8 m/s² scaled by leg count | `steer.c:33-54` |
| Slope | Grip 51.6° base, claws +10 and so on (A66); climb grade by leg count | `steer.c:146-190` |
| Run stamina | 1000 units, −10 per moving tick, +5 per still or walking tick, the same for every body | `stage_world.c:1602-1608`, `:1640` |
| Mass | None in C. Godot computes a mass from the body volume at 1000 kg/m³ (visual and gait only) | `loco_morphology.gd:126-200` |
| A speed proposal from mass | Already written in GDScript: Hirt 2017 × 0.55 × body-plan factor, Froude cap, traction acceleration. C does not use it | `loco_morphology.gd:296-335` |
| Diet | `HERBIVORE / CARNIVORE / OMNIVORE`; omnivore by default. No code derives it from the genome during play; `set_diet` has no caller in core, extension or game | `world.h:64`, `stage_social.c:147`, `:229` |
| Mouth to diet | Only for cousins and one recipe flag (`carnivore`) | `lineage_world.c:80`, `stage_genome.c:165` |
| Eating | **Carcasses only**: 4 bites × 12 points, 5 ticks each, whatever the size of the dead body. A herbivore is refused. **There is no plant eating, so a herbivore body cannot refill at all** | `world.h:65-67`, `stage_social.c:335`, `:584-600` |
| Items | plant, fruit, meat, bone exist as gifts only | `world.h:74` |
| Hunger | Meter 0..100, starts 70, −1 per 60 ticks (6 s), so full to empty in 10 minutes. Empty has **no effect** | `world.h:68-70`, `stage_social.c:546` |
| Resource meters | Calcium and mineral (G50, G68). Mineral slows by up to 30 % | `stage_recipes.c:7`, `stage_world.c:1601` |
| Day | 12 000 ticks at 10 Hz: a game day is **20 real minutes** | `world.h:20` |
| Climate and plants | 13 biomes, rain, temperature, 4 vegetation bytes per cell (canopy, undergrowth, grass, litter wetness) | `climate.h` enum, `CpClimateOut.veg` |
| Food web | 10 % rule between levels; about 28 producers and fungi; the player is listed as an omnivore | `docs/lore/primigenia-food-web.md` §7 |
| Parts | 49 ids in a 64-bit `discovered` mask: **15 free** | `world.h:247`, `:256` |
| Versions | Snapshot 16, next event 32, `CP_STAGE_VERSION` 3 (M3 makes 4). A108 is expected to take snapshot 17 and event 32 | `docs/STATUS.md:61`, A108 |
| Gravity | Code 9.81; canon 1.05 g = 10.3 | `stage_world.c:855`, derivation D6 |

The old `land.c` stage has an `upkeep` value per part (`land_genome.c:902`). It is not used by the current stage and has no source, so it is not reused.

## 2. Speed from the real body
### 2.1 Inputs taken from the genome
Computed **once** per body (spawn, evolve) and stored in the profile. All integers.

| Input | How | Unit in C |
|---|---|---|
| Mass M | Frustum volume of the spine + end caps + leg cylinders + parts, × 1000 kg/m³ (the rule of `loco_morphology.gd`, moved to C) | g, uint32 |
| Leg length h | Mean hip to ankle height over **ground** legs, rest pose | mm |
| Ground legs N | Existing `grip_legs` | count |
| Muscle factor k_m | `clamp((leg mass / M / 0.10)^¼, 0.85, 1.15)`; leg mass from the leg cylinders, 0.10 is the middle of the starters [U, T1] | permille |
| Posture e | 0.65 sprawl, 0.9 plain, 1.0 upright, 1.1 runner leg (`zanca`) [U, T1] | permille |
| Foot grip μ | `FOOT` table values 0.7..1.4 (exists) | permille |
| Gut, sail, armour mass | added to M by the rows of §4 and §5 | g |

`log2(M)` is taken once from a 64-entry table; every `M^x` below is a lookup with linear interpolation. **No `powf` at run time.** The stage itself already uses plain floats and `sqrtf` (exactly rounded), so the safe pattern is: integer inputs and tables, `sqrtf` only, and no libm `pow`, `exp` or `sin`.

### 2.2 Formulas
g = 9.81 until owner question 3 is answered. Speeds in m/s, h in m, M in kg.

| Quantity | Formula | Source |
|---|---|---|
| Walk | `v_walk = sqrt(0.25·g·h)` | Same-Froude rule: Alexander & Jayes 1983 [V-sec]; 0.25 is the design value (code 0.24, A39) |
| Walk to run change | `v_wr = sqrt(0.5·g·h)` | Fr ≈ 0.5 for people, birds and horses [V-sec]: no exact theory for why 0.5 (§10 K, W) |
| Trot to gallop | `v_tg = sqrt(2.5·g·h)`, quadrupeds only; 8 legs never gallop | Fr 2..3 in Alexander [U]; the code already uses 2.5 |
| Ground-force top speed | `v_F = Lc·(S−1)/t_sw` | Derived, see below |
| contact length | `Lc = 1.05·h` | human about 1 m for a 0.92 m leg [U, T1] |
| swing time | `t_sw = 0.37·sqrt(h/0.92)` s | Weyand 2000: swing time did not change between slow and fast runners [V]; about 0.36-0.40 s in later accounts [V-sec]; the sqrt(h) pendulum scaling is [U] |
| support capacity | `S = 1 + 3.4·e·k_m·(M/70)^−0.07`, size factor clamped 0.5..1.3 | human S = 4.4 = 2 legs × 2.2 body weights ≈ Weyand's 1.76-2.30 [V]; muscle and size terms [U, T1] |
| Size ceiling | `v_H = 25.5·M^0.26·(1−e^(−22·M^−0.6))/3.6` | **Hirt 2017 Suppl. Table 4, running [V]** (km/h, /3.6 for m/s) |
| Sprint in the game | `v_top = K_run·min(v_F, v_H)`, `K_run = 0.55` | G78 global multiplier; 0.55 is the value already in `loco_morphology.gd` [U, T2] |
| Sustained run | `min(v_top, sqrt(2.2·g·h))` | today's player run Fr 2.2 (A54) |
| Acceleration | `a = min(0.6·μ·g·min(1,(M/10)^−0.2), P/(M·v))`, clamped 0.8..8 | existing GDScript rule; power term below |
| Muscle power limit | `P = 100·0.25·k_m·M` W peak, only above 2 m/s | 100 W/kg of muscle is [U, T2]; predators had 20 % more fibre power and 37 % more acceleration than prey, from field data [V] (Wilson 2018) |
| Braking | `1.3·a` | predators decelerated up to 72 % better than prey [V]: large variance, starting value |
| Turning | `ω ≤ min(turn0, μ_lat·g/v)`, `turn0 = 0.45·sqrt(g·M·lever/I_yaw)` | GDScript rule; greyhounds take +65 % limb force in tight bends without longer contact [V] (Usherwood 2005), so **fast small bodies are limited by grip, not by force** |
| Slope speed | `v(θ) = v·clamp(1−tan θ/stall,0..1)^½`, A66 grip unchanged | existing; only the **energy** of climbing is new (§3.2) |

Derivation of v_F: a leg is on the ground a share β of the stride. Supporting weight needs `S·β = 1`, where S is total support force in body weights when all legs of one stride are added. Stance time is `t_c = t_sw·β/(1−β) = t_sw/(S−1)`. Speed is contact length over stance time. Check with a sprinter: `1.0·(4.4−1)/0.37 = 9.2 m/s`, inside the 6.2..11.1 m/s range of Weyand's 33 runners [V]. More legs do **not** add speed in this model; the same muscle is shared among more legs, and the leg cylinders already raise k_m. They add grip, stability and slope (A66, existing).

Left out: swimming, flying, jumping (own plans), rolling (A90).

### 2.3 Worked table: five known bodies, plus the adult
The five are the starter files in `game/data`. Mass, h and muscle come from their genomes by the rules above [C]; h is taken as the mean foot drop of the rest pose; the hero's h 1.69 m is the rig-measured value in the code comment.

| Body | M kg | h m | r m | walk today → new | run today → sustained new | sprint new | a new m/s² |
|---|---|---|---|---|---|---|---|
| A grazer-hunter | 42 | 0.52 | 0.53 | 0.84 → **1.13** | 2.53 → 3.35 | **4.1** | 4.0 |
| B lean runner | 39 | 0.60 | 0.64 | 0.92 → **1.21** | 2.78 → 3.60 | **4.4** | 4.0 |
| C armoured sprawler | 44 | 0.36 | 0.58 | 0.87 → **0.94** | 2.65 → 1.9 (force) | **1.9** | 3.9 |
| D knuckle-walker | 48 | 0.52 | 0.47 | 0.79 → **1.12** | 2.38 → 3.35 | **3.4** | 3.9 |
| Hatchling | 38 | 0.23 | 0.50 | 0.81 → **0.75** | 2.46 → 2.0 (force) | **2.0** | 4.1 |
| Merodeador (adult) | 6190 | 1.69 | 3.00 | 1.99 → **2.04** | 6.02 → 3.7 (force) | **3.7** (Hirt would allow 4.2) | 1.5 |

Checks on this table:
- A44 says starter B walks about 1.1 m/s at r 0.85 m. The current genome gives r 0.64, so **today's game body would walk 0.92 m/s unless it is scaled when the player spawns**; `gallop.md` notes the two radii. This is a measurement to make in step 0, not a new rule.
- Sprint is slower than the raw biology because of K_run 0.55: unscaled B would reach about 8.0 m/s and Hirt allows 16.8 m/s.
- C stays slow because of its short legs, sprawl (e 0.65) and heavy body, exactly what A39's radius rule could not do.
- The adult loses its run (6.0 to 3.7), and C and the hatchling lose some too (2.65 to 1.9, 2.5 to 2.0). That is the visible cost of 6 tonnes or short legs and is **owner question 2**.

### 2.4 Owner decisions this would change (not decided)
- **A39** (v from radius at one Froude number): the number 0.25 and the rule stay; `h` becomes the real leg length.
- **A44** (starter B 1.1 m/s walk, 2.9 m/s run): walk 1.2, sustained run 3.6, sprint 4.4.
- **G78** ("mass penalises acceleration, turning and stamina rather than top speed"): this plan also lets mass limit top speed (Hirt). **The owner must accept or refuse that.**
- A54 / wild run 1.5: friends and prey then need per-body speeds. The note in the code that timid creatures must not flee faster than the player can walk up stays binding (a test in §8.4).

## 3. Metabolism
### 3.1 Power, and what to avoid double counting
Formulas in watts, M in kg, v in m/s.

```
P_rest   = 3.4·M^0.75                             Kleiber
P_move   = k_L·10.7·M^0.684·v                     Taylor slope × mass, only while moving
P_stand  = 6.03·M^0.697 − P_rest                  Taylor intercept − rest (posture), only while moving
P_total  = P_rest·organs + (moving ? P_move + P_stand : 0) + climb + actions
k_L      = clamp(0.15·M^0.35 / h, 0.6, 1.7)       leg correction
P_climb  = M·g·v_z / 0.10                         climbing efficiency 10 %
```

- The Taylor equation in full is **10.7·M^−0.316·v + 6.03·M^−0.303 W/kg, confirmed from the abstract [V]**; 62 species, 90 % of predictions within 25 %. The second term is **not** rest: at 39 kg it is 77 W against a Kleiber rest of 53 W. Adding Kleiber *and* the full Taylor equation counts rest twice; the formula above subtracts it.
- Kleiber's 3.4 W is 70 kcal/day [U] converted (3.39 W, arithmetic). Kleiber's own 1932 fit is quoted as about 3.5·M^0.74 [V-sec]; the exponent is disputed (2/3, 0.75, curved) [V-sec]. 0.75 is a game choice.
- k_L uses "leg ≈ 0.15·M^0.35 m", already in the code (`loco_morphology.gd:275`) and [U]. Mammal studies give exponents 0.34-0.40 [V-sec]. Pontzer 2007: **inverse relation of hip height to cost, 98 % of variance, no independent mass effect [V]**, but the same source says other studies found none. So the correction is clamped 0.6..1.7.
- Climbing: about 10 % efficiency across species [V-sec] (Kozma & Pontzer). Halsey & White 2016 dispute size independence; the 10 % is a starting value.
- Aerobic ceiling: maximal rate scales M^0.872 [V] (34 mammals), so big athletic bodies have a larger scope. It is used only for stamina size (below), not for hunger.
- Reptile-style low rest (≈1/10 of a mammal's) is [U]; **question 5**.

Walking, no climb: B spends 53 W resting, 219 W walking (118 J/m × 1.21 + 77 W), a ratio of 4 [C].

### 3.2 Organ costs
| Organ | Extra on P_rest | Basis |
|---|---|---|
| Brain level 1..5 | +2 % per level, to +10 % | human brain 20 % of rest at 2 % of mass [V-sec]; game value [U, T5] |
| Muscle over 25 % share | +0.3 % per extra percent | muscle rest is low (12.6 kcal/kg/day) [V-sec], so size of muscle costs little at rest but more mass to move |
| Gut | +4..15 % with the gut part (§4.2) | liver, gut and heart are expensive [V-sec] |
| Spit, oil, fire, electric gland | +3 % each, plus a cost per use | G50, A89 |
| **Legendary** | +50..100 % (A87) | A87 (owner) |
| Photosynthesis sail | +2..6 % (repair), see §5 | [U, T6] |
| Eggs/young at the nest | +25 % for the game day after laying | [U] |

### 3.3 Game clock
The game day is 20 real minutes and the local day is 26 h (93 600 s), so **time is compressed 78×**. Rest is billed on game-clock time. Movement is not: at 78× everything walked would count as an astonishing distance. Real walking distance in one play day is about 1.4 km (1.2 m/s × 1200 s); at face value it costs B 0.17 MJ against 5.0 MJ of rest (3 %), so speed would not matter. Full clock scaling gives 13 MJ. **Middle: movement × `K_move` 20 (starting value, T4).** The horizontal climate scale is 8 (A99 (4)) and is the alternative with an owner decision behind it.

Result: B walking half the day: rest 5.0 + move 2.2 = **7.2 MJ/game day** [C].

### 3.4 Food meter
- 100 points = **one game day of that body's own rest**, so the same meter works for a 12 kg scout and a 6 t adult. 100 points therefore cost `P_rest × 93 600 s` = 5.0 MJ for B, 222 MJ for the adult.
- Resting: −100 points per 20 min (one every 12 s). Walking half the time: −145 per game day. Today is a flat 200 per day for every body, so food pressure gets **milder** for most players, not harsher.
- Food value: points = `100·energy of the food / (body's day rest energy)`. A bite of fruit fills a small body, not a large one.
- Storage: a second hidden **fat meter**, 0..3 days. Over-eating above 100 points converts at 70 % [U]. Fat energy is 39 MJ/kg [U]; 3 days are only 0.4 kg for B, so **fat mass is small and free** for speed. Larger fat as a real body part (blubber) is a design option: 10 % of body mass would be 30 rest-days in B, which is too generous for a 20-minute day.

### 3.5 Hunger is forgiving first
| Food meter | Effect (owner leans: slow down; no death at first) |
|---|---|
| 100..31 | none |
| 30..1 | a small icon, a stomach sound; friends may beg |
| 0 (body uses fat for up to 3 days) | nothing at once; sustained run and dodge slightly weaker |
| 0 and no fat: **starving** | top speed × 0.75, run stamina refills at half, healing off, organs that use oil or fire do not refuel. Combat damage unchanged |
| Starving for 3 game days | health loss to 25 % and no further (default; no death) |

No hunger in the first 20 minutes of a new game (start at 70; keep T7 in the plan). Reversal is always one meal away: plants count within 20 s of walking from the nest.

### 3.6 Size and armies
- Energy needs grow as M^0.75, so a bigger body needs *less food per kg*. Ten 39 kg friends cost about ten times B's food; one 390 kg friend costs 5.6× B's, carries more, and breeds less.
- **Friends eat.** Default: each friend has the same meter; the player feeds by gift or leaves a carcass, and friends graze by themselves where their diet grows. A bonded friend that starves leaves; it does not die of hunger.
- A carcass holds energy by mass: 50 % edible [U] × 6 MJ/kg [U] × M. A 40 kg carcass = 120 MJ = about 16 B-days; a 6 t one = 18 GJ. A carcass also spoils in 2 game days (scavenger niche).
- This gives armies a real logistics cost (A114) and makes the mixed army (a grazer that feeds itself + a hunter that feeds others) better than a mono-army.

## 4. Diets
### 4.1 Foods
Energy **after** the gut, MJ per kg eaten, with a starting value [U] unless marked. Berries: 57 kcal/100 g = 2.4 MJ/kg is [V-sec] (several food tables). Grass, leaves, seeds, meat, insects and carrion could not be verified here: T3 checks the balance with the bot, and a person should compare them with a feed table before building.

| Food | MJ/kg | Where on Star massif (biome) | When | Time per bite | Risk |
|---|---|---|---|---|---|
| Short grass | 2.0 | Meadow, tundra edge | all year, less in winter | 4 s | low, seen by everyone |
| Leaves, twigs | 2.0 | Dry forest, jungle, scrub | all year | 5 s | low, thorn plants and toxins |
| Fruit, berries | 2.4 [V-sec] | Spring, jungle, meadow (`perlilla`, canopy rope) | summer and autumn | 2 s | low; competitors and bright colours |
| Seeds, nuts | 13 | Scrub, meadow | autumn | 3 s | beak or crusher needed; cached by rivals |
| Nectar | 3 (sugar drink) | Meadow/spring flowers | short, dawn and dusk | 1 s | needs hover or tongue |
| Roots, tubers | 3.5 | Dry forest, meadow | all year | digging 6 s | dig in the open |
| Insects, worms | 5 | all, dense in litter | warm half-year | 2 s | none, low value per bite |
| Fresh meat | 6 | any animal | when one is killed | 3 s | **high**, the prey fights |
| Carrion | 5 | any carcass, spoils 2 days | all year, winter richer | 3 s | other scavengers, sickness if the gut is weak |
| Bones (calcium) | 1 | old carcass | all year | 5 s | none |
| Algae, reef biofilm | 1.5 | Reef, shallows | all year | 4 s | shallow water, predators |
| Plankton (filter) | 0.3 per kg of water strained | Shallow sea | all year | passive while swimming | slow target |
| Stones (mineral) | 0 | alpine slopes (G68) | all year | 5 s | G68 armour, slower |
| Radiation | 0 (only through the radiotrophic organ) | Oklo | all year | — | A87 |

Alpine, badlands, desert and snow give little plant food: these biomes are where the **carnivore, scavenger, filter or photosynthesis** way pays, which is a reason for diversity on the island. Vegetation density comes from the `veg` bytes (grass, undergrowth, canopy). Bitten ground regrows on a cell-level counter (starting 1 game day [U]).

**Seasonality:** the canon year is 339 local days, four seasons of about 85 days. At 20 real minutes per day a season is 28 h of play: too slow. Starting value: a season cycle of **12 game days** (4 h of play), only changing food and plant look. Owner question 10.

### 4.2 Gut as a body part
A gut occupies the belly: mass, space and cost. Gut capacity rises as M^1.06 [V] (74 species), retention time hardly depends on size (M^0.04..0.14) [V] (Clauss 2007), so **large bodies win on capacity, not on time**. This is why an adult can live on poor grass.

| Gut | Mass (share of M) | Energy from plant fibre | Meal to full power | Rest extra | Notes |
|---|---|---|---|---|---|
| Short (carnivore) | 5 % | 5 % | 40 s | +4 % | poor at plants; **sick from fibre** |
| Simple (omnivore) | 8 % | 30 % | 60 s | +6 % | the default |
| Fruit/seed (gizzard) | 7 % | 35 % (seeds 80 %) | 60 s | +6 % | needs grit stones (G68) |
| Browser (foregut) | 11 % | 60 % | 120 s | +9 % | detoxifies defended leaves |
| Grazer (long hindgut) | 15 % | 75 % | 150 s | +12 % | grass; heavy belly, lower top speed by mass only |
| Sieve/filter | 4 % | — | continuous | +5 % | needs `aleta`-like strainer (new part level) |
| Acid (scavenger) | 6 % | 10 % | 70 s | +6 % | no carrion sickness |

Shares and percentages are [U, T3]. Diet is then **derived**: mouth part + gut, never a menu choice. Wrong food gives 20 % of its value and a "bad stomach" debuff (−10 % run stamina, 30 s), never death.

### 4.3 The seven diets
| Diet | Mouth (exists today unless *new*) | Gut | Gain | Weakness | Defence / social |
|---|---|---|---|---|---|
| Grazer | `romo`, *grass comb level* | Grazer | food everywhere in meadow, low risk | must eat long (20-30 % of time) in the open; heavy belly | herd: more eyes, A88 enemies; big army is cheap in grass |
| Browser | `trompa`, `tongue_spring`, long legs | Browser | leaves at height, toxic plants | forest only, slow gut | hides in trees; gives **toxin resistance** |
| Frugivore / seed | `pico`, `beak_crusher` | Fruit/seed | highest energy per bite in season | empty in winter, needs to travel | spreads seeds: grows its own larder (plants near the nest) |
| Carnivore | `fauces`, `jaw_nipper`, `mandible_shear` | Short | best energy per bite, DNA from kills | feast and famine; fights; feared, so befriending herbivores is harder (G19: meat is an insult) | strong attacker; needs fewer but bigger meals |
| Scavenger | `pinzas`, beak | Acid | free food, no fight, carcass DNA | slow, smell; other scavengers; depends on others' kills | follows giants (A88); army of vultures finds carcasses |
| Omnivore | `pico`, mixed | Simple | always something to eat | 70 % of a specialist's value | best negotiator: any gift |
| Filter / insect | `trompa`, *sieve*, sticky tongue | Sieve | eats while moving, low profile | small energy; insects vanish in cold; needs water | near invisible: insects never flee |

**So that no side wins:** carnivores earn DNA per kill but cannot eat the meadow; grazers eat everything underfoot but pay time and belly mass; each friend's diet decides which ground an army can cross. An army of grazers starves on lava fields; an army of carnivores starves in an empty meadow. A mixed army needs 1 hunter per ~3 grazers (starting ratio [U, T8]) because a kill must feed several.

**Which parts unlock which foods** (parts are ids in `stage_parts.c`): `pico`/`beak_crusher` seeds; `trompa`/`tongue_spring` nectar and leaves; `excavadora` roots; `fauces`/`jaw_nipper`/`mandible_shear` meat and hide; `romo` grass; `antena`+tongue insects; `arm_grasper` fruit from branches. Finding food also teaches its use (A21 observe chain).

**Friends (A108, A114):** their diet shows in the Befriend clue; they will not follow long away from food. The player can feed by **gift** (existing items), and a thrower or digger friend can open plants for others (A113 chain combos, extended to feeding).

## 5. Photosynthesis: an upgrade path
### 5.1 Physics limits
Sun at noon 1000 W/m² and a 24 h mean of **250 W/m² flat, 325 W/m² tracking** (+30 %). The 250 is a clear-climate subtropical starting value, plausible but [U] here; two-axis tracking adds 16-44 % depending on baseline [V-sec]. The planet's insolation is 1.009 of Earth's [canon D4]; 27° N [A86].

Natural efficiency: plants max 4.6 % (C3) and 6 % (C4) of full sunlight [V-sec] (Zhu, Long & Ort 2008); good crops about 2.2-3 % [V-sec]. **The 2 % in the owner's figures is a good crop, not a skin:** a person covered in leaf would get about 1 % of her daily energy (Turnbull estimate, [V-sec]). The owner's idea stays playable because the game area is larger than a skin.

Skin area `A = 0.11·M^(2/3)` m² (Meeh; k ≈ 0.10-0.11 [V-sec]). At 39 kg A = 1.27 m². Steps use a share of A as **sun-facing sail area**.

### 5.2 The eight steps
Efficiency is sunlight to usable food energy. Area as a share of A. Power for a 39 kg body [C].

| # | Step | Basis and honesty tag (A91) | Share of A | Eff. | Noon W | Day W | Share of 53 W rest |
|---|---|---|---|---|---|---|---|
| 1 | **Light-sensing skin spots** | dermal light sense, many animals: **real**; gives no energy | 0.02 | 0 | 0 | 0 | 0 % |
| 2 | **Stolen plastids** (kleptoplasty) | *Elysia*: **real**, but Christa 2014 showed CO2 fixed in light yet survival without photosynthesis, so the contribution is contested [V] | 0.15 | 1 % | 1.9 | 0.5 | 0.9 % |
| 3 | **Symbiont garden** (green skin) | corals: high light can cover **all** of the animal's respiration [V-sec]; salamander eggs with algae: a transfer reported 2013 [V], **disputed 2020 [V-sec]**: **real for small, stretched for a walking body** | 0.25 | 2 % | 6.3 | 1.6 | 3.0 % |
| 4 | **Leaf crest / small sail** | no animal does this; dinosaur-like crests real, leaf function **stretched** | 0.50 | 2 % | 12.7 | 3.2 | 6.0 % |
| 5 | **Sun-tracking sail** | heliotropic leaves: real; on an animal **stretched** (turn your back to the sun) | 0.60 | 2.5 % | 19 | 6.2 | 11.6 % |
| 6 | **Night store** (C4/CAM-like) | CAM plants fix CO2 at night, 2-6× water saving [V-sec]; as an animal organ **stretched** | 0.60 | 3 % | 22.8 | 7.4 | 13.9 % |
| 7 | **Vein sail** (gas exchange, full wing sail) | near C3 limit 4 %: **legendary-edge** | 0.90 | 4 % | 45 | 14.8 | 27.9 % |
| 8 | **Solar organ** (about 20 %, semiconductor-like tissue) | no biology known; hornet cuticle reported as solar-harvesting research [V] ; hamster cells with chloroplasts ran for two days (2024) [V-sec]; panels reach 30-32 % in space [V-sec]: **legendary (A91)**, one slot (A87) | 0.50 | 20 % | 126 | 41 | 77 % |

Efficiencies and areas are design picks inside those limits [U, T6]. Step 8 shows the limit: even at 20 %, **a 39 kg body at 0.5 of its skin in sail covers 77 % of rest, not its walking**. Walking B costs 7.2 MJ/day; step 8 returns 3.8 MJ (35 % with the legendary +75 % burn). That is the honest strength of a legendary: you can sleep free, not live free. A surplus ("perhaps become larger") is only possible for a small, still, low-rest body (1 kg: 105 %), or in space (§6).

| Body mass | Skin m² | Rest W | Step 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|---|
| 1 kg | 0.11 | 3 | 1.2 % | 4.0 | 8.1 | 15.8 | 18.9 | 37.9 | 105 |
| 10 kg | 0.51 | 19 | 1.0 | 3.3 | 6.7 | 13.0 | 15.6 | 31.2 | 87 |
| 39 kg | 1.27 | 53 | 0.9 | 3.0 | 6.0 | 11.6 | 13.9 | 27.9 | 77 |
| 100 kg | 2.37 | 108 | 0.8 | 2.8 | 5.5 | 10.7 | 12.9 | 25.8 | 72 |
| 500 kg | 6.93 | 360 | 0.7 | 2.4 | 4.8 | 9.4 | 11.3 | 22.6 | 63 |
| 3 t | 22.9 | 1378 | 0.6 | 2.1 | 4.2 | 8.1 | 9.7 | 19.4 | 54 |
| 6.2 t | 37 | 2373 | 0.6 | 2.0 | 3.9 | 7.6 | 9.1 | 18.3 | 51 |

Shares fall with mass because area grows as M^0.67 and rest as M^0.75. **Photosynthesis makes you smaller and stiller, not larger.** A larger body gets more watts but a smaller share.

### 5.3 Play per step
| # | Unlock (parts, place, recipe G50) | Cost | Adds in play | Look | Best body | Counterplay |
|---|---|---|---|---|---|---|
| 1 | eat algae in the spring (common) | 20 DNA, none | senses shadow: warning of an attack from above; wakes at dawn | pale dots on the back | any | none |
| 2 | scrape reef biofilm with a sieve; must re-eat every 3 game days or the plastids die | 40 DNA; −5 % hide | food meter drains 1 % slower at noon; small heal in the sun | green tint | small soft body, wader | cut off from algae, cold |
| 3 | wet skin + symbiont found at the caves' green pool; keep skin damp | 80 DNA; **water** (dries out in wind), slow | +3 % rest; 2× faster healing while basking | mossy green flanks | slow, moist bodies | salt, drought, dry biomes |
| 4 | a crest part (`cresta`/`frill_fan`) level 3 + a leaf lineage plant | 120 DNA; +4 % mass, +15 % visible range, crest tears (−50 % area until healed) | +6 % rest; warm body in the cold morning; display bonus in pose (A77) | leaf fins | long flat back, tall | torn by claws, wind, fire |
| 5 | neck/frill muscle; 6 sun-basking hours without fleeing | 160 DNA; +6 % mass, must face the sun (a slow turn of the body) | +12 % rest | a turning fan | sail basker, `frill_fan` | flanking while it basks, cloud cover |
| 6 | meet a CAM plant (desert/scrub) and dew; **recipe** with a water sac | 220 DNA; stores acids at night; **night slower** (no refill at dusk) | still earns after sunset (8 h); halves water loss | dark-edged leaves | desert and badlands body | rain spoils the store |
| 7 | befriend a photosynthesis species (a lineage), then evolve sail bones | 350 DNA; fragile: hits cost sail area 2×; overheats at noon: body absorbs up to 1000 W/m² of sail, so must vent or shade | +28 % rest; glides short drops (shared with wings) | a veined wing sail | light long-backed | wind, rain weight, piercing hits |
| 8 | legendary (A87): secret at the highest sunlit summit, mirrors, the solar meteor shard | legendary slot + a normal slot, +50..100 % burn (A87), minimum size and brain, 10 min charge | burst: discharge the stored sun (a beam or a dash); slow drain of hunger in full sun; gateway to the void | dark crystal leaves with a gold edge | small-to-medium, brainy | night, storm, mud or shade over it; the burst leaves you blind and drained |

DNA costs are placeholders [U]; T6 and the stage scorecard tune them. Step n needs step n−1 at level 3 (a long path, as the owner asked), so a player reaches step 4 around the second hour and step 8 only with a secret. All steps occupy **one part slot** (levels 1..5 plus tier, existing), so only **3 new part ids** (skin, sail, solar organ) are used of the 15 free.

### 5.4 Light factors (multiply the day value; integer permille)
| Condition | Factor | Basis |
|---|---|---|
| Night | 0 (step 6 still releases up to 30 % of the day's gain) | [U] |
| Latitude / season | `cos(zenith)`; 27° N, tilt 26.5° (canon). Winter noon about 0.6 of summer | geometry |
| Cloud / fog / storm | 0.6 / 0.4 / 0.15, from climate `fog` and rain | [U, T6] |
| Under tree canopy | 0.2 at full canopy, from `veg.canopy` | [U] |
| Behind a cliff, hill, or other body | 0.25 (diffuse only) | [U] |
| Snow ground | 1.15 (reflected) | [U] |
| Underwater depth d | `e^(−K·d)`, K ≈ 0.04 (clear) .. 0.16 (coastal) /m [V-sec]: half light at 17 m / 4 m | Kirk 2011 via a table |
| Deep (trench) | 0 | — |

A still creature earns **everything above**; a creature moving faster than a walk earns half (the sail folds), which is the main trade against speed. Fighting earns zero.

### 5.5 Other worlds (A3, A22)
`power = 1000·S·f_star`, where S is insolation relative to Earth (inverse square of distance) and `f_star` the usable-light share: G star 1.0; K star 0.9 [U]; **M dwarf 0.1-0.5 in visible light, above 1 if photons up to 1.1 µm are used [V-sec]** (Kiang 2007). Bodies from a red-star world need darker leaves (Kiang predicts pigments shift; the pigment choice is an owner question, our plants are green and violet-red). Tidally locked worlds (redtide: star always overhead at one point) allow permanent sail farms; dark worlds (rogue) make photosynthesis useless and the radiotrophic organ strong.

## 6. The vacuum
In the void there is no night if the body stays sunlit: 1361 W/m² [U: AM0 is listed as 1353 W/m² in the datasheets [V-sec]]. A 39 kg body with step 8 collects 0.5 × 1.27 m² × 20 % × 1361 = **172 W, three times its rest [C]**, all the time. **In the void the sail becomes the best food source; on a planet it is a supplement.** Heat decides it: sail of 0.63 m² absorbs about 772 W; after turning 172 W into food and radiating from both sides (emissivity 0.9), it balances near 311 K (38 °C) [C]. So the solar organ doubles as a radiator; it must also *fold* when not needed.

| Trait | Pressure | Radiation | Cold | Energy | Water |
|---|---|---|---|---|---|
| Rock armour / sealed shell (G68) | partial: seals, not stiff | **shields** | some | — | stops loss |
| Tun cyst (A87, A92) | **dormant survival**: tardigrades survived space (FOTON-M3 2007) [V-sec] | partly | yes | none needed | cryptobiosis: none |
| Radiotrophic organ (A87) | — | feeds on it? *Cladosporium* on the ISS grew 1.21 ± 0.37 times faster than control [V-sec]; energy harvest is a hypothesis: **stretched** | — | small at Oklo, strong in belts | — |
| Cryo gland antifreeze (A85) | — | — | **yes** | — | no |
| Solar organ (step 8) | — | — | warm in sun | **main** | — |
| Photosynthesis steps 2-7 | — | no (hurt by UV) | — | too little (4 % × 1.14 m² × 1361 = 62 W, 1.2× rest in sunlight, zero in shadow) | need water |
| Air sacs / gas bladder + mechanical skin (new) | **counter-pressure skin**: woven collagen that squeezes the body (like a pressure suit) | — | — | — | slows boiling |
| Recycling gut (new) | — | — | — | closes the water loop | **yes** |

**Alternatives to the sail** the owner hinted at ("another way?"):
1. **Tun path** (exists): sleep through it, wake at a planet. No energy needed. The cheapest; the player skips time.
2. **Radiotrophic path**: eats radiation belts; strong near a star's flare or a hot rock.
3. **Symbiont hull**: a living ship of many creatures that photosynthesise (A12 biotech lineage), so the player is a passenger; the army becomes the hull.
4. **Burrower path**: not exposed at all; live inside ice or rock (ARC-PLAN "Burrower").
5. **Sail as a solar *sail*** (light pressure): real but tiny; propulsion for the space stage, not energy.

Default proposal: the solar organ is the **active** way, the tun cyst is the **sleep** way, the radiotrophic organ is the **dark** way. All three set the same tolerance vector axes (`docs/ARC-PLAN.md` §1.1: medium, pressure, temperature, radiation, food base), and each alone covers only part, so a void species needs two or three (the void-adapted trait A92).

## 7. Builds (from the formulas above)
M and h are example bodies [C]. k_m = 1 here. Day energy: 50 % of the day walking, K_move 20. Food = day energy ÷ food value. Sprint already includes K_run.

| # | Build | M kg | h m | walk / sprint | Rest W | MJ/day | Eats per game day | Sun share | Notes |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Scout** | 12 | 0.55 | 1.2 / 4.9 | 22 | 2.9 | 0.6 kg insects | 0 | cheap in food, seen late; reveals map; loses to any fighter |
| 2 | **Pack hunter** | 45 | 0.65 | 1.3 / 4.7 | 59 | 8.1 | 1.3 kg meat | 0 | one 40 kg kill lasts it ~15 days; it can feed friends |
| 3 | **Grazer herd** | 120 | 0.95 | 1.5 / 5.0 | 123 | 17.0 | 8.5 kg grass | 0 | slow meal, safe in numbers |
| 4 | **Browser giant** | 900 | 2.2 | 2.3 / 5.4 | 559 | 79 | 39 kg leaves | 0 | reaches high food; big target |
| 5 | **Seed/fruit forager** | 18 | 0.45 | 1.1 / 3.8 | 30 | 4.0 | 1.7 kg fruit | 0 | best energy per bite in season, hungry winter |
| 6 | **Thrower** (1A/1D) | 80 | 0.75 | 1.4 / 3.9 | 91 | 12.6 | 3.6 kg mix | 0 | arms add mass and cost; stands still to aim |
| 7 | **Heavy artillery** (2C tail lever) | 1500 | 1.6 | 2.0 / 3.6 | 819 | 127 | 63 kg leaves | 0 | 63 kg a day limits where it can go; needs a supply friend |
| 8 | **Tank** | 350 | 0.6 | 1.2 / 2.5 | 275 | 42 | 21 kg grass | 0 | slowest sprint, plates |
| 9 | **Scavenger** | 40 | 0.8 | 1.4 / 4.7 | 54 | 7.2 | 1.4 kg carrion | 0 | follows hunters and giants |
| 10 | **Spitter** | 35 | 0.5 | 1.1 / 3.4 | 49 | 6.8 | 1.9 kg mix | 0 | glands +3 % each |
| 11 | **Sail basker** (step 5) | 39 | 0.36 | 0.9 / 2.1 | 53 | 7.8 | 1.4 kg insects | 7 % (0.6 MJ) of day energy | half the food of a runner if it sits; slow; noon exposed |
| 12 | **Garden wader** (step 3) | 60 | 0.6 | 1.2 / 2.6 | 73 | 10.3 | 2.9 kg mix | 2 % | water bound |
| 13 | **Cold grazer with crest** (step 4) | 120 | 0.8 | 1.4 / 3.9 | 123 | 17.4 | 8.4 kg grass | 4 % | morning warm-up |
| 14 | **Solar lineage** (step 8) | 39 | 0.5 | 1.1 / 3.4 | 93 (+75 %) | 11.1 | 2.1 kg mix | 35 % | in space it feeds itself |
| 15 | **Void swarm** (tun cyst + radiotrophic) | 1 | 0.15 | 0.6 / — | 3 | — | none asleep | — | passengers on ships |

Reading: a scout costs 1/43 of artillery per day; a **balanced army of 6** (2 grazers, 1 hunter, 1 scout, 1 thrower, 1 scavenger) costs about 65 MJ per game day, of which the grazers (34 MJ) find their own food and the rest (31 MJ) must be found by the player or friends. A 40 kg carcass (120 MJ) feeds that remainder for 4 days. These are the numbers the balance study checks (T8).

## 8. Plan
### 8.1 Order: after M3 is merged and A108 is in
M3 edits `stage_world.c` steering and takes `CP_STAGE_VERSION` 4; A108 takes snapshot 17. Nothing here starts before both, and WIP ≤ 3 branches applies.

| Step | Content | Files | Snapshot / version |
|---|---|---|---|
| 0 | Measure only: mass and h of every body in C against the GDScript values, find why B's radius differs (0.64 or 0.85) | `tools/`, report | none |
| 1 | Mass, leg length and muscle share in the profile (computed, not used) | `stage_genome.c`, `combat.h`, `steer.h`, new `body_phys.c`, godot extension, stats tile (A115) | snapshot **18**, genome hash changes |
| 2 | Speed formula with a switch (`motion.body_speed` 0 = today) | `stage_world.c`, `world.h` motion, `steer.c` | `CP_STAGE_VERSION` **5** |
| 3 | Metabolism and the food meter in own-body units; hunger effects; fat | `stage_social.c` food, new `metabolism.c` | snapshot 19, 1 event (hunger) |
| 4 | Plant eating, gut, diet from mouth and gut | `stage_social.c`, `stage_parts.c`, `climate` veg lookup, art of plants (B, art weak models) | snapshot 20, 1 event (graze); genome: gut levels (part ids) |
| 5 | Friends eat and starve (after A108) | `stage_social.c`, `pack-defend` | snapshot 21 |
| 6 | Photosynthesis steps 1-5, light factor from climate and `daylight` | `metabolism.c`, parts, studio, sky input | snapshot 22 |
| 7 | Step 6-7; season cycle; other stars (lookup for ARC) | same | snapshot 23 |
| 8 | Solar organ (legendary, A87), void ledger flags (ARC 1.1) | `ledger.h`, `lineage.c` | snapshot 24 |

Each step: one brief, one owner test in the tracker, its own worktree; event ids and snapshots are re-checked in `STATUS.md` when the brief is written (a numbered guess here is a reservation, not a fact). Snapshots are exact-version, so old saves break at each bump (accepted today). Terrain version 5 is not touched.

### 8.2 UI (visual only)
Stats tile rows (A115): "walk, top speed, daily food, sun share, hunger time" from C getters, never re-implemented. Hunger as a belly shape, not a warning pop-up. Light meter: the creature's skin brightens when earning.

### 8.3 Balance study method
1. Bot runs on Star massif: seeds 1..5, 3 game days each (`make godot-loop-score` bot or the headless C bot), the **15 builds of §7** as genomes.
2. Record: time hungry (< 30), meals per day, km walked, kills, DNA, deaths, friends kept, time to first evolve.
3. Pass band: every build eats on **at least two biomes**; hungry time 0-25 %; no diet's DNA per hour above 1.5× the median; the fastest build's speed < 2.5× the slowest; photosynthesis step 8 < 60 % of day energy outside the void.
4. Change **one multiplier per run**: K_move, then food values, then gut shares, then K_run, then sun factors (§8.4). Never two at once.
5. Report a table and a fixed-seed replay hash, so a rerun proves the numbers.

### 8.4 Tests (name → what it proves)
| Test | Checks |
|---|---|
| T1 body_phys | C mass/h within 2 % of the GDScript analysis for all bodies in `game/data`, exactly equal after a save-load |
| T2 speed_table | The table in §2.3 from the C function; walk Fr, sprint order; **timid prey must not outrun the player's walk** (existing winnability) |
| T3 diet_balance | 15 builds each find enough food on 2 biomes; plant values are the only tuned input |
| T4 move_cost | Half-day walking costs 30-70 % of rest; no build starves in the first 20 min |
| T5 organs | Every organ's cost appears; no organ makes a body cheaper |
| T6 sun_table | The §5.2 table from C; night, canopy, depth and fog factors; a still body earns, a running one half |
| T7 forgiving | Starving never kills; a new game player never sees hunger before 20 min |
| T8 army | 6-creature armies of every mix survive a 5-game-day trip by their own feeding; carnivore/grazer ratio |
| T9 replay | Same seed and inputs: identical hash on native and WASM; snapshot round trip |
| Suites | combat, stage, steering (M3 golden), creature-fit, genome round trip, `loop-score` targets, `godot-test` |

### 8.5 Tune in this order
K_run (feel) → walk 0.24 or 0.25 → food values → K_move → hunger effects → gut percentages → diet scarcity per biome → photosynthesis share → friend feeding.

### 8.6 Risks
| Risk | Guard |
|---|---|
| Speed change breaks every evidence video, winnability and owner's sense of "feels right" | step 2 behind a switch, A/B side by side in the lab first (A60) |
| Formula sum is too many small numbers; the owner can't read it | tile shows five words, the plan shows the rest; one tune at a time |
| Photosynthesis as an invisible win button or a joke | §8.3 pass band; legendary slot; night and folding sail |
| Vegetarian has nothing to eat today: the game has **no plant eating** | it is step 4 and the first visible improvement; must not slip |
| 15 free part ids and a 64-bit mask; new organs of A85-A92 want them too | 3 ids here; a mask widening is its own snapshot decision |
| 10 % lore pyramid vs "everyone is an omnivore" food | use the spawn weights; grazer share in the meadow stays ~8 % each |
| Floats or libm differences native/WASM | table-driven; T9 |
| Adult loses run speed | question 2 |
| Seasons not in the canon clock | question 10 |
| M3 and A108 in the same files | strictly after both |
| Our mass model (1000 kg/m³, volume) makes 39 kg for a 1.3 m starter and 6.2 t for the adult | step 0 measures; the owner can scale mass later (`mass_k`) |

## 9. Owner questions (defaults in bold; silence is not approval)
1. **Speed from leg length instead of body radius?** Default: **yes, behind a switch, A/B first.**
2. Does mass limit top speed (Hirt), and short or thin legs limit it too, so the adult runs 3.7 instead of 6.0 m/s? Default: **yes, softened: never below 70 % of today's run for a body that already exists (adult 4.2).** This changes G78.
3. Gravity: code 9.81, canon 1.05 g. Default: **keep 9.81 until the space stage; change nothing.**
4. Sprint multiplier K_run 0.55, the value the gait code already uses? Default: **yes, tune by feel.**
5. Warm- or cold-blooded rest cost (a cheap, slow, sun-heated creature costing ~1/10)? Default: **everyone warm-blooded in v1; cold-blooded is a later trait linked to the sail.**
6. Movement cost scale K_move 20 (half a day walking ≈ +45 % food)? Default: **20, tuned in T4.**
7. Hunger: slow down (no death), as you leaned; may a starving bonded friend leave? Default: **yes, leaves, never dies.**
8. Do friends eat from their own meter, with gift and carcass feeding? Default: **yes, with self-grazing where their food grows.**
9. Do friends that cannot eat the local food refuse to follow there? Default: **they warn first, then stay behind.**
10. Season length for food: a cycle of 12 game days (4 h of play)? Default: **yes, cosmetics and food only, weather later.**
11. Diet is decided by mouth + gut and can change by evolving? Default: **yes; the menu never asks.**
12. Grazers and browsers: is eating a long hold (20-30 s), or a tap with regrowth? Default: **tap and chew while moving slowly, regrowth per cell.**
13. Photosynthesis: 8 steps on one part, reaching step 8 only by a secret? Default: **yes.**
14. Is the solar organ allowed to power a burst (beam or dash)? Default: **dash of light, a beam only if the laser crystal (A87) is not carried.**
15. "Perhaps become larger" by the sun: the numbers say it cannot on a planet. Accept as "grow slowly in full sun over days" (stretched, A91) or leave out? Default: **leave out on the planet; allow in the void.**
16. Plant colour on other stars (red star → darker sails)? Default: **pigment picked per star, free to the art.**
17. Void path: which of the three (sun organ, tun, radiotrophic) is the v1? Default: **tun as the sleep path first (A92), the solar organ later.**
18. Retain today's food meter while building (no gameplay change until T4 passes)? Default: **yes.**

## 10. Sources and status
| Ref | Claim used | Status |
|---|---|---|
| Taylor, Heglund & Maloiy 1982, [JEB 97:1](https://doi.org/10.1242/jeb.97.1.1) | 10.7·M^−0.316·v + 6.03·M^−0.303 W/kg; 62 species | [V] abstract read |
| Hirt et al. 2017, [doi](https://doi.org/10.1038/s41559-017-0241-4), [Suppl. Table 4](https://media.springernature.com/original/springer-static/esm/art%3A10.1038%2Fs41559-017-0241-4/MediaObjects/41559_2017_241_MOESM1_ESM.pdf) | running: 25.5, 0.26, 22, −0.6 (km/h) | [V] table read |
| Weyand et al. 2000, [doi](https://doi.org/10.1152/jappl.2000.89.5.1991) | force not swing time; 6.2-11.1 m/s; 1.76-2.30 W_b | [V] abstract; 0.37 s [U], 0.36-0.40 s [V-sec] |
| Pontzer 2007, [doi](https://doi.org/10.1242/jeb.002246) | inverse hip height, 98 % | [V] abstract; exact equation not read |
| Kozma & Pontzer, [PDF](https://cob.silverchair.com/jeb/article-pdf/doi/10.1242/jeb.234567/2081418/jeb234567.pdf) | climbing about 10 % | [V-sec] |
| Wilson 2018, [doi](https://doi.org/10.1038/nature25479); Usherwood 2005, [doi](https://doi.org/10.1038/438753a) | predator/prey muscle and turning; greyhound | [V] abstracts |
| Weibel 2004, [doi](https://doi.org/10.1016/j.resp.2004.01.006) | maximal rate M^0.872 | [V] abstract |
| Clarke 2010, [doi](https://doi.org/10.1111/j.1365-2656.2010.01672.x); Nagy 1999, [doi](https://doi.org/10.1146/annurev.nutr.19.1.247) | BMR exponent varies; field rates M^0.734 | [V] abstracts; not used directly |
| Kleiber 70 kcal/kg^0.75 | 3.4 W | [U] constant (3.5·M^0.74 quoted [V-sec]) |
| Alexander & Jayes 1983, [doi](https://doi.org/10.1111/j.1469-7998.1983.tb04266.x); Usherwood 2005 review [PMC1617162](https://pmc.ncbi.nlm.nih.gov/articles/PMC1617162) (K, W); Kram 1997, [JEB](https://cob.silverchair.com/jeb/article/200/4/821/7425/Effect-of-reduced-gravity-on-the-preferred-walk) | same-Froude rule, Fr 0.5 | [V-sec]; trot-gallop 2-3 [U] |
| Clauss 2007, [doi](https://doi.org/10.1016/j.cbpa.2007.05.024) | gut M^1.06, retention M^0.04-0.14 | [V] |
| Zhu, Long & Ort 2008 | 4.6 % C3, 6 % C4 | [V-sec, several](https://experts.illinois.edu/en/publications/what-is-the-maximum-efficiency-with-which-photosynthesis-can-conv/) |
| Christa 2014, [doi](https://doi.org/10.1098/rspb.2013.2493) | *Elysia* fixes CO2, survives without photosynthesis | [V] abstract |
| Graham 2013, [JEB](https://cob.silverchair.com/jeb/article-split/216/3/452/11959/Intracapsular-algae-provide-fixed-carbon-to); Burns 2020, [Frontiers](https://www.frontiersin.org/articles/10.3389/fmicb.2020.01815) | salamander alga, disputed | [V] 2013 abstract; [V-sec] 2020 |
| Falkowski 1984, [OSTI](https://www.osti.gov/biblio/5932101) | corals full respiration at high light | [V-sec] |
| Hamster-cell chloroplasts 2024, [U-Tokyo](https://www.u-tokyo.ac.jp/focus/en/press/z0508_00375.html) | two days of electron transport | [V-sec] |
| Turnbull estimate, [Live Science](https://www.livescience.com/what-if-humans-had-green-skin-photosynthesis.html) | 1 % of a person | [V-sec] |
| Kiang 2007, [arXiv](https://arxiv.org/abs/astro-ph/0701391) | M-dwarf productivity | [V-sec] abstract |
| Cladosporium ISS, [PMC9294542](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9294542/) | 1.21 ± 0.37 growth | [V-sec] |
| Hornet cuticle, [doi](https://doi.org/10.1007/s00114-010-0728-1) | solar harvesting hypothesis | [V] abstract |
| Tardigrade, [doi](https://doi.org/10.1016/j.cub.2008.06.048) | space survival | [V-sec] title only; A92 |
| Space cells, [Spectrolab](https://www.spectrolab.com/photovoltaics/XTJ_Prime_Data_Sheet_7-28-2016.pdf) | 30.7 % | [V-sec] |
| PAR attenuation K, [table](https://zenodo.org/records/20209053/files/table.html) | 0.041, 0.132, 0.163 /m | [V-sec] |
| CAM water use, [Photo3](https://arxiv.org/pdf/1804.10667) | 2-6× C3 | [V-sec] |
| Organ rates, [BioNumbers](https://bionumbers.hms.harvard.edu/bionumber.aspx?id=100723) | brain 20 % | [V-sec] |
| Insolation 250 W/m² day mean | island mean | [U] |
