# Plan: a pack with roles, auto-played (owner 2026-11-27, A184 follow-up)

Status: **plan, 2026-11-27. Nothing here is approved to build.** Opus planner. Briefs: `docs/briefs/pack-roles-1.md` … `pack-roles-4.md`. Pillars: **2** (some creatures need a strategy), **3** (the pack is yours), **1** (befriend or kill, both fun). Reads with `docs/plans/faceoff.md` (the fight language), `docs/plans/first-loop.md` (prologue, 3 slots), `docs/COMBAT-MOVES.md` (A21 roles and observe), `docs/CREATURE-TYPES.md` (the A↔S axis), `lore/creatures/*.json` (world `primigenia`).

How to read numbers: **[src]** an outside source, **[A..]** an owner decision, **[code]** read from main 5475d06f, **[C]** computed for this plan (no project code run), **[S]** a starting value, with the test that checks it in the brief named next to it.

## 0. Summary
1. **The battle loop grows in four steps, each forced by enemies:** (1) read and react (prologue), (2) counters (2-3 moves plus terrain), (3) roles (a mixed-species pack), (4) synergies and combos (A124/A125). Late bosses are built so that **one role alone fails**.
2. **The pack plays itself (owner 2026-11-27).** No per-slot keys and no command wheel. Each species fights by a short, ordered list of **role rules** that you can read, learn and predict: "the tank steps between you and the biggest threat", "the ranged one keeps 8-16 m and shoots what the tank holds". **Your skill is building the pack** (roles, type edges, synergies, capacity points) **and fighting well yourself.** One optional call stays: **Rally** (§6), because the rules cannot know when you want to lure or leave.
3. **Synergies** are pairs grounded in real biology (cleaner and big host, mixed-herd vigilance, coyote and badger). When both are on the field they unlock one visible joint action and one number (§5). About 8 over the creature stage, 3 in the first build.
4. **Friends are unlimited, the active pack is not.** Befriended species stay friendly and their nests can lend help. The active pack is limited by **capacity points**: 3 at the start, up to 10 late. Members cost 1-3 points by body and temperament. The **field cap** (bodies that fight beside you) grows with capacity: **3 → 5 → 6 → 8**. Each step past 5 opens only when a frame-time check and a readability check pass. Members over the field cap guard the nest. Swarm members (several small bodies in one slot) and AI-only reinforcements from befriended nests come on top for big fights (§3).
5. **It varies with how you play:** reputation (hunter or gentle, from the existing A↔S type axis), leadership (fights won together, members lost), temperament (herd animals like big packs, loners small ones, predators refuse a pack that holds their prey) and body (brain level, song and display organs).
6. **Late game is a power fantasy (owner 2026-11-27):** a well-built synergy army of 8 beats almost every creature, most giants included, and feels overwhelming. A few named exceptions stay as late challenges (§9.1). Bosses never get more hp for a bigger pack. They stay hard through their mechanics, so a full army makes them short, not long.
7. **Alpha: nothing beyond today's 3 slots** (AL-3, FL7). Everything else starts after the alpha, in the order of the four briefs.

## 1. Where the field cap lands, and why (answer to "make it bigger?")
The owner decided 5 on the field with swarm members and reinforcements on top, then asked whether automatic roles let the pack grow. They do: the command-load reason is gone. The limits that remain:

| Limit | What it says | Number |
|---|---|---|
| **Room around one foe** | Melee needs the strike band (0.5 m to 1.1 × reach, bite 1.8 m [code faceoff-2]). Around a 0.85 m starter-sized foe, the ring at about 2.6 m from its centre is about 16 m long, and each 0.85 m-radius biter needs about 2.2 m of it with spacing. So **5-7 biters fit** [C]. Past that, the extra members must be ranged, sentinels, trappers or medics. The cap **becomes the reason to mix roles**, which is the design goal. | 5-7 melee |
| **Readable tells** | The face-off is read from the foe's body: circling, wind-up, turned back (FO2). Every friend between the camera and the foe hides the tell. Measurable: the foe's silhouette is at least 50 % visible on ≥ 90 % of its wind-up frames (§8 check R1). | gate |
| **Working memory** | About 4 chunks held at once [src: Cowan 2001, BBS 24(1)]. With auto rules the player does not track each friend, only the foe and the pack as a group. This is why 8 is possible where 8 commanded units would not be. Portraits group by role, not by slot. | 4 groups |
| **Frame time** | Unmeasured per animated creature. I1 budget: base 5 ms GPU of 16.6 [i1 plan §4]. The bench must measure N bodies before a step opens (check F1). | gate |
| **C sim** | `CB_MAX_CREATURES` **8** fighters per fight [code combat.h:33]. Player + 5 + 2 foes fills it today. The hit pass is n² (`hits[CB_MAX_CREATURES²]`, combat.c:1287). Going to 16 makes 256 pair checks a tick, which is cheap but must be measured (check F2). `CP_PACK_MAX` 3 [code world.h:334]. Only one wild fighter per stage fight today (combat index 1, stage_world.c:977). | 8 → 16 |
| **Later stages** | Band is "a band of 10-40" with jobs, an avatar and a command radial [ARC-PLAN §2, B1 "band of 10"]. A105 (commanded swarm organ) is the creature-stage fantasy of many bodies. If the creature pack reaches 10+, Band loses its first new feeling. | ≤ 8 |

