/* cpore - creature-stage combat core (P2, DESIGN.md G16/G18/G23/G36, Q24/Q52).
 *
 * A self-contained, deterministic, tick-based fight simulation: N creatures
 * on a flat 2-D arena with an optional height function, a fixed 10 Hz tick,
 * moves as a const data table, the counter matrix as a const rule table,
 * id-targeted verbs for agents and a per-tick FNV-1a state hash.
 *
 * Determinism contract (what makes native == WASM possible, see COMBAT.md):
 *   - float arithmetic only through + - * / and sqrtf (all IEEE-exact); no
 *     sin/cos/atan2/exp/pow anywhere in the sim. Trig-like constants are
 *     literals or come from a small polynomial (cb_cos in combat.c).
 *   - no fast-math, -ffp-contract=off (Makefile).
 *   - RNG is the existing CpRng, one stream per subsystem, seeded from the
 *     world seed; the streams are part of the hashed state.
 *   - the hash is over a canonical little-endian serialisation of the state
 *     fields, never raw struct memory.
 *
 * Depends on libc/libm only (sqrtf) and on cpore.h for CpRng. */
#ifndef CPORE_COMBAT_H
#define CPORE_COMBAT_H

#include <stdint.h>
#include <stddef.h>
#include "cpore/cpore.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ---- tick, limits, world constants ---- */
#define CB_HZ             10
#define CB_DT             0.1f          /* seconds per tick                    */
#define CB_MAX_CREATURES  8
#define CB_MAX_HILLS      3
#define CB_MAX_EVENTS     64            /* per tick; extra events are dropped  */
#define CB_ARENA_W        40.0f         /* arena is [0,W] x [0,H] metres       */
#define CB_ARENA_H        40.0f
#define CB_RADIUS         0.6f          /* default body radius, metres         */
#define CB_RADIUS_CM      60            /* same default, integer centimetres   */
#define CB_RADIUS_CM_MIN  40            /* clamp for a non-default radius      */
#define CB_RADIUS_CM_MAX  400
#define CB_PART_MAX_LEVEL 5

/* ---- moves (data table, see CP_COMBAT_MOVES) ---- */
enum {
    CB_BITE = 0,
    CB_CHARGE,
    CB_GUARD,
    CB_SPIT,
    CB_TAIL_STRIKE,
    CB_DODGE,
    CB_CLAW_SWIPE, CB_PECK, CB_POUNCE, CB_QUILL_VOLLEY, CB_ROAR, CB_STOMP,
    CB_CURL_UP, CB_SPINE_VOLLEY,
    CB_FLAME,         /* first-quest: the fire gland's cone (core/src/combat.c); after the 14 tourney moves */
    CB_MOVE_COUNT
};
#define CB_MOVE_NONE  (-1)

/* move roles (docs/COMBAT-MOVES.md): colour in the UI and place in the loadout */
enum { CB_ROLE_BASIC = 0, CB_ROLE_ENGAGE, CB_ROLE_POKE, CB_ROLE_CONTROL, CB_ROLE_DEFENCE,
       CB_ROLE_SIGNATURE, CB_ROLE_COUNT };
const char *cp_combat_role_name(int role);

/* statuses a move can apply */
enum { CB_ST_NONE = 0, CB_ST_STUN, CB_ST_BLEED, CB_ST_SLOW, CB_ST_FEAR, CB_ST_KNOCKDOWN, CB_ST_BURN, CB_ST_COUNT };

/* move flags */
#define CB_F_RANGED   0x01   /* hit-scan along the facing: nearest enemy in the ray   */
#define CB_F_DASH     0x02   /* moves the user (reach metres, spread over active ticks)*/
#define CB_F_DIR      0x04   /* dash direction comes from the order's `dir`            */
#define CB_F_SELF     0x08   /* defensive: deals no hit, not an `attack` target move   */
#define CB_F_GUARD    0x10   /* while active, shields the frontal arc (see counters)   */
#define CB_F_EVADE    0x20   /* while active, dodge rule applies to incoming hits      */
#define CB_F_SWEEP    0x40   /* hits every enemy in reach/arc, once each; else first   */
#define CB_F_NO_WATER 0x80   /* unavailable while the creature is in water             */

/* which profile part gates a move */
enum { CB_PART_NONE = 0, CB_PART_MOUTH, CB_PART_CHARGE, CB_PART_SPIT,
       CB_PART_TAIL, CB_PART_GUARD, CB_PART_CLAW, CB_PART_BEAK, CB_PART_LEGS,
       CB_PART_QUILL, CB_PART_THROAT, CB_PART_HEAVY, CB_PART_ROCK, CB_PART_BACKSPINE, CB_PART_FIRE, CB_PART_COUNT };

typedef struct {
    const char *name;
    uint8_t  windup, active, recovery;  /* ticks                                 */
    float    reach;                     /* m: user centre -> target surface;
                                           for dashes: distance travelled        */
    float    arc;                       /* rad, full cone width (guard: shielded
                                           frontal cone)                         */
    float    stamina;                   /* cost at level 1, paid when it starts  */
    float    damage;                    /* at level 1                            */
    uint8_t  status;                    /* CB_ST_*                               */
    uint8_t  status_ticks;
    uint8_t  flags;                     /* CB_F_*                                */
    uint8_t  part;                      /* CB_PART_*                             */
    uint8_t  role;                      /* CB_ROLE_*                             */
    uint8_t meter_cost, max_targets; /* calcium cost; 0 means normal target rules */
    uint16_t cooldown;                  /* ticks before the move can start again,
                                           counted from the tick it starts; 0 = none */
} CpCombatMove;

extern const CpCombatMove CP_COMBAT_MOVES[CB_MOVE_COUNT];

