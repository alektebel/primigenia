# Growth loop: the minute-to-minute loop and the body that grows from it (Opus, 2026-11-30)

Status: **plan, 2026-11-30. Nothing here is approved to build.** Opus planner, no code. Briefs GL-0..GL-6 get written at launch (§6).
Pillars: **1** (befriend or kill, both fun), **6** (your body, your rules), **4** (exploration pulls you), **3** (the pack is yours).

Owner, 2026-11-30: "what we need now is to take care of the attack/befriend loop in order for it to be rewarding, and the landmark/storytelling, relating to what we have been talking. user should start very small with legs, a mouth and eyes, and work its way towards a creature more complex each time. we need to design carefully this growing pattern so that the user can actually have fun interacting with other creatures and exploring".

How to read numbers: **[A..]** owner decision in `docs/DESIGN.md`; **[code]** read from main 65ad7740; **[atlas]** `docs/plans/world-atlas.md` rev 2; **[T]** `docs/plans/topography.md` rev 3; **[FL]** `docs/plans/first-loop.md`; **[S]** a starting value, checked by the test named in §5. Every [S] moves when the paper curve or the bot curve says so.

## 0. Summary
1. **The loop is meet → read → choose → reward → use**, about 2-4 minutes per creature. Fight, befriend, observe and avoid each pay something, and each payoff ends on the same shaped "reward beat" (§1.3) so neither path feels second-best.
2. **Fighting gives body; befriending gives voice and company.** Kills pay parts and organs from the species' full table, DNA, and the diet and weakness facts. Befriending pays the species' one signature part, its motif, a packmate and the behaviour fact (A25, A204). Total value is equal by design (§1.2).
3. **Six body stages, five evolutions** on the 7.9 h main path. Each evolution raises a **complexity budget** (4 → 6 → 8 → 10 → 12 → 14 points [S]), so the body always has room for **about one more thing than last time**, while the gene library of parts you own grows much faster. Choosing what to wear is the game (§2.3).
4. **Two progress bars, two kinds of play:** the **body stage** follows DNA total (everything pays DNA; it never goes down, G23); **Awakening** follows species understood (looking pays; A201). The ending reads Awakening and phrases only (A204).
5. **Every stage has a pull landmark, a new verb that changes travel, and a story beat**, told without words (§3).
6. **The first new part arrives by minute 3, the first one is worn by minute 6, the first evolution happens at minute 11, the first song phrase with a world effect comes at minute 13, and the valley is behind you by minute 20** (§4).
7. **Test it on paper first, then with bots, then with the owner** (§5). The build order makes this loop fun **in the alpha valley** before any atlas content (§6).

## 1. The core loop at the minute scale
### 1.1 The five steps
| Step | What the player does | What the game shows | Systems (exists / planned) |
|---|---|---|---|
| **Meet** | hears a call, sees a shape over a rise, finds tracks or a carcass | a direction ripple; a "?" entry with an arrow (no marker, A154) | calls AT-4; journal AT-3 |
| **Read** | watches for 10-60 s: does it flee, graze, threaten, hunt? | the info card fills line by line with ink: temperament on its reaction, diet when it eats, body cues (an oily sheen, a shell) hint at the weakness | info card `ui/info-card` (finished, waiting); facts in C AT-3 part 2; cues CR-4 |
| **Choose** | fight, befriend, observe or avoid (§1.2) | nothing forces a choice; the card's ring shows how close a bond is | face-off [A164], song echo LL-1, observe, flee |
| **Reward** | gets the payoff | the reward beat (§1.3): a sting, the ink fill, a reward card at the bottom | DNA events [code], part found [code], bond [code] |
| **Use** | wears the part at the nest, recruits the friend, plays the phrase in the world, reads the journal | complexity bar, slot portraits, phrase effect, Awakening count | nest edit [code], slots FL7 [code], phrases AT-4, journal AT-3 |

The loop closes when **the reward changes the next meeting**: a new part opens a fight you could not win, a packmate takes a role you lacked, a motif completes a phrase that opens a place, a fact tells you where a species is weak.

### 1.2 The four choices, and why each one pays
| | **Fight** | **Befriend** (song duel) | **Observe** | **Avoid** |
|---|---|---|---|---|
| Feel | face-off: read the wind-up, dodge, punish; hit-stop, flinch, weak-hit spark | rhythm: Perfect bursts, the creature mirrors you with a head bob, the trust ring fills | stealth: stay unnoticed within 15 m, watch the thing it is known for | tension: escape a must-flee creature; it gives up at the lock range |
| Tangible gain | **parts and organs** from its full victim table; DNA; **diet** (stomach of the carcass) and **weakness** (first weak hit) facts | its **signature part** (one per species, A25); its **motif**; a **packmate**; the **behaviour** fact; DNA | **habitat, diet, behaviour** facts at no risk; its **motif** by close observation (3 calls, then one echo, atlas §6.1) | **temperament and behaviour** facts (you saw its signature move and survived) |
| New capability | a new attack or organ to wear (bite → spines → charge → spray...) | a packmate with a role; a motif toward a family phrase that acts on the world | knowing where to strike and where it lives; phrases without a fight | a route around; you come back stronger, and the journal says when it sleeps |
| DNA today [code] | kill 6, carcass 3, part duplicate cost/4 | bond 8, ally 20 | seen 3 | none |
| DNA proposed [S] | kill 6 × tier, carcass 3 × tier | bond 8 × tier, ally 20 × tier | seen 3, each new fact 2 | escape a must-flee 10 |

