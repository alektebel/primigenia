# Living artillery: build plan (A104, A107, A113, A114, A120)

Status: **plan, 2026-11-25. Nothing here is approved to build.** The owner picked the moves (A107, A113) and asked for this plan (A120). Section 16 holds the questions.

How to read the numbers:
- **[code]** read from the source at 1a8ac7b2. **[m3]** read on branch `climate/m3-sim` (990abe6b). **[own]** an owner decision (the A number is given).
- **[lab]** a value in the study, `lab/artillery` 7e4e20d6 (`web/gaitlab/artillery_*.js`, `docs/evidence/artillery-r3` and `-r4`). The lab itself marks almost all of them as starting values.
- **[src]** has an outside source that the lab looked up. Nothing was looked up again for this plan.
- **[C]** computed for this plan from the lab model, or from an integer prototype of it (Python, not committed; no project code was run).
- **[S]** starting value, with the test that checks it (§14).
- A row or table labelled [S] covers every number in it that has no other mark.

## 1. Summary
1. A throw is a **stage action, not a combat move**. Combat cannot hold it: a fight is 2 fighters in a 40 × 40 m arena, its projectiles have no height and no collision, and `known` has one free move bit left.
2. Rocks are real bodies: integer mm, gravity and drag, 8 sub-steps per tick, stopped by ground, trunks, obstacles and creatures. They stay where they land (A104).
3. Throw speed comes from the body (limb, muscle, mass, stance), in integers, from the lab model. Ported, it agrees with the lab to about 0.1 m/s in speed and 0.3 % in range [C].
4. **The lab bodies are too strong for the game.** The 1A ape has 56 kg of throwing muscle on 140 kg (40 % of its mass). With 10-20 % the same model gives 20-45 m, not 50-60 m. Section 3.4 and question 1.
5. First slice: **the armed starter D throws a plain 1 kg stone about 21 m**, outside fights. One new C file, one verb, no new part, no status.
6. The largest balance risk is **kiting**: wild runners make about 1.3 m/s, the player about 2.4 (§10.3).

## 2. What exists (checked in the code)
| Topic | Today | Where [code] |
|---|---|---|
| Spit projectile | Up to 6 per fight. State is owner, kind, ticks left and an **aim point in 2D**. No height, path, terrain or trunk. Hits the nearest enemy within body radius + 0.6 m on arrival | `combat.h` `CpCombatProj`, `CB_MAX_PROJ`; `combat.c:1191` `proj_spawn`, `:1222` `proj_arrive` |
| Flight time | Jet 26 m/s; glob, lob, charged lob are fixed 8, 11, 13 ticks | `combat.c:1204-1214` |
| Moves | 15, ids 0..14. `known`, `cp_stage_known_moves` and `CP_STAGE_PART_MOVES` are **uint16: one free id (15)**. `extra[8]` is full. `hit_mask` is 8 bits | `combat.h` loadout, `world.h:252`, `stage_world.c:1826`, `stage_genome.c:133` |
| Fight shape | `n=2`, flat 40 × 40 m arena around the midpoint. Near the arena edge and more than 8 m apart = FLED | `stage_world.c:766`, `:1212-1370` |
| Start of a fight | 5.5 m, or up to 20 m for bite, pounce, spit, roar | `stage_world.c` `engage_range` (about `:1376`) |
| Hold key | 450 ms threshold, a single bit: charged or not | `stage_ui.gd:5`, `:506-519` |
| Damage outside a fight | Only falls (integer mm gravity). Player death outside a fight already works | `stage_world.c:930-978` |
| Kill credit | Inside `finish()`, tied to `w->active` | `stage_world.c:1181-1200` |
| Being attacked | `aggro_ticks` makes a creature hostile inside 2 × sight | `stage_social.c:195` |
| Ground | `cp_stage_ground`, float, bit-exact (+ − × ÷ sqrtf only) | `stage_world.c:174` |
| Trunks | Static circles with radius and **height**, 16 m hash buckets; `cp_stage_trunk_hit`; derived, not in the snapshot | `world.h:170-195`, `flora_place.c` [m3] |
| Digging | 2 / 3.5 / 5 s by ground; ordinary soil can give a pebble | `world.h` `CP_DIG_*`, `CP_FIND_PEBBLE` |
| Arms | `arm_grasper`, `arm_smasher`: only `size`; the grip code uses arm length = 1.5 × size. `pata` legs have real bones. No muscle, no mass in C. Starter **D** is the only starter with arms (size 0.4) | `stage_genome.c` `cp_stage_grip_project`, `game/data/starters/d_knuckle.json` |
| Statuses | stun, bleed, slow, fear, knockdown, burn; **only in combat**, lost when the fight ends | `combat.h` `CB_ST_*` |
| Fire, acid | `fire_gland` (30 DNA, `flame`: 3.5 m cone, burn 4 s), `sac_spitter` (acid) | `stage_parts.c`, `combat.c` move table |
| Parts | 49 of 64 ids used; energy plan takes 3, so 12 left | `world.h:247`, `:256`; diet-energy §5.3 |
| Friends | Bonded creatures do not follow or fight today. Design A (A108): up to 3 join a fight; snapshot 17, event 32 | `pack-defend.md` |
| Stats tile | Merged. `ROWS_LEFT_OUT` already names "throw" as missing in the core | `godot/studio/stats_probe.gd:37-44` |
| Action layer | Plays a C move by name; projectile visuals follow the C event | `action_layer.gd:445`, `actor_driver.gd:148` |
| Versions | Snapshot 16, next event 32, `CP_STAGE_VERSION` 3 (M3 makes 4) | `docs/STATUS.md` |