/* ---- counter matrix (data table, see CP_COMBAT_COUNTERS) ----
 *
 * Rules are looked up when a hit lands: first matching row wins. A row
 * matches when the attacker's move is `attack` (-1 = any), the defender is
 * currently in move `defend` in one of the phases in `phases`, the hit's
 * centre-to-surface gap is <= max_gap (0 = any) and, for guard moves, the
 * attacker is inside the defender's shielded cone. */
enum {
    CB_EFF_AVOID = 1,   /* hit avoided; defender pays `stamina` (flat) or is hit
                           normally if it cannot pay; on success release defence
                           and stagger attacker `ticks`                         */
    CB_EFF_NEGATE,      /* damage x mult (0 negates); defender pays damage x
                           `stamina` / guard factor, or the guard breaks; on success
                           release defence and stagger attacker `ticks`         */
    CB_EFF_REDUCE,      /* damage x mult, status suppressed; same block/riposte rule */
    CB_EFF_BREAK,       /* damage x mult, defender's move cancelled, defender
                           pays `stamina` flat (to 0) and is staggered `ticks`   */
    CB_EFF_PIERCE,      /* reduced damage, status retained, no riposte */
    CB_EFF_INTERRUPT    /* damage x mult, defender's move cancelled, defender
                           staggered `ticks`; also cancels the defender's own
                           hit in the same tick                                  */
};
#define CB_PH_BIT(p)  (1u << (p))

typedef struct {
    int8_t   attack, defend;     /* move ids; attack may be -1 (wildcard)       */
    uint8_t  phases;             /* mask of CB_PH_BIT(defender phase)           */
    uint8_t  effect;             /* CB_EFF_*                                    */
    uint8_t  ticks;              /* stagger: attacker on block/avoid, else defender    */
    float    max_gap;            /* 0 = no limit                                */
    float    mult;               /* damage multiplier                           */
    float    stamina;            /* see CB_EFF_*                                */
} CpCombatCounter;

extern const CpCombatCounter CP_COMBAT_COUNTERS[];
extern const int             CP_COMBAT_N_COUNTERS;

/* ---- phases ---- */
enum { CB_PH_IDLE = 0, CB_PH_WINDUP, CB_PH_ACTIVE, CB_PH_RECOVERY };

/* ---- profile: what a creature is made of (a projection of its genome) ---- */
typedef struct {
    uint8_t mouth, charge, spit, tail, guard;   /* part levels 0..5            */
    float   hp, stamina, speed;                 /* base hp, stamina pool, m/s  */
    /* Centimetres. 0 and CB_RADIUS_CM both mean the literal CB_RADIUS.
     * The canonical hash writes this field only when it is neither, so
     * default-radius worlds stay bit-identical to the golden logs.
     * 60*0.01f is not bit-identical to 0.6f; do not recompute the default. */
    uint16_t radius_cm;
    uint8_t extra[8]; /* claw, beak, strong legs, quills, throat, heavy legs, rock, back spines */
    uint8_t carnivore; /* derived from genome mouths, not host diet */
    /* The fire gland level (0 = none). Last member, written to the hash only when nonzero, so positional
     * initialisers and every existing hash stay as they were. */
    uint8_t fire;
    uint16_t grip_traits; /* A59: genome-derived contact adaptations */
    uint8_t grip_legs;    /* actual ground contacts; 0 uses stage legs */
} CpCombatProfile;

/* Resolved metres. Default values return the CB_RADIUS literal. */
static inline float cp_combat_body_radius(const CpCombatProfile *p)
{
    if (!p || p->radius_cm == 0 || p->radius_cm == CB_RADIUS_CM) return CB_RADIUS;
    return (float)p->radius_cm * 0.01f;
}

void  cp_combat_profile_default(CpCombatProfile *p);   /* all parts 2, 100/100/4 */
int   cp_combat_part_level(const CpCombatProfile *p, int part);
/* damage and stamina after part-level scaling (0 if the part is missing) */
float cp_combat_move_damage(const CpCombatProfile *p, int move);
float cp_combat_move_stamina(const CpCombatProfile *p, int move);

/* ---- loadout (A21): four attack slots on keys 1-4 ----
 * Guard and dodge are always available and never sit in a slot. `known` is a
 * bitmask over move ids (bit = 1 << move): what the creature may slot. A slot
 * holds a move id or CB_MOVE_NONE. `sig_slot` is the slot (0..3) reserved for a
 * Signature move, or -1 while no signature is unlocked (a Signature move can
 * only sit in that slot, and that slot holds nothing else). `custom` is set by
 * the first successful cp_combat_loadout_set and gates what is hashed, so a
 * default loadout leaves every existing hash unchanged. */
#define CB_LOADOUT_SLOTS 4
typedef struct {
    int8_t   slot[CB_LOADOUT_SLOTS];
    int8_t   sig_slot;
    uint8_t  pad;
    uint16_t known;
} CpCombatLoadout;

/* Moves whose part level is > 0 (hook: learned-by-observing moves will be OR-ed in by the caller). */
uint16_t cp_combat_known_default(const CpCombatProfile *p);
/* Default loadout: the known attack moves in table order (bite, charge, spit, tail_strike). */
void     cp_combat_loadout_default(CpCombatLoadout *lo, const CpCombatProfile *p);
/* slot 0..3, move id or CB_MOVE_NONE to empty it. Returns CB_OK or CB_ERR_BAD_SLOT / CB_ERR_UNKNOWN_MOVE /
 * CB_ERR_NOT_KNOWN; a rejected call changes nothing. A move already in another slot is moved. */