**Tier multiplier [S]:** easy ×1, fair ×2, hard ×3, must-flee or old one ×5. Without it DNA flattens out after the valley and later species feel cheap.

**Equal in value, different in kind (pillar 1).** Over a full play the two paths must give the same DNA total within ±15 % and reach every stage within ±10 % of the same minute (bot test GL-B3, §5). They differ in what the body becomes: a hunter carries more organs and attacks; a befriender carries a bigger voice and a bigger pack. Both reach the ending: a hunter learns motifs by observing and out-singing (atlas §6.1).

**The species' parts split [S]:** each species keeps its 6-entry victim table [code `stage_parts.c`]. Its **signature part** (today Rondo `romo`, Zancuda `zanca`, Espinodo `pua`...) comes from befriending, and also from killing. The **other entries** (organs included) come only from killing, carcasses and fossils. So a befriender gets the iconic part of each friend, and a hunter gets variety.

### 1.3 The reward beat (same shape for both paths)
Every payoff plays a 1.2-1.6 s beat with the same four parts, so kill and bond feel equally finished:

| Part | Fight | Befriend |
|---|---|---|
| 1. Release (0-0.3 s) | final hit-stop 80 ms, rout or collapse | the last Perfect, the creature's bond hop |
| 2. Sting (0.2-0.8 s) | a low percussive sting in the key of the current site | a melodic sting: the creature's motif played back to you |
| 3. Ink (0.4-1.0 s) | the facts learned ink in on the card (diet, weakness) | the facts ink in (behaviour, motif) |
| 4. Card (0.8-1.6 s) | a bottom card: the part found, or "+12 DNA" | a bottom card: the signature part, the motif, "U to recruit" |

UI motion follows the Emil rules: ease-out, ≤ 250 ms per element, no animation on keyboard actions, never from scale 0. **Rule: a reward beat never plays twice within 4 s;** the second queues, so a fast multi-kill still reads.

### 1.4 The reward schedule
Three sizes of "something new". Targets for the main path [S, GL-B1]:

| Size | What counts | Target gap | Danger if over |
|---|---|---|---|
| **Small** | a DNA pop, a fact inked, a new call heard, a carcass eaten, a shard | every 1-2 min | 3 min |
| **Medium** | a part or organ found, a motif learned, a packmate recruited, a species understood | first one ≤ 3 min; every 4-6 min in hour 1; every 8-12 min after | 10 min (G71 says 10-15 for cheap secrets; we want tighter) |
| **Big** | an evolution, a family phrase, a new verb, a new site reached, an old one met | E1 at 11 min, then every 30-45 min | 60 min |

**Counts that make it add up** (main path 474 min [T]): about 150 facts (30 species × 5) = one every 3 min; about 20 parts owned, 20 motifs, 10 packmates and 30 understood species = 80 medium rewards, one every 6 min; 5 evolutions, 6 phrases, 6 new verbs and 5 sites = 22 big rewards, one every 22 min. Front-loaded on purpose (§4).

## 2. The growth curve
### 2.1 Two bars
- **Body stage (1-6)** rises when **DNA total** passes a threshold and you then press Evolve at a nest. DNA total only rises (G23) [code `dna_total`], so **spending never slows growth**; spending uses the separate **balance** [code `dna_balance`]. This is the Spore bar, with the split the core already has.
- **Awakening (1-5)** rises with species understood: 5 / 12 / 20 / 30 [atlas §7.1]. It gives pack capacity, the 5-note voice and faster reading, and gates the ending.
- They are separate so a player who fights more grows the body faster, and one who watches more grows the mind faster. Neither path stalls the other bar for long, because every action pays some DNA and some facts.

### 2.2 The stages
Times are on the 7.9 h main path (valley, desert, canyon, Ojal basin, south shore, crater) [T §3.2]. DNA thresholds are [S]: GL-0's paper curve fits them to the bot's measured DNA per minute.