## 3. The launch rule
### 3.1 Inputs (integers, computed once on spawn or evolve, stored in the profile)
| Input | Rule | Unit |
|---|---|---|
| Body mass M | from energy step 1 (`body_phys.c`). Until it merges, the slice uses a temporary table of the starters' masses: A 42, B 39, C 44, D 48 kg (diet-energy §2.3) | g |
| Limb length L | `arm_grasper` / `arm_smasher`: 1500 mm × size [code]; trunk: `trompa` len; tail: length of the spine behind the last leg pair; radial arm: `plan.arm.len`. Clamp 0.2..4 m [S] | mm |
| Throw muscle m_thr | `M × share`; share = 0.10 × clamp(arm mass / (0.06·M), 0.5, 2) × (1 + 0.1·(level − 1)), clamp 0.04..0.20 [S, T2]. Act `tendon` ×1.15 [S] | g |
| Stance half-width b | half the spread of the ground-leg feet (genome `f` x values), clamp 0.1..1.2 m | mm |
| Release height h | leg height + body radius; tail and sling use their own point | mm |
| Arms nA | 1 for overarm; 2 for the two-hand heave if both arms are at least 0.8 of the longer | count |
| Brace | sum, max 0.9 [S]: tail prop 0.3, digging claws 0.2, 4+ legs 0.2, crouch while charging 0.2 | permille |

### 3.2 Formulas (constants from `artillery_phys.js` `C`)
Limb mass `mA = 0.02·M·L^1.5 + 0.12·m_thr`; size factor `sz = cbrt(M/70 kg)`.

| Result | Formula | Status of constants |
|---|---|---|
| Shoulder torque | `tau = nA · 1.5e5 Pa · (0.3·m_thr / (1060 · 0.12)) · 0.04·sz` | muscle stress 250-400 kPa is [src]; 1.5e5 kept low on purpose [lab] |
| Can it lift | `lift = (m·g·L + mA·g·L/2) / tau`; over 1 = cannot throw | [lab] |
| Speed by energy | `vE = sqrt(2·0.6·60 J/kg·m_thr / (m + mA/3))` | 60 J/kg is unconfirmed [S] |
| Speed by joint | `vJ = 28 rad/s · (1 − lift) · L` | 28 rad/s [S] |
| **Release speed** | `v = min(vE, vJ)`, 0 if it cannot lift | |
| Springs | energy `2000 J/kg · m_spring`, `omega 150 rad/s`, no static limb torque | [S] |
| Tip, wind-up | `((m + mA/2)·L·0.9/(M + m)) / (b·(1 + brace))` | [lab] |
| Tip, release | `(m + mA/3)·v²/(2·arc) · h / (M·g·b·(1 + brace))`, `arc = 0.6·sz + 2.8·L` | [lab]; tip = the larger |
| Tip state | under 0.8 steady; 0.8-1.0 **stumbles** (spread grows); 1.0 or more **falls** (shot up to 40° wild, 1.5 s knocked down [S]) | thresholds [lab] |

Integer rules: grams, mm, mm/s, permille, int64 intermediates; `isqrt64` and `icbrt64` (binary search); truncating division written as one helper; no `powf`, no libm. `L^1.5` is `isqrt(L³·1000)` in micro-units; mA is kept in mg, the size factor in 1e-5 and torques in µN·m (grams and 1e-4 lost up to 2 permille of lift on small bodies, which moves v by 120 mm/s near the limit); lift and tips round to nearest [recomputed]. v is stored in mm/s, uint16.

### 3.3 Test vectors
**Recomputed 2026-11-25 from the C (`core/src/launch.c`, `tests/test_launch.c`) and checked against the lab JavaScript:** every v is within 1 mm/s of the lab and every tip within 1 permille. The first prototype table had errors, now corrected: mA was floored in two parts (1-5 g low), vE up to 8 mm/s high, the wind-up tip rounded x_com to mm first (44 where the lab has 46.9), L3's vJ did not follow its own lift, and L3's release tip was 420. The C gives **exactly** these; they are not loosened.