/* A62/A69 starting loadout: bite, pounce, acid spit, roar (those the body can use), then any other known move in table order.
 * Dodge and guard are never in a slot. A body that cannot pounce or roar keeps the table-order moves in the gaps. */
void     cp_combat_loadout_starter(CpCombatLoadout *lo, const CpCombatProfile *p);
int      cp_combat_loadout_is_default(const CpCombatLoadout *lo, const CpCombatProfile *p);
int      cp_combat_loadout_set(CpCombatLoadout *lo, int slot, int move);
/* slot holding the move, or -1 */
int      cp_combat_loadout_slot_of(const CpCombatLoadout *lo, int move);

/* ---- verbs (what agents say) ---- */
enum {
    CB_V_IDLE = 0,
    CB_V_APPROACH,   /* target: walk until the surface gap <= CB_APPROACH_GAP     */
    CB_V_ATTACK,     /* target + move: close in, face, launch, carry through      */
    CB_V_GUARD,      /* raise the guard once                                      */
    CB_V_DODGE,      /* dir: 0 forward, then clockwise in 45 deg steps (2 = right,
                        4 = back, 6 = left)                                       */
    CB_V_FLEE,       /* target: sprint away until far, or CB_FLEE_TICKS elapsed   */
    CB_V_MOVE,       /* dir=-1: quantised heading_x/y; 0..7: legacy replay octants */
    CB_V_COUNT
};

typedef struct {
    uint8_t verb;
    int8_t  move;     /* attack                                                   */
    int8_t  target;   /* creature id                                              */
    int8_t  dir;      /* dodge                                                    */
    int16_t heading_x, heading_y; /* MOVE with dir=-1; nonzero vector */
    uint8_t hold;     /* A74/A75: spit charged glob/lob; roar set B bellow in stride; ignored by other moves */
} CpCombatAction;

/* order() return codes (readable text via cp_combat_order_error) */
enum {
    CB_OK = 0,
    CB_ERR_BAD_ID = -1,        /* no such creature                              */
    CB_ERR_DEAD = -2,          /* the creature is dead                          */
    CB_ERR_BAD_VERB = -3,
    CB_ERR_BAD_TARGET = -4,    /* missing, self, or not a creature              */
    CB_ERR_BAD_MOVE = -5,      /* not an attack move                            */
    CB_ERR_UNAVAILABLE = -6,   /* profile lacks the part, or wrong medium       */
    CB_ERR_BAD_DIR = -7,
    CB_ERR_ON_COOLDOWN = -8,   /* the move is recharging                        */
    CB_ERR_NOT_EQUIPPED = -9,  /* attack move is not in the loadout             */
    CB_ERR_BAD_SLOT = -10,     /* slot must be 0..3 (text: 1..4); signature rules */
    CB_ERR_NOT_KNOWN = -11,    /* loadout: the creature does not know the move  */
    CB_ERR_NO_METER = -25,
    CB_ERR_UNKNOWN_MOVE = -12  /* loadout: not an attack move id                */
};
const char *cp_combat_order_error(int code);

#define CB_APPROACH_GAP  0.6f   /* surface gap that ends `approach`              */
#define CB_FLEE_DONE_GAP 14.0f
#define CB_FLEE_TICKS    50

/* ---- creature ---- */
enum { CB_GROUND = 0, CB_WATER = 1 };

typedef struct {
    uint8_t  alive, medium, team;
    CpCombatProfile prof;
    uint8_t tiers[CB_PART_COUNT]; /* P4 form modifiers, absent at T0 */
    float    x, y;              /* position, m                                    */
    float    fx, fy;            /* facing, unit vector                            */
    float    hp, stamina;

    /* current move */
    int8_t   move;              /* CB_MOVE_NONE when none                         */
    uint8_t  phase;             /* CB_PH_*                                        */
    uint8_t  ptick, plen;       /* tick index within the phase, phase length      */
    uint8_t  hit_mask;          /* creatures this use already hit (bit per id)    */
    float    dash_x, dash_y;    /* unit dash direction of the current move        */

    /* statuses and stamina bookkeeping, in ticks */
    uint8_t  stun_t, bleed_t, slow_t, since_spend;
    uint8_t fear_t, fear_src, calcium, mineral;
    uint16_t volleys;
    int8_t   bleed_src;         /* who gets credit for the bleed damage, -1 none  */
    uint8_t  burn_t;            /* ticks of burning left (hashed only while nonzero) */
    int8_t   burn_src;          /* who gets credit for the burn damage, -1 none     */

    CpCombatLoadout lo;         /* hashed only when not the default                      */
    uint16_t cd[CB_MOVE_COUNT]; /* ticks left before each move can start again; hashed
                                   only while any is nonzero                        */

    /* standing order */
    uint8_t  verb, verb_move, verb_started;
    int8_t   verb_target, verb_dir;
    uint8_t  verb_ticks;
    int16_t heading_x, heading_y; /* hashed only for vector MOVE */

    /* bookkeeping (hashed; the tourney reads these) */
    float    dmg_dealt, dmg_taken, stamina_spent;
    int32_t  hits, hits_taken, blocked, dodged, interrupted, kills;
    int32_t  died_tick;         /* -1 while alive                                 */

    /* A72/A74 context attacks. Everything here is inert (zero, unhashed) unless `ctx_on` is set, so the arena duels, the tourney
     * and their goldens keep their numbers; the stage turns it on for the player. */
    uint8_t  ctx_on;            /* opt-in: pressed attacks pick a variant by distance and speed                     */
    uint8_t  vctx, vhold;       /* context (CB_CTX_*) and hold picked when the attack order was given               */
    uint8_t  mctx, mhold;       /* the same, for the move that is running (0 = a plain move)                         */
    uint8_t  over_t;            /* ticks of overshoot / wide turn left after a moving attack                        */
    float    mspd;              /* speed (m/s) the moving attack carries: set at launch, decays per tick            */
    float    kbx, kby;          /* knockback velocity (m/s), decays per tick                                       */
    float    spd, vx, vy;       /* derived each tick from the displacement (m/s); not hashed                        */

    /* A164 face-off (faceoff-2, docs/plans/faceoff.md). Everything here is inert (zero, unhashed) unless `fo_on` is set, so the arena
     * duels, the tourney and the combat-* goldens keep their numbers; the stage turns it on for every fighter. */
    uint8_t  fo_on;             /* opt-in: lock-on facing, strafe/hold movement, committed attacks (wind-up, lunge, recovery)      */
    int8_t   lock;              /* the creature this one faces (-1 none); the stage sets it every tick                           */
    uint8_t  fo_mode;           /* CB_FO_*: what the last tick's movement was (observation)                                       */
    uint8_t  hurt_t;            /* ticks since the last hit it took (saturates at 250)                                           */
    uint8_t  back_t;            /* ticks the back order and the sprint have been held together                                    */
    uint8_t  ret_t;             /* ticks left of the hurt retreat step                                                             */
    uint8_t  lost_t;            /* stage: ticks the surface gap to its foe has been beyond the lock range                          */
    float    circle_gap;        /* the surface gap a strafe holds, latched when the strafe starts                                  */
    float    lunge_x, lunge_y;  /* the lunge line: the facing at the last wind-up tick                                             */
    float    lk_c, lk_s;        /* cos/sin of the lock turn per tick (derived at enable: not hashed)                              */
    /* Pointer mode (A232, pointer-1, snapshot 25). Inert (zero, unhashed) unless `pt_on` is set; the stage sets it for the player when setup.pointer is on. */
    uint8_t  pt_on;             /* opt-in: a heading moves the player in the world direction asked (free movement), the bite carries a hold level   */
    uint8_t  pt_lvl;            /* heavy-bite level 0..CB_PT_HEAVY_MAX of the standing bite order                                                   */
    uint8_t  pt_mlvl;           /* the level of the bite that is running (0 when none): the damage and the recovery read this                      */
} CpCombatCreature;

