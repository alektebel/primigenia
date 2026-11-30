# Plan: fights with many fighters, roles that behave, statuses and combos, weaknesses, fliers (Opus, 2026-11-28)

Status: **plan, 2026-11-28. Nothing here is approved to build.** Opus planner. Pillars: **2** (some creatures need a strategy) first, then **1** (befriend or kill), **3** (the pack is yours), **7** (real biology, bent a little). Reads with `docs/plans/pack-roles.md` (role cards, synergies, the late army), `docs/plans/loop-lab.md` §12 (the fight matrix), `docs/plans/world-atlas.md` §4-5 (roster, organs), `docs/plans/faceoff.md` and briefs faceoff-1..4.

Owner asks it answers (2026-11-28): "what about spitters, defenders, throwers, flying ones?", "the possible synergies between our allies, the enemy, etc", "I want to test all the attacks we are planning", "creatures weak to certain attacks: an oil spitting creature should be extremely weak against fire", and "debug every possible combat combination against every possible creature at one time".

Number tags: **[code]** read from main 5947d2d8; **[A..]** an owner decision; **[measured]** run for this plan (scratch program, not committed); **[C]** computed here; **[src]** outside source; **[S]** a starting value, checked by the test named next to it.

## 0. Summary
1. **Many fighters in one fight.** The C fight keeps its one combat world, but it gets a **roster**: up to **4 wild foes** plus the player and up to 3 friends. That is 8 fighters, which is today's `CB_MAX_CREATURES` [code combat.h:33], so the alpha needs no layout growth. Foes of the same **group** (a nest, a raid party, a swarm, a Garfio pair) join by the same delay rule as your friends (A108). More foes wait in a ring and step in when a slot frees. **Attack tokens** keep it readable: at most 2 foes wind up on you at once, at least 0.4 s apart. You stay locked on one foe.
2. **Eight roles, one rule engine for both sides.** Melee, spitter (kiter), thrower, defender, support, trapper, ambusher, flier/diver. Wild creatures and your pack run the **same role cards** (A185's predictable rules), so what you learn watching a wild Babosa guard is what your Babosa does.
3. **Statuses, damage types and combos are one small data table in C** (the A89 effect table made real). 6 statuses exist today; 7 are added. 5 damage types plus electric reserved. **13 combos**, split across ally, enemy and environment. Each has a tell at least 1 s before the payoff and a counter.
4. **Weaknesses come from the body** (A91): the oiled Aceitera burns, Tizón fears cold and Cierzo fears fire, armour dissolves in acid, Globo pops. You read them from the look, the behaviour and the ecosystem, not from a UI table. A spark and one journal line come after the first hit.
5. **Testing everything:** an **attack gallery** in the fight arena (one scenario per attack, about 45 rows, Tab through them), and a headless **combat grid** (`make combat-grid`): 25 attacks × 38 creatures (950 cells), plus about 300 team setups. It writes one heat map and a JSON file, flags every cell that contradicts the weakness table, and any cell opens in the arena. It runs in about 3 min on the 16-core dev CPU.
6. **Alpha:** CR-0 (the gallery with today's moves) and CR-1 (multi-fighter) only. FL3's raider pack needs CR-1. Everything else, including the late army (A186), comes after the alpha.

## 1. Multi-fighter fights in C
### 1.1 What is there today [code]
- `start()` builds a 2-fighter combat world: slot 0 is the player, slot 1 is `w->active` (stage_world.c:1124). Friends join by `pack_join()` into slots 2-4 (team 0), 2.4-4.8 s after the first blow (`CP_PACK_JOIN_BASE` 24 + spread 24 ticks, a hash, no RNG).
- `pack_foe()` picks the wild's target by threat (damage dealt to it, decaying 0.99 per tick) plus nearness, with a 25 % hysteresis.
- The fight ends when `c[1]` dies, the player dies, or the face-off lock stays beyond 24 m for 10 ticks.
- Combat is a flat 40 × 40 m frame re-centred on the fight. Ranged moves are hit-scan along the facing against the **nearest enemy in the ray** (`CB_F_RANGED`), so a body in the line already blocks a shot. `hit_mask` is a `uint8_t` (8 fighters max).
- **Cost [measured]:** `cp_combat_step` alone, face-off on, everyone attacking, 200 seeds × 600 ticks: **0.52 / 0.95 / 1.40 / 1.95 µs per tick for 2 / 4 / 6 / 8 fighters** on the dev CPU. The bots and stage glue are not in that number. CR-1 measures them.

### 1.2 The roster
- New `CpStageFight` (snapshot 22): `multi_on`; `foe[4]` (wild index, -1 empty); `cslot[8]`, the combat slot to entity map that replaces the fixed `entities[]` array; `threat[4][8]` (damage each fighter dealt to each foe); attack tokens (§1.5); a `queue` bitmask of foes waiting in the ring.
- **Slot 1 stays the first foe**, and `w->active` keeps meaning "the first foe" for the observation, rewards and the old code paths. Later foes and friends take slots in **join order**, and the order is decided by tick then slot, so it is deterministic.
- **Slot reuse:** a dead or departed fighter's slot is reused by the next joiner (`cp_combat_reuse(w,id,&spawn)`, stage only). Today a slot stays used and dead forever [code pack_leave].
- `CpStageSpawn.group` (setup; 0 = none): nest defenders (FL2), raid party (FL3), herd (Zanco around calves), swarm (Ojal), pair (Garfio). Later the ecology plan (A198) sets groups for hunts.

### 1.3 Who joins and who leaves
**Wild joins.** At most 4 wild foes are in one fight; the rest wait.
- **Same group** as a foe already fighting, within **25 m** of the player (= `CP_PACK_JOIN_R`, the same reach your friends have). A party that was already moving together (raid, ambush, swarm) joins at tick 0. Otherwise it uses the **A108 delay**, 2.4-4.8 s from the same hash with its own wild index: it "hears the fight", like your friends do.
- **Its own aggression:** a creature that would start a fight with you by today's rules (territorial or aggressive within its trigger range) joins instead of waiting for the first fight to end.
- **Herd defence:** herd members join only when a herd member under 50 % hp, or a calf, is hit within 25 m. Starting value, checked by test MF1-5.
- **Never:** timid species (they flee the fight area), a creature bonded to you, a creature calmed by a song (§3.1).
- **Walk-in:** a joiner outside the 40 m frame walks in by the normal roam loop until `pack_in_arena()` is true (today's friend rule), so nobody pops in.
- **Queue:** a 5th or later foe circles at 12-18 m, facing the fight. It steps in, by queue order, when a slot frees. That fits the fiction (BotW's moblin camps do the same) and the swarm (Ojal wait in the canopy and drop in turn).

**Wild leaves.** Every reason is an event 41 code.
- Hp under its temperament line: timid 50 % (today), territorial 25 % [S], aggressive never by hp.
- **Rout:** when its group has lost half its members, or its leader (the first joiner), each foe left over 60 % hp keeps fighting and the rest flee [S]. One rule, no RNG, so the player learns "kill two and the rest break".
- Frightened (roar) for the status time; it may rejoin after if it is still in the group's range.
- It is beyond 24 m of every opponent for 10 ticks (the face-off lock range).
- Its ward is gone: a defender or support whose ward died walks home.

**Friends** keep A108: they join after the delay and leave under 30 % hp, at 60 m, or when the foe flees. What changes is that each friend picks its target by its role card (§2) instead of always slot 1.

**The fight ends:**
- **death** when the player dies;
- **victory** when no foe is left fighting and at least one was killed or routed (new victory code `rout` beside `kill`);
- **fled** when the player is beyond 24 m of every foe for 10 ticks. Escape is always allowed (A196).

### 1.4 Who engages whom (target choice)
Each fighter's target, every 5 ticks (0.5 s, the pack-roles re-check):
- **score** = threat it took from that fighter + nearness (today's `CP_PACK_FOE_RANGE` term) + **role bias** (§2) − **crowding**. Crowding is −50 % of the score for each other ally already holding a melee token on that target.
- The same **25 % hysteresis** as today.
- Ties break by slot. There is no RNG in the choice.

Role biases:
- the spitter prefers a target that no defender covers;
- the ambusher prefers the most isolated target (the fewest allies within 6 m);
- the flier prefers an isolated target in the open (not under canopy);
- support targets its own side (the lowest hp ratio);
- the defender targets whoever is attacking its ward.

This is `pack_foe()` generalised: with one foe and `multi_on` off, it runs the old code exactly.

### 1.5 Face-off with several foes, kept readable
- **You lock one foe.** The fight starts locked on the first foe.
  - When it dies or routs, the lock moves to the foe that threatens you most (the highest threat it dealt, else the nearest).
  - Manual switch: mouse wheel click, and **soft retarget**: an attack pressed with the heading within 30° of another foe in the strike band hits that one and moves the lock. Q2 asks about the key; Tab is song mode (A192).
  - WASD stays relative to the locked foe (A164).
- **Attack tokens** [S, test MF1-3]. Every fighter that can be attacked has **2 melee tokens and 1 ranged token**. The player has those; a friend has 1 melee and 1 ranged.
  - A fighter must hold a token on its target to start a wind-up; without one it stalks in the circle band (faceoff-3's layer already does that).
  - Tokens are granted on decision ticks in score order and returned 3 ticks after the attacker's recovery, so turns alternate.
  - **Tell spacing:** a second wind-up aimed at the same target cannot start within **4 ticks (0.4 s)** of the first. Human choice reaction time is roughly 0.35-0.5 s for two choices [src: Hick-Hyman law, choice reaction time studies]. So two threats arrive one after the other, never together.
  - A pinned or stunned target has no token limit. That is the point of pinning (§3).
- **Off-lock tells:** C exposes `aim` (the target of the current wind-up) per fighter. Godot shows a rim glow on any foe winding up at you and an edge chevron when it is off screen. **Rule:** every attack aimed at you shows on at least two of three channels: the body on screen, the edge chevron, a sound.

### 1.6 Determinism, cost, cap, ids
- **Order:** every loop runs in slot order; tokens resolve by (score desc, slot asc); each wild fighter's bot has **its own stream** (seed + wild index, as `pack_join` does). Nothing new draws from the world RNG. Save/restore every 50th tick through a 4-foe fight must give equal hashes.
- **Cost:** combat at 8 fighters is 1.95 µs per tick [measured]; with the bots and glue the target is **≤ 50 µs mean and ≤ 200 µs p95 per stage tick at 8 fighters** [S, MF1-6], and ≤ 1 ms p95 at 16 (pack-roles F2). At 10 ticks/s that is under 0.2 % of one 16.7 ms frame [C]. The real cost is Godot drawing 8 animated bodies, which the fight ring already does.
- **Cap near the player:** one fight (the player's) with **≤ 8 fighters** until pack-roles-4 raises `CB_MAX_CREATURES` to 16 (then `hit_mask` becomes `uint16_t`). Within that: foes ≤ 4, friends ≤ 3 (alpha), later ≤ 8 + 3 reinforcements, with foes still ≤ 4 except for bosses' brood. The A198 wild-vs-wild hunts are outside this cap and get their own budget in the ecology plan.
- **Ids (proposed; each brief takes them from STATUS.md when it starts):**

  | Kind | Id | What |
  |---|---|---|
  | Event | 40 `FOE_JOINED` | a wild fighter joins (who, group, reason) |
  | Event | 41 `FOE_LEFT` | died, fled, rout, lost, ward gone |
  | Event | 42 `STATUS` | a status starts (on, by, status, ticks) |
  | Event | 43 `COMBO` | a combo fires (by, on, combo id, amount) |
  | Event | 44 `FLIGHT` | a flier marks, stoops, grabs, drops |
  | Event | 45 `WEAK_SEEN` | the first weak or resist hit per species and type, per lineage (journal) |
  | Snapshot | 22 | CR-1 fight roster |
  | Snapshot | 23 | CR-2 role state |
  | Snapshot | 24 | CR-4 statuses, types, puddles |
  | Snapshot | 25 | CR-7 flight state |

  `CP_STAGE_VERSION` goes to 7 with CR-1, because prologue setups turn `multi_on` on. FL3's reserved event 35 (raid) stays FL3's.

### 1.7 Migration, so goldens move only where intended
- `multi_on` is a setup flag, off by default; everything new is hashed only when set (the `fo_on` and `ally_pass` pattern [code]).
- **Byte-identical:** arena goldens, `combat-*`, the tourney, `world-*`, `make pack-test`, `faceoff-test`, the 26 runnable matrix scenarios with `multi_on` off.
- **Trace-identical:** the same 26 scenarios with `multi_on` on and only one foe. Positions and hp must be equal over 10 000 ticks; only the hash may differ, and only by the roster fields.
- **Intended moves, each in a "Golden change" commit:**
  - the FL2 raider nest world (its 3 defenders now fight together);
  - FL3's raid;
  - the 19 matrix scenarios marked "needs C", which become runnable.

## 2. Roles: one rule engine, both sides
The role cards of pack-roles §4 (an ordered list of 3-5 condition → action rules, the first match wins, re-checked every 5 ticks, no RNG) run for **every** fighter, wild or friend.
- The card picks who, where and which move; the face-off layer still does stalk, wind-up and commit.
- Pack-roles' enum maps over: BITER = melee, TANK = defender, RANGED splits into spitter and thrower, MEDIC and SENTINEL fold into support, TRAPPER stays, CARRIER becomes flier, and ambusher is new.
- A species' card is the same on both teams. A wild Babosa guards its spitter the way your Babosa guards you.

**Melee (biter): Garfio, siblings, Merodeador, Cazanoche, raider scouts**
- Card:
  1. a pinned, tripped or anchored foe → go for it, flank side;
  2. else the leader's lock target, with a token;
  3. else the highest threat.
- Tell: crouch, head drop and the wind-up (faceoff ≥ 0.3 s); raiders sidestep first (faceoff-3).
- Counter: dodge, then punish the recovery; guard; a defender in its path.
- Animation: exists (bite, claw, pounce); add a flank circle-step.

**Spitter / kiter: Vinagrón, Rondo, Espinodo guards, Tizón (cone)**
- Card:
  1. a foe within 6 m → **turn and run** 2-3 s, stop, turn;
  2. else keep 8-16 m and spit (A165's pattern: spit, turn, run, stop, turn, spit);
  3. after 3 kite cycles it is **winded**: it stands 2 s panting [S]. Vinagrón's lore cost is water and energy per spray.
- Tell: rear up with a throat pump (6 ticks); a plant before the turn; a heaving chest when winded.
- Counter:
  - the sprint blitz from the far band (A174);
  - a sideways dodge (the projectile travels);
  - cover blocks the jet;
  - a trapper pin;
  - the winded window;
  - its back is turned while it runs (×1.5 back flank [code CB_FLANK_BACK]).
- Animation: throat pump and spit, turn-and-bolt, pant.

**Thrower: Hondero, later the catapult (A104)**
- Card:
  1. no stone → scoop one (1.2 s, a window);
  2. line of sight → throw from 12-20 m;
  3. no line of sight → step along the rim to a flank, or **lob over** the cover (slower arc, a landing shadow);
  4. a foe within 5 m → a weak slap and back off (its short-range weakness, A199).
- Tell:
  - braced arms wound back (A125), 0.8 s;
  - the stone's **landing shadow** grows on the ground for a lob;
  - the throw posture opens its flank (lore: during the throw the flank counts as the back).
- Counter: cover to cover between throws (2 s reload); dodge on the shadow; a flank strike during the wind-up; a spitter outranges it.
- C: `CpCombatWorld.obst[8]` circles (from the stage trunks and cover already in the setup [code CP_STAGE_MAX_OBSTACLES]) and a line-of-sight ray for ranged and throw moves. With none set, nothing changes.
- Thrown rocks stay in the world (A104).
- Animation: scoop, braced wind-up, release, follow-through.

**Defender (guard): Babosa, Brujula, Espinodo with curl-up, Pataosca**
- Card:
  1. a wind-up aimed at its ward or at itself → step into the line and guard;
  2. else stand on the line between its ward and the nearest threat;
  3. **draw attention:** every 6 s [S] a display. It is a bellow, or for silent bodies a shell rattle; it makes enemy *bots* re-score it +100 % for 3 s (players are not steered: the display is a tell, not a lock);
  4. else bite what is in front.
- Ward: the weakest ally within 12 m, a spitter or support first, else its leader.
- **Blocking is physical:** the hit-scan ray already hits the nearest body [code], so a defender in the line eats the spit.
- Tell: planted stance, raised shell, slow turn (big body, slow lock turn [code CB_FO_TURN_RAD × √(0.6/r)]).
- Counter: flank it (it turns slowly); acid strips its armour (§3); a charge breaks its guard (counter table BREAK [code]); go around it for the ward and make it choose; calm it with a song (§3).
- Animation: brace, shell lift, sideways shuffle (faceoff-4 legs), display.

**Support (medic, sentinel, singer): Zancuilla, Bello pico, Limosilla, Zanco (drum), Rondo (hum)**
- Card:
  1. a bleeding or poisoned ally within 12 m → **clean** (2 s channel, interruptible);
  2. a hidden foe heard → **call** (the sentinel rule from pack-roles);
  3. a fight with 2+ allies → **phrase**: a 3-note song buff, *Harmony* (§3), every 10 s [S];
  4. else stay behind the defender, 8-12 m back, and flee if approached within 4 m.
- **Rally** (the group's leader for wild ones, your key for the pack): every member breaks off and regroups, and a rallied group does not rout for 8 s.
- Tell: song notes are visible and audible (A192 voice); the clean channel is a 2 s still pose with a glow on the patient; the drum shows dust rings.
- Counter: hit it first (it is fragile); any hit breaks the channel; a roar frightens it off its song; ranged.
- Animation: song pose, groom or climb-on (A124), drum.

**Trapper (control): Tejedora, Corona, Ciegotela, Alfombrilla swarm, Brujula's second role**
- Card:
  1. a foe winds up a charge or pounce → trip or **web** it;
  2. a fleeing foe under 30 % → pin it;
  3. else hold near its defender.
- Tejedora also **lays webs** before the fight (environment, §3).
- Tell: Tejedora's abdomen lifts and silk glints for 6 ticks before a web shot; a web strand is visible but low-contrast (it is a trap).
- Counter: dodge the shot; fire burns a web; struggle out (3 dodge presses in 1.5 s halves the pin); it is weak once its reserves are spent (lore: "exhausts its reserves; vulnerable while building").
- Animation: web shot, laying strands, sticky lash.

**Ambusher: Ojal and its swarm, Merodeador, Aguijón, Acechalunas, Arponera**
- Card:
  1. hidden → wait until prey is within the trigger (Ojal: under its branch, 3 m);
  2. **drop or strike** → **pin** (tripod hold, 2-3 s);
  3. **feed** (slurp: anchored, it takes ×1.5, A176);
  4. hurt over 30 % → flee to cover or a trunk.
- Swarm: each Ojal is a fighter. At most 4 are down at once (the foe cap); the rest wait in the canopy and drop in turn. Their tokens ignore the limit on a pinned target: **swarm pin and slurp** (§3).
- Tell:
  - a bark creak, a leaf shower and a growing **drop shadow**, 0.5-0.8 s before the drop [S];
  - for Aguijón, the leaf litter twitches and the tail tip's colour flashes (lore);
  - for Arponera, the neck cocks back.
- Counter:
  - a sentinel call 1.5-3 s earlier;
  - bark listening (sound);
  - step aside from the drop (Ojal lands stranded: lore "while falling every arm is tucked");
  - hit the anchored feeder;
  - spit breaks its grip;
  - grab Aguijón's tail (pin stops the sting).
- Animation: brachiation (exists in the concept demo), drop and tuck, tripod hold, slurp pump.

**Flier / diver: Cegacima, Aceitera, Alula and Alariz (allies), Globo (giant), the Cegacima Madre**
- **Flight in C is one scalar.** `alt` (m) and a flight phase per fighter, inert when 0. The arena stays 2-D. A ground move hits only a target with `alt` ≤ 1.6 m (≤ 2.6 m for a jump attack, A164 jump); ranged moves reach any `alt` ≤ 20 m.
- **Phases** (ticks at 10 Hz) [S, test FL-T]:

  | Phase | Length | What happens | Tell | Ground player |
  |---|---|---|---|---|
  | Circle | any | 12-25 m up, a lazy ring over the fight | shadow ring on the ground | ranged only, or cover |
  | Mark | 15-20 | picks the most isolated target in the open; a cry; the ring tightens | the cry, the tight circle | get under canopy (no stoop through trees: line-of-sight test against trunks) or near a defender |
  | Stoop | 6-8 | a committed dive along a line to where the target is going | wings fold, the shadow converges fast | **dodge sideways**: the line is fixed |
  | Strike | 1 | talons (physical, pierce, bleed); a small target can be **grabbed** (CR-8) | | guard or curl-up absorbs |
  | **Recover** | **12-15** | pulls out low, `alt` 1-1.5 m, slow turn | | **the hit window**: bite, claw, jump-bite; the snapjaw does ×1.5 (A166) and a hit **grounds** it for 2 s |
  | Climb | 30 | rises 0.5 m per tick | | ranged; a thrown stone; a spit |

- **Grab and lift (CR-8):** only targets under the flier's lift weight (A133). The target is pinned and carried up 3 s.
  - It breaks free if the flier takes 2 hits (your pack's ranged, a snatch-back flier from pack-roles), if you struggle (3 dodges in 1.5 s), or on a fall timeout.
  - Fall damage comes from `alt` by A31's rule.
  - Globo lifts slowly (2 s rise) and releases on sudden jerks or noise (lore), so a roar drops you.
- Animation: circle glide, mark cry, fold-and-stoop, pull-out flare, laboured climb, carry pose (the talons or tentacles hold the prey's body), drop. Flight look follows A56/A57.

## 3. Synergies: statuses, damage types, combos
### 3.1 Statuses (13; 6 exist [code CB_ST_*])
| Status | Source | Effect | Ends early | Shown as |
|---|---|---|---|---|
| stun (exists) | charge, pounce | no action | | stars, a limp head |
| bleed (exists) | bite, claws, quills | 0.6 hp/tick | clean (support) | drips |
| slow (exists) | spit, tail | −30 % speed | | heavy steps |
| fear (exists) = **frightened** | roar | flees | rally | ears back, turned body |
| knockdown (exists) | stomp, trip, pit | down 0.6 s | | on its side |
| burn (exists) | flame | 0.5 hp/tick | **wet** puts it out | flames |
| **pinned** | web, sticky lash, tripod hold, grab, pit | cannot move or dodge; attacks at ×0.5; **no token limit on it** | struggle halves it; fire frees a web | silk, arms or tentacles around the body |
| **oiled** (A89 "soaked" renamed so that soaked can mean water) | oil vomit, an oil puddle | −15 % speed, flammable 8 s | water does **not** wash it (oil floats) | oily sheen |
| **poisoned I-III** (A124) | sting, harpoon, Sosa spray | damage over time that ignores armour; a new dose raises the level, max III | clean cures one level; kaolin gut resists | green veins, wobble |
| **corroded** | acid spray, acid glob | armour and guard ×0.5; +40 % physical taken, 10 s | water halves the time | etched, steaming shell |
| **calmed** | a song phrase (Calm), hypnotic display | does not start attacks for 8 s unless hit; its group fights on | any hit | drooped crest, slow blink |
| **wet** | water, spray, rain | puts out burning; cold → frozen 2× faster; electric ×1.5 (later) | dries in 15 s, or by fire | dripping |
| **chilled → frozen** | frost breath, ice spike | chilled −40 % speed; 1.5 s more in the cone → frozen (stunned 1.5 s, A85); big and cold-adapted bodies only chill | fire melts | frost, then ice |

- **Storage:** per-fighter timers `st_t[]` (uint8) and a venom level; hashed only while nonzero (the `burn_t` pattern [code]). Several statuses can be on at once; one move still applies one status (the move table keeps its single `status` field).
- **Area statuses** live in the world as puddles and patches: oil, acid, water, web strands, fire walls. That is a small `CpStagePatch[16]` list (snapshot 24).

### 3.2 Damage types and weaknesses (the owner's second ask)
- **Types:** **physical** (with a **pierce** flag on spines, stings, harpoons, beaks, talons and horns), **acid**, **venom**, **fire**, **cold**, and **electric** (reserved for the storm capacitor, A87, no content now). Each move row gets one type. Today flame = fire, spit = acid (a weak sour spit), and everything else = physical.
- **Per species:** one modifier per type.

  | Modifier | Multiplier |
  |---|---|
  | weak | ×1.5 |
  | **very weak** | ×2 |
  | resist | ×0.5 |
  | immune | ×0, and no status of that type |

  Pierce ignores half of a physical resist from armour or shell. Starting values, checked by test WK.
- **Your own body:** parts move your row. Wool-fat resists cold, heat pads resist fire, armour resists physical but makes you weak to acid, the kaolin gut resists venom. So choosing parts has a cost.
- **Readable without a table:**
  - **look:** an oily sheen, a shell, frost on the fur, a bag of gas;
  - **behaviour:** Aceitera hisses and backs from flame; Lanudo flees fire; Tizón keeps to warm rock;
  - **ecosystem:** charred Aceitera bones near Tizón's ground; Cierzo never hunts in the volcano;
  - **first weak hit:** a distinct spark and sound, and one journal line (event 45);
  - **resist and immune hits:** a dull glance and no flinch.

**Weakness table** (W = weak, VW = very weak, R = resist, I = immune; the why comes from lore or real biology):

| Creature | Weak | Resist / immune | Why (A91) | Readable as | Wins with |
|---|---|---|---|---|---|
| Starter / own species | by parts | by parts | your build | your parts | n/a |
| Rondo | n/a | R acid | sour-spit throat [lore] | drools sour spit | any |
| Zanco | knockdown ×2 time | n/a | stilts on soft ground [lore] | long legs slip in mud | trip, tail strike |
| Espinodo, raiders | W acid | R physical from the front; R bleed | bone plates [lore: "meat alone leaves it soft"]; bone dissolves in acid | pale plates, hunkers facing you | flank, acid |
| Garfio | fear ×2 time | n/a | mobbed by two, it flees [lore] | n/a | a pair, a roar |
| Acechalunas | glare (stun 5 s) | n/a | night eyes [lore] | huge eyes | photophore flash |
| Babosa | W fire | R physical; I bleed | mucus coat; fire burns the foot [lore] | wet sheen, slime trail | fire |
| Brujula | W acid | R physical | calcite ossicles dissolve in acid (echinoderm) | hard star, radial arms | acid, flip |
| Corona | W pierce | n/a | the net tangles on sharp bone [lore] | net fringe | spines, peck |
| Ojal, swarm | W pierce (into pores) | R physical ×0.5 | shell with open pores [lore] | perfect sphere with holes | spines, beak, spit to drop it |
| Merodeador | n/a | n/a | the "fair" ambusher | n/a | sentinel |
| Cazanoche | glare | n/a | dazzled by flashes [lore] | glowing eyes | flash |
| Cegacima | W physical when grounded | n/a | hollow bones [lore: blunt strikes] | thin wings | snapjaw in the recover window |
| Sombra de la Marea | W cold | n/a | needs open water (assumed) | n/a | freeze the surface |
| El Resoplido | n/a | R fire | heat pads [atlas] | steams | n/a |
| Sosa | n/a | I venom; R fire | immune to toxins, heat keratin [lore] | steaming keratin | physical |
| Alula, Alariz | W physical | n/a | pneumatic bones [lore] | light flier | grounded bites |
| **Vinagrón** | **W cold** | I acid | arthropod ectotherm slows in cold; its own acid | desert arthropod, acid smell | frost, the blitz |
| **Hondero** | **W flank** during the throw | n/a | the wind-up opens the flank [lore] | long arms back | cover then flank |
| **Aguijón** | W pin (tail grab) | I venom | its own venom; a held tail can't sting [lore] | flashing tail tip | web, sticky lash |
| **Arponera** | W pierce at the neck while cocking | I venom | soft neck when it cocks [lore] | neck pulls back | sonar, then a spine |
| **Tejedora** | **W fire** (web and body) | web: I physical | silk burns, sun dries it [lore] | silk glint | fire, sun |
| **Aceitera** | **VW fire, always oiled** | R cold, I wet | stomach oil on the plumage (fulmar, A89) | oily sheen, hisses at flame | any fire: it ignites |
| **Tizón** | **VW cold** | I fire | hot chemistry, clogs and dries [lore] | red veins, heat shimmer | frost, ice spike |
| **Cierzo** | **VW fire** | I cold | oily hydrophobic fur [lore] burns; the cryo gland | frost breath, thick fur | fire, flame |
| **Trampero** | W wet (the cone collapses) | R physical while buried | ash cone [lore] | ash pit | water, dig it out |
| Odrero | W pierce (the water sac) | R heat | a heavy sac [lore] | bulging sac | spines |
| Saltarroca | slow on wet rock | R knockdown | plants on slopes [lore] | grips rock | wet ground |
| Lanudo | W fire | I frozen, R cold | wool and fat [lore: heat intolerance] | thick wool | fire |
| Atalaya | knockdown ×2 on slopes | R physical (size) | joint injuries on slopes [lore] | stilt legs | trip on a slope, ledges |
| Tragarenas | W pierce in the open mouth | R all ×0.3 | the mouth is exposed in the strike [lore] | the mouth opens | spine into the mouth (an exception, A128) |
| **Globo** | **VW pierce, W fire** | R physical (blunt) | punctures deflate it [lore]; burning gas | gas bag | spines, sling, fire |
| Coloso (pass) | the pit (pinned and down) | towering ×0.1 to biters while standing | size (A167) | huge | the pit, the rocks |
| Hondero Mayor | W fire | as Hondero | the lit gorge [atlas] | n/a | the oiled gorge |
| Cierzo Blanco | VW fire | I cold | as Cierzo | n/a | flame |
| Cegacima Madre | W pierce | n/a | as Cegacima | n/a | spines in the recover window |
| Tizón Viejo | VW cold | I fire | as Tizón | n/a | frost |
| Gran Sombra | W cold | n/a | freeze the surface [atlas] | n/a | cryo |
| Coloso herd, whale | n/a | n/a | social and befriend-only rows | n/a | n/a |

- Every weakness is **matched by an organ elsewhere on the island**, so it feeds the A195 organ web: Tizón needs Cierzo's cold, Cierzo needs Tizón's fire, armour needs Vinagrón's acid, Globo needs Hondero's sling or spines.
- A must-flee giant's weakness lowers it to hard, never to easy (WK test 3).

### 3.3 Combos (13)
Each combo is a row of `CP_COMBAT_COMBOS[]`: {status on the target, incoming type or status, result, number, event 43}. The same row fires for any team.

| # | Combo | Trigger → result [S] | Kinds | Enabled by (creatures, organs) | Tell | Counter | Pillar |
|---|---|---|---|---|---|---|---|
| 1 | **Ignite** (A89) | oiled + fire → ×2 that hit, burning 6 s; a lit puddle is a fire wall for 8 s | ally, enemy, env (an oiled gorge for Hondero Mayor) | Aceitera, oil gland, Tizón, fire gland, flamethrower (A90) | the sheen first, ≥ 1 s before any flame | water ends the burning; keep off puddles | 2 |
| 2 | **Corrode and crack** | corroded + physical → +40 % and guard ×0.5; "the defender holds while the spitter strips its armour" | ally, enemy (raider defender front, spitter back) | Vinagrón, acid spray, Rondo spit (weak) | steaming, etched shell | kill or blitz the spitter first; water | 2 |
| 3 | **Pin and punish** | pinned → every attacker gets the back flank ×1.5 and no token limit; a thrower's stone always lands | ally (web, then the thrower), enemy | Tejedora, Corona, Ciegotela, sling arm | silk glint before the shot | dodge the shot; struggle; fire | 2, 3 |
| 4 | **Trip line** (pack-roles) | knockdown + bite → ×1.5 back flank for 2 s | ally | trapper + biter | the trip | guard on the ground | 3 |
| 5 | **Shield and spear** (pack-roles) | the defender holds a foe + ranged shots at it → +25 %, and the ranged one is untargetable | ally, enemy (a raider pack) | Babosa or Brujula + Espinodo or Rondo | a defender planted in front | flank the defender; go for the back line | 2, 3 |
| 6 | **Harmony** (A192) | a support's 3-note phrase → allies +15 % damage and +25 % stamina regen for 10 s | ally, enemy (Zanco drum) | vocal organs, Zanco, Rondo hum | notes in the air | interrupt the singer; a roar | 1, 3 |
| 7 | **Rally** | the rally call → no rout for 8 s, all regroup | ally, enemy | your key; the group leader | a call | kill the leader first | 3 |
| 8 | **Douse** | burning + wet → ends at once; water splashes put out fires and fire walls | env | rivers, rain, Odrero's sac | the splash | fight away from water | 2 |
| 9 | **Flash freeze → shatter** (A89) | wet + cold → frozen at once; frozen + a heavy hit (charge, stomp, sling) → ×1.5 and it ends | ally, env | Cierzo, cryo gland, water | frost creeping | fire; stay dry | 2 |
| 10 | **Fire melts ice** (A85) | frozen or frost armour + fire → both cancel | ally, enemy | Tizón versus Cierzo | steam | n/a | 2 |
| 11 | **Lift and drop** | lifted (pinned in the air) + a thrower's stone → always hits; released over 6 m → fall damage | enemy (**Globo lifts while Hondero throws**) | Globo, Hondero; for you, Alula snatch-back | tentacle shadow over you | stay near trees and the defender; a roar drops you; spit the tentacle | 2 |
| 12 | **Swarm pin and slurp** | one Ojal pins + the others drop on the pinned target (no token limit), each slurp ×1.5 | enemy | the Ojal swarm (A183) | the first drop's creak | sentinel; free the pinned packmate (spit breaks the grip) | 2, 3 |
| 13 | **Pit and rocks** (A167) | a giant in the pit → pinned 8 s and towering off (biters at full damage); a rock from the ledge → knockdown and stun 1.5 s | env | the pass, sinkholes, ledges, Atalaya's stomp-dance ledges | the lure: food or provoking | n/a (it is your plan) | 2 |
| also | **Webs catch anyone** | a Tejedora strand → pins whoever walks in (foes too: lure a Garfio through); fire burns the strand | env | Tejedora | glints in low sun | burn it, walk around | 2, 1 |
| also | **Divide by song** | **calm** one member of a group (the defender), fight the rest; a calmed creature can be befriended after (pillar 1) | ally vs enemy | song mode (A192) | its crest droops | its leader rallies it | **1** |
| also | **Venom stack** | poisoned + venom → level +1 (I → III) | ally, enemy | Aguijón, Arponera, venom sting | veins | clean, kaolin gut | 2 |

Numbers: about 10-14 combos was the target, 13 are in the table and three small ones are marked "also". Combos 1-3, 8 and 13 come first (CR-5). Each combo's balance check: the fight with it beats the same fight without it by **+10 to +25 points** (as pack-roles-3: it helps, it does not decide alone).

**How the player sees a combo coming:** every combo has a **setup status that is visible on the body ≥ 1 s before the payoff can land** [S, matrix metric]. You see the sheen before the fire, the steam before the crack, the silk before the stone. A wild support's song and a flier's mark cry are heard before the effect.

## 4. Every attack, and the attack gallery
"In C" means: **yes** = a move row exists [code CP_COMBAT_MOVES]; **part** = a stand-in move exists; **no** = not built.

| Attack | Role | From (creature or organ) | Tell | Counter | Status, type | In C | Brief |
|---|---|---|---|---|---|---|---|
| bite | melee | mouth | head drop 0.3 s | dodge, guard | bleed, phys | yes | n/a |
| claw swipe | melee | claws | arm cock | dodge | bleed, phys | yes | n/a |
| peck | melee | beak | gallop gather | sidestep | phys pierce | yes | CR-4 type |
| pounce | melee | legs | crouch 0.8 s | dodge | stun | yes | n/a |
| charge | melee | horn | lowered head 1 s | sidestep; a defender | stun | yes | n/a |
| tail strike | trapper | tail | hip turn | jump, back off | slow (→ trip) | yes | CR-2 |
| stomp | defender | heavy legs | leg lift 0.7 s | back off | knockdown | yes | n/a |
| roar | support / control | throat | chest swell | ears (later); rally | frightened | yes | n/a |
| guard, curl-up | defender | shell, rock | n/a | flank; corrode | n/a | yes | n/a |
| spit (jet, glob, lob, spray, A69) | spitter | spit gland | throat pump | dodge; cover | slow, acid | yes (jet, glob, lob); spray part | CR-4 |
| quill volley | spitter | quills | quiver | face it head-on | bleed, pierce | yes | n/a |
| spine volley | thrower-like | back spines, Espinodo | shimmer | sidestep; empty sockets | bleed, pierce | yes | n/a |
| flame | spitter | fire gland | glow in the throat | water; sidestep | burn, fire | yes | n/a |
| **flamethrower** (A90) | spitter | fire + oil gland | glow and drip | water; range | burn, ignite | no | CR-5 |
| **oil vomit** (A89) | spitter | stomach oil gland, Aceitera | gag heave | dodge; water won't help | oiled; puddle | no | CR-5 |
| **acid spray** | spitter | Vinagrón | tail raise | dodge; blitz | corroded, acid | part (spray) | CR-4 |
| **hot chemical jet** | spitter | Tizón | brace (recoil) | sidestep (slow jet) | burn, fire | part (flame) | CR-5 |
| **frost breath** (A85) | spitter | cryo (Cierzo, legendary A199) | cold mist | step out of the cone | chilled → frozen | no | CR-5 |
| **ice spike** (A85) | thrower | cryo | crystal grows | dodge | slow, cold | no | CR-5 |
| **sling / throw stone** (A104) | thrower | sling arm, Hondero | braced wind-up 0.8 s; shadow | cover; flank | knockdown, phys | part (lob) | CR-3 |
| **rock drop from a ledge** | env / thrower | anyone on a ledge | dust trickles | step out | knockdown, stun | no | CR-5 |
| **spine ammo throw** (A104) | thrower | porcupine spines | grip and wind-up | dodge | bleed, pierce | no | CR-3 |
| **bio bomb** (A104) | thrower | oil and fire load | lit load | dodge the fire | ignite | no | after CR-5 |
| **web shot** | trapper | Tejedora, silk gland | abdomen lift 0.6 s | dodge; fire | pinned | no | CR-5 |
| **web trap** (strand) | trapper / env | Tejedora | glint | walk round; burn | pinned | no | CR-5 |
| **sticky lash** | trapper | Corona | arm whip | dodge | pinned (short) | part (tail) | CR-5 |
| **silk bind (swarm)** | trapper | Alfombrilla | cloud gathers | area moves | slow → pinned | no | pack-roles-4 |
| **venom sting** (A124) | ambusher | Aguijón, venom sting | litter twitch, tail flash | tail grab; dodge | poisoned I-III | no | CR-4 |
| **venom harpoon** | ambusher | Arponera | neck cock | sonar; dodge | poisoned, pierce | no | CR-6 |
| **drop and tuck** | ambusher | Ojal | creak, shadow | step aside | pinned | no | CR-6 |
| **tripod hold + slurp** | ambusher | Ojal | arms lock | spit; a heavy hit | pinned, bleed | no | CR-6 |
| **swarm pin** | ambusher | Ojal swarm | first drop | sentinel | pinned | no | CR-6 |
| **lee pounce** | ambusher | Merodeador | grass parts | sentinel | stun | part (pounce) | CR-6 |
| **stoop / dive** | flier | Cegacima, Aceitera | mark cry, fold | sidestep | bleed, pierce | no | CR-7 |
| **talon grab and lift** | flier | Cegacima (small prey) | low pass | struggle; snatch-back | pinned, lifted | no | CR-8 |
| **tentacle lift** (A132) | flier giant | Globo | tentacle shadow | trees; a roar; anchor hooves | lifted | no | CR-8 |
| **swallow** (A128) | giant | Tragarenas | ground ripples | tremor feet; leave | instant | no | with the giants |
| **breach** | giant | Tragarenas | ripples converge | run across the ripple | knockdown | no | with the giants |
| **tremor drum** | support | Zanco | dust rings | n/a (a buff, a warning) | Harmony for its herd | no | CR-3 |
| **stomp-dance** | giant | Atalaya | rhythmic stamps | leave the ledge | rocks fall | no | with the giants |
| **song phrases** (Harmony, Calm, Rally, Low Song) | support | voice organs (A192) | visible notes | interrupt; a roar | calmed, buff | part (song in LL-1) | CR-3 |
| **hum** | support | Rondo | throat vibrates | n/a | warns | no | CR-3 |
| **display / taunt** | defender | crest, shell | bellow or rattle | n/a | re-score | no | CR-2 |
| **mucus coat, autotomy** | defender | Babosa, Brujula | n/a | fire; acid | n/a | no | CR-4 |
| **rolling ram** (A90) | melee | segmented armour | curl | sidestep | knockdown | no | after CR-5 |
| **siphon jet** (A90) | movement | siphon | n/a | n/a | n/a | no | water work |
| legendary: lasing beam, storm shock, rocket hop, hypnotic display | signature | A87 organs | per organ | per organ | fire, electric, calmed | no | the legendary briefs |

**The attack gallery** (fight-arena matrix mode, ids `ag_<attack>`; CR-0 builds it):
- one card per row above, in the table's order; **Tab / Shift+Tab** moves through them (loop-lab §12.6);
- each card has two runs:
  - **(a) vs a dummy:** the attacker uses the attack on a standing dummy; the owner judges the tell, the hit and the status;
  - **(b) vs a real foe:** a foe that has the attack's counter, so the counter is tested too (sling vs a player near cover; web vs a Garfio charge);
- **W** watches it, **P** plays it: you get the move in slot 1 through the debug loadout;
- an attack not built yet runs its **stand-in** (the move named under "part"), marked **STAND-IN** on the card. With no stand-in, the card shows the planned tell, status and counter as text and is marked **NOT BUILT**. It switches to the real move when that brief merges;
- labels go to `labels.json` like every matrix scenario (looks, feels, the tell read in time, yes or no).

## 5. Fight matrix additions and the combat grid
### 5.1 New axes for the pairwise matrix (loop-lab §12.1)
| New axis | Values |
|---|---|
| Role mix | single role; melee + spitter; defender + spitter; with support; with trapper; with ambusher |
| Synergy | absent; present (the same scenario run twice, combo rows off or on) |
| Flier | none; a foe flier; an ally flier |
| Damage match | neutral; the attacker hits a weakness; the attacker hits a resistance |

`cover.py` adds them, with these rules: a flier only outdoors; "synergy present" only when the role mix can fire one. The set grows from 45 to about 70 scenarios [C: the greedy pairwise bound with two more 6-value axes].

### 5.2 New pre-pass metrics (apps/fight_matrix.c)
| Metric | What it measures | Check [S] |
|---|---|---|
| **synergy fired** | combos per run; % of runs with ≥ 1; time to the first; combo share of damage | runs with a combo ≥ 60 % where "present" |
| **synergy lift** | win % present − absent | +10 to +25 |
| **combo tell** | setup status visible ≥ 1 s before the payoff | ≥ 90 % of fires |
| **pile-on** | wind-ups aimed at the player at once | ≤ 2 on ≥ 99 % of ticks |
| **tell spacing** | start-to-start gap between wind-ups on the player | ≥ 0.4 s |
| **off-lock tells** | % with the chevron or the body visible | 100 % |
| **flier window** | recover ticks per dive; % of dives the decent bot punishes | decent punishes ≥ 50 %; the skilled bot dodges ≥ 90 % of stoops |
| **role match** | every fighter's action equals its card's first match | ≥ 99 % |
| **player share** | the player's share of damage | ≥ 30 % (pack-roles) |
| **weakness lift** | the right type vs the wrong one (§5.3) | win +30 points or more, and time-to-kill ×0.6 or less |

### 5.3 The combat grid (`make combat-grid`, the owner's "everything against everything")
- **Rows:** the attacks of §4 that hit something, about 25: bite, claw, peck, pounce, charge, tail strike, stomp, roar, spit jet, spit glob, quill volley, spine volley, flame, flamethrower, oil vomit, acid spray, frost breath, ice spike, sling, web shot, venom sting, harpoon, stoop, tentacle lift, swarm pin.
- **Columns:** the 38 creatures of §3.2, sim, lore, atlas and giants. The Coloso herd and the whale are social rows, run only in the song pre-pass.
- **A cell** = one attacker body with only that attack, plus dodge and guard, vs that creature with its own card. It runs 2 bots (decent, skilled) × 20 seeds, and records time-to-kill, the damage multiplier seen (the real per-hit ratio against neutral), win % and the statuses landed.
- **Team setups:** a pairwise set of about 300 (role mix × size × synergy × flier × damage match) from `cover.py`.
- **Flags, per cell:**
  - **contradiction:** a weak cell is not at least 1.4× faster than neutral; a resist or immune cell is faster than neutral; an immune cell lands its status;
  - **dead cell:** no contact in 20 s;
  - **one-hit:** under 3 s.
- **Stand-ins:** a missing creature runs a profile with its **planned values** (body size, hp tier, card, type row from §3.2), marked `si_` in the JSON and hatched in the image. A missing attack runs its stand-in move with the planned type. Each switches to the real one when built: the row in `data/combat-grid/creatures.json` points at a species row, and that is the only change.
- **Output:**
  - `docs/evidence/combat-grid/grid.json`: every cell and setup;
  - `grid.jpg`: one heat map, colour = time-to-kill relative to the column's neutral, a ring on flagged cells, hatching on stand-ins, drawn with PIL (installed; matplotlib is not);
  - `grid.md`: the flagged list.
- **Play any cell:** the fight arena's matrix mode gets a grid view. Click a cell, or Tab through cells, to load that attacker vs that creature at the same seed. N writes a note with the cell id.
- **Runtime [C]:** today's pre-pass runs 4 160 fights in 65 s single thread, about 16 ms per fight [code prepass notes].
  - Grid: 950 cells × 40 runs = 38 000 fights, about 10 min single thread.
  - Teams: 300 × 4 bots × 40 seeds = 48 000 fights, about 13 min.
  - Total about 23 min on one core. With a fork per column on the dev CPU's 16 cores, **about 2-3 min**. Results are merged in column order, so the JSON is identical across runs (test CG-2).
- `make combat-grid-test` runs 3 columns and checks that two runs give the same bytes.

## 6. Build order (briefs CR-0..9)
Agent-days are rough, for a Sonnet 5.5 or Codex builder. "C" marks critical code (Sonnet 5.5 or Codex only). Each brief adds its rows to the gallery and the grid, and moves its `si_` scenarios to real ones.

| Brief | What | Days | Tracker test | Numbers that prove it | When |
|---|---|---|---|---|---|
| **CR-0** | The attack gallery with today's moves, and stand-in cards for the rest; grid view and `make combat-grid` on today's species and stand-ins (no new rules) | 2.5 | **AG1:** Tab through every card; each built attack shows its tell and status | grid runs in ≤ 5 min; zero dead cells among built attacks; same bytes twice | **may start before the alpha** (tools only) |
| **CR-1** (C) | Multi-fighter roster, group join, queue, rout, tokens, lock switch, slot reuse, events 40-41, snapshot 22, version 7; Godot off-lock tells | 5 (C 3.5, Godot 1.5) | **MF1:** the FL2 raider nest, its 3 defenders fight you and your siblings together; you always see who winds up | goldens identical except the intended ones; pile-on ≤ 2 on 99 % of ticks; spacing ≥ 0.4 s; stage tick ≤ 50 µs mean at 8; the 19 "needs C" scenarios run; FL3's band (3 defenders 50-75 %) | **before the alpha** (FL3 needs it) |
| **CR-2** (C) | Role engine for every fighter (pack-roles-1 widened to wild): melee, defender (guard, display, block), spitter-kiter (A165 cycle, winded); snapshot 23 | 4 | **RL1:** a wild Babosa guards a wild Rondo spitter; the Vinagrón stand-in kites, then is winded and you blitz it | role match ≥ 99 %; spitter gap 8-16 m on ≥ 70 % of ticks; a blitz in the winded window wins ≥ 30 points over a chase | after the alpha; replaces pack-roles-1 |
| **CR-3** (C) | Thrower with cover and line of sight (obstacles in combat), support (clean, call, Harmony, Rally), trapper's trip | 4 | **RL2:** Hondero stand-in on a rim, you close cover to cover; a wild Zanco drum buffs its herd | with cover, hits taken −40 %; any hit interrupts a clean; Harmony +15 % shows in damage | after CR-2 |
| **CR-4** (C) | Statuses (7 new), damage types, species type rows, puddle list, events 42 and 45, snapshot 24; new moves acid spray and venom sting | 4.5 | **WK1:** Brujula vs acid then vs bite; first weak hit spark and journal line | grid: zero contradictions on built rows; weak ×1.5 ±5 %; venom stacks to III; immune lands no status | after CR-2 |
| **CR-5** (C) | Combos table and the first five: ignite, corrode-crack, pin-punish, douse, pit and rocks; moves oil vomit, flamethrower, web shot and strand, frost breath, ice spike, ledge rock; event 43 | 5 | **SY1:** oil then fire on an Aceitera stand-in; a web pin then a thrown stone; a Coloso in the pit | lift +10 to +25 per combo; combo tell ≥ 1 s on ≥ 90 %; friendly fire only from area patches | after CR-4 |
| **CR-6** (C) | Ambusher: hide, drop, tripod pin, slurp, flee; the Ojal swarm (queue in the canopy, pin and slurp); harpoon | 3.5 | **AM1:** walk under a branch with a sentinel and without; free a pinned sibling with spit | warned vs unwarned win +30 points or more; drop tell ≥ 0.5 s; spit breaks the grip within 1 tick | after CR-5; needs the Ojal species row (AT queue) |
| **CR-7** (C + Godot) | Flier: `alt`, phases, the recover window, canopy line of sight, the grounded status; Cegacima stand-in; snapshot 25, event 44 | 5 | **FL-T1:** a Cegacima stoops on you in the open; dodge it, bite it in the pull-out; hide under trees | decent punishes ≥ 50 % of dives; skilled dodges ≥ 90 %; zero stoops through canopy | after CR-6 |
| **CR-8** (C) | Grab and lift by weight (Globo, small-prey Cegacima), struggle, snatch-back, fall damage; lift-and-drop with Hondero | 3 | **FL-T2:** Globo lifts a sibling; you shoot the tentacle; a roar drops you | escape by struggle ≥ 70 % for the decent bot; no lift over the weight limit | after CR-7 |
| **CR-9** | Balance pass on the matrix and grid, owner labels, regression promotion | 2 | **MX2:** the owner labels 20 scenarios and 20 grid cells | felt = intended on ≥ 70 % | after CR-8 |

**Total about 38 agent-days.** Before the alpha: **CR-0 (2.5) and CR-1 (5)**. After the alpha, CR-2..9 in order. They interleave with pack-roles-2..4, which reuse CR-1's roster and CR-2's engine. The late-game army (A186, pack-roles-4: 16 fighters) comes after CR-5.

## 7. Risks
1. **A pile of foes is unreadable.** Mitigated by the tokens, the tell spacing, the off-lock chevrons, the pile-on metric, and the owner's R2 pause check (pack-roles).
2. **Combos explode the balance.** One number per combo, no same-combo stacking, and the +10 to +25 lift band.
3. **Weaknesses turn into rock-paper-scissors.** Neutral attacks always work; weak is ×1.5 (×2 for the three iconic cases); a giant only drops one tier.
4. **Friendly fire frustrates.** Only area patches (fire wall, oil, web, frost cone) hit allies, and each has a visible patch; direct moves never hit allies (`ally_pass` [code]).
5. **Fliers are untouchable.** The recover window is fixed per dive, there are no stoops through canopy, and every ground body can jump-bite.
6. **Id collisions.** Ids are proposed here and taken at brief start.

## 8. Owner questions (recommended default in bold)
1. **Up to 4 foes in one fight, more wait in a ring and step in; at most 2 wind up on you at once, 0.4 s apart?**
2. Lock switch: **mouse wheel click, auto-switch when the foe dies, and soft retarget by direction** (Tab stays song mode)?
3. Weakness numbers: **weak ×1.5, very weak ×2 (Aceitera, Tizón, Cierzo, Globo), resist ×0.5, immune 0; a spark and one journal line after the first hit, no table on screen**?
4. Can fliers grab the player? **Globo yes (by weight, a roar or struggle frees you, fall damage); Cegacima only small prey and small pack members.**
5. Friendly fire: **only from area patches (fire wall, oil, web, frost cone); direct attacks never hit allies**?
6. Rout: **kill half a group or its leader and the healthy ones fight on, the rest flee**?
7. Calming a foe with a song in the middle of a fight (**Divide by song**): **allowed; the calmed one leaves the fight for 8 s and can be befriended after**?
8. Electric damage: **reserved for the storm capacitor, no content now**?
9. Defender's display: **steers wild bots and your pack only, never the player's controls**?
10. `oiled` replaces A89's "soaked", and **soaked/wet now means water**?