| # | M g, b, h, L mm, m_thr g, rock g, nA, brace | mA | lift ‰ | vE | vJ | **v mm/s** | tip ‰ (wind-up / release) |
|---|---|---|---|---|---|---|---|
| L1 | 39000, 300, 750, 750, 3900, 500, 1, 200 | 974 | 160 | 18450 | 17640 | **17640** | 47 / 269 |
| L2 | 39000, 300, 750, 750, 3900, 1000, 1, 200 | 974 | 241 | 14558 | 15939 | **14558** | 70 / 295 |
| L3 | 80000, 400, 1100, 1000, 16000, 2000, 1, 400 | 3520 | 156 | 19053 | 23632 | **19053** | 74 / 421 |
| L4 | 140000, 440, 1450, 1300, 28000, 2000, 1, 400 | 7510 | 147 | 21157 | 31049 | **21157** | 77 / 393 |
| L5 | L4 with m_thr 56000 (the lab ape) | 10870 | 95 | 26776 | 32942 | **26776** | 99 / 786 |
| L6 | 260000, 620, 1900, 1600, 52000, 5000, 2, 350 (1D) | 16764 | 92 | 18804 | 40678 | **18804** | 87 / 308 |
| L7 | baby: 8000, 180, 400, 250, 500, 2000, 1, 0 | 80 | 1457 | - | - | **0** (cannot lift) | - |
| L8 | over-long: 150000, 500, 1400, 3600, 25000, 2000, 1, 0 | 23491 | 1064 | - | - | **0** | - |
| L9 | narrow: 45000, 150, 1300, 1300, 9000, 2000, 1, 0 | 2414 | 372 | 15200 | 22859 | **15200, falls** | 532 / 1530 |
| L10 | starter D (b 300, h 800 assumed): 48000, 300, 800, 600, 4800, 1000, 1, 200 | 1022 | 148 | 16055 | 14313 | **14313** | 46 / 293 |

Monotone checks: an interior best arm length (the lab has 0.9 m, 46.5 m at M 150 kg, m_thr 25 kg, 2 kg rock); wider stance never worsens the tip; a heavier rock never flies faster.

### 3.4 What real bodies give
All [C] at elevation 40° and flat ground. Range is where the rock touches the ground.

| Body | Share | Rock | v m/s | Range |
|---|---|---|---|---|
| Starter D, 48 kg, arm 0.6 m | 10 % | 0.5 / 1 / 2 kg | 15.1 / 14.3 / 12.2 | 23 / 21 / 16 m |
| Thrower build, 80 kg, arm 1.0 m | 12 % | 1 / 2 kg | 19.0 / 15.4 | 36 / 25 m |
| Ape, 140 kg, arm 1.3 m | 20 % | 2 kg | 21.2 | 45 m |
| Lab 1A take (a charged shot, not the maximum) | 40 % | 2 kg | 23.9 | 50 m [lab] |

The lab's 40-60 m targets are for big or very muscular bodies. This is a good curve for the game: start 20 m, specialise to 45 m, giants beyond. If the owner wants 50 m for a 80 kg creature, raise `W_SPEC` or the share, not the arm length (question 1).

## 4. Thrown objects in the sim
New file `core/src/stage_throw.c`, struct `CpStageThrow` inside `CpStageWorld`, declared **before `field`** (which must stay last).

| Item | Rule | Number |
|---|---|---|
| In flight | position int32 x, y, z in mm, velocity int32 in mm/s, owner id, load kind, mass g, flags, spin seed | 16 slots [S] (rolling octopus 1.33 stones/s [lab] × 3 s flight × 3 throwers = 12) |
| At rest | landed rock x, z (y from the ground), mass, state (plain, oily, lit, spiked) | 64 slots [S]; a full pool removes the oldest rock more than 60 m from the player, else the throw is refused. Never removes one in view |
| Loose stones in the ground | **derived, not stored**: hash(seed, 8 m cell) puts 0 or 1 stone where `cp_stage_dig_hardness` is 1 or 2 (rocky or steep) or on the shore; mass 0.3-2 kg by hash | the 64 last taken cells with tick; refilled after 1 game day [S] |
| Carried | 1 in hand + 2 in the body (`arm_grasper` ×1, pouch later) | 3 [S] |
| Size | 64 bytes per flying, 16 per resting, 12 per taken cell: about **2.8 KB** [C] | |

Choice for "rocks as entities or cells": **both**. Thrown rocks are entities (they must stay where they fall); loose stones are derived cells (free in the snapshot). Trees and rocks break later, terrain never (A104).