/* ---- A164 face-off rules (starting values, checked by tests/test_faceoff.c) ---- */
enum { CB_FO_FREE = 0, CB_FO_HOLD, CB_FO_CIRCLE, CB_FO_FLEE };
enum { CB_FOB_GRAPPLE = 0, CB_FOB_STRIKE, CB_FOB_CIRCLE, CB_FOB_RUNIN };   /* spacing bands by surface gap (docs/plans/faceoff.md section 2) */
#define CB_FO_TURN_RAD     0.4f   /* lock turn per tick for a 0.6 m body (4 rad/s); bigger bodies x sqrt(0.6 / r)               */
#define CB_FO_WINDUP_COS   0.98877108f   /* cos/sin(0.15 rad): the turn per tick that is left in a wind-up (1.5 rad/s)         */
#define CB_FO_WINDUP_SIN   0.14943813f
#define CB_FO_WINDUP_RAD   0.15f         /* the same turn per tick, in radians (A222 scales it for a longer bite wind-up)                 */
#define CB_FO_BASE_WINDUP  3             /* the bite's own wind-up: the tracking budget CB_FO_WINDUP_RAD x this is kept at any length    */
#define CB_FOE_BITE_WINDUP 6             /* A222: ticks a foe's bite winds up under the face-off (600 ms); starting value, tests/test_faceoff.c and the beat card */
#define CB_FOE_BITE_DAMAGE 1.55f          /* A223: damage factor of a foe's face-off bite (starting value, the bands of tests/test_pack.c and tests/test_faceoff.c decide it) */
#define CB_FO_CIRCLE_K     0.5f   /* a strafe moves at this x the run speed                                                      */
#define CB_FO_DEAD         0.3f   /* heading components under this are not an order                                              */
#define CB_FO_GAP_K        1.0f   /* radial correction of a strafe, m/s per metre off its gap                                    */
#define CB_FO_GRAPPLE_GAP  0.5f
#define CB_FO_STRIKE_K     1.1f   /* strike band = to this x the reach of the basic move                                         */
#define CB_FO_CIRCLE_GAP   6.0f   /* circle band to here; beyond is the run-in (the A72/A74 far contexts)                         */
#define CB_FO_HURT_TICKS   5      /* S within this many ticks of a hit is a hurt retreat                                          */
#define CB_FO_RETREAT_M    1.0f   /* metres of a hurt retreat, over CB_FO_RETREAT_TICKS                                          */
#define CB_FO_RETREAT_TICKS 4
#define CB_FO_FLEE_BACK    5      /* S + sprint held this long turns into a flee                                                 */
#define CB_FO_OVER         3      /* ticks of overshoot after a moving attack, decelerating                                      */
#define CB_FO_LOCK_RANGE   24.0f  /* the lock breaks when the surface gap stays above this ...                                   */
#define CB_FO_LOST_TICKS   10     /* ... for this many ticks                                                                      */

/* Face-off override of a move: lunge metres (< 0: the move's own reach), recovery ticks (0: own), wind-up ticks (0: own). Used only under fo_on. */
typedef struct { float lunge_m; uint8_t recovery, windup; } CpFaceoffMove;
extern const CpFaceoffMove CP_FACEOFF_MOVES[];

