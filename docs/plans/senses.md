# Senses plan: sentinel, eyes, heat, tremor, radio (A125, A129, A130)

> **Owner amendments (A133, 2026-11-25):** the underwater sense is **sonar** (echolocation), replacing underwater eyes; its section, physics and price are to be rewritten before its build step. Radio organ and herd array are dropped, questions 7-8 void; the crystal set stays design-only for the civilisation stage (A134). The other defaults are accepted.

Status: **plan, 2026-11-25. Nothing here is approved to build.** The owner asked for this document (A130). Section 12 holds the questions.

How to read the numbers:
- **[V]** the source page or data file was opened for this plan. **[V-sec]** seen only as a search extract or abstract; link in §13.
- **[C]** computed here from the stated inputs (Python, not committed). Only as good as the inputs.
- **[code]** read from the source at 194b49ad. **[own]** owner decision (A number). **[plan]** from an accepted plan.
- **[S]** starting value, checked by the named test (T1..T14, §10). A table labelled [S] covers every unmarked number in it.
- **[U]** from memory or a guess, not verified.
- **REAL**, **STRETCH**, **LEGENDARY** tag plausibility (A91). A normal organ must be REAL in kind; STRETCH marks a range or use beyond nature.

## 1. Summary
1. **First slice is the sentinel with parts that already exist** (`oreja`, `tallo`, `antena`): no new part id, no snapshot bump. Stand still and raise the body: a direction cue names an unseen threat before it reaches you.
2. Today there is **no player perception in C**: the wild notice you by a flat circle, and you see everything the camera sees. A sense has nothing to reveal until something can be hidden. So the plan adds concealment for a few ambushers, and leaves ordinary animals visible as they are.
3. The core answers one question, **who notices whom, by which channel, how surely**, in integers. Godot only draws it.
4. Each sense has one job, one blind spot and one price. Heat is stopped by 0.1 mm of water; colour eyes are weak in the dark; dark eyes are dazzled; tremor needs still feet.
5. **Only one sense is in focus at a time**; the others give faint hints. This is the main guard against clutter and against one all-seeing creature.
6. Radio from stars: an organ is physically hopeless as a normal part, so it is **LEGENDARY**. A herd as a synthesised dish does not work (nerves are a million times too slow); **a herd touching nose to tail as one long wire does make sense**, as a stretch.
7. The crystal set needs no power but a strong nearby transmitter. It cannot hear stars. It belongs to a later stage, hears lightning and other people, and is a different pleasure from the organ. Keep both.
8. Wild animals use the same function with their own sense table, so a player can defeat a heat hunter by standing in water and a tremor hunter by standing still.
9. Seven new part ids if everything ships; the 64-bit mask cannot hold them (§7). Slices S0-S2 need none.
10. Recommended: S0-S2 (sentinel and concealment) after A108; tremor with the dune lab worm; heat next; the rest after the creature loop is tuned.

## 2. What exists today
| Topic | Today | Where [code] |
|---|---|---|
| Wild notices player | Species `sight` (10-30 m) as a flat circle. Aggressive: hostile within 28 m. Territorial: player near its home. Timid: flees at half `sight`. Attacked: 2 x `sight` | `stage_world.c:14-50`, `:1651`; `stage_social.c:187-197` |
| Light, hills, trees, cover, movement, noise | **Not used** for noticing. Night only changes who is awake | `stage_secrets.c:52-70` |
| Concealment | Only the sleeping nocturnal species, within day hours and beyond 6 m; then nobody can see or target it | `cp_stage_creature_hidden` |
| Player perception | None. Godot gets every creature; the far-zoom icons draw every one that is not asleep; health bars appear up to 55 m, full to 28 m | `cpore_world.cpp:539`, `island.gd:959`, `creature_bars.gd:12` |
| Agent observation | Every non-sleeping creature within 40 m, through hills | `stage_world.c:2330` |
| `creature_state` "alert" | Distance only, text for agents and UI | `stage_world.c:2245` |
| Sense parts | `ojo`, `tallo`, `antena`, `oreja`, `eye_stalk`, `eye_triad`: catalogue entries with a cost and **no effect** in the stage | `stage_parts.c` |
| Older stages | The land gym has `sight`, `hearing`, night loss ("takes sight, leaves hearing"), and the underground rule. Pattern to reuse, separate code | `land.c:1195-1225` |
| Cover and trunks | 0..255 undergrowth and trunk circles with height, derived from the island (M3) | `world.h:170-195` |
| Substrate | **No substrate map** (A66 notes it). Sand, soil and rock must come from climate and terrain | A66, STATUS |
| Raids, ambush AI, sentinel, stealth | Designed (G18, G23, A88), **not in the C stage**. `CP_DEED_STEALTH` is read by creature types but no writer was found | grep |
| Friends | Do not follow or fight until A108 | `pack-defend.md` |
| Underwater play | Swimming not built (G64, P6): deep water over 0.7 m blocks | `stage_world.c:258` |
| Versions | Snapshot 16, next event 32, stage version 4. A108 is expected to take snapshot 17 and event 32; energy has 18-24 pencilled in, artillery one to three more | STATUS, [plan] |

Two leaks to settle before any "fair" claim: the far-zoom icons and the 40 m agent list show every creature whatever lies between (S1, question 3).

## 3. The senses: real basis and the physics

### 3.1 Hearing and the raised lookout (REAL)
- Meerkat sentinels climb to a raised spot and scan while others feed; short calls let the group feed more and long calls make it more watchful [V-sec 1]. Our "calm call, urgent call" pair is this finding.
- Barn owls catch prey in total darkness by sound, with errors near 1 degree in a laboratory [V-sec 2]. Cats and barn owls are about equally sensitive up to 7 kHz [V-sec 2], so "ears better than any animal" is not claimed.
- Sound falls 6 dB per doubling of distance [C, spherical spreading]. A runner 10 dB louder than a walker is heard at about 3 times the distance [C]. Wind, surf and waterfalls mask it.
- Height: looking over undergrowth is the sentinel's whole benefit. Raising the eye from 0.8 to 1.6 m moves the geometric horizon little, but clears 1 m grass at all ranges [C].

### 3.2 More colours: UV (REAL, some claims disputed)
- Reindeer eyes pass UV; lichen and probably fur look dark against UV-bright snow [V-sec 3], and a later study argues the lichen case is open [V-sec 3]. The famous kestrel and vole-urine story was challenged by measurements in 2013 [V-sec 4]. **We do not use urine trails as the headline.** Headline uses: dark fur on snow, flower and fruit marks, pale ice, insect-like patterns on our own creatures.
- In clear water the absorption length is 4.3 m at 350 nm, 8.5 m at 375 nm and 40 m at 500 nm by the opened table [V 5, C]. That old table overstates visible absorption compared with newer work [U], so read it as ordering only. **UV is useless past a few metres under water.**
- **Price: poor in the dark.** Nocturnal animals usually give up colour for sensitivity [V-sec 6]; in dim light photon noise and receptor noise limit colour vision [V-sec 6]. Splitting light over more receptor types leaves fewer photons each: with n equal classes, noise per class rises about sqrt(n) [C]. Geckos and some hawkmoths do see colour at dim light but give up spatial and temporal resolution [V-sec 6]: that is the level 5 relief.

