# Species variety: one valley, fifteen different animals

Planner's plan, 2026-12-21. Read-only on main `claude/v0.1-restore` at c9430292 (the parts branch is merged). Nothing here is decided; every number is a starting value unless it cites code. Pillars served: 4 (exploration, species by species: a species you can tell apart at a glance is a "?" worth filling), 6 (your body, your rules: the starter templates show what the system can do), 7 (real biology, bent a little).

Owner's words this plan answers (2026-12-21): "we are repeating the same creature format for all the creatures. be more creative"; "I liked Acechalunas' mouth as it was. Retrieve it as well for other creatures"; parts "great work", animals "some of them need updating"; approved skulls: cat on Merodeador, horse on Pastor (Inicial A, lower jaw needs work), croc on Reptante (Inicial C); Corredor's (Inicial B) feet look bad; ears read as two flaps; teeth and noses being redone. Later the same day: "perhaps we can add for the alpha the octopus-like creature? ... we could have a small body of water where it lives" (section 7).

## 0. Three facts that shape everything (from the code, not from memory)

1. **The alpha shows only four wild species.** In the first loop on the greybox (`StageSetup.add_first_loop`, `stage_setup.gd` 433-475) the valley holds: 1 Garfio (far home, 160 m), 4 Rondo (the grazer herd, the befriend target), 5 Espinodo (the raider mound, drawn at 0.7, 0.7, 1.0, 1.0, 1.4 of the body through `radius_cm`), 4 Zanco (110 m), plus the player's starter (`e_first`) and its 3 family members. Acechalunas, Babosa, Brújula and Corona are spawned only outside the first loop (`add_night_and_slug`, `add_radial` under `herds`), and `island.gd:532` turns the ambient radial fauna off on the greybox first loop. **So the alpha's "sameness" is Rondo, Zanco, Espinodo, Garfio and the starter.** Stage 1 below is those four.
2. **For seven of the eight valley species the body genome is look-only.** The C sim takes each wild species' numbers from the hand table `CP_STAGE_SPECIES` (`core/src/stage_world.c` 22-57: speed, sight, roam, hostile, temperament, combat profile, activity) and gives every one the default 0.6 m collision radius (`radius_cm` 0); its run speed is `gait_speed` = sqrt(Froude × g × hip-per-radius × radius) for species < 6 (`stage_world.c` 1610), i.e. from the radius, not from the legs. Leg count for steering comes from the setup (`legs` 5 and 6 for the radials, 0 = 4 for the rest), not from the genome. `island.gd` loads `game/data/<species>.json` only to draw it, scaled by `SPECIES_SCALE` (0.8, 0.75, 0.65, 1.0, 0.8, 0.85, 0.6, 0.55). **Garfio is the exception:** `StageSetup.garfio_profile` runs `Profile.from_studio(garfio.json)` and then overwrites mouth, charge, spit, tail, hp, stamina, speed from `garfio-combat.json`; what survives from the genome is `radius_cm` (from the node span: today 50 cm), `guard` (plates), `fire`, `grip_traits` and `grip_legs` (4). And the **player's genome is fully in the sim**: `cp_stage_genome_form` (`core/src/stage_genome.c` 95-180) derives the profile from part counts and levels, `radius_cm` from the nodes, grip from legs (`cp_stage_grip_project`), safe drop from leg lengths, and with the ledger on the body text itself is hashed (`lineage_world.c` 135: `ah_text(&h, g->form.body)`): **any byte of `e_first.json`, even a colour, moves the first-quest hash 842cb0e89089d1c4.**
3. **The size a wild animal may look is bounded by its 0.6 m collision disc, its height is not.** `island.gd` 698-701: the scales were chosen so each body's footprint is about that 1.2 m circle. A body much longer than ~1.4 m (after scale) walks through its neighbours and the player. Height, neck, legs, ears and crowns are free. Size range on the ground therefore needs either tall-vs-short design (look-only) or per-species `radius_cm` in C (sim change: it also changes speed by sqrt(r)).

## 1. Diagnosis

I agree with the owner's read and the planner's read, with one correction: it is not "lizard trunk on four legs" for all 15, it is that for **12 of 13 bilateral bodies** (the radials are the exceptions, and they are flat stars nobody sees in the alpha). Measured from the genomes (`godot/game/data/*.json`, sizes after `SPECIES_SCALE`):

| # | Creature | Posture, legs | Neck, tail | Size (length × top, game m) | What distinguishes it today | Sameness |
|---|---|---|---|---|---|---|
| 01 | Rondo | horizontal quadruped, 4 `pata` | none; short taper | 1.68 × 1.00 | romo boss, round ears, red crest | **same**: a mouse-capybara trunk with a mohawk |
| 02 | Zanco | horizontal quadruped on 4 `zanca` stilts | S-neck up; tail fan | 1.38 × 2.21 | height, stalk eyes, beak | **different by height only**; from the side it is a four-legged deer-bird |
| 03 | Espinodo | horizontal quadruped, 4 `pata`, belly 0.15 m up | short; hammer tail | 1.46 × 0.81 | 10 banded quills, brow horns, hammer | same trunk with spikes stuck on |
| 04 | Garfio | horizontal quadruped, head up 30° | short neck up; spike tail | 1.24 × 1.27 | red with spots, dark crest, tiny arms | **same**: a red lizard dog |
| 05 | Acechalunas | horizontal quadruped, long legs | short; spike tail | 1.76 × 0.94 | huge ears, nipper mouth, belly light | same trunk; ears and nipper carry it |
| 06 | Babosa | horizontal quadruped, belly near ground | none; blunt | 1.63 × 0.59 | eye stalks, antennae, glowing sacs | a frog-turtle on 4 legs: same plan, lower |
| 07 | Brújula | radial, 5 arms, tube feet | n/a | span ~1.3 × 0.23 | a starfish | distinct, but flat and busy with quills |
| 08 | Corona | radial, 6 lobed arms, cilia | n/a | span ~0.6 × 0.25 | a darker lobed star | reads as Brújula's cousin |
| 09 | Merodeador | horizontal quadruped, big | neck up; long tail | 6.62 × 3.31 | size (the only big one), cat skull approved | same plan, scaled ×4 |
| 10 | Hatchling | horizontal quadruped | short; long tail | 1.15 × 0.57 | beak cone, stripes | same |
| 11 | Inicial A Pastor | horizontal quadruped, hooves | neck forward | 1.18 × 0.81 | hooves; horse skull approved | same trunk |
| 12 | Inicial B Corredor | horizontal quadruped, stilts | neck up | 1.40 × 1.07 | beak, spots | same as E (identical nodes) |
| 13 | Inicial C Reptante | low quadruped, sprawled | none; long tail | 1.28 × 0.50 | ringed body; croc skull approved | the most different bilateral, still 4 legs |
| 14 | Inicial D Nudillos | quadruped, shoulders high | none | 1.07 × 0.94 | long front limbs | close; the arms do not walk (see 2.4) |
| 15 | Inicial E (first loop) | horizontal quadruped | neck up | 1.40 × 1.07 | blank by decision A244 | same nodes as B |