/* A222 dev knob (clamped 1..12, default CB_FOE_BITE_WINDUP): the wind-up of a bite thrown under the face-off by any fighter that is not the stage's player. Process-wide, not in the snapshot. */
void cp_combat_set_foe_bite_windup(int ticks);
int cp_combat_foe_bite_windup(void);
/* A223 amendment (docs/briefs/first-loop-5-bite-lever-result.md): raiders (the nest raiders of FL3) are exempt from the A223 factor: their bite does x1.0, the other foes keep it.
 * There is no per-fighter raider flag (a new CpCombatCreature field would change the snapshot layout), so the stage marks the raider profile with this charge level
 * (cp_stage_raider_profile) and cp_combat_is_raider_profile() reads it. No wild species has charge above 1. */
#define CB_RAIDER_CHARGE 5
/* A265.4: a body that carries a part marked "thorns" in parts.json hurts what bites it. The mark is a bit of the profile's contact traits (grip_traits), set by the genome projection in C
 * (stage_genome.c thorns_part) and taken off a species' authored body (cpore_world.cpp grip_profile): no field, no snapshot change. */
#define CB_TRAIT_THORNS 64
#define CB_THORNS_K 0.3f          /* of the bite it gave: STARTING VALUE (A265.4) */
#define CB_THORNS_MIN 3.f         /* and never less than this: STARTING VALUE (A265.4) */
#define CB_MOVE_THORNS (-2)       /* the move of its hit event: a = the spined body, b = the biter (-1 is a dash) */
#ifndef CB_PT_GUARD_HIT_K
#define CB_PT_GUARD_HIT_K 0.32f           /* A265.2: a guard's or the leader's hit on the pointer-mode player: at x1.0 one lunge took 51 of 100 hp and half of the first visits to the mound ended in death. STARTING VALUE: combat_pass_test.gd part=mound (a first-timer dies in 11 of 180 runs; 3 to 15 % is asked; 0.55 gave 59 of 180) */
#endif
int cp_combat_is_raider_profile(const CpCombatProfile *p);
/* A265.1 (combat pass): the raiders' scout, the thief of the first fight, teaches the dodge. As a foe it only bites, and each bite is a long, clear warning: 15 ticks the first time in a
 * fight, 10 after that (starting values, godot/game/tests/combat_pass_test.gd part=thief). A heavy bite or a dash through it lands but does not break the warning (the bite still
 * comes), so there is always one bite to dodge. Its profile is a raider's with this radius, as FL1 marks it; no field is added. */
#define CB_SCOUT_RADIUS_CM    42
#define CB_SCOUT_FIRST_WINDUP 15
#define CB_SCOUT_BITE_WINDUP  10
int cp_combat_is_scout_profile(const CpCombatProfile *p);
/* 1 until the scout has begun its first bite of this fight, and while any bite of its is on the way: the pack stands back that long */
int cp_combat_scout_warns(const CpCombatCreature *c);
/* A223 dev knob (clamped 0.1..5, default CB_FOE_BITE_DAMAGE): the damage factor of the same bite. Process-wide, not in the snapshot. */
void cp_combat_set_foe_bite_damage(float k);
float cp_combat_foe_bite_damage(void);

/* ---- A232 pointer mode (starting values, checked by tests/test_pointer.c) ---- */
#define CB_PT_REACH_M      2.5f   /* a pointer-mode player is "outside reach" when every engaged foe's surface is farther than this (m)                  */
#define CB_PT_ESCAPE_K     1.1f   /* outside reach the player moves at this x the fastest engaged foe's chase speed, never below its own sprint        */
#define CB_PT_HEAVY_MAX    6      /* heavy bite: hold level 1..6 (0 = the plain bite)                                                                    */
#define CB_PT_HEAVY_DMG    2.0f   /* damage x at level 6, linear from x1 at level 0: x (6 + level) / 6                                                   */
#define CB_PT_HEAVY_REC    2      /* recovery ticks added at level 6, linear: + (level + 1) / 3 (3 -> 5 ticks)                                           */
/* the damage factor and the extra recovery ticks of a heavy bite level (0..CB_PT_HEAVY_MAX) */
float cp_combat_heavy_dmg_k(int level);
int   cp_combat_heavy_recovery(int level);
/* A232 dash (pointer-2): starting values from the lab (data/tunables/pointer.json, move-dash brief); tests/test_pointer.c checks them. A level 0..CB_PT_HEAVY_MAX dash covers
 * 5 m (level 0, 2 active ticks) to 8 m (level 6, 3 active ticks), linear in level, 3 ticks from level 3 up; damage 12 to 18 the same way; the first CB_PT_DASH_INVULN ticks cannot be hit.
 * A dashing body is a combat creature with move NONE, phase ACTIVE (a stagger is phase RECOVERY), ptick = ticks done, plen = ticks in all, pt_mlvl = the level, dash_x/dash_y = its unit direction. */