| | **S1 Hatchling** | **S2 Juvenile** | **S3 Wanderer** | **S4 Ranger** | **S5 Climber** | **S6 Elder** |
|---|---|---|---|---|---|---|
| Evolve at (main path) | start | **E1 ~0:11**, home nest | **E2 ~1:05**, first new nest, ring 1 (A145) | **E3 ~2:30**, canyon edge | **E4 ~4:00**, forest | **E5 ~5:45**, south shore |
| DNA total to unlock [S] | 0 | 100 | 400 | 900 | 1,600 | 2,500 |
| Complexity budget [S] | **4** | **6** | **8** | **10** | **12** | **14** |
| Typical body | 2 leg pairs, a mouth, a pair of eyes | + spines or a sour-spit mouth | + horns or acid spray, a water sac, a voice crest | + sling arm or claws, tremor feet or better eyes | + grip arms, glide membrane | + fins or heavy hide, a second voice organ, an optional legendary (4 points + slot) |
| Parts owned (library) | 3-4 | 5-7 | 8-11 | 12-15 | 16-19 | 20-24 |
| New verbs | bite, sprint, eat, dig, sing 3 notes, recruit | **spine volley or sour spit** (first ranged), push a boulder; ***Low step*** leads grazers (first world phrase) | **charge** (horns) or **acid spray**; **drink and carry water**; **tremor sense** (stand still, ripples); **5-note voice** (Awakening 2 + crest) | **throw** (sling arm); **out-sing** stalkers; ***Echo*** shows hollows; read weakness cues from 40 m | **grip-climb** the canopy road; **first glide** off the giant tree; ***Rattle*** reveals ambushers; **8-note voice** | **swim** the shallows; ***Hail*** rides a Globo; ***Tide***; the army |
| Places that open (soft gates, one exposure meter [A195]) | the valley | the pass (pit, rocks or *Low step*, A204); ring 1 with the starter body: desert edge, badlands, forest edge | desert by day (water sac, or dusk travel); dune sea (tremor feet, or stop-go) | canyon floor under stones (cover, night, rim); a far view of the Oklo glow | Ojal basin canopy (grip arms, or daytime floor); cliffs by glide | reef shallows (fins, or the low-tide causeway); the sky corridor (*Hail*) |
| Reachable or befriendable species | Rondo, Zancuda, Espinodo scouts and guards, Garfio (hard alone), Babosa; the old Coloso (must-flee straight) | + Alfombrilla, Acechalunas at night | Odrero, Trampero, Vinagrón (fair with the pack), Saltarroca | Hondero, Ecolumbre, Merodeador in caves, Zancarril | Ojal, Alula, Aguijón, Tejedora (rare), the dusk swarm (hard) | Sombra de la Marea, Arponera, Sifón, Corona; Globo (hard, no longer must-flee) |
| Understood at stage end [atlas §7.3] | 2-4 | 4-8 | 8-12 | 13-18 | 19-24 | 25-30+ |
| Pack field (A185, A186) | 3 siblings | 3 | 4 | 5 | 6 (gated by the frame check) | 8 (gated) |
| Fight mix easy/fair/hard/must-flee (A194) | 45/35/15/5 | 45/35/15/5 | 40/38/17/5 | 30/40/22/8 | 25/38/27/10 | 20/35/35/10, then 60/25/10/5 near the crater |
| Pull landmark (§3.1) | crater rim; the grey needle and the Coloso in the notch | the pass reveal: volcano plume, the moving dune's plume | the rock arch; the dark canyon slit | Oklo glow at night; emergent trees to the west | the giant tree at the spring; the sea and the islet from its top | the islet herd; the crater ring from a Globo |

**Why five evolutions:** fewer than 4 leaves 90-minute stretches with no big body change; more than 6 makes each evolution small, and with a new nest each time (A145) the map fills with nests faster than the player cares. Five on the main path and a sixth optional one in the 100 % game (S7, budget 16 [S], for players who explore everything) keeps the owner's 5-7.