**Flight** (per tick, 8 sub-steps of 12.5 ms): drag `k·speed·v` with `k = 0.6 · Cd · π r² / m` (Cd 0.5, rock density 2300 kg/m³, air 1.2 [lab]). **Recomputed:** with `r³ = 3m / (4π·2300)` this is `k = 20815.8 / cbrt(m in g)` × 1e-6 per metre, computed with the integer cube root and no rounded radius (the rounded radius of the first draft put range up to 0.9 % off the lab for 0.3-5 kg and 7 % for rocks under 0.5 kg; now 0.21 % worst over 3020 cases, rocks 0.03-5 kg), gravity 9.81 (kept with the energy plan's question 3), velocity in mm/s × 64, trapezoid position step. Directions come from a 91-entry sine table (16384 = 1) and the heading as a Q15 vector. No trigonometry at run time.

Flight test vectors, **recomputed 2026-11-25** from the C with the cube-root k (the radius column is the geometry for collision only; drag no longer uses it). Reference is the lab's 1 ms integrator; the last column is the difference.

| v mm/s, elevation, release h mm, mass g | r mm | k ×1e-6 | sub-steps | land x mm | apex mm | speed mm/s | vs lab |
|---|---|---|---|---|---|---|---|
| 17640, 40°, 900, 500 | 37 | 2623 | 189 | 30418 | 7246 | 17091 | 30.414 m, +0.004 |
| 14560, 40°, 900, 1000 | 46 | 2082 | 159 | 21589 | 5287 | 14657 | 21.581, +0.008 |
| 23900, 30°, 1800, 2000 | 59 | 1652 | 204 | 50420 | 8865 | 22982 | 50.410, +0.010 |
| 22300, 40°, 2200, 5000 | 80 | 1217 | 243 | 50146 | 12426 | 22186 | 50.134, +0.012 |
| 15000, 40°, 1200, 1000 | 46 | 2082 | 166 | 23121 | 5850 | 15250 | 23.114, +0.007 |
| 10000, 45°, 1000, 500 | 37 | 2623 | 126 | 10883 | 3519 | 10794 | 10.877, +0.006 |
| 44100, 7°, 900, 80 (bullet) | 20 | 4831 | 97 | 47216 | 2267 | 35379 | 47.229, -0.013 |
| 6100, 45°, 500, 50 | 17 | 5650 | 79 | 4169 | 1439 | 6803 | 4.166, +0.003 |

**Collision**, swept per sub-step segment, nearest hit wins, ties by kind then lower id:
1. creatures: upright capsule, body radius, top at 1.4 × radius above the ground [S]; skips the owner for the first 0.3 s [S]; bonded friends are passed through by a plain rock (question 6);
2. trunks [m3]: cylinder `x, z, r, h` from the 16 m buckets (a rock that passes over `h` is not stopped);
3. stage obstacles: cylinder, 3 m high [S] (they carry no height);
4. ground: `cp_stage_ground` converted to mm; water deeper than 0.7 m: the rock sinks and is lost. Throwing is refused inside the cave [S]: C knows its floor but no ceiling.

After impact: one bounce keeping 25 % of the normal speed if it arrives above 6 m/s, then rolls only on a slope over 31° for at most 3 s [S], then rests. A trunk or creature hit drops it straight down.

**Damage path**: one helper `cp_stage_hurt(w, id, hp, by, kind)`. If the target is in the running fight it goes to the combat creature's hp and the combat event list (same death handling); else to the stage hp. A kill outside a fight needs `finish()`'s reward part split into a shared `kill_credit()` (deed, KILL event, social, parts). A player death copies the fall path (`stage_world.c:971-975`).

**Versions and ids.** Nothing is frozen until each brief is written, and `docs/STATUS.md` is checked then.
| Item | Plan |
|---|---|
| Order | A108 takes 17, energy step 1 takes 18. The energy plan reserves 19-24 for its later steps; those are guesses, so **artillery takes the next free number when its slice merges** (19 expected; energy step 3 moves to 20) |
| Snapshot bumps | one per merged step that adds state: slice 1 (objects), statuses, chains, AI. Aim for 3 bumps in all |
| `CP_STAGE_VERSION` | not bumped while a world with no throw stays bit-identical (the whole block is hashed only once `used`, like `stage_dig`). Bumped once if the walk speed reads statuses |
| Events | From 32: FRIEND_JOINED (A108), then **33 THROWN, 34 THROW_HIT, 35 LANDED, 36 STATUS** (applied or ended, also blast), 37 CHAIN. The energy plan wants two ids too: the next free number wins |
| Input log | no new column: verb `CP_STAGE_THROW` (next after QUEST), `target` creature id or 0, `move` load kind, `dir` power 0..1000, `sprint` arc 0/1/2, `x, z` aim |
| RNG | own stream `throw_rng`, drawn only on a throw with spread, so other streams do not move |
| Old saves | break at each bump, as today (exact-version POD) |

## 5. Aiming control
- **Hold to charge (A104).** Holding the throw key plants the body and raises the arm. Power rises 0 to 1000 over **1.2 s [lab]** and then stays; release throws; Space or a hit above 5 damage cancels with no rock lost [S].
- Speed = `v_max × (0.4 + 0.6·power)` [S]. Elevation from the arc: flat 15°, normal 35°, over-cover 55° [S]; wheel or `Q`/`E` changes it. Range grows with the hold, so **the skill is when to let go**.
- A landing ring and a dotted arc come from `cp_stage_throw_preview` (the same integrator, so it stops at trunks and ground). The last 20 % of the arc fades for new players [S].
- **Lock-on:** with a target selected, the ring turns green when the current power lands within its body radius, leading by its current velocity. It never auto-fires.
- Charged spread, 1 σ of two draws [S, T6]: 1.0° still, +2.5° if thrown while moving (allowed at walk only), +1.5° tired (< 25 % stamina), tip adds up to 40° (lab `wildDeg`).
- Stamina 8 + 4 per kg [S]. Cannot start in the air, asleep, carrying nothing, or in water deeper than 0.4 m [S].
- Pick up: walking over a loose stone with free room picks it up (0.9 s [lab] for a stone, 2 s for 5 kg [S]); digging is the fallback (lab 3B).

## 6. Launchers and loads
| Launcher (owner pick) | Body needed | Rock | Feel | Numbers |
|---|---|---|---|---|
| Ape overarm 1A | 1-2 `arm_grasper` | 0.3-3 kg | first slice | cycle 3.2 s: pick up 0.9 + charge 1.2 + throw 0.5 + recover 0.6 [lab, S] |
| Two-hand heave 1D | 2 long arms, crouch | 2-8 kg | slow, high arc | nA 2; cycle 4.5 s [S] |
| Trunk sling upward 1B | `trompa` + 4 legs | 1-4 kg | under-swing, high release | `omegaK` 1 [S] |
| Tail grabber 1E | long tail + grip tip | 1-3 kg | over the back | [S] |
| Octopus 1F | radial, hydrostat arms | 0.5-2 kg | more often, several arms: rolling **1.33 stones/s**, salvo 0.9/s | 7 damage each [lab]; `simul` adds the reactions to the tip |
| Snapjaw bullet 2A | jaw part, small pellet | 80 g | flat, recoil, **great damage**: 40 up to 10 m, falling to 8 at 50 m; the lab had 18 at 10 m | 6 s cocking [S] |
| Spring arm 2B | 400 kg-class, two arms | 20-40 kg (lab 25) | heavy special, reload 5.2-5.4 s [lab] | 30 damage [lab]; §10.1; steady tip 0.66 / 0.55 [lab] |
| Tail lever 2C | tail + cord muscle | 2-3 kg | legendary at big size (A104) | 11 damage [lab] |

| Load | Needs | Effect |
|---|---|---|
| Plain | - | damage by energy (§10.1) |
| Glue | glue gland or friend | 8 damage (same rock), slows 30 % for 4 s [lab] |
| Glue + spines | glue first, then spines, else they fall off (A107) | +6 damage, 8 quills stay [lab] |
| Oil, oil lit | oil gland (A89), fire | soaks: slow 20 %, doubles later fire; lit: damage ×2, burning 3 s at 3 per s, puddle 4 s [lab] |
| Acid | `sac_spitter` | the lob's acid puddle and armour softening −1 guard level for 6 s [S] |
| 6A binary | two glands | 10 + scald 2 per s for 3 s, blast radius 4 m [lab]; friends 6 |
| 6B oil mist + spark | oil, flint | 6 + fireball 18 in 3.6 m [lab]; friends 9 |
| 6C gut gas + lit dart | gut, flint | 5 + burst 20 in 3.4 m, gas window about 3 s [lab]; friends 8 |
| Slime on the floor | slime gland | puddle; slows 45 %, **traps on the second crossing** for 2.6 s + 1.2 s struggle, 4 s recover [lab] |
| Glass flask (5A) | legendary fire (A91) | after everything else |

Gland delivery (A113): mouth vomit takes 1.0-1.2 s (lab chain steps), flank gland the same, **palm glands skip the coat step for half its time** [S]. Own organs or a friend's organ satisfy a step (A113).

**Chain rules** (from the lab chain builder, as C data): first hold (0.8 s), last throw (1.4 s [lab]); glue before spines; oil before fire; no glue and oil on one rock; glue never after the flame; 4 friends at most 0.9 m from the rock; friends walk in over 1.6 s [lab]. Any refusal has a reason code shown to the player (§12). C chain state: `step, t, friend ids, coat mask` (20 bytes), cancelled if the thrower is hit, a friend dies or leaves. The organ, not the species, decides who can help; A108 supplies the friend, so chains come after it.

## 7. Status effects and the interaction table (A89)
Statuses live **on the stage** (per entity, int16 ticks), because a fight only lasts minutes and a rock can soak someone outside it. `start()` copies them into the combat creature and `finish()` copies them back.

Statuses: `soaked`, `burning`, `glued`, `slimed`, `trapped`, `acid`, `chilled`, `quilled`. Walk speed multiplies by the **lowest** slow factor only (no stacking below 0.3 [S]). Immunity: your own element by carrying its gland (slime toggle in the lab).

A static table in C, `(existing status, incoming element) -> effect`. New organs add rows, never code.

| Existing | Incoming | Result |
|---|---|---|
| soaked | fire | **ignite**: damage of the fire ×2, burn 3 s, soaked removed (A89) |
| soaked | electric | conducts to soaked creatures within 4 m [S] (A89 water row) |
| slimed | fire | dries, slime removed, no burn [S] |
| glued | fire | glue removed, 2 damage [S] |
| burning | water or slime | extinguished, steam 1 s blind [S] |
| frozen | heavy hit (≥ 20 damage) | shatter: ×1.5 [S] (A89 row) |
| chilled | fire | both cancelled (A89) |
| oil puddle | ice | slippery ground: acceleration ×0.3 [S] (A89) |
| puddle (oil) | fire | wall of flame 4 s [lab] that blocks paths |
| trapped | any hit ≥ 10 | set free early [S]; quilled foes keep bleeding |

Puddles: 16 records (kind, x, z, radius, ticks), shared by all creatures. They slow the steering and block A* only while lit; a lit puddle is one cost circle, so M3's nav cache is untouched.

## 8. Parts and ids budget
| Need | New id | Note |
|---|---|---|
| plain throw, overarm, heave | 0 | `arm_grasper` |
| trunk sling | 0 | `trompa` |
| glue gland | 1 | also palm glands as a place on the body (existing `t/ang` + host part), not an id |
| oil gland | 1 | A89 separate from acid |
| slime gland | 1 | |
| binary sac (6A) | 1 | skip if 6A reuses acid + glue: question 8 |
| snapjaw | 1 | jaw |
| spring arm | 1 | |
| tail lever / tail grabber | 1 | one tail part with a tier |
| spines, fire, acid | 0 | `pua`, `aguijon`, `espinas_dorsales`, `fire_gland`, `sac_spitter` |
| **Total** | **7** | free: 15 − 3 (energy) − 7 = **5** for A85-A92 (cryo, electric, siphon, magma, laser) |

Consequence: the mask is close to full. **Recommend widening `discovered, owned, starter` to `uint64_t[2]` once**, in the same snapshot bump as the first gland, and checking `1ULL <<` in all places (`stage_parts.c`, `stage_genome.c`, the GDExtension, python binding, JSON). Moves: throw uses **no** move id, so id 15 stays free for another organ (and `known` can then be widened to uint32 with its own bump).

Catalog files to keep in step: `stage_parts.c`, `stage_genome.c` validators, `godot/creature/creature_genome.gd`, `web/studio/genome.js`, `parts.json`, `creature_parts.gd`, `creature_fit.gd`, icons.

## 9. AI use
- **First AI thrower: one artillery enemy** (A104: reached by using cover) as a wild species body (T9 slots 8..11 are free), giant-free. It stands at 25 ± 5 m, throws when it sees the player (trunk or hill between = no throw), keeps 10 m away from a melee player, re-positions after 2 misses.
- It solves the arc with the same integer bisection as the preview (12 steps), aims at the predicted point (target velocity × flight time), and adds an error of 3° + distance/40 [S] so it misses a runner.
- Warning: wind-up 1.2 s, a visible raised rock, a shout, and a ring on the ground for the last 0.6 s [S] (fairness).
- **Armies (A114):** role is decided by the body, not a menu: thrower share ≥ 0.12 and arms = artillery; a spitter gland = support; light = scout; big guard = shield; mouth + level = fighter. The lab's five silhouettes are the first role sheet. Friend orders: follow, hold here, throw at my target, chain. Roles need A108 (friends in a fight) and a design session (A114 is "not designed yet").

## 10. Balance
### 10.1 Damage
`damage = 0.8 · sqrt(KE joules)`, half the part above 20, armour as melee, +10 % per arm part level [S, T7].

| Rock, speed | KE J | Damage |
|---|---|---|
| 0.5 kg, 15.1 m/s (starter D) | 57 | 6 |
| 1 kg, 14.0 m/s (starter D) | 98 | 8 (the lab's plain rock is 8) |
| 1 kg, 19.0 m/s | 180 | 11 |
| 2 kg, 21.2 m/s (ape) | 449 | 17 |
| 5 kg, 18.8 m/s (heave) | 884 | 22 (24 raw) |
| 25 kg, 20.2 m/s (2B) | 5100 | 39 (57 raw; the lab wrote 30) |

For comparison [code]: bite 11, pounce 25, charge 30; player hp 100, Garfio 80, Rondo 60. Head or weak-point bonus: no.

### 10.2 Rate, per second
Starter D thrown: 8 / 3.2 s = **2.5 damage per second at 20 m**; bite about 18 at 1 m ([code]: 11 per 6 ticks). Artillery must stay weak per second and strong in position. Rolling octopus: 7 × 1.33 = 9 per second if all land; salvo the same total later. Snapjaw: 40 / 6 s = 6.7 falling with range.

### 10.3 Range against speed and cover
- Flight times [C]: 21 m about 2.0 s, 36 m about 2.6 s, 45 m about 2.9 s; the bullet 47 m in 1.2 s. At the wild run (≈ 1.3 m/s for a 0.6 m body: Froude 1.5 × wild_k 0.6 [code, C]) a target moves 2.6 m during a 2 s flight: more than a body radius, so a straight runner is hit only if led and a turning one is missed.
- A hunter that starts at 25 m needs about 15 s at 1.3 m/s to reach melee: 4 throws, **about 32 damage of Garfio's 80**. Fair.
- **Kiting:** the player (sustained 2.4 m/s for body radius 0.5, [code, C]) outruns the wild at 1.3 m/s, so "throw, back off, throw" never ends. Guards [S]: a wild that is hit from range 3 times either takes cover, or charges at the gallop with the rest of its own speed (Fr 2.2 for 6 s, then 20 s recovery), or flees beyond 60 m and forgets; throwing needs the body planted; picking rocks costs time and stamina; only 3 rocks carried. Measured by T8 before anyone decides.
- Cover: trunks (M3), hills, obstacles, bodies. Creatures behind a trunk must be flushed by lobs (55°), by fire, or by circling. Open plains are thrower country, forest is fighter country. That makes biomes matter.
- Counterplay list: run sideways, hide, close in (a thrower in melee has a poor bite), hit the thrower while it charges (cancel), break the chain by killing the friend, water puts out fire, slime immunity.

## 11. Animation and effects (visual only)
- The lab poses (`artillery_r4t1` and later) give timing; `action_layer.gd` gets a `throw` track driven by the C phases pick / charge / release / recover, sent as a small stage record (phase, ticks, power). Root motion and timing stay in C; the arm whips to the release frame and no visual ever picks the rock's path.
- The rock's mesh follows C positions (interpolated between ticks like spit), spins from the spin seed, trails dust when above 10 m/s [S].
- Hold arm bones with the A58 arm code; the rig's tip must be within 5 % of the C release point and within 5 cm of the rock in hand [S] (lab overlap 0.0 cm).
- Reuse `impact_fx.gd` (hit-pause, dust, shake, A71), a new "thud" by mass; ground decals for puddles (existing decal path), no per-frame allocations.
- Friends in a chain walk to fixed spots (0.9 m) with the existing walk; they never overlap (lab mesh check 0.0 cm).

## 12. UI
- Stats tile rows (A115) from new C getters, never re-computed: **throw speed (m/s), throw range (m, flat ground, 40°), heaviest rock (kg), steadiness (steady / stumbles / falls), artillery role**. The "throw" line leaves `ROWS_LEFT_OUT`. Getter: `cp_stage_throw_stats(profile)` on the scratch flat world, thread-safe (it touches no process statics).
- HUD: charge bar with the arc and ring, rocks carried (3 dots), load icon, reason text for refusals: "too heavy", "no stamina", "no rock", "spines need glue", "light needs oil", "friends too far".
- Creator: the "can't lift" and "tips" results show as the lab build panel does (a fall pose).
- Ease-out, ≤ 250 ms, no motion on key presses (UI rules).

## 13. Order of steps
Each is one agent in its own worktree, one tracker test, one brief; sizes are agent-sessions. WIP limit 3.

| Step | Content | Files | Depends on | Size |
|---|---|---|---|---|
| A0 | Launch + flight in C with the vectors, stats getter, no gameplay; the temporary mass table | `stage_throw.c` (new), `stage_throw.h`, `tests/test_throw.c`, extension getter | nothing | 1 (S) |
| **A1** | **First playable slice**: D throws a plain 1 kg stone, aim, collide with ground, trunks, obstacles and wild creatures, rocks stay, out-of-fight damage and aggro | + `world.h`, `stage_world.c` (one call per tick), extension, `stage_ui.gd`, action track | A0, **M3**, A108 (question 4); energy step 1 or the temporary mass table | 1.5 (M) |
| A2 | Stones in the ground, pick-up, dig, carry 3 | `stage_throw.c`, `stage_dig.c` link | A1 | 1 |
| A3 | Throwing **inside** fights, interaction with the fight arena, cancel on hit | `stage_world.c`, `combat.c` | A1, **A108** | 1.5 |
| A4 | Heave, trunk sling, tail grabber, octopus (rolling, salvo) | launcher table | A1 | 1 |
| A5 | Statuses + table + puddles: slime on the floor, glue, oil | `stage_status.c` (new), steering slow | A2 | 1.5 |
| A6 | Spines, acid, lit oil; parts mask widened; glands' organ and icons | `stage_parts.c`, genome, studio | A5 | 1.5 |
| A7 | Artillery enemy | species row, bot, cover check | A1, M3 | 1 |
| A8 | Chains with friends | `stage_chain.c` | A6, A108 | 1.5 |
| A9 | Snapjaw, spring arm, tail lever | launcher + parts | A4, A6 | 1 |
| A10 | Explosives 6A-6C, glass last | | A6 | 1 |
| A11 | Armies and roles (after its own design session) | | A108, A114 design | 2 |
| A12 | Balance pass (one variable at a time) | | all | 1 |

A0 is pure functions: it can start as soon as the owner approves this plan (no shared state, no version). Everything else waits. Giants (A88) later make artillery a fourth way against them; rocks under 5 kg do nothing to a giant [S].

## 14. Tests
| Test | Proves |
|---|---|
| T1 vectors | the launch and flight vectors above, exact, native and WASM (native done in A0; WASM not yet run) |
| T2 physics sanity | baby cannot lift 2 kg, 3.6 m arm cannot, wider stance steadier, interior best length, energy used ≤ stored energy |
| T3 flight | range within 0.5 % of the lab for 20 random cases; integrator never diverges at v 60 m/s |
| T4 collision | rock hits ground at the height field, trunk edge, trunk top missed above `h`, thin wall at 44 m/s not tunnelled, owner immune for 0.3 s |
| T5 determinism | same seed and inputs: identical hash over 2000 ticks with 200 throws, native vs WASM; snapshot round trip mid-flight; a world that never throws keeps its old hash |
| T6 spread | the spread mean and max over 1000 throws, steady against tip and moving |
| T7 damage | table in §10.1 from the C function; a kill outside a fight gives the DNA, deed and part roll of a fight kill |
| T8 balance bot | scripted thrower against Rondo, Garfio, Espinodo on flat, forest and slope, seeds 1..10: hp lost, time, win share; kite index (time never in danger) under 25 % [S] |
| T9 refusal codes | every invalid order is refused with its code and changes nothing |
| T10 performance | 16 rocks in flight in forest ≤ 0.10 ms per tick [S]; a world with none ≤ 1 µs |
| T11 status table | each row of §7; commutative order check; timers; snapshot |
| T12 chain | the lab's presets: the good ones pass, the six bad ones refuse with the right reason |
| T13 AI | the artillery enemy cannot throw at a hidden player; warning lead ≥ 0.6 s; misses a runner |
| T14 visual | rig tip 5 % and 5 cm; scorecard captures; no foot slip while charging |
| Suites | `make test`, godot-test, play-test, actions, devtools, e2e 1/7/42, soak 2 min, loop-score targets, stats tile tests, agentplay (new verb in the parser and legal list), Python binding |

**Slice A1 is done when:** starter D, on seeds 1, 7, 42, throws from standing at a Rondo at 12, 18 and 21 m: the arc equals the preview within 1 cm; the rock damages 8 ± 1; the Rondo flees and D's 4 further rocks stay on the ground after save-load; a trunk between them stops the rock; the hash matches on replay; a 2-minute owner play test shows the charge, the ring and a hit. Not in A1: in-fight throws, statuses, other launchers.

## 15. Performance, risks, dependencies
**Performance.** Worst case: 16 rocks × 8 sub-steps = 128 segments; each tests at most 32 wild + player by a cheap distance reject, one ground lookup, one trunk bucket. Estimate under 0.1 ms per 100 ms tick [S, T10]. The preview runs only while the key is held, once per tick, cap 320 sub-steps (4 s).

| Risk | Guard |
|---|---|
| Combat and stage are two hp homes | a single `cp_stage_hurt`, tests T7; A3 only after A108 |
| Out-of-fight kills bypass rewards | `kill_credit()` split tested against `finish()` |
| Kiting breaks the predators | §10.3 guards, T8, tuned one at a time |
| Wrong muscle share | T2 + question 1; keep it one constant |
| Mass table differs from energy step 1 later | same vectors re-pinned once, on the merge |
| `known` and `hit_mask` (8 creatures) limits | throw is not a move; A108's 5 fighters fit 8 |
| M3, A108, energy all edit `stage_world.c` | one call site and one struct; merge order fixed below |

**What waits on what:** A1 on **M3** (trunk cover, `CP_STAGE_VERSION` 4). A1's merge after **A108** only because of snapshot 17 and the shared fight code; if the owner wants throws sooner, A1 may take 17, A108 18 and energy step 1 19 (question 4). Energy step 1 (**A118**, snapshot 18) supplies mass; A1 can use the temporary table. A3, A8, A11 need A108. Damage against giants needs A88. Nothing waits on the sky or the planet.

A108 note to add to its brief: in design A a fight centres on the player; a **thrower standing 25 m behind its friends** must be able to have the fight without the arena pulling it in (FLED at 8 m from the edge). Ask for: the arena centred on the enemy and friends, with the player free when farther than 5.5 m.

## 16. Owner questions (defaults in bold; silence is not approval)
1. Realistic bodies throw 20-45 m; the lab's 50-60 m needs a much stronger arm. **Default: realistic, 10-20 % throw muscle; big or muscle-built bodies reach 45 m.**
2. Spring arm (2B): over the head or tongs? **Default: tongs** (0.0 cm overlap in both, tip index 0.55 against 0.66; the creature stays lower and steadier; over-the-head as the alternative).
3. Octopus: rolling or salvo? **Default: rolling** (1.33 stones/s, steadier tip 0.23 against 0.70, counterable by cover); salvo as a later unlock.
4. Order: throw slice before or after friends (A108)? **Default: after A108**, with the pure functions (A0) now.
5. Aim: ring with a fade (skill) or auto-solve on lock? **Default: ring, no auto-solve**; the AI uses the solver.
6. Do plain rocks pass through friends, and blasts hurt them? **Default: rocks pass, blasts hurt (6-9, as in the lab).**
7. Snapjaw: 40 at 10 m, 6 s cocking (the lab had 18)? **Default: yes, 40, tested against the pounce at 25 (T8).**
8. Explosive 6A: a new binary gland, or acid + glue together? **Default: new gland id; drop it first if ids run short.**
9. Limit of rocks that stay: 64, oldest out of view removed? **Default: yes.**
10. Can the player throw in melee range during a fight? **Default: yes from A3, 0.6 s wind-up, cancelled by any hit.**
11. Friends' organs may complete any step, as A113 says, if they are within 12 m and bonded [S]? **Default: yes; they must also be fed.**
12. Parts mask widened to 128 bits with the first gland? **Default: yes.**
13. Do enemies of artillery (A104) appear in v1 or after? **Default: one artillery enemy in v1, in the open meadow biome.**
14. Own slime and oil: immune to your own? **Default: immune to slime if you carry the gland, never immune to fire.**