#define CB_PT_DASH_LEN0    5.0f
#define CB_PT_DASH_LEN6    8.0f
#define CB_PT_DASH_DMG0    12.0f
#define CB_PT_DASH_DMG6    18.0f
#define CB_PT_DASH_LONG_AT 3      /* from this level the dash takes 3 active ticks, below it 2 */
#define CB_PT_DASH_INVULN  2      /* ticks from the first one in which a hit on the dasher does nothing */
enum { CB_PT_DASH_OK = 0, CB_PT_DASH_OFF = -100, CB_PT_DASH_HELPLESS = -101, CB_PT_DASH_BUSY = -102 };   /* cp_combat_pt_dash results besides CB_ERR_* */
float cp_combat_dash_len(int level);
float cp_combat_dash_damage(int level);
int   cp_combat_dash_ticks(int level);
int   cp_combat_pt_dashing(const CpCombatCreature *c);         /* 1 while the dash has ticks left */
int   cp_combat_pt_invuln(const CpCombatCreature *c);          /* ticks of the unhittable start left (0 outside a dash) */
/* A232 pointer-4 (escape and hit weight): every number is a lab starting value in 10 Hz ticks, tests/test_pointer.c checks it. The opening hit does x CB_PT_OPEN_K. */
#define CB_PT_OPEN_K       2.0f
#define CB_PT_HEAVY_FROM   3         /* a bite of this hold level and up is heavy: it interrupts a wind-up (starting value, tests/test_pointer.c) */
#define CB_PT_KB_LIGHT     7.2f      /* knockback start speed m/s of a light hit, a heavy one and a dash hit: with the x0.4 decay per tick they slide 1.2 / 2.5 / 4.0 m (lab impact.json, starting values) */
#define CB_PT_KB_HEAVY     15.0f
#define CB_PT_KB_DASH      24.0f
#define CB_PT_SOFT_PLAYER  0.1f      /* separation: the pointer player gives way this share of an overlap with a foe, the foe the rest (starting value, tests/test_pointer.c) */
#define CB_PT_BUMP_SPEED   3.0f      /* a body knocked faster than this (m/s) into another staggers it CB_PT_BUMP_TICKS ticks (starting values, tests/test_pointer.c) */
#define CB_PT_BUMP_TICKS   3
#define CB_PT_BITE_K       0.85f      /* ALPHA-1 (A240) tuning: the pointer player's bite and dash damage x this (its foes' hp is shared with the duel, so the player's side is the pointer-only lever). 1.0 = untuned (starting value, tests/test_pointer.c bot table) */
#define CB_PT_INT_STAGGER  5         /* ticks a heavy hit staggers a foe it cancels */
/* the chase speed of a fighter in m/s (what a foe closes at): its run gait x slow, x the stage sprint when it runs in under the stage context */
float cp_combat_chase_speed(const CpCombatCreature *c);

/* ---- A72/A74 context attacks (starting values, checked by combat_test) ---- */
enum { CB_CTX_NONE = 0, CB_CTX_STAND, CB_CTX_WALK, CB_CTX_GALLOP, CB_CTX_FAR };
enum { CB_BAND_CLOSE = 0, CB_BAND_MID, CB_BAND_FAR };
#define CB_BAND_MID_GAP    3.0f   /* surface gap (m): below = close                                  */
#define CB_BAND_FAR_GAP    5.0f   /* from here to CB_BAND_MAX_GAP = far (run-in / lob)                  */
#define CB_BAND_MAX_GAP    20.0f
#define CB_CTX_STAGE       2      /* ctx_on value set by the stage (A164): prof.speed is the run gait, sprint = x CB_STAGE_SPRINT_K; arena duels keep ctx_on 0 or 1 */
#define CB_STAGE_RUN_FR    2.2f   /* the Froude number prof.speed stands for under CB_CTX_STAGE (the stage's run gait, motion.sprint_k) */
#define CB_STAGE_SPRINT_K  1.5f   /* the stage's sprint over its run (CP_STAGE_SPRINT_K) */
#define CB_CANTER_FR       0.50f  /* the canter band of loco_gait.gd (CANTER_FR); gallop context = speed at or above it */
#define CB_HIP_PER_RADIUS  0.56f  /* the stage's hip height per body radius (A39)                       */
#define CB_MOVING_SPD      0.25f  /* m/s: slower than this counts as standing                        */
#define CB_MOM_DMG         0.35f  /* damage x (1 + this * momentum), momentum 0..1 = speed / (2 x canter speed) */
#define CB_KB_BASE         2.5f   /* knockback m/s of a context hit, plus 0.5 x the closing speed, capped         */
#define CB_KB_MAX          4.5f
#define CB_KB_DECAY        0.4f   /* knockback velocity x this per tick                              */
#define CB_RUN_K           1.25f  /* run-in (charge) speed x walk speed (same as the sprint)         */
#define CB_MOM_DECAY       0.95f  /* a moving attack's carried speed x this per tick                 */
#define CB_OVER_HIT        7      /* ticks of overshoot + wide turn after a moving hit (lab 0.7 s)    */
#define CB_OVER_MISS       12     /* ... after a miss: the exposure (lab +0.5 s)                       */
#define CB_CHASE_REACH     3.0f   /* play-1128 00ee08: extra reach (m) of a committed bite or dash by the player's side on a fleeing foe (the foe opens the gap during the wind-up; starting value, tests/test_flee.c) */
#define CB_FLEE_BURST_TICKS 60    /* a wild creature's flee sprint burns its whole stamina in this many ticks (6 s), then it walks (starting value, tests/test_flee.c) */
#define CB_SPIT_RANGE      18.0f  /* play-1128 bd4ec3: surface gap a spit is thrown from on the stage, for the player and for wild spitters, in every band. Starting value: A174 set 16 m
                                   * (owner 2026-11-26: "spit reaches further"); the owner's note of 2026-11-28 asks for the far spit for every spitter, 16-20 m; tests/test_spit.c */
#define CB_LOB_REACH       CB_SPIT_RANGE
#define CB_SPIT_SPEED      14.0f  /* m/s of the glob on the stage (the far lob of the lab flew 16 m in 1.12 s = 14 m/s); the flight is in the C sim so a dodge is real */
#define CB_SPIT_MIN_TICKS  5      /* a glob flies at least 0.5 s: a near spit is still a thing you see and can sidestep */
#define CB_SPIT_MAX_TICKS  14
#define CB_GLOB_K          1.8f   /* charged glob damage                                              */
#define CB_JET_SPEED       26.0f  /* m/s of the jet (lab)                                             */
#define CB_SPLASH          0.6f   /* a projectile lands if the aim point is within radius + this of the body */
#define CB_MAX_PROJ        6
#define CB_TOK_MELEE_PLAYER 2   /* CR-1 tokens (starting values, tests/test_multifight.c) */
#define CB_TOK_MELEE_OTHER  1
#define CB_TOK_RANGED       1
#define CB_TOK_SPACING      4   /* ticks (0.4 s) between two wind-ups aimed at one target */
enum { CB_PROJ_JET = 0, CB_PROJ_GLOB, CB_PROJ_LOB, CB_PROJ_LOB_CHARGED };
typedef struct {
    uint8_t alive, owner, kind, t_left;   /* flight ticks left; lands when it reaches 0                    */
    float   x, y;                         /* the aim point (the target's predicted position)             */
} CpCombatProj;
float cp_combat_canter_speed(const CpCombatCreature *c);   /* m/s, from the body radius */
int   cp_combat_band(float gap);                           /* CB_BAND_* */


