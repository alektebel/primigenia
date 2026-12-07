# Social organs and musical traits: what each move grows from, and what the complex species ask of you (Fable 5.2, 2026-12-06)

Status: **plan, 2026-12-06. Nothing here is approved to build.** Fable 5.2 designer, no code. It turns **DESIGN A209** into tables and two data drafts.
Pillars: **1** (befriend or kill, both fun), **6** (your body, your rules), **2** (every species needs its own plan).

Data drafts: `lore/social/organs.json` (new) and the `duel` and `social` blocks added to `lore/songs/families.json`.
Builds on: A192 (befriending is singing), A201 and A204 (species first, motifs), A205 (complexity budget, signature parts), A208 (families and forms), `content-bible.md` §1, `growth-loop.md` §2, `loop-lab.md` §4, `action-anims.md` §2.1.

How to read numbers: **[A..]** owner decision; **[code]** read from this branch (main f91ac9b5); **[S]** a starting value, checked by the test named in §8. Every timing window is [S].

**Two words that must not be mixed up:**
- A **move lane** is one of the five social moves of A209: sing, dance, show-off, charm, listen.
- A **note lane** is a pitch column inside the sing lane: D R M S L D' R' M' (loop-lab §4.1, the bible).

## 0. Summary
1. **42 organs feed the five moves: 28 are already in the parts catalogue, 8 are new, 3 are atlas organs not yet in the catalogue, 3 are legendaries.** Today none of them changes a social move in the stage [code]: the catalogue only carries tags such as `sing` and `dance`.
2. **One rule for vocabulary.** Sing and dance grow by count, then by technique: 3 / 5 / 8 notes, then drone, overtone, glide, grace note, chord, trill; 2 / 4 / 6 steps, then hop, spin, tail sweep, aerial. Show-off and charm grow by kind: 4 display classes, 5 gestures. Listen grows by lead time, 1.2 s to 3.0 s, and by what the track tells you.
3. **Ten musical traits, eight from A209 and two proposed** (stone sings with its echo; drifters sing in free time). Each is one duel rule in three levels. Grazers stay plain at every stage; diggers stay plain outside the desert.
4. **A lane you lack: the creature simplifies, and the bond is slower** (§4.4). Hollow gems never count as misses. Trust is scaled by the share of its lanes you can answer; under half, it walks off. A motif with a note you cannot sing gives a **silent bond**: the friend and its part, but not the motif.
5. **The trade-off is real at the budget, not at the DNA.** A full voice costs 6 points; S3 has 4 points free after legs, mouth and eyes, S5 has 8. The paper curve leaves 1,214 of 1,349 DNA unspent, so DNA never limits a build; the budget and the library do (§5).
6. **A finding for the growth curve:** a body that spends the whole budget on weapons can befriend most species but learns the motifs of only 3 families, and the ending needs 5 phrases. A hunter must wear a 5-note voice on some outings. The curve's example bodies do not do this yet (§5.4).
7. **Early game stays simple:** S1 and S2 are the built 3-note echo and nothing else. The body column, traits and combos start at S3. Valley base forms never show a trait.

## 1. The organ-to-move table
### 1.1 What exists [code]
- `core/src/stage_social.c` has four skills (`sing`, `dance`, `charm`, `pose`) and a trust table `PREF` for 8 species. **Listen is new as a move.**
- `godot/game/data/parts.json` has 50 parts. Tags that touch social play: `sing` (`beak_crusher`, `snout_trumpet`), `charm` (`snout_trumpet`, `lure_lantern`), `dance` (`foot_spring`, `foot_hoof`), `display` (`frill_fan`). The tags are illustrative; no part changes a social move in the stage.
- `core/src/stage_parts.c`: 8 signature parts. Three are already social organs: `zanca` (Zancuda), `lure_lantern` (Acechalunas), `frill_fan` (Corona).
- The song echo with 3 notes is built (LL-1). Dance and show-off are planned as LL-4, voice organs as AT-4 and LL-5.