### 3.3 Heat pits (REAL; range STRETCH)
- Snakes sense radiated heat with a pit organ; nerve sensitivity is quoted near 0.001-0.003 C [V-sec 7]. A 2006 behavioural study used a warm source at 10-160 cm and found thresholds about 3.2 times better than the 0.1 mW/cm2 from earlier electrophysiology [V-sec 8], so about 0.31 W/m2 [C]. The exact distance in that paper was not verified.
- **Coarse, warm blobs only:** a study found no evidence of resolving details of 9 degrees or less, and patterned backgrounds hid targets [V-sec 9]. **Hot ground hurts:** strike success fell from 100 % to 55 % with a warm (40 C) background [V-sec 9]. Mosquitoes use thermal infrared to about 70 cm, only with other cues [V-sec 10].
- Distance where a body crosses 0.31 W/m2, from a point-source model at 20 C background (surface emissivity 0.95) [C]:

| Target (surface above background, projected area) | Range at 0.31 W/m2 | at 0.031 (10x finer organ) |
|---|---|---|
| Mouse-size, +10 K, 0.005 m2 | 0.5 m | 1.7 m |
| Player-size, insulated, +3 K, 0.3 m2 | 2.3 m | 7 m |
| Player-size, bare, +8 K, 0.3 m2 | 3.7 m | 12 m |
| Giant, +6 K, 5 m2 | 13 m | 41 m |

So 4 m is realistic and 12 m is a STRETCH by a factor of ten in sensitivity. Ranges scale with the square root of area and of the temperature difference (near background temperature).
- **Water:** absorption at 10 um is 638 per cm [V 5], so 1/e depth is 16 um; 0.1 mm of water passes 0.17 % [C]. At 3 um it is 11394 per cm [V 5]. Conclusion: **heat pits are blind under water, through rain-wet skin, mist drops and mud**, and a wet animal hides its heat until it dries. This is the owner's price, and it is real.
- Night vision by heat needs no light: the sense that beats darkness on land.

### 3.4 Polarised light (REAL)
- Under water, polarisation plus brightness raised target detection range by 70-80 %, with an upper limit of about 15 m for big eyes [V-sec 11]; it helps in turbid water (cuttlefish tested) [V-sec 11]; contrast fades quickly and works under about 12 m [V-sec 11].
- On land: sky compass on a partly cloudy day [U], water glints seen from far, shiny carapaces stand out. Price: useless at night (the clear-moon sky is a later extra), under full cloud, or on matt fur.

### 3.5 Big dark eyes (REAL)
- A 27 cm squid eye is argued to see the glow disturbed by a sperm whale at about 120 m, in water deeper than 500 m; the reading is disputed [V-sec 12]. Large eyes mainly help with large dim targets.
- Night: sight light factor rises with pupil area: twice the pupil diameter gives 4 times the light [C]. Price: more eye mass, day dazzle, lower acuity (bigger receptors or pooling, same trade as §3.2), and visible eye shine.

### 3.6 Sonar (A133: replaces underwater eyes) - PROPOSAL, marked for planner review
The old underwater-eye text (acuity, lens shape) is withdrawn; no underwater-eye maths is in S0. This section is a proposal by the S0 agent; ranges and levels below are [C] from the stated inputs, thresholds are [S]/[U]. Nothing here is built; S0 adds no sonar code.