typedef struct {
    float cx, cy, radius, height;   /* a smooth bump: h * (1 - d^2/r^2)^2         */
} CpCombatHill;

/* ---- events of the last tick (for UIs, bots and tests) ---- */
enum {
    CB_EV_HIT = 1,       /* a damaged b                                           */
    CB_EV_BLOCKED,       /* b's guard negated or reduced a's hit                  */
    CB_EV_GUARD_BROKEN,  /* b's guard failed (charge, or out of stamina)          */
    CB_EV_DODGED,        /* b's dodge avoided a's hit                             */
    CB_EV_INTERRUPTED,   /* b's move was cancelled by a                           */
    CB_EV_STUNNED,       /* b stunned by a                                        */
    CB_EV_DEATH,         /* b died (a = killer or 255)                            */
    CB_EV_NO_STAMINA,    /* a could not afford its move */
    CB_EV_NO_METER,
    CB_EV_PROJECTILE     /* a fired a projectile at b (move = the spit, amount = flight ticks); the hit comes later as CB_EV_HIT */
};
typedef struct {
    uint8_t type, a, b;
    int8_t  move;
    float   amount;
} CpCombatEvent;

/* ---- RNG streams: one per subsystem ---- */
enum { CB_RNG_TERRAIN = 0, CB_RNG_SPAWN, CB_RNG_HIT, CB_RNG_COUNT };

/* ---- world ---- */
typedef struct {
    CpRng    rng[CB_RNG_COUNT];
    uint32_t seed;
    int32_t  tick;
    int32_t  n;
    CpCombatHill hill[CB_MAX_HILLS];
    int32_t  n_hills;
    CpCombatCreature c[CB_MAX_CREATURES];
    uint8_t ally_pass;                /* A108: creature 0 does not push, and is not pushed by, its own team (hashed only when set) */
    CpCombatProj proj[CB_MAX_PROJ];   /* spit projectiles in flight (A69: damage lands on arrival); hashed while any is alive */
    /* CR-1 attack tokens (docs/plans/combat-roles.md 1.5). Only the stage turns `tok_on` on, for a fight with several wild foes; then a foe
     * (a fighter of another team than creature 0) may start an offensive move on a target only when fewer than CB_TOK_MELEE (2 on creature 0,
     * 1 on anyone else) melee or CB_TOK_RANGED (1) wind-ups or strikes are already aimed at it, and no wind-up on it began in the last
     * CB_TOK_SPACING ticks. Hashed only when set. */
    uint8_t tok_on;
    int32_t tok_last[CB_MAX_CREATURES];   /* tick + 1 of the last wind-up begun on that target (0 never) */

    /* derived outputs of the last tick (not part of the hashed state) */
    CpCombatEvent ev[CB_MAX_EVENTS];
    int32_t  n_ev;
    uint64_t hash;              /* hash after the last tick (or of the start)     */
} CpCombatWorld;

/* ---- setup: everything a replay needs besides the action log ---- */
typedef struct {
    CpCombatProfile prof;
    float   x, y, fx, fy;       /* fx,fy need not be normalised; (0,0) -> +x      */
    uint8_t medium, team;
    uint8_t has_loadout;        /* 1: use `loadout` as given; 0: the default loadout    */
    CpCombatLoadout loadout;
    uint8_t calcium,mineral;
} CpCombatSpawn;

typedef struct {
    uint32_t seed;
    int32_t  n;
    uint8_t  flat;              /* 1: no hills; 0: hills drawn from the terrain
                                   stream                                         */
    CpCombatSpawn c[CB_MAX_CREATURES];
} CpCombatSetup;

typedef struct {
    int32_t        tick;        /* applied before stepping this tick              */
    uint8_t        id;
    CpCombatAction act;
} CpCombatLogEntry;

void     cp_combat_reset(CpCombatWorld *w, const CpCombatSetup *s);
/* A108: a fighter joins a running world at its own position (x,y >= 0, no random placement). Returns its index, or -1 when the world is full. */
int      cp_combat_add(CpCombatWorld *w, const CpCombatSpawn *sp);
/* A108: a fighter leaves (not a death: no kill, no event). Its index stays used, dead to every rule. */
void     cp_combat_remove(CpCombatWorld *w, int id);
/* CR-1: put a new fighter into the dead slot `id` (>= 2, not alive); every reference to the old occupant is cleared. Returns id, or -1. */
int      cp_combat_reuse(CpCombatWorld *w, int id, const CpCombatSpawn *sp);
/* CR-1: exchange two fighters' slots, remapping every reference (locks, targets, statuses, projectiles, tokens). */
void     cp_combat_swap(CpCombatWorld *w, int a, int b);
/* Set a standing order. Returns CB_OK or a CB_ERR_* code; a rejected order
 * changes nothing. Re-issuing the identical order is a no-op, so an agent may
 * repeat its verb every tick. */