**Recommendation (owner accepted the growing curve, 2026-11-27): field cap 3 → 5 → 6 → 8, tied to capacity. 8 is the creature-stage ceiling.** Swarm members count as one field slot each. Reinforcements (at most 3, boss and raid fights only) come on top. The largest fight is player + 8 + 3 reinforcements + up to 4 foes = **16 fighters**, so `CB_MAX_CREATURES` goes 8 → 16 once. Beyond 8 belongs to Band (10-40) and to A105.

| Capacity points | Field cap | When (typical) | Opens only if |
|---|---|---|---|
| 3 | 3 | prologue, alpha [A137, A174] | built (FL7) |
| 4-5 | 4-5 | first biome past the pass, brain level 2 | owner decision 2026-11-27; brief pack-roles-2 |
| 6-7 | 6 | mid game (3 giants, or brain 3) | F1 + F2 + R1 pass at 6 + 4 foes (pack-roles-4) |
| 8-10 | 8 | late game (6 giants, 30+ shared wins) | F1 + F2 + R1 pass at 8 + 4 foes, plus the owner playtest R2 |

If a gate fails, the field cap stays where it is. The extra capacity still pays for nest guards and a stronger reinforcement call, so growth never feels wasted.

## 2. The four steps and the enemies that teach them
| Step | What the player learns | Enemies that force it | Pack | When |
|---|---|---|---|---|
| **1 Read and react** | tells, dodge, bite, charge; fight with siblings | Espinodo raider scouts with `sidestep_first` (faceoff-3, FL3), Garfio's charge, the Coloso giant at the pass (pit or rocks, FL6) | 3 siblings + grazers, all fight by today's A108 rules | prologue, **alpha** |
| **2 Counters** | 2-3 moves plus terrain; each foe has 2-3 answers found elsewhere (A165) | Espinodo guards that spit and step back (**blitz the spitter**), a second giant (**lure it**), rock ledges (**drop rocks**, artillery plan §1), Garfio pairs | 3-4; the first mixed member (a Rondo that spits) shows that a friend has its own job | first biome after the pass |
| **3 Roles** | pick members for jobs; type edges | Merodeador's lee pounce from cover (needs a **sentinel**), Garfio packs that charge (**tank or trapper**), Sosa's venom spray (**medic**), Cegacima stooping from above (a **diver**: snapjaw or ranged, A166) | 4-6 mixed species | biomes 2-4 |
| **4 Synergies and combos** | pairs that act together; bosses where one role fails | Ojal swarm at dusk in the giant tree (A183), an armoured giant, a nest raid while you are away (A88 (4)) | 6-8 + reinforcements | late biomes and giants |

**A note on step 2:** the owner's examples (blitz, lure, rocks) need no pack roles, only the player's own moves and terrain. Step 2 must stay a player skill. If the pack solved the spitter by itself, step 1-2 would be skipped. So in step 2 the role rules are on, but the field is 3-4 and members are mostly biters.

## 3. Roles, species and type edges
Seven roles plus one slot shape (swarm). Role names are the move-role vocabulary of A21 where they match. Every species has a **primary role** and some a **second role** (§3.2). Only `primigenia` species are listed. "Sim" = a row in `CP_STAGE_SPECIES` today (0-7 [code]); the rest are lore drafts that need a species row (12-row table, 4 free, `CP_STAGE_SPECIES_COUNT` [code world.h:83]).