### 2.3 Where parts come from
| Source | What | When it is the main source | Exists? |
|---|---|---|---|
| **Kill** | one part from the victim table; **the first kill of each species always drops** a part you do not own, preferring one you could wear now by a swap [S] (the scout's 1-point `fauces` at S1); later kills 20 % (Garfio 35 %) with a pity drop after 4 dry kills [code] | the fighter's whole game | roll and pity [code]; first-kill guarantee new (GL-2) |
| **Befriend** | the species' signature part, once per species, on first bond [code `cp_stage_parts_ally`] | the befriender's whole game | yes [code] |
| **Carcass** | eating any carcass you did not kill (a hunt you witnessed, A198) rolls its table at 10 % [S] | scavengers; the ecosystem pays | source exists [code `CP_PART_CARCASS`], roll new |
| **Fossils and old carcasses** | 8 nodes around each nest, one part each, plus recipe clues [code]; each new nest seeds its own 8 [S] | the explorer; every resettle | valley nodes [code]; per-nest seeding new |
| **Raider nest** | the nest's part on breaking it (spines, FL2) | the prologue | yes [code] |
| **Landmarks** | one organ per site, at its hollow (atlas §5.1); a legendary at its secret (A87) | stage goals | atlas, after the alpha |
| **Old ones** | a large carcass (food, DNA ×5) or a strong packmate; no unique part (A201: never a gate) | 100 % | atlas W6 |

### 2.4 The creator constraint
A part you own stays in your **gene library forever** [code: `owned` is never cleared]. The body you wear is limited by the **complexity budget**:

| Part kind | Points [S] | Examples [code `parts.json`] |
|---|---|---|
| a leg pair, a mouth, an eye pair, an ear or antenna, a cosmetic detail | 1 | `pata`, `pico`, `fauces`, `romo`, `ojo`, `oreja` |
| a weapon or a sense organ | 2 | `pua`, `cuerno`, `asta`, `tail_spike`, `sac_spitter`, `cresta`, `eye_stalk` |
| a travel organ or arms | 3 | `wing_glider`, `arm_grasper`, `aleta`, grip arms |
| a legendary organ | 4, plus its own slot (A87) | lasing crystal |

Trade-offs beyond points, from rules that exist or are accepted:
- **Mass:** each part adds mass. Mass costs acceleration, turning and stamina, not top speed, and raises food need ∝ mass^0.75 (G78, A118). Heavy hide or plates make you slow to turn and weak to acid (combat-roles §3.2).
- **Voice:** each extra voice organ widens the song (3 → 5 → 8 notes, loop-lab §4.1) and costs energy per phrase sung [S: 2 % of the energy bar per phrase per voice organ].
- **Legendary:** +50-100 % constant calorie burn and a long cooldown (A87). One at a time.
- **Diet:** a carnivore mouth changes what you can eat and which recipes work [code `stage_genome.c`].
- **Size:** bought with DNA in rising steps (G78); each stage raises the maximum size by about 15 % [S].

**DNA buys, the budget limits.** The balance buys new parts (catalogue cost 5-30 [code]) and levels (cost × 2^level, levels 1-5 [code]). **The maximum part level equals the body stage** [S], so DNA cannot make a hatchling's bite a level-5 bite.

**Molt and Evolve [S, owner question 3].** Today every change to parts calls `cp_stage_evolve` and starts a generation [code `cp_stage_edit`]. With a new nest per evolution (A145), that would spray nests. Proposal:
- **Molt** (at any nest, any time): swap what you wear inside the current budget; pay DNA only for parts or levels not yet bought; no new generation, no new nest, no cousin.
- **Evolve** (at a nest, once the DNA threshold is passed): the stage goes up, the budget grows by 2, a new generation starts, the old form stays as cousins (A13), you settle a new nest and hatch with 3 allies of the new form (A145, A146, A174).

### 2.5 The "new verb" moments
Each one changes how you see or cross the island, not only how you fight. Each gets a short, earned moment, never a cutscene (atlas §11):

| Moment | When | What changes | How it is staged |
|---|---|---|---|
| **First song answered** | ~1 min | you learn your voice does something | a sibling answers your 3 notes; no prompt |
| **First ranged hit** | ~11 min (E1) | you can hit what you cannot reach | spines hit the scout across a gap |
| **First world phrase** | ~13 min | the song moves the world | *Low step*: the Rondo herd falls in behind you; then the Coloso turns and follows it off the pass |
| **The pass reveal** | ~20 min | the island is huge and alive | 12 s camera rise (atlas AT-9); then control returns at the lip |
| **First far landmark resolved** | S3, with eyes level 2 | landmarks get detail as your eyes improve | the Oklo glow becomes a shape you can walk to (§7 Q9) |
| **First tremor read** | S3 | you see through sand | stand still on the dune sea: ripples show the worm |
| **First canopy climb** | S5 | the forest gets a second floor | grip arms up the giant tree's trunk at the spring |
| **First glide** | S5, from the giant tree top | distance stops being a walk | the sea, the islet and the crater all in view at once; the glide lands you toward the south shore |
| **First Globo ride** | S6 | the sky is a road | *Hail* at dusk; Globo lifts you along its corridor over the island you crossed (A203) |

## 3. Landmarks and the story, tied to growth
### 3.1 One pull per stage
Each stage has one landmark you **see** far off, **hear** (calls carry 1.6-2× farther in the thick air on still dawns [atlas F4]) and **reach** once you have grown the right thing (A154: far landmark, mid places, near food).

| Stage | Seen | Heard | Reached with | What is there |
|---|---|---|---|---|
| S1 | the crater rim from the nest; the grey needle through the notch | the old Coloso's low hum from the pass | a phrase, a pit or rocks | the pass (A204) |
| S2 | from the pass lip: the volcano plume, the moving dune's sand plume, Globos at dusk | the dawn chorus, many "?" at once | the starter body (ring 1) | the desert edge and its rock arch (shade, water) |
| S3 | the dark slit of the canyon mouth from the badlands | boulders cracking (Hondero) | a water sac or dusk travel | the canyon and its echo gorge |
| S4 | the Oklo glow at night; the emergent trees far west | the Ojal dusk rattle | cover, night, or the rim | the Oklo site (v1 legendary) and the road west |
| S5 | the giant tree above the canopy | Ojal swarm at dusk | grip arms (or the daytime floor) | the spring; from the top, the sea and the islet |
| S6 | the islet and its Coloso herd; the crater from the air | the Coloso herd's hum (the same as the exile's) | fins, the spring low-tide causeway, or *Hail* | the herd, then home |

