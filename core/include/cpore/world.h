/* P4 world foundation. CpWorld is reserved by the cell stage in cpore.h. */
#ifndef CPORE_WORLD_H
#define CPORE_WORLD_H
#include "cpore/combat.h"
#include "cpore/ledger.h"
#include "cpore/creature_types.h"
#define CP_STAGE_HASH_VERSION 6   /* the engine version the state hash and the field seal mix in: it moves only when old worlds replay differently (CR-1 keeps one-foe worlds byte-identical) */
#define CP_STAGE_VERSION 11  /* 11: review-rules (the prologue's opening, song, herd and early deaths, and the stamina a tired fighter recovers to) and A257 valley-terrain (the greybox field has new heights, a stream and authored nest places); 10: A251 Espinodo gaits and smaller Starter E; 9: pointer-1 (A232 pointer mode: setup.pointer, free movement in a fight, kept target and auto-bite, heavy bite; every later pointer field reserved; snapshot 25); 8: merge of main (6) and first-loop-5 (7); 7: CR-1 multi-fighter fights (snapshot 22, setup.multi); 6: 6: faceoff-2 (face-off fight rules: lock-on facing, strafe/hold heading, committed attacks, 24 m lock range, re-centred frame; fo_on in every stage fighter); 5: faceoff-1 (one game speed multiplier jog_k 2.16, run is the default gait, Shift sprints, Alt walks); 4: island-realism M3 (static trunks are circle obstacles; the field may carry cover and trunks) */
/* Roster v9 (T9, docs/plans/creature-loop.md): 32 wild slots. The island setup fills at most CP_STAGE_ROSTER_CAP of them; the rest are
 * reserved so evolving always finds a free slot for the cousin and the nest family uses C slots (FL7/AL-3).
 * It is a budget, not fixed indices (cp_stage_evolve and the debug spawn take the next free index, setup.n):
 *   ROSTER_CAP (24)   slots the island setup may fill (radial animals, night and slug species)
 *   RESERVE_COUSIN 4  kept free for cousins, one per evolve (the 3 evolves of a chain leave 3 cousins)
 *   RESERVE_FAMILY 4  kept for the nest family, reused for the new body on evolution */
/* Lifetime DNA the first growth at a family nest needs. A242.11 (2026-12-19): 60, was 100; starting value, checked by the DNA-at-each-task eval (A241.3). The one home of the number: the state JSON exports it as social.first_growth_dna. */
#define CP_STAGE_FIRST_GROWTH_DNA 60
#define CP_STAGE_MAX_WILD 32
#define CP_STAGE_RESERVE_COUSIN 4
#define CP_STAGE_RESERVE_FAMILY 4
#define CP_STAGE_ROSTER_CAP (CP_STAGE_MAX_WILD-CP_STAGE_RESERVE_COUSIN-CP_STAGE_RESERVE_FAMILY)
#define CP_STAGE_COUSIN_MAX_DIST 40.f /* a cousin spawns at most this far (m) from the nest */
#define CP_STAGE_MAX_OBSTACLES 1024
#define CP_STAGE_DAY_TICKS 12000
#define CP_STAGE_DT .1f
#define CP_STAGE_GRACE_TICKS 600 /* 60 seconds at 10 Hz */
#define CP_STAGE_WAKE_RADIUS 6.f
#define CP_STAGE_WAKE_TICKS 150 /* 15 seconds since the last approach */
#define CP_STAGE_SNAPSHOT_VERSION 27   /* 27: review-rules: CpStageNest singer, misses, phrase, arrive_t and a call of up to six notes (hashed only while one is set); 26: ALPHA-5 (A243.2): CpStageWorld.heal_t, the player's health-return clock (hashed only while not 0); 25: pointer-1 (A232): setup.pointer, CpStagePointer (kept target, dash, per-foe chase/give-up/wedge/open/reposition clocks, per-friend rest), CpCombatCreature pt_on/pt_lvl/pt_mlvl, verb 25 and events 42/43 reserved; 24: merge of 22 (CR-1 fight roster: CpStageFight, setup.multi and group, combat tokens; raid nests) and 23 (species-id: tested/liked are per-species bytes, 12 species, no 64-bit shift); neither 22 nor 23 was released alone; 21: FL2 nests, FL7 family, loop-lab song; 19: face-off (CpStageBot sidestep_first, stalk_t, stalk_sw, stalk_dir, fo_atk, side_st, side_t from faceoff-3; CpCombatCreature fo_on, lock, fo_mode, hurt_t, back_t, ret_t, lost_t, circle_gap, lunge); 18: FL2/FL7 unreleased; 20: reserved FL6; 17: pack (A108, friends as companions and fighters); 3: player loadout (A21); 4: social layer (C2); 5: lineage ledger and ancestry; 6: discovery, nest shop and eggs; 7: secrets (shards, cave chamber, day/night) and 6 species; 8: run and fixed-point fall state; 9: + recipes, calcium, mineral, stones (C2 moves/recipes); 10: digging (holes, fossil beds) and the fire gland (first-quest); 11: 8 species (brujula, corona), Garfio grace and Acechalunas wake clocks (species-v8); 12: roster v9, 32 wild slots and 12 species capacity (8 defined, 4 reserved for the food web and flying species, A59); 13: A59 slope grip traits and wildlife fall state; 15: A72/A74 context attacks (variant, momentum, knockback, projectiles, hold); 16: jump (jumping flag, landing cooldown; feat/jump, was 14) */
/* A31 fall damage: 10 HP per metre beyond the safe drop, capped at 60 % of max HP unless the fall is free (air above 2x the safe drop). */
#define CP_FALL_CAP_PERMILLE 600
#define CP_FALL_FREE_X 2
#define CP_JUMP_STAMINA_PCT 6      /* % of max stamina per jump (starting value; play test checks it) */
#define CP_JUMP_COOLDOWN_TICKS 3   /* 0.3 s after landing */
#define CP_STAGE_MAX_PATH 64      /* waypoints kept by the planner (docs/godot/NAV.md) */
#define CP_STAGE_MAX_EVENTS 64    /* event ring since the last observe */

enum { CP_STAGE_ANALYTIC, CP_STAGE_FLAT, CP_STAGE_FIELD }; /* FIELD: the generated island, needs cp_stage_attach_field() before reset */
enum { CP_STAGE_TIMID, CP_STAGE_TERRITORIAL, CP_STAGE_AGGRESSIVE };
enum { CP_STAGE_CONTINUE, CP_STAGE_WAIT, CP_STAGE_GO, CP_STAGE_HEADING,
       CP_STAGE_APPROACH, CP_STAGE_ATTACK, CP_STAGE_FLEE, CP_STAGE_GO_NEST,
       CP_STAGE_GUARD, CP_STAGE_DODGE,
       CP_STAGE_LOADOUT,     /* target = slot 1..4, move = move id or -1 to empty the slot; instant, not a standing order */
       /* C2 social verbs (docs/P4.md section 2.1, G75). BEFRIEND: target + move = skill (CP_SOC_*); GIFT: target + move = item
        * (CP_ITEM_*); OBSERVE and INTIMIDATE: target. All are standing orders: the player walks into range, performs it, and the
        * order ends. Any other order cancels it. */
       CP_STAGE_BEFRIEND, CP_STAGE_GIFT, CP_STAGE_OBSERVE, CP_STAGE_INTIMIDATE,
       CP_STAGE_EAT, CP_STAGE_INSPECT, CP_STAGE_BUY_PART, CP_STAGE_BUY_LEVEL, CP_STAGE_BUY_TIER,
       CP_STAGE_DIG,
       CP_STAGE_QUEST, CP_STAGE_RECRUIT,
       CP_STAGE_NOTE,
       CP_STAGE_LOCK,
       CP_STAGE_DASH };   /* A232 verb 25 (pointer-2): the dash of the pointer fight, instant: hx hz = world heading, dir = charge level 0..6; needs setup.pointer and a fight, else CP_STAGE_ERR_DASH_RESERVED */   /* CR-1: target = a wild id in the roster of a multi-fighter fight, or 0 = the next foe; the player's lock moves there (instant, never replaces the order) */   /* NOTE (loop lab, A192): move 0..8 = a lane and dir = the millisecond inside the tick (0..99), move -1 = song mode (dir 1 on, 0 off), move -2 = song help (dir 0..2); instant, never replaces the current order (stage_song.c) */   /* QUEST: target = task step, move = DNA; instant, once per step (stage_dig.c); a logged input so replays agree */   /* DIG: no target; digs where the player stands (anywhere dry; harder ground takes longer, A54), takes CP_DIG_TICKS standing still, costs stamina (first-quest, stage_dig.c) */   /* EAT: target = a carcass; bites every 10 ticks until it is gone, the player is full, or another order cancels it */
#define CP_STAGE_NEST_RADIUS 12.f   /* metres from the nest within which the loadout can be changed (tunable) */
/* Stage order codes added by A21 (-1..-6 are older): the loadout and move errors share the combat numbers. */
enum { CP_STAGE_ERR_ON_COOLDOWN=-8, CP_STAGE_ERR_NOT_EQUIPPED=-9, CP_STAGE_ERR_BAD_SLOT=-10,
       CP_STAGE_ERR_NOT_KNOWN=-11, CP_STAGE_ERR_UNKNOWN_MOVE=-12, CP_STAGE_ERR_NOT_AT_NEST=-13, CP_STAGE_ERR_IN_FIGHT=-14,
       /* C2 social errors */
       CP_STAGE_ERR_REFUSES=-15,      /* hostile, aggressive and not calmed, or mood <= -20: the creature ignores social play */
       CP_STAGE_ERR_NO_ITEM=-16,      /* gift: none of that item carried */
       CP_STAGE_ERR_BAD_SKILL=-17,    /* unknown skill or item name/id */
       CP_STAGE_ERR_STAGGERED=-18,    /* a rival heckled you: social actions are blocked for a few ticks */
       CP_STAGE_ERR_NO_STAMINA=-19,   /* not enough stamina for the skill */
       CP_STAGE_ERR_BUSY=-20,
       CP_STAGE_ERR_DIET=-21,         /* eat: this body cannot digest that (a herbivore and meat) */
       CP_STAGE_ERR_FULL=-22,
       CP_STAGE_ERR_NEEDS_EVOLVE=-23, /* nest apply: the change alters parts, levels or tiers; it needs Evolve */
       CP_STAGE_ERR_NO_DNA=-24,
       CP_STAGE_ERR_HARD_GROUND=-27,  /* dig: water or outside the island (any dry ground can be dug, A54) */
       CP_STAGE_ERR_ALREADY_DUG=-28, CP_STAGE_ERR_PACK_FULL=-29,
       CP_STAGE_ERR_DASH_RESERVED=-30 };  /* dig: there is a hole here already */    /* nest evolve: the DNA balance does not cover the purchases */      /* eat: the food meter is full */