**Axes on which the cast does not vary today:**
- **Leg count:** every bilateral body has exactly two `pata`/`zanca`/`pezuna` parts = 4 legs (13 of 13). No biped, no 6 or more, no legless, no arms that walk.
- **Posture:** every trunk is horizontal, head at the front end of the same tube, neck up 20-40°. No upright trunk, no hunch, no sprawl wider than long, no head below the shoulders.
- **Thickness profile:** every spine is a spindle (thin tail, thickest at 45-55 % of length, thinner neck, head bulb). No barrel, no wasp waist, no hump, no pear, no big-head-small-body.
- **Footprint size:** 1.07-1.76 m long for 14 of 15; height 0.5-1.3 m except Zanco (2.2) and Merodeador.
- **Head carriage and head type:** head forward on the tube's end for all; mouths are old `fauces` (3), `romo` (4), `pico` (3), `jaw_nipper` (1). Eyes: two side eyes on 12 of 13.
- **Decoration logic:** a crest or spikes on the back of 7 of 13. The parts are added, the body is not changed.
- **Wear what you drop:** the bodies ignore the C tables of what each species gives (`stage_parts.c` 92-102). Corona's signature is `frill_fan` and it does not wear one; Brújula's is `leg_sucker`; Babosa drops `antena`, `eye_stalk`, `sac_spitter`, `bulbo` and wears a `cresta`.

## 2. What the system can build today

Sources: genome validation (`creature_genome.gd`: 4-32 nodes {y −5..20, z −30..30, r 0.03..3}, up to 256 parts, parts {t 0..1 along the spine, ang around it, size, len, curve, w, k, f, rot, tilt, single}), the builder (`creature.gd`: Catmull spline through the nodes, regions by t: tail < 0.35, neck ≥ 0.68, last node head), the part table (`creature_parts.gd` META, 50 entries in `game/data/parts.json`), radial plan (`creature_radial.gd`: fold 3-8, star, gel, arm {len, w, taper, curl, droop, frill, tip point/frill/bulb, eye, act}), locomotion (`locomotion/loco_morphology.gd` classifies `legless`, `monopod`, `upright_biped` (trunk > 45°), `horizontal_biped`, `quadruped`, `multi`, `radial`; `loco_gait.gd` gaits walk/amble/trot/gallop, run, tripod, ripple, slither, hop (monopod only); `loco_radial.gd` glide/row/jet/cilia), action body map (`actions/action_body_map.gd`, any bone chain). Motion known problems from `.claude/skills/cpore-motion`: head to the sky, crouched legs, gallop without flight phase, pivot turns, **centipede legs bunched**, rigid torso; motion-eval H5: **legless bodies hover** (no ground model, 2026-12-07; not checked since).