### 3.2 The story beats, per stage (no dialogue, A195)
| Stage | Beat | What it says | Built from |
|---|---|---|---|
| S1 | you hatch beside siblings in fog; the crater rim on the skyline; a hum from the pass | something old is out there, and you are not alone | hatch, FL7 siblings |
| S1 | the old Coloso at the pass is scarred and alone | it was cast out | FL6, A204 |
| S2 | the first dawn past the pass: species call from every direction, the old ones lowest | the island is alive and you can learn every voice | atlas §10 |
| S2 | **a lone singer's bone** in the first fossil bed past the pass: a small skull with a big braincase | someone like you came this way | new: one of 4 "singer bones" [S], see below |
| S3 | regional forms: a sand-pale Garfio at the desert edge | the island shapes its species, as it shapes you | AT-5 variants |
| S3 | your first new nest; the valley nest is now cousins in your old form | your own history, on the map | A13, A145 |
| S4 | a second singer bone in the canyon echo gorge; the shards hum back to a phrase | the song and the sky are linked | atlas shards |
| S5 | the burnt band: a 400-year-old lava flow through the forest; the Ojal moved to the giant tree | the land decides who lives where | atlas §10 |
| S5 | a third singer bone at the giant tree's roots | the lone singer climbed too | new |
| S6 | the Coloso herd on the islet; sing *Low step* near it and it answers the exile's hum | some things that were broken can be answered | atlas (exile) + this plan |
| S6 | the fourth singer bone on the crater's ejecta ray, facing in | it was going home to sing | new |
| End | the fossil ring around the crater, all facing in; the lone singer at the centre, alone | it had no herd; you do | atlas §10 |
| End | you sing; every species you befriended arrives in the order you met them; the camera rises | the herd: the Band stage | A204 |

**The lone singer's trail** turns the atlas's single fossil into a thread the player follows across the whole stage. Four **singer bones** [S] lie on the main path, one per stage S2-S6 except S3. Each is a fossil node (exists [code]), and inspecting one plays **one note of an unfinished motif** and writes one journal line ("A small skull with a big braincase. It sang alone."). At the crater the four notes are the start of the motif you complete. It costs four fossil nodes, four journal lines and one motif. **No bone is ever a gate.**

**How meaning is carried without words:**
- **Music.** Each motif you learn adds a layer to the site's ambient bed (audio plan): the island literally sounds fuller as you grow.
- **Behaviour.** Creatures react to who you have become: grazers stop fleeing a gentle player, raiders stop raiding a strong one (pack-roles §9.1).
- **Camera.** Only the pass reveal, old-one entrances (≤ 4 s) and the ending take control (atlas §11).
- **Journal lines.** The only words (A22), unlocked by looking.
- **Cousins.** Every nest you leave becomes a village of your old forms (A13).

### 3.3 Tie to the Low Song and the ending (A204)
The ending opens at **30 species understood plus any 5 of 10 family phrases**. The growth curve puts the phrases at: *Low step* S2 (0:13), *Drum* or *Hush* S3 (~1:30), *Echo* S4 (~2:45), *Rattle* S5 (~4:30), *Hail* S6 (~5:30), *Tide* S6 (~6:30) [S]. That is 6 phrases on the main path, one spare. The voice grows on the same curve: 3 notes (S1-S2), 5 (S3, Awakening 2 + a crest), 8 (S5, two voice organs or one at level 3). The body stage is **not** a gate for the ending (§7 Q11).

## 4. The first 60 minutes, beat by beat
Times at 1× speed on the alpha valley. Bot bands are FL's [FL §8] where they exist; new rows are [S, GL-B2].