### 1.2 One rule for every lane
- Each social organ adds **lane power** to one move. Power = the number of worn organs of that lane, plus 1 if a primary organ of the lane is at part level 3 or higher (this is loop-lab's "two voice organs, or one at level 3", made general) [S].
- An organ that is something else first (a weapon, a travel organ, an organ of another lane) is **secondary**: it gives power 1 at most, whatever its level. So horns, tails and wings help a fighter or a traveller socially, but never replace a real social organ.
- **Count comes from power. Techniques, display classes and gestures come from the specific organ.**
- Costs follow growth-loop §2.4: a leg pair, a mouth, an ear, an antenna or a detail costs 1 point; a sense organ or a resonator 2; arms and travel organs 3; a legendary 4 plus its slot.
- A creature has **one mouth** [S, to confirm against `stage_genome.c`]. A singing mouth without a bite is the first social-or-fight choice, and it costs no extra point.
- Each phrase sung costs 2 % of the energy bar per voice organ worn (growth-loop §2.4) [S]. The other lanes cost stamina as today [code `CP_STAGE_SKILLS`].

### 1.3 Sing
Powered by the throat, the larynx, sacs and the chest (A209). Real basis: song complexity in birds follows the syrinx's two sound sources; low, far-carrying calls follow air sacs and long or descended vocal tracts.

| Power | Notes | Needs |
|---|---|---|
| 0 | **3**: D M S | any mouth [code, LL-1] |
| 1 | **5**: D R M S L | one voice organ and Awakening 2 (atlas §7.1) |
| 2 | **8**: + D' R' M' | two voice organs, or one at level 3; proposed extra gate: Awakening 3 (§9 Q6) |

| Technique | You press | Organ |
|---|---|---|
| **Drone** | hold one note lane for a bar while other notes play | `throat_sac`, `resonant_chest` |
| **Overtone** | over a held D, tap M, S, D' or M' | `resonant_chest` |
| **Glide** | press the first lane, keep it down, press the second at the ribbon's end | `deep_larynx` |
| **Grace note** | tap the neighbour lane 60-180 ms before the main note | `deep_larynx` |
| **Chord** | two note lanes within 60 ms | `syrinx` |
| **Trill** | alternate two neighbour lanes, 4 or more presses a beat | `syrinx` |
| Deep lane, pack chords | a lane under D | `infrasound_song` (legendary, loop-lab §4.1) |

| Organ | State | Points | Gives | Comes from | Real animals |
|---|---|---|---|---|---|
| any mouth | exists | (the mouth's 1) | 3 notes | starter | — |
| `cresta` crest | exists | 2 | voice organ; also a shape display | Rondo and Zancuda kills [code]; valley fossils | hollow-crest resonators (Parasaurolophus, a hypothesis); cockatoo crest |
| `snout_trumpet` | exists | 1 (mouth, no bite) | voice organ; longer nuzzle | fossils in ring 1; a kill table to assign | elephant trumpet; proboscis monkey and saiga noses |
| `trompa` trunk | exists | 1 (mouth, no bite) | voice organ; groom; present a gift | as above | elephant trunk |
| `beak_crusher` | exists | 1 (mouth, bites) | voice organ | as above | parrots; palm cockatoo drumming |
| **`throat_sac`** | new (planned in `audio.md` §4.1) | 2 | voice organ; **drone**; also a volume display | a guaranteed valley fossil; Rondo, Garfio and Llorona kills; Rondo carcass; Globo's signature (S6) | siamang; túngara frog; frigatebird pouch |
| **`deep_larynx`** | new | 2 | voice organ; **glide**, **grace note** | Saltarroca's signature (S4); Atalaya and Cazanoche kills; echo-gorge fossil | howler monkey hyoid; koala; gibbon great call; coiled trachea of cranes |
| **`syrinx`** | new | 2 | voice organ; **chord**, **trill** | Zancuilla's signature (S3); Bello-pico and Alula kills; meadow fossil | songbird syrinx: two notes at once in thrushes and cardinals |
| **`resonant_chest`** | new | 2 | voice organ; **drone**, **overtone** | Odrero and Cierzo kills; Coloso and Odrero carcasses; the Coloso herd's signature (S6); desert fossil | elephant rumbles; cassowary boom; wapiti bugle with two pitches at once |

The full voice (8 notes and all six techniques) is `resonant_chest` + `deep_larynx` + `syrinx`: **6 points**. It cannot be worn before S4 (6 free points), and at S5 it leaves 2 points: no travel organ and no weapon beside it.

### 1.4 Dance
Powered by legs, the tail, the spine and wings (A209). Real basis: courtship dances are stepping, leaping and tail or wing work; each needs the limb for it.

| Power | Steps | Needs |
|---|---|---|
| 0 | **2**: bob (W), stomp (S) | any legs; a legless body sways left and right |
| 1 | **4**: + side step left (A), right (D) | one dance organ |
| 2 | **6**: + high step (Q), back slide (E) | two dance organs, or one primary at level 3 |

| Figure | You press | Organ |
|---|---|---|
| **Hop** | W+S together | `foot_spring` |
| **Spin** | A+D together | `supple_spine` |
| **Tail sweep** | Q+E together | any tail (`tail_paddle`, `tail_spike`, `tail_hammer`) |
| **Aerial** (flutter-leap) | hold W one beat, release on the gem | any wings |

| Organ | State | Points | Gives | Comes from | Real animals |
|---|---|---|---|---|---|
| any legs | exists | (their own) | 2 steps | starter | — |
| `zanca` stilt leg | exists | 1 (leg pair) | dance organ | Zancuda's signature [code] | crane dances; flamingo marches; booby high-step |
| `foot_spring` | exists | 1 (leg pair) | dance organ; **hop** | Chispilla's signature (S5); Saltarroca kill; ring-1 fossils | springbok pronk; sifaka hops |
| `foot_hoof` | exists | 1 (leg pair) | dance organ; a loud stomp (a drum note for diggers, the accent for fire) | Zanco and Lanudo kills; ring-1 fossils | sharp-tailed grouse stamping; Zanco's own stomp-dance (lore) |
| **`supple_spine`** | new | 2 | dance organ; **spin**; a full weave for legless bodies | Merodeador and Cazanoche kills; Limosilla's signature (S6); badlands fossil | stoat "war dance"; cobra sway; seahorse pair dance |
| tails ×3 | exist | 2 (weapon or fin) | secondary: **tail sweep**; also a shape display (tail flag) | existing kill tables [code] | peacock train rattle; beaver tail slap |
| wings ×4 | exist | 3 (travel) | secondary: **aerial**; also a shape display (wing spread) | Alariz (glide membrane); Alasucena's signature (S5) | crane leaps; widowbird jumps; manakin wing snaps |

The dance legs also widen the step's Good window from 150 to 180 ms (loop-lab §4.5) [S].

### 1.5 Show-off
Powered by crests, frills, colour patches, inflatable sacs, horns and light organs (A209). **No display organ, no show-off** (A77): the key is greyed and star gems draw hollow.
The vocabulary is the number of **display classes** you wear. A star gem's colour names the class it asks for; Space answers it.

| Class | Forms | Organs |
|---|---|---|
| **Shape** | flare (tap); hold (keep Space down for the gem's length; part level 2) | `cresta`, `frill_fan`, horns (`cuerno`, `horn_crown`, `asta`), any tail, any wings |
| **Volume** | swell (hold to inflate, release on the gem) | `throat_sac` |
| **Colour** | flash (tap); wave (three taps on three beats; part level 3) | `colour_patch` |
| **Light** | pulse (tap on each marked beat); coded flashes in two rhythms (`photophore`) | `bulbo`, `lure_lantern`, `photophore` |

- **Night rule [S]:** at night or underground a light display pays ×1 and the other classes ×0.5; by day light pays ×0.5 and the others ×1. This is A209's "night displays", and it gives a befriender a reason to come back after dark.
- Legendaries: `hypnotic_display` gives colour and light at once; `mimic_skin` waves from level 1.

| Organ | State | Points | Class | Comes from | Real animals |
|---|---|---|---|---|---|
| `frill_fan` | exists | 2 | shape | Corona's signature [code]; south-shore fossil | frilled lizard |
| `cresta` | exists | 2 | shape (also a voice organ) | see §1.3 | cockatoo |
| `cuerno`, `horn_crown`, `asta` | exist | 2 (weapons) | shape, secondary | Espinodo and Garfio kills [code] | red deer parallel walk: antlers judged before any fight |
| **`colour_patch`** | new | 1 | colour | Bello-pico's signature (S2); Alula kill; meadow fossil | anole dewlap; mandrill; peacock spider |
| `throat_sac` | new | 2 | volume (also a voice organ) | see §1.3 | frigatebird |
| `bulbo` | exists | 1 | light | Babosa, Brújula and Corona kills [code] | firefly flash codes |
| `lure_lantern` | exists | 2 | light; also beckons a liked creature to 6 m | Acechalunas' signature [code] | Acechalunas' own belly lights (lore) |
| `photophore` | atlas organ, not in the catalogue | 2 | light, coded | Ecolumbre's signature (atlas §5.1) | firefly squid; Photinus fireflies and the Photuris that fakes their code |

### 1.6 Charm
Powered by grooming mouthparts, feelers, scent glands and gift carrying (A209). The vocabulary is the number of **gestures**. A hand gem asks for one; **F** answers it [S].

| Gesture | Range | You press | Organ | What it is good for |
|---|---|---|---|---|
| **Nuzzle** | 2.5 m | tap F | any mouth | the starter gesture [code `charm`] |
| **Groom** | 2.5 m | hold F for 3 beats | `jaw_nipper`, `pinzas`, `trompa`, `arm_grasper` | the largest single trust gain of the lane; you are open to a bite for 3 beats |
| **Feel** | 1 body length | two light taps | `antena` | safe on armoured or spiny species; works in the dark |
| **Scent** | up to 12 m, from upwind | F | `scent_gland` | the only charm that needs no approach: timid species, and predators you would rather not touch |
| **Present** | 2.5 m | F with a carried gift | `arm_grasper`, `trompa`, `cheek_pouch` | the gift is held out and taken back if refused: a liked gift pays ×1.5, a disliked one costs half [S] |

Dropping a gift on the ground stays as built [code] and needs no organ.

| Organ | State | Points | Gives | Comes from | Real animals |
|---|---|---|---|---|---|
| `antena` | exists | 1 | feel; also listen power | Babosa and Corona kills [code]; valley fossils | ant antennation; whip-spider courtship (Vinagrón's own feeler taps) |
| `jaw_nipper`, `pinzas` | exist | 1 (mouth, bites) | groom | Garfio and Acechalunas kills [code] | horses nibbling each other's withers; cleaner shrimp |
| `arm_grasper` (grip arms; the sling arm too) | exists | 3 (travel) | groom, present | Ojal's signature (atlas); Hondero | primate grooming; chimpanzee food sharing |
| **`scent_gland`** | new | 2 | scent | Albinos' signature (S5); Llorona and Lanudo kills; meadow fossil | ring-tailed lemur; musk deer; moth pheromone plumes |
| **`cheek_pouch`** | new | 1 | present; carry 2 gifts | Alula's signature (S5); Llorona kill (its lore has cheek pouches); spring fossil | hamster pouches; courtship feeding in terns; nuptial gifts of Pisaura spiders |

### 1.7 Listen
Powered by eyes, ears and the tremor sense (A209). Listen has a passive side and one input.
- **Passive:** how early gems appear on the track (the lead time) and what the track tells you.
- **Input: the hush bar.** A shaded bar across the whole track means "it is singing; keep every key up". Any press inside it is a Miss ("you talked over it"). A clean hush bar pays trust like a Perfect note on the listen lane. It needs no organ; ears only draw it ahead of time.

| Power | Lead time [S] | The track also shows |
|---|---|---|
| 0 | 1.2 s (two beats at Rondo's tempo, as built) | the phrase as it is sung |
| 1 | 1.8 s | the favourite note lane tinted; rests and hush bars; the swing grid |
| 2 | 2.4 s | the trait's icon before the phrase; the next phrase's move lanes during the rest; pushed notes marked |
| 3 | 3.0 s | trust as a number; the move lane that pays double next |

| Organ | State | Points | Gives | Comes from | Real animals |
|---|---|---|---|---|---|
| starter eyes `ojo` | exists | (their 1) | power 0 | starter | — |
| `oreja` ear | exists | 1 | sense organ | Acechalunas kill [code]; valley fossils | barn owl; fennec |
| `antena` | exists | 1 | sense organ (also charm: feel) | see §1.6 | — |
| `tallo`, `eye_stalk`, `eye_triad` | exist | 1, 2, 2 | sense organ; body-column gems read earlier | Babosa kill [code]; fossils | jumping spiders watching a rival's dance; fiddler crabs |
| `tremor_feet` | atlas organ | 2 | sense organ; **a felt beat**: a tick on the hit line for ground voices (diggers, Coloso, Zanco) | Tragarenas young's signature; Trampero kill (atlas §5.1) | elephants hearing through the feet; sand scorpions |
| `sonar` | atlas organ | 2 | sense organ; sea voices clear from the shore | the Sifón line (atlas §5.1) | dolphins |

Without `sonar` a sea phrase is clear only with your head under water (bible §1.1); from dry shore its lead time is halved [S].

### 1.8 Where the new organs come from
A205 rule: befriending gives only the signature part. A209 adds that signatures are often social organs. Proposed signatures, all [S] and all tied to a line of the species' own lore:

| Species | Signature organ | From its lore | Stage |
|---|---|---|---|
| Zancuilla | `syrinx` | piping whistle | S3 (its motif needs *la*) |
| Bello-pico | `colour_patch` | iridescent wing patches and a red throat | S2 |
| Saltarroca | `deep_larynx` | low rumbling calls that carry along the canyon | S4 |
| Coloso (the herd) | `resonant_chest` | chest infrasound | S6 |
| Alula | `cheek_pouch` | snatches and carries fruit | S5 |
| Albinos | `scent_gland` | weak eyes; a starting guess | S5 |
| Limosilla | `supple_spine` | eel body | S6 |
| Chispilla | `foot_spring` | spring-loaded hind limbs | S5 |
| Alasucena | `wing_insect` | membranous wings, synchronised wing-flick displays | S5 |
| Globo | `throat_sac` | a bladder's sigh | S6 |

- Rondo keeps `romo` [code]: the first Molt at minute 5:30 is built on it (growth-loop §4).
- **Rule SO-R1 for the seed checker:** every new organ has at least one source without a kill (a signature or a fossil) and at least one from a kill or carcass, in every seed. The draft meets it for all 8.
- **The first drone must not need a kill:** one of the home nest's 8 fossil nodes always holds `throat_sac` [S]. This also serves the bible's rule S7 (two sources of a first voice organ in rings 0-1): `cresta` and `throat_sac`.
- Seven catalogue parts with a social use have no victim table yet (`snout_trumpet`, `trompa`, `beak_crusher`, `horn_crown`, `asta`, `pinzas`, `eye_triad`). AT-0 assigns them when the atlas tables are written.

## 2. Musical traits for complex species (A209)
### 2.1 The care rules
1. **We borrow a feature, never a costume.** A trait is a way of placing notes in time, of holding them, or of shaping their tone. The game never names a tradition, shows an instrument, or dresses a species in a people's look.
2. **Each trait has an animal reason first.** The feature must follow from the species' habitat or behaviour (the "why here" column). The human tradition is where we learned the feature, not what the animal "is".
3. **A trait says nothing about temperament.** Predators do not get a tradition because of who plays it. Each trait below names two or more unrelated traditions that share the feature, so no species stands for one people.
4. **In the game the feature is named by what it does:** "leaves the strong beat empty", "answers with the same two notes". The journal uses those words.
5. **We do not claim what the synth cannot play.** Five pitches, no quarter tones, no instrument imitation. The synth is procedural (`audio.md`): every trait below is a change of timing, envelope, pitch slide or filter.
6. **The sources are credited** in the credits and in `docs/RESOURCES.md`, and one outside listener who knows these traditions hears the build before v1 (§9 Q7).

### 2.2 How a trait enters a duel
- **Level = the player's body stage − the trait's first stage + 1, kept between 0 and 3.** Hard members get +1 and old ones +2, never over 3 [S].
- **Valley base forms never show a trait** (the prologue rule V9 of the bible). The alpha valley stays plain.
- **The first phrase of a first meeting is always plain.** The trait arrives in the second phrase, so the player hears the motif before the twist.
- **One trait per phrase.** A form with a family trait and a habitat trait uses the family trait first and the habitat trait from the second phrase. A plain-family form (a desert digger) uses its habitat trait alone.
- Habitat traits apply to every **non-grazer** form whose place has that habitat in `lore/variants/primigenia.json`. Desert: Tragarenas, Trampero, Vinagrón and their forms, the dune Garfio and Pelotero, the crust Babosa, the desert Alariz (12 forms). Frost mesa: Cierzo and its spring form, the frost Acechalunas, Cegacima and Alariz, the red Gusano Ceniza (6 forms). The regional forms then **sound** different from their valley kin, which is the bible's "the island shapes its species" beat, told by ear.
- Base windows: Perfect 70 ms, Good 150 ms (loop-lab §4.3) [S]. Two keys meant for one beat count as together within 60 ms [S].
- **A finding on windows:** the flat 70 / 150 ms overlaps its neighbours at fast tempos (a 250 ms beat). Proposed rule: Perfect = min(70 ms, 12 % of the gap to your nearest other gem), Good = min(150 ms, 30 % of that gap). At Rondo's 600 ms beat this is unchanged [S].

### 2.3 The traits
All timing values [S]. "First stage" is the player's body stage at which level 1 appears.

| # | Family or habitat | Trait | Musical features | Learned from | Why this animal | First stage |
|---|---|---|---|---|---|---|
| 1 | **Stalkers** | Swing and the empty beat | rhythm: note pairs long-short (2:1), accents off the strong beat, one strong beat silent; structure: sparse; timbre: breathy | swing in jazz; the blues shuffle; the "one drop" of reggae | an ambusher waits and moves late | S4 |
| 2 | **Sentinels** | Call and answer | structure: a leader's line and a fixed group answer, then the roles swap | call and response in West African song and in African-American work songs and gospel; sea shanties; antiphonal psalms | sentinel duty: one calls, the herd replies | S3 |
| 3 | **Canopy** | Interlocking parts | rhythm: two parts that fill each other's gaps (hocket), then three even hits against two; structure: the tune is the sum of the parts | Ewe and other West and Central African ensembles; hocket singing of Central African forest peoples; Shona mbira; Balinese kotekan; medieval hocket | many small percussionists on one trunk; real frog and katydid choruses call in each other's gaps | S5 |
| 4 | **Desert** (habitat) | Drone and grace notes | scale: the same five notes resting on *la* in place of *do*; structure: one held note under the line; timbre: short leaning notes before the main ones | the tanpura drone under a raga; ornamented melody over a held note in the maqam traditions; bagpipe drones | a sustained low note carries furthest over open ground; the worm's rumble is a drone already | S3 |
| 5 | **Frost mesa** (habitat) | Overtone chords | timbre: one low held note with a second pitch picked from its harmonics; scale: only *do, mi, sol* and their octaves ring | overtone singing of Tuva and Mongolia; Tibetan chant; the Sardinian tenore bass | big chests in cold, dense, still air; wapiti bugles carry two pitches | S4 |
| 6 | **Fire** | Heavy accents and stops | rhythm: hard unison accents, then sudden silence; structure: build, burst, stop; scale: *do* and *sol* together on accents | hard rock and heavy metal riffs and stops; stop-time in blues, jazz and tap; taiko ensemble hits | a vent builds pressure, bursts and falls silent | S4 |
| 7 | **Sea** | Glides | timbre: notes joined by a continuous slide; rhythm: long swells; structure: the cadence is one octave swell | Hawaiian steel guitar and bottleneck blues; meend in Hindustani music; guqin and erhu slides | swept calls carry under water: whale song, dolphin whistles | S6 |
| 8 | **Fliers** | Trills | timbre: fast alternation of two neighbour notes; structure: ornament on the long notes, then a fall | Baroque trills; Irish flute and pipe rolls; bansuri and ney ornament | high notes die within tens of metres (F4), so a flier says a lot quickly; birdsong is the first model | S5 |
| 9 | **Stone** *(proposed)* | Singing with the echo | structure: the same line started again before the first has ended (a round) | rounds and canons; echo calls across valleys | the family sings for rock walls, and the wall already answers a bar late | S4 |
| 10 | **Drifters** *(proposed)* | Free time | rhythm: no steady beat, each note a breath 1-3 beats long; timbre: no attack | the Mongolian long song; the alap that opens a raga; shakuhachi solo pieces; plainchant | no footfall and no wingbeat to keep time | S5 |
| — | **Grazers** | none, ever | plain major pentatonic, steady beat | — | A209 | — |
| — | **Diggers** | none outside the desert | a plain pulse | — | the family is met at S1-S3 | — |

What is **not** borrowed, stated once: tunings (the desert trait keeps our five notes and claims no quarter tones), instruments, languages, costumes, and any link between a tradition and a species' character.

### 2.4 The exact duel rule of each trait

**1. Swing and the empty beat (stalkers)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S4 | Every pair of notes is swung: the second falls at 2/3 of the beat, not 1/2. | 70 / 150 ms |
| 2 | S5 | Plus **the drop**: one strong beat per phrase is empty. A note pressed within 150 ms of it is a Miss. | guard ±150 ms |
| 3 | S6 | Plus **the push**: one note per phrase arrives 1/3 of a beat early. The cadence carries a flare (combo *Flare cadence*). | 70 / 150 ms |
- **Answer with:** any voice the motif needs (3 notes). Nothing new to press: the rule is in the timing.
- **Read with:** ears. Listen power 1 draws the swing grid and the drop; power 2 marks the pushed note. Without ears the gems are placed correctly but nothing warns you.
- This is growth-loop's S4 verb "out-sing stalkers".

**2. Call and answer (sentinels)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S3 | It sings its head (the call) under a hush bar. You do **not** echo: you answer with the family cadence only (M L, short long). Your first note falls on the beat after the call ends. | 70 / 150 ms; any press in the hush bar is a Miss |
| 2 | S4 | Every second exchange the roles swap: you lead with any 2 or 3 notes of its lanes on the beat (timing judged, pitch free, not one note three times), then hush while it answers. | each lead note 150 ms |
| 3 | S5 | The answer overlaps: it starts on the call's last beat, with no gap. The last answer carries a flare. | 70 / 150 ms |
- **Answer with:** a 5-note voice (the cadence ends on *la*). The hush needs no organ.
- **Read with:** ears (power 1 draws the hush bars).
- The player learns the cadence of *Alarm* by answering with it, so the phrase is half learned in the first duel.

**3. Interlocking parts (canopy)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S5 | It plays its own hits on the beats. Your notes fall on the half-beats between them. The duel is sung no faster than a 400 ms beat. | 48 / 120 ms |
| 2 | S6 | **Three against two:** three evenly spaced dance steps (at 0, 2/3 and 4/3 of a beat) across two of its hits. | 32 / 80 ms |
| 3 | S6, hard members and old ones | You keep the three with steps while singing the two (combo *Step song*). | as above |
- **Answer with:** a 5-note voice for level 1; dance power 1 (4 steps) for level 2.
- **Read with:** any sense organ (power 1 shows both parts on the track).

**4. Drone and grace notes (desert forms)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S3 | Hold the *la* lane for the whole bar while the other notes play over it. | press within 150 ms of the bar's start; held 90 % of its length is Perfect, 75 % Good |
| 2 | S4 | Plus **grace notes**: tap the neighbour lane before each marked note. Without it the note is Good at best. | 60-180 ms before the main note |
| 3 | S5 | The drone moves once in the phrase (*la* to *mi*). A glide between the two pays ×1.5 if you have it. | as above |
- **Answer with:** the drone: `throat_sac` or `resonant_chest`. The grace notes: `deep_larynx`.
- **Read with:** ears (power 2 names the technique before the phrase).

**5. Overtone chords (frost-mesa forms)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S4 | Hold D; tap the marked overtone lane (M or S) over it. | 70 / 150 ms on the tap; both keys down together for 200 ms or more |
| 2 | S5 | An overtone melody of 3 or 4 taps (M, S, D', M') over one drone. R or L over the drone **chokes** it: a Miss. | as above |
| 3 | S6 | Two drones in one phrase (D, then S), each with its overtones, and a hush bar between the breaths. | as above |
- **Answer with:** `resonant_chest`; an 8-note voice for D' and M'.
- **Read with:** ears (power 2).
- Real basis of the lane choice: the harmonics of a low note are its octave, fifth and major third, which are our *do*, *sol* and *mi*.

**6. Heavy accents and stops (fire)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S4 | An accented note needs a **stomp** with it: the note key and S within 60 ms of each other, both inside the note's window. | 70 / 150 ms; together 60 ms |
| 2 | S5 | Plus **the stop**: after the run, one beat of silence. Every key up by 100 ms after the stop line, and nothing pressed until the bar ends. | release by 100 ms |
| 3 | S6 | Accents are the D+S chord with the stomp; two stops in the phrase. | as above |
- **Answer with:** any legs (the stomp); `foot_hoof` makes it loud (Good 180 ms on the stomp). The chord at level 3: `syrinx`.
- **Read with:** ears (power 1 draws the stop).
- The stop is the one rule that punishes a held drone, so a drone-heavy singer must change habit here. That is intended.

**7. Glides (sea)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S6 | A ribbon joins two neighbour lanes: press the first, keep it down, press the second at the ribbon's end, release the first. | 70 / 150 ms on both presses; both down for 50 ms or more; release within 150 ms |
| 2 | S6, hard members | Wider glides that skip a lane, rising and falling. | as above |
| 3 | S6, old ones | **The octave swell:** the cadence D to D' as one ribbon, walked through every lane. | each press 150 ms |
- **Answer with:** `deep_larynx`.
- **Read with:** `sonar`, or your head under water.

**8. Trills (fliers)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S5 | A zig-zag gem on two neighbour lanes for one beat: alternate the two keys 4 or more times a beat. End on the marked lane. | 90 % of the expected presses is Perfect, 70 % Good; the last press 150 ms |
| 2 | S6 | Two-beat trills, and a fall out of the trill to the next note (a glide if you have it, a plain step if not). | as above |
| 3 | S6, old ones | A trill sung during an aerial figure (combo *Sky trill*). | as above |
- **Answer with:** `syrinx`. **Read with:** ears (power 1).
- A trill is judged by count, not press by press, so it is never a test of 30 ms accuracy.

**9. Singing with the echo (stone; proposed)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S4 | As its bar ends it sings the next at once. You echo bar 1 while it sings bar 2 (two bars). | 70 / 150 ms |
| 2 | S5 | Three bars; the gap shrinks to half a bar. | as above |
| 3 | S6 | Plus a flare on the last *la*. | as above |
- **Answer with:** a 5-note voice. **Read with:** ears; power 2 shows both streams, and without it this trait is hard.

**10. Free time (drifters; proposed)**
| Level | Stage | Rule | Windows |
|---|---|---|---|
| 1 | S5 | Each note is held for its drawn length (1-3 beats). Press and release are both judged. | 140 / 300 ms (twice as wide) |
| 2 | S6 | Notes of unequal length in one phrase; a drone under the last two. | as above |
| 3 | S6, old ones (Globo) | The whole cadence as one breath: D' held, M' added over it. | as above |
- **Answer with:** the drone technique (`throat_sac` or `resonant_chest`) to hold a note past one beat; without it held notes are Good at best.
- **Read with:** ears (power 1).

### 2.5 Which organ answers which trait
| Organ | Answers |
|---|---|
| a 5-note voice (any one voice organ) | call and answer; interlock level 1; the echo |
| `throat_sac` | the desert drone; free time |
| `resonant_chest` | the desert drone; free time; overtone chords |
| `deep_larynx` | sea glides; desert grace notes; the moving drone |
| `syrinx` | flier trills; the fire chord |
| any legs; `foot_hoof` better | fire accents |
| a dance organ | interlock level 2 |
| ears | reading swing, hush bars and stops ahead of time |

No trait needs a legendary. Every trait's level 1 can be answered with at most one organ of 2 points.

## 3. The Assist setting and traits
The built setting (loop-lab §4.7) covers the new rules: **Wide** doubles every window in §2.4; **Rhythm only** also turns a missing grace note, an early release or a choked overtone into a Good. A new option, **Plain songs**, keeps every duel at trait level 0 [S]. It is a logged input, like the others.

## 4. The duel lanes
### 4.1 What a phrase looks like
- The track keeps its note columns and gains **one body column** (loop-lab §4.5) for step gems (arrows), star gems (show-off), hand gems (charm) and the hush bar (a shade across all columns).
- A phrase draws its move lanes from the species' weights, by hash(seed, creature id, phrase number), as notes are drawn today. No RNG stream moves.
- **Every duel keeps a sung spine:** the motif echo is in every duel, except for the few species that dislike song (Garfio).

| Stage | Move lanes in a duel | Lanes per phrase | Combo gems per phrase | Highest trait level |
|---|---|---|---|---|
| S1 | sing | 1 | 0 | 0 |
| S2 | sing (nuzzle and gifts stay outside the track, as built) | 1 | 0 | 0 |
| S3 | all five | 2 | 1 | 1 |
| S4 | all five | 3 | 2 | 2 |
| S5 | all five | 3 | 2 | 3 |
| S6 | all five | 4 | 3, and the triple | 3 |

### 4.2 Each family's lanes and weights
Weights are how often a phrase asks for each move lane, out of 100 [S]. The trust a gem pays stays in the per-species table `PREF` [code]; a species without a row gets liking = round(weight × 0.3), kept between 2 and 12 [S].

| Family | Sing | Dance | Show-off | Charm | Listen | Prefers | Why |
|---|---|---|---|---|---|---|---|
| Grazers | 50 | 20 | 0 | 20 | 10 | sing, then dance or charm | herd hums; Zanco's stomp-dance; mutual grooming |
| Diggers | 20 | 40 | 0 | 20 | 20 | dance (stomps), then listen | no throats: the ground is the drum; they feel you coming |
| Stalkers | 25 | 5 | 35 | 10 | 25 | show-off, listen | size and stillness are judged before anything else |
| Stone | 30 | 20 | 30 | 0 | 20 | sing, show-off | armour and spines shown; voices made for walls |
| Canopy | 25 | 35 | 15 | 20 | 5 | dance, sing | percussion on trunks; arms that groom |
| Sentinels | 40 | 10 | 15 | 5 | 30 | sing, listen | calling and attending is their whole job |
| Fire | 25 | 25 | 35 | 5 | 10 | show-off, then sing and dance | puffed bladders and glow; stomped accents |
| Drifters | 35 | 20 | 25 | 0 | 20 | sing, show-off (light) | nothing to touch: voice, light and flight |
| Fliers | 30 | 35 | 25 | 0 | 10 | dance (aerial), sing | flight displays first |
| Sea | 25 | 0 | 30 | 20 | 25 | show-off (light, colour), then sing and listen | light and colour under water; cleaning as grooming |

What each family asks for **inside** its lanes [S]. The sung options are always its motif's note lanes and its trait's technique.

| Family | Display class | Charm gesture | Dance |
|---|---|---|---|
| Grazers | — | groom | 2 steps |
| Diggers | — | feel | 2 steps (stomps) |
| Stalkers | shape | present (meat or bone) | 2 steps |
| Stone | shape (Ecolumbre: light) | — | 2 steps |
| Canopy | colour | groom | 4 steps |
| Sentinels | colour | — | 2 steps |
| Fire | volume, light | — | 2 steps (stomps) |
| Drifters | light | — | 4 steps, aerial |
| Fliers | shape, colour | — | 4 steps, aerial |
| Sea | light, colour | groom | — |

Eight species keep their own weights, drawn from `PREF` [code]: Rondo sings (60), Zanco dances (50), Espinodo and Garfio want show-off (50, 65; Garfio never asks for song), Acechalunas sings and glows, Babosa and Corona want charm, Brújula show-off and charm. They are in `social.species_lane_overrides`.

### 4.3 Cross-lane combos
A combo gem asks for two move lanes on one beat (or one after the other inside a bar). None before S3.

| # | Combo | Lanes | What you do | From | Who asks | Extra need |
|---|---|---|---|---|---|---|
| 1 | Step song | sing + dance | a note and a step on the same beat | S3 | grazers (Zanco), diggers, canopy, fire | — |
| 2 | Flare cadence | sing + show-off | the display lands on the cadence's last note and is held to the bar's end | S3 | stone, sentinels, stalkers, fliers | — |
| 3 | Hush and answer | listen + sing | a clean hush bar, then the first answer note inside its window | S3 | sentinels, stalkers, stone | — |
| 4 | Drum and freeze | dance + listen | two stomps, then a hush bar with the feet still | S3 | diggers, grazers | — |
| 5 | Groom and hum | charm + sing | hold a groom for 3 beats with a drone under it | S4 | grazers, canopy, sea | a grooming organ; the drone |
| 6 | Gift and bow | charm + show-off | present a gift, then a shape display on the next beat | S4 | stone, stalkers, sea | a presenting organ; a shape display |
| 7 | Strut | dance + show-off | a display held across two steps | S4 | fire, fliers, canopy | — |
| 8 | Glow song | sing + show-off | a light pulse on every sung note; only in the dark | S4 | stone (Ecolumbre), drifters, sea (Sifón) | a light organ |
| 9 | Scent and stillness | charm + listen | release scent from upwind, then hold a hush bar while it comes to you | S5 | stalkers, diggers, sea | `scent_gland` |
| 10 | Sky trill | sing + dance | a trill sung during an aerial figure | S5 | fliers, drifters | wings; the trill |
| 11 | **Full display** | sing + dance + show-off | a note, a step and a display on one beat | S6 | every family's old ones; the crater ending | — |

**Scoring [S]:**
- Both halves Good or better: each half pays **×1.5**.
- One half hit: that half pays ×1.0. The other half is not a Miss.
- Both missed: one Miss, not two.
- The triple: all three Good or better pays ×2.0; two of three pays as a pair.
- The two keys count as together within 60 ms.

Real basis: multimodal courtship is the rule, not the exception. Peacock spiders pair leg waves with a raised fan; sage-grouse pair a strut with air-sac pops; Ecolumbre's own lore syncs low hums with belly flashes.

### 4.4 A lane the creature asks for and you lack
**Recommended default: the creature simplifies, and the bond is slower.**
1. The **first phrase is the species' true phrase**. Gems you cannot answer are drawn **hollow** (the bible's hollow note, extended to every lane). You see exactly which organ you lack. This is the pull to come back.
2. A hollow gem is **never a Miss** and pays nothing.
3. From the second phrase the creature draws only from move lanes and options you have. It keeps one hollow gem per phrase as a reminder.
4. **The price is time.** Your **answerable share** is the sum over its move lanes of weight × (1 if you have every option it asks for in that lane, 0.5 if some, 0 if none). The hush bar needs no organ, so listen always counts in full; a nuzzle counts as "some" charm. Trust per phrase is multiplied by the share [S]. At a share of 60 % a 3-phrase bond takes 5 phrases.
5. **Under a share of 50 % [S] it loses interest** after the first phrase and walks off, with no trust lost. This is the only "you cannot befriend this yet".
6. A combo with a half you lack becomes a single gem of the half you have.
7. **The silent bond.** If a note of its motif is hollow (your voice has too few notes), you can still bond through its other lanes. You get the packmate, the signature part and the behaviour fact, but **not the motif**. Come back with the voice and one echo teaches it. This keeps the bible's "nothing is locked; the voice has to grow" and the existing `min_voice`.
8. A species whose weight for a lane is 0 never asks for it. Using a lane it dislikes still costs trust, as today [code `PREF`].

Why this default: the owner wants both paths fun (pillar 1) and a body that is the player's own (pillar 6). A strict gate would turn organs into keys. Pure partial credit would let a bond stall for a reason the player cannot fix in the moment. Simplifying keeps most meetings playable and still makes the right organ worth its 2 points: it shortens the duel, opens the combos and, for the voice, is the only way to the motif.

Real basis: receivers judge the signals a sender can make. An animal with a poor display is not attacked for it; it is less convincing, and courtship takes longer.

Alternatives: **partial credit only** (hollow gems, no redraw; duels can stall under the bond line), or **strict** (no duel without the species' top lane).

## 5. The growth trade-off
### 5.1 The numbers it must fit
From `docs/evidence/growth/curve.md` on `plan/gl0-curve` (GL-0, 77 checks pass, all [S]):

| Stage | Unlock (min) | Budget | Library at entry | Free points after 2 leg pairs, a mouth and eyes |
|---|---|---|---|---|
| S3 Wanderer | 64 | 8 | 10 (target 8-11) | 4 |
| S5 Climber | 240 | 12 | 18 (target 16-19) | 8 |

- **DNA is not the limit.** Both paper paths end with 1,214 of 1,349 DNA unspent. Every build below costs under 120 DNA in catalogue prices. So the trade-off lives in the **budget**, in the **library** (you must own the organ) and in **the walk back to a nest** (worn parts swap freely at any nest, A205; nests are 400-700 m apart, A158).
- **The trade-off is therefore per outing, not for life.** You leave the nest as a singer or as a fighter, and what you meet on the way judges the body you brought.
- A social organ and a weapon of the same class cost the same 2 points. The mouth is the sharpest choice: a singing mouth with no bite costs no point but takes the bite away.

### 5.2 Three builds at S3 (budget 8)
| | **Singer** | **Hunter** | **Mixed** |
|---|---|---|---|
| Worn (points) | `zanca` 1, `pata` 1, `romo` 1, `ojo` 1, `cresta` 2, `throat_sac` 2 | `pata` 1, `pata` 1, `fauces` 1, `ojo` 1, `pua` 2, `cuerno` 2 | `zanca` 1, `pata` 1, `fauces` 1, `ojo` 1, `pua` 2, `cresta` 2 |
| Where the parts came from | bonds (Rondo, Zancuda), valley fossils | the scout kill, the raider nest, Espinodo or Garfio kills | one of each |
| Sing | 5 notes (8 once Awakening 3 is reached), drone | 3 notes | 5 notes |
| Dance | 4 steps | 2 steps | 4 steps |
| Show-off | shape, volume | shape (horn toss) | shape (crest) |
| Charm | nuzzle | nuzzle | nuzzle |
| Listen | power 0 | power 0 | power 0 |
| Fight | sour spit only; needs the pack | bite, charge, spine volley | bite, spine volley |

### 5.3 Three builds at S5 (budget 12)
| | **Singer** | **Hunter** | **Mixed** |
|---|---|---|---|
| Worn (points) | `zanca` 1, `pata` 1, `romo` 1, `ojo` 1, `syrinx` 2, `throat_sac` 2, `deep_larynx` 2, `oreja` 1, `colour_patch` 1 | `pata` 1, `pata` 1, `fauces` 1, `ojo` 1, sling arm 3, acid spray 2, `horn_crown` 2, `placa` 1 | `zanca` 1, `pata` 1, `pico` 1, `ojo` 1, glide membrane 3, `cresta` 2 (level 3), `pua` 2, `oreja` 1 |
| Sing | 8 notes; drone, glide, grace note, chord, trill | 3 notes | 8 notes (one organ at level 3), no technique |
| Dance | 4 steps | 2 steps | 6 steps, aerial |
| Show-off | volume, colour | shape | shape |
| Charm | nuzzle | nuzzle, present (the arm) | nuzzle |
| Listen | power 1 | power 0 | power 1 |
| Travel | **none: no grip arms, no glide** (the forest floor by day only) | throws; no climb, no glide | glides; no climb |
| Fight | sour spit; needs the pack | bite, charge, throw, acid, armour | bite, spine volley |

### 5.3b What each build can and cannot befriend
The answerable share of §4.4, computed on paper from the weights of §4.2 for each build [S]. **Bold** = full speed or close (85 % or more). *Italic with "silent"* = it bonds, but the motif stays hollow. **✗** = under 50 %: it walks off.

| Family (met from) | S3 Singer | S3 Hunter | S3 Mixed | S5 Singer | S5 Hunter | S5 Mixed |
|---|---|---|---|---|---|---|
| Grazers (S1) | **90** | **90** | **90** | **90** | **90** | **90** |
| Diggers (S1) | **90** | **90** | **90** | **90** | **90** | **90** |
| Stalkers (S1) | **95** | **95** | **95** | 60 | **100** | **95** |
| Stone (S1; canyon S4) | **100** | *85, silent* | **100** | 70 | *85, silent* | **100** |
| Sentinels (S3) | **85** | *65, silent* | **85** | **100** | *65, silent* | **85** |
| Fire (S4) | not met | not met | not met | 82 | *52, silent* | 65 |
| Canopy (S5) | not met | not met | not met | **90** | ✗ 45 | 75 |
| Fliers (S5) | not met | not met | not met | 70 | *55, silent* | 72 |
| Drifters (S5) | ✗ 48 | ✗ 48 | ✗ 48 | 65 | ✗ 48 | 58 |
| Sea (S5-S6) | not met | not met | not met | 75 | ✗ 48 | 60 |
| **Motifs it can learn** | 5 families | **3 families** | 5 families | **all 10** | **3 families** | all 10 |
| **Cannot** | win a fair fight alone; take parts by killing | learn *la*: no *Alarm*, no *Echo* | hold a drone; charge | fight Aguijón or the dusk swarm; reach the canopy road; convince a stalker quickly (no shape display) | **befriend canopy, drifters or sea at all; learn a motif from 7 of 10 families** | hold a drone, glide or trill: slower with desert forms, fliers, drifters and the sea |
| Phrases in reach | *Low step*, *Drum*, *Hush*, *Alarm* | *Low step*, *Drum*, *Hush* | the same four | 9 of 10 (*Tide* at S6) | **3** | 9 of 10 |

How to read it:
- **Nobody is locked out of the early island.** Grazers and diggers are at 90 % for every body: their lanes are a 3-note voice, two steps and a nuzzle. This is "early game stays simple".
- **The hunter is the natural friend of the tough species.** Horns, antlers and tails are honest displays, so a hunter's body already speaks the lane that stalkers and stone want (100 % and 85 %), and its arm presents meat. The S5 singer is at its worst with stalkers (60 %): it has no shape display.
- **The singer's cost is the body, not the bond.** It befriends everything it meets, and it cannot fight, climb or glide.
- **The mixed build never fails and never excels.** It learns every motif, but each trait duel runs at 60-75 % because it has no technique.
- The drifters at the valley spring are heard from S1 and refuse every S3 body: the bible's "heard but out of reach" pull, now with a number.

### 5.4 What the check against the curve shows
1. **Budget pinch is right.** The full voice costs 6 points. At S5 (8 free) it fits only by giving up every travel organ; at S6 (10 free) it leaves 4, one travel organ. Nobody maxes two lanes before S6. The danger sign "the budget never pinches" (growth-loop §5.4) does not apply to a social build.
2. **The pure hunter cannot finish.** The ending needs 5 phrases (A204). Three families sing on 3 notes, so a body with no voice organ stops at 3 phrases, however many silent bonds it makes. One swap fixes it: `horn_crown` out, `cresta` in gives 5 notes and opens stone, sentinels, canopy and fire. **The paper curve's hunter reaches "6/5 phrases" with bodies that spend the full budget on combat** (its own limits section says so). GL-0 needs one more rule: *each path wears a 5-note voice during at least two motif encounters per stage from S3* [S]. This keeps A205's parity; it only makes the hunter visit a nest.
3. **Library fits.** The S3 singer needs 3 parts beyond the starters and the prologue (`zanca`, `cresta`, `throat_sac`) out of a library of 10. The S5 singer needs 6 social parts out of 18. Both are within the curve's counts, if the fossil nodes and the proposed signatures hold (§1.8).
4. **`cresta` may dominate.** For 2 points it gives 5 notes and a display. GL-B4 (no part worn by over 70 % of best runs) should watch it; the first fix is to drop its display to a level-2 form.
5. **The 8-note voice can arrive early.** "Two voice organs" is 3 points with a singing mouth, and "one at level 3" is possible at S3 because the level cap equals the stage. The bible plans 8 notes for S5. Proposed: 8 notes also need Awakening 3 (12 species understood, late S3 to S4) (§9 Q6).
6. **DNA parity is untouched.** Nothing here changes what a bond or a kill pays.

## 6. Data drafts
### 6.1 `lore/social/organs.json` (new, schema `cpore.social_organs/0-draft`)
- `moves`: the five move lanes.
- `base`: what a body has with no social organ.
- `vocabulary.<move>`: `by_power` (sing, dance, listen), `techniques` or `figures`, `classes` (show-off), `gestures` (charm), each with its input and the organs that give it.
- `organs[]` (42): `id`, `name`, `status` (existing / new / planned / legendary), `points`, `dna_cost`, `lanes[]` (`move`, `role` primary or secondary, `power`, `gives`), `sources[]` (`how` = signature, kill, carcass, fossil or landmark; `from`; `stage`), `real_refs`, `also`.
- `proposed_signatures[]` (10): species, organ, the lore line behind it.
- `counts`. The schema notes in the file define every field and the lane-power rule.

### 6.2 `lore/songs/families.json` (extended)
- Each family gains `duel`: `lane_weights`, `preferred_lanes`, `trait`, `asks` (what it asks for inside each lane), `combos`.
- A new top-level `social` block: `windows`, `trait_level`, `stage_caps`, `species_lane_overrides`, `traits[]` (10, each with `features`, `traditions`, `why_here`, `levels[]` with `windows_ms`, `answer_organ`, `read_organ`, `synth`), `combos[]` (11), `combo_rules`, `missing_lane`.
- A habitat trait's `applies_to` is computed from `lore/variants/primigenia.json`, so it changes when the forms do.
- Seven schema notes were appended. No existing value changed.
- `tools/lore/validate.py` reads neither file yet. AT-0 decides whether to import them or fold them into the atlas file.

## 7. What it would take to build (no brief is written here)
Nothing launches from this plan. When the owner approves, each row needs its own brief and tracker test. Ids come from `docs/STATUS.md` at launch (today: events next free 40, snapshots 23).

| Step | What | Depends on | Critical C? |
|---|---|---|---|
| SO-A | validate both data files in `tools/lore/validate.py`; rule SO-R1 | AT-0 | no |
| SO-B | lane power from worn parts; vocabulary per lane; the 8 new parts in the catalogue | GL-2 (budget), A208's species-id fix | yes |
| SO-C | the body column, hollow gems, the simplify rule | LL-4 (dance, show-off) | yes |
| SO-D | listen: lead time, tells, the hush bar | SO-C | yes |
| SO-E | traits at level 1, sentinels first (the simplest), then desert and stalkers | AT-4, SO-B | yes |
| SO-F | combos; levels 2 and 3 | SO-E | yes |
| SO-G | the synth side of each trait | `audio.md` | no |
| SO-H | animations: listen, hush, the figures, the display forms | `action-anims.md` rounds | no |

## 8. Tests (the [S] numbers above are checked here)
| Test | Measures | Pass [S] |
|---|---|---|
| **SO-T1 vocabulary** | for 12 organ sets, the options each lane offers | equal to §1.3-1.7's tables |
| **SO-T2 missing lane** | a bot lacking the top lane of 5 species | bonds in at most 2× the phrases of a full body; a hollow gem never produces a Miss; under a 50 % share it walks off with no trust lost |
| **SO-T3 windows** | a bot with ±40 ms and ±100 ms timing noise on each trait at level 1 | at ±40 ms 90 % or more of gems are not Misses; at ±100 ms 60 % or more |
| **SO-T4 build spread** | the six builds of §5 against every family | the shares of §5.3b within ±10 points; every build has a family at 85 % or more and one under 70 % from S5 |
| **SO-T5 simple start** | S1 and S2 in the valley | no body column, no trait, no combo |
| **SO-T6 sources** (SO-R1) | 20 seeds | every new organ has a no-kill source and a kill source |
| **SO-T7 by ear** | the owner hears two families' duels blind, with the synth | names which is which for 8 of 10 traits |
| **SO-T8 the hunter's ending** | a hunter bot with one voice swap per stage from S3 | 5 phrases; DNA within ±15 % of the befriender (A205) |
| **SO-T9 fun** | the owner plays one duel per trait | says which traits felt like music and which felt like a test |

## 9. Open questions for the owner (recommended default in bold)
1. **A lane you lack:** **the creature simplifies and the bond is slower (trust × the share of its lanes you can answer, up to 2× the phrases); under a 50 % share it walks off; a motif you cannot sing gives a silent bond (friend and part, no motif).** Or partial credit only, or strict, or no silent bond (no motif, no bond).
2. **Two traits beyond A209's eight:** **yes: stone sings with its echo (a round), drifters sing in free time; diggers stay plain outside the desert.** Or keep only the eight, and stone and drifters stay plain.
3. **The 8 new organs** (`throat_sac`, `deep_larynx`, `syrinx`, `resonant_chest`, `supple_spine`, `colour_patch`, `scent_gland`, `cheek_pouch`) **and the 10 proposed signatures of §1.8:** **accept them as the starting set; Rondo keeps `romo`.** Or fewer organs (fold the larynx into the chest, drop `cheek_pouch`).
4. **Is a per-outing trade-off enough?** Parts swap freely at any nest (A205), so the singer-or-fighter choice lasts one outing. **Yes: keep it per outing; the walk back is the cost.** Or lock one "nature" per body stage (harsher, clearer), or let a duel count only organs worn since the last sleep.
5. **The hunter must wear a voice on some outings to finish (§5.4).** **Accept it and add the rule to GL-0.** Or let a silent bond teach the motif anyway (the voice stops mattering), or lower the ending to 3 phrases.
6. **The 8-note voice:** **two voice organs (or one at level 3) plus Awakening 3, so it arrives at S4-S5 as the bible plans.** Or as written today (possible at S3 for a specialist).
7. **Credit and review of the borrowed traits:** **list the traditions in the credits and in RESOURCES.md, never in the game's text; one outside listener who knows them hears the build before v1.** Or no review.
8. **Keys in song mode:** **number row for notes, WASD + Q E for steps, Space for show-off, F for charm, hands off for the hush bar.** Or one modifier key that turns the number row into the other lanes.
9. **Valley base forms never show a trait, and the first phrase of a first meeting is always plain:** **yes.** Or traits everywhere once the body reaches the stage.
10. **The night rule for displays (light ×1 at night, the rest ×0.5; the reverse by day):** **yes.** Or no day and night difference.
11. **A "Plain songs" assist option that keeps every duel at trait level 0:** **yes, with Wide and Rhythm only.** Or no new option.