| Axis | Today | Evidence / limit | What it costs to fix |
|---|---|---|---|
| Spine shape: arched, S-neck, upright, hunched | **full** | any node path; neck region is t ≥ 0.68; `trunk_incline` from the trunk nodes decides upright vs horizontal biped | none |
| Spine length | **full** for 1-30 m; collision limits wild animals to ~1.4 m footprint (fact 3) | canon Tragarenas is 23 m | per-species `radius_cm` in C to make wild animals big (sim) |
| Thickness profile: barrel, hump, pear, big head, wasp waist | **full** (radius per node, 0.03-3) | circular cross-section only: no flat or keeled body, flatness must come from sprawled legs and low belly | an elliptic ring (code, ~1 day, risky for skin projection) |
| Leg pairs: 0, 1 (biped), 2, 3, 4, 5 | **full in the builder**; motion: biped yes (canon Hondero, Aceitera), quadruped yes, 6-8 yes but "multi" legs bunch (problem 5), 0 = slither with hover fault H5 | `loco_morphology._classify` | biped/multi polish is motion work (stage 3) |
| Single legs (1 leg, 3 legs) | builder yes (`single` ±1); motion: monopod hop only | | tripod gait (A163 lab) not ported |
| Leg type and ratio: stilt, sprawl, hooves, slope front-high | **full**: `k` knee and `f` foot per pair; sprawl = `|f.x| ≥ 0.4 |f.y|`; types `pata` claw, `zanca` stilt (foot "dedos" looks bad: owner), `pezuna` hoof, `leg_sprinter` (3 forms), `leg_sucker`, `foot_spring`, `foot_hoof`, `foot_gecko` | quadruped stations clustered by hip z | foot redo of `zanca` (part task) |
| Knuckle-walking | builder yes; **walks only if** the arm reaches the ground: C gives `CP_GRIP_ARM` when `1.5 × size ≥ stand + body height` (`stage_genome.c` 308-311); the visual rule is the skill's reach rule | Starter D today: 0.6 vs 0.95, so the arms do not walk | data (bigger arm), plus check the gait carries it (skill: "arms" step) |
| Arms | `arm_grasper`, `arm_smasher`, mount upright, min body .65 | cosmetic swing today (A58 not built) | A58 action port (stage 3) |
| Wings, sails | 4 wing families, `aleta` fin/sail, `frill_fan` | flight only in `loco_wing.gd`; not for wild species in the stage | none for looks |
| Tails: none, club, whip, fan, spike, paddle | `tail_hammer` (club), `tail_spike`, `tail_paddle`, `maza`, `aleta` at t≈0.05 (fan); whip = long thin tail nodes; none = short rump nodes | tail region is always the rear 35 % of the spine (a "no tail" body is a short, thick rear) | prehensile/counterweight motion: none (tail is passive) |
| Neck: none, long, retractile | none/long **full**; retractile: no | | |
| Head size and carriage | **full** (last node radius and position); head below shoulders works (node y) | proportions follow `part_proportions.gd` | none |
| Radial bodies | **full**: fold 3-8, arm length/width/taper/curl/droop/frill/tip, eye spots, act tubefeet/hydrostat/cilia; axial parts at t ≤ 0.04 / ≥ 0.96, `single` for one copy | gaits glide, row (brittle star, Astley 2012), jet (bell), cilia | octopus crawl (section 7) |
| Eyes: count, stalks, placement | `ojo` (redone), `tallo` stalk, `eye_stalk` (glb), `eye_triad`, radial arm-tip eyes; `single` for one eye; pupil round/slit/bar | | none |
| Mouths | `fauces` (old mouth drawn; 8 skull looks starter wolf cat croc horse boar rodent bear (+beak) behind `Exemplars.NEW_MOUTH = false`), **`jaw_nipper`** (redone, `SPECIES_LOOK` scale 2.1 on Acechalunas), `romo` (redone boss), `pico`, `pinzas` (old crude pincers), `trompa`, `beak_crusher`, `mandible_shear`, `snout_trumpet`, `tongue_spring` | the skulls fail one studio test with the weld on (anchor not following the welded head; Merodeador's pick, STATUS Next 2) | the anchor fix before any skull is shown in game |
| Ears | `oreja` | owner: "two flaps" | part redo (owner says ears are being redone) |
| Crests, armour, lures | `cresta` (redone), `placa`, `shell_plate`, `pua` (redone, busy at distance), `espinas_dorsales`, `horn_crown`, `lure_lantern`, `bulbo` | | none |
| Per-species look tuning | `Exemplars.SPECIES_LOOK[name][part]` {scale, dark, straight, web, lift}; `MouthLooks.BY_NAME` | look-only by name, players' creatures untouched | extend keys as needed (small) |
| Size of a whole animal | builder: 0.2 m to 30 m; camera and LOD at 11.8 m game distance; C `radius_cm` clamp 40-400 for genome-fed bodies | Merodeador 6.6 m is fine | |

**Bottom line:** body plan variety (bipeds, barrels, sprawlers, many legs, big heads, crowns) needs **no new code**; it is data in `game/data/*.json` plus `SPECIES_LOOK`. The animation carries biped, quadruped, sprawler, 6-10 legs (with the bunching fault) and radials; it does not yet carry a two-legged hop, walking arms (beyond the data), a prehensile tail, a legless body on the ground (hover), or an octopus.

## 3. The new cast

Rules kept: each species keeps its gameplay role, behaviour and numbers (the C row is untouched) unless a BOLD variant says otherwise. SAFE = only `game/data/<id>.json`, `SPECIES_SCALE` and `SPECIES_LOOK`; for Garfio and the starters SAFE also keeps every genome-derived sim value listed. **Wear what you drop:** each body shows its signature and as many of its C drop-table parts as fit, so what you see is what you get (`stage_parts.c` 92-102). Real animals are named as principles; nothing imitates any game's creature.

Silhouette classes (one each): round, tall upright biped, flat star sprawler, hunched front-heavy hunter, upright hopping biped, long many-legged crawler, thin-armed star, crowned disc, giant stalker, big-head baby, hoofed trotter, horizontal biped sprinter, long low log, knuckle-walker, the blank.
Head types: boss (Rondo, D), beak (Zanco, Corredor), pincers `jaw_nipper` (Acechalunas, Espinodo, Hatchling), skulls (Garfio, Merodeador cat, Pastor horse, Reptante croc, E starter), slime papillae and no jaw (Babosa), underside mouths with a crown or tip eyes (radials).
Size range (game metres, height × length): Corona 0.25 × 0.7 span → Hatchling 0.5 × 0.8 → Espinodo scouts 0.35 × 1.0 → Rondo 1.0 × 1.3 → Garfio 1.3 × 1.25 → Zanco **2.8** × 0.9 → Merodeador 3.3 × 6.6. Heights span ×11 inside the alpha's collision rule.

Genome sketches give unscaled nodes as (y, z, r) in game units (tail → head), the species scale, and parts as type ×count @ t / ang / size. They are first drafts for the agent to tune by eye within the guard numbers; the silhouette sentence is the target.

### Alpha species (stage 1)

**Rondo: "a humming boulder with a knob on its nose."** Role: the grazer herd you befriend (timid, diurnal; signature `romo`). Real basis: pygmy hippo and wombat barrels (short-legged bulk grazers), the gular sac of howler monkeys and siamangs for its 90 Hz hum (lore), musk-ox herds that huddle shoulder to shoulder in fog (lore).
- Body (scale 0.8 kept): a barrel almost as tall as long, no neck, no visible tail, head half sunk in the front of the barrel. Nodes ≈ (0.80, −0.78, 0.10) (0.80, −0.62, 0.34) (0.82, −0.35, 0.54) (0.84, 0.00, 0.60) (0.82, 0.35, 0.55) (0.78, 0.62, 0.42) (0.70, 0.80, 0.30) (0.64, 0.92, 0.22). Belly ~0.22 above ground; game size 1.4 × 1.15 m top, girth 0.95 m (footprint inside the 1.2 m disc plus 0.1).
- Legs: 2 `pata` pairs, short and thick, under the barrel: w 0.16, k (0.06, −0.16, ±0.04), f (0.08, −0.34, 0) at t 0.32 and 0.66 (only the feet and ankles show under the belly).
- Parts: `romo` ×1 @ t 1 size 0.75 (signature, keep); `ojo` ×2 @ 0.86 / 1.0 / 0.5 pupil bar, set high on the head (a hippo's eyes on top); `oreja` ×2 tiny @ 0.8 / 0.7 / 0.18; **no crest** (it made it generic). A pale throat pouch is done by skin: `cC` pale cream, countershading `cs` 0.8 (the throat and belly light, the back dark).
- Side: a dome on four stumps with a knob at one end. Front: a wide hill with two eyes on top and a pale chin. Pattern: dark olive saddle, cream throat, faint marbling. Moves: short quick quadruped walk and amble, barrel bob (the rigid-torso problem makes it stiff; acceptable).
- Unmistakable at 11.8 m: the only round thing, and four of them touching.
- SAFE: as above. BOLD: `radius_cm` 75 in its C row (bigger herd animals; speed rises by sqrt(75/60) = 1.12, so also lower `speed`/Froude for species 0 to keep the run speed; changes grazer approach timings in the first loop, the EV-1 proof's herd model and the first-quest hash).

**Zanco: "a walking stilt with a periscope neck."** Role: shy grazer group at 110 m (timid; signature `zanca`; stomp dance, neck-sway display in lore). Real basis: ostrich and emu bipedal grazers; gerenuk standing tall to browse; the counterweight of a tail fan; wind-swaying neck display (lore).
- Body (scale 0.75): a small egg body high on two long legs, a long neck rising almost vertically, a fan of tail. Nodes ≈ (2.00, −0.45, 0.06) (2.02, −0.32, 0.15) (2.06, −0.12, 0.27) (2.12, 0.08, 0.30) (2.30, 0.25, 0.20) (2.75, 0.35, 0.11) (3.25, 0.42, 0.09) (3.60, 0.52, 0.09) (3.70, 0.66, 0.12). Game: 2.8 m to the head top, footprint ~0.8 m.
- Legs: **one** `zanca` pair at t 0.5 (under the centre of mass; the morphology pulls biped feet under the COM): w 0.08, k (0.08, −1.0, −0.22) (the backward-pointing "knee" of a bird's ankle), f (0.11, −1.95, 0.05).
- Parts: `pico` @ 1 size 0.45 (keep, drop table); `tallo` stalk eyes ×2 @ 0.94 / 0.9 / 0.7 len 0.5 (keep: its signature look); `aleta` @ 0.04 / 0 / 0.7 as a raised tail fan (display and counterweight); drop the round ears.
- Side: a tall question mark on two poles. Front: a pole with two eyes on stalks at the top. Pattern: sand with dark giraffe-like patches (keep), pale legs. Moves: horizontal-biped walk and run (supported; canon Aceitera and Hondero walk), head held level by the L1 neck goal; the stomp dance stays a C/action matter.
- Unmistakable: the tallest thing in the valley and the only two-legged one the player meets early.
- SAFE: above (C reads nothing of it). BOLD: species 1's setup `legs` 2 (steering: grip factor 0.7 + 0.1 × legs drops from 1.1 to 0.9, climb limit lower; slide earlier on slopes; first-quest hash).

**Espinodo: "a spiny doormat that lies flat and snaps."** Role: the raiders' mound (territorial, 5 animals at 0.7/1.0/1.4 sizes; signature `pua`; spine volley). Real basis: thorny devil and horned lizards (flattened, spiny, sit-and-wait); trap-jaw ants and antlion larvae for a jaw that waits open; armadillo-lizard plates (lore: chainmail plates).
- Body (scale 0.65, ×0.7/1.0/1.4 by raid role): wide, flat, low, head barely raised, short thick tail with the hammer. Nodes ≈ (0.52, −0.95, 0.08) (0.53, −0.70, 0.22) (0.56, −0.35, 0.44) (0.58, 0.00, 0.52) (0.56, 0.35, 0.46) (0.52, 0.62, 0.32) (0.48, 0.88, 0.26). Unscaled rest height must stay > 0.5 m (`test_creature.gd` 470): body top 1.1 m before scale.
- Legs: 2 `pata` pairs **sprawled**: w 0.13, k (0.30, −0.04, ±0.05), f (0.48, −0.50, 0) at t 0.3 and 0.68 (elbows out like a lizard doing a push-up).
- Parts: **`jaw_nipper` @ 1 size 0.5** (trap jaw; `SPECIES_LOOK` scale ~1.6, open wider at rest if a key is added); `ojo` ×2 slit @ 0.9 / 1.0 / 0.4; `cuerno` ×2 short brow horns @ 0.93 / 0.5 size 0.35 len 0.3 curve 0.2 (drop table); `pua` ×8 pairs as a **sideways fringe** around the flanks (ang 1.35-1.6 at t 0.25, 0.38, 0.5, 0.62) plus 2 short ones on the spine; `tail_hammer` @ 0.05 size 0.8 (keep). Fewer quills than today's 10 pairs (they were "busy at distance").
- Side: a low wedge with a fringe, pincers forward. Above: a starburst. Front: a wide flat face with two pincers and a halo of quills. Pattern: grey-brown with darker bands across, quills pale-tipped (the banded quill material stays; fewer of them).
- Unmistakable: the only flat, wide animal; the raid's three sizes read as one family.
- SAFE: above. BOLD: victim table swaps one `fauces` for `jaw_nipper` (`stage_parts.c` 95) so it drops what it wears (loot changes, first-quest hash).

**Garfio: "a hunchbacked bone-cracker with a mane."** Role: the apex face-off (aggressive; signature `fauces`; A188 health). Real basis: spotted hyena (high shoulders, sloping back, short hind legs, a skull for cracking bone: exactly its lore), the mane of striped hyenas raised in threat, the throat-sac boom (lore).
- **SAFE keeps every genome value the sim reads** (computed from `garfio.json` today): node z from −0.5 to 0.5 and largest radius ≤ 0.5 so `radius_cm` stays 50; exactly 2 `pata` parts (grip_legs 4); no sprawl (`|f.x| < 0.4 |f.y|`) so no `CP_GRIP_LOW`; no `placa`/`shell_plate`/`fire_gland` (guard, fire 0); no arm long enough for `CP_GRIP_ARM`; mouth type stays a C-mouth (`fauces`). `web/stage/species/garfio.json` must stay byte-equal (`test_profile.gd` 36-39).
- Body (scale 1.0): nodes ≈ (0.42, −0.50, 0.07) (0.52, −0.33, 0.16) (0.62, −0.14, 0.25) (0.80, 0.06, 0.31) (0.96, 0.22, 0.33) (0.98, 0.36, 0.22) (0.92, 0.50, 0.26). Shoulders 0.96 vs hips 0.62 (×1.5), head held at shoulder height and forward, heavy.
- Legs: front `pata` @ t 0.62 w 0.10 k (0.10, −0.40, 0.08) f (0.13, −0.80, 0); hind @ 0.30 w 0.09 k (0.09, −0.22, −0.08) f (0.11, −0.48, 0) (feet reach y 0; tune by eye).
- Parts: `fauces` @ 1 size 0.55 (signature; skull look `wolf` today, a new `hyena` look — short, deep, broad, big cheek teeth, from `bear` and `wolf` — when skulls are approved); `cresta` @ 0.8 / 0 as a **mane** along neck and hump (keep `SPECIES_LOOK` dark, straight, no web, scale 2.1); `ojo` ×2; `cuerno` ×2 small @ 0.9 (keep: drop table); `tail_spike` @ 0.06 short; **remove `arm_grasper`** (tiny arms made it a dinosaur).
- Side: a slope from a high hump down to a short rump, a big head low and forward, mane up. Front: a wide head under a wall of shoulders. Pattern: keep red with dark spots, darker mane and muzzle.
- Unmistakable: the only animal whose back slopes down to the rear.
- Risk: `actions-test` builds Garfio (charge chain, `run_tests.gd` 1513-1530) and `play_test.gd` 112 loads it; a body change can break their thresholds. If so in stage 1, revert Garfio and report.
- BOLD: **"a terror bird"**: one `leg_sprinter` pair (its drop table has `leg_sprinter`), big hooked head, tiny arms: grip_legs 4 → 2 (lateral grip ×0.82, climb lower), `radius_cm` from the new span, A188's face-off balance re-measured (`tests/test_pack.c` 200 seeds), first-quest hash.

### Valley species outside the alpha (stage 2)

**Acechalunas: "big ears and pincers on two hopping legs."** Role: nocturnal ambusher (territorial; signature `lure_lantern`). Keep its `jaw_nipper` exactly as today (owner) and the ears and eyes. Real basis: jerboas and tarsiers (huge eyes and ears, upright hoppers, nocturnal), the bat-eared fox's ear dishes.
- Body (scale 0.8): short upright trunk (~50° up), big head, long thin tail with a tuft. Nodes ≈ (0.40, −0.95, 0.04) (0.45, −0.65, 0.07) (0.52, −0.35, 0.12) (0.60, −0.12, 0.20) (0.80, 0.00, 0.24) (1.00, 0.06, 0.20) (1.12, 0.12, 0.15) (1.22, 0.24, 0.21).
- Legs: one `pata` pair @ 0.48 long and folded (w 0.09, k (0.10, −0.28, 0.26), f (0.12, −0.62, −0.10)); `arm_grasper` ×2 small, folded @ 0.72 / 1.3 size 0.3.
- Parts: `jaw_nipper` @ 1 size 0.42 (+ `SPECIES_LOOK` 2.1, unchanged); `oreja` ×2 0.95; `ojo` ×2 1.0 (×1.3); `lure_lantern` @ 0.5 / π (belly lights, keep); `tail_spike` → move to the tail tip as the tuft; drop both crests.
- Moves: upright biped walk/run today. The two-footed hop (both legs in phase) is a `loco_gait.gd` phase table entry: stage 3. Unmistakable: two-legged, ears taller than its head.
- BOLD: setup legs 2 (steering) and, if the hop is built, nothing else in C.

**Babosa: "a soft caterpillar with ten stubby legs that sprays glue."** Role: slow crepuscular detritivore, hunkers in its mucus sphere at noon (signature `sac_spitter`). Real basis: velvet worms (Onychophora: soft, many lobopod legs, antennae, they squirt slime from glands beside the mouth), banana slugs' mantle.
- Body (scale 0.85): long, low, even thickness, blunt head. Nodes ≈ (0.22, −1.00, 0.10) (0.25, −0.70, 0.20) (0.27, −0.35, 0.26) (0.28, 0.00, 0.28) (0.28, 0.35, 0.27) (0.27, 0.65, 0.24) (0.26, 0.90, 0.20) (0.25, 1.05, 0.16). Game 1.8 m long (0.3 m over the disc front and back; it is solitary and slow).
- Legs: 5 `pata` pairs @ 0.2, 0.35, 0.5, 0.65, 0.8: w 0.08, k (0.10, −0.06, 0), f (0.14, −0.17, 0).
- Parts (its drop table): `antena` ×2 @ 0.98 / 0.5 len 0.6; `eye_stalk` small @ 0.93 / 0.3 size 0.4; `sac_spitter` @ 0.97 / 2.4 size 0.45 (slime papillae under the head; no jaw drawn); `bulbo` ×3 warning lights @ 0.3, 0.5, 0.7 / 0 size 0.25; no crest. Skin matte (wet 0.3), velvety stripes.
- Moves: multi ripple gait (supported; legs bunch: known problem 5). Unmistakable: the only many-legged animal.
- BOLD: setup legs 10 (steering: grip factor capped 1.5, climb rises with legs).

**Brújula: "a hand that walks on five long fingers."** Role: shelf predator (territorial; signature `leg_sucker`). Real basis: brittle stars rowing on two arms (`loco_radial.gd` row mode is Astley 2012 already).
- Plan: fold 5, star 0.2, arm len 3.2, w 0.28, taper 0.9, curl 0.25, tip point, eye 1, act tubefeet (sucker rows on the arm undersides). Disc nodes flatter (r 0.22-0.28). Remove all but 1 `pua` (the banded quills were busy). Banded arms (pat 1 stripes) cream and rust. Span 1.4 m game.
- Unmistakable: thin, long, snaking arms; it rows.

**Corona: "a crown that breathes."** Role: tide-pool filter feeder (timid; signature `frill_fan`). Real basis: feather stars' raised arms, nudibranch frills.
- Plan: fold 6, star 0.75, arm len 0.9, w 0.5, frill 0.9, tip frill, **curl 0.45 (tips up)**, act cilia. Add **`frill_fan` @ t 1 (axial top) size 0.6**: the crown and its signature. Remove the `pua`. Dark disc, gold frill tips (pattern contrast `pc` 0.8). Span 0.7 m, height 0.35 m with the fan.
- Unmistakable: from the side it is a crown, points up; Brújula is flat.

### Other bodies

**Merodeador: unchanged** (owner approved the cat skull; it is the big one, 6.6 m: the giant stalker class). Only the welded cat skull when skulls are switched on (after the anchor fix).

**Hatchling: "a tadpole with tongs."** Third pincer wearer. Real basis: larval proportions (big head, small body: tadpoles, beetle grubs) and the mandibles of predatory larvae. Big head (last node r 0.20 vs trunk 0.13), short body and tail, 2 short `pata` pairs, `jaw_nipper` @ 1 size 0.45, `ojo` 0.35. Not used by the first loop (`Game.STARTER = "e_first"`); a studio seed and a legacy starter: look-only.

### The five starter templates (what the player can start from in the editor)

Fact: the player hatches as **E** (A244: one default mouth and one pair of legs, nothing else); A-D are the editor's seed templates (`studio/model.gd` `STARTER_SEEDS`) and `b_runner` is also the default player when the first loop is off (`game.gd` 406). Their job is five clearly different starting bodies.
- **A Pastor: "a long-faced trotter on hooves."** Approved horse skull (`fauces` with look `horse` by name, when skulls are on; lower jaw to fix in `mouth_looks.gd`). Deep chest, neck raised 45°, 2 `pezuna` pairs longer, short tail. Class: hoofed trotter. Real basis: horse, okapi.
- **B Corredor: "a two-legged sprinter with a beak."** One `zanca` pair (keeps A62's pounce kit; A40 starter B), horizontal trunk, long stiff counterweight tail, short neck, `pico`. Feet: the `zanca` foot ("dedos") is what the owner dislikes: redo the foot as a part task (stage 2), not by swapping to `leg_sprinter` (that changes the kit). Real basis: roadrunner, small running theropods.
- **C Reptante: "a log with a crocodile's snout."** Approved croc skull. Lengthen to 1.6 m with a 45 % tail, sprawled legs (sprawl rule), low belly; keep `placa` and one `pua`. Real basis: crocodile, monitor.
- **D Nudillos: "an ape that walks on its fists."** Make the arms walk: `arm_grasper` size ≥ 0.7 (so 1.5 × size ≥ stand + body height: C grants `CP_GRIP_ARM`), shoulders ×1.35 hips, back slope ~22° (the skill's reference), no tail, hind legs short. Mouth `beak_crusher` (a crushing beak, not a mammal skull; not yet redone, judge its look) or keep `romo`. Real basis: gorilla knuckle-walking (skill reference), nut-cracking beaks.
- **E First: unchanged.** A244 forbids parts; any byte moves the first-quest hash. A later shape-only option ("a plump blank") is an owner question, with a re-baseline.

### Pincer mouths, said once
`jaw_nipper` stays on **Acechalunas** as it is (the owner's pick), goes on **Espinodo** (a sit-and-wait trap jaw on a flat ambusher: the clearest real-animal fit) and on the **Hatchling** (larval mandibles). Garfio's drop table also lists `jaw_nipper`, so it is the honest fourth if the owner wants pincers on the apex instead of a skull; I recommend Garfio keeps a skull so the alpha has one of each: boss (Rondo), beak (Zanco), pincers (Espinodo), skull (Garfio).

## 4. Impact and order

| Change | Sim reads it? | Hash / proof / saves |
|---|---|---|
| Rondo, Zanco, Espinodo, Acechalunas, Babosa, Brújula, Corona genomes; `SPECIES_SCALE`; `SPECIES_LOOK`; `MouthLooks.BY_NAME` | no | first-quest hash and `first_loop_e2e` unchanged; saves unchanged; **the bilateral mesh-hash fixture** (`creature/tests/fixtures/bilateral_mesh_hashes.json`, checked by `test_radial.gd`) must be re-recorded for the changed species only, with the reason written |
| Garfio SAFE | yes, but every read value kept (radius 50, grip 4 legs, no traits, guard 0, fire 0) | hash must stay 842cb0e89089d1c4 (the proof); `web/stage/species/garfio.json` copied byte-equal; actions-test and play-test re-run |
| Hatchling, starters A, C, D | only if a player picks them (template) | none today; check no test pins their bytes |
| Starter B | yes when the first loop is off (default player) | play-test and actions numbers may move; treat as sim |
| Starter E | yes, every byte (ledger hash) | re-baseline; owner go |
| Any BOLD (C rows: `radius_cm`, setup `legs`, victim/signature tables, Garfio biped) | yes | first-quest hash, `first_loop_e2e` hashes, EV-1 proof's herd model (Rondo), A188 balance (Garfio); snapshots are exact-version POD: a C table change needs no snapshot field but old saves replay differently: bump `CP_STAGE_VERSION` only if the owner wants old saves refused. No new event id needed. |

**Stage 1 (alpha, look-only or proven safe), brief `species-variety-stage1.md`, tracker SP-1:** Rondo round, Zanco tall biped, Espinodo flat sprawler with pincers, Garfio hunched (SAFE, droppable if its tests break). Evidence: (1) a silhouette lineup, black on white, old cast above new, same scale and camera (side and front); (2) rotating videos of each on the review page; (3) a valley clip from the nest at game distance with the herd, the raid and Garfio. ~3 agent-days.
**Stage 2 (look-only, outside the alpha):** Acechalunas, Babosa, Brújula, Corona, Hatchling, starters A-D; the `zanca` foot redo for Corredor; skulls by name (cat, horse, croc, then `hyena` for Garfio) **after** the editor anchor follows the welded head (STATUS Next 2). Tests: same guards; studio suite with the welded heads. ~4-5 agent-days.
**Stage 3 (new animation or core):** two-footed hop (Acechalunas), many-legs bunching fix (Babosa), walking arms polish (D), the octopus (section 7), and any BOLD row (per-species radius and legs, victim tables, Garfio terror bird) with the owner's go and a re-baseline. ~6-12 agent-days, mostly motion.

## 5. The octopus ("perhaps we can add for the alpha the octopus-like creature? ... a small body of water where it lives")

### What exists
- **Decisions:** A53 (no land style liked; "the octopus belongs in the water"), A55 (keep the 23 documented cells of `web/gaitlab/octopus.html` plus "lazy umbrella": benthic crawl, crawl without yaw, crawl reversal, slope crawl, jet pulses, jet and glide, tight jet, jet burst with ink, siphon steering, jet over rocks, open-water climb, cirrate fin flap, parachute pounce (also among rocks), two-arm walk and run, clamber rocks, gap and tight squeeze, land excursion/turn/rocks/slope; land moves are a clumsy fallback), A58 (tentacle grab: wrap, sucker attach), A113/A122/A127 (the octopus throws, whip-like).
- **Code:** none of A55 is in the game. The cells live only in the HTML lab (`web/gaitlab/octopus.html`, 670 lines; befriend bits in `bb_octo.js`). The parked branch `anim/physics-body` (A163, unmerged, ~300 commits behind) has an octopus among its Verlet-chain bodies. In the game, `creature_radial.gd` builds fold 3-8 bodies with hydrostat, droop, curl, taper arms of 6 bones each, and `loco_radial.gd` moves them by glide, row, jet (bell pulse with spring-chain arms) or cilia. **An eight-armed body can be drawn today** (fold 8, act `hydrostat` or `tubefeet`; the tube-feet shader draws rows on the arm undersides that can pass for suckers; a mantle is a stack of disc nodes up the axis; two eyes are `ojo` parts with `single` 1, pupil `bar`, which is the octopus's horizontal pupil). What it lacks: the octopus crawl/reach/peek poses, sucker detail as geometry, a mantle that breathes, colour change (cheap: `Creature.set_skin` swaps colours at run time, look-only), and arms that pick a target (a per-arm IK override in `loco_radial`).
- **Lore:** no octopus. Cuarteta is a four-armed jelly bell (ambient sea fauna), Sifón an aquatic Babosa relative, Arponera a cone snail with a harpoon (canon), Sombra de la Marea a limbless eel-like apex, Salinera a space-stage filter sack, Globo a sky siphonophore. None is the right identity: a new lore draft is needed. Working name **Remansa** (Spanish *remanso*, a still pool; the owner names species).
- **Real basis (pillar 7):** octopuses are marine; a crater pool can be salty (meteor-crater soda lakes such as Lonar in India are saline and alkaline), and some octopuses cross land between pools (*Abdopus aculeatus*); two-arm walking (*Amphioctopus marginatus*), colour talk (day octopus *Octopus cyanea*).

### Water in the alpha's valley
- **The greybox has a nest lake in its descriptor:** `data/islands/greybox.island.json` `nest.lake` = centre (0, +40 m) from the nest, radius 6 m, carve 10 m. The caldera brief (`isl-c.md` line 61) copies "the nest and its pond". **I did not prove the cells hold water** (the carve is applied in `terrain.c` 574 through `cp_island_apply`; the flood decides the level): step 0 of any brief is to list `TerrainData.is_pond` cells within 8 m of (0, 40) and render the lake mesh (`water.gd` draws lakes as a CPU mesh over pond cells at their flood level).
- **Sim:** `cp_stage_water_depth` (`stage_world.c` 213) = sea below 0 m, or a pond where the flood level is > 0.5 m over the ground. Deeper than 0.7 m refuses walking and the planner (`isl-c2.md` 41: "There is no swimming in the stage sim"); jumping is refused over 0.3 m. `core/src/aqua.c` is the old separate aquatic stage: no `stage_*.c` calls it; unreachable from the creature stage.
- **A new pond** changes the greybox heightfield: the greybox is no longer byte-identical, the terrain version and every first-loop hash move (owner re-baseline). Reusing the nest lake, if it holds water, costs nothing. A **visual-only shallow pool** (a water mesh over a dry dip, < 0.5 m, wadeable in the sim too) also keeps the bytes; the animal retreats into a dark hole in its middle.

### Three sizes
| | (a) AMBIENT | (b) ENCOUNTER | (c) FULL |
|---|---|---|---|
| What | lives in the nest pool; surfaces when the player is 8-20 m away, watches (eyes track), flashes colour, lays one arm on the bank; sinks and blanches under 6 m or on a sprint; at night only its eyes glint | a C species bound to the pool's bank: observe, befriend from the shore by song (answers with colour and arm gestures, A192), or provoke: it grabs from the edge (reach ~2.5 m) and lets go; the player never swims | leaves the water, crawls on land with the A55 land set, joins the pack |
| Sim | none: no entity, no hash, no proof change | new row 8 in `CP_STAGE_SPECIES` (+`SPECIES_SLUG`, victim, signature; `CP_STAGE_SPECIES_DEFINED` 8 → 9), home on bank cells ≤ 0.7 m deep, roam ~2 m; reach as a longer-reach existing move (a new `CB_` move grows `cd[CB_MOVE_COUNT]`, which is hashed: avoid it); first-quest and `first_loop_e2e` re-baseline; EV-1 proof rerun (it is not a prologue task); no event id, no snapshot field | everything in (b) plus a radial ally in the pack, land gaits, water rules for an aquatic body (C), part `arm_tentacle` (A58) |
| Gives | nothing (a sight; a journal line only if the journal can take a UI-only entry) | signature **`sac_spitter` as its ink sac** (Babosa is not in the alpha, so it is the alpha's only source). **Not `leg_sucker`**: it grants `CP_GRIP_CLING` (climb = the body's whole grip, `steer.c` 231) and the valley must stay sealed (isl-c: "crater sealed for every body") | a sucker arm part |
| Numbers (starting values) | mantle 0.35 m, arm span 1.4 m, surfaces at 8-20 m, sinks under 6 m, colour flash period 0.6-1.5 s | hp 60, speed 0 off the bank, reach 2.5 m, sight 18, hostile 0, temperament TIMID; befriend tier 2 (A82 scale); tested by a bot befriending from the shore in ≤ 3 tries and by the face-off never dragging the player into water > 0.7 m | |
| Code, who | GDScript only: a pond spawner beside `radial_fauna.gd`, a behaviour script, a per-arm reach override, colour flashes. Sonnet 5.5 | C rows and stage logic: Sonnet 5.5, Opus-planned, or Codex (critical code); action anims and journal: Sonnet | Opus plan, Sonnet/Codex; motion lab port |
| Agent-days | 3-4 (+0.5 to prove the pond) | 7-10 | 20+ |
| Owner sees | a clip from the nest walking to the pool; it rises, looks, flashes, reaches, sinks; a turntable | a befriend clip from the shore, a provoke clip, the journal page, a hash re-baseline note | a land crawl clip, the pack with it |

**Recommendation: (a) AMBIENT**, written as `species-octopus.md`. It belongs **right after stage 1**; it may ride in the alpha only if the nest pool holds water (step 0) and it is ready before the owner says go: it must not hold the alpha (A241: the alpha exists to test the basic loop). Risk to pillar 1: an animal the player cannot befriend or fight; mitigate by keeping it obviously out of reach (it always sinks) and by not giving it a "?" that cannot be filled. To make room I would cut nothing alpha-critical; if agent slots are short, stage 2 of species variety waits behind it. (b) after the alpha with the first island site; (c) with the coast biome.

## 6. Assumptions, owner questions, risks, size

**Assumptions.** The owner's "Acechalunas' mouth as it was" means today's `jaw_nipper` with `SPECIES_LOOK` scale 2.1 (top row of `05-acechalunas.jpg`). The alpha is the greybox first loop (`Game.STARTER = "e_first"`, island auto = greybox when first loop). Wild genomes stay look-only as long as no one adds a genome read in C for them. The lore files of the valley species are drafts (status "draft"), so lines may follow the new bodies.

**Questions only the owner can answer (with my recommendation):**
1. Stage 1 look-only for Rondo, Zanco, Espinodo and Garfio SAFE: go? *Recommend yes.*
2. Pincers on Espinodo and the Hatchling, skull kept on Garfio? *Recommend yes; Garfio gets a hyena skull later.*
3. Zanco two-legged (the alpha's first biped): yes, or keep four stilts and only reshape? *Recommend two legs.*
4. Starter E stays the plain blank of A244 (no change, no re-baseline)? *Recommend yes; revisit with the first evolve.*
5. BOLD changes (bigger Rondo herd, Garfio terror bird, wear-what-you-drop tables) after the alpha with a re-baseline? *Recommend after the alpha, one at a time.*
6. Octopus: (a) ambient in the nest pool, after stage 1, in the alpha only if ready? Name? *Recommend (a), working name Remansa.*

**Risks.** Bipeds and the flat sprawler may expose motion faults (crouch, legs crossing, sprawl knees) that quadrupeds hid: stage 1 evidence must include walking clips, and the motion-eval gate if the agent runs it (it guards the canon builds, not species bodies). Garfio's tests may break: rule to revert it. The mesh-hash fixture must be re-recorded honestly (only changed species). A wild body much longer than 1.4 m clips through others. Bodies with fewer legs may look less stable at speed (Zanco runs at the shared gait speed of a 0.6 m radius).

**Size:** stage 1 ≈ 3 agent-days (Sonnet), review 0.5; stage 2 ≈ 4-5; stage 3 ≈ 6-12 plus the octopus (a) 3-4, (b) 7-10.