| Min | Beat | What the player feels | Reward (size) |
|---|---|---|---|
| 0:00 | Menu fly-in to the nest (A190); hatch with 3 siblings in fog; the crater rim and the needle visible; a low hum from the pass | small, safe, curious | — |
| 0:30 | a soft hum from a hollow 75 m away: the info card shows "Unknown species, ?" with an arrow | "what is that?" | call heard (S) |
| 1:00 | walk; tap Tab and sing 3 notes; a sibling answers | "I have a voice" | first song answered |
| 1:30 | **the raid:** an Espinodo scout grabs an egg; you and two siblings fight it (easy, ≥ 98 % [FL]) | alarm, then a quick win | DNA, temperament fact (S) |
| 2:30 | the scout drops the egg and dies; **first-kill drop: Espinodo's `fauces` jaws** (mouth, 1 point) | "I got something" | **first part (M), ≤ 3 min** |
| 3:00 | eat the carcass: diet fact | — | fact (S) |
| 3:00-5:00 | the grazers: slow approach, the sap reed gift, then **the song duel** (echo 3 notes, ~18 s for a good player [LL-1]) | concentration, rhythm, a small triumph | trust ring fills (S) |
| ~5:00 | **first bond:** Rondo's motif, its signature part `romo` (sour-spit mouth), behaviour fact; slots are full, so send a sibling home and press U | warmth; a choice of who comes | **motif, part, packmate (M ×3)** |
| 5:30-7:00 | back at the nest (15 s walk): **first Molt.** The budget is 4/4, so a new mouth means a swap: `fauces` (harder bite, carnivore) or `romo` (short sour spit, omnivore). Try both, pay the DNA, done | "my choice changes how I play" | **first part worn, ≤ 6 min** |
| 7:00-10:00 | the raider nest with the pack (fair, 50-75 % [FL]); spines found; +25 DNA. On the way, Zancuda at the spring: watch it unnoticed for 3 calls, then echo once | a real fight; a quiet win | part (M), motif (M) |
| ~11:00 | **E1 at the home nest:** DNA total passes 100; budget 4 → 6; wear the spines (2 points); 6 s evolve moment; you hatch in the new form with 3 allies (A174), the old siblings stay as cousins | "I grew" | **evolution (B)** |
| ~13:00 | Rondo + Zancuda motifs = ***Low step***: the herd falls in behind you | "the song does things" | **phrase (B)** |
| 14:00-19:00 | **the pass:** the Coloso's entrance (A196). Three ways: lead the herd past with *Low step* and it follows them off the pass; bait it into the pit; or drop rocks from the ledge | a big problem with my own answer | old one met (B), +50 DNA, carcass (if fought) |
| ~20:00 | **the pass reveal** (12 s): the island; then the first dawn chorus if the hour is right (or the next dawn) | awe; "I want to go there" | new site in view (B) |
| 20-30 | down to the desert edge (~1 km, ~5 min moving + stops [T]); heat shows on your body (panting); the rock arch is shade; Odrero heard | a new place pushes back | facts, calls (S) |
| 30-40 | Odrero at a seep: befriend it (its signature is the water sac) or hunt it (water sac at a lower chance, plus other organs); Trampero's pit trap seen from a ridge | the same choice, new stakes | organ (M), motif or facts (M) |
| 40-50 | Vinagrón sprays and runs: alone it is hard, with the pack and spines fair. Blitz it in its winded window, or let it go and come back | the first species that needs a plan (pillar 2) | weakness fact; part or escape (M) |
| 50-60 | DNA total nears 400. You look for a hollow for **your first new nest** (2-3 offered 400-700 m out, A158) and see the canyon slit from the badlands rise | "I will settle here, then go there" | E2 follows at ~1:05 (B) |

**Danger rows the bot watches in this hour [S]:** no gap over 90 s with no progress event or nearby stimulus in the valley [FL]; no gap over 5 min without a medium reward before the pass, or over 10 min after it.

## 5. Fun checks: test it before building everything
### 5.1 Paper prototype (GL-0, first, no game code)
A spreadsheet (`tools/growth/curve.csv` plus a small Python script, `tools/growth/curve.py`, which is a tool, not game code) with one row per minute bucket and per encounter on the main path:
- **Columns:** minute, site, encounter (species, verb), DNA gained (by source, with the tier multiplier), DNA total, balance, parts owned, parts worn and points used, motifs, phrases, understood count, pack field, stage, the reward size of each row.
- **Outputs:** the stage minute marks, the gap histogram for small, medium and big rewards, the hunter vs befriender totals (two columns of choices over the same encounters), and the DNA thresholds that put E1-E5 at the target minutes.
- **Pass:** E1-E5 within ±15 % of 0:11 / 1:05 / 2:30 / 4:00 / 5:45; no medium gap over 10 min; hunter vs befriender DNA within ±15 %.

### 5.2 Bot curve (GL-B, e2e)
Extend `first_loop_e2e.gd` and add a ring-1 bot run once ring 1 exists. Real verbs only, as today [FL §8].

| Test | Measures | Pass [S] |
|---|---|---|
| **GL-B1 gaps** | the longest gap between small, medium and big rewards | small ≤ 3 min, medium ≤ 10 min, big ≤ 60 min |
| **GL-B2 marks** | minutes to the first part, first worn part, first bond, E1, *Low step*, pass | ≤ 3, ≤ 6, ≤ 6, 10-13, ≤ 15, 17-23 min |
| **GL-B3 parity** | a hunter bot (fights everything it can) vs a befriender bot (sings to everything it can) vs an observer bot, same seeds | DNA totals within ±15 %; stage minutes within ±10 %; each reaches *Low step* and the pass |
| **GL-B4 choice spread** | which mouth and second part the bots pick across 20 seeds when told to pick by a simple score | no single part worn by over 70 % of best-score runs |
| **GL-B5 stalls** | stuck states, deaths before E1 | 0 stuck; ≤ 1 death before E1 |