**Sources.** Opened: [Sonar, Wikipedia](https://en.wikipedia.org/wiki/Sonar) (the sonar equations: active SL - 2PL + TS - (NL - AG) = DT, passive SL - PL = NL - AG + DT; first 100 000 characters read, it gives no spreading or absorption numbers); [Animal echolocation, Wikipedia](https://en.wikipedia.org/wiki/Animal_echolocation) (bat calls 60-140 dB, 133 dB for aerial hunters, 11-212 kHz; moths hear bat calls; "whispering" bats; first 100 000 characters); [dolphin clicks, PMC3253102](https://pmc.ncbi.nlm.nih.gov/articles/PMC3253102/) (source levels 164-217 dB re 1 uPa peak to peak, 189-200 dB at 2-6.5 m on cylinder targets of -22, -28, -34 dB, peak frequency 25 to over 50 kHz, own clicks heard 15.7-35.9 dB below their level); the R `oce` page for seawater absorption (one value: Fisher and Simmons 0.52 dB/km at 10 kHz, 35 PSU, 4-5 C, 500 atm; the page gives no formulas). Not opened, search extracts only: Francois and Garrison 1982 and the NPL calculator for absorption; Urick for target strength. **The Thorp absorption formula below was written from memory, the search result garbled its coefficients: [U], to be checked against Thorp 1967 or Francois-Garrison before use.** Wikipedia "Acoustic attenuation" and "Underwater acoustics" were opened and contain none of the numbers.

**Physics for the game.**
1. Echo time: two-way, t = 2r / c with c = 1500 m/s in water [U, textbook value]: 75 m is 100 ms, 7.5 m is 10 ms. In integers: t_us = 2 r_mm * 1000 / 1500 (r_mm * 4 / 3 us). The click rate is the sonar's speed limit (the bat page: a 100 ms gap reaches about 17 m in air; the water equivalent is 75 m).
2. Echo level: EL = SL - 2 TL + TS, with TL = 20 log10(r) + alpha r (spherical spreading plus absorption). Spreading alone costs 6 dB one way and **12 dB for the echo** per doubling of range. [C]
3. Absorption, Thorp (dB/km, f in kHz) [U]: alpha = 0.11 f^2/(1+f^2) + 44 f^2/(4100+f^2) + 2.75e-4 f^2 + 0.003. Computed: 1 kHz 0.07, 10 kHz 1.19, 30 kHz 8.3, 50 kHz 17.5, 100 kHz 34.1. Fisher-Simmons (opened, deep cold water) gives 0.52 at 10 kHz, so absorption depends on depth and temperature: treat Thorp as the shallow-sea value. **A higher click frequency sees smaller things but reaches less far**: the trade between kinds.
4. Detection: echo heard when EL >= NL + DT. The threshold NL + DT = 70 dB re 1 uPa is an assumed starting value [S] (not sourced; T-SO1 below sets it from play).
5. Range [C, solved with the numbers above]:

| Click | Target strength | Echo range |
|---|---|---|
| 190 dB, 50 kHz | -34 dB (46 mm cylinder, small fish) | 113 m |
| | -22 dB (180 mm cylinder) | 192 m |
| | 0 dB | 425 m |
| | +10 dB (large body) | 568 m |
| 180 dB, 25 kHz | -22 dB | 143 m |
| 170 dB, 50 kHz ("whisper") | -22 dB | 76 m |
| Same threshold, one-way: a listener hears the 190 dB click out to | | 2.9 km (50 kHz), 5.7 km (180 dB, 25 kHz) |

The one-way range is 15 to 40 times the echo range in the table: **a click gives away the caller far beyond what it sees**. The echo ranges are far beyond play scale (island view is tens of metres): the game scales them down by one named factor (proposal: 1 game metre = 4 real metres) [S], in `senses.h`.
6. **Target strength by size and softness** [S, shape sourced only by the dolphin cylinders]: TS = TS0 + 10 log10(size ratio^2) for hard bodies (area law), where a 46 mm cylinder is -34 dB and a 180 mm one -22 dB (the opened cylinders differ by 12 dB for 3.9x length, close to 20 log of the length ratio, 11.8 dB [C]). Softness: a body full of gas or fat reflects less. Proposed Q10 offsets by class: shelled or bone -0 dB, flesh -6 dB, soft jelly and fat -15 dB, gas bladder +10 dB [U, guesses to check against Urick]. Fish with a bladder are loud targets, jellies nearly invisible: a counter.
7. **Click reveals the caller.** Every click is a noise event: within the one-way range of the click any listener with hearing gets bearing and size class of the caller, never species. A quiet click (whisper, 170 dB) shortens both ranges and halves the benefit of listeners: a stealth choice.
8. **Passive listening gives direction only** (no echo, no range, no shape): hearing level and a bearing sector (the S1 hearing machinery in water, plus the arrival gap from the tremor timing function). Free, silent, short of detail.
9. Bat precedent: moths hear bat calls; some bats whisper. REAL.

**Price and counters.** Clicks cost energy and time (one pulse per round trip), masked by surf and snapping shrimp [U]; a click answered by a predator's passive listening is a death sentence; sonar is blind to soft things and sees nothing through sand or in air; high-frequency sonar is short ranged.

**Snapshot and part-slot impact (proposal).** S0: none. Build step (not before S1): sonar is an eye-pair kind (like eye kinds, section 7), `eye_stalk`-style mount, **one new part id** (`sonar_melon` or similar), or a field on an existing part if the 64-bit mask is not widened (fallback in section 7). Evidence per channel adds a `sonar` channel to the 4 x u16 (it becomes 5, 18 bytes per wild instead of 16: a snapshot size change in the same bump as S1, so the S1 bump should reserve it). Click timer 1 u16 per emitting creature. Stage version +1 only if wild noticing uses clicks (S3). Events: reuse `SENSED`; a click event is visual-only. Swimming (G64) must exist first: **sonar waits for the sea stage**, so none of this is needed before S3.

**Open questions for the planner.** (a) 1 game metre = 4 real metres, or a per-species scale? (b) Does a listener hear a click through the surface, from land? (default: no, air to water loses 60-70 dB [U]). (c) Is sonar a player kind, or a wild kind (the worm's counterpart in water)? (d) Verify Thorp, c, TS offsets and NL + DT, and decide the T-SO1 test: "an eavesdropping predator and a clicking prey, 50 runs: whisper clicks halve both detections".

### 3.7 Tremor sense (REAL; range STRETCH in the dune)
- Sand scorpions use surface waves of about 50 m/s in loose sand over a few decimetres, 200-500 Hz [V-sec 15]; arrival timing at the feet gives direction [V-sec 15]. Namib golden moles are reported to locate sources from up to 20 m [V-sec 16] (one abstract). Elephant signals: 2.2 km in one model, 6.4 km for rumbles and 3.6 km for a fast walk in another [V-sec 17]; ground speeds of 248-264 m/s measured [V-sec 17]. Human footsteps were detected by geophones at 10 m (an old patent figure) to 64 m mean at 50 % probability in a field trial [V-sec 18].
- Rock (NEHRP class B) has shear speed 760-1500 m/s, stiff soil 180-360 [V-sec 19]. Surface waves are a little slower.
- Distance for an amplitude drop, model exp(-pi f r / (Q v)) / sqrt(r), with **assumed** Q and v [C, U]:

| Ground | v, Q, f | 1/e length | drop to 1/30 | drop to 1/100 |
|---|---|---|---|---|
| Loose dune, small prey | 50 m/s, 20, 300 Hz | 1.1 m | 4 m | 5 m |
| Loose dune, heavy steps | 100, 20, 30 Hz | 21 m | 36 m | 56 m |
| Compact soil, heavy steps | 250, 30, 20 Hz | 119 m | 121 m | 229 m |
| Rock, heavy steps | 1500, 100, 20 Hz | 2.4 km | 566 m | 1.9 km |

The shear Q of about 20 comes from shallow dry sand at 3-6 m depth [V-sec 20]; the other Qs are [U]. Coupling of a soft foot is weaker on rock, so game rock gets a 0.3 amplitude factor [S, T6].
- **Direction trade, all from timing [C]:** feet 1 m apart are 20 ms apart in 50 m/s sand but about 1 ms apart on rock. Loose sand gives short range and good direction; rock gives long range and a vague direction. This trade is the gameplay.
- Wave travel is instant in play: 40 m at 50 m/s is 0.8 s [C].
- Price: works only while standing still with feet on the ground, is deaf in the air and in water, and your own steps mask it. Rain, surf and herds are noise.

### 3.8 Radio (LEGENDARY for stars; crystal set REAL later)
**Dish size.** Beam width is about 1.22 x wavelength / diameter [C]:

| Frequency | wavelength | 0.3 m organ | 1 m organ | 30 m line | 100 m |
|---|---|---|---|---|---|
| 20 MHz | 15 m | no direction | no direction | 35 deg | 10 deg |
| 150 MHz | 2 m | no direction | 140 deg | 5 deg | 1.4 deg |
| 1.4 GHz | 0.21 m | 50 deg | 15 deg | 0.5 deg | 0.15 deg |
| 10 GHz | 0.03 m | 7 deg | 2 deg | - | - |

- Below 3-10 MHz the Earth's ionosphere blocks the sky [V-sec 21]. Our planet's field is 1.8 times stronger (F14); its ionosphere is an open question. A grown resonant strand at 20 MHz is 7.5 m, longer than most bodies.
- **Signal sizes.** Jupiter's decametric emission can reach 1e-19 W/m2/Hz, storms in a teaching set about 1.4e-20 [V-sec 22]; Cygnus A is 17 350 Jy at 74 MHz [V-sec 23]. Galactic sky, extrapolated from 20 K at 408 MHz [U] with slope 2.55 (measured near 2.58 [V-sec 24]): about 44 000 K at 20 MHz, 257 K at 150 MHz [C]. An ideal 20 MHz antenna sees about 6e-13 W of galaxy noise in 1 MHz [C]. The dominant thing up there is **the hiss of the galaxy itself**, stronger as its core rises. That is the honest signal, and it points at the Space-stage goal (Q19).
- **Other species.** With an ideal 1 m2 receiver, 1 Hz band, 100 s, the 5-sigma floor needs a sender of about 8e15 W EIRP at 4.2 light years; with 1000 m2, 8e12 W [C]. A beam aimed at us is required. In the creature stage this is only a story beacon.
- **Is an organ plausible?** No radio-sensing organ was found [U, absence]; theory puts weak field effects below thermal noise in cells [V-sec 25]. Robins' magnetic compass is disrupted by broadband noise of about 2 kHz-9 MHz at levels 100-1000 times below exposure limits, mechanism unclear and contested [V-sec 26]. So animals can be *disturbed*, not tuned. Membranes answer in milliseconds [U]. Verdict: **LEGENDARY**, as grown conducting loops with crystal grains acting as a rectifier, a stretch, marked as the A91 exception.
- **Herd array.** A synthesised dish needs each antenna's phase to about a tenth of a cycle: 5 ns and 1.5 m at 20 MHz, 0.67 ns and 0.2 m at 150 MHz [C]. Nerve timing is milliseconds, about a million times worse. So coherent array: **no**. Adding powers instead improves noise by sqrt(N): 2.8 for 8 animals, no resolution gain [C]. **What works:** the animals touch in a line through a conducting strand and become one resonant aerial; a 15 m line of 4-6 bodies is a half wave at 10 MHz and 7.5 m a half wave at 20 MHz [C]. Direction then comes from turning the line until the hiss dies (a null), like a loop aerial, not from computing.
- **Crystal set.** No amplifier; a set can be heard with about **50 pW at the antenna** by headphone, and AM broadcast to about **25 miles (40 km)** [V 27]. Galena begins to conduct near 0.2 V by one forum post [V-sec 28]. For 50 pW a short aerial needs 4.7e-15 W/m2 (1.9 uV/m) at 1 MHz [C, loss free]. Real aerials are much worse. To pull 50 pW from Jupiter's strongest storms over 10 MHz needs 100 m2 of effective aerial [C]: no. **A crystal set cannot hear stars, but hears lightning and any strong nearby sender.** It needs a wire, earth, a crystal and a listener with hands.

## 4. Gameplay: what each reveals, and its price
All numbers [S] unless marked. Ranges grow linearly from level 1 to level 5 (G37 levels).

| Sense | Reveals | When it matters | Price (blind spot) | Energy cost | Range L1 - L5 | Tag |
|---|---|---|---|---|---|---|
| **Sentinel hearing** (`oreja`, `antena`) | Movement out of sight: direction wedge, size class; never species until seen | Dense forest, night, raids, ambushers | Loud places (surf, waterfall, wind 8 m/s) cut range to 40 %; you must stand still | +1 % of rest | 15-35 m walker, x2.5 runner | REAL |
| **Sentinel sight** (`tallo`, `eye_stalk`) | Hidden shapes over cover and rises, posture up | Open plain, rocky ridge, nest watch | Night, fog, canopy; the raised body is **seen +50 % farther** | +1 % | 40-70 m (daylight) | REAL |
| **UV eye** | Fruit, flowers, fur on snow, pale bone and marks, fake cover broken | Alpine, meadow, day | x0.6 sight at night; nothing under water past 4 m | +2 % | on screen only | REAL |
| **Heat pit** | Warm bodies in dark or behind thin leaves (not rock): soft blob | Night, caves, ambush predators | Blind under water and to wet or muddy bodies; hot ground at noon | +2 % | 4-12 m (giant x3) | STRETCH over 4 m |
| **Polarised eye** | Water, glass, carapace gloss, sky compass to nest, fish under glare | Coast, desert, cloudy navigation | Night, overcast, matt fur | +1 % | 30 m, 12 m under water | REAL |
| **Big dark eyes** | Full-strength sight at night (light factor x2) | Night hunts, caves | Day: sight x0.7 and a 2 s adapt; eye shine seen +20 m | +3 % | - | REAL |
| ~~Underwater eye~~ | Withdrawn (A133): replaced by sonar, section 3.6 | | | | | |
| **Tremor feet** | Steps, digging, worm; direction and weight class | Desert, burrowers, herds | Still feet only; deaf in air, water, and your own steps | +2 % | by ground: dune 12-30 m, soil 25-50, rock 40-80 (vague) | STRETCH in dune |
| **Radio organ** | Storms (lightning) and the galactic core's rise; a story beacon | Night, weather, the space stage hint | Takes the legendary slot (A87), +50-100 % burn, minimum brain; nothing about animals | legendary | sky, storms 20 km [S] | LEGENDARY |

Energy costs use the share of rest shape of diet-energy §3.2, where the electric and other glands cost 3 %. Vision is estimated at 15 % of resting metabolism in a 1 g fish and 5 % at 8.5 g [V-sec 29]; extrapolating that to a 39 kg body gives under 0.1 % [C, far outside its range], so 1-3 % is a game value (T8).

### 4.1 What good looks like, by situation
| Situation | Best sense | Wrong sense |
|---|---|---|
| Ambusher in tall grass, day | Sentinel hearing, UV | Heat (hot ground) |
| Ambusher at night | Heat, dark eyes | UV |
| Raid coming | Sentinel + tremor (a group is many steps) | Any one alone |
| Worm | Tremor (soil edge), standing still on rock | Running, heat |
| Burrower under you | Tremor | Sight |
| Cave | Heat, hearing | Polarised, UV |
| Coast and shallows | Polarised, underwater | Heat |
| Long cloudy trek | Polarised compass | - |

### 4.2 Sentinel role
- **Player stance (S1):** hold still, press the sense key: the body rises (Emil motion rules, under 250 ms UI; the body pose itself is animation). Vigilance takes 1.5 s to fill [S].
- **Friend role (S2, after A108):** one bonded friend stands on high ground near the nest or pack. It calls: a short calm note every 8 s (silent on the HUD, safe to feed), a long note for a threat. A sentinel **does not eat**, and has a bout of 60 s before it wants relief [S]. Rotating two sentinels is the skill.
- **Fairness:** it misses: rear 120 degrees blind, ×0.5 by night without dark eyes. A hunter **hears the alarm too** and either breaks off (first 10 s of surprise lost) or goes for the sentinel (30 % [S], seeded).
- Lead time = (detect range - range where the attack starts) / speed, at run Froude 1.5 and body radius 1 m: 2.87 m/s [C, before `wild_k`]. Open chaser (Garfio, 28 m): L1 sight 40 m gives 4.2 s, L3 55 m gives 9.4 s. Night ambusher starting at 8 m and walking in: hearing L1 15 m gives 2.4 s, L3 25 m gives 5.9 s, L5 35 m gives 9.4 s [C]. A slower stalker gives more. **Target: 2 s or more at L1, 5 s at L3** (T2); a raid, 15 s with a friend sentinel (T5).
- Combos: shield formation (A124) forms inside the warning; artillery (A121) may pre-aim by the sentinel's cue but **not** shoot unseen targets (question 11); flush and strike (A125) uses heat or tremor to find the hider.

### 4.3 How they stack
1. **One focus sense, others passive.** Focus gives full range and the cue; passive gives a hint at 40 % of range. Switching takes 0.6 s [S].
2. Two senses agreeing raise confidence faster (evidence adds, capped at 1), never range. Example: hearing hint + tremor hint = known direction and size.
3. No duplicates: two heat pits give the better level, not the sum. Two eye pairs allowed at most; each pair has one kind (air, UV, polar, dark, water). A second pair halves acuity gain and costs its own energy.
4. Any creature may have at most **3 senses beyond plain eyes**, and the energy and slot costs limit it sooner.
5. Confidence: 0 none, 1 hint (a sector of 60 degrees), 2 located (position, size class, updates at 2 Hz), 3 identified (species, needs sight or prior codex entry).

### 4.4 The fair rule: senses answer "is something there?", not "what is everything?"
- **Plain play is never worse than today.** No sense hides an ordinary animal that the camera sees now. Only marked concealed creatures (ambushers, burrowed things) are hidden.
- **No list, no permanent radar, no minimap dots for hints.** A cue lives 4 s, then fades; max **3 cues at once**, the nearest and most dangerous first.
- **Everyone gets a fair warning.** Any attacker from concealment gives a tell visible with no organ (rustle, dust ripple, shadow) at least **0.9 s** before its first hit [S]. The worm, where being swallowed is certain (A130), must have a longer plain tell: sand ripple for at least 4 s [S]. Senses buy time, not survival.
- **No sense reveals** secrets (shards, caves, recipes), friend state, or health; it points to the kind of place ("cool draught", "dug soil").
- Each sense has a counter the enemy can use and the player can use: wet, mud, stillness, rock, wind, light.
- Unknown animals show as a shape and a size class until seen.

## 5. On screen (LOOK)
Rules from `LOOK.md`: no outlines, no glows that break naturalism, no oversaturation, no heavy blur.

| Sense | Screen | Not |
|---|---|---|
| Hearing | Short arc sector at the feet ring, plus a directional sound | Radar |
| Sentinel | The body rises; the same arc, one notch longer per confidence; posture of friend says the rest | Text box |
| UV | Small local value shifts on tagged materials (flower centres brighter, fur darker on snow), no colour grade of the world | Purple filter |
| Heat | Within range only, a soft, coarse, slightly moving brightness lift with about 9 degree blobs on warm bodies, desaturated, under 20 % of pixels | Rainbow false colour, outline |
| Polarised | Glare darkens on water, gloss lifts on shells, a thin compass tick on the ground ring | Screen overlay |
| Dark eyes | Exposure and contrast of the night, with the true sky darker (night-sky plan) | Night-vision green |
| Underwater eye | Blur removed | Permanent vignette |
| Tremor | Ring ripples on the ground at the creature's feet travelling *to* it from the source side; amplitude is size | Full-screen shake |
| Radio | Stargaze lens: a hiss that rises with the core; null found by turning | HUD meter |

- One accent per cue, 250 ms ease-out, never from scale 0; keyboard triggers do not animate (Emil).
- The heat look is **an exception to LOOK §5**, small and only in focus (question 5).
- Far-zoom icons: hints never appear there; they already show plain animals (question 3).

### 5.1 Accessibility
- Every cue is **shape and position and sound**; colour is only an addition. About 8 % of European men and 0.4-0.5 % of women have red-green deficiency [V-sec 30]. Heat is a **brightness** scale, never red to green.
- Nothing flashes more than 3 times per second (WCAG 2.3.1 [V-sec 31]); pulses at 1 Hz or slower; no red full-screen flash, no sudden bright flash, and no dazzle effect on screen: the day-dazzle of dark eyes is a gradual dim, not a white flash.
- `reduced_motion` (already in `Style`) replaces ripples and arcs by static arrows; a subtitle option names the cue ("steps, left, large"). Audio cues stand alone; a setting shows them as text.
- No pain flashes: a threat cue never strobes.

## 6. Simulation and presentation
| In the C core (deterministic, hashed) | Visual only (Godot) |
|---|---|
| Stimulus of each creature: noise, heat, tremor, silhouette (from mass, speed, wet, ground) | Arcs, blobs, ripples, sounds |
| `cp_stage_sense`: for observer and target, channel and confidence 0-3 | UV and polar material shifts, night exposure |
| Line of sight over terrain, cover and trunk heights | Focus animation, poses |
| Concealed flag, when revealed | The sky radio hiss (reads the sky module) |
| Sentinel stance, vigilance, alarm, blind arc | Friend's calm call sound |
| Wild senses: which creature notices the player | Codex names |

**Design of the function.** Integer mm and Q10 factors, no libm, pairs only: player to each wild (32), each wild to player, and later the 3 friends. Range = base x level x light x ground x weather, compared squared. Line of sight: 16 samples on the height field plus cover sum (existing arrays), recomputed every 5 ticks in a fixed stagger (`i % 5`). Cost target: **under 0.15 ms per tick for 32 creatures** (T9), because 64 pairs x 16 samples / 5 is about 200 reads per tick, plus cover lookups. Same RNG rule as M3: **no draw from existing streams**; the hunter's choice on hearing an alarm uses its own stream.

Evidence accumulator per pair per channel: rises by rate x (1 - d/range) per tick, falls slowly; crossing 341, 682 and 1023 of 1023 gives levels 1-3.

**Switch.** `setup.senses` (0 by default). With it off, the hash of every existing world is unchanged and goldens stay identical. With it on, wild noticing may use the new function. This follows the `setup.secrets` pattern.

Light from `cp_stage_daylight` now; from `night_light` when NS1 and NS7 arrive (both accepted [plan]). The night-sky eye tiers stay **acuity only** (zoom); eye kind is orthogonal. Mapping: dark eyes +0.5 magnitude of faint stars; UV eye makes hot stars brighter; polar shows the zodiacal cone; radio adds the galaxy core hiss; none changes the tier numbers. They are read by NS4 only as a small modifier.

## 7. Ids, snapshot and part slots
| Item | Today | This plan |
|---|---|---|
| Part ids | 49 of 64 | planned elsewhere: 3 energy + 7 artillery = 59; **plus `cerebro` (A82) and `eye_zoom` (night sky), which neither count includes**: 61, so 3 left, before A85-A92 |
| Senses needs | `oreja`, `tallo`, `eye_stalk`, `antena` reused in S0-S2: **0 new ids** | heat pit, UV eye, polar eye, dark eye, water eye, tremor feet = 6; radio = 1 legendary: **7** |
| Mask | `uint64` `discovered`, `owned`, `starter` | Needs the 128-bit widening already recommended in artillery §8. **Not only the mask:** `CP_LINEAGE_PARTS` is 64 and sits in `CpLineageForm.parts[]` (snapshot), and `level/tier/hits/wins/kills` size by count; widen once, with the first step that passes id 63 |
| Fallback if not widened | - | eye kinds as a small field on an existing eye part (like the palm-gland place, artillery §8): 3 ids (pit, tremor, radio). Less clean discovery |
| Legendary slot | one carried (A87) | radio takes it |
| Moves | one free id (15), `known` 16 bits | **0 moves**: senses are a stance, use no slot in the 4-move loadout |
| Events | next 32, A108 expected | +2, taken from STATUS when the brief is written: `SENSED` (level change) and `ALARM` (sentinel). Not reserved now |
| Snapshot | 16, A108 17 | S0: none (derived). S1: one bump, 16 bytes per wild (evidence per channel 4 x u16, flags, reveal timer) + 16 bytes for player stance, about 0.6 kB. Later steps share bumps |
| Stage version | 4 | +1 only if wild noticing changes (S3) |
| Genome | parts list | eye kind as field: genome hash changes only for creatures that use it |
| Part slots | eye kinds sit in an eye pair; pit uses a head mount, tremor a foot mount; no new body slot type | editor sheet shows "1 focus, 3 senses" |

`parts.json` mirrors the catalogue and marks entries cosmetic; every new id touches the six files that artillery §8 lists.

## 8. AI: the same senses for the wild
- Table per species, not per body part, since wild bodies lack a parts list: `CP_STAGE_SENSES[species] = {hear, see, uv, heat, tremor, dark, polar}` ranges and weights.
- Starting profiles [S]: Garfio sight 28 with line of sight; Acechalunas dark eyes and hearing, hides in grass, attack from under 8 m; Rondo hearing, sees well, herd warning (any one alert alerts members within 12 m); the future Mirador (ECOLOGY sentinel) acts as a lookout for its pair; the worm is tremor only.
- **Worm (A126-A131):** hunts the loudest *moving* source on sand; stopping reduces noise 80 % within 1 s; rock islands are safe; a thrown stone (artillery) or a lure is a decoy. Eat chance certain (A130), so plain tells in §4.4.
- A hunter that lost you searches the last known place for 6 s [S], then gives up. The player sees "lost" by its posture.
- The player counters with the same rules, so learning a predator's sense *is* the lesson: wet hides heat, stillness hides tremor, dawn hides dark eyes.
- The agent observation (`observe`) keeps a debug-complete list in dev builds and gives the sensed list under `setup.senses` (question 3).

## 9. Radio: organ, herd line, and the crystal set
| | Radio organ (late Creature) | Herd line (late Creature) | Crystal set (Tribe or Civ) |
|---|---|---|---|
| What | Grown conducting loops and crystal grains, legendary | 4-6 friends touch in a line and feel the hiss together | A found galena vein, a wire, an earth, a listener with a shell earpiece |
| Hears | Thunderstorms, the sky's hiss, the core's rise, one story beacon | Same, plus a direction by turning (null) | Lightning, spark senders of other tribes, weather |
| Needs | Legendary slot, +50-100 % burn, brain | A108 friends, a still night, electrically isolated ground | Tribe with hands, ore, an earth, and a sender within tens of km |
| Reward | A journal page: the core is the goal; a storm warning about 60 s earlier [S] | The strongest scene; a beacon direction stored for Space | Communications: hear other camps before seeing them |
| Physics tag | LEGENDARY | STRETCH, honest about the array | REAL |
| Why both | The organ is a body seeing the sky; the set is a mind hearing other people | | |

Carry-over (A3): a lineage with the radio organ gets a head start on the radio tree later, and its herd scene sets the Space beacon bearing. The crystal set is an ordinary real device and not tied to any book's plot: no species, no names and no events taken from any novel or game; our own creatures, our own story reason (a galena vein from hot-spring chemistry), our own scene. Owner named an external work as inspiration (A130); only the everyday idea of a crystal detector is used.

**Is the herd line worth it?** Yes, as one scene with one clear control (walk the line around, listen for silence), not as a sustained system. If the scene is dull in the lab, drop it (question 8).

## 10. Build steps
Each step: own worktree, brief, tracker test, captures. Sizes: 1 = about a day of one agent [S]. **Nothing starts before A108 is in main**, except S0. Test ids here are this plan's own.

| Step | Content | Files | Depends on | Done when |
|---|---|---|---|---|
| **S0** Physics and test bed (1) | `core/src/senses.c`, `senses.h`: pure integer functions (range by ground, light, wet; evidence step) with Python-checked vectors. Nothing wired | new files, `tests/test_senses.c`, `tools/senses/ref.py` | none | T1 |
| **S1** Sentinel, smallest playable (2) | Stance key, hearing and raised sight using `oreja`, `tallo`, `antena` levels, evidence, arc cue, calm and alarm sound. One concealed ambusher (Acechalunas at night in undergrowth) with a rustle tell. Snapshot +1 | `stage_world.c` (small hook), `stage_secrets.c`, Godot: `sense_arc.gd`, `game_ui` | S0, A108 (shared snapshot order) | T2, T3, T4, T10 |
| **S2** Friend sentinel (1.5) | One friend, high ground, calls, blind rear, relief, hunters hear the alarm | friend role of A108 | S1, A108 | T5 |
| **S3** Wild senses and line of sight (2) | Sense table, LOS, hide and search, fair tell; `CP_STAGE_VERSION` +1; scenarios re-recorded | `stage_social.c`, `stage_world.c` | S1; loop score ready | T3, T7, T9, T11 |
| **S4** Tremor (1.5) | Ground classes from climate and terrain; player organ; feet ripple; worm uses it | climate lookup, new id | Dune lab, substrate class, parts widening | T6, T12 |
| **S5** Heat pit (1.5) | Wet and mud state, blob look, hot-ground factor | id, `water` flag in C, shader | S3, LOOK exception | T6, T13 |
| **S6** Eye kinds (2) | UV, dark, polar, underwater; editor; night sky modifiers | ids, studio, `creature_fit`, NS4 | NS1, widening; underwater eye waits for swimming | T13, T14 |
| **S7** Raid warning (1) | Sentinel and tremor against real raids | raid AI (G18, A88 not built) | raid system | T5 |
| **S8** Radio organ and herd line (2) | Legendary, storm cue, core hiss, beacon | sky module NS1, A87 slot | NS1/NS4, A87, energy step 3 | T14 |
| **S9** Crystal set | Design only until Tribe stage | - | Q56 | - |

### Tests and numbers
| Test | Measure | Pass [S] |
|---|---|---|
| T1 | Vectors for range, ground and wet factors against the Python reference; identical on gcc, clang, native and WASM | exact |
| T2 | Warning lead, 200 seeded ambush approaches (seeds 1, 7, 42), focused sentinel | L1 median at least 2 s, L3 at least 5 s, L3 10th percentile at least 2 s; no organ: median at most 2.5 s, plain tell always at least 0.9 s |
| T3 | False alarms per 10 minutes, quiet meadow | at most 2; sentinel detection rate 90 % within L1 range in clear ground, 0 % by sight behind a hill (hearing still works, weaker) |
| T4 | With `setup.senses` 0: hashes of all goldens, e2e 1/7/42, soak | unchanged |
| T5 | Friend sentinel: 30 raids scripted, defenders ready before contact | 24 or more; relief within 10 s |
| T6 | Heat and tremor ranges against §3.3 and §3.7: wet target 5 % or less; rock direction error at least 2x dune error; loose dune range 12-30 m | in tolerance 5 % |
| T7 | Loop score and kill rate with wild senses on (`make godot-loop-score`) | not worse than the stored baseline |
| T8 | Energy: each sense changes the food meter by the table, none negative | exact |
| T9 | Core cost, 32 creatures | under 0.15 ms per tick mean, 0.5 ms worst |
| T10 | UI: at most 3 cues, 4 s life, 250 ms, no cue text overlap at 1280 x 720 and 1024 x 600, 3 simulated colour-vision filters still distinguish every cue by shape | all |
| T11 | Replay and snapshot round trip mid-approach; native and WASM hash equal | equal |
| T12 | Worm: 50 runs, standing still on rock vs walking on sand | hit 0 % on rock, over 50 % walking on deep sand, at least 4 s tell |
| T13 | Look: clipped, saturation and blur checks of LOOK §7; max pixel share of heat 20 %; low tier the same | pass, plus the owner's eye |
| T14 | Sky modifiers and radio null found by a bot within 60 s; a storm warns at least 45 s ahead | pass |

Owner tracker tests proposed: **SE1** "standing guard warns me in time, and I like the cue", **SE2** "wild things notice me by rules I can learn", **SE3** "I felt the worm before I saw it", **SE4** "the herd listens to the sky".

## 11. Dependencies and risks
**Waits on:** S1 and S2 on A108; S4 on the dune lab and a ground class (none today); S5 and S6 on the parts widening, owned by artillery's first gland or done here; S6 on NS1; radio on A87 and energy; raids do not exist. WIP limit: 3 branches.

| Risk | Answer |
|---|---|
| Senses with nothing hidden are useless | Concealment is in S1, small and on one species; ordinary animals stay visible |
| Clutter | Focus rule, 3 cues, 4 s; T10 |
| Senses as a must-have tax | T2 without organ stays survivable; every sense has a blind spot; hide-and-flee is always possible |
| Heat breaks LOOK | Small exception, first built in the look lab (A35); fall back to the arc cue only |
| Wild senses change difficulty | S3 behind a switch; T7 before the default flips |
| Concealment feels like cheating | Plain tell for everyone, at least 0.9 s, worm 4 s |
| Leaks (icons, `observe`) | S1 gates both under `setup.senses` |
| Id and snapshot collisions with A108, energy, artillery | Numbers taken at brief time; the widening is one shared commit |
| Substrate map absent | S4 starts from climate (sand, rock, soil classes) and marks it; no new terrain version |
| Wrong physics copied into play | Table values are tagged; Q and v are [U], one switch in `sense.h` |
| Radio overpromised | Scene first in the lab, then decide; crystal set stays on paper |
| Resemblance to other works | Own names, species and scenes; review of text and art before merge |
| Float drift | New code integer only, no libm; existing float positions read once and rounded |

## 12. Owner questions, with recommended defaults
1. **First slice:** sentinel with existing parts (`oreja`, `tallo`, `antena`), no new part ids? *Default: yes.*
2. **Concealment:** which animals may be hidden first? *Default: Acechalunas at night in undergrowth only; others stay as today.*
3. **Leaks:** hide sensed-only creatures from far-zoom icons and from the agent list when senses are on? *Default: yes; plain visible animals stay on both.*
4. **One focus at a time,** with other senses as faint hints? *Default: yes.*
5. **Heat look:** small soft blobs in focus, as an exception to LOOK? *Default: yes, shown in the look lab first, else arc cue only.*
6. **Heat range:** 4 m realistic at level 1 to 12 m at level 5 (a marked stretch)? *Default: yes.*
7. **Radio from stars:** legendary organ hearing the galaxy's hiss, storms and one story beacon? *Default: yes, after A87.*
8. **Herd array:** the touching-line version, as one scene, dropped if the lab is dull? *Default: yes. The dish version: no, physics forbids it.*
9. **Crystal set:** a separate later-stage device (Tribe or Civ), hearing storms and neighbours, not stars? *Default: yes, design only now.*
10. **Plain warning without organs:** 0.9 s for ambushers, 4 s for the worm? *Default: yes.*
11. **Artillery and sentinel:** may a friend aim at a target only sensed? *Default: aim yes, fire only after it is located by sight or confidence 2 from two senses.*
12. **Sentinel calls attract:** hunters hear the alarm and may go for the sentinel (30 %)? *Default: yes.*
13. **Parts mask:** widen to 128 bits (with `CP_LINEAGE_PARTS`) once, jointly with artillery, before the first id past 63? *Default: yes.*
14. **Eye kinds:** separate parts in an eye pair, at most two pairs, rather than one "better eye"? *Default: separate parts.*
15. **Senses limit:** at most 3 beyond plain eyes? *Default: yes.*
16. **When:** S0 now, S1 and S2 after A108, tremor with the dune lab, the rest after loop tuning? *Default: yes.*

## 13. Sources
The marks in the text are [V n] or [V-sec n]. Only 5 and 27 were opened (5 as a data file, 27 in part); the rest are search extracts and need opening before their numbers are used as more than starting values.

| n | Source |
|---|---|
| 1 | Meerkat sentinel calls: [PMC5358691](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5358691/), [srep44436](https://www.nature.com/articles/srep44436.pdf) |
| 2 | Barn owl: [JEB 54:535](https://cob.silverchair.com/jeb/article/54/3/535/21635/Acoustic-Location-of-Prey-by-Barn-Owls-Tyto-Alba), [Stanford essay](https://web.stanford.edu/group/stanfordbirds/text/essays/How_Owls_Hunt.html), [The hearing of the barn owl](https://www.fhs.unizg.hr/_download/repository/The_hearing_of_the_barn_owl.pdf) |
| 3 | Reindeer UV: [City repository](https://openaccess.city.ac.uk/id/eprint/2033), [PMC10725117](https://pmc.ncbi.nlm.nih.gov/articles/PMC10725117/) |
| 4 | Kestrel: [Viitala 1995](https://www.nature.com/articles/373425a0.pdf); against: [Lind 2013](https://lup.lub.lu.se/search/publication/b41e0120-00fb-4cea-b3c2-c040ff915392) |
| 5 | Hale and Querry 1973 water absorption, OMLC [data](https://omlc.org/spectra/water/data/hale73.txt) (opened: 350 nm 0.00233, 375 nm 0.00117, 500 nm 0.00025, 3 um 11394, 10 um 638 per cm) |
| 6 | Night colour: [Kelber and Roth gecko PMC1810110](https://pmc.ncbi.nlm.nih.gov/articles/PMC1810110), [28193810](https://pubmed.ncbi.nlm.nih.gov/28193810/), [20883328](https://pubmed.ncbi.nlm.nih.gov/20883328) |
| 7 | [Infrared sensing in snakes](https://en.wikipedia.org/wiki/Infrared_sensing_in_snakes) |
| 8 | [Ebert and Westhoff 2006](https://link.springer.com/doi/10.1007/s00359-006-0131-8) (full text not opened) |
| 9 | [JEB 2022](https://cob.silverchair.com/jeb/article/225/24/jeb245369/286199/Pit-viper-heat-pits-don-t-have-good-resolution), [JEB 220:3001](https://cob.silverchair.com/jeb/article/220/17/3001/33667/Thermal-imaging-and-vision-are-equally-important) |
| 10 | [Mosquito IR PMC11410652](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11410652/) |
| 11 | [Underwater polarization review](https://cris.bgu.ac.il/en/publications/underwater-linear-polarization-physical-limitations-to-biological/), [turbid water](https://cris.bgu.ac.il/en/publications/polarization-vision-can-improve-object-detection-in-turbid-waters/) |
| 12 | [Giant eyes, sperm whale](https://lup.lub.lu.se/record/4106547), [BMC 13:187](https://link.springer.com/article/10.1186/1471-2148-13-187) |
| 13 | [Gislen 2003](https://lup.lub.lu.se/search/publication/310971), [Underwater vision](https://en.wikipedia.com/wiki/Underwater_vision) |
| 14 | [Gannet PMC3441088](https://pmc.ncbi.nlm.nih.gov/articles/PMC3441088), [Vision in fish](https://www.wikipedia.org/wiki/Vision_in_fish) |
| 15 | [Brownell and van Hemmen 2001](https://bioone.org/journals/american-zoologist/volume-41/issue-5/0003-1569(2001)041[1229:VSAACT]2.0.CO;2/Vibration-Sensitivity-and-a-Computational-Theory-for-Prey-Localizing-Behavior/10.1668/0003-1569(2001)041[1229:VSAACT]2.0.CO;2.full); [PMC3403539](https://pmc.ncbi.nlm.nih.gov/articles/PMC3403539) opened, it gives no speeds or ranges |
| 16 | [Golden moles, SICB](https://sicb.org/?p=37258) |
| 17 | [Stanford 2001](https://news.stanford.edu/pr/01/elephants37.html), [physicsworld 2.2 km](https://physicsworld.com/a/elephants-turn-to-seismic-communication/), [6.4 km](https://physicsworld.com/a/elephant-rumbles-travel-more-than-6-km-through-the-ground/) |
| 18 | [Pakhomov 2003](https://www.spiedigitallibrary.org/conference-proceedings-of-spie/5071/0000/Seismic-footstep-signal-characterization/10.1117/12.487751.full), [field report](https://corpora.tika.apache.org/base/docs/govdocs1/153/153887.pdf), [patent 4455631](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/4455631) |
| 19 | [Site classes](https://www.strongmotioncenter.org/NCESMD/reports/Site_Class_Definitions.pdf) |
| 20 | [Jongmans](https://www.isterre.fr/IMG/pdf/Jongmans_SDEE.pdf), [AGU sand Q](https://ui.adsabs.harvard.edu/abs/2013AGUFMNS41A1778L/abstract) (which of the two gives Q about 20 was not confirmed) |
| 21 | [Ionosphere, spaceacademy](https://www.spaceacademy.net.au/env/spwx/raiono.htm), [3 MHz antenna](https://ar5iv.labs.arxiv.org/html/2209.07591) |
| 22 | [Jupiter DAM 2201.03148](https://arxiv.org/pdf/2201.03148), [Radio JOVE lesson 7](https://radiojove.gsfc.nasa.gov/education/lesson_plans/lesson7.pdf) |
| 23 | [2002.10431](https://arxiv.org/pdf/2002.10431) and [Cas A evolution 0903.5010](https://arxiv.org/pdf/0903.5010) (17.35 kJy at 74 MHz: which paper was not confirmed) |
| 24 | [LWA1 background 1804.08581](https://ar5iv.arxiv.org/html/1804.08581) |
| 25 | [Weaver and Astumian](https://scilit.com/publications/b473903ff23f2a93074bbee7567b697c), [PNAS magnetite PMC43487](https://pmc.ncbi.nlm.nih.gov/articles/PMC43487) |
| 26 | [Engels 2014](https://www.nature.com/articles/nature13290.pdf) |
| 27 | [Crystal radio](https://en.wikipedia.org/wiki/Crystal_radio) (opened, first part) |
| 28 | [Galena, DigiKey forum](https://forum.digikey.com/t/what-is-a-galena-cat-whisker-crystal-radio-detector/43183) |
| 29 | [Moran 2015 PMC4643782](https://pmc.ncbi.nlm.nih.gov/articles/PMC4643782) |
| 30 | [Birch 2012](https://pubmed.ncbi.nlm.nih.gov/22472762/), [Eye 2010](https://www.nature.com/articles/eye2009251?free=2) |
| 31 | [WCAG 2.3.1](https://www.w3.org/WAI/WCAG21/Understanding/three-flashes-or-below-threshold) |