int      cp_combat_order(CpCombatWorld *w, int id, const CpCombatAction *a);
int      cp_combat_approach(CpCombatWorld *w, int id, int target);
int      cp_combat_attack(CpCombatWorld *w, int id, int target, int move);
/* A74: the attack with the key held (spit: charged glob, or the charged lob from far) */
int      cp_combat_attack_hold(CpCombatWorld *w, int id, int target, int move, int hold);
int      cp_combat_guard(CpCombatWorld *w, int id);
int      cp_combat_dodge(CpCombatWorld *w, int id, int dir);
int      cp_combat_flee(CpCombatWorld *w, int id, int target);
int      cp_combat_idle(CpCombatWorld *w, int id);
/* Advance one tick; returns the state hash after it. */
uint64_t cp_combat_step(CpCombatWorld *w);
uint64_t cp_combat_step_pt(CpCombatWorld *w, uint32_t open);   /* cp_combat_step with the foes held open (one bit per combat index): the pointer player's hit on one does x CB_PT_OPEN_K and counts as heavy (item 2) */
void cp_combat_pt_stagger(CpCombatWorld *w, int id, int ticks); /* cancel `id`'s move and stagger it `ticks` (the stage's opening) */

/* FNV-1a 64 over the canonical serialisation of the state. */
uint64_t cp_combat_hash(const CpCombatWorld *w);

/* Re-simulate a setup + action log for `ticks` ticks; hashes[t] is the hash
 * after tick t (hashes may be NULL). Returns the final hash. This is the
 * Q24 replay verifier. */
uint64_t cp_combat_replay(const CpCombatSetup *s, const CpCombatLogEntry *log,
                          int n_log, int ticks, uint64_t *hashes);

/* ---- queries ---- */
float cp_combat_height(const CpCombatWorld *w, float x, float y);
int   cp_combat_move_available(const CpCombatCreature *c, int move);
/* attack move sits in a loadout slot */
int   cp_combat_move_equipped(const CpCombatCreature *c, int move);
/* ticks until the move can start again (0 = ready) */
int   cp_combat_cooldown_left(const CpCombatCreature *c, int move);
/* true while the creature can do nothing (stun, or a stagger) */
int   cp_combat_helpless(const CpCombatCreature *c);
/* ticks until the creature's current move first becomes (or next is) active;
 * 0 if active now, -1 if it has no pending active frame */
int   cp_combat_ticks_to_active(const CpCombatCreature *c);
int   cp_combat_alive_count(const CpCombatWorld *w);

typedef struct {
    float gap;           /* centre -> target surface                              */
    int   in_reach;      /* gap <= reach now                                      */
    int   in_arc;        /* target inside the cone now                            */
    float flank, height; /* multipliers                                           */
    float counter;       /* counter-matrix damage multiplier vs the target's
                            current move and phase (1 if none)                    */
    float damage;        /* mean damage if launched and landing as things stand   */
    int   effect;        /* CB_EFF_* of the matching counter rule, 0 if none      */
} CpCombatPreview;
/* the context a pressed attack by `id` on `tgt` picks now (CB_CTX_*): far band = run-in, else the speed (gallop at or above the canter band) */
int   cp_combat_pick_ctx(const CpCombatWorld *w, int id, int tgt);
/* opt a creature into the context attacks (the stage does it for the player) and seed its speed */
void  cp_combat_ctx_enable(CpCombatWorld *w, int id, float speed);
/* A164: turn the face-off rules on for a fighter and lock it on `lock` (-1 none). Idempotent; call it after cp_combat_reset / cp_combat_add. */
void  cp_combat_fo_enable(CpCombatWorld *w, int id, int lock);
void  cp_combat_fo_lock(CpCombatWorld *w, int id, int lock);
/* wind-up, active and recovery ticks the creature's move runs with now (its context and the face-off table): what an animation clock needs */
void  cp_combat_move_ticks(const CpCombatCreature *c, int move, int out[3]);
/* spacing band (CB_FOB_*) of `id` to its lock by surface gap; -1 without a lock */
int   cp_combat_fo_band(const CpCombatWorld *w, int id);
/* A232: the speed a pointer-mode fighter moves at this tick when it is outside every engaged foe's reach (0 when it is inside reach or has no foe) */
float cp_combat_escape_speed(const CpCombatWorld *w, int id);
/* start a dash of `level` toward the heading (hx,hy) (not both 0; the same int16 world direction as a heading order); a bite in its recovery is cancelled; refused while stunned or staggered
 * (CB_PT_DASH_HELPLESS), already dashing (CB_PT_DASH_BUSY), or without pt_on (CB_PT_DASH_OFF); nothing changes on a refusal */
int   cp_combat_pt_dash(CpCombatWorld *w, int id, int hx, int hy, int level);
void  cp_combat_pt_dash_stop(CpCombatWorld *w, int id);        /* ends the dash where it stands (the stage uses it when the ground ends) */
/* shift every combat coordinate by (-dx,-dy) metres (the stage re-centres the frame; whole metres keep the floats exact) */
void  cp_combat_shift(CpCombatWorld *w, float dx, float dy);
void  cp_combat_preview(const CpCombatWorld *w, int atk, int move, int tgt,
                        CpCombatPreview *out);

#ifdef CP_COMBAT_TEST
/* Unit tests only: override a move's cooldown (ticks) for every world; -1 restores the table. */
void cp_combat_test_cooldown(int move, int ticks);
/* Unit tests only: fix damage variance at 1.0; still consume the hit RNG draw. */
void cp_combat_test_hit_variance(int enabled);
#endif

const char *cp_combat_move_name(int move);
const char *cp_combat_verb_name(int verb);

#ifdef __cplusplus
}
#endif
#endif /* CPORE_COMBAT_H */