### 5.3 Owner playtest questions (after the valley run in fast mode, AL-0)
1. When did you first feel "I got something"? Was it soon enough?
2. Did the first Molt feel like a real choice, or did one mouth feel obviously better?
3. Did the song duel feel as good to win as the raider fight? Which one did you want to do again?
4. Did you know what the next goal was at every moment without a marker? Where did you feel lost?
5. Did the evolution feel like growing, or like a menu?
6. Was there any minute where nothing was happening?
7. When you left the valley, did you want to go somewhere specific? Where, and why?

### 5.4 Danger signs
| Sign | How we see it | First fix |
|---|---|---|
| **Grind** (killing the same species for DNA) | the bot's DNA per minute from repeat kills of one species > 40 % of its total | repeat kills of a species pay half DNA after 5, and no part rolls after the pity drop |
| **Nothing new for over 10 minutes** | GL-B1 | add a living moment (A198 hunt) or a fossil node on that stretch |
| **A dominant strategy** | GL-B3 one path's DNA leads by over 15 %; GL-B4 one part over 70 % | move the tier multipliers or the part's points; never remove the option |
| **An empty stretch of map** | the bot's route heat map shows ≥ 300 m with no stimulus (A200 rule) | a mid-tier place or a small find there (topography §3.3) |
| **Budget never pinches** | the bot ends a stage with points free and parts unworn | lower the budget step or raise point costs |
| **Budget pinches too hard** | the owner says "I could not wear the part I just found" more than once per stage | raise the step from 2 to 3 points |

## 6. What exists and what must be built
### 6.1 Exists today [code, STATUS]
| Piece | State |
|---|---|
| Starter `pico`, `pata`, `ojo` at level 1; `e_first` body (4 legs, jaws, eyes, bite only) | built |
| Part catalogue (49 parts, costs 5-30) and sources (kill roll 20 %/35 % with pity, ally signature, carcass, fossil, old carcass, raider nest) | built |
| DNA sources and amounts; `dna_total` (never falls) vs `dna_balance` | built |
| Buy part, level (cost × 2^level), tier (disabled, A25); Evolve via `cp_stage_edit`; free cosmetic `cp_stage_apply`; lineage and cousins; eggs | built |
| Creator budget 320 (free creator mode only; the game nest has no complexity cap) | built |
| Siblings, 3 slots, U recruit, send home, portraits (FL2, FL4, FL7, own-species recruit) | merged |
| Face-off 1-4, speeds; song echo with 3 notes (LL-1, event 39, snapshot 21); fight matrix (LL-2, merged cd8dec00) | merged |
| Info card (A202) | `ui/info-card`, finished, waiting for the owner |
| Attack gallery and combat grid (CR-0) | `sim/cr0-gallery`, finished, waiting |
| Multi-fighter (CR-1) | in flight |

### 6.2 Must be built, mapped to plans
| Need | Owner plan or brief | When |
|---|---|---|
| Paper curve | **GL-0** (new; Sonnet or a weak model with an audit; Python only) | **now**, no C |
| Reward ledger: one `Game.loop_event` per reward with its size; bot gap metric | **GL-1** (new; Sonnet; Godot + e2e) | before the alpha |
| Body stage, complexity budget, Molt vs Evolve, first-kill guarantee, level cap = stage, tier-scaled DNA | **GL-2** (new; critical C, Sonnet 5.5 or Codex; one snapshot bump, ids from STATUS at launch) | before the alpha |
| Nest screen: points bar, gene library, Molt and Evolve buttons, stat deltas (the stats tile A115) | **GL-3** (new; Sonnet; Godot) | before the alpha |
| The reward beat for kill and bond (§1.3) | **GL-4** (new; Sonnet; Godot, Emil rules) | before the alpha |
| Raid with telegraphs | FL3 (needs CR-1) | before the alpha |
| Quest chain, bottom bar, timed loop | FL5 | before the alpha |
| Coloso, pit, rocks | FL6 | before the alpha |
| Rondo and Zancuda motifs by bond and by observation; *Low step* lures the herd and the Coloso | **AT-4 valley slice** (GL-5): only these two species and this phrase | before the alpha (owner question 12) |
| Facts in C for the 6 valley species, so the card fills from play | AT-3 part 2, valley slice | before the alpha |
| Pack on evolve (3 allies of the new form) | AL-3 rest | before the alpha |
| New nest per evolution (A145, A146 details still open) | **GL-6** (new; Opus design first, then Sonnet 5.5) | after the alpha (E2 is past the valley) |
| Exposure meter, ring-1 species (Odrero, Trampero, Vinagrón), atlas data | AT-0, AT-1, AT-7, AT-8 | after the alpha |
| Damage types and weakness cues (the weakness fact from play) | CR-4 | after the alpha |
| Pack field 4-8, roles, synergies | CR-2, pack-roles-2..4 | after the alpha |
| Voice organs (5 and 8 notes), out-sing, free melody | AT-4, LL-5 | after the alpha |
| Eye levels as reading range (§7 Q9) | senses plan S1 | after the alpha |
| Singer bones (§3.2) | atlas W7 (fossil nodes + 4 lines + 1 motif) | after the alpha |