| Role | Job on the field (the first rule of its card) | Species (primary; *second role*) | Strong against | Weak against |
|---|---|---|---|---|
| **Biter** (striker) | Goes for the foe the tank holds, or your lock target; takes the flank (×1.25/×1.5 [code combat.c CB_FLANK]) | your own siblings (sim), Garfio (sim; *trapper*: heckle), Merodeador (lee pounce), Cazanoche (late, costly) | kiters once caught, anchored foes (Ojal feeding) | armour, divers, swarms |
| **Tank** (guard) | Steps between you and the foe with the highest threat; guards when a wind-up aims at it | Babosa (sim; hunker, mucus coat), Brujula (sim; radial stance; *trapper*: adhesion), Pataosca (carapace brace), Zancarril (armour) | chargers, biters, swarms | ranged, venom |
| **Ranged** (poke) | Keeps 8-16 m from the foe, shoots what the tank holds, steps away from anything that closes inside 6 m | Espinodo (sim; spine volley; *tank*: spine wall), Rondo (sim; sour spit, short; *sentinel*: long hum), Sosa (sulfur spray, venom) | fliers, divers, hanging Ojal (spit breaks the grip [ojal.json]), armoured joints | blitzing biters, ambush |
| **Sentinel** | Stands tall behind the pack; calls drops, ambushes and raids 1.5-3 s early [S] (senses plan §3.1) | Zanco (sim; drum warning), Zancuda (periscope; *biter*: spear), Zancuilla (listen), Acechalunas (sim; night eyes, at night), Ecolumbre (caves) | ambushers, night stalkers, Ojal drops, raids | anything that reaches it (fragile) |
| **Trapper** (control) | Trips the first charger that winds up; pins a fleeing foe | Ciegotela (silk snare), Corona (sim; sticky lash, water), Alfombrilla (silk bind, as a swarm) | chargers, kiters, giants (trip = can't turn) | swarms, fliers |
| **Medic** | Cleans bleed (now), cures venom (when venom ships, A125); stays behind the tank | cleaners: Bello pico, Limosilla (water), Zancuilla (*second*: clean) | poisoners, long bleeds | being alone (does no damage) |
| **Carrier / flier** | Scouts from above (shows hidden foes), snatches back a member taken by a diver, drops a stone | Alula (glide, steal), Alariz (thermal soar), Cegacima (late, costly, apex) | divers, kiters, ground giants (stones) | ranged, gales |
| *Swarm slot* | Several small bodies in one slot; surrounds and distracts | Alfombrilla (leaf swarm), Cascarudo (clusters), Hilachuela (water) | single big foes, fleeing kiters | area moves (stomp, tail sweep, roar) |

### 3.1 Type edges (archetype → the roles that answer it; A165/A166)
| Archetype (A166) | Example | Answered by | Fails if you bring only |
|---|---|---|---|
| Kiter | Espinodo guards | your sprint blitz + biters; ranged trades | ranged (slow trade) |
| Giant | Coloso, later giants | terrain (pit, rocks), trapper (trip), ranged | biters (towering rule: ×0.1, first-loop §5) |
| Armoured | Brujula giant (tidal shelf, A88 (1)) | trapper (flip or pin), ranged into joints/pores, tanks to hold | biters |
| Swarm | Ojal swarm, Alfombrilla clouds | tank, area moves, sentinel | ranged |
| Ambusher | Merodeador, Ojal drop | sentinel | anything without warning |
| Diver | Cegacima, balloon creature (A132) | snapjaw, ranged, a flier to snatch back (A166: snapjaw extra effective) | biters, tanks |
| Night stalker | Acechalunas | sentinel with night eyes | day sentinels |
| Poisoner | Sosa | medic | tanks (venom ignores armour) |

### 3.2 Species with two roles
A two-role species takes its **second role when another field member already fills the first**. This is a rule, so it is predictable ("my second Rondo hums instead of spitting"). The second role works at about 70 % of a primary [S] (pack-roles-1 test 4). So 8 field members cover 7 roles without needing 8 different species, and the owner's "one ranged, one defender, one support" shape at 5 widens without a bigger roster.

## 4. Role rules (gambits), so the pack is predictable
- Each role has an **ordered list of 3-5 rules**. Each rule is a condition and an action. The **first rule that matches wins**, re-checked every 5 ticks (0.5 s) [S], and there is no RNG in the choice. Timing jitter comes only from the companion's own bot stream (as A108 join delay [code stage_world.c:991]).
- Rules sit **on top of the face-off layer** (faceoff-3): the role picks *who* and *where* (target, band, place relative to you and the tank). The face-off layer still makes stalk, wind-up and commit. So every friend's attack has the same readable wind-up as a wild one.
- Example cards (starting values, pack-roles-1):
  - **Tank:** (1) a foe's wind-up aims at you or at the medic → step into the line and guard. (2) Else stand between you and the foe with the highest threat (`pack.threat` [code]). (3) Else bite the foe in front.
  - **Ranged:** (1) a foe within 6 m → dodge back and strafe out. (2) Else stay 8-16 m and shoot the foe the tank holds. (3) Else shoot your lock target.
  - **Biter:** (1) a tripped or anchored foe → go for it, flank side. (2) Your lock target → attack it. (3) Else the foe with the highest threat.
  - **Sentinel:** (1) an unseen foe within its hearing or sight wedge (senses plan) → call (event + a ground ring at the direction), every friend's next rule check sees "warned". (2) Else stand 6-10 m behind you, raised.
  - **Trapper:** (1) a foe winds up a charge or pounce → trip it (the move's control status). (2) A foe below 30 % hp turns to flee → pin it. (3) Else follow the tank.
  - **Medic:** (1) a friend bleeding (or envenomed) within 12 m → go and clean it (channel 2 s, interruptible). (2) Else stay behind the tank.
- **Fight-or-not rules stay A108's:** under 30 % hp a member retreats (`CP_PACK_HP_MIN`); timid ones flee; no help against a bonded creature or your own species (`exempt_*`) [code].

## 5. Synergies (auto-chess traits, grounded in biology)
A synergy is a **pair** (or a set of three) of roles or species. When both are on the field and within 15 m of each other [S], they unlock **one visible joint action** (A124: individuals contributing, not an assembly line) and **one number**. Pairs, not 2/4/6 trait tiers: a pair can be explained in one line of the journal and has a real animal behind it.

| Synergy | Members | Joint action and number [S] | Real basis |
|---|---|---|---|
| **Shield and spear** (A125) | tank + ranged | ranged shots at the tank's held foe +25 % damage; the ranged one is not targeted while the tank stands | phalanx-like screening; musk-ox ring with calves behind |
| **Trip line** (A125) | trapper + biter | a tripped foe takes the back flank (×1.5) from every biter for 2 s | wolves hamstringing; pack hunters pulling prey down |
| **Flush and strike** (A125) | sentinel or flier + biter | a foe the sentinel called is revealed; the first biter hit on it stuns 1 s | coyote and badger hunting together; Harris's hawks flushing |
| **Cleaner and host** | medic + tank | the tank's bleed ends at once when cleaned; the medic also calls threats like a sentinel at half range | oxpeckers on large mammals: they eat ticks and give alarm calls |
| **Mixed-herd watch** | two different herd species (e.g. Rondo + Zanco) | sentinel range +50 %, warning +1 s | zebras and wildebeest share vigilance in mixed herds |
| **Kin flank** | 3+ of your own species | biters split left and right around the lock target (flank damage more often) | wolf and lion cooperative flanking |
| **Glue and fire** (A124) | a sticky trapper + the fire gland | a coated foe burns longer | invented, marked legendary-adjacent (A91 exception) |
| **Snatch back** | flier + any | a member taken by a diver is caught in the air and dropped near you | invented; birds mobbing a raptor are the nearest real case |

First build (pack-roles-3): **shield and spear, trip line, cleaner and host** (each needs only species that exist or have lore). The rest arrive with their species.

## 6. Calls and UI
- **No per-slot keys, no wheel.** Keys 1-4 stay the player's own moves (A21).
- **One call: Rally** (one key, chosen from free keys in `legend.json`). Every member breaks off within 0.5 s, comes to you and does not start a fight for 4 s [S]. Why it is needed: (a) **luring** the giant into the pit (A167) and leading a kiter onto a trapper both fail if the pack engages early; (b) **leaving** a lost fight: without it, the pack fights to 30 % hp while you run; (c) it is the one decision the rules cannot read from the fight, because it is about your plan, not the foe. A second call (**Hold here**, for ambush set-ups) is deferred: it becomes useful only with step-4 ambushes. G30's Cognition tier 2-3 is its natural unlock (owner question 7).
- **Portraits on the right** (A174, FL7): grouped by role, role colour border (`Palette.ROLE_COLORS` [code godot/ui/palette.gd:40] extended with pack roles), health, a one-line **current rule** under each ("guarding you", "spitting at Garfio"). Synergies are thin lines between the two portraits. Lines light up when active. Nest guards show as a small "+3 at the nest".
- **Pack screen at the nest:** field slots (cap shown), nest guards, the capacity bar (points used / total), each candidate's role card and cost, synergies that a swap would make or break. Swapping happens only here (like the loadout, A21).
- **Learning the rules (A21 observe):** each species has a **rule card** in the journal. Watching it fight (observe mode, or fighting beside it) reveals one rule line per fight seen, up to the full card. A recruit with an unknown card still fights by its rules; you just cannot read them yet. A **synergy is written to the journal the first time it fires**, with the line of real biology. The card is shown before you recruit, so choosing is informed.
- UI motion per AGENTS.md (ease-out, ≤ 250 ms, press 0.97, nothing on keyboard actions, never from scale 0).

## 7. Capacity and behaviour
### 7.1 Capacity points [S unless marked]
Start **3** [A137, A174: 3 shared slots; 3 siblings each cost 1]. Sources of more:
| Source | Points | Check |
|---|---|---|
| Brain `cerebro` level 2 / 3 (A82: levels 1-3, starter 1) | +1 / +1 | pack-roles-2 test 2 |
| Leadership: 10 / 30 / 60 fights won with a member alive | +1 / +1 / +1 | pack-roles-2 test 3 |
| Giants beaten: 3 / 6 (about 11 giants, VISION) | +1 / +1 | pack-roles-2 test 2 |
| **Maximum** | **10** | |

**Member cost:** small social species 1 (Rondo, Zanco, Zancuilla, siblings); large or armoured 2 (Babosa, Brujula, Pataosca); a swarm slot 2; loners and predators 2-3 (Garfio 2, Merodeador 2, Espinodo 2, Cazanoche 3, Cegacima 3). Field cap from capacity: 3→3, 4→4, 5→5, 6-7→6, 8-10→8 (§1, steps past 5 gated).

**Friends outside the pack are free:** a befriended species stays friendly (it does not attack you unprovoked). Its nest helps when you fight within 40 m of it [S] (reinforcements, §8), and new members are recruited from it with a shorter social duel. Only individuals in the pack (field + nest guards) cost points.

### 7.2 Behaviour changes the pack
- **Reputation** = the existing A↔S score (`cp_type_score` [code CREATURE-TYPES.md]: kills and intimidations against befriends and gifts). A hunter (A side, score ≤ −30 [S]) gets predators and fierce species at −1 cost, and their duel is easier. A gentle player (S side, ≥ +30) gets herds and cleaners at −1. Both are viable: the hunter pack hits harder, the gentle one sees more and heals. Nothing is locked; the cost change only tilts.
- **Leadership trust** per member (0-100, starts at the bond's trust): +5 per fight won together, −10 for each packmate lost while it was on the field, −5 when you leave it under 30 % hp in a fight you fled. Below 20 it leaves for its nest (event; it stays a friend). Fights won together also raise capacity (7.1).
- **Temperament:** herd species gain +10 % stamina regeneration with 2+ herd members on the field; loners (Merodeador, Cazanoche) refuse to join a field of 6+ (they stay at the nest). **A predator refuses a pack that holds its prey** (food web from lore: Merodeador eats Ojal, Cegacima eats Zanco and Rondo, Cazanoche eats Merodeador and Rondo). The pack screen warns before the swap.
- **Body:** brain level raises capacity (7.1) and reveals rule cards faster (one more line per observation at level 3). Song and display organs shorten the social duel (befriend-port).

## 8. Bigger fights: swarm members and reinforcements
- **Swarm member:** one combat fighter with a body count k (3-6 [S]). Its hp is a pool. Damage scales with live bodies, and each hit that would kill removes one body. Its footprint is a disc, so it can surround. Godot draws k bodies as a visual-only flock around the fighter's position (C owns the gameplay, A1-style split). It costs one field slot and 2 points.
- **Reinforcements:** in a boss or raid fight within 40 m of a befriended nest, up to **3** of its members join after a delay of 8-12 s [S]. AI only (role rules), no slot, no points, no portraits (a small "+2 from the Rondo nest" tag). They leave when the fight ends. They make friendship outside the pack matter (pillar 1). This is the owner's 2026-11-27 decision (1).
- **Combat cap 16** (player 1 + field 8 + reinforcements 3 + foes 4). Multi-wild fights (several foes in one stage fight) do not exist yet [code stage_world.c:977]. FL3's "3 defenders together" needs them too: whichever lands first builds the joiner rule and the other uses it.

### 8.1 Gates for field 6 and 8 (pack-roles-4)
- **F1 frame:** the AL-5 bench gets a `pack N` spot: player + N members + 4 foes fighting in the dressed valley. High tier on the RTX: avg ≥ 60 fps and p95 ≤ 20 ms (AL-5 targets). Light tier: no worse than its own valley number by more than 2 ms p95 [S]. The owner runs it on the RTX.
- **F2 sim:** 16 fighters, 10 000 ticks: C tick p95 ≤ 1 ms on the dev CPU (`make core-bench`) [S]. Replays bit-identical.
- **R1 tells (automatic):** over a 200-seed bot fight with N members, the active foe's silhouette is ≥ 50 % unoccluded from the game camera on ≥ 90 % of its wind-up frames [S]. If it fails, members' follow band widens before the cap is lowered.
- **R2 readability (owner):** in a fight with N members, pause 4 times; the owner names what the foe is about to do and what 3 named members are doing (from the portraits and bodies) in at least 3 of 4 pauses.

## 9. Which boss forces which roles
Each boss gets a balance test (200 seeds, bot player) **at the field size the player has when it is first met**: a single-role pack wins **≤ 20 %**, the intended mix **≥ 60 %** [S], and the player's own share of damage stays **≥ 30 %** [S] (so the pack never plays the fight alone). The late army's numbers are in §9.1 (player share there ≥ 15 % [S]: you lead an army).
| Boss | Biome | One role alone fails because | Needs |
|---|---|---|---|
| Coloso at the pass (FL6) | prologue | towering: biters do ×0.1 | terrain (pit or rocks); the pack only bites a trapped giant |
| Second giant (lure) | first biome | charges flatten biters | trapper (trip), terrain |
| **Ojal swarm** (A183) | tall-tree forest, dusk | drops from the canopy kill an unwarned pack; hanging Ojal cannot be bitten; on the ground they are armoured unless anchored | **sentinel** (bark listening vs drop: call 1.5 s early), **ranged** (spit breaks the grip; Rondo, Espinodo), **biters** on the anchored feeders |
| **Armoured giant** (giant Brujula) | tidal shelf | bites and spines bounce; autotomy sheds a held limb | **trapper** (pin or flip), **ranged** into joints, **tanks** to hold its sweeps |
| Night stalker (Acechalunas giant) | lava tubes, night | invisible until it strikes | night sentinel, medic for its bleed |
| Poisoner nest (Sosa) | volcano | venom over time beats tanks | medic, ranged |
| Diver (Cegacima, balloon A132) | highlands, sky | snatches a member | snapjaw, ranged, flier (snatch back) |
| Raid on your nest while you are away (A88 (4)) | any | the field pack is with you | nest guards (the reason capacity over the field cap still matters) |

## 9.1 The late-game army (owner 2026-11-27: "take on almost any creature and feel invincible")
**The curve.** Early (field 3) and mid game (field 4-6, 1-3 synergies) still need a plan: the right counter, terrain, the right two roles. The tests above hold there: a single-role pack ≤ 20 %, the intended mix ≥ 60 %. Late game (field 8, capacity 8-10, 4+ synergies, ranked members) turns the table:
| Target (200 seeds, bot player, late army = field 8 covering 5+ roles with 4+ synergies) [S] | Win rate | Time |
|---|---|---|
| any ordinary species, alone or as a nest of 4 | ≥ 98 % | ≤ 20 s |
| giants other than the exceptions | ≥ 90 %, members lost ≤ 1 | 60-120 s (mid-game pack: 4-6 min) |
| Ojal swarm, armoured giant (designed for the mix) | ≥ 85 % | ≤ 3 min |
| the exceptions below | ≤ 30 % by fighting | they are solved another way |

**How the progression gets there (four multipliers, none of them a menu):**
1. **Capacity** 3 → 10 and field 3 → 8 (§1, §7.1).
2. **Synergies** stack across pairs (not the same pair twice): 4-5 active at once late.
3. **Member ranks:** each member gains a rank (1-5) from fights won on the field: 3 / 10 / 25 / 50 wins [S]. Each rank is +10 % to its role's main number, the same step as part levels (A25, +10 % per level [code COMBAT-MOVES §3]). A dead member's ranks are gone (A137), so keeping veterans alive matters.
4. **Members evolve with you:** companions take your new form at each evolution (A146), and befriended species' nests field adults later in the game (larger body rows, the same species). The pack you recruit in biome 6 is stronger than the one in biome 1.

**Feeling overwhelming, not just winning:**
- **Dominance:** a wild creature whose fight power is below a third of your pack's [S] does not fight. Territorial and timid ones flee or submit on sight. Submitting ones can be befriended at once or killed (pillar 1: both stay rewarding). Aggressive ones still charge, and die fast.
- Fights end in seconds: the joint actions (trip line, shield and spear) chain visibly, and the face-off tells stay readable because the R1 gate holds at 8.
- The world reacts: raiders stop raiding your nest once your pack has beaten their nest; herds follow at a distance.

**Bosses against a full army, without damage sponges:**
- **Boss hp never scales with pack size.** A giant has one hp number, tuned so that the mid-game intended mix needs 4-6 minutes.
- Bosses are hard through **mechanics that a mix answers**, not through hp: towering (×0.1 to standing giants), a sweep that knocks a cluster flying (A88), canopy drops, autotomy, a raid on your nest. A full army answers each mechanic at once (trapper trips, sentinel calls, tanks absorb the sweep), so the fight gets **shorter, not longer**.
- **Damage cap per window** is forbidden as a tool (it is a sponge in disguise). Phases may only change **what** the boss does (it climbs, it calls its brood, it flees to its den), never how much hp it has.
- Test (pack-roles-4 and the giants work): time-to-kill falls monotonically with the late army's size from 5 to 8. If adding members ever makes a boss take longer, the boss is wrong.

**Late challenges that stay unbeatable by force (the exceptions):**
| Exception | Why it stays | How it is solved instead |
|---|---|---|
| **The giant worm** (A128) | "you are not supposed to kill it, but you can": a natural barrier | wings, patience, luring it away, befriending a young one; killing it stays possible at ≤ 30 % with a perfect late army, a legend-tier feat |
| **The lasing crystal guardian** (A88 (6), the v1 legendary guardian) and each later legendary organ's guardian (A87) | the legendary organs are the end-of-island rewards | a secret (the unlock chain of A87) weakens or calms it first; force alone fails |
| **The hostile sea** (A132: underwater is more hostile than land; balloon creatures snatching from above) | your army is a land army | a water-adapted body or water species in the pack; the sea is its own late climb |
| **The highest-tier social duel with a giant** (A88 (5)) | befriending a beaten giant needs a big brain, not an army | brain level 3 and the social duel; the army only gets you to it |

The exceptions keep pillar 2 alive at the end of the stage without punishing the army the player built.

## 10. What the C sim needs (do not allocate ids here)
Today (STATUS.md): next C event **39** (34-36 FL2/FL3, 37 face-off, 38 giant); snapshot **17** on main with 18-20 reserved (FL2, face-off, FL6), so this work takes **21 or above**; `CP_STAGE_VERSION` 6 after face-off. Each brief takes the next free id **when it starts** and writes it into STATUS.md.
| Need | Where | Brief |
|---|---|---|
| Role rules layer for companions (role per species row, second role, rule cards as data, 0.5 s re-check) | `stage_world.c` pack fight, `apps/combat_bots.c` (on the faceoff-3 layer), species table | 1 |
| Event: role rule fired (sentinel call, trip, clean) | 1 event id | 1 |
| `CP_PACK_MAX` 3 → **8** as array size, with a runtime `field_cap` (3 at first) so later steps need no layout change | `world.h` CpStagePack, `stage_pack.c` hash/JSON | 2 |
| Capacity points, member cost, trust per member, leadership counters, nest guard roster, swap at the nest | new `stage_pack.c` fields, `CP_STAGE_RECRUIT` (FL7) extended | 2 |
| Events: member left (low trust), refused (prey or loner), capacity up | reuse 33 with new leave codes where possible; 1 id if not | 2 |
| Rally input (one input kind appended) | `CP_STAGE_*` inputs | 2 |
| Synergy table, pair detection, joint actions | stage pack | 3 |
| Event: synergy fired (journal discovery) | 1 id | 3 |
| `CB_MAX_CREATURES` 8 → 16 (combat layout and the pack `threat[]` hash change: hashed only when used, but layout is snapshot) | `combat.h`, every `[CB_MAX_CREATURES]` array | 4 |
| Swarm fighter (body count, pool, scaled damage) | `combat.c` creature field | 4 |
| Multi-wild join and reinforcements from a befriended nest | stage fight | 4 (or FL3, whichever first) |
| Snapshot: one bump per brief that changes layout (2, 3 if fields, 4) | `CP_STAGE_SNAPSHOT_VERSION` | 2-4 |
| Observation world-2: role, current rule, trust, capacity, synergies | observation JSON, Python binding, agentplay | 1-3 |
Rules for all: inert unless enabled (`roles_on`, like `fo_on`), so arena goldens and old worlds keep their hashes; "Golden change" commits for `world-*` hashes.

## 11. Alpha vs after
- **Alpha (AL-3, FL7): nothing new.** 3 shared slots, siblings and grazers on A108 rules, portraits on the right. No roles, no capacity, no Rally.
- **After the alpha, in order:** pack-roles-1 (role rules, still 3 slots) → pack-roles-2 (capacity, field 5, nest guards, behaviour, Rally) → pack-roles-3 (first 3 synergies, rule cards in the journal) → pack-roles-4 (combat cap 16, swarm member, reinforcements, gates for 6 and 8). Bosses (Ojal swarm, armoured giant) come with the giants work (A88) after 4. Each needs the faceoff-3 bot layer merged first.

## 12. Risks
1. **The pack plays the fight for you.** Mitigation: the player's damage share ≥ 30 % in every boss test; step 2 stays a player-skill step with a small field; members join 3.2-5.6 s after the first blow (A108), so you open every fight.
2. **Chaos with 8 + 3 + 4 bodies.** Mitigation: gates F1, R1, R2; members keep role places (ranged 8-16 m, sentinel behind), so the melee ring holds 5-6 at most.
3. **Synergy balance explodes** with 8 pairs on a field of 8. Mitigation: one number per synergy, no stacking of the same synergy, a balance table per pair in pack-roles-3.
4. **Unpredictable rules feel random.** Mitigation: no RNG in rule choice; the predictability test (pack-roles-1: the chosen action equals the card's first matching rule on ≥ 99 % of decision ticks).
5. **Swarm member looks fake** (a pool with drawn bodies). Mitigation: bodies die one by one on screen; lab check before the game.
6. **Id collisions** with FL2/FL3/FL6/face-off. Mitigation: take ids at brief start from STATUS.md; layout of `CpStagePack` sized for 8 once.
7. **Conflict with G30 (Cognition: commands by tiers).** The owner's auto rule supersedes commands in the creature stage. Owner question 7.
8. **Trust loss frustrates.** Mitigation: a member that leaves stays a friend and can be recruited again at its nest.

## 13. Owner questions (recommended default in bold)
1. Capacity: **start 3, +1 brain 2, +1 brain 3, +1 at 10/30/60 shared wins, +1 at 3 and 6 giants, max 10**?
2. Field cap curve: **3 → 5 → 6 → 8, each step past 5 only after the frame and readability gates; 8 is the creature-stage ceiling, more is Band**?
3. Costs: **small social 1, large/armoured 2, swarm 2, loners/predators 2-3, siblings 1**?
4. Calls: **one, Rally; "Hold here" later with Cognition**? Or none at all?
5. Friends outside the pack: **the whole species stays friendly, its nest sends up to 3 reinforcements within 40 m in boss and raid fights**?
6. Reputation tilt: **±1 cost for fierce or gentle species at |A↔S| ≥ 30**?
7. G30 Cognition track: **instead of command tiers, it gives capacity, faster rule cards and the later "Hold here" call**?
8. A predator **refuses** a pack holding its prey (warned at the pack screen), or only loses trust?
9. Synergies: **pairs with one number each, 3 in the first build (shield and spear, trip line, cleaner and host)**?
10. Combat cap: **16 fighters** (player + 8 + 3 + 4 foes)?
11. Late army: **≥ 98 % vs ordinary species, ≥ 90 % vs giants, dominance makes weak species flee or submit on sight; boss hp never scales with pack size**?
12. Exceptions: **the giant worm, the legendary guardians, the hostile sea, and befriending a giant**? Any other creature that must stay unbeatable by force?
13. Member ranks: **1-5 from 3/10/25/50 wins on the field, +10 % each, lost with the member**?