enum { CP_DIET_HERBIVORE, CP_DIET_CARNIVORE, CP_DIET_OMNIVORE };
#define CP_SOC_CARCASS_BITES 4    /* bites in a carcass */
#define CP_SOC_BITE_TICKS 5      /* ticks per bite */
/* A243.2 (starting values, checked by the owner's play; 10 ticks = 1 s): out of a fight, health returns. */
#define CP_HEAL_CALM_TICKS 100      /* no foe engaged for 10 s */
#define CP_HEAL_PERIOD_TICKS 10     /* then 1 hp per second */
#define CP_HEAL_CAP 0.6f            /* up to 60 % of the maximum (eating can go to 100 %) */
#define CP_SOC_BITE_HEAL 4.f        /* A243.2 starting value: hp per bite of meat (a bite is 12 food); a full carcass heals 4 x CP_SOC_CARCASS_BITES */
#define CP_SOC_BITE_FOOD 12       /* food per bite of meat */
#define CP_SOC_FOOD_MAX 100
#define CP_SOC_FOOD_START 70
#define CP_SOC_FOOD_DECAY 60      /* ticks per food point lost */       /* a social action is already under way / on cooldown (intimidate) */
enum { CP_SOC_SING, CP_SOC_DANCE, CP_SOC_CHARM, CP_SOC_POSE, CP_SOC_COUNT };
enum { CP_ITEM_PLANT, CP_ITEM_FRUIT, CP_ITEM_MEAT, CP_ITEM_BONE, CP_ITEM_COUNT };
enum { CP_REL_STRANGER, CP_REL_NEUTRAL, CP_REL_TRUSTED, CP_REL_ALLY };
enum { CP_RES_OPEN, CP_RES_ALLY, CP_RES_HUNTED };
/* Where a DNA award came from (the move field of a DNA event). */
enum { CP_DNA_KILL, CP_DNA_BOND, CP_DNA_ALLY, CP_DNA_DOMINATE, CP_DNA_CARCASS, CP_DNA_EXPLORE, CP_DNA_SEEN, CP_DNA_DUPLICATE, CP_DNA_FOSSIL, CP_DNA_OLD_CARCASS, CP_DNA_SHARD, CP_DNA_TASK, CP_DNA_SOURCES };
#define CP_SOC_BOND_TRUST 60      /* trust at which a creature bonds (Q-3) */
#define CP_SOC_BEAT 12            /* ticks between beats */
#define CP_SOC_WINDOW 2           /* rhythm window, +- ticks */
#define CP_SOC_OBSERVE_TICKS 50   /* ticks of unseen watching per revealed clue */
#define CP_SOC_OBSERVE_RANGE 40.f
#define CP_SOC_SPECIES 12     /* capacity; defined: Rondo, Zanco, Espinodo, Garfio, Acechalunas, Babosa, Brujula, Corona. 8..11 are reserved (T11 food web, A59 flying) */
#define CP_STAGE_SPECIES_COUNT 12   /* table capacity */
#define CP_STAGE_SPECIES_DEFINED 8  /* species 0..7 exist; spawning or listing 8..11 is refused until their rows are written */
#define CP_SOC_CHAIN_ITEMS 3
#define CP_SOC_EXPLORE_MAX 40
enum { CP_STAGE_NONE, CP_STAGE_VICTORY, CP_STAGE_DEATH, CP_STAGE_FLED };
typedef struct { float x,z,r; int32_t type; } CpStageObstacle;
/* A257 / A167 beat 4, the part the alpha needs: the giant in the only pass is an obstacle of this type (no entity: nothing can target, bite or hurt it, and it hurts
 * nobody). It is solid (r), and it shoves whatever comes near back towards the nest: giant_step in stage_world.c. No state of its own, so no snapshot or layout change.
 * STARTING VALUES, tests/test_giant.c. */
#define CP_OBSTACLE_GIANT 38
#define CP_GIANT_REACH_M 7.f      /* less than this far in front of it (towards the nest) and it throws you back */
#define CP_GIANT_GUARD_M 14.f     /* ... inside this circle: the pass is 16 m wide and it stands 5 m off the middle */
#define CP_GIANT_WALL_M 24.f      /* out to here nobody gets past beside it, though it throws nobody: the pass has a pocket on its west side, its foot at 22.8 m from the giant (soak 4: one walked round) */
#define CP_GIANT_FRONT_M 1.f      /* between two throws nobody gets farther than this in front of its middle */
#define CP_GIANT_PERIOD_T 20      /* a throw every 2 s */
#define CP_GIANT_SHOVE_T 5        /* ticks one throw lasts */
#define CP_GIANT_SHOVE_M 2.f      /* metres a tick */
#define CP_GIANT_SWAT_M 1.f       /* metres a tick, of a body it meets in the air (starting value, above a sprinting jump's .9; tests/test_giant.c) */
/* Daily rhythm (W8): nocturnal species are hidden (asleep, not perceivable, not targetable) while the day is bright and
 * wake at dusk; crepuscular ones keep out of the noon light (they hunker down: no roaming) and move at dawn, dusk and night. */
enum { CP_ACT_DIURNAL, CP_ACT_NOCTURNAL, CP_ACT_CREPUSCULAR };
typedef struct {
    const char *name;
    float speed,sight,roam,hostile;
    int32_t temperament;
    CpCombatProfile profile;
    int32_t activity;   /* CP_ACT_*; 0 for the four daytime species */
} CpStageSpecies;
extern const CpStageSpecies CP_STAGE_SPECIES[CP_STAGE_SPECIES_COUNT];
/* The lasting species key (A208) is the lore slug (lore/creatures/<slug>.json `id`). The C index is only a table position: it may be
 * widened, never reordered (append-only, like parts in LINEAGE.md). NULL / -1 for an index with no row yet. */
const char *cp_stage_species_slug(int species);
int cp_stage_species_by_slug(const char *slug);
/* Stage locomotion (PLAN-feel, version 2; speed by body size A39). jog = sqrt(Fr_walk g h)*jog_k, run/sprint = sqrt(sprint_k g h)*jog_k
 * (sprint_k is the run Froude number, 2.2 since A54: starter B runs about 3.2 m/s), wild = the same times wild_k; h = 0.56 * body radius. See stage_world.c. */
/* The one game speed multiplier M (motion.jog_k, A164): every gait, wild and pack speed and the authored speeds of star/slug/radial pass through it.
 * The real starters (b_runner, e_first; C profile radius 64 cm, hip 0.358 m): walk 2.0, run 6.0, sprint 9.0 m/s (owner, 2026-11-26). accel, brake and grip default to their old value x M (about 0.9 s to full speed). */
#define CP_STAGE_GAME_K 2.16f
#define CP_STAGE_SPRINT_K 1.5f   /* sprint = run x this (starting value, test SP1) */
/* The player's `running` byte is the gait: */
enum { CP_GAIT_RUN=0, CP_GAIT_SPRINT=1, CP_GAIT_WALK=2 };
typedef struct {
    float jog_k,sprint_k,wild_k;
    float accel,brake;               /* m/s2 caps on the per-tick speed change */
    float ease;                      /* share of the remaining speed error closed per tick */
    float turn_k,turn_min,turn_max;  /* turn0 = clamp(turn_k*sqrt(9.81/r_body), turn_min, turn_max) rad/s */
    float grip;                      /* lateral limit, m/s2: yaw rate <= grip/v */
    float pivot_k,pivot_mul,pivot_max; /* pivot only below pivot_k*jog; rate clamp(pivot_mul*turn0, 3, pivot_max) */
    float turn_slow;                 /* wanted *= (1-turn_slow)+turn_slow*max(dot,0) */
    /* Steering and slopes (core/src/steer.c; docs/godot/LOCOMOTION.md). Radius r in metres, legs 1..8. */
    float ang_k;                     /* yaw acceleration = ang_k*9.81/r rad/s2 */
    float grip_mass;                 /* lateral grip /= 1+grip_mass*max(r-0.6,0): big bodies turn wider */
    float acc_mass;                  /* accel and brake /= 1+acc_mass*max(r-0.6,0) */
    float creep;                     /* a body that cannot pivot keeps at least this share of its speed in a U-turn */
    float pivot_r;                   /* only bodies up to this radius (m) turn on the spot */
    float look_min,look_k;           /* pure-pursuit lookahead = look_min + look_k*speed, metres */
    float climb_base,climb_legs;     /* grade a body plans and walks at: climb_base + climb_legs*(legs-2)/6, less for big bodies */
    float stall_mul;                 /* it cannot walk up a grade above climb*stall_mul (speed falls to 0 there) */
    float slide_mul,slide_k;         /* above grade stall*slide_mul it slides down at slide_k*(excess)+0.4 m/s */
    float down_gain;                 /* extra speed on a mild downhill (share, at grade 0.2) */
    float walk_fr;                   /* walk Froude number (default .24, A39); player and wild walkers: v = sqrt(walk_fr g h)*jog_k */
} CpStageMotion;
extern const CpStageMotion CP_STAGE_MOTION;
typedef struct {
    float x,z,home_x,home_z;
    int32_t species,bot; /* -1 uses the temperament's standard bot */
    CpCombatProfile profile;
    int32_t legs;        /* 0 = 4 */
} CpStageSpawn;
/* The hidden cave (G65, W18). `x,z` is the entrance cell and (fx,fz) the outward unit vector of the terrain record; the interior is a
 * corridor of half-width `half` that runs `length` m into the rock from the entrance plane and ends in a round chamber of
 * `radius` m. Inside it the walkable ground is flat at `floor` (the heightfield cannot represent a hollow). */
typedef struct { int32_t on; float x,z,fx,fz,floor,half,length,radius; } CpStageCave;
enum { CP_SECRETS_SHARDS=1, CP_SECRETS_CAVE=2 };   /* setup.secrets bits; the route tests use the cave alone (the shard placement walks the whole island) */
/* FL2 nests (core/src/stage_nest.c; docs/briefs/first-loop-2.md). A nest is a place with hp that its members defend. Target ids 3200+k
 * (the fossil nodes are 3000+, shards 3100+). HOME (the player's siblings, FL7) is never a target. */