### 6.3 Build order (alpha valley first)
1. **GL-0 paper curve** (0.5-1 agent-day). Can start now: it touches no game code. It sets the [S] numbers before any C is written.
2. Finish **CR-1** (in flight), then **FL3**.
3. **GL-2** (C, 2 days) beside FL3 only if they touch different files (`stage_parts.c`, `stage_genome.c` vs `stage_world.c` raid hooks); otherwise after it.
4. **GL-1 + GL-3 + GL-4** (Godot, about 3 days together, 2 lanes).
5. **FL5** quest (adds the Molt step: "Wear something new"), **AT-4 valley slice + FL6** (the pass with three ways).
6. **AT-3 part 2 valley slice**, AL-3 rest.
7. Bot curve GL-B1..B5 on seeds 1, 7, 42, then the owner's fast-mode run with §5.3's questions.

**WIP rule:** five finished branches wait for the owner now (STATUS). Under AGENTS.md no new task launches until at most 3 wait, so GL-0 is the only one that can start before those merges, and only because it touches no game code.

### 6.4 Cut or defer
- **Tiers T1/T2** stay off (A25); part levels are the only upgrade.
- **Recipes** beyond bone spines: after v1.
- **Dance and show-off** (LL-4): after the alpha; the song duel carries befriending.
- **Pack field beyond 3** in the alpha; beyond 6 until the frame check passes.
- **Regional variants, rares, old ones other than the Coloso**, wild species evolving: after the alpha (atlas).
- **Powered flight on the main path:** glide only in v1; full flight stays a test mode (owner question 10).
- **The S7 optional stage:** after v1.

## 7. Questions for the owner (recommended default in bold)
1. **How many evolutions on the main path?** **5 (six body stages), plus an optional sixth in the 100 % game.** Or 4 (bigger steps, longer gaps), or 7 (smaller steps, more nests).
2. **What lets you evolve?** **DNA total passing a threshold (a Spore bar that spending never empties).** Or any Evolve press whenever you can pay (today's code), or an Awakening level (ties growth to looking, not doing).
3. **Molt and Evolve:** **swap worn parts at any nest inside your budget with no new generation; only a stage-up is an Evolve, with a new nest and cousins.** Or every part change is an evolution (today's code; with A145 that means a new nest per swap).
4. **Do you lose parts when you evolve?** **No: every part you own stays in your gene library; the budget decides what you wear.** Or parts not worn at the moment of evolving are lost (harsher, more drama), or you keep everything worn and the budget never drops anything.
5. **Complexity budget:** **4 → 6 → 8 → 10 → 12 → 14 points; legs, mouth, eyes 1 point each, weapons and senses 2, arms and travel organs 3, a legendary 4.** Or slots by body region (one mouth, two eyes, one back...), simpler to read but less flexible.
6. **Does befriending give a part?** **Yes, the species' one signature part (A25); every other part of that species only by killing, carcasses or fossils.** Or no parts at all from befriending (the strict reading of A204; befrienders' bodies then lag), or the same full table as killing (the paths stop differing).
7. **First kill of each species always drops a part you do not own?** **Yes; later kills stay at 20 % with the pity drop.** Or keep today's pure 20 % (the first part may come at minute 8 instead of 3).
8. **Pack field by stage:** **3, 3, 4, 5, 6, 8, each step past 5 still gated by the frame and readability checks (A186).** Or capacity points only, as pack-roles says, with no tie to the body stage.
9. **Eyes as a growth axis:** **yes, mildly: the starter's eyes read creatures within 25 m and show far landmarks as soft silhouettes; each eye level or a better eye part adds about 10 m of reading range and sharpens far detail; never blurs the near game.** Or no vision growth (eyes are only a sense part, as in the senses plan).
10. **Powered flight in the creature stage:** **glide only on the main path in v1; full flight later, after the owner's flight picks are built into the C sim.** Or wings and full flight as an S6 option.
11. **Is the body stage part of the ending gate?** **No: Awakening 5 and 5 phrases only (A204); the stage is a natural result, not a lock.** Or the ending also needs stage 6.
12. **Before the alpha, build the valley slice of motifs and *Low step* (AT-4 for Rondo and Zancuda only) so the Coloso has its no-fight way past?** **Yes.** Or keep the pass fight-only in the alpha (pit and rocks) and add *Low step* after it.