#define CP_NEST_MAX 4
/* A263.2 (owner 2026-12-24): the prologue opens with the egg stolen and the scout in sight. STARTING VALUES, checked by tests/test_review_rules.c r1_opening and godot/game/tests/opening_chase_test.gd. */
#define CP_RAID_EYE_M 1.f         /* in sight means: from this high at the nest (a hatchling's eyes; the chase camera is at 5.4 m, so it sees more) ... */
#define CP_RAID_BACK_M .6f        /* ... to this high on the scout (radius .42 m). Checked on seeds 1, 7, 42 by test_first_loop.gd _opening */
#define CP_RAID_OPEN_M 14.f       /* the scout is this far from the player's nest at the first step (still o8 of the storyboard; it was 18 m and coming) */
#define CP_RAID_OPEN_SIDE_DEG 25.f /* this far from its mound's bearing towards the herd's, so it stands in the opening view and not behind the pack panel at its right edge */
#define CP_RAID_CARRY_K .9f      /* STARTING VALUE. An egg in its mouth slows it: 2.6 m/s against 2.9 (the player runs 5.4, sprints 8.0). Caught by the bots of opening_chase_test.gd, 60 runs each on
                                    seeds 1/7/42: first-timer 82/58/77 %, used to games 100 %, practised 100 %. For a first-timer 1 gave 28 to 48 % and .85 gave 68 to 90 % (over the test's 85 on one seed) */
#ifndef CP_RAID_THIEF_HP
#define CP_RAID_THIEF_HP 120.f    /* STARTING VALUE (A265.1): the thief of the opening lasts long enough to warn, bite and be dodged (45, a scout's, fell in 3 s); the other scouts keep 45. combat_pass_test.gd part=thief */
#endif
/* A265.4: the fight in which the spines are felt. STARTING VALUES, checked by combat_pass_test.gd part=spines: it reaches the player 20 to 40 s after they first have control with spines */
#define CP_SPINES_DELAY_T 170    /* it shows up this long after, */
#define CP_SPINES_FROM_M 40.f    /* this far away, in front of a player on the move, */
#define CP_SPINES_RUN_K 2.f      /* at twice its raiding run: the player goes 5.4 m/s, it raids at 2.9, */
#define CP_SPINES_LOST_M 70.f    /* once more in front of them when they have left it this far behind, */
#define CP_SPINES_BITE_M 2.6f    /* starts the fight from here, jaws first: the first bite is its own, */
#define CP_SPINES_WAIT_T 600     /* and is given up 60 s after, so the end of the alpha never waits longer */
#define CP_RAID_GRAB_M 3.f        /* a scout that carries an egg is only engaged from this near: from the 20 m of a bite order it stopped and turned, and there was no chase */
#define CP_RAID_SORTIE_T 900     /* STARTING VALUE: a scout still on its sortie after this long is stuck and it ends; there and back is under 500 ticks (test_review_rules r1_ends prints it) */
#define CP_RAID_OPEN_T 2401      /* the next raid's deadline at the opening: what it was after the first one set out at tick 1 */
/* R3: a missed note costs a repeat, not the herd. STARTING VALUES, checked by tests/test_review_rules.c r3_*. Ticks of 0.1 s. */
#define CP_HERD_NOTE_T 40         /* the singer waits this long for each note (FL4, unchanged) */
#define CP_HERD_TRIES 5           /* misses of one phrase before the singer takes a rest */
#define CP_HERD_AGAIN_T 5         /* the breath before it repeats: keys pressed in it are not notes (a masher burns one try, not five) */
#define CP_HERD_REST_T 50         /* the rest; then it calls again by itself */
/* R2: the prologue's friendship is the song. One reed, on the way; two phrases for each friend, the second one note longer; the second friend comes to the
 * player and calls for itself. STARTING VALUES, checked by tests/test_review_rules.c r2_song and the first-loop runs. */
#define CP_HERD_REED_M 18.f       /* the reed lies this far from the herd's nest, on the side of the player's nest (it was 30 m out, on any side, three times) */
#define CP_HERD_CAMERA_M 5.4f      /* the chase camera's height over the player (measured in valley-terrain, test_first_loop_valley.gd): arrivals start where it cannot see them, if the land allows */
#define CP_CLIMB_K 2.f            /* STARTING VALUE: a metre climbed counts as this many extra metres walked when the reed's side is chosen (checked by test_first_loop.gd _opening: beside the stream) */
#define CP_HERD_PHRASES 2         /* phrases a friend asks for */
#define CP_HERD_COME_M 40.f       /* the second singer walks to a player within this of the herd's nest */
#define CP_HERD_BESIDE_M 4.f      /* and stops here */
#define CP_HERD_PACK_T 300        /* it lets the player settle the first friend in the pack first, but no longer than this */
/* R4: while the ritual lacks a leader or a grazer to befriend, all the missing ones come together after this long (it was one a day, at dawn). STARTING VALUE,
 * checked by tests/test_review_rules.c h_kill_herd: 20 s, then about 15 s on foot from CP_HERD_WALKIN_M (stage_nest.c). */
#define CP_HERD_ARRIVE_T 200
#define CP_HERD_NOTES 6            /* the longest call a herd can sing (stage_nest.c) */
#define CP_NEST_ID 3200
#define CP_NEST_REACH 1.5f        /* metres beyond the body radius at which the player bites the mound (starting value) */
#define CP_NEST_ORDER_R 40.f      /* a bite order is refused from farther than this (the player walks the last stretch) */
#define CP_NEST_DEFEND_R 25.f     /* a living member within this of the player starts a fight at a bite (A158) */
#define CP_NEST_CHASE_M 40.f      /* STARTING VALUE (owner, A277, 2026-12-25): a raider that defends a living mound gives up once it is this far from it, and walks home; it fights
                                   * again when the player is back inside. Measured by the stress test (AL-23, fight_stress.gd fights=lead_away) and tests/test_combat_pass.c chase_line */
#define CP_GAVE_UP 2              /* CpStageCreature.returning */
#define CP_NEST_FLEE_DIST 250.f   /* survivors run this far from the nest, then they are gone */
#ifndef CP_NEST_MATE_TICKS
#define CP_PACK_RETURN_M 20.f    /* STARTING VALUE (A266.4): how far from the nest the pack is when the player hatches again: a run of about 3 s. test_combat_pass.c, combat_pass_test.gd part=death */
#define CP_NEST_MATE_TICKS 24     /* A265.2: ticks between two bites of one pack mate on a mound the player is breaking. STARTING VALUE: combat_pass_test.gd part=mound (a pack of three breaks it in 15 to 25 s) */
#endif
#define CP_NEST_BITE_TICKS 40     /* ticks between bites on a mound (starting value: 25-35 bites, about 2 min of biting; the e2e checks it) */
#define CP_NEST_FLEE_HIDE 400     /* ... or, this many ticks after the break, as soon as it is CP_NEST_FLEE_FAR from the player (out of sight) */
#define CP_NEST_FLEE_FAR 60.f
#define CP_NEST_FLEE_MAX 900      /* ... or after this many ticks since the break whatever happens, so a blocked runner cannot stay for ever */
enum { CP_NEST_HOME, CP_NEST_GRAZER, CP_NEST_RAIDER };
enum { CP_NEST_ALIVE, CP_NEST_BROKEN };
/* setup: `members` is a bit mask of wild indices (0-based, as in setup.wild), `leader` a wild index or -1 */
typedef struct { int32_t kind; float x,z,hp; int32_t leader; uint32_t members; } CpStageNestSpawn;
typedef struct {
    uint32_t seed,terrain_seed;
    int32_t terrain,n,n_obstacles;
    float nest_x,nest_z,flat_height,water_x,water_z,water_radius;
    CpCombatProfile player;
    int32_t player_legs; /* 0 = 4 */
    CpStageSpawn wild[CP_STAGE_MAX_WILD];
    CpStageObstacle obstacles[CP_STAGE_MAX_OBSTACLES];
    /* C2 secrets (core/src/stage_secrets.c). All zero = off, and then nothing below touches the simulation or its hash. */
    int32_t secrets;                 /* CP_SECRETS_* bits (FIELD only): 1 place the meteor shards from the island field, 2 open the cave chamber */
    int32_t start_clock;             /* world clock at tick 0 (0 = midnight, 3000 = 06:00); the game starts in the morning */
    CpStageCave cave;                /* the hidden cave entrance record (terrain caves[0]); chamber is derived from it */
    int32_t n_nests;                 /* FL2: 0 = no nests, and then nothing below touches the simulation or its hash */
    CpStageNestSpawn nests[CP_NEST_MAX];
    /* FL7/AL-3, unreleased snapshot 18: authored positions, no C RNG draws. */
    int32_t n_family;
    CpStageSpawn family[CP_STAGE_RESERVE_FAMILY];
    /* CR-1 (snapshot 22): 1 = a fight takes up to 4 wild foes at once (zero keeps the one-foe fight and every hash as before). `group` (0 = none) ties wild
     * creatures that fight together; a member of a raider or grazer nest is in the group 100 + its nest when this is 0. */
    int32_t multi;
    uint8_t group[CP_STAGE_MAX_WILD];
    /* A232 (snapshot 25): 1 = the pointer fight. In a fight the player moves in the world direction asked, keeps its target and bites by itself, and a bite can be heavy
     * (core/src/stage_world.c fight(), combat.c pt_move). Zero keeps every fight, hash and golden as before. */
    int32_t pointer;
} CpStageSetup;
typedef struct {
    int32_t verb,target,move,dir,sprint;
    int16_t hx,hz;
    float x,z;
} CpStageInput;   /* ATTACK: `dir` 1 = the key was held (A74: spit throws the charged glob, or the charged lob from far); the logs carry it as is */
typedef struct {
    float x,z,fx,fz,hp,stamina,speed,acceleration,turn_rate;
    float home_x,home_z,goal_x,goal_z;
    int32_t species,dead,pivot,returning,roam_ticks;   /* returning: 1 walks home; CP_GAVE_UP: so does a raider that left its chase at CP_NEST_CHASE_M (A277) */
    CpCombatProfile profile;
    /* Steering (CP_STAGE_VERSION 3): yaw rate, legs (0 = 4) and the slide flag are state; grade is derived (not hashed). */
    float omega,grade;
    int32_t legs,sliding;
    /* A59 wildlife airborne state; player keeps the A31 world fields. */
    int32_t slip_air,slip_y,slip_v,slip_start,slip_dx,slip_dz;
} CpStageCreature;
/* Adapter state for the existing public apps/combat_bots.h API. No bot rules
 * are duplicated here; stage_world.c copies these fields to/from CpBot. */
typedef struct {
    CpRng rng;
    int32_t kind,spam_move,delay,reaction,ranged_commit,timer;
    int32_t sidestep_first,stalk_t,stalk_sw,stalk_dir,fo_atk,side_st,side_t,patience_lo,patience_n;   /* faceoff-3: the wild face-off layer (apps/combat_bots.h) */
} CpStageBot;
/* A trunk that matters to the sim (island-realism plan 4.3; core/src/flora_place.c): a circle obstacle, placed once from the vegetation maps. */
typedef struct CpStageTrunk {
    float x,z,r,h;                   /* metres: centre, collision radius, tree height */
    int32_t species;                 /* CP_FLORA_SP_* (flora.h) */
} CpStageTrunk;
/* The trunks as a static spatial hash: `index` lists record numbers cell by cell (bucket c = index[start[c]..start[c+1])), buckets are
 * `cell` metres square over the field's square, row-major j*cell_n+i. Built by cp_stage_trunks_index (flora_place.c); not owned by C. */
typedef struct CpStageTrunks {
    int32_t count,cell_n;
    float cell;
    const CpStageTrunk *rec;
    const int32_t *start,*index;
} CpStageTrunks;
#define CP_TRUNK_RMAX 2.f            /* no trunk is wider than this (the spatial queries inflate by it) */
/* Generated island heights handed to the world by pointer (PLAN-heights H1). Not owned by C. */
typedef struct CpStageField {
    int32_t n;
    float size_m,cell,half;          /* cell = size_m/n, half = size_m/2 */
    const float *height;             /* n*n metres, row-major j*n+i (z rows, x columns) */
    const float *water_level;        /* n*n depression-filled level, may be NULL */
    uint64_t hash;                   /* cp_terrain_hash of the generated terrain, then sealed with the fields below by cp_stage_field_seal */
    /* Island-realism M3 (all optional, NULL/0 = a bare field: nothing below touches the simulation). Static and derived, so no snapshot
     * change; they are folded into `hash` by cp_stage_field_seal, so a different cover, trunk set or tuning is a different field. */
    const uint8_t *cover;            /* n*n undergrowth 0..255 at the field's resolution; 0 ONLY on a game trail (off the trails it is at least 1) */
    const CpStageTrunks *trunks;
    float cover_slow,trail_bonus;    /* speed *= 1 - cover_slow*cover/255 in undergrowth, *= 1 + trail_bonus on a trail. Ship 0 and 0 (plan risk 5): R tunes (0.4 and 0.15) */
} CpStageField;
/* Folds cover, trunks and the two tuning values into f->hash (terrain_hash is cp_terrain_hash of the island). With no cover and no
 * trunks the hash is the terrain hash unchanged. Call after every change to those members. */
void cp_stage_field_seal(CpStageField *f,uint64_t terrain_hash);
/* Events since the last cp_stage_ack_events(): what the agent could not see from positions alone. */
enum { CP_STAGE_EV_HIT=1, CP_STAGE_EV_KILL, CP_STAGE_EV_DEATH, CP_STAGE_EV_RESPAWN, CP_STAGE_EV_ORDER_REJECTED,
       CP_STAGE_EV_PATH_FOUND, CP_STAGE_EV_ARRIVED, CP_STAGE_EV_FLED, CP_STAGE_EV_PATH_FAILED,
       /* C2 social events: by = 0, target = creature id; move/value/x/z carry the detail (see stage_social.c) */
       CP_STAGE_EV_SKILL, CP_STAGE_EV_GIFT, CP_STAGE_EV_BOND_MADE, CP_STAGE_EV_BOND_BROKEN, CP_STAGE_EV_SPECIES_RESOLVED,
       CP_STAGE_EV_DNA, CP_STAGE_EV_OBSERVE, CP_STAGE_EV_CHAIN_DONE, CP_STAGE_EV_INTIMIDATE, CP_STAGE_EV_SOCIAL_CANCELLED, CP_STAGE_EV_EAT, CP_STAGE_EV_PART_FOUND, CP_STAGE_EV_INSPECTED, CP_STAGE_EV_PART_BOUGHT, CP_STAGE_EV_EDIT_ACCEPTED,
       CP_STAGE_EV_SHARD_FOUND,   /* target = shard entity id (3100+k), move = shard index 0..4, value = shards found so far, x/z = where; numeric id 25 is used by the Godot UI */
       CP_STAGE_EV_CAVE,          /* move = 1 entered the passage, 2 reached the chamber (numeric id 26) */
       CP_STAGE_EV_FELL,          /* numeric id 27 (owner fall) */
       CP_STAGE_EV_RECIPE,        /* numeric id 28 */
       CP_STAGE_EV_VOLLEY,        /* numeric id 29 */
       CP_STAGE_EV_DUG,        /* numeric id 30: target = hole index, move = CP_FIND_* (-1 = the dig was interrupted), value = bed index or -1, x/z = the hole */
       CP_STAGE_EV_MOVE_USED,  /* numeric id 31: the player started a combat move: move = move id, value = 1 */
       CP_STAGE_EV_FRIEND_JOINED,  /* numeric id 32 (A108): by = the companion's world id, target = the enemy's, move = pack slot 0..2 */
       CP_STAGE_EV_FRIEND_LEFT,    /* numeric id 33: by = companion, target = enemy, move = CP_PACK_LEFT_* (3 = it died), value = its hp, x/z = where */
       CP_STAGE_EV_NEST,           /* numeric id 34 (FL2): target = nest id 3200+k; move 0 = a bite (value = hp left), 1 = broken, 2 = a member gone for good (by = its world id); x/z = where */
       CP_STAGE_EV_RAID,           /* numeric id 35: FL3 raid, moves 0 start / 1 taken / 2 dropped / 3 returned / 4 grazer raid */
       CP_STAGE_EV_BEAT,          /* numeric id 36: FL4 beat (1..3 complete, 4 call, 5 scatter, 6 bond, 7 a note missed: value = its place in the call, and the call is said again) */
       CP_STAGE_EV_FACEOFF_RESERVED, /* numeric id 37: face-off, unused */
       CP_STAGE_EV_GIANT,            /* numeric id 38: the giant of the pass: move 0 = it shoves (by = target = the shoved creature, 0 the player), x/z = where; the other moves of docs/briefs/first-loop-6.md are unused */
       CP_STAGE_EV_SONG,
       CP_STAGE_EV_FOE_JOINED,    /* numeric id 40 (CR-1): by = the foe's world id, target = the active foe's, move = its group, value 0 joined with its group / 1 on its own aggression, x/z = where */
       CP_STAGE_EV_FOE_LEFT,      /* numeric id 41: by = the foe, target = the active foe, move = CP_FOE_LEFT_* (0 died, 1 hp, 2 rout, 3 far, 4 ward gone), value = its hp, x/z = where */
       CP_STAGE_EV_OPENED,        /* numeric id 42 (pointer-4, pointer mode only): a foe's strike found nobody although the player was in its wedge when it began: by = the foe's world id, target 0, value = CP_PT_OPEN_TICKS, x z = where the foe stands (world m); it is staggered and open to the x2 heavy hit */
       CP_STAGE_EV_GAVE_UP };     /* numeric id 43 (pointer-4, pointer mode only): a foe gave up the chase after CP_PT_GIVEUP_AT counted ticks: by = the foe's world id, target 0, value = CP_PT_GIVEUP_TICKS, x z = where the foe stands */
/* former line of CP_STAGE_EV_SONG: */        /* numeric id 39 (loop lab): by = target = the singer's id; move 0 phrase start (value = lanes packed 4 bits each, x = beat ms, z = phrase number), 1 note judged (value = judgement*16 + lane, 1 Perfect 2 Good 3 Miss, x = error in ms or -1, z = trust), 2 walk-off, 3 scare (value = trust, x = trust lost), 4 song mode (value 1 on) */

enum { CP_STAGE_BLOCK_NONE, CP_STAGE_BLOCK_CLIFF, CP_STAGE_BLOCK_WATER, CP_STAGE_BLOCK_EDGE,
       CP_STAGE_BLOCK_CREATURE, CP_STAGE_BLOCK_UNREACHABLE, CP_STAGE_BLOCK_OBSTACLE };
typedef struct {
    uint32_t tick;
    int32_t type,by,target,move;   /* by/target: 0 = player, 1..n = wild creature id; move = combat move index or -1 */
    float value,x,z;               /* damage (HIT), path length in metres (PATH_FOUND), error code (ORDER_REJECTED) */
} CpStageEvent;
/* The social layer (C2). Per wild creature, per species and for the player; all integers. It is tracked from tick 0 but
 * folded into the world hash only once a social verb was accepted (`used`), so a run that never uses one keeps its hash. */
typedef struct {
    int16_t trust,mood;              /* trust 0..100, mood -50..50 */
    uint8_t bonded,ever_bonded,met,combo; /* bonded = the latch (Q-4); ever_bonded bit 0 pays bond DNA once, bit 1 opening recruitment DNA once; combo 0..2 */
    int32_t last_contact;            /* tick of the last social contact (decay clock), 0 = never */
    int32_t calm_ticks,leave_ticks,aggro_ticks; /* calmed by a liked gift; driven off by intimidate; hostile after its pack was attacked */
    int32_t last_skill,last_skill_tick;  /* combo: the previous skill started on this creature (-1 none) */
    int32_t hab_tick[CP_SOC_COUNT];  /* habituation: tick+1 of the last use of each skill, 0 = never */
    uint8_t hab_n[CP_SOC_COUNT];
    int32_t carcass_seen,eaten;      /* carcass DNA paid (first bite); bites taken from this carcass */
} CpStageSocialCreature;
typedef struct {
    CpRng rng;                       /* the `social` stream: mood jitter, rival heckle, display contest */
    int32_t used;                    /* a social verb has been accepted: the block below is hashed */
    int32_t dna_total,dna_balance;   /* total only rises (Q-1); balance is spendable */
    int32_t items[CP_ITEM_COUNT];
    int32_t act_verb,act_target,act_arg,act_t,act_len,act_rhythm,act_mult; /* the action under way (verb 0 = none) */
    int32_t stagger,intimidate_cd;
    int32_t food,diet;               /* hunger meter 0..100 (no starvation effect yet) and the body's diet (CP_DIET_*, omnivore by default) */
    int32_t obs_target,obs_ticks,obs_need;    /* observe: creature watched and ticks on the current clue */
    int32_t obs_items[CP_SOC_SPECIES]; /* clues revealed per species chain, 0..3 */
    uint32_t learned;                /* moves learned by observing (bit = 1 << move id) */
    int32_t kills[CP_SOC_SPECIES],latched[CP_SOC_SPECIES],resolution[CP_SOC_SPECIES],first_met[CP_SOC_SPECIES];
    uint8_t tested[CP_SOC_SPECIES];  /* preferences tried, one byte per species (snapshot 23): bit k = skill k (k<4) or gift k-4, sign in `liked`. Use cp_stage_social_pref(). */
    uint8_t liked[CP_SOC_SPECIES];
    int32_t dna_by_source[CP_DNA_SOURCES];
    int32_t n_explored,explored[CP_SOC_EXPLORE_MAX];
    uint32_t species_seen;
    CpStageSocialCreature c[CP_STAGE_MAX_WILD];
} CpStageSocial;
typedef struct {
    char body[CP_LINEAGE_BODY_CAP],name[80];
    uint16_t parts[CP_LINEAGE_PARTS];
    CpCombatProfile profile;
} CpLineageForm;
typedef struct {
    CpLineageForm form;
    uint32_t generation,traits,deeds[CP_DEED_COUNT];
    int32_t cousin_id,home_x,home_z,temperament,diet,trust_bonus,type;
} CpLineageGeneration;
typedef struct { int32_t cell_x,cell_z,x,z; uint32_t ticks; } CpLineageResidence;
typedef struct {
    uint32_t count,n_residence,perk_serial[CP_TYPE_PERKS];
    CpLineageResidence residence[128];
    CpLineageGeneration forms[CP_LINEAGE_GENERATIONS];
} CpAncestry;
/* Part ids are stable catalogue indices, shared by the codex and lineage ledger. */
#define CP_STAGE_PART_COUNT 49   /* 47 (moves/recipes) + wing_vane, fire_gland (first-quest) */
#define CP_STAGE_PART_NODES 8
enum { CP_PART_KILL, CP_PART_ALLY, CP_PART_CARCASS, CP_PART_FOSSIL, CP_PART_OLD_CARCASS, CP_PART_NEST /* FL2: found by breaking a raider nest */ };
typedef struct { const char *id; int cost,mouth,charge,spit,tail,guard; } CpStagePartDef;
extern const CpStagePartDef CP_STAGE_PARTS[CP_STAGE_PART_COUNT];
extern const uint16_t CP_STAGE_PART_MOVES[CP_STAGE_PART_COUNT]; /* C2 morphology requirements */
typedef struct { float x,z; int kind,inspected; } CpStagePartNode;
typedef struct {
    CpRng loot,fossil;
    uint64_t discovered,owned,starter;
    uint8_t level[CP_STAGE_PART_COUNT],tier[CP_STAGE_PART_COUNT];
    uint32_t hits[CP_STAGE_PART_COUNT],wins[CP_STAGE_PART_COUNT],kills[CP_STAGE_PART_COUNT];
    uint32_t move_hits[CB_MOVE_COUNT],move_wins[CB_MOVE_COUNT];
    int dry[CP_STAGE_SPECIES_COUNT],kill_paid[CP_STAGE_MAX_WILD],ally_paid[CP_STAGE_SPECIES_COUNT];
    int used,eggs,lost,hatchling,n_nodes,inspect_id,inspect_ticks;
    int tiers_on,clues; /* A25: tier forms are built but off by default; fossil/bone clues (2 unlock a recipe) */
    float adult_hp;
    CpStagePartNode nodes[CP_STAGE_PART_NODES+1]; /* one extra slot: the cave chamber fossil, placed after the random nodes */
} CpStageParts;
enum { CP_RECIPE_UNKNOWN, CP_RECIPE_HINTED, CP_RECIPE_KNOWN, CP_RECIPE_MASTERED };
#define CP_STONE_NODES 6
typedef struct {
    int used,state,clues,calcium,mineral,eat_node,eat_ticks,n_stones;
    CpRng stone_rng;
    CpStagePartNode stones[CP_STONE_NODES];
    uint16_t cd[CB_MOVE_COUNT];
    uint8_t old_units[CP_STAGE_PART_NODES];
    uint8_t wild_calcium[CP_STAGE_MAX_WILD],quill_carcass[CP_STAGE_MAX_WILD];
} CpStageRecipes;
#define CP_STAGE_SHARDS 5
#define CP_STAGE_SHARD_ID 3100     /* entity ids of shards: 3100..3104 (fossil/bone nodes are 3000..3008, the nest 1000) */
/* Secrets state (stage_secrets.c). Sites are derived from the setup and the field at reset; `found` and the cave flags are play state. */
typedef struct {
    int32_t on,n_shards,found_mask,found,cave_entered,chamber_entered,placed_scale;
    float shard[CP_STAGE_SHARDS][2];
    float crater_x,crater_z;         /* where the ejecta ray ends (not yet a landmark: the crater itself is C5) */
    int32_t cave_on;
    float cave_x,cave_z,cave_fx,cave_fz,cave_floor,cave_half,cave_length,cave_radius,chamber_x,chamber_z;
} CpStageSecrets;
/* Digging (core/src/stage_dig.c): fossil beds placed at reset, holes the player leaves, the dig in progress. Everything is
 * integer or + - * /, derived from the seed and the field, and hashed only once a dig was accepted (`used`). */
#define CP_STAGE_BEDS 4
#define CP_STAGE_HOLES 16
#define CP_DIG_TICKS 20          /* 2 s standing still on soft soil */
#define CP_DIG_TICKS_HARD 35     /* 3.5 s on hard ground (steep, shore sand) */
#define CP_DIG_TICKS_ROCK 50     /* 5 s on rock (cliffs, caves) */
#define CP_DIG_STAMINA 12.f
#define CP_BED_RADIUS 3.f
enum { CP_BED_WING, CP_BED_BONE };
enum { CP_FIND_NONE, CP_FIND_GRUB, CP_FIND_PEBBLE, CP_FIND_WING_FOSSIL, CP_FIND_BONE_FOSSIL };
typedef struct { float x,z,r; int32_t kind,dug; } CpStageBed;
typedef struct { float x,z; int32_t find; } CpStageHole;
typedef struct {
    CpRng rng;                       /* the finds of ordinary soil; its own stream, seeded from the world seed */
    int32_t used,n_beds,n_holes,dug_total,act_t,flames,wing_found,fire_found;
    uint32_t quest_paid;             /* bit k: the DNA reward of task step k was paid (cp_stage_quest_award) */
    float act_x,act_z;
    CpStageBed bed[CP_STAGE_BEDS];
    CpStageHole hole[CP_STAGE_HOLES];
} CpStageDig;
/* A108 pack: up to CP_PACK_MAX bonded companions that follow the player and fight beside it (core/src/stage_pack.c, stage_world.c).
 * `slot` holds a wild index or -1. Hashed, like every optional block, only once a bond entered the pack (`used`), so a world without
 * one keeps every hash. All fields are integers and floats driven by the tick, no RNG outside each companion's own `bot.rng`. */
#define CP_PACK_MAX 3
#define CP_PACK_PATH 12          /* waypoints a companion keeps (the planner's string pull is cut to this) */
#define CP_PACK_BAND_MIN 4.f     /* follow band, metres from the player (starting values, tests in tests/test_pack.c) */
#define CP_PACK_BAND_MAX 9.f
#define CP_PACK_CATCHUP 14.f     /* beyond this a companion runs */
#define CP_PACK_GIVE_UP 60.f     /* beyond this it gives up and roams home (R2) */
#define CP_PACK_RESUME 30.f      /* a companion that gave up follows again once the player is this close */
#ifndef CP_PACK_JOIN_BASE
#define CP_PACK_JOIN_BASE 20     /* a companion enters a fight this many fight ticks after the first blow at the earliest (2.0 s; was 24 until play-1128 542efd, when the player stopped passing through its friend and the friend's help fell from 73.5 to 67 %: 20 gives 76 %, test_pack balance; was 32 until the face-off rules: the committed fights are as long but the friend has to help in them: starting value, balance test in test_pack.c: 76.5 % with one equal friend) ... */
#endif
#ifndef CP_PACK_JOIN_SPREAD
#define CP_PACK_JOIN_SPREAD 24   /* ... and up to this many later: its reaction time, a hash of seed, companion and fight start (no rng drawn) */
#endif
#define CP_PACK_JOIN_R 25.f      /* a fight within this of the player is joined (R) */
#define CP_PACK_HP_MIN .3f       /* below this share of max hp a companion retreats and does not join */
enum { CP_PACK_FOLLOW, CP_PACK_HOME, CP_PACK_JOIN, CP_PACK_FIGHT, CP_PACK_RETREAT };
enum { CP_PACK_LEFT_OVER, CP_PACK_LEFT_HP, CP_PACK_LEFT_FAR, CP_PACK_LEFT_DIED, CP_PACK_LEFT_FLED, CP_PACK_LEFT_PLAYER_DIED, CP_PACK_LEFT_TIMID, CP_PACK_LEFT_DISBAND };
typedef struct {
    int32_t used;
    int32_t slot[CP_PACK_MAX];           /* wild index, -1 = free; oldest bond first */
    int32_t mode[CP_PACK_MAX];           /* CP_PACK_* */
    int32_t timer[CP_PACK_MAX];          /* retreat ticks left */
    int32_t cidx[CP_PACK_MAX];           /* combat index while CP_PACK_FIGHT, else -1 */
    int32_t path_n[CP_PACK_MAX],path_i[CP_PACK_MAX];
    float goal[CP_PACK_MAX][2];          /* where the planned path was made for */
    float path[CP_PACK_MAX][CP_PACK_PATH][2];
    CpStageBot bot[CP_PACK_MAX];
    int32_t left_mask;                   /* bit k: slot k left this fight and does not rejoin it */
    int32_t exempt_all,exempt_species;   /* the player started this fight on a bonded creature / on this species (-1 none): those do not help */
    int32_t foe;                         /* combat index the wild goes for (0 = the player) */
    float threat[CB_MAX_CREATURES];      /* damage each fighter dealt to the wild, decaying */
} CpStagePack;
/* CR-1 multi-fighter fight (core/src/stage_fight.c, stage_world.c; docs/plans/combat-roles.md 1). Slot 0 of the roster is always `w->active`, in combat slot 1.
 * Hashed only while `used`. */
#define CP_FIGHT_FOES 4
#define CP_FOE_JOIN_R 25.f          /* a group member within this of the player joins (= CP_PACK_JOIN_R) */
#define CP_FOE_NEST_CAP 4           /* FL3 restores A203's four-foe cap; the rest wait in the ring [S, test_nest balance and first-loop e2e] */
#define CP_FOE_OWN_R 8.f            /* an aggressive creature this close to the player joins on its own */
#define CP_FOE_RING_MIN 12.f        /* the queue circles between these radii */
#define CP_FOE_RING_MAX 18.f
#define CP_FOE_ROUT_HP .6f          /* on a rout the foes above this share of hp keep fighting */
#define CP_FOE_TERRITORIAL_HP .25f  /* CR-1 plan 1.3: territorial foes leave below 25% while others remain [S, test_nest balance] */
enum { CP_FOE_LEFT_DIED, CP_FOE_LEFT_HP, CP_FOE_LEFT_ROUT, CP_FOE_LEFT_FAR, CP_FOE_LEFT_WARD };
enum { CP_FOE_FREE, CP_FOE_JOINING, CP_FOE_FIGHTING };
typedef struct {
    int32_t used;
    int32_t foe[CP_FIGHT_FOES];          /* wild index, -1 empty; [0] is w->active */
    int32_t mode[CP_FIGHT_FOES];         /* CP_FOE_* */
    int32_t fci[CP_FIGHT_FOES];          /* combat index while fighting ([0] is 1), else -1 */
    int32_t tgt[CP_FIGHT_FOES];          /* combat index each foe goes for ([0] lives in pack.foe) */
    int32_t ftgt[CP_PACK_MAX];           /* combat index each companion goes for */
    CpStageBot bot[CP_FIGHT_FOES];       /* [0] is w->bot */
    float threat[CP_FIGHT_FOES][CB_MAX_CREATURES];   /* damage each fighter dealt to each foe ([0] lives in pack.threat) */
    uint32_t queue,gone;                 /* wild indices waiting in the ring / that left this fight for good */
    int32_t leader,group,group_n,lost;   /* first foe, its group, the group's size at the start, members killed or gone */
    int32_t routed,no_kill,joined;       /* a rout happened; the fight ends with nobody killed (rout victory); foes that joined so far */
} CpStageFight;
/* FL2 nest state. The fields FL3 (raids, egg) and FL4 (beats, call, scatter) will use are present and zero now, so those briefs need no
 * snapshot bump. Hashed only once `used` (a setup with nests). */
typedef struct {
    int32_t kind,state,leader;
    uint32_t members,fleeing,gone;       /* bit masks of wild indices */
    int32_t broke_t;                     /* ticks since it broke */
    float x,z,hp,hp_max;
    int32_t beat,beat_t,call[CP_HERD_NOTES],call_n,call_i,scatter_t,raid_t,raid_kind,raider,eggs_held;
    float food_x,food_z;
    int32_t food_left;
    /* review-rules (snapshot 27), a grazer nest only. All zero = a herd that never used them, and then they are not hashed. */
    int32_t singer;                      /* wild index + 1 of the grazer that sings to the player now (0: the leader) */
    int32_t misses,phrase,arrive_t;      /* misses of this phrase; phrases answered for this friend; ticks the herd has lacked somebody the ritual needs */
} CpStageNest;
typedef struct {
    int32_t used,n,bite_cd;              /* bite_cd: ticks until the player can bite a mound again */
    CpRng rng;                           /* seed ^ 0x4e455354 ("NEST") */
    CpStageNest nest[CP_NEST_MAX];
} CpStageNests;
/* Loop lab (A192, snapshot 21): befriending as song. Hashed and observed only once a NOTE input was accepted (`used`). */
#define CP_SONG_MAXN 8
#define CP_SONG_VOICE_N 3          /* the starter voice: lanes 0..2 = do, mi, sol (plan 4.1) */
#define CP_SONG_BEAT_MS 600        /* Rondo's beat (100 bpm) */
#define CP_SONG_PERFECT_MS 70      /* starting values, checked by tests/test_song.c (LT3) */
#define CP_SONG_GOOD_MS 150
#define CP_SONG_RANGE_M 10.f       /* it sings to you inside this */
#define CP_SONG_SULK_TICKS 200     /* no phrase for this long after a walk-off or a scare */
#define CP_SONG_WALK_CM 1500       /* walk-off: 15 m away */
#define CP_SONG_SCARE_CM 2500      /* scare: 25 m away */
#define CP_SONG_ENGAGE_M 16.f      /* open world: song mode engages the nearest calm singer inside this: it stops, faces you and is drawn in (starting values, LT9) */
#define CP_SONG_RING_M 8.f         /* ... to this ring (a creature already inside stands); it phrases from CP_SONG_RANGE_M */
#define CP_SONG_LEAVE_M 6.f        /* you walk this far past the engage range and it is released */
#define CP_SONG_LANES 5            /* lanes 0..2 voice notes, 3 the dance step, 4 the show-off (A192) */
#define CP_SONG_LANE_DANCE 3
#define CP_SONG_LANE_POSE 4
enum { CP_SONG_IDLE, CP_SONG_SING, CP_SONG_COUNTIN, CP_SONG_ANSWER, CP_SONG_REST };
enum { CP_SONG_J_NONE, CP_SONG_J_PERFECT, CP_SONG_J_GOOD, CP_SONG_J_MISS };
enum { CP_SONG_WALKOFF=2, CP_SONG_SCARE=3 };   /* the event 39 move and the fleeing kind */
typedef struct {
    int32_t used,on,help,voice_n;      /* help 0 off, 1 wide (windows x2), 2 rhythm only (any lane is the right pitch) */
    int32_t singer,phase,phrase_n;     /* wild index or -1; CP_SONG_*; phrases started */
    int32_t n,start_ms,answer_ms;      /* notes in the phrase; sim ms of its start and of the first answer note */
    int32_t lane[CP_SONG_MAXN],at_ms[CP_SONG_MAXN],judge[CP_SONG_MAXN];
    int32_t misses,phrase_miss,perfects,goods;   /* misses since the last clean phrase; in this phrase; totals */
    int32_t fleeing,flee_t,flee_cm;    /* 0 / 2 walk-off / 3 scare, ticks left, goal distance in cm */
    int32_t last_j,last_lane,last_err;
} CpStageSong;
/* A232 pointer mode state (snapshot 25), hashed only while setup.pointer is set. pointer-1 uses `repeat`, `target`, `bite_cd` and `heavy`; every other field is reserved
 * here, zero now, for the later tasks of docs/plans/pointer-fight.md (the names are frozen). Per-foe arrays are indexed by the wild id (0..CP_STAGE_MAX_WILD-1), which a lock
 * switch does not move; the per-friend array by pack slot. */
typedef struct {
    int32_t repeat,target;               /* kept target: the attack order carried the repeat flag; the wild id (1-based) it keeps, 0 none */
    int32_t bite_cd;                     /* ticks until the next auto-bite may begin (CP_PT_BITE_TICKS after the last one began) */
    int32_t heavy;                       /* hold level 0..CB_PT_HEAVY_MAX of the standing bite order */
    int32_t moving;                      /* 1 while a move order suspends the biting (observation) */
    int32_t dash_charges,dash_refill,dash_invuln,dash_state;   /* reserved: dash charges left, ticks to the next charge, ticks the player cannot be hit, 0 idle / 1 dashing */
    int16_t chase_t[CP_STAGE_MAX_WILD];  /* reserved: ticks each foe has chased without landing a hit */
    int16_t giveup_t[CP_STAGE_MAX_WILD]; /* reserved: ticks each foe that gave up still circles */
    int16_t open_t[CP_STAGE_MAX_WILD];   /* reserved: ticks each foe stays open to the free heavy hit */
    int16_t repo_t[CP_STAGE_MAX_WILD];   /* reserved: ticks each foe repositions after an attack */
    uint8_t wedge[CP_STAGE_MAX_WILD];    /* reserved: 1 = the target was in the foe's wedge when its wind-up began */
    int32_t friend_rest[CP_PACK_MAX];    /* pointer-6: per pack slot: bit 24 CP_PT_FRIEND_REST = resting (broken off), bits 0..15 ticks it has rested, bits 16..23 ticks to its next bite; 0 = fighting, ready */
} CpStagePointer;
#define CP_PT_DASH_CHARGES 2    /* pointer mode: dash charges (starting value, tests/test_pointer.c; the lab's pointer.dash_charges) */
#define CP_PT_DASH_REFILL 16    /* ticks to one charge back, from the first spent (1.6 s; the lab's pointer.dash_refill_s, impact pass) */
/* pointer-4 (A238.1, A232.2): escape and hit weight. Lab starting values in 10 Hz ticks; tests/test_pointer.c checks each. */
#define CP_PT_OPEN_TICKS 12     /* a foe whose bite found nobody (the player left its wedge) stays open to the free heavy hit this long */
#define CP_PT_OPEN_STAGGER 5    /* ... and is staggered this long when it opens */
#define CP_PT_GIVEUP_AT 40      /* ticks a foe chases (out of its reach, moving toward the player) since its last landed or taken hit before it gives up */
#define CP_PT_GIVEUP_TICKS 20   /* ticks it then holds or circles at CB_FO_CIRCLE_GAP without attacking */
#define CP_PT_REPO_LO 6         /* a foe steps back or circles this many ticks (6..12, from its bot's stream) after an attack before the next one */
#define CP_PT_REPO_N 7
#define CP_PT_REPO_FAR 4.f      /* ... unless the player is farther than this (surface gap, m): then it closes in */
#define CP_PT_CHARGING 16       /* pointer-4: bit 4 of a bite order's dir = charging (hold for a heavy bite); kept in bit 4 of CpStagePointer.heavy (the level is bits 0..2): no layout change */
/* pointer-6 (A232.3): friends in the pointer fight. Lab starting values (friend.json) in 10 Hz ticks; tests/test_pointer.c checks each. */
#define CP_PT_FRIEND_REST 0x1000000   /* friend_rest bit: the friend broke off the melee */
#define CP_PT_FRIEND_BITE_TICKS 9     /* a friend in reach of its target bites every this many ticks (lab: pointer.bite_s x friend.bite_k 1.1 = 0.88 s) */
#define CP_PT_FRIEND_BACK_OFF .25f    /* below this share of max hp a friend leaves the melee (lab friend.back_off_hp in the pack preset) */
#define CP_PT_FRIEND_RETURN .5f       /* ... and rejoins at this share (friend.return_hp) */
#define CP_PT_FRIEND_HEAL 1.5f        /* hp per tick a resting friend heals while no foe is within CP_PT_FRIEND_CALM_R (friend.rest_hps 15 per second) */
#define CP_PT_FRIEND_CALM_R 6.f       /* m, surface gap: a resting friend farther than this from every foe is not chosen as a target and heals */
#ifndef CP_PT_FRIEND_COMMIT_M
#define CP_PT_FRIEND_COMMIT_M 0.62f   /* m, surface gap: a friend starts a bite only when its target is this close (about where its approach ends, CB_APPROACH_GAP 0.6: the 5-tick wind-up misses a foe at the edge of the reach; 0.4-0.6 gave 13 hits in 10 s, 1.0 gave 10, 1.5 and above 9: starting value, tests/test_pointer.c friends_follow); farther it closes in */
#endif
#define CP_PT_TIE_REACH 2.5f          /* m, surface gap: a foe goes for the friend that ties it up (friend.tie_reach_m) */
#define CP_PT_BITE_TICKS 8   /* pointer mode: a bite begins every this many ticks while the target is in reach (starting value, tests/test_pointer.c) */
typedef struct {
    CpStageSetup setup;
    CpRng spawn_rng,roam_rng;
    uint8_t noise[512]; /* derived from terrain_seed; not hashed twice */
    uint32_t tick,clock;
    CpStageCreature player,wild[CP_STAGE_MAX_WILD];
    CpStageInput order;
    int32_t active,started,outcome,respawn_ticks,cooldown_ticks;
    int32_t heal_t;   /* A243.2 (snapshot 26): >0 = ticks left of the calm after a fight, 0 = health returns now, <0 = ticks to the next point; hashed only while not 0 */
    float arena_x,arena_z;
    CpCombatWorld combat;
    CpStageBot bot;
    /* Derived last-tick outputs. Excluded from hash. */
    CpCombatAction combat_orders[2];
    int32_t accepted[2],last_error;
    uint64_t hash;
    /* DT0 additions (PLAN-devtools step 3). Part of the snapshot payload, except `field`, which MUST stay
     * the last member: the payload is offsetof(CpStageWorld,field) bytes. */
    CpStageMotion motion;            /* per-world copy of CP_STAGE_MOTION, changed by debug PARAM ops */
    int32_t debug_flags,edit_anywhere; /* CP_STAGE_FLAG_* ; edit_anywhere (0/1, never hashed, set by the host's setting) lets the genome edits skip the nest radius */
    uint64_t field_hash;             /* hash of the attached field, 0 outside FIELD mode */
    /* C1-nav: the GO / GO_NEST path (hashed while n_path>0) and derived observation outputs (not hashed). */
    float path[CP_STAGE_MAX_PATH][2];/* waypoints, the last is where the order ends */
    int32_t n_path,path_i,blocked_ticks,replans;
    float path_goal_x,path_goal_z;   /* the unsnapped target of the planned order */
    int32_t blocked_reason;          /* CP_STAGE_BLOCK_* of the last step, derived */
    float blocked_x,blocked_z;
    uint32_t ev_total,ev_acked;      /* events pushed / already shown to the agent; ring index = n % CP_STAGE_MAX_EVENTS */
    CpStageEvent events[CP_STAGE_MAX_EVENTS];
    CpCombatLoadout loadout;         /* the player's kit; copied into the fight at its start; hashed when custom */
    CpAncestry ancestry;
    CpLedger ledger;              /* L0: opt in via cp_ledger_init; snapshot owns it */
    CpStageSocial social;            /* C2: trust, DNA, species progress, observe; hashed once `social.used` */
    CpStageParts parts;
    CpStageRecipes recipes;
    CpStageSecrets secrets;          /* derived at reset when setup.secrets; hashed only then */
    /* Run stamina is separate from combat stamina; mm, mm/s for fixed-step gravity. */
    int32_t running,run_stamina,falling,fall_y_mm,fall_v_mm_s,fall_start_mm;
    int32_t fall_dx_mm,fall_dz_mm;
    int32_t jumping,jump_cd;         /* jump: the current air phase was a jump (keeps the run-up speed on landing); ticks until another jump is allowed */
    CpStageDig dig;                  /* first-quest: fossil beds, holes, the dig in progress (snapshot 9) */
    uint32_t grace_until,wake_until[CP_STAGE_MAX_WILD]; /* v8 AI clocks; zero keeps legacy hashes */
    CpStagePack pack;                /* A108 (snapshot 17) */
    CpStageNests nests;              /* FL2 (snapshot 18) */
    CpStageSong song;                /* loop lab (snapshot 21) */
    CpStageFight fight;              /* CR-1 (snapshot 22) */
    CpStagePointer pt;               /* A232 (snapshot 25) */
    const CpStageField *field;       /* not owned, not in the snapshot, set by cp_stage_attach_field */
} CpStageWorld;
/* Speed factor of the ground at (x,z) from the field's cover (1 off the field, without cover, or with both tunings 0). */
float cp_stage_ground_speed(const CpStageWorld *w,float x,float z);
/* Trunks within the circle: number of trunks whose centre is closer than r + their radius to (x,z). */
int cp_stage_trunk_hit(const CpStageWorld *w,float x,float z,float r);
/* --- first-quest digging (core/src/stage_dig.c) --- */
void cp_stage_dig_reset(CpStageWorld *w);
int cp_stage_dig_order(CpStageWorld *w,const CpStageInput *a);
void cp_stage_dig_step(CpStageWorld *w);
int cp_stage_quest_award(CpStageWorld *w,int step,int dna);   /* pays a task step's DNA once; 0, or -1 when invalid or already paid */
void cp_stage_dig_flame(CpStageWorld *w);                      /* the player started the flamethrower */
int cp_stage_soft_soil(const CpStageWorld *w,float x,float z); /* soft soil here: dry, gentle, outside the cave (fossil beds sit on it, the dig is fastest on it) */
int cp_stage_dig_hardness(const CpStageWorld *w,float x,float z); /* 0 soft, 1 hard, 2 rock, -1 cannot dig (water, outside); A54 */
int cp_stage_dig_ticks(const CpStageWorld *w,float x,float z);    /* standing-still ticks the dig takes here: 20, 35 or 50 */
uint64_t cp_stage_dig_hash(const CpStageWorld *w);
int cp_stage_dig_json(const CpStageWorld *w,char *out,size_t cap);
int cp_stage_dig_observe(const CpStageWorld *w,char *out,size_t cap);   /* the agent's view: progress, holes, and the cue of any bed within 30 m (no coordinates of the far ones) */
/* --- C2 secrets (core/src/stage_secrets.c) --- */
void cp_stage_set_run(CpStageWorld *w,int on);
void cp_stage_set_walk(CpStageWorld *w,int on);   /* Alt held (log v5: bit 2 of the run column); called after set_run every tick */
/* Space: a hop on the ground, applied before the step like set_run (log v5: bit 2 of the run column). Apex 0.8 x hip height, within
 * [0.2, 1.2] m and at most half the safe drop, so a jump on flat ground never hurts; the horizontal speed carries over. Costs
 * CP_JUMP_STAMINA_PCT % of max stamina. Returns 0 (jumped) or CP_STAGE_ERR_* / -1 when refused (nothing changes). */
int cp_stage_jump(CpStageWorld *w);
float cp_stage_jump_height(const CpStageWorld *w);   /* the apex in metres for the player's body */
float cp_stage_safe_drop(const CpStageWorld *w); /* metres, 1.5 times mean leg length */
int cp_stage_daylight(const CpStageWorld *w);                /* permille 0 (night) .. 1000 (full day), from the world clock */
int cp_stage_creature_hidden(const CpStageWorld *w,int index); /* index 0..n-1: asleep by day, unless approached within 6 m or recently awake */
int cp_stage_creature_hunkered(const CpStageWorld *w,int index); /* a crepuscular creature curled up in the noon light */
void cp_stage_secrets_reset(CpStageWorld *w);                /* after parts_reset: shards, cave chamber and its fossil node */
void cp_stage_secrets_step(CpStageWorld *w);
int cp_stage_secrets_order(CpStageWorld *w,const CpStageInput *a,int *rc); /* 1 = a shard collect order (rc is its result) */
uint64_t cp_stage_secrets_hash(const CpStageWorld *w);
int cp_stage_secrets_json(const CpStageWorld *w,char *out,size_t cap);
float cp_stage_secrets_ground(const CpStageWorld *w,float x,float z,float h); /* heightfield height h, overridden inside the cave */
int cp_stage_in_cave(const CpStageWorld *w,float x,float z);   /* 0 outside, 1 in the passage, 2 in the chamber */
extern const char *const CP_STAGE_SHARD_LINES_EN[CP_STAGE_SHARDS],*const CP_STAGE_SHARD_LINES_ES[CP_STAGE_SHARDS],*const CP_STAGE_SHARD_NAMES[CP_STAGE_SHARDS];
/* Fixed site lives in setup.nest_x/z; C3 may replace that setup choice without changing any caller. */
typedef struct {const char *id,*source;int cap,refill,spend;} CpStageMeterDef;
typedef struct {const char *id;int part[2],level[2],diet,move,meter;} CpStageRecipeDef;
extern const CpStageMeterDef CP_STAGE_METERS[2];
extern const CpStageRecipeDef CP_STAGE_RECIPES[1];
void cp_stage_recipes_reset(CpStageWorld *w);
void cp_stage_recipes_step(CpStageWorld *w);
void cp_stage_recipe_clue(CpStageWorld *w,int source);
int cp_stage_recipe_ready(const CpStageWorld *w);
void cp_stage_meter_add(CpStageWorld *w,int meter,int amount);
int cp_stage_stone_eat(CpStageWorld *w,int target);
uint64_t cp_stage_recipes_hash(const CpStageWorld *w);
int cp_stage_recipes_json(const CpStageWorld *w,char *out,size_t cap);
int cp_stage_at_nest(const CpStageWorld *w);
int cp_stage_route_from_nest(CpStageWorld *w,float x,float z); /* read-only planner probe */
int cp_stage_can_edit(const CpStageWorld *w);          /* at the nest, or anywhere when edit_anywhere is on (never in a fight, dead or lineage lost) */
void cp_stage_set_edit_anywhere(CpStageWorld *w,int on);
int cp_stage_walkable_from_nest(const CpStageWorld *w,float x,float z);
int cp_stage_part_id(const char *id);
int cp_stage_legacy_apply(CpStageWorld *w,int diet,int part); /* the cell's legacy: starting diet (-1 keep) and one owned starter part (-1 none) */
int cp_stage_part_find(CpStageWorld *w,int part,int source);
int cp_stage_part_buy(CpStageWorld *w,int part,int kind); /* 0 part, 1 next level, 2 next tier */
int cp_stage_edit(CpStageWorld *w,const char *genome);  /* Evolve: buys what the genome adds, then cp_stage_evolve once */
int cp_stage_apply(CpStageWorld *w,const char *genome); /* free repaint/rearrange at the nest: no generation */
void cp_stage_set_tiers(CpStageWorld *w,int on);
int cp_stage_start_genome(CpStageWorld *w,const char *genome);
void cp_stage_genome_tiers(const char *body,uint8_t tiers[CB_PART_COUNT]);
int cp_stage_genome_form(const char *json,CpLineageForm *form); /* validates /4 and /5, derives profile in C */
void cp_stage_parts_reset(CpStageWorld *w);
void cp_stage_parts_kill(CpStageWorld *w,int index);
void cp_stage_parts_ally(CpStageWorld *w,int species);
void cp_stage_parts_win(CpStageWorld *w);
void cp_stage_parts_usage(CpStageWorld *w,int move,int won);
void cp_stage_parts_death(CpStageWorld *w);
void cp_stage_parts_step(CpStageWorld *w);
int cp_stage_parts_order(CpStageWorld *w,const CpStageInput *a);
uint64_t cp_stage_parts_hash(const CpStageWorld *w);
int cp_stage_parts_json(const CpStageWorld *w,char *out,size_t cap);
int cp_stage_lineage_form(CpStageWorld *w,const CpLineageForm *form,int evolve);
int cp_stage_lineage_perk(CpStageWorld *w,int kind,uint32_t serial,int amount);
int cp_stage_evolve(CpStageWorld *w,const CpLineageForm *form);
int cp_stage_cousin_generation(const CpStageWorld *w,int entity_id);
int cp_stage_species_counts_progress(const CpStageWorld *w,int entity_id);
uint64_t cp_stage_ancestry_hash(const CpStageWorld *w);
int cp_stage_lineage_export(const CpStageWorld *w,char *out,size_t cap);
int cp_stage_lineage_begin(CpStageWorld *w);
int cp_stage_lineage_award(CpStageWorld *w,int deed,uint32_t amount,uint32_t cause);
void cp_stage_lineage_tick(CpStageWorld *w,int32_t old_x,int32_t old_z);
void cp_stage_setup_default(CpStageSetup *s,uint32_t seed);
int cp_stage_reset(CpStageWorld *w,const CpStageSetup *s);
float cp_stage_height(const CpStageWorld *w,float x,float z);
float cp_stage_ground(const CpStageWorld *w,float x,float z);
/* Standing water depth at (x,z) in metres (0 on dry land); walking is blocked deeper than 0.7 m. */
float cp_stage_water_depth(const CpStageWorld *w,float x,float z);
/* Half-extent of the walkable square: 195 m for ANALYTIC/FLAT, half-2*cell for FIELD. */
float cp_stage_bound(const CpStageWorld *w);
int cp_stage_can_walk(const CpStageWorld *w,float x,float z,float nx,float nz,float radius);
/* Stable ids: player 0, wild 1..n, nest 1000, obstacles 2000+i. */
int cp_stage_order(CpStageWorld *w,const CpStageInput *input);
int cp_stage_command(CpStageWorld *w,const char *command);
/* Parses a command text into the input it stands for, touching no world: 0 or the error code (-1 invalid, -6 / -12 unknown_move). */
int cp_stage_parse(const char *text,CpStageInput *out);
const char *cp_stage_order_error(int code);
/* Moves the player may slot (parts today; learned-by-observing moves will be added here). */
uint16_t cp_stage_known_moves(const CpStageWorld *w);   /* -4 = unreachable (no walkable route within the search limit) */
/* The current GO path: copies up to cap (x,z) pairs of the remaining waypoints (path_i..n_path), returns how many. */
int cp_stage_path(const CpStageWorld *w,float *xz,int cap);
/* The walkable grid cell size used by the planner for the attached field (0 when none / nav disabled). */
float cp_stage_nav_cell(const CpStageWorld *w);
/* Fills the whole walk grid now (about a second on the 3600 m island) so that no later GO pays for it; returns the grid
 * size or 0 when there is no field. Optional: the grid also fills lazily as the planner expands cells. */
int cp_stage_nav_warm(const CpStageWorld *w);
/* Marks every event so far as seen (the Python binding does this after each observe()). */
void cp_stage_ack_events(CpStageWorld *w);
typedef struct { uint32_t tick; CpStageInput input; } CpStageLogEntry;
uint64_t cp_stage_replay(const CpStageSetup *setup,const CpStageLogEntry *log,
                         int count,uint32_t ticks,uint64_t *hashes);
/* --- FL2 nests (core/src/stage_nest.c; the walk, the fight start and the flight are in stage_world.c) --- */
/* FL4: brief values. food_left bits 0..1 = count, bit 2 = carried reed.
 * Preserves the reserved FL2 snapshot 18 layout. */
#define CP_REED_ID 3300
#define CP_EGG_ID 3300
/* FL3: egg slot 0 = 3300, FL4 reed slot 1 = 3301 in the first-loop world.
 * raid_kind: raiders use the states below; grazers use 1 as pending help.
 * raider is the party bitmask; food_left/food_x/z hold the dropped egg.
 * raid_t is the next absolute deadline (first departure, then +2400). */
enum { CP_RAID_WAIT, CP_RAID_HOME, CP_RAID_RETURN, CP_RAID_DONE, CP_RAID_GRAZER,
       CP_RAID_SPINES /* A265.4: the mound is broken and the player has spines: one raider comes for them. raid_t = the tick it is given up; -1 once it is over */ };
/* FL3 spawn profiles only: scout/guard/leader, measured by test_nest (200 seeds).
 * Exported to Godot's species metadata so tests and the game share the values. */
enum { CP_RAIDER_SCOUT, CP_RAIDER_GUARD, CP_RAIDER_LEADER, CP_RAIDER_ROLES };
CpCombatProfile cp_stage_raider_profile(int role);
int cp_stage_raider_nest(const CpStageWorld *w,int index);
int cp_stage_raid_spines(const CpStageWorld *w,int index);    /* A265.4: the raider that comes for the spined player */
int cp_stage_raid_carries(const CpStageWorld *w,int index);   /* walking home with an egg */
void cp_stage_raid_hit(CpStageWorld *w,int index);
void cp_stage_raid_win(CpStageWorld *w);
void cp_stage_raid_quit(CpStageWorld *w,int index);   /* that raider gives the sortie up */
int cp_stage_raid_motion(CpStageWorld *w,int index,float *x,float *z);
#define CP_REED_CARRIED 4
int cp_stage_grazer_nest(const CpStageWorld *w,int index);
int cp_stage_grazer_order(CpStageWorld *w,const CpStageInput *a,int *handled);
void cp_stage_grazer_reset(CpStageWorld *w);
int cp_stage_opening(const CpStageWorld *w);   /* R5: a family at home and the raiders' mound still standing: the prologue's first fights */
void cp_stage_raid_open(CpStageWorld *w);   /* R1: the prologue opens on the raid */
void cp_stage_grazer_danger(CpStageWorld *w);
void cp_stage_wild_respawn(CpStageWorld *w,int index,float x,float z);   /* A243.1: a new grazer replaces a dead member of a herd */
void cp_stage_social_forget(CpStageWorld *w,int index);                  /* A243.1: slot index is a new creature: no trust, no bond */
void cp_stage_social_nest_skill(CpStageWorld *w,int index,int skill);
int cp_stage_grazer_motion(CpStageWorld *w,int index,float *x,float *z);
void cp_stage_social_nest_trust(CpStageWorld *w,int index,int delta,int bond);
int cp_stage_nest_valid(const CpStageSetup *s);
void cp_stage_nest_reset(CpStageWorld *w);
int cp_stage_nest_gone(const CpStageWorld *w,int index);       /* wild index: a survivor of a broken nest, hidden for good */
int cp_stage_nest_fleeing(const CpStageWorld *w,int index);
int cp_stage_nest_of_target(const CpStageWorld *w,int target); /* nest index of an id 3200+k, or -1 */
int cp_stage_nest_targetable(const CpStageWorld *w,int k);
/* Loop lab song (stage_song.c). */
void cp_stage_song_reset(CpStageWorld *w);
void cp_stage_song_phrase(uint32_t seed,int id,int n,int voice_n,int fav,int count,int32_t *lanes);
int cp_stage_song_input(CpStageWorld *w,const CpStageInput *a);
void cp_stage_song_step(CpStageWorld *w);
uint64_t cp_stage_song_hash(const CpStageWorld *w);
int cp_stage_song_json(const CpStageWorld *w,char *out,size_t cap);
int cp_stage_song_fleeing(const CpStageWorld *w,int i);
int cp_stage_song_arrived(const CpStageWorld *w,int i);
int cp_stage_song_holds(const CpStageWorld *w,int i);
int cp_stage_song_pull(const CpStageWorld *w,int i);   /* an engaged creature outside the ring walks in to it */
int cp_stage_song_voice(int species,int *beat_ms,int *notes,int *fav,int *gem,int *all_gems);   /* 0: this species has no song (it keeps the old 1-4 beat UI) */
int cp_stage_song_motif(uint32_t seed,int species,int voice_n,int32_t *lanes);   /* the species' motif on a seed: its notes (0 when no song) */
void cp_stage_social_song_trust_skill(CpStageWorld *w,int i,int judgement,int skill);   /* as above for a dance step or a show-off: the liking of CP_SOC_SING / DANCE / POSE */
void cp_stage_social_song_trust(CpStageWorld *w,int i,int judgement);   /* 1 Perfect (70 % of the species' liking for song), 2 Good (40 %), through the mood factor and add_trust */
int cp_stage_player_runs(const CpStageWorld *w);   /* the player is moving at a run or sprint (not a walk): what scares grazers and timid wild */
float cp_stage_nest_reach(const CpStageWorld *w);              /* centre-to-centre distance at which the player bites */
int cp_stage_nest_order(const CpStageWorld *w,const CpStageInput *a);   /* 0 or the error code of an ATTACK on a nest */
int cp_stage_nest_in_hand(const CpStageWorld *w);              /* A265.2: the raider mound the player is breaking now (bitten once, the player near it and at it or fighting its guards), or -1 */
void cp_stage_nest_mate_bite(CpStageWorld *w,int i,int k);     /* A265.2: wild creature i, a companion, bites nest k: event NEST with by = its id */
int cp_stage_nest_bite(CpStageWorld *w,int k);                 /* -1 not ready yet, else the defender (wild index) that starts a fight, or -2 */
void cp_stage_nest_step(CpStageWorld *w);
uint64_t cp_stage_nest_hash(const CpStageWorld *w);
int cp_stage_nest_json(const CpStageWorld *w,char *out,size_t cap);   /* "[{id,kind,x,z,hp,hp_max,state,members:[ids],leader}]" */
/* --- CR-1 multi-fighter fight (core/src/stage_fight.c, stage_world.c) --- */
void cp_stage_fight_reset(CpStageWorld *w);
uint64_t cp_stage_fight_hash(const CpStageWorld *w);
uint64_t cp_stage_pointer_hash(const CpStageWorld *w);   /* A232: the CpStagePointer state, folded into the world hash only while setup.pointer is set */
int cp_stage_foe_slot(const CpStageWorld *w,int wild);       /* roster slot 0..3 of a wild index in the running fight, or -1 */
int cp_stage_foe_fighting(const CpStageWorld *w,int wild);   /* the wild index is a foe in the combat world now */
int cp_stage_group(const CpStageWorld *w,int wild);          /* the group it fights with (0 none) */
int cp_stage_fight_json(const CpStageWorld *w,char *out,size_t cap);
/* --- A108 pack (core/src/stage_pack.c; follow and fight in stage_world.c) --- */
void cp_stage_pack_reset(CpStageWorld *w);
int cp_stage_family(const CpStageWorld *w,int index);
void cp_stage_family_hatch(CpStageWorld *w);
int cp_stage_pack_add(CpStageWorld *w,int index);      /* wild index into the first free slot (0..2), or -1 (full, dead, already in) */
void cp_stage_first_friend(CpStageWorld *w,int index);   /* A263.3: joins at once; a full pack sends its farthest sibling home */
void cp_stage_pack_remove(CpStageWorld *w,int index);  /* broken bond, death, anything: frees the slot (no event) */
void cp_stage_pack_clear(CpStageWorld *w);             /* evolve */
int cp_stage_pack_slot(const CpStageWorld *w,int index);   /* slot of a wild index or -1 */
int cp_stage_pack_count(const CpStageWorld *w);
int cp_stage_pack_fighting(const CpStageWorld *w,int index);   /* the wild index is a companion in the running fight */
int cp_stage_fighter_id(const CpStageWorld *w,int combat_index);   /* world id of a combat fighter: 0 player, 1..n wild, -1 none; the one place combat and stage indices meet */
uint64_t cp_stage_pack_hash(const CpStageWorld *w);
int cp_stage_pack_json(const CpStageWorld *w,char *out,size_t cap);   /* "[{id,slot,mode,hp}]" of the occupied slots */
/* --- C2 social layer (core/src/stage_social.c) --- */
typedef struct { const char *name; int windup,active,recovery; float range; float stamina; } CpStageSkill;
extern const CpStageSkill CP_STAGE_SKILLS[CP_SOC_COUNT];   /* sing, dance, charm, pose */
extern const char *const CP_STAGE_ITEM_NAMES[CP_ITEM_COUNT];  /* plant, fruit, meat, bone */
typedef struct { const char *id,*trait; int move; const char *observe[CP_SOC_CHAIN_ITEMS]; } CpStageChain;
extern const CpStageChain CP_STAGE_CHAINS[CP_SOC_SPECIES];  /* one A22 chain per species; move = combat move id it teaches */
int cp_stage_social_relationship(const CpStageWorld *w,int index);   /* CP_REL_* of wild creature index 0..n-1 */
/* Preference memory: 0 = not tried, 1 = liked, -1 = disliked. k 0..3 a skill, 4..7 a gift. Refuses (0) a species or k out of range. */
int cp_stage_social_pref(const CpStageWorld *w,int species,int k);
int cp_stage_social_beat_in(const CpStageWorld *w,int index);        /* ticks until that creature's next beat */
int cp_stage_social_hostile(const CpStageWorld *w,int index);        /* would it attack the player now */
int cp_stage_social_species_present(const CpStageWorld *w);          /* distinct species in the world */
int cp_stage_social_species_resolved(const CpStageWorld *w);
/* Gives items (tests, pickups later) / spends DNA. Spend returns 0 or -1 if the balance is too low; dna_total never changes. */
int cp_stage_social_give(CpStageWorld *w,int item,int count);
int cp_stage_social_spend(CpStageWorld *w,int amount);
int cp_stage_social_set_diet(CpStageWorld *w,int diet);               /* CP_DIET_*; the body's diet (from the genome later) */
int cp_stage_social_carcass_meat(const CpStageWorld *w,int index);    /* bites left in the dead creature's carcass */
/* internal hooks used by stage_world.c */
int cp_stage_social_order_check(CpStageWorld *w,const CpStageInput *a);
void cp_stage_social_step(CpStageWorld *w);
void cp_stage_social_on_fight(CpStageWorld *w,int index);
void cp_stage_social_on_kill(CpStageWorld *w,int index);
void cp_stage_social_recruit_reward(CpStageWorld *w,int index);
int cp_stage_social_shielded(const CpStageWorld *w,int index);   /* the player is offering a gift: it does not engage */
int cp_stage_social_pacified(const CpStageWorld *w,int index);   /* bonded, allied, calmed or driven off: not hostile */
int cp_stage_social_leaving(const CpStageWorld *w,int index);
uint64_t cp_stage_social_hash(const CpStageWorld *w);
void cp_stage_social_reset(CpStageWorld *w);
float cp_stage_social_reach(const CpStageWorld *w,const CpStageInput *a);   /* centre-to-centre distance at which the player stops walking */
int cp_stage_social_json(const CpStageWorld *w,char *out,size_t cap);                     /* the "social" object of world-2 */
int cp_stage_social_creature_json(const CpStageWorld *w,int index,char *out,size_t cap);  /* extra fields of a nearby creature, starts with a comma */
int cp_stage_social_carcass_json(const CpStageWorld *w,int index,char *out,size_t cap);  /* meat/edible of a carcass entry, starts with a comma */
int cp_stage_social_event_json(const CpStageEvent *e,char *out,size_t cap);               /* bytes, 0 when not a social event */
int cp_stage_social_parse(const char *text,CpStageInput *out,int *rc);   /* 1 = was a social command (rc is its result), 0 = not one */
int cp_stage_social_legal(const CpStageWorld *w,int verb);               /* the verb is worth listing in legal_verbs */
/* --- debug ops (PLAN-devtools step 4): the only way the dev tools change the simulation --- */
enum { CP_STAGE_DBG_TELEPORT=1, CP_STAGE_DBG_SPAWN, CP_STAGE_DBG_KILL, CP_STAGE_DBG_HEAL,
       CP_STAGE_DBG_CLOCK, CP_STAGE_DBG_FLAGS, CP_STAGE_DBG_PARAM, CP_STAGE_DBG_GRANT,
       CP_STAGE_DBG_BARE /* the player's spines are looks again: the same fight with and without them (fight_stress.gd) */ };
enum { CP_STAGE_FLAG_GOD=1, CP_STAGE_FLAG_AI_OFF=2, CP_STAGE_FLAG_INF_STAMINA=4, CP_STAGE_FLAG_JOIN_NOW=16 /* tests: companions join with no reaction delay */,
       CP_STAGE_FLAG_NO_FACEOFF=32 /* tests: a fight starts under the old rules (no lock-on, today's FLED edge rule); the face-off baseline of tests/test_faceoff.c */,
       CP_STAGE_FLAG_SONG_CALM=64 /* the loop lab: a Rondo in sight stays and faces the player (walker or not) until it is scared; stage_song.c */ };
/* TELEPORT id x z | SPAWN a=species x z | KILL id | HEAL id x=hp z=stamina (negative = max) | CLOCK a=tick |
 * FLAGS a=mask (INF_STAMINA: at tick end the player's stamina, in a fight too, returns to its max and run_stamina to 1000; hp is never touched) | PARAM a=index into CP_STAGE_PARAMS v=value (clamped) |
 * GRANT a=part id (catalogue index) or -1 for every part: discovered and owned at level >= 1 (dev builds: a creature made in the creator
 * keeps all its parts, and the nest ownership checks accept them); v=1: only discovered, still to be paid (tests of the nest's prices). id 0 = player, 1..n = wild. */
typedef struct { int32_t op,id,a; float x,z,v; } CpStageDebug;
typedef struct { uint32_t tick; CpStageDebug d; } CpStageDebugEntry;
/* 0 on success, <0 and nothing changed otherwise (text: cp_stage_debug_error). Recomputes w->hash. */
int cp_stage_debug(CpStageWorld *w,const CpStageDebug *d);
const char *cp_stage_debug_error(int code);
typedef struct { const char *name,*group; size_t offset; float min,max; } CpStageParam;
extern const CpStageParam CP_STAGE_PARAMS[];
extern const int CP_STAGE_PARAM_COUNT;
/* Replay from a setup (snapshot NULL) or from a snapshot, with orders and debug ops; entries carry absolute
 * world ticks. Per tick: debug ops, then the order input, then the step. */
uint64_t cp_stage_replay_ex(const CpStageSetup *setup,const uint8_t *snapshot,size_t snap_len,const CpStageField *field,
                            const CpStageLogEntry *log,int count,const CpStageDebugEntry *dbg,int dbg_count,
                            uint32_t ticks,uint64_t *hashes);
/* Input log v4/v5: bit 0 of `on` is the run toggle of a tick (the sprint latch since CP_STAGE_VERSION 5), bit 1 (v5) a jump requested that tick (cp_stage_jump after set_run), bit 2 (v5) Alt held (cp_stage_set_walk after set_run). Run toggle (`on` 0/1, applied with cp_stage_set_run after that tick's debug ops, before its order and
 * step, as the Godot session does). Entries carry absolute world ticks, ascending. cp_stage_replay_ex is this with no run entries. */
typedef struct { uint32_t tick; int32_t on; } CpStageRunEntry;
uint64_t cp_stage_replay_run(const CpStageSetup *setup,const uint8_t *snapshot,size_t snap_len,const CpStageField *field,
                             const CpStageLogEntry *log,int count,const CpStageDebugEntry *dbg,int dbg_count,
                             const CpStageRunEntry *runs,int run_count,uint32_t ticks,uint64_t *hashes);
uint64_t cp_stage_step(CpStageWorld *w,const CpStageInput *input);
uint64_t cp_stage_hash(const CpStageWorld *w);
/* Returns bytes excluding NUL, or -1 on insufficient capacity. */
int cp_stage_observe(const CpStageWorld *w,char *out,size_t cap);   /* schema "world-2" */
int cp_stage_observe_v(const CpStageWorld *w,char *out,size_t cap,int version);   /* 1 = the old "world-1" text, 2 = world-2 */
/* --- snapshot / restore (PLAN-devtools step 3) ---
 * A snapshot is a 48-byte little-endian header ("CPSTAGE\0", snapshot version, CP_STAGE_VERSION, layout
 * fingerprint, payload bytes, 0, field hash, state hash) followed by a raw copy of the POD world up to
 * (not including) `field`. Restore validates everything in the order of the error codes below and leaves the
 * world untouched on failure. */
enum { CP_STAGE_SNAP_OK=0, CP_STAGE_SNAP_ERR_MAGIC=-1, CP_STAGE_SNAP_ERR_FORMAT=-2,
       CP_STAGE_SNAP_ERR_ENGINE=-3, CP_STAGE_SNAP_ERR_LAYOUT=-4, CP_STAGE_SNAP_ERR_SIZE=-5,
       CP_STAGE_SNAP_ERR_FIELD=-6, CP_STAGE_SNAP_ERR_HASH=-7 };
size_t cp_stage_world_size(void);
size_t cp_stage_snapshot_size(void);
uint64_t cp_stage_layout(void);
int cp_stage_snapshot(const CpStageWorld *w,uint8_t *out,size_t cap);   /* bytes written, or ERR_SIZE */
int cp_stage_restore(CpStageWorld *w,const uint8_t *in,size_t len,const CpStageField *field);
const char *cp_stage_snapshot_error(int code);
/* Attaches (or with NULL detaches) the island heights. Call before cp_stage_reset in FIELD mode. */
int cp_stage_attach_field(CpStageWorld *w,const CpStageField *f);
/* A save from before the giant (same format, one obstacle less) gets it: 1 added, 0 it was there already, <0 not possible (bad place, no room, or a fight is on in that very spot). A body that
 * stands where it now stands is put beside its reach, on the nest's side. Call it between a restore and the first tick. */
int cp_stage_giant_add(CpStageWorld *w,float x,float z,float r);
#endif
