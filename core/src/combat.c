#include "cpore/combat.h"

#include <math.h>
#include <string.h>

/* Creature-stage combat core. See combat.h for the contract and docs/COMBAT.md
 * for the tick model. Only + - * / and sqrtf are used on floats (no libm
 * transcendentals), so the result is bit-reproducible wherever IEEE-754
 * single precision without contraction is. */

#ifdef CP_COMBAT_TEST
static int test_fixed_variance;
void cp_combat_test_hit_variance(int enabled) { test_fixed_variance = enabled; }
#endif

/* ------------------------------------------------------------------ *
 * Tuning constants that are not per-move data.
 * ------------------------------------------------------------------ */
#define CB_BLEED_DPT      0.6f    /* hp per tick while bleeding               */
#define CB_BURN_DPT       0.5f    /* hp per tick while burning (the flame)    */
#define CB_REGEN          1.6f    /* stamina per idle tick                     */
#define CB_REGEN_DELAY    4       /* ticks after spending before regen starts  */
#define CB_WATER_SPEED    0.6f
#define CB_SLOW_SPEED     0.5f
#define CB_SPRINT_SPEED   1.25f
#define CB_SPRINT_COST    0.5f    /* stamina per sprint tick                   */
#define CB_FLANK_SIDE     1.25f
#define CB_FLANK_BACK     1.5f
#define CB_HEIGHT_K       0.10f   /* per metre of height advantage, to 2.5 m   */
#define CB_HEIGHT_MAX     2.5f
#define CB_VAR_LO         0.9f    /* damage variance, from the hit stream      */
#define CB_VAR_HI         1.1f
#define CB_GUARD_BREAK_STUN 6     /* ticks, when a guard runs out of stamina   */
#define CB_CONTACT_GAP    0.35f   /* surface gap that counts as a dash contact */
#define CB_LATERAL_SLACK  0.42f   /* aim tolerance (m) added to every cone     */
#define CB_GUARD_LEVEL_K  0.15f
#define CB_LEVEL_DAMAGE   0.20f
#define CB_LEVEL_STAMINA  0.10f
#define CB_PECK_MIN_RUN   2.5f    /* surface gap (m) below which a peck has no run-up                  */
#define CB_PECK_JAB_REACH 1.8f    /* reach of the standing jab                                          */
#define CB_PECK_JAB_K     0.5f    /* damage of the standing jab, against the galloping peck             */
#define CB_CHAIN_TICKS    7       /* a connected move within this many ticks makes the peck a jab (A64 chain) */
/* facing turns by this much per tick: cos/sin(0.8 rad), as literals */
#define CB_TURN_COS       0.69670671f
#define CB_TURN_SIN       0.71735609f

/* ------------------------------------------------------------------ *
 * Data: moves.
 * Telegraph budget covers reaction delays 0..3: bite (3) can meet spit's
 * active frame (6); spit (6) can beat charge's active frame (10). Guard's
 * 14 active ticks allow charge to break it after those same delays.
 * Charge travels 1 m/frame, below a body diameter. Successful block ticks
 * include their application tick plus bite wind-up/active: 1 + 3 + 1 = 5.
 * Balance rationale and acceptance evidence are in docs/COMBAT.md.
 * ------------------------------------------------------------------ */
const CpCombatMove CP_COMBAT_MOVES[CB_MOVE_COUNT] = {
  { "bite",        3, 1, 2,  1.8f, 1.00f,  9.0f, 11.0f, CB_ST_BLEED,  8, 0,                                       CB_PART_MOUTH, CB_ROLE_BASIC, 0, 0, 0 },
  { "charge",     10, 5, 2,  5.0f, 0.70f, 18.0f, 30.0f, CB_ST_STUN,   6, CB_F_DASH | CB_F_NO_WATER,               CB_PART_CHARGE, CB_ROLE_ENGAGE, 0, 0, 0 },
  { "guard",       1,14, 2,  0.0f, 2.40f,  1.0f,  0.0f, CB_ST_NONE,   0, CB_F_SELF | CB_F_GUARD,                  CB_PART_GUARD, CB_ROLE_DEFENCE, 0, 0, 0 },
  { "spit",        6, 1, 4,  6.0f, 0.25f, 12.0f, 13.0f, CB_ST_SLOW,  20, CB_F_RANGED,                             CB_PART_SPIT, CB_ROLE_POKE, 0, 0, 0 },
  { "tail_strike", 3, 2, 4,  2.2f, 1.60f, 10.0f, 17.0f, CB_ST_SLOW,  15, CB_F_SWEEP,                              CB_PART_TAIL, CB_ROLE_CONTROL, 0, 0, 0 },
  { "dodge",       1, 3, 2,  2.2f, 0.00f, 20.0f,  0.0f, CB_ST_NONE,   0, CB_F_SELF | CB_F_DASH | CB_F_DIR | CB_F_EVADE, CB_PART_NONE, CB_ROLE_DEFENCE, 0, 0, 0 },
  { "claw_swipe", 3,1,3, 1.8f,1.4f,9,11, CB_ST_BLEED,8,0, CB_PART_CLAW,CB_ROLE_BASIC,0,0,0 },
  /* A65: the peck is a galloping strike (dash like charge and pounce): 3 ticks to gather, 3 ticks to run 4.5 m, ends on contact. A strong
   * opener, not a spam move: 14 damage (was 9) and a 6 s cooldown (starting values; combat_test checks the shape). Inside CB_PECK_MIN_RUN
   * of the target there is no run-up, and the order becomes the standing bite; right after a connected move (the A64 chain) it is a
   * standing jab at half damage (dash vector 0). */
  { "peck", 3,3,3, 4.5f,.7f,8,14, CB_ST_NONE,0,CB_F_DASH|CB_F_NO_WATER, CB_PART_BEAK,CB_ROLE_ENGAGE,0,0,60 },
  { "pounce", 8,4,4, 4.8f,.7f,18,25, CB_ST_STUN,4,CB_F_DASH|CB_F_NO_WATER, CB_PART_LEGS,CB_ROLE_ENGAGE,0,0,30 },
  { "quill_volley", 6,1,5, 6,.3f,13,13, CB_ST_BLEED,8,CB_F_RANGED, CB_PART_QUILL,CB_ROLE_POKE,0,0,15 },
  { "roar", 6,1,6, 4,6.28318531f,18,14, CB_ST_FEAR,12,CB_F_SWEEP, CB_PART_THROAT,CB_ROLE_CONTROL,0,0,12 },
  { "stomp", 7,1,6, 2.5f,6.28318531f,18,22, CB_ST_KNOCKDOWN,6,CB_F_SWEEP, CB_PART_HEAVY,CB_ROLE_CONTROL,0,0,12 },
  { "curl_up", 1,14,2, 0,6.28318531f,1,0, CB_ST_NONE,0,CB_F_GUARD, CB_PART_ROCK,CB_ROLE_DEFENCE,0,0,0 },
  { "spine_volley", 5,1,3, 7,.3f,6,16, CB_ST_BLEED,8,CB_F_RANGED, CB_PART_BACKSPINE,CB_ROLE_SIGNATURE,20,2,30 },
  /* first-quest: the fire gland's flamethrower. A short cone (sweep: every enemy in it, once per use), a small direct
   * burn, then the burning status (0.5 hp per tick for 4 s), a long cooldown. Poke role: it hurts without closing in. */
  { "flame",       6, 6, 5,  3.5f, 0.90f, 14.0f,  5.0f, CB_ST_BURN,   40, CB_F_SWEEP,                              CB_PART_FIRE, CB_ROLE_POKE, 0, 0, 60 },
};

/* ------------------------------------------------------------------ *
 * Data: the counter matrix. First matching row wins. A tail sweep catches
 * active dodge before the wildcard avoidance rule is considered.
 * ------------------------------------------------------------------ */
const CpCombatCounter CP_COMBAT_COUNTERS[] = {
  { CB_TAIL_STRIKE,CB_DODGE,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_INTERRUPT, 3,  0.0f, 1.0f,  0.0f },
  { -1,            CB_DODGE,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_AVOID,     5,  0.0f, 0.0f,  2.0f },
  { CB_CHARGE,     CB_GUARD,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_BREAK,     5,  0.0f, 0.6f, 20.0f },
  { CB_BITE,       CB_GUARD,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_NEGATE,    5,  0.0f, 0.0f,  0.10f },
  { CB_TAIL_STRIKE,CB_GUARD,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_REDUCE,    5,  0.0f, 0.25f,  0.10f },
  { CB_SPIT,       CB_CHARGE, CB_PH_BIT(CB_PH_WINDUP),                 CB_EFF_INTERRUPT, 6,  0.0f, 1.0f,  0.0f },
  { CB_BITE,       CB_SPIT,   CB_PH_BIT(CB_PH_WINDUP) | CB_PH_BIT(CB_PH_ACTIVE),
                                                                      CB_EFF_INTERRUPT, 4,  2.0f, 1.25f, 0.0f },
  { CB_SPINE_VOLLEY, CB_GUARD, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_PIERCE,0,0,.6f,1 },
  { CB_BITE, CB_SPINE_VOLLEY, CB_PH_BIT(CB_PH_WINDUP)|CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_INTERRUPT,4,2,1.25f,0 },
  { CB_CLAW_SWIPE, CB_GUARD, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_NEGATE,5,0,0,.1f },
  { CB_CLAW_SWIPE, CB_POUNCE, CB_PH_BIT(CB_PH_WINDUP), CB_EFF_INTERRUPT,4,2,1.25f,0 },
  { CB_PECK, CB_GUARD, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_NEGATE,5,0,0,.1f },
  { CB_POUNCE, CB_GUARD, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_BREAK,5,0,.6f,20 },
  { CB_QUILL_VOLLEY, CB_CHARGE, CB_PH_BIT(CB_PH_WINDUP), CB_EFF_INTERRUPT,6,0,1,0 },
  { CB_BITE, CB_QUILL_VOLLEY, CB_PH_BIT(CB_PH_WINDUP)|CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_INTERRUPT,4,2,1.25f,0 },
  { CB_ROAR, CB_CHARGE, CB_PH_BIT(CB_PH_WINDUP), CB_EFF_INTERRUPT,4,0,1,0 },
  { CB_PECK, CB_ROAR, CB_PH_BIT(CB_PH_WINDUP), CB_EFF_INTERRUPT,4,2,1.25f,0 },
  { CB_STOMP, CB_POUNCE, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_INTERRUPT,4,0,1,0 },
  { CB_CHARGE, CB_STOMP, CB_PH_BIT(CB_PH_WINDUP), CB_EFF_INTERRUPT,4,0,1,0 },
  { CB_CHARGE, CB_CURL_UP, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_BREAK,5,0,.6f,20 },
  { -1, CB_CURL_UP, CB_PH_BIT(CB_PH_ACTIVE), CB_EFF_REDUCE,5,0,.25f,.1f },
  { CB_FLAME,      CB_GUARD,  CB_PH_BIT(CB_PH_ACTIVE),                 CB_EFF_REDUCE,    5,  0.0f, 0.50f,  0.10f },
  { CB_BITE,       CB_FLAME,  CB_PH_BIT(CB_PH_WINDUP) | CB_PH_BIT(CB_PH_ACTIVE),
                                                                      CB_EFF_INTERRUPT, 4,  2.0f, 1.25f, 0.0f },
};
const int CP_COMBAT_N_COUNTERS = (int)(sizeof(CP_COMBAT_COUNTERS) / sizeof(CP_COMBAT_COUNTERS[0]));

/* A164 face-off: the committed attack. Lunge metres, recovery ticks and wind-up ticks used only under `fo_on` (0 = the move's own value;
 * a lunge of a non-dash move is none). Starting values (docs/plans/faceoff.md section 2), checked by tests/test_faceoff.c: a bite or claw steps 0.8 m
 * in its active tick and then stands 3 ticks; the pounce and the charge keep their reach and gain a recovery (the punish window); the tail
 * keeps its sweep and recovers 4 (as today); the peck gathers 6 (an engage move reads for at least 0.6 s). Spit, roar, stomp and the rest keep theirs. */
const CpFaceoffMove CP_FACEOFF_MOVES[CB_MOVE_COUNT] = {
    [CB_BITE]       = { 0.8f, 3, 0 },
    [CB_CHARGE]     = { 5.0f, 4, 0 },
    [CB_TAIL_STRIKE]= { 0.0f, 4, 0 },
    [CB_CLAW_SWIPE] = { 0.8f, 3, 0 },
    [CB_PECK]       = { 4.5f, 3, 6 },
    [CB_POUNCE]     = { 4.8f, 5, 0 },
};

/* dir 0..7: (cos, sin) of -45 deg * dir, i.e. clockwise from forward with y up */
static const float DIRS8[8][2] = {
    { 1.0f, 0.0f }, { 0.70710678f, -0.70710678f }, { 0.0f, -1.0f }, { -0.70710678f, -0.70710678f },
    { -1.0f, 0.0f }, { -0.70710678f, 0.70710678f }, { 0.0f, 1.0f }, { 0.70710678f, 0.70710678f },
};

const char *cp_combat_role_name(int r)
{
    static const char *n[CB_ROLE_COUNT] = { "basic", "engage", "poke", "control", "defence", "signature" };
    return (r >= 0 && r < CB_ROLE_COUNT) ? n[r] : "none";
}
const char *cp_combat_move_name(int m)
{
    return (m >= 0 && m < CB_MOVE_COUNT) ? CP_COMBAT_MOVES[m].name : "none";
}
const char *cp_combat_verb_name(int v)
{
    static const char *n[CB_V_COUNT] = { "idle", "approach", "attack", "guard", "dodge", "flee", "move" };
    return (v >= 0 && v < CB_V_COUNT) ? n[v] : "?";
}
const char *cp_combat_order_error(int code)
{
    switch (code) {
    case CB_OK:              return "ok";
    case CB_ERR_NO_METER: return "no_meter";
    case CB_ERR_BAD_ID:      return "no such creature";
    case CB_ERR_DEAD:        return "the creature is dead";
    case CB_ERR_BAD_VERB:    return "unknown verb";
    case CB_ERR_BAD_TARGET:  return "target must be another living creature";
    case CB_ERR_BAD_MOVE:    return "attack needs an offensive move (bite, charge, spit, tail_strike)";
    case CB_ERR_UNAVAILABLE: return "this creature cannot use that move (missing part or wrong medium)";
    case CB_ERR_BAD_DIR:     return "dir must be 0..7";
    case CB_ERR_ON_COOLDOWN: return "on_cooldown";
    case CB_ERR_NOT_EQUIPPED: return "not_equipped";
    case CB_ERR_BAD_SLOT:    return "invalid slot (1..4, and a signature move only fits the signature slot)";
    case CB_ERR_NOT_KNOWN:   return "not_known";
    case CB_ERR_UNKNOWN_MOVE: return "unknown_move";
    default:                 return "unknown error";
    }
}

/* ------------------------------------------------------------------ *
 * Small maths.
 * ------------------------------------------------------------------ */
static float cb_cos(float x)   /* x in [0, pi]; Taylor to x^16, +,-,*,/ only */
{
    float x2 = x * x;
    return 1.0f - x2 / 2.0f * (1.0f - x2 / 12.0f * (1.0f - x2 / 30.0f * (1.0f - x2 / 56.0f *
           (1.0f - x2 / 90.0f * (1.0f - x2 / 132.0f * (1.0f - x2 / 182.0f * (1.0f - x2 / 240.0f)))))));
}
static float cb_clampf(float v, float lo, float hi) { return v < lo ? lo : (v > hi ? hi : v); }
static float cb_maxf(float a, float b) { return a > b ? a : b; }
static int pt_level(int level) { return level < 0 ? 0 : (level > CB_PT_HEAVY_MAX ? CB_PT_HEAVY_MAX : level); }   /* A232 heavy-bite level, clamped */

/* ------------------------------------------------------------------ *
 * Profile.
 * ------------------------------------------------------------------ */
void cp_combat_profile_default(CpCombatProfile *p)
{
    memset(p,0,sizeof *p);
    p->mouth = p->charge = p->spit = p->tail = p->guard = 2;
    p->fire = 0;
    p->hp = 100.0f; p->stamina = 100.0f; p->speed = 4.0f;
    p->radius_cm = 0;   /* CB_RADIUS; omitted from the canonical hash */
}

int cp_combat_part_level(const CpCombatProfile *p, int part)
{
    switch (part) {
    case CB_PART_MOUTH:  return p->mouth;
    case CB_PART_CHARGE: return p->charge;
    case CB_PART_SPIT:   return p->spit;
    case CB_PART_TAIL:   return p->tail;
    case CB_PART_GUARD:  return p->guard;
    case CB_PART_FIRE:   return p->fire;
    default:             return part>=CB_PART_CLAW&&part<CB_PART_COUNT?p->extra[part-CB_PART_CLAW]:1;     /* CB_PART_NONE: always available */
    }
}

float cp_combat_move_damage(const CpCombatProfile *p, int move)
{
    if (move < 0 || move >= CB_MOVE_COUNT) return 0.0f;
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    int lv = cp_combat_part_level(p, m->part);
    if (lv <= 0) return 0.0f;
    return m->damage * (1.0f + CB_LEVEL_DAMAGE * (float)(lv - 1));
}

float cp_combat_move_stamina(const CpCombatProfile *p, int move)
{
    if (move < 0 || move >= CB_MOVE_COUNT) return 0.0f;
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    int lv = cp_combat_part_level(p, m->part);
    if (lv <= 0) return 0.0f;
    return m->stamina * (1.0f + CB_LEVEL_STAMINA * (float)(lv - 1));
}

int cp_combat_move_available(const CpCombatCreature *c, int move)
{
    if (move < 0 || move >= CB_MOVE_COUNT) return 0;
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    if (cp_combat_part_level(&c->prof, m->part) <= 0) return 0;
    if (m->meter_cost && (!c->prof.carnivore || c->prof.mouth<2 || c->prof.extra[7]<2 || !(c->lo.known&(1u<<move)))) return 0;
    if ((m->flags & CB_F_NO_WATER) && c->medium == CB_WATER) return 0;
    return 1;
}

#ifdef CP_COMBAT_TEST
static int cb_cd_override[CB_MOVE_COUNT] = { [0 ... CB_MOVE_COUNT - 1] = -1 };
void cp_combat_test_cooldown(int move, int ticks)
{
    if (move >= 0 && move < CB_MOVE_COUNT) cb_cd_override[move] = ticks;
}
#endif
static int move_cooldown(int move)
{
#ifdef CP_COMBAT_TEST
    if (cb_cd_override[move] >= 0) return cb_cd_override[move];
#endif
    return CP_COMBAT_MOVES[move].cooldown;
}

uint16_t cp_combat_known_default(const CpCombatProfile *p)
{
    uint16_t k = 0;
    for (int i = 0; i < CB_MOVE_COUNT; i++)
        if (!CP_COMBAT_MOVES[i].meter_cost && !(CP_COMBAT_MOVES[i].flags & CB_F_SELF) && cp_combat_part_level(p, CP_COMBAT_MOVES[i].part) > 0)
            k |= (uint16_t)(1u << i);
    return k;
}

void cp_combat_loadout_default(CpCombatLoadout *lo, const CpCombatProfile *p)
{
    memset(lo, 0, sizeof(*lo));
    for (int i = 0; i < CB_LOADOUT_SLOTS; i++) lo->slot[i] = CB_MOVE_NONE;
    lo->sig_slot = -1;
    lo->known = cp_combat_known_default(p);
    int s = 0;
    for (int i = 0; i < CB_MOVE_COUNT && s < CB_LOADOUT_SLOTS; i++)
        if (lo->known & (1u << i)) lo->slot[s++] = (int8_t)i;
}

void cp_combat_loadout_starter(CpCombatLoadout *lo, const CpCombatProfile *p)
{
    static const int8_t pref[4] = { CB_BITE, CB_POUNCE, CB_SPIT, CB_ROAR };
    cp_combat_loadout_default(lo, p);
    if (!(lo->known & ((1u << CB_POUNCE) | (1u << CB_ROAR)))) return;   /* a body without legs or throat for them keeps the table order (every older world) */
    memset(lo->slot, 0, sizeof lo->slot);
    for (int i = 0; i < CB_LOADOUT_SLOTS; i++) lo->slot[i] = CB_MOVE_NONE;
    int s = 0;
    for (int k = 0; k < 4; k++) if (lo->known & (1u << pref[k])) lo->slot[s++] = pref[k];
    for (int i = 0; i < CB_MOVE_COUNT && s < CB_LOADOUT_SLOTS; i++)
        if ((lo->known & (1u << i)) && cp_combat_loadout_slot_of(lo, i) < 0) lo->slot[s++] = (int8_t)i;
}

int cp_combat_loadout_slot_of(const CpCombatLoadout *lo, int move)
{
    for (int i = 0; i < CB_LOADOUT_SLOTS; i++) if (lo->slot[i] == move && move >= 0) return i;
    return -1;
}

int cp_combat_loadout_is_default(const CpCombatLoadout *lo, const CpCombatProfile *p)
{
    CpCombatLoadout d;
    cp_combat_loadout_default(&d, p);
    return memcmp(lo->slot, d.slot, sizeof d.slot) == 0 && lo->sig_slot == d.sig_slot && lo->known == d.known;
}

int cp_combat_loadout_set(CpCombatLoadout *lo, int slot, int move)
{
    if (slot < 0 || slot >= CB_LOADOUT_SLOTS) return CB_ERR_BAD_SLOT;
    if (move != CB_MOVE_NONE) {
        if (move < 0 || move >= CB_MOVE_COUNT || (CP_COMBAT_MOVES[move].flags & CB_F_SELF)) return CB_ERR_UNKNOWN_MOVE;
        if (!(lo->known & (1u << move))) return CB_ERR_NOT_KNOWN;
        int sig = CP_COMBAT_MOVES[move].role == CB_ROLE_SIGNATURE;
        if (sig != (slot == lo->sig_slot)) return CB_ERR_BAD_SLOT;
    }
    if (move != CB_MOVE_NONE) {
        int from = cp_combat_loadout_slot_of(lo, move);
        if (from >= 0) lo->slot[from] = CB_MOVE_NONE;
    }
    lo->slot[slot] = (int8_t)move;
    return CB_OK;
}

int cp_combat_move_equipped(const CpCombatCreature *c, int move)
{
    return cp_combat_loadout_slot_of(&c->lo, move) >= 0;
}

int cp_combat_cooldown_left(const CpCombatCreature *c, int move)
{
    return (move >= 0 && move < CB_MOVE_COUNT) ? (int)c->cd[move] : 0;
}

int cp_combat_helpless(const CpCombatCreature *c)
{
    return c->stun_t > 0 || (c->move == CB_MOVE_NONE && c->phase == CB_PH_RECOVERY);
}

int cp_combat_ticks_to_active(const CpCombatCreature *c)
{
    if (c->move == CB_MOVE_NONE) return -1;
    if (c->phase == CB_PH_WINDUP) return (int)c->plen - (int)c->ptick;
    if (c->phase == CB_PH_ACTIVE) return 0;
    return -1;
}

int cp_combat_alive_count(const CpCombatWorld *w)
{
    int n = 0;
    for (int i = 0; i < w->n; i++) n += w->c[i].alive;
    return n;
}

/* ------------------------------------------------------------------ *
 * Terrain.
 * ------------------------------------------------------------------ */
float cp_combat_height(const CpCombatWorld *w, float x, float y)
{
    float z = 0.0f;
    for (int i = 0; i < w->n_hills; i++) {
        const CpCombatHill *h = &w->hill[i];
        float dx = x - h->cx, dy = y - h->cy;
        float q = (dx * dx + dy * dy) / (h->radius * h->radius);
        if (q < 1.0f) { float u = 1.0f - q; z += h->height * u * u; }
    }
    return z;
}

/* ------------------------------------------------------------------ *
 * Hash: FNV-1a 64 over an explicit little-endian serialisation.
 * ------------------------------------------------------------------ */
typedef struct { uint64_t h; } Fnv;
static void fb(Fnv *f, uint8_t b) { f->h ^= b; f->h *= 1099511628211ull; }
static void fu8(Fnv *f, uint32_t v) { fb(f, (uint8_t)v); }
static void fu32(Fnv *f, uint32_t v) { for (int i = 0; i < 4; i++) fb(f, (uint8_t)(v >> (8 * i))); }
static void ff(Fnv *f, float x)
{
    uint32_t b = 0;
    if (x != 0.0f) memcpy(&b, &x, 4);       /* -0 and +0 hash alike */
    fu32(f, b);
}

uint64_t cp_combat_hash(const CpCombatWorld *w)
{
    Fnv f; f.h = 14695981039346656037ull;
    fu32(&f, w->seed);
    fu32(&f, (uint32_t)w->tick);
    fu32(&f, (uint32_t)w->n);
    fu32(&f, (uint32_t)w->n_hills);
    if (w->tok_on) { fu32(&f, 0x544f4b31); for (int i = 0; i < CB_MAX_CREATURES; i++) fu32(&f, (uint32_t)w->tok_last[i]); }
    if (w->ally_pass) fu32(&f, 0x41504153);   /* only a fight with companions sets it, so every other hash is as before */
    for (int k = 0; k < CB_RNG_COUNT; k++)
        for (int j = 0; j < 4; j++) fu32(&f, w->rng[k].s[j]);
    for (int i = 0; i < w->n_hills; i++) {
        const CpCombatHill *h = &w->hill[i];
        ff(&f, h->cx); ff(&f, h->cy); ff(&f, h->radius); ff(&f, h->height);
    }
    for (int k = 0; k < CB_MAX_PROJ; k++) {
        const CpCombatProj *p = &w->proj[k];
        if (!p->alive) continue;
        fu32(&f, 0x50524f4a); fu8(&f, (uint8_t)k); fu8(&f, p->owner); fu8(&f, p->kind); fu8(&f, p->t_left); ff(&f, p->x); ff(&f, p->y);
    }
    for (int i = 0; i < w->n; i++) {
        const CpCombatCreature *c = &w->c[i];
        int tiered=0;for(int k=0;k<CB_PART_COUNT;k++)tiered|=c->tiers[k];
        if(tiered){fu32(&f,0x54494552);for(int k=0;k<CB_PART_COUNT;k++)fu8(&f,c->tiers[k]);}
        int extra=c->prof.carnivore;for(int k=0;k<8;k++)extra|=c->prof.extra[k];
        if(extra||c->calcium||c->mineral||c->fear_t||c->volleys){fu32(&f,0x43324d56);for(int k=0;k<8;k++)fu8(&f,c->prof.extra[k]);fu8(&f,c->prof.carnivore);fu8(&f,c->calcium);fu8(&f,c->mineral);fu8(&f,c->fear_t);if(c->fear_t)fu8(&f,c->fear_src);fu32(&f,c->volleys);}
        fu8(&f, c->alive); fu8(&f, c->medium); fu8(&f, c->team);
        fu8(&f, c->prof.mouth); fu8(&f, c->prof.charge); fu8(&f, c->prof.spit);
        fu8(&f, c->prof.tail); fu8(&f, c->prof.guard);
        ff(&f, c->prof.hp); ff(&f, c->prof.stamina); ff(&f, c->prof.speed);
        /* Radius is little-endian centimetres, and only when it is not the
         * default. 0 and 60 both resolve to the CB_RADIUS literal, so writing
         * either byte would change every golden hash without changing physics. */
        if (c->prof.radius_cm != 0 && c->prof.radius_cm != CB_RADIUS_CM) {
            fu8(&f, (uint8_t)c->prof.radius_cm);
            fu8(&f, (uint8_t)(c->prof.radius_cm >> 8));
        }
        ff(&f, c->x); ff(&f, c->y); ff(&f, c->fx); ff(&f, c->fy);
        if(c->prof.grip_traits||c->prof.grip_legs){fu32(&f,0x47524950);fu32(&f,c->prof.grip_traits);fu8(&f,c->prof.grip_legs);}
        if (c->prof.fire) { fu32(&f, 0x46495245); fu8(&f, c->prof.fire); }
        if (c->burn_t) { fu32(&f, 0x4255524e); fu8(&f, c->burn_t); fu8(&f, (uint8_t)c->burn_src); }
        if (c->ctx_on || c->mctx || c->over_t || c->kbx != 0.0f || c->kby != 0.0f) {
            fu32(&f, 0x43545831);
            fu8(&f, c->ctx_on); fu8(&f, c->vctx); fu8(&f, c->vhold); fu8(&f, c->mctx); fu8(&f, c->mhold); fu8(&f, c->over_t);
            ff(&f, c->mspd); ff(&f, c->kbx); ff(&f, c->kby);
        }
        if (c->fo_on) {   /* A164: only a fighter under the face-off rules writes these, so every arena hash is as before */
            fu32(&f, 0x464f4f4e);
            fu8(&f, (uint8_t)c->lock); fu8(&f, c->fo_mode); fu8(&f, c->hurt_t); fu8(&f, c->back_t); fu8(&f, c->ret_t); fu8(&f, c->lost_t); fu8(&f, c->vhold);
            ff(&f, c->circle_gap); ff(&f, c->lunge_x); ff(&f, c->lunge_y);
        }
        if (c->pt_on) { fu32(&f, 0x50544f4e); fu8(&f, c->pt_on); fu8(&f, c->pt_lvl); fu8(&f, c->pt_mlvl); }   /* A232: only the pointer-mode player writes this */
        ff(&f, c->hp); ff(&f, c->stamina);
        fu8(&f, (uint8_t)c->move); fu8(&f, c->phase); fu8(&f, c->ptick); fu8(&f, c->plen);
        fu8(&f, c->hit_mask); ff(&f, c->dash_x); ff(&f, c->dash_y);
        fu8(&f, c->stun_t); fu8(&f, c->bleed_t); fu8(&f, c->slow_t); fu8(&f, c->since_spend);
        fu8(&f, (uint8_t)c->bleed_src);
        fu8(&f, c->verb); fu8(&f, c->verb_move); fu8(&f, c->verb_started);
        fu8(&f, (uint8_t)c->verb_target); fu8(&f, (uint8_t)c->verb_dir); fu8(&f, c->verb_ticks);
        if (c->verb == CB_V_MOVE && c->verb_dir == -1) {
            fu8(&f, (uint16_t)c->heading_x); fu8(&f, (uint16_t)c->heading_x >> 8);
            fu8(&f, (uint16_t)c->heading_y); fu8(&f, (uint16_t)c->heading_y >> 8);
        }
        /* A21: loadout and cooldowns only when they differ from the default state. */
        if (!cp_combat_loadout_is_default(&c->lo, &c->prof)) {
            for (int k = 0; k < CB_LOADOUT_SLOTS; k++) fu8(&f, (uint8_t)c->lo.slot[k]);
            fu8(&f, (uint8_t)c->lo.sig_slot);
            fu8(&f, (uint8_t)c->lo.known); fu8(&f, (uint8_t)(c->lo.known >> 8));
        }
        int any_cd = 0;
        for (int k = 0; k < CB_MOVE_COUNT; k++) any_cd |= c->cd[k] != 0;
        if (any_cd)
            for (int k = 0; k < CB_MOVE_COUNT; k++) { fu8(&f, (uint8_t)c->cd[k]); fu8(&f, (uint8_t)(c->cd[k] >> 8)); }
        ff(&f, c->dmg_dealt); ff(&f, c->dmg_taken); ff(&f, c->stamina_spent);
        fu32(&f, (uint32_t)c->hits); fu32(&f, (uint32_t)c->hits_taken);
        fu32(&f, (uint32_t)c->blocked); fu32(&f, (uint32_t)c->dodged);
        fu32(&f, (uint32_t)c->interrupted); fu32(&f, (uint32_t)c->kills);
        fu32(&f, (uint32_t)c->died_tick);
    }
    return f.h;
}

/* ------------------------------------------------------------------ *
 * Setup.
 * ------------------------------------------------------------------ */
static void norm_or(float *x, float *y, float dx, float dy)
{
    float l2 = *x * *x + *y * *y;
    if (l2 < 1e-12f) { *x = dx; *y = dy; return; }
    float inv = 1.0f / sqrtf(l2);
    *x *= inv; *y *= inv;
}

static void clamp_prof(CpCombatProfile *p)
{
    for(int k=0;k<8;k++)if(p->extra[k]>5)p->extra[k]=5;
    p->carnivore=p->carnivore?1:0;
    if (p->mouth  > CB_PART_MAX_LEVEL) p->mouth  = CB_PART_MAX_LEVEL;
    if (p->charge > CB_PART_MAX_LEVEL) p->charge = CB_PART_MAX_LEVEL;
    if (p->spit   > CB_PART_MAX_LEVEL) p->spit   = CB_PART_MAX_LEVEL;
    if (p->tail   > CB_PART_MAX_LEVEL) p->tail   = CB_PART_MAX_LEVEL;
    if (p->guard  > CB_PART_MAX_LEVEL) p->guard  = CB_PART_MAX_LEVEL;
    if (p->fire   > CB_PART_MAX_LEVEL) p->fire   = CB_PART_MAX_LEVEL;
    p->hp      = cb_clampf(p->hp, 1.0f, 100000.0f);
    p->stamina = cb_clampf(p->stamina, 1.0f, 100000.0f);
    p->speed   = cb_clampf(p->speed, 0.5f, 24.0f);   /* the stage's run speed of a big body (A164, x2.16) is above the old cap of 12 */
    /* 0 stays 0 so the hash can omit the default. Any other value is centimetres. */
    if (p->radius_cm != 0) {
        if (p->radius_cm < CB_RADIUS_CM_MIN) p->radius_cm = CB_RADIUS_CM_MIN;
        if (p->radius_cm > CB_RADIUS_CM_MAX) p->radius_cm = CB_RADIUS_CM_MAX;
    }
}

static void spawn_one(CpCombatWorld *w, int i, const CpCombatSpawn *sp)
{
        CpCombatCreature *c = &w->c[i];
        c->alive = 1;
        c->medium = sp->medium ? CB_WATER : CB_GROUND;
        c->team = sp->team;
        c->calcium=sp->calcium>100?100:sp->calcium;c->mineral=sp->mineral>100?100:sp->mineral;
        c->prof = sp->prof;
        clamp_prof(&c->prof);
        c->x = sp->x; c->y = sp->y; c->fx = sp->fx; c->fy = sp->fy;
        if (sp->x < 0.0f || sp->y < 0.0f) {          /* random placement */
            CpRng *r = &w->rng[CB_RNG_SPAWN];
            for (int tries = 0; tries < 24; tries++) {
                c->x = cp_rng_range(r, 4.0f, CB_ARENA_W - 4.0f);
                c->y = cp_rng_range(r, 4.0f, CB_ARENA_H - 4.0f);
                int ok = 1;
                for (int j = 0; j < i; j++) {
                    float dx = c->x - w->c[j].x, dy = c->y - w->c[j].y;
                    if (dx * dx + dy * dy < 16.0f) { ok = 0; break; }
                }
                if (ok) break;
            }
            c->fx = cp_rng_range(r, -1.0f, 1.0f);
            c->fy = cp_rng_range(r, -1.0f, 1.0f);
        }
        float rad = cp_combat_body_radius(&c->prof);
        c->x = cb_clampf(c->x, rad, CB_ARENA_W - rad);
        c->y = cb_clampf(c->y, rad, CB_ARENA_H - rad);
        norm_or(&c->fx, &c->fy, 1.0f, 0.0f);
        c->hp = c->prof.hp;
        c->stamina = c->prof.stamina;
        c->move = CB_MOVE_NONE;
        c->phase = CB_PH_IDLE;
        if (sp->has_loadout) c->lo = sp->loadout;
        else cp_combat_loadout_default(&c->lo, &c->prof);
        c->since_spend = 255;
        c->verb_target = -1;
        c->lock = -1;
        c->bleed_src = -1;
        c->burn_src = -1;
        c->died_tick = -1;
}

void cp_combat_reset(CpCombatWorld *w, const CpCombatSetup *s)
{
    memset(w, 0, sizeof(*w));
    w->seed = s->seed;
    for (int k = 0; k < CB_RNG_COUNT; k++)
        cp_rng_seed(&w->rng[k], s->seed + 0x7F4A7C15u * (uint32_t)(k + 1));

    if (!s->flat) {
        CpRng *r = &w->rng[CB_RNG_TERRAIN];
        w->n_hills = 1 + cp_rng_int(r, CB_MAX_HILLS);
        for (int i = 0; i < w->n_hills; i++) {
            CpCombatHill *h = &w->hill[i];
            h->cx = cp_rng_range(r, 8.0f, CB_ARENA_W - 8.0f);
            h->cy = cp_rng_range(r, 8.0f, CB_ARENA_H - 8.0f);
            h->radius = cp_rng_range(r, 6.0f, 12.0f);
            h->height = cp_rng_range(r, 1.0f, 3.0f);
        }
    }

    int n = s->n;
    if (n < 0) n = 0;
    if (n > CB_MAX_CREATURES) n = CB_MAX_CREATURES;
    w->n = n;
    for (int i = 0; i < n; i++) spawn_one(w, i, &s->c[i]);
    w->hash = cp_combat_hash(w);
}

static void cancel_move(CpCombatCreature *c);
int cp_combat_add(CpCombatWorld *w, const CpCombatSpawn *sp)
{
    if (w->n < 0 || w->n >= CB_MAX_CREATURES || sp->x < 0.0f || sp->y < 0.0f) return -1;
    const int i = w->n;
    memset(&w->c[i], 0, sizeof w->c[i]);
    spawn_one(w, i, sp);
    w->n++;
    w->hash = cp_combat_hash(w);
    return i;
}

void cp_combat_remove(CpCombatWorld *w, int id)
{
    if (id < 0 || id >= w->n || !w->c[id].alive) return;
    CpCombatCreature *c = &w->c[id];
    c->alive = 0;
    cancel_move(c);
    c->verb = CB_V_IDLE;
    c->verb_target = -1;
    c->fear_t = 0; c->stun_t = c->bleed_t = c->slow_t = c->burn_t = 0; c->bleed_src = c->burn_src = -1;
    c->kbx = c->kby = 0.0f;
    w->hash = cp_combat_hash(w);
}

int cp_combat_reuse(CpCombatWorld *w, int id, const CpCombatSpawn *sp)
{
    if (id < 2 || id >= w->n || w->c[id].alive || sp->x < 0.0f || sp->y < 0.0f) return -1;
    for (int j = 0; j < w->n; j++) {
        CpCombatCreature *o = &w->c[j];
        if (o->lock == id) o->lock = -1;
        if (o->verb_target == id) { o->verb_target = -1; if (o->verb == CB_V_ATTACK || o->verb == CB_V_APPROACH || o->verb == CB_V_FLEE) o->verb = CB_V_IDLE; }
        if (o->bleed_src == id) o->bleed_src = -1;
        if (o->burn_src == id) o->burn_src = -1;
        o->hit_mask &= (uint8_t)~(1u << id);
    }
    for (int k = 0; k < CB_MAX_PROJ; k++) if (w->proj[k].alive && w->proj[k].owner == id) w->proj[k].alive = 0;
    w->tok_last[id] = 0;
    memset(&w->c[id], 0, sizeof w->c[id]);
    spawn_one(w, id, sp);
    w->hash = cp_combat_hash(w);
    return id;
}

void cp_combat_swap(CpCombatWorld *w, int a, int b)
{
    if (a == b || a < 0 || b < 0 || a >= w->n || b >= w->n) return;
    CpCombatCreature t = w->c[a]; w->c[a] = w->c[b]; w->c[b] = t;
#define SW(v) ((v) == a ? b : (v) == b ? a : (v))
    for (int j = 0; j < w->n; j++) {
        CpCombatCreature *o = &w->c[j];
        if (o->lock >= 0) o->lock = (int8_t)SW(o->lock);
        if (o->verb_target >= 0) o->verb_target = (int8_t)SW(o->verb_target);
        if (o->bleed_src >= 0) o->bleed_src = (int8_t)SW(o->bleed_src);
        if (o->burn_src >= 0) o->burn_src = (int8_t)SW(o->burn_src);
        if (o->fear_t) o->fear_src = (uint8_t)SW(o->fear_src);
        const int ha = (o->hit_mask >> a) & 1, hb = (o->hit_mask >> b) & 1;
        o->hit_mask = (uint8_t)((o->hit_mask & ~((1u << a) | (1u << b))) | (ha << b) | (hb << a));
    }
    for (int k = 0; k < CB_MAX_PROJ; k++) if (w->proj[k].alive) w->proj[k].owner = (uint8_t)SW(w->proj[k].owner);
#undef SW
    const int32_t tl = w->tok_last[a]; w->tok_last[a] = w->tok_last[b]; w->tok_last[b] = tl;
    w->hash = cp_combat_hash(w);
}

static void tok_note(CpCombatWorld *w, int i)
{
    const CpCombatCreature *c = &w->c[i];
    if (!w->tok_on || c->team == w->c[0].team || c->verb_target < 0 || c->verb_target >= w->n || c->move < 0) return;
    if (CP_COMBAT_MOVES[c->move].flags & (CB_F_SELF | CB_F_GUARD)) return;
    w->tok_last[(int)c->verb_target] = w->tick + 1;
}
/* CR-1 attack tokens: may creature i start offensive move mv on its verb target now? */
static int tok_denied(const CpCombatWorld *w, int i, int mv)
{
    if (!w->tok_on) return 0;
    const CpCombatCreature *c = &w->c[i];
    if (c->team == w->c[0].team) return 0;
    const CpCombatMove *m = &CP_COMBAT_MOVES[mv];
    if (m->flags & (CB_F_SELF | CB_F_GUARD)) return 0;
    const int t = c->verb_target;
    if (t < 0 || t >= w->n) return 0;
    if (w->tok_last[t] && w->tick + 1 - w->tok_last[t] < CB_TOK_SPACING) return 1;
    const int ranged = (m->flags & CB_F_RANGED) != 0;
    const int cap = ranged ? CB_TOK_RANGED : (t == 0 ? CB_TOK_MELEE_PLAYER : CB_TOK_MELEE_OTHER);
    int held = 0;
    for (int j = 0; j < w->n; j++) {
        const CpCombatCreature *o = &w->c[j];
        if (j == i || !o->alive || o->team != c->team || o->move == CB_MOVE_NONE) continue;
        if (o->phase != CB_PH_WINDUP && o->phase != CB_PH_ACTIVE) continue;
        const CpCombatMove *om = &CP_COMBAT_MOVES[o->move];
        if (om->flags & (CB_F_SELF | CB_F_GUARD)) continue;
        if (o->verb_target != t) continue;
        if (((om->flags & CB_F_RANGED) != 0) == ranged) held++;
    }
    return held >= cap;
}

/* ------------------------------------------------------------------ *
 * Orders.
 * ------------------------------------------------------------------ */
int cp_combat_order(CpCombatWorld *w, int id, const CpCombatAction *a)
{
    if (id < 0 || id >= w->n) return CB_ERR_BAD_ID;
    CpCombatCreature *c = &w->c[id];
    if (!c->alive) return CB_ERR_DEAD;
    if (a->verb >= CB_V_COUNT) return CB_ERR_BAD_VERB;

    int target = -1, move = 0, dir = 0, vctx = 0, vhold = 0, plvl = 0;
    int16_t hx = 0, hy = 0;
    switch (a->verb) {
    case CB_V_IDLE: break;
    case CB_V_APPROACH:
    case CB_V_FLEE:
    case CB_V_ATTACK:
        if (a->target < 0 || a->target >= w->n || a->target == id || !w->c[a->target].alive)
            return CB_ERR_BAD_TARGET;
        target = a->target;
        if (a->verb == CB_V_ATTACK) {
            if (a->move < 0 || a->move >= CB_MOVE_COUNT) return CB_ERR_BAD_MOVE;
            if (CP_COMBAT_MOVES[a->move].flags & CB_F_SELF) return CB_ERR_BAD_MOVE;
            if (!cp_combat_move_available(c, a->move)) return CB_ERR_UNAVAILABLE;
            if (!cp_combat_move_equipped(c, a->move)) return CB_ERR_NOT_EQUIPPED;
            if (c->calcium < CP_COMBAT_MOVES[a->move].meter_cost) return CB_ERR_NO_METER;
            if (c->cd[a->move]) return CB_ERR_ON_COOLDOWN;
            move = a->move;
            if (c->ctx_on) { vctx = cp_combat_pick_ctx(w, id, target); vhold = a->hold && (move == CB_SPIT || move == CB_ROAR); }   /* A72: the press picks the variant */
            if (c->pt_on && move == CB_BITE) plvl = pt_level(a->hold);   /* A232: the hold level of a heavy bite (the player's pointer mode only) */
        }
        break;
    case CB_V_GUARD:
        if (!cp_combat_move_available(c, CB_GUARD)) return CB_ERR_UNAVAILABLE;
        break;
    case CB_V_MOVE:
        if (a->dir == -1) {
            hx = a->heading_x; hy = a->heading_y;
            if (!hx && !hy) return CB_ERR_BAD_DIR;
        } else if (a->dir < 0 || a->dir > 7) return CB_ERR_BAD_DIR;
        dir = a->dir;
        vhold = a->hold ? 1 : 0;   /* A164: the sprint held with the heading */
        break;
    case CB_V_DODGE:
        if (a->dir < 0 || a->dir > 7) return CB_ERR_BAD_DIR;
        if (!cp_combat_move_available(c, CB_DODGE)) return CB_ERR_UNAVAILABLE;
        dir = a->dir;
        break;
    }

    /* identical standing order: nothing to do (lets agents repeat it per tick) */
    if (c->verb == a->verb && c->verb_target == target && c->verb_move == (uint8_t)move &&
        c->verb_dir == dir && c->heading_x == hx && c->heading_y == hy && c->vhold == vhold && c->pt_lvl == (uint8_t)plvl && a->verb != CB_V_IDLE)
        return CB_OK;
    c->vctx = (uint8_t)vctx; c->vhold = (uint8_t)vhold; c->pt_lvl = (uint8_t)plvl;

    c->verb = a->verb;
    c->verb_target = (int8_t)target;
    c->verb_move = (uint8_t)move;
    c->verb_dir = (int8_t)dir;
    c->heading_x = hx; c->heading_y = hy;
    c->verb_started = 0;
    c->verb_ticks = (a->verb == CB_V_FLEE) ? CB_FLEE_TICKS : 0;
    return CB_OK;
}

/* Preserve invalid integer values as an invalid sentinel before storing the
 * byte-sized action fields; e.g. move 256 must not wrap into CB_BITE. */
static int8_t target_id(int target)
{
    return (int8_t)(target >= 0 && target < CB_MAX_CREATURES ? target : -1);
}

int cp_combat_approach(CpCombatWorld *w, int id, int t)
{
    CpCombatAction a = { CB_V_APPROACH, 0, target_id(t), 0, 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}
int cp_combat_attack(CpCombatWorld *w, int id, int t, int m)
{
    CpCombatAction a = { CB_V_ATTACK,
        (int8_t)(m >= 0 && m < CB_MOVE_COUNT ? m : -1), target_id(t), 0, 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}
int cp_combat_attack_hold(CpCombatWorld *w, int id, int t, int m, int hold)
{
    CpCombatAction a = { CB_V_ATTACK,
        (int8_t)(m >= 0 && m < CB_MOVE_COUNT ? m : -1), target_id(t), 0, 0, 0, (uint8_t)(hold ? 1 : 0) };
    return cp_combat_order(w, id, &a);
}
int cp_combat_guard(CpCombatWorld *w, int id)
{
    CpCombatAction a = { CB_V_GUARD, 0, 0, 0, 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}
int cp_combat_dodge(CpCombatWorld *w, int id, int d)
{
    CpCombatAction a = { CB_V_DODGE, 0, 0, (int8_t)(d >= 0 && d < 8 ? d : -1), 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}
int cp_combat_flee(CpCombatWorld *w, int id, int t)
{
    CpCombatAction a = { CB_V_FLEE, 0, target_id(t), 0, 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}
int cp_combat_idle(CpCombatWorld *w, int id)
{
    CpCombatAction a = { CB_V_IDLE, 0, 0, 0, 0, 0, 0 };
    return cp_combat_order(w, id, &a);
}

/* ------------------------------------------------------------------ *
 * Internals.
 * ------------------------------------------------------------------ */
static void ev_add(CpCombatWorld *w, int type, int a, int b, int move, float amount)
{
    if (w->n_ev >= CB_MAX_EVENTS) return;
    CpCombatEvent *e = &w->ev[w->n_ev++];
    e->type = (uint8_t)type; e->a = (uint8_t)a; e->b = (uint8_t)b;
    e->move = (int8_t)move; e->amount = amount;
}

static void cancel_move(CpCombatCreature *c)
{
    c->move = CB_MOVE_NONE; c->phase = CB_PH_IDLE; c->ptick = c->plen = 0;
    c->verb_started = 0;
    c->mctx = c->mhold = 0; c->mspd = 0.0f;
    c->pt_mlvl = 0;
}
static void stagger(CpCombatCreature *c, int ticks)
{
    cancel_move(c);
    c->verb = CB_V_IDLE;
    if (ticks > 0) { c->phase = CB_PH_RECOVERY; c->plen = (uint8_t)ticks; }
}
static void kill(CpCombatWorld *w, int i, int killer)
{
    CpCombatCreature *c = &w->c[i];
    c->alive = 0; c->hp = 0.0f;
    cancel_move(c);
    c->verb = CB_V_IDLE; c->fear_t=0;c->stun_t = c->bleed_t = c->slow_t = c->burn_t = 0; c->bleed_src = c->burn_src = -1;
    c->died_tick = w->tick;
    if (killer >= 0 && killer < w->n) w->c[killer].kills++;
    ev_add(w, CB_EV_DEATH, killer >= 0 ? killer : 255, i, CB_MOVE_NONE, 0.0f);
}

/* A74: which (move, context) pairs keep the legs going while the attack plays. Bite: on the move, in passing, the charge. Spit and roar:
 * on the move, on the run; A75 roar B also keeps running from far (mhold). Pounce: only the gather (the leap itself is the dash). Everything else stops, as before. */
static int moving_ctx(const CpCombatCreature *c, int move, int ctx)
{
    switch (move) {
    case CB_BITE:  return ctx == CB_CTX_WALK || ctx == CB_CTX_GALLOP || ctx == CB_CTX_FAR;
    case CB_SPIT:  return ctx == CB_CTX_WALK || ctx == CB_CTX_GALLOP;
    case CB_ROAR:  return ctx == CB_CTX_WALK || ctx == CB_CTX_GALLOP || (ctx == CB_CTX_FAR && c->mhold);
    case CB_POUNCE: return ctx == CB_CTX_WALK || ctx == CB_CTX_GALLOP || ctx == CB_CTX_FAR;
    default: return 0;
    }
}
/* the creature walks on while its attack plays */
static int layered(const CpCombatCreature *c)
{
    if (!c->ctx_on || !c->mctx || c->move == CB_MOVE_NONE || !moving_ctx(c, c->move, c->mctx)) return 0;
    return c->move != CB_POUNCE || c->phase == CB_PH_WINDUP;
}
#define CB_WIDE_COS 0.92106099f   /* cos/sin(0.4 rad): half the turn rate, the wide turn of a moving attack and its overshoot */
#define CB_WIDE_SIN 0.38941834f

/* turn the facing toward the unit vector (dx,dy) by at most the angle whose cos/sin are (tc,ts) */
static void turn_by(CpCombatCreature *c, float dx, float dy, float tc, float ts)
{
    float dot = c->fx * dx + c->fy * dy;
    if (dot >= tc) { c->fx = dx; c->fy = dy; return; }
    float cross = c->fx * dy - c->fy * dx;
    float s = cross >= 0.0f ? ts : -ts;
    float nx = c->fx * tc - c->fy * s;
    float ny = c->fx * s + c->fy * tc;
    norm_or(&nx, &ny, c->fx, c->fy);
    c->fx = nx; c->fy = ny;
}
static void turn_toward(CpCombatCreature *c, float dx, float dy)
{
    if (c->fo_on) { turn_by(c, dx, dy, c->lk_c, c->lk_s); return; }   /* A164: one lock turn rate, no wide turns */
    const int wide = c->over_t > 0 || layered(c);
    turn_by(c, dx, dy, wide ? CB_WIDE_COS : CB_TURN_COS, wide ? CB_WIDE_SIN : CB_TURN_SIN);
}

/* unit vector from a to b and the centre distance */
static float dir_to(const CpCombatCreature *a, const CpCombatCreature *b, float *ux, float *uy)
{
    float dx = b->x - a->x, dy = b->y - a->y;
    float d2 = dx * dx + dy * dy;
    if (d2 < 1e-10f) { *ux = a->fx; *uy = a->fy; return 0.0f; }
    float d = sqrtf(d2), inv = 1.0f / d;
    *ux = dx * inv; *uy = dy * inv;
    return d;
}

float cp_combat_canter_speed(const CpCombatCreature *c)
{
    /* stage fighters (ctx_on 2, A164): prof.speed is the run gait (Fr 2.2) x the game multiplier, so the canter keeps its Froude ratio to it */
    if (c->ctx_on == CB_CTX_STAGE) return c->prof.speed * sqrtf(CB_CANTER_FR / CB_STAGE_RUN_FR);
    return sqrtf(CB_CANTER_FR * 9.81f * CB_HIP_PER_RADIUS * cp_combat_body_radius(&c->prof));
}
int cp_combat_band(float gap)
{
    return gap < CB_BAND_MID_GAP ? CB_BAND_CLOSE : (gap < CB_BAND_FAR_GAP ? CB_BAND_MID : CB_BAND_FAR);
}
int cp_combat_pick_ctx(const CpCombatWorld *w, int id, int tgt)
{
    if (id < 0 || id >= w->n || tgt < 0 || tgt >= w->n || id == tgt) return CB_CTX_NONE;
    const CpCombatCreature *c = &w->c[id], *t = &w->c[tgt];
    float ux, uy;
    float gap = dir_to(c, t, &ux, &uy) - cp_combat_body_radius(&t->prof);
    if (c->fo_on) return gap > CB_FO_CIRCLE_GAP ? CB_CTX_FAR : CB_CTX_STAND;   /* A164: a committed attack from the circle band stands; the moving attacks are the run-in's */
    if (cp_combat_band(gap) == CB_BAND_FAR) return CB_CTX_FAR;
    if (c->spd >= cp_combat_canter_speed(c)) return CB_CTX_GALLOP;
    return c->spd > CB_MOVING_SPD ? CB_CTX_WALK : CB_CTX_STAND;
}
void cp_combat_ctx_enable(CpCombatWorld *w, int id, float speed)
{
    if (id < 0 || id >= w->n) return;
    CpCombatCreature *c = &w->c[id];
    c->ctx_on = 1;
    c->spd = speed;
    c->vx = c->fx * speed; c->vy = c->fy * speed;
}
/* ---- A164 face-off: switch, lock, bands, frame shift ---- */
static int fo_lock_ok(const CpCombatWorld *w, const CpCombatCreature *c, int self);
void cp_combat_fo_lock(CpCombatWorld *w, int id, int lock)
{
    if (id < 0 || id >= w->n) return;
    w->c[id].lock = (int8_t)((lock >= 0 && lock < w->n && lock != id) ? lock : -1);
}
void cp_combat_fo_enable(CpCombatWorld *w, int id, int lock)
{
    if (id < 0 || id >= w->n) return;
    CpCombatCreature *c = &w->c[id];
    if (!c->fo_on) {
        c->fo_on = 1;
        c->hurt_t = 250;
        c->back_t = c->ret_t = c->lost_t = 0;
        c->fo_mode = CB_FO_FREE;
        c->circle_gap = 0.0f;
        c->lunge_x = c->fx; c->lunge_y = c->fy;
    }
    /* the lock turn per tick: 0.4 rad for a 0.6 m body, x sqrt(0.6 / r) for a bigger one; cos from the polynomial, sin from sqrtf (no libm trig) */
    const float ang = CB_FO_TURN_RAD * sqrtf(CB_RADIUS / cp_combat_body_radius(&c->prof));
    c->lk_c = cb_cos(ang);
    c->lk_s = sqrtf(1.0f - c->lk_c * c->lk_c);
    cp_combat_fo_lock(w, id, lock);
}
int cp_combat_fo_band(const CpCombatWorld *w, int id)
{
    if (id < 0 || id >= w->n) return -1;
    const CpCombatCreature *c = &w->c[id];
    if (!fo_lock_ok(w, c, id)) return -1;
    const CpCombatCreature *t = &w->c[(int)c->lock];
    float ux, uy;
    const float dist = dir_to(c, t, &ux, &uy);
    const float surface = dist - cp_combat_body_radius(&c->prof) - cp_combat_body_radius(&t->prof);
    const float gap = dist - cp_combat_body_radius(&t->prof);       /* centre to the target's surface: what a reach is measured from */
    float reach = CP_COMBAT_MOVES[CB_BITE].reach;
    for (int m = 0; m < CB_MOVE_COUNT; m++)
        if (CP_COMBAT_MOVES[m].role == CB_ROLE_BASIC && cp_combat_move_available(c, m) && cp_combat_move_equipped(c, m)) { reach = CP_COMBAT_MOVES[m].reach; break; }
    if (surface < CB_FO_GRAPPLE_GAP) return CB_FOB_GRAPPLE;
    if (gap < CB_FO_STRIKE_K * reach) return CB_FOB_STRIKE;
    return gap < CB_FO_CIRCLE_GAP ? CB_FOB_CIRCLE : CB_FOB_RUNIN;
}
void cp_combat_shift(CpCombatWorld *w, float dx, float dy)
{
    for (int i = 0; i < w->n; i++) { w->c[i].x -= dx; w->c[i].y -= dy; }
    for (int k = 0; k < CB_MAX_PROJ; k++) if (w->proj[k].alive) { w->proj[k].x -= dx; w->proj[k].y -= dy; }
    for (int k = 0; k < w->n_hills; k++) { w->hill[k].cx -= dx; w->hill[k].cy -= dy; }
    w->hash = cp_combat_hash(w);
}

/* the stage (the player's creature carries ctx_on CB_CTX_STAGE) throws every spit as a lobbed glob that flies for a while; arena duels keep the old rules */
static int stage_mode(const CpCombatWorld *w) { return w->c[0].ctx_on == CB_CTX_STAGE; }
/* surface gap from which a move launches: a spit on the stage is a long throw in every band, for any thrower (play-1128 bd4ec3) */
static float move_reach(const CpCombatWorld *w, const CpCombatCreature *c, int mv)
{
    if (mv == CB_SPIT && stage_mode(w)) return CB_SPIT_RANGE;
    if (mv == CB_SPIT && c->ctx_on && c->vctx == CB_CTX_FAR) return CB_LOB_REACH;
    return CP_COMBAT_MOVES[mv].reach;
}
static float cb_reach(const CpCombatWorld *w, const CpCombatCreature *c, int mv) { return move_reach(w, c, mv); }

/* play-1128 (note 00ee08, "if the creature runs away, I cant deal damage nor land attacks"): a fleeing creature can be caught.
 * - the player's side chases at a sprint at any gap (it used to walk once inside 6 m, slower than the runner), free like the far-band run-in;
 * - a committed bite or dash on a fleeing foe reaches CB_CHASE_REACH further (the lunge of a chase: the foe opens the gap during the wind-up);
 * - a wild creature that flees tires: its sprint burns its whole stamina in CB_FLEE_BURST_TICKS, then it walks (a committed chase succeeds).
 * The player's own flee keeps the old cost (A194: the escape from a giant stays fair). Starting values, tests/test_flee.c checks them. */
static int is_fleeing(const CpCombatCreature *t)
{
    return t->alive && ((t->verb == CB_V_FLEE && t->verb_ticks > 0) || t->fo_mode == CB_FO_FLEE);
}
static float chase_extra(const CpCombatWorld *w, const CpCombatCreature *a, const CpCombatCreature *t, const CpCombatMove *m)
{
    if (!a->ctx_on || (m->flags & (CB_F_RANGED | CB_F_SELF | CB_F_GUARD))) return 0.0f;
    if (a->team != w->c[0].team || t->team == a->team) return 0.0f;
    return is_fleeing(t) ? CB_CHASE_REACH : 0.0f;
}

/* cone test: attacker facing vs unit direction to target */
static int in_cone(const CpCombatCreature *a, float ux, float uy, float dist, float arc)
{
    if(arc>=6.28318f)return 1; /* full circle, including directly behind */
    float cosang = a->fx * ux + a->fy * uy;
    if (cosang >= cb_cos(arc * 0.5f)) return 1;
    float lateral = a->fx * uy - a->fy * ux;     /* sin of the angle */
    if (lateral < 0.0f) lateral = -lateral;
    return cosang > 0.0f && lateral * dist <= CB_LATERAL_SLACK;
}

/* Form modifiers are data, indexed by the move's required part and tier. */
typedef struct { int damage,stamina,windup,status; float block_cost,guard_factor,speed; } TierMod;
static const TierMod TIERS[CB_PART_COUNT][3]={
 [CB_PART_MOUTH]={{0},{.status=2},{.status=4,.stamina=1}},
 [CB_PART_SPIT]={{0},{.status=3},{.damage=2,.windup=1}},
 [CB_PART_CHARGE]={{0},{.status=1},{.damage=4,.stamina=2}},
 [CB_PART_TAIL]={{0},{.status=3},{.damage=3,.windup=1}},
 [CB_PART_GUARD]={{0},{.block_cost=.1f},{.guard_factor=.15f,.speed=.1f}}
};
static const TierMod *tier_mod(const CpCombatCreature *c,int part){
 int t=c->tiers[part];return &TIERS[part][t>2?2:t];
}
static float move_cost(const CpCombatCreature *c,int move){return cp_combat_move_stamina(&c->prof,move)+tier_mod(c,CP_COMBAT_MOVES[move].part)->stamina;}
/* A222 (BITE-1b): under the face-off a bite thrown by anyone but the player (the stage's creature 0 carries ctx_on CB_CTX_STAGE) winds up this many ticks,
 * so a dodge pressed on the first sign still lands in time (the player's own bite keeps its 3: the press feels immediate, A71.1). Starting value 6 = 600 ms;
 * a dev knob of the beat card (3 / 5 / 6 / 8), process-wide and outside the snapshot: it is only written by dev tools and defaults to the rule. */
static int g_foe_bite_windup = CB_FOE_BITE_WINDUP;
void cp_combat_set_foe_bite_windup(int ticks) { g_foe_bite_windup = (ticks < 1) ? 1 : (ticks > 12 ? 12 : ticks); }
int cp_combat_foe_bite_windup(void) { return g_foe_bite_windup; }

/* A223 (BITE-1c): a slower foe bite hits harder: its damage is multiplied by this under the face-off, for the fighters that are not on the stage player's team (the long wind-up applies to every fighter but the player).
 * Starting value CB_FOE_BITE_DAMAGE, found by tests/test_pack.c and tests/test_faceoff.c (the bands of A188.2). Dev knob like the wind-up: process-wide, outside the snapshot. */
static float g_foe_bite_damage = CB_FOE_BITE_DAMAGE;
void cp_combat_set_foe_bite_damage(float k) { g_foe_bite_damage = (k < 0.1f) ? 0.1f : (k > 5.0f ? 5.0f : k); }
float cp_combat_foe_bite_damage(void) { return g_foe_bite_damage; }
/* the factor is for the player's enemies only: a companion's bite (the player's team) keeps its damage, so a friend's help is not doubled by a rule meant to make a missed dodge hurt (tests/test_pack.c: with the
 * factor on friends too, the same fights give 85 % with one friend against the 70-80 % of A188.2) */
int cp_combat_is_raider_profile(const CpCombatProfile *p) { return p->charge >= CB_RAIDER_CHARGE; }
int cp_combat_is_scout_profile(const CpCombatProfile *p) { return cp_combat_is_raider_profile(p) && p->radius_cm == CB_SCOUT_RADIUS_CM; }
/* A scout does nothing but walk and bite, so what it has spent says whether it has bitten yet (every bite costs more than 1). */
int cp_combat_scout_warns(const CpCombatCreature *c)
{
    if (!cp_combat_is_scout_profile(&c->prof)) return 0;
    return c->stamina_spent < 1.0f || (c->move == CB_BITE && c->phase != CB_PH_RECOVERY);
}
/* A223 amendment: a raider's bite keeps x1.0 (it charges as before; with the factor its bot bit instead of charging and killed the route bot at the mound, FL3 row 4 went to 90 %) */
static float foe_bite_k(const CpCombatWorld *w, const CpCombatCreature *c, int move) {
    if (!(c->fo_on && move == CB_BITE && c->ctx_on != CB_CTX_STAGE) || c->team == w->c[0].team || cp_combat_is_raider_profile(&c->prof)) return 1.0f;
    return g_foe_bite_damage;
}

/* A232 heavy bite (pointer mode): hold level 0..CB_PT_HEAVY_MAX. Damage x (6 + level) / 6 (x2 at level 6), recovery + (level + 1) / 3 ticks (3 -> 5). Starting values, tests/test_pointer.c. */
void cp_combat_pt_stagger(CpCombatWorld *w, int id, int ticks)   /* A232 pointer-4: the stage staggers a foe (an opening, a heavy hit); cancels its move */
{
    if (id < 0 || id >= w->n || !w->c[id].alive) return;
    stagger(&w->c[id], ticks);
}
float cp_combat_heavy_dmg_k(int level) { return (float)(CB_PT_HEAVY_MAX + pt_level(level)) / (float)CB_PT_HEAVY_MAX; }
int cp_combat_heavy_recovery(int level) { return level <= 0 ? 0 : (pt_level(level) + 1) / 3; }
static float heavy_k(const CpCombatCreature *c, int move) { return (c->pt_mlvl && move == CB_BITE) ? cp_combat_heavy_dmg_k(c->pt_mlvl) : 1.0f; }

float cp_combat_dash_len(int level) { return CB_PT_DASH_LEN0 + (CB_PT_DASH_LEN6 - CB_PT_DASH_LEN0) * (float)pt_level(level) / (float)CB_PT_HEAVY_MAX; }
float cp_combat_dash_damage(int level) { return CB_PT_DASH_DMG0 + (CB_PT_DASH_DMG6 - CB_PT_DASH_DMG0) * (float)pt_level(level) / (float)CB_PT_HEAVY_MAX; }
int cp_combat_dash_ticks(int level) { return pt_level(level) >= CB_PT_DASH_LONG_AT ? 3 : 2; }
int cp_combat_pt_dashing(const CpCombatCreature *c) { return c->pt_on && c->alive && c->move == CB_MOVE_NONE && c->phase == CB_PH_ACTIVE; }
int cp_combat_pt_invuln(const CpCombatCreature *c) { return cp_combat_pt_dashing(c) && c->ptick < CB_PT_DASH_INVULN ? CB_PT_DASH_INVULN - (int)c->ptick : 0; }
void cp_combat_pt_dash_stop(CpCombatWorld *w, int id)
{
    if (id < 0 || id >= w->n) return;
    CpCombatCreature *c = &w->c[id];
    if (!cp_combat_pt_dashing(c)) return;
    c->phase = CB_PH_IDLE; c->ptick = c->plen = 0; c->pt_mlvl = 0; c->hit_mask = 0;
}
int cp_combat_pt_dash(CpCombatWorld *w, int id, int hx, int hy, int level)
{
    if (id < 0 || id >= w->n) return CB_ERR_BAD_ID;
    CpCombatCreature *c = &w->c[id];
    if (!c->alive) return CB_ERR_DEAD;
    if (!c->pt_on) return CB_PT_DASH_OFF;
    if (c->stun_t > 0 || (c->move == CB_MOVE_NONE && c->phase == CB_PH_RECOVERY)) return CB_PT_DASH_HELPLESS;
    if (cp_combat_pt_dashing(c)) return CB_PT_DASH_BUSY;   /* dashing already. AL-23: a dash cancels the player's own move in any phase: refused in a wind-up or an active bite, 4 ticks of every 8 were deaf to the dodge (fight_stress.gd) */
    if (hx == 0 && hy == 0) return CB_ERR_BAD_DIR;
    if (level < 0 || level > CB_PT_HEAVY_MAX) return CB_ERR_BAD_DIR;
    float ux = (float)hx, uy = (float)hy;
    const float len = sqrtf(ux * ux + uy * uy);
    ux /= len; uy /= len;
    if (c->verb_started && (c->verb == CB_V_ATTACK || c->verb == CB_V_GUARD || c->verb == CB_V_DODGE)) c->verb = CB_V_IDLE;   /* the cancelled move's order is spent, as when it ends */
    cancel_move(c);
    c->phase = CB_PH_ACTIVE; c->ptick = 0; c->plen = (uint8_t)cp_combat_dash_ticks(level);
    c->pt_mlvl = (uint8_t)level; c->dash_x = ux; c->dash_y = uy; c->hit_mask = 0;
    return CB_PT_DASH_OK;
}
static float move_damage(const CpCombatWorld *w,const CpCombatCreature *c,int move){return (cp_combat_move_damage(&c->prof,move)+tier_mod(c,CP_COMBAT_MOVES[move].part)->damage)*foe_bite_k(w,c,move)*heavy_k(c,move);}
/* run gait before any slow status */
static float base_speed(const CpCombatCreature *c)
{
    float s = c->prof.speed-tier_mod(c,CB_PART_GUARD)->speed;
    if (c->mineral) s *= 1.f-(float)c->mineral*.003f;
    if (c->medium == CB_WATER) s *= CB_WATER_SPEED;
    return s;
}
static float walk_speed(const CpCombatCreature *c)
{
    float s = base_speed(c);
    if (c->slow_t > 0) s *= CB_SLOW_SPEED;
    return s;
}
float cp_combat_chase_speed(const CpCombatCreature *c)
{
    return walk_speed(c) * (c->ctx_on == CB_CTX_STAGE ? CB_STAGE_SPRINT_K : 1.0f);
}

/* the peck as a standing jab: no dash vector */
static int standing_peck(const CpCombatCreature *c){return c->move==CB_PECK&&c->dash_x==0.0f&&c->dash_y==0.0f;}

/* ---- A164 face-off helpers (all inert unless fo_on) ---- */
static int fo_lock_ok(const CpCombatWorld *w, const CpCombatCreature *c, int self)
{
    return c->fo_on && c->lock >= 0 && c->lock < w->n && c->lock != self && w->c[(int)c->lock].alive;
}
static int fo_recovery(const CpCombatCreature *c, const CpCombatMove *m, int move)
{
    const int rec = (c->fo_on && CP_FACEOFF_MOVES[move].recovery) ? CP_FACEOFF_MOVES[move].recovery : m->recovery;
    return (c->pt_mlvl && move == CB_BITE) ? rec + cp_combat_heavy_recovery(c->pt_mlvl) : rec;   /* A232: a heavy bite recovers longer */
}
/* metres a lunge covers over the active ticks: a dash its table value (or its reach), a bite or claw its 0.8 m, anything else none */
static float fo_lunge_m(const CpCombatCreature *c, const CpCombatMove *m, int move)
{
    if (!c->fo_on) return m->reach;
    return CP_FACEOFF_MOVES[move].lunge_m > 0.0f ? CP_FACEOFF_MOVES[move].lunge_m : ((m->flags & CB_F_DASH) ? m->reach : 0.0f);
}

/* wind-up ticks of a move for this creature in its current context (tier, face-off table, the pounce's gather) */
static int move_windup(const CpCombatCreature *c, int move)
{
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    int windup = m->windup + tier_mod(c, m->part)->windup;
    if (c->fo_on && CP_FACEOFF_MOVES[move].windup) windup = CP_FACEOFF_MOVES[move].windup + tier_mod(c, m->part)->windup;
    if (c->fo_on && move == CB_BITE && c->ctx_on != CB_CTX_STAGE) windup = g_foe_bite_windup + tier_mod(c, m->part)->windup;
    if (c->fo_on && move == CB_BITE && c->team != 0 && cp_combat_is_scout_profile(&c->prof))   /* A265.1: the thief's warning; the running one keeps the length it began with */
        windup = c->move == CB_BITE && c->phase == CB_PH_WINDUP ? c->plen : (c->stamina_spent < 1.0f ? CB_SCOUT_FIRST_WINDUP : CB_SCOUT_BITE_WINDUP);
    if (c->mctx && move == CB_POUNCE) {        /* the gather shortens as the body already moves: a leap off the stride, from the gallop, out of the run-in */
        if (c->fo_on) { if (c->mctx == CB_CTX_FAR) windup = 6; }   /* face-off: an engage move never reads for less than 0.6 s; only the run-in leap is shorter than the standing gather */
        else if (c->mctx == CB_CTX_WALK) windup = 6;
        else if (c->mctx == CB_CTX_GALLOP || c->mctx == CB_CTX_FAR) windup = 3;
    }
    return windup;
}
void cp_combat_move_ticks(const CpCombatCreature *c, int move, int out[3])
{
    out[0] = out[1] = out[2] = 0;
    if (move < 0 || move >= CB_MOVE_COUNT) return;
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    out[0] = move_windup(c, move); out[1] = m->active; out[2] = fo_recovery(c, m, move);
}

static void begin_move(CpCombatCreature *c, int move)
{
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    float cost = move_cost(c, move);
    if(m->meter_cost){c->calcium-=m->meter_cost;c->volleys++;}
    c->stamina = cb_maxf(0.0f, c->stamina - cost);
    c->since_spend = 0;
    if (move_cooldown(move)) c->cd[move] = (uint16_t)move_cooldown(move);
    c->move = (int8_t)move;
    c->pt_mlvl = (uint8_t)((c->pt_on && move == CB_BITE && c->verb == CB_V_ATTACK && c->verb_move == (uint8_t)move) ? c->pt_lvl : 0);   /* A232: the order's hold level travels with the bite */
    c->hit_mask = 0;
    c->ptick = 0;
    /* A74: the context the order picked travels with the move; moving attacks carry the speed they were launched at */
    c->mctx = c->mhold = 0; c->mspd = 0.0f;
    if (c->ctx_on && c->verb == CB_V_ATTACK && c->verb_move == (uint8_t)move && c->vctx) {
        c->mctx = c->vctx;
        c->mhold = (uint8_t)(c->vhold && (move == CB_SPIT || move == CB_ROAR));
        if (moving_ctx(c, move, c->mctx)) c->mspd = c->spd;
    }
    const int windup = move_windup(c, move);
    c->stamina_spent += cost;   /* after the wind-up is read: a scout that has spent nothing yet gives its long first warning */
    if (windup)        { c->phase = CB_PH_WINDUP; c->plen = windup; }
    else if (m->active)   { c->phase = CB_PH_ACTIVE; c->plen = m->active; }
    else                  { c->phase = CB_PH_RECOVERY; c->plen = fo_recovery(c, m, move); }
    c->lunge_x = c->fx; c->lunge_y = c->fy;
    c->verb_started = 1;
    if (m->flags & CB_F_DASH) {
        float dx = c->fx, dy = c->fy;
        if (m->flags & CB_F_DIR) {
            const float *d = DIRS8[c->verb_dir & 7];
            dx = c->fx * d[0] - c->fy * d[1];
            dy = c->fx * d[1] + c->fy * d[0];
        }
        c->dash_x = dx; c->dash_y = dy;
    }
}

static void finish_move(CpCombatCreature *c)
{
    int was_verb = c->verb_started;
    /* a moving attack on the run overshoots: the body carries on, turns wide, and a miss costs more (exposure) */
    if (c->ctx_on && c->mctx && moving_ctx(c, c->move, c->mctx) && c->mspd >= 0.5f * cp_combat_canter_speed(c)) {
        const int body = c->move == CB_BITE || c->move == CB_POUNCE;
        c->over_t = (uint8_t)(c->fo_on ? CB_FO_OVER : ((body && !c->hit_mask) ? CB_OVER_MISS : CB_OVER_HIT));   /* face-off: 3 ticks, decelerating, then the lock turn brings the body back */
    } else c->mspd = 0.0f;
    c->mctx = c->mhold = 0;
    c->pt_mlvl = 0;
    c->move = CB_MOVE_NONE; c->phase = CB_PH_IDLE; c->ptick = c->plen = 0;
    c->verb_started = 0;
    if (was_verb && (c->verb == CB_V_ATTACK || c->verb == CB_V_GUARD || c->verb == CB_V_DODGE))
        c->verb = CB_V_IDLE;
}

static void advance_phase(CpCombatCreature *c)
{
    c->ptick++;
    if (c->ptick < c->plen) return;
    if (c->move == CB_MOVE_NONE) {                 /* a stagger ends */
        c->phase = CB_PH_IDLE; c->ptick = c->plen = 0;
        return;
    }
    const CpCombatMove *m = &CP_COMBAT_MOVES[c->move];
    c->ptick = 0;
    const int rec = fo_recovery(c, m, c->move);
    if (c->phase == CB_PH_WINDUP) {
        if (c->fo_on) {          /* the lunge line is the facing at the last wind-up tick; the dash follows it and nothing turns the body until the recovery ends */
            c->lunge_x = c->fx; c->lunge_y = c->fy;
            if ((m->flags & CB_F_DASH) && !(m->flags & CB_F_DIR) && !standing_peck(c)) { c->dash_x = c->fx; c->dash_y = c->fy; }
        }
        if (m->active)   { c->phase = CB_PH_ACTIVE;   c->plen = m->active;   return; }
        if (rec) { c->phase = CB_PH_RECOVERY; c->plen = (uint8_t)rec; return; }
    } else if (c->phase == CB_PH_ACTIVE) {
        if (rec) { c->phase = CB_PH_RECOVERY; c->plen = (uint8_t)rec; return; }
    }
    finish_move(c);
}

/* movement requested this tick, applied after planning */
typedef struct { float dx, dy; uint8_t walked, sprinted; } Disp;

static void walk(const CpCombatWorld *w, int i, Disp *d, float ux, float uy, float speed)
{
    const CpCombatCreature *c = &w->c[i];
    float step = speed * CB_DT;
    if (w->n_hills) {                               /* uphill is slower */
        float z0 = cp_combat_height(w, c->x, c->y);
        float z1 = cp_combat_height(w, c->x + ux * step, c->y + uy * step);
        float slope = (z1 - z0) / step;
        if (slope > 0.0f) step *= cb_maxf(0.4f, 1.0f - slope);
    }
    d->dx += ux * step; d->dy += uy * step;
    d->walked = 1;
}

/* A164 facing. A fighter with a living lock keeps its face on it: free at the lock turn rate, in a wind-up at 1.5 rad/s, in the active ticks and the
 * recovery of an attack not at all (the lunge line is chosen at the last wind-up tick and the punish window is real); a guard keeps tracking. */
static void fo_face(CpCombatWorld *w, int i)
{
    CpCombatCreature *c = &w->c[i];
    if (!c->alive || c->stun_t > 0 || c->fear_t || !fo_lock_ok(w, c, i)) return;
    float ux, uy;
    if (c->phase == CB_PH_IDLE) {
        if (c->verb != CB_V_IDLE && c->verb != CB_V_GUARD && c->verb != CB_V_DODGE) return;   /* the other verbs turn as they move */
        dir_to(c, &w->c[(int)c->lock], &ux, &uy);
        turn_by(c, ux, uy, c->lk_c, c->lk_s);
    } else if (c->phase == CB_PH_WINDUP) {
        dir_to(c, &w->c[(int)c->lock], &ux, &uy);
        if (c->move == CB_BITE && c->plen > CB_FO_BASE_WINDUP) {    /* A222: a longer wind-up tracks at a lower rate, the same total angle (0.45 rad) as the 3-tick one */
            const float ang = (CB_FO_WINDUP_RAD * (float)CB_FO_BASE_WINDUP) / (float)c->plen;
            const float tc = cb_cos(ang);
            turn_by(c, ux, uy, tc, sqrtf(1.0f - tc * tc));
        } else
        turn_by(c, ux, uy, CB_FO_WINDUP_COS, CB_FO_WINDUP_SIN);
    } else if (c->phase == CB_PH_ACTIVE && c->move != CB_MOVE_NONE && (CP_COMBAT_MOVES[c->move].flags & CB_F_GUARD)) {
        dir_to(c, &w->c[(int)c->lock], &ux, &uy);
        turn_by(c, ux, uy, c->lk_c, c->lk_s);
    }
}

/* A164: the heading order of a fighter with a lock. Split along the line to the target: forward closes in (the sprint order x 1.5), sideways circles it
 * at half the run speed holding the gap it started at (both mix: a spiral in), backward is dropped (hold ground), except a 1 m hurt retreat within
 * 0.5 s of a hit and, with the sprint held for 0.5 s, a turn and run (flee). Returns 2 when the order became a flee. */
static int fo_move(CpCombatWorld *w, int i, Disp *d, float hx, float hy, int prev_mode)
{
    CpCombatCreature *c = &w->c[i];
    const CpCombatCreature *t = &w->c[(int)c->lock];
    float ux, uy;
    const float dist = dir_to(c, t, &ux, &uy);
    const float gap = dist - cp_combat_body_radius(&c->prof) - cp_combat_body_radius(&t->prof);
    const float tx = -uy, ty = ux;                       /* the left perpendicular of the line to the target (y up) */
    const float f = hx * ux + hy * uy, s = hx * tx + hy * ty;
    const int fwd = f > CB_FO_DEAD, side = s > CB_FO_DEAD || s < -CB_FO_DEAD, back = f < -CB_FO_DEAD && !fwd && !side;
    const float sp = walk_speed(c);
    float vx = 0.0f, vy = 0.0f;
    const int sprint_held = c->vhold != 0;
    if (!back) { c->back_t = 0; c->ret_t = 0; }
    if (side) {
        if (prev_mode != CB_FO_CIRCLE || fwd) c->circle_gap = gap;       /* latched when the strafe starts; a spiral in follows its own gap */
        /* the tangent step is an arc around the target (a small-angle rotation: + - * / only), so the gap does not drift outwards and a close strafe
         * is not measured as a retreat */
        const float sg = s > 0.0f ? 1.0f : -1.0f;
        float th = CB_FO_CIRCLE_K * sp * CB_DT / (dist > 0.05f ? dist : 0.05f);
        if (th > 0.8f) th = 0.8f;
        const float th2 = th * th;
        const float cth = 1.0f - th2 * 0.5f * (1.0f - th2 / 12.0f), sth = th * (1.0f - th2 / 6.0f * (1.0f - th2 / 20.0f));
        const float phi_s = -sg * sth;                          /* rotating the vector target -> me clockwise moves it along +t */
        const float rx = -ux * dist, ry = -uy * dist;
        const float nrx = rx * cth - ry * phi_s, nry = rx * phi_s + ry * cth;
        vx = (nrx - rx) / CB_DT; vy = (nry - ry) / CB_DT;
        float corr = CB_FO_GAP_K * (gap - c->circle_gap);   /* only inward: the arc drifts a little outwards, but a foe that closes in is never backed away from (backward is dropped) */
        if (corr > sp) corr = sp; else if (corr < 0.0f) corr = 0.0f;
        vx += ux * corr; vy += uy * corr;
        c->fo_mode = CB_FO_CIRCLE;
    }
    if (fwd) {
        float k = 1.0f;
        if (sprint_held && c->stamina >= CB_SPRINT_COST) {
            k = CB_STAGE_SPRINT_K;
            c->stamina -= CB_SPRINT_COST; c->stamina_spent += CB_SPRINT_COST; c->since_spend = 0;
            d->sprinted = 1;
        }
        vx += ux * sp * k; vy += uy * sp * k;
        const float top = sp * k, v2 = vx * vx + vy * vy;
        if (v2 > top * top) { const float sc = top / sqrtf(v2); vx *= sc; vy *= sc; }   /* a diagonal is no faster than straight on */
    }
    if (back) {
        if (sprint_held) { if (c->back_t < 250) c->back_t++; } else c->back_t = 0;
        if (c->back_t >= CB_FO_FLEE_BACK) {
            c->verb = CB_V_FLEE; c->verb_target = c->lock; c->verb_ticks = CB_FLEE_TICKS; c->fo_mode = CB_FO_FLEE;
            c->ret_t = 0;
            return 2;
        }
        if (c->ret_t == 0 && c->hurt_t <= CB_FO_HURT_TICKS) c->ret_t = CB_FO_RETREAT_TICKS;
        if (c->ret_t) {
            const float step = CB_FO_RETREAT_M / (float)CB_FO_RETREAT_TICKS / CB_DT;
            vx = -ux * step; vy = -uy * step;
            if (--c->ret_t == 0) c->hurt_t = 250;       /* one retreat per hit */
        } else c->fo_mode = CB_FO_HOLD;
    }
    const float v = sqrtf(vx * vx + vy * vy);
    float px = c->x, py = c->y;
    if (v > 1e-6f) {
        walk(w, i, d, vx / v, vy / v, v);
        px += vx * CB_DT; py += vy * CB_DT;
    }
    float lx = t->x - px, ly = t->y - py;                  /* face where the target will be seen from the end of this step */
    if (lx * lx + ly * ly > 1e-8f) { norm_or(&lx, &ly, ux, uy); turn_by(c, lx, ly, c->lk_c, c->lk_s); }
    return 0;
}

/* A232 pointer mode. The speed a fighter moves at when it is outside the reach of every engaged foe (a living fighter of another team under the face-off rules): CB_PT_ESCAPE_K x the
 * fastest of their chase speeds, never below its own sprint (run x CB_STAGE_SPRINT_K), so a runner pulls away from any chaser. 0 when some foe is within CB_PT_REACH_M (surface gap) or there
 * is none. Starting values, tests/test_pointer.c. */
float cp_combat_escape_speed(const CpCombatWorld *w, int id)
{
    const CpCombatCreature *c = &w->c[id];
    float fastest = 0.0f;
    for (int j = 0; j < w->n; j++) {
        const CpCombatCreature *o = &w->c[j];
        if (j == id || !o->alive || o->team == c->team || !o->fo_on) continue;
        const float dx = o->x - c->x, dy = o->y - c->y;
        const float gap = sqrtf(dx * dx + dy * dy) - cp_combat_body_radius(&c->prof) - cp_combat_body_radius(&o->prof);
        if (gap <= CB_PT_REACH_M) return 0.0f;
        const float ch = cp_combat_chase_speed(o);
        if (ch > fastest) fastest = ch;
    }
    if (fastest <= 0.0f) return 0.0f;
    const float run = base_speed(c) * CB_STAGE_SPRINT_K;
    const float esc = fastest * CB_PT_ESCAPE_K;
    return esc > run ? esc : run;
}

/* A232: the heading order of a pointer-mode fighter with a lock. The heading is a world direction: it is followed as asked, at run speed (the sprint order x 1.5 while the stamina lasts),
 * forward, sideways or back, at full speed (no split along the line to the foe, no stand-still, no flee turn). A slow status does not slow it. Outside every foe's reach it is the
 * escape speed above. The body keeps facing the lock. */
static void pt_move(CpCombatWorld *w, int i, Disp *d, float hx, float hy)
{
    CpCombatCreature *c = &w->c[i];
    const CpCombatCreature *t = &w->c[(int)c->lock];
    float speed = base_speed(c);
    const float esc = cp_combat_escape_speed(w, i);
    if (esc > 0.0f) speed = esc;
    else if (c->vhold != 0 && c->stamina >= CB_SPRINT_COST) {
        speed *= CB_STAGE_SPRINT_K;
        c->stamina -= CB_SPRINT_COST; c->stamina_spent += CB_SPRINT_COST; c->since_spend = 0;
        d->sprinted = 1;
    }
    c->back_t = 0; c->ret_t = 0;
    c->fo_mode = CB_FO_FREE;
    walk(w, i, d, hx, hy, speed);
    const float px = c->x + hx * speed * CB_DT, py = c->y + hy * speed * CB_DT;
    float ux, uy;
    dir_to(c, t, &ux, &uy);
    float lx = t->x - px, ly = t->y - py;                  /* face where the target will be seen from the end of this step */
    if (lx * lx + ly * ly > 1e-8f) { norm_or(&lx, &ly, ux, uy); turn_by(c, lx, ly, c->lk_c, c->lk_s); }
}

static void plan(CpCombatWorld *w, int i, Disp *d)
{
    CpCombatCreature *c = &w->c[i];
    const int prev_mode = c->fo_mode;
    if (c->fo_on) { c->fo_mode = CB_FO_FREE; fo_face(w, i); }
    if (c->alive && c->stun_t == 0 && layered(c)) {      /* A74: the attack plays over the gait, the legs keep going toward the target */
        float lx, ly;
        if (!c->fo_on && c->verb_target >= 0 && c->verb_target < w->n && w->c[(int)c->verb_target].alive) {   /* face-off: fo_face turned it (wind-up) or froze it */
            dir_to(c, &w->c[(int)c->verb_target], &lx, &ly);
            turn_toward(c, lx, ly);
        }
        walk(w, i, d, c->fx, c->fy, c->mspd);
        c->mspd *= CB_MOM_DECAY;
        return;
    }
    if (!c->alive || c->stun_t > 0 || c->phase != CB_PH_IDLE) return;
    if (c->over_t && c->verb == CB_V_IDLE && c->mspd > 0.0f) {   /* overshoot: the run does not stop on the spot */
        walk(w, i, d, c->fx, c->fy, c->mspd);
        c->mspd *= c->fo_on ? 0.6f : 0.85f;
    }

    float ux, uy, dist;
    if(c->fear_t && c->fear_src<w->n){dir_to(c,&w->c[c->fear_src],&ux,&uy);walk(w,i,d,-ux,-uy,walk_speed(c));return;}
    switch (c->verb) {
    case CB_V_IDLE:
        return;
    case CB_V_MOVE: {
        /* Absolute directions use literals, independent of browser trig. */
        static const float dirs[8][2] = {
            {1,0}, {0.70710678f,-0.70710678f}, {0,-1}, {-0.70710678f,-0.70710678f},
            {-1,0}, {-0.70710678f,0.70710678f}, {0,1}, {0.70710678f,0.70710678f}
        };
        if (c->verb_dir == -1) {
            ux = (float)c->heading_x; uy = (float)c->heading_y;
            float length = sqrtf(ux * ux + uy * uy);
            ux /= length; uy /= length;
        } else { ux = dirs[(int)c->verb_dir][0]; uy = dirs[(int)c->verb_dir][1]; }
        if (c->pt_on && fo_lock_ok(w, c, i)) { pt_move(w, i, d, ux, uy); return; }   /* A232: pointer mode: the heading is a world direction */
        if (fo_lock_ok(w, c, i)) {                       /* A164: the heading is relative to the foe */
            if (fo_move(w, i, d, ux, uy, prev_mode) != 2) return;
            plan(w, i, d);                               /* the order became a flee: do it now */
            return;
        }
        turn_toward(c, ux, uy);
        walk(w, i, d, ux, uy, walk_speed(c));
        return;
    }
    case CB_V_APPROACH: {
        const CpCombatCreature *t = &w->c[(int)c->verb_target];
        if (!t->alive) { c->verb = CB_V_IDLE; return; }
        dist = dir_to(c, t, &ux, &uy);
        if (dist - (cp_combat_body_radius(&c->prof) + cp_combat_body_radius(&t->prof)) <= CB_APPROACH_GAP) {
            c->verb = CB_V_IDLE; return;
        }
        turn_toward(c, ux, uy);
        walk(w, i, d, ux, uy, walk_speed(c));
        return;
    }
    case CB_V_ATTACK: {
        const CpCombatCreature *t = &w->c[(int)c->verb_target];
        int mv = c->verb_move;
        if (!t->alive || !cp_combat_move_available(c, mv)) { c->verb = CB_V_IDLE; return; }
        const CpCombatMove *m = &CP_COMBAT_MOVES[mv];
        dist = dir_to(c, t, &ux, &uy);
        float gap = dist - cp_combat_body_radius(&t->prof);
        if ((m->flags&CB_F_GUARD) || gap <= cb_reach(w, c, mv) * 0.92f + chase_extra(w, c, t, m)) {
            int aligned = (c->fx * ux + c->fy * uy) >= cb_cos(m->arc * (c->pt_on ? 0.4f : 0.25f));   /* AL-23: the pointer player bites from a little further off its line (the hit takes 0.5): beside a foe that circles at its own turning speed it never got there and the click gave no bite */
            if (!aligned) { turn_toward(c, ux, uy); return; }
            if (c->cd[mv]) { turn_toward(c, ux, uy); return; }   /* recharging: hold the standing order */
            if (tok_denied(w, i, mv)) { turn_toward(c, ux, uy); return; }   /* CR-1: no token yet, the order stands and tries again next tick */
            if(c->calcium < CP_COMBAT_MOVES[mv].meter_cost){ev_add(w,CB_EV_NO_METER,i,i,mv,0);c->verb=CB_V_IDLE;return;}
            if (mv == CB_PECK && gap < CB_PECK_MIN_RUN) {      /* no run-up */
                int jab = c->hit_mask && c->since_spend <= CB_CHAIN_TICKS;
                if (!jab && cp_combat_move_available(c, CB_BITE) && cp_combat_move_equipped(c, CB_BITE) && !c->cd[CB_BITE]) mv = CB_BITE;
                if (c->stamina >= move_cost(c, mv)) {
                    begin_move(c, mv);
                    tok_note(w, i);
                    if (mv == CB_PECK) { c->dash_x = c->dash_y = 0.0f; c->cd[CB_PECK] = 0; }    /* the jab does not spend the opener's cooldown */
                }
                else { turn_toward(c, ux, uy); ev_add(w, CB_EV_NO_STAMINA, i, i, mv, 0.0f); }
                return;
            }
            if (c->stamina >= move_cost(c, mv)) {
                begin_move(c, mv);
                tok_note(w, i);
                if (mv == CB_SPIT && stage_mode(w)) c->mctx = CB_CTX_FAR;   /* every stage spit is a lob: the state says so (the viewer picks the lob wind-up and drops its own cosmetic blob) */
                if (layered(c)) { walk(w, i, d, c->fx, c->fy, c->mspd); c->mspd *= CB_MOM_DECAY; }   /* no stop on the launch tick */
            }
            else { turn_toward(c, ux, uy); ev_add(w, CB_EV_NO_STAMINA, i, i, mv, 0.0f); }
            return;
        }
        turn_toward(c, ux, uy);
        float sp = walk_speed(c);
        if (c->fo_on && c->ctx_on && c->vctx != CB_CTX_FAR && gap > CB_FO_CIRCLE_GAP) c->vctx = CB_CTX_FAR;   /* a standing order that finds its target in the run-in band runs in (a chase of a fleeing foe) */
        if (c->ctx_on) {
            if (c->vctx == CB_CTX_FAR) sp *= (c->ctx_on == CB_CTX_STAGE ? CB_STAGE_SPRINT_K : CB_RUN_K);                    /* far band: the run-in is a burst */
            else if ((c->vctx == CB_CTX_WALK || c->vctx == CB_CTX_GALLOP) && c->spd > CB_MOVING_SPD && c->spd < sp) sp = c->spd;   /* keeps the pace it was pressed at */
        }
        if (c->ctx_on && c->team == w->c[0].team && t->team != c->team && is_fleeing(t)) {
            const float run = walk_speed(c) * (c->ctx_on == CB_CTX_STAGE ? CB_STAGE_SPRINT_K : CB_RUN_K);   /* the chase of a runner is a sprint at any gap */
            if (run > sp) sp = run;   /* free, like the run-in of the far band: the stamina is for the bites */
        }
        walk(w, i, d, ux, uy, sp);
        return;
    }
    case CB_V_GUARD:
        if (c->stamina >= move_cost(c, CB_GUARD)) begin_move(c, CB_GUARD);
        else ev_add(w, CB_EV_NO_STAMINA, i, i, CB_GUARD, 0.0f);
        return;
    case CB_V_DODGE:
        if (c->stamina >= move_cost(c, CB_DODGE)) begin_move(c, CB_DODGE);
        else ev_add(w, CB_EV_NO_STAMINA, i, i, CB_DODGE, 0.0f);
        return;
    case CB_V_FLEE: {
        const CpCombatCreature *t = &w->c[(int)c->verb_target];
        if (!t->alive || c->verb_ticks == 0) { c->verb = CB_V_IDLE; return; }
        dist = dir_to(c, t, &ux, &uy);
        /* a player's flee under the face-off (a turn and run) goes on until the lock breaks (CB_FO_LOCK_RANGE); every other flee stops at 14 m as before */
        if (dist - (cp_combat_body_radius(&c->prof) + cp_combat_body_radius(&t->prof)) > ((c->fo_on && c->ctx_on) ? CB_FO_LOCK_RANGE + 6.0f : CB_FLEE_DONE_GAP)) {
            c->verb = CB_V_IDLE; return;
        }
        c->verb_ticks--;
        if (c->fo_on) c->fo_mode = CB_FO_FLEE;
        ux = -ux; uy = -uy;
        turn_toward(c, ux, uy);
        float sp = walk_speed(c);
        float flee_cost = CB_SPRINT_COST;
        if (w->c[0].ctx_on == CB_CTX_STAGE && i != 0 && c->team != w->c[0].team) { const float burst = c->prof.stamina / (float)CB_FLEE_BURST_TICKS; if (burst > flee_cost) flee_cost = burst; }   /* a wild runner tires; the player's flee does not */
        if (c->stamina >= flee_cost) {
            sp *= (c->ctx_on == CB_CTX_STAGE ? CB_STAGE_SPRINT_K : CB_SPRINT_SPEED);
            c->stamina -= flee_cost; c->stamina_spent += flee_cost;
            c->since_spend = 0;
            d->sprinted = 1;
        }
        walk(w, i, d, ux, uy, sp);
        return;
    }
    }
}

/* ---- hit evaluation ---- */
typedef struct {
    const CpCombatCounter *rule;     /* primary rule or NULL                       */
    const CpCombatCounter *alt;      /* first non-AVOID rule (if the primary is AVOID) */
    float flank, height;
} HitEval;

static const CpCombatCounter *find_rule(const CpCombatCreature *a, const CpCombatCreature *d,
                                        int move, float gap, int skip_avoid)
{
    if (d->move == CB_MOVE_NONE) return NULL;
    const CpCombatMove *dm = &CP_COMBAT_MOVES[d->move];
    for (int k = 0; k < CP_COMBAT_N_COUNTERS; k++) {
        const CpCombatCounter *r = &CP_COMBAT_COUNTERS[k];
        if (r->attack >= 0 && r->attack != move) continue;
        if (r->defend != d->move) continue;
        if (!(r->phases & CB_PH_BIT(d->phase))) continue;
        if (r->max_gap > 0.0f && gap > r->max_gap) continue;
        if (skip_avoid && r->effect == CB_EFF_AVOID) continue;
        if (dm->flags & CB_F_GUARD) {              /* a guard only covers its front */
            float ux, uy;
            float dist = dir_to(d, a, &ux, &uy);
            if (!in_cone(d, ux, uy, dist, dm->arc)) continue;
        }
        return r;
    }
    return NULL;
}

static float flank_mult(const CpCombatCreature *a, const CpCombatCreature *d)
{
    float ux, uy;
    dir_to(d, a, &ux, &uy);                         /* defender -> attacker */
    float c = d->fx * ux + d->fy * uy;
    if (c >= 0.5f) return 1.0f;
    if (c > -0.5f) return CB_FLANK_SIDE;
    return CB_FLANK_BACK;
}

static float height_mult(const CpCombatWorld *w, const CpCombatCreature *a, const CpCombatCreature *d)
{
    if (!w->n_hills) return 1.0f;
    float dz = cp_combat_height(w, a->x, a->y) - cp_combat_height(w, d->x, d->y);
    return 1.0f + CB_HEIGHT_K * cb_clampf(dz, 0.0f, CB_HEIGHT_MAX);
}

static HitEval eval_hit(const CpCombatWorld *w, const CpCombatCreature *a,
                        const CpCombatCreature *d, int move, float gap)
{
    HitEval e;
    e.rule = find_rule(a, d, move, gap, 0);
    e.alt = (e.rule && e.rule->effect == CB_EFF_AVOID) ? find_rule(a, d, move, gap, 1) : NULL;
    e.flank = flank_mult(a, d);
    e.height = height_mult(w, a, d);
    return e;
}

void cp_combat_preview(const CpCombatWorld *w, int atk, int move, int tgt, CpCombatPreview *out)
{
    memset(out, 0, sizeof(*out));
    out->flank = out->height = out->counter = 1.0f;
    if (atk < 0 || atk >= w->n || tgt < 0 || tgt >= w->n || atk == tgt) return;
    if (move < 0 || move >= CB_MOVE_COUNT) return;
    const CpCombatCreature *a = &w->c[atk], *d = &w->c[tgt];
    const CpCombatMove *m = &CP_COMBAT_MOVES[move];
    float ux, uy;
    float dist = dir_to(a, d, &ux, &uy);
    out->gap = dist - cp_combat_body_radius(&d->prof);
    out->in_reach = out->gap <= move_reach(w, a, move);
    out->in_arc = in_cone(a, ux, uy, dist, m->arc);
    HitEval e = eval_hit(w, a, d, move, out->gap);
    out->flank = e.flank; out->height = e.height;
    if (e.rule) {
        out->effect = e.rule->effect;
        out->counter = (e.rule->effect == CB_EFF_AVOID) ? 0.0f : e.rule->mult;
    }
    out->damage = move_damage(w, a, move) * e.flank * e.height * out->counter;
}

/* ------------------------------------------------------------------ *
 * The tick.
 * ------------------------------------------------------------------ */
typedef struct {
    uint8_t atk, def;
    int8_t move;
    float gap;
    HitEval ev;
    float damage, payment;
    uint8_t spent, avoided, blocked, broke, interrupted, status;
    uint8_t proj;      /* A69: a spit projectile arriving (the owner's own state no longer matters) */
    float   k;         /* damage multiplier of the projectile (charged glob) */
} Hit;

static void separate(CpCombatWorld *w)
{
    for (int pass = 0; pass < (w->c[0].pt_on ? 24 : 2); pass++) {   /* A232 pointer-4: knocked bodies pile into each other; many more passes keep the clump apart (a soft player, A232 item 5, resolves a chain slowly) */
        for (int i = 0; i < w->n; i++) {
            if (!w->c[i].alive) continue;
            for (int j = i + 1; j < w->n; j++) {
                if (!w->c[j].alive) continue;
                CpCombatCreature *a = &w->c[i], *b = &w->c[j];
                if (cp_combat_pt_dashing(a) || cp_combat_pt_dashing(b)) continue;   /* A232: a dashing body passes through bodies; the dash pushes it clear at its end */
                /* play-1128 (note 542efd): the player no longer passes through its own side; no two bodies overlap (A108 pass-through retired) */
                float dx = b->x - a->x, dy = b->y - a->y;
                float d2 = dx * dx + dy * dy;
                float min = cp_combat_body_radius(&a->prof) + cp_combat_body_radius(&b->prof);
                if (d2 >= min * min) continue;
                float nx, ny, d;
                if (d2 < 1e-10f) { nx = 1.0f; ny = 0.0f; d = 0.0f; }
                else { d = sqrtf(d2); nx = dx / d; ny = dy / d; }
                float pa = 0.5f, pb = 0.5f;   /* the share of the overlap each body gives way */
                if (w->c[0].pt_on && a->team != b->team && (i == 0 || j == 0)) { if (i == 0) { pa = CB_PT_SOFT_PLAYER; pb = 1.0f - CB_PT_SOFT_PLAYER; } else { pb = CB_PT_SOFT_PLAYER; pa = 1.0f - CB_PT_SOFT_PLAYER; } }   /* A232 pointer-4 item 5: the player takes 0.1 of the overlap with a foe, the foe 0.9 (friends 0.5), so a ring of foes cannot pin it */
                if (pass == 0 && w->c[0].pt_on) {   /* A232 pointer-4 item 7: a body knocked into another staggers it (not the player) */
                    if (a->kbx * a->kbx + a->kby * a->kby >= CB_PT_BUMP_SPEED * CB_PT_BUMP_SPEED && a->kbx * nx + a->kby * ny > 0.0f && !b->pt_on && !(b->phase == CB_PH_RECOVERY && b->move == CB_MOVE_NONE)) stagger(b, CB_PT_BUMP_TICKS);
                    if (b->kbx * b->kbx + b->kby * b->kby >= CB_PT_BUMP_SPEED * CB_PT_BUMP_SPEED && b->kbx * nx + b->kby * ny < 0.0f && !a->pt_on && !(a->phase == CB_PH_RECOVERY && a->move == CB_MOVE_NONE)) stagger(a, CB_PT_BUMP_TICKS);
                }
                const float over = min - d;
                a->x -= nx * over * pa; a->y -= ny * over * pa;
                b->x += nx * over * pb; b->y += ny * over * pb;
            }
        }
        for (int i = 0; i < w->n; i++) {
            CpCombatCreature *c = &w->c[i];
            float rad = cp_combat_body_radius(&c->prof);
            c->x = cb_clampf(c->x, rad, CB_ARENA_W - rad);
            c->y = cb_clampf(c->y, rad, CB_ARENA_H - rad);
        }
    }
}

static int gather_hits(const CpCombatWorld *w, Hit *hits)
{
    int nh = 0;
    for (int i = 0; i < w->n; i++) {
        const CpCombatCreature *a = &w->c[i];
        if (!a->alive || a->phase != CB_PH_ACTIVE || a->move == CB_MOVE_NONE) continue;
        const CpCombatMove *m = &CP_COMBAT_MOVES[a->move];
        if (m->flags & (CB_F_SELF|CB_F_GUARD)) continue;
        if (!(m->flags & CB_F_SWEEP) && a->hit_mask) continue;   /* single-hit move already spent */

        int best = -1,second=-1; float best_d = 0.0f,second_d=0.0f;
        for (int j = 0; j < w->n; j++) {
            const CpCombatCreature *t = &w->c[j];
            if (j == i || !t->alive || t->team == a->team) continue;
            if (a->hit_mask & (1u << j)) continue;
            float ux, uy;
            float dist = dir_to(a, t, &ux, &uy);
            float gap = dist - cp_combat_body_radius(&t->prof);
            int ok;
            if (standing_peck(a))
                ok = gap <= CB_PECK_JAB_REACH;
            else if (m->flags & CB_F_DASH)
                ok = dist - (cp_combat_body_radius(&a->prof) + cp_combat_body_radius(&t->prof)) <= CB_CONTACT_GAP + chase_extra(w, a, t, m);
            else
                ok = gap <= m->reach + chase_extra(w, a, t, m);
            if (!ok || !in_cone(a, ux, uy, dist, m->arc)) continue;
            if (m->flags & CB_F_SWEEP) {
                Hit *h = &hits[nh++];
                h->atk = (uint8_t)i; h->def = (uint8_t)j; h->move = a->move; h->gap = gap; h->proj = 0; h->k = 1.0f;
            } else if (best < 0 || dist < best_d) { second=best;second_d=best_d;best = j; best_d = dist; }
            else if(second<0||dist<second_d){second=j;second_d=dist;}
        }
        int selected[2]={best,second};
        if(m->max_targets>1 && second>=0 && second<best){selected[0]=second;selected[1]=best;}
        int count=m->max_targets>1?2:1;
        for(int k=0;k<count;k++)if(selected[k]>=0){
            int j=selected[k];const CpCombatCreature *t=&w->c[j];Hit *h=&hits[nh++];
            h->atk=(uint8_t)i;h->def=(uint8_t)j;h->move=a->move;h->proj=0;h->k=1.0f;
            h->gap=sqrtf((t->x-a->x)*(t->x-a->x)+(t->y-a->y)*(t->y-a->y))-cp_combat_body_radius(&t->prof);
        }
    }
    return nh;
}

static void apply_status(CpCombatWorld *w, int atk, int def, const CpCombatMove *m)
{
    CpCombatCreature *d = &w->c[def];
    if (!d->alive || m->status == CB_ST_NONE) return;
    switch (m->status) {
    case CB_ST_FEAR: d->fear_t=m->status_ticks;d->fear_src=(uint8_t)atk;cancel_move(d);break;
    case CB_ST_KNOCKDOWN:
    case CB_ST_STUN:
        if (d->stun_t < m->status_ticks) d->stun_t = m->status_ticks;
        stagger(d, 0);
        ev_add(w, CB_EV_STUNNED, atk, def, -1, (float)m->status_ticks);
        break;
    case CB_ST_BLEED:
        if (d->bleed_t < m->status_ticks) {
            d->bleed_t = m->status_ticks;
            d->bleed_src = (int8_t)atk;
        }
        break;
    case CB_ST_SLOW:  if (d->slow_t  < m->status_ticks) d->slow_t  = m->status_ticks; break;
    case CB_ST_BURN:
        if (d->burn_t < m->status_ticks) d->burn_t = m->status_ticks;
        d->burn_src = (int8_t)atk;
        break;
    }
}

/* A69: a context spit fires a projectile on its active tick; the damage lands when the shot arrives, at the target's predicted
 * position (leading: fixed-point iteration, 4 passes, over the target's last velocity). The hit-scan of the old spit is suppressed
 * by marking the target hit; the arrival below is the real hit and goes through the same counter rules (a dodge in time avoids it). */
static void proj_spawn(CpCombatWorld *w)
{
    const int stage = stage_mode(w);
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive || c->move != CB_SPIT || c->phase != CB_PH_ACTIVE || c->ptick != 0) continue;
        if (!stage && (!c->ctx_on || !c->mctx)) continue;
        if (c->verb_target < 0 || c->verb_target >= w->n || !w->c[(int)c->verb_target].alive) continue;
        const int tg = c->verb_target;
        const CpCombatCreature *t = &w->c[tg];
        int slot = -1;
        for (int k = 0; k < CB_MAX_PROJ; k++) if (!w->proj[k].alive) { slot = k; break; }
        if (slot < 0) continue;
        const int far = c->mctx == CB_CTX_FAR;
        /* on the stage every spit is a lob (a glob you can follow with the eye) that flies by distance, at least CB_SPIT_MIN_TICKS */
        const int kind = stage ? (c->mhold ? CB_PROJ_LOB_CHARGED : CB_PROJ_LOB)
                               : (c->mhold ? (far ? CB_PROJ_LOB_CHARGED : CB_PROJ_GLOB) : (far ? CB_PROJ_LOB : CB_PROJ_JET));
        const int fixed = stage ? 0 : (kind == CB_PROJ_JET ? 0 : (kind == CB_PROJ_GLOB ? 8 : (kind == CB_PROJ_LOB ? 11 : 13)));   /* ticks of flight: lab 0.81 / 1.12 / 1.27 s */
        const float speed = stage ? CB_SPIT_SPEED : CB_JET_SPEED;
        float ax = t->x, ay = t->y;
        int ticks = fixed ? fixed : 1;
        for (int pass = 0; pass < 4; pass++) {
            if (!fixed) {
                float dx = ax - c->x, dy = ay - c->y;
                ticks = (int)(sqrtf(dx * dx + dy * dy) / (speed * CB_DT)) + 1;
                if (stage && ticks < CB_SPIT_MIN_TICKS) ticks = CB_SPIT_MIN_TICKS;
                if (stage && ticks > CB_SPIT_MAX_TICKS) ticks = CB_SPIT_MAX_TICKS;
                if (ticks > 30) ticks = 30;
            }
            ax = t->x + t->vx * (float)ticks * CB_DT;
            ay = t->y + t->vy * (float)ticks * CB_DT;
        }
        CpCombatProj *p = &w->proj[slot];
        p->alive = 1; p->owner = (uint8_t)i; p->kind = (uint8_t)kind; p->t_left = (uint8_t)(ticks + 1); p->x = ax; p->y = ay;
        c->hit_mask |= (uint8_t)(1u << tg);
        ev_add(w, CB_EV_PROJECTILE, i, tg, CB_SPIT, (float)ticks);
    }
}
static int proj_arrive(CpCombatWorld *w, Hit *hits, int nh)
{
    for (int k = 0; k < CB_MAX_PROJ; k++) {
        CpCombatProj *p = &w->proj[k];
        if (!p->alive) continue;
        if (--p->t_left > 0) continue;
        p->alive = 0;
        const CpCombatCreature *o = &w->c[p->owner];
        int best = -1; float best_d = 0.0f;
        for (int j = 0; j < w->n; j++) {
            const CpCombatCreature *t = &w->c[j];
            if (!t->alive || t->team == o->team) continue;
            float dx = t->x - p->x, dy = t->y - p->y, d = sqrtf(dx * dx + dy * dy);
            if (d > cp_combat_body_radius(&t->prof) + CB_SPLASH) continue;
            if (best < 0 || d < best_d) { best = j; best_d = d; }
        }
        if (best < 0 || nh >= CB_MAX_CREATURES * CB_MAX_CREATURES) continue;
        Hit *h = &hits[nh++];
        const CpCombatCreature *t = &w->c[best];
        h->atk = p->owner; h->def = (uint8_t)best; h->move = CB_SPIT; h->proj = 1;
        h->k = (p->kind == CB_PROJ_GLOB || p->kind == CB_PROJ_LOB_CHARGED) ? CB_GLOB_K : 1.0f;
        float dx = t->x - o->x, dy = t->y - o->y;
        h->gap = sqrtf(dx * dx + dy * dy) - cp_combat_body_radius(&t->prof);
    }
    return nh;
}
/* momentum: a moving attack at speed hits harder (starting values, combat_test checks them) */
static float momentum(const CpCombatCreature *a, const Hit *h)
{
    if (h->proj || !a->ctx_on || !a->mctx || !moving_ctx(a, h->move, a->mctx)) return 1.0f;
    float m = a->mspd / (2.0f * cp_combat_canter_speed(a));
    return 1.0f + CB_MOM_DMG * cb_clampf(m, 0.0f, 1.0f);
}

/* A232 pointer-4: the damage factor of an opening hit. `open` has one bit per combat index of a foe the stage holds open; only the pointer-mode player's hits count. */
static float pt_open_k(const CpCombatCreature *a, int def, uint32_t open) { return (a->pt_on && ((open >> def) & 1u)) ? CB_PT_OPEN_K : 1.0f; }

/* A232 pointer-4 item 2: a heavy player hit (bite level CB_PT_HEAVY_FROM and up, an opening hit, any dash hit) cancels a foe's wind-up and staggers it CB_PT_INT_STAGGER ticks; a light bite does not. */
/* A265.2: the mound's guards and its leader hit the pointer-mode player for less than anybody else (CB_PT_GUARD_HIT_K); a scout is as it was */
static float pt_raider_hit(const CpCombatWorld *w, const CpCombatCreature *a, int def) { return w->c[def].pt_on && cp_combat_is_raider_profile(&a->prof) && !cp_combat_is_scout_profile(&a->prof) ? CB_PT_GUARD_HIT_K : 1.0f; }
static int pt_heavy_bite(const CpCombatCreature *a, int move, float open_k) { return a->pt_on && ((move == CB_BITE && (int)a->pt_mlvl >= CB_PT_HEAVY_FROM) || open_k > 1.0f); }
static void pt_interrupt(CpCombatWorld *w, int atk, int def, int move)
{
    CpCombatCreature *d = &w->c[def];
    if (d->move == CB_BITE && cp_combat_is_scout_profile(&d->prof)) return;   /* A265.1: nothing breaks the thief's warning */
    if (!d->alive || d->hp <= 0.0f || d->move == CB_MOVE_NONE || d->phase != CB_PH_WINDUP || (CP_COMBAT_MOVES[d->move].flags & (CB_F_SELF | CB_F_GUARD))) return;
    stagger(d, CB_PT_INT_STAGGER); d->interrupted++;
    ev_add(w, CB_EV_INTERRUPTED, atk, def, move, 0.0f);
}

static void resolve_hits(CpCombatWorld *w, uint32_t open)
{
    Hit hits[CB_MAX_CREATURES * CB_MAX_CREATURES];
    proj_spawn(w);
    int nh = gather_hits(w, hits);
    nh = proj_arrive(w, hits, nh);
    if (!nh) return;

    /* Counter/flank/height and cancellations all read the same snapshot.
     * gather_hits orders hits by ascending attacker id, then defender id. */
    uint8_t cancelled[CB_MAX_CREATURES] = { 0 };
    float stamina[CB_MAX_CREATURES];
    int killer[CB_MAX_CREATURES];
    for (int i = 0; i < w->n; i++) { stamina[i] = w->c[i].stamina; killer[i] = -1; }
    for (int k = 0; k < nh; k++) {
        Hit *h = &hits[k];
        h->ev = eval_hit(w, &w->c[h->atk], &w->c[h->def], h->move, h->gap);
        if (h->ev.rule && h->ev.rule->effect == CB_EFF_INTERRUPT) cancelled[h->def] = 1;
    }

    /* Record every outcome before mutating creatures. Defence is paid from a
     * copy, in attacker-id order; even an exhausted guard remains the snapshot
     * guard for later hits. Variance consumes one draw per uncancelled hit. */
    for (int k = 0; k < nh; k++) {
        Hit *h = &hits[k];
        h->damage = h->payment = 0;
        h->spent = h->avoided = h->blocked = h->broke = h->interrupted = 0;
        h->status = 1;
        if (cancelled[h->atk] && !h->proj) continue;
        const CpCombatCreature *a = &w->c[h->atk], *d = &w->c[h->def];
        float var = cp_rng_range(&w->rng[CB_RNG_HIT], CB_VAR_LO, CB_VAR_HI);
#ifdef CP_COMBAT_TEST
        if (test_fixed_variance) var = 1.0f;
#endif
        if (cp_combat_pt_invuln(d)) { h->status = 0; continue; }   /* A232: the unhittable start of a dash: no damage, no counter rule, no payment; the attacker's move is spent and recovers as usual */
        float base = move_damage(w, a, h->move) * (h->move == CB_PECK && standing_peck(a) ? CB_PECK_JAB_K : 1.0f) * h->ev.flank * h->ev.height * var * momentum(a, h) * h->k * pt_open_k(a, h->def, open) * (a->pt_on ? CB_PT_BITE_K : 1.0f) * pt_raider_hit(w, a, h->def);
        h->damage = base;
        float *pool = &stamina[h->def];
        const CpCombatCounter *r = h->ev.rule;
        if (r && r->effect == CB_EFF_AVOID) {
            if (*pool >= r->stamina) {
                h->payment = r->stamina; h->spent = h->avoided = 1;
                h->damage = 0; h->status = 0;
                h->damage*=1.f-(float)d->mineral*.0025f;
        *pool -= h->payment;
                continue;
            }
            r = h->ev.alt;
        }
        if (r) {
            switch (r->effect) {
            case CB_EFF_NEGATE:
            case CB_EFF_REDUCE:
            case CB_EFF_PIERCE: {
                float gl = 1.0f + CB_GUARD_LEVEL_K * (float)(d->prof.guard > 0 ? d->prof.guard - 1 : 0);
                const TierMod *tm=tier_mod(d,CB_PART_GUARD);
                float cost = base * r->stamina * (1.f-tm->block_cost) / (gl+tm->guard_factor);
                h->spent = 1;
                if (*pool >= cost) {
                    h->payment = cost;
                    h->damage = base * r->mult;
                    h->status = r->effect==CB_EFF_PIERCE; h->blocked = 1;
                } else {
                    h->payment = *pool; h->broke = 1;
                }
                break;
            }
            case CB_EFF_BREAK:
                h->damage = base * r->mult;
                h->payment = cb_clampf(r->stamina, 0.0f, *pool);
                h->spent = h->broke = 1;
                h->interrupted = r->ticks ? r->ticks : 1;
                break;
            case CB_EFF_INTERRUPT:
                h->damage = base * r->mult;
                h->interrupted = r->ticks ? r->ticks : 1;
                break;
            default: break;
            }
        }
        h->damage*=1.f-(float)d->mineral*.0025f;
        *pool -= h->payment;
    }

    /* Apply every recorded hit, including overkill and status on a target
     * whose HP crossed zero earlier in this pass. Death happens only below. */
    for (int k = 0; k < nh; k++) {
        const Hit *h = &hits[k];
        CpCombatCreature *a = &w->c[h->atk], *d = &w->c[h->def];
        a->hit_mask |= (uint8_t)(1u << h->def);
        if (cancelled[h->atk] && !h->proj) continue;
        d->stamina -= h->payment; d->stamina_spent += h->payment;
        if (h->spent) d->since_spend = 0;
        if (h->avoided) {
            /* AVOID ticks are the whiff stagger: the attacker over-commits
             * and the evader is released to punish, as with a block below. */
            if (h->ev.rule->ticks) {
                stagger(a, h->ev.rule->ticks);
                if (d->move == h->ev.rule->defend) cancel_move(d);
            }
            d->dodged++;
            ev_add(w, CB_EV_DODGED, h->atk, h->def, h->move, 0);
        }
        if (h->blocked) {
            /* NEGATE/REDUCE ticks describe the attacker's riposte stagger.
             * A successful block releases the defensive commitment. Outcomes
             * still use the shared snapshot, including multi-attacker blocks. */
            if (h->ev.rule->ticks) {
                stagger(a, h->ev.rule->ticks);
                if (d->move == h->ev.rule->defend) cancel_move(d);
            }
            d->blocked++;
            ev_add(w, CB_EV_BLOCKED, h->atk, h->def, h->move, h->damage);
        }
        if (h->broke) {
            ev_add(w, CB_EV_GUARD_BROKEN, h->atk, h->def, h->move, 0);
            if (!h->interrupted) { stagger(d, 0); d->stun_t = CB_GUARD_BREAK_STUN; }
        }
        if (h->interrupted) {
            if (!h->broke) ev_add(w, CB_EV_INTERRUPTED, h->atk, h->def, h->move, 0);
            stagger(d, h->interrupted); d->interrupted++;
        }
        if (h->damage > 0) {
            /* Mineral shell: up to 25% mitigation, paid for by 30% slower movement. */
            d->hp -= h->damage;
            if (d->fo_on) d->hurt_t = 0;
            d->dmg_taken += h->damage; d->hits_taken++;
            a->dmg_dealt += h->damage; a->hits++;
            if (killer[h->def] < 0) killer[h->def] = h->atk;
            ev_add(w, CB_EV_HIT, h->atk, h->def, h->move, h->damage);
            if (w->c[0].pt_on && h->atk == 0 && !h->proj && pt_heavy_bite(a, h->move, pt_open_k(a, h->def, open))) pt_interrupt(w, h->atk, h->def, h->move);
            if (w->c[0].pt_on && (h->atk == 0 || h->def == 0)) {          /* A232 pointer-4 item 3: every hit on or by the pointer player knocks the body back along the hit; the A72 cap is lifted here */
                float kx, ky, v0 = CB_PT_KB_LIGHT;
                if (h->atk == 0 && pt_heavy_bite(a, h->move, pt_open_k(a, h->def, open))) v0 = CB_PT_KB_HEAVY;
                dir_to(a, d, &kx, &ky);
                d->kbx = kx * v0; d->kby = ky * v0;
            } else
            if (a->ctx_on && a->mctx && !h->proj && !h->blocked) {      /* A72: knockback = base + 0.5 x closing speed; the charge recoils both */
                float kx, ky, v0 = CB_KB_BASE + 0.5f * a->mspd;
                if (v0 > CB_KB_MAX) v0 = CB_KB_MAX;
                dir_to(a, d, &kx, &ky);
                d->kbx = kx * v0; d->kby = ky * v0;
                if (a->mctx == CB_CTX_FAR && h->move == CB_BITE) { a->kbx = -kx * 0.5f * v0; a->kby = -ky * 0.5f * v0; }
            }
        }
        /* A265.4: the biter is pricked: a share of its own bite, and pushed back off the spines (the hurt reaction every hit has: event, flash, recoil) */
        if (h->damage > 0 && !h->proj && h->move == CB_BITE && (d->prof.grip_traits & CB_TRAIT_THORNS)) {
            const float prick = fmaxf(CB_THORNS_MIN, CB_THORNS_K * h->damage);
            float kx, ky;
            a->hp -= prick;
            if (a->fo_on) a->hurt_t = 0;
            a->dmg_taken += prick; a->hits_taken++; d->dmg_dealt += prick;
            if (killer[h->atk] < 0) killer[h->atk] = h->def;
            dir_to(d, a, &kx, &ky);
            a->kbx = kx * CB_PT_KB_LIGHT; a->kby = ky * CB_PT_KB_LIGHT;
            ev_add(w, CB_EV_HIT, h->def, h->atk, CB_MOVE_THORNS, prick);
        }
        if (h->status){CpCombatMove mod=CP_COMBAT_MOVES[h->move];mod.status_ticks+=tier_mod(a,mod.part)->status;if(h->k>1.0f)mod.status_ticks=(uint8_t)(mod.status_ticks*2);apply_status(w, h->atk, h->def, &mod);}
    }
    for (int i = 0; i < w->n; i++) {
        w->c[i].stamina = stamina[i];
        if (w->c[i].hp <= 0) kill(w, i, killer[i]);
    }
}

/* A232: one tick of every dashing body (pointer mode). It moves along its direction by len/ticks, hits each living foe its path segment crosses once (the segment against the foe's
 * circle of both radii, the foe where this tick's walking left it), and on its last tick is pushed out of any body it ends inside along the dash direction. */
static void dash_pass(CpCombatWorld *w, uint32_t open)
{
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!cp_combat_pt_dashing(c)) continue;
        const int level = c->pt_mlvl;
        const float rad = cp_combat_body_radius(&c->prof), step = cp_combat_dash_len(level) / (float)c->plen;
        const float ax = c->x, ay = c->y;
        const float nx = cb_clampf(ax + c->dash_x * step, rad, CB_ARENA_W - rad), ny = cb_clampf(ay + c->dash_y * step, rad, CB_ARENA_H - rad);
        const float sx = nx - ax, sy = ny - ay, l2 = sx * sx + sy * sy;
        for (int j = 0; j < w->n; j++) {
            CpCombatCreature *o = &w->c[j];
            if (j == i || !o->alive || o->team == c->team || (c->hit_mask & (1u << j))) continue;
            const float rr = rad + cp_combat_body_radius(&o->prof);
            float t = l2 > 1e-12f ? ((o->x - ax) * sx + (o->y - ay) * sy) / l2 : 0.0f;
            t = cb_clampf(t, 0.0f, 1.0f);
            const float qx = ax + sx * t - o->x, qy = ay + sy * t - o->y;
            if (qx * qx + qy * qy > rr * rr) continue;
            c->hit_mask |= (uint8_t)(1u << j);
            const float dmg = cp_combat_dash_damage(level) * (1.0f - (float)o->mineral * 0.0025f) * pt_open_k(c, j, open);
            o->hp -= dmg;
            if (o->fo_on) o->hurt_t = 0;
            o->dmg_taken += dmg; o->hits_taken++;
            c->dmg_dealt += dmg; c->hits++;
            ev_add(w, CB_EV_HIT, i, j, CB_MOVE_NONE, dmg);   /* move NONE marks a dash hit: the heavy hit of the pointer fight */
            o->kbx = c->dash_x * CB_PT_KB_DASH; o->kby = c->dash_y * CB_PT_KB_DASH;   /* A232 pointer-4 item 3: a dash hit knocks the foe on along the dash */
            if (o->hp > 0.0f) pt_interrupt(w, i, j, CB_MOVE_NONE);   /* A232 pointer-4: any dash hit is heavy */
            if (o->hp <= 0.0f) kill(w, j, i);
        }
        c->x = nx; c->y = ny;
        if ((int)c->ptick + 1 >= (int)c->plen) {   /* last tick: leave no body overlapped, pushed on along the dash */
            for (int pass = 0; pass < CB_MAX_CREATURES; pass++) {
                int moved = 0;
                for (int j = 0; j < w->n; j++) {
                    const CpCombatCreature *o = &w->c[j];
                    if (j == i || !o->alive) continue;
                    const float rr = rad + cp_combat_body_radius(&o->prof);
                    const float vx = c->x - o->x, vy = c->y - o->y, d2 = vx * vx + vy * vy;
                    if (d2 >= rr * rr) continue;
                    const float b = vx * c->dash_x + vy * c->dash_y;
                    float disc = b * b - (d2 - rr * rr);
                    if (disc < 0.0f) disc = 0.0f;
                    const float push = -b + sqrtf(disc) + 0.001f;
                    c->x += c->dash_x * push; c->y += c->dash_y * push;
                    moved = 1;
                }
                if (!moved) break;
            }
            c->x = cb_clampf(c->x, rad, CB_ARENA_W - rad); c->y = cb_clampf(c->y, rad, CB_ARENA_H - rad);
            c->hit_mask = 0; c->pt_mlvl = 0;
        }
    }
}

/* A232 pointer-4: the knockback step (dx,dy) of body i stops where it touches the first living body in its path (dashing bodies are passed through); a body hit at CB_PT_BUMP_SPEED or more is staggered
 * CB_PT_BUMP_TICKS (not the player). Straight-line geometry, + - * / and sqrtf only. */
static void pt_kb_clip(CpCombatWorld *w, int i, float *dx, float *dy)
{
    CpCombatCreature *c = &w->c[i];
    const float len = sqrtf(*dx * *dx + *dy * *dy);
    if (len < 1e-6f || cp_combat_pt_dashing(c)) return;
    const float ux = *dx / len, uy = *dy / len, ri = cp_combat_body_radius(&c->prof);
    float best = len; int hit = -1;
    for (int j = 0; j < w->n; j++) {
        const CpCombatCreature *o = &w->c[j];
        if (j == i || !o->alive || cp_combat_pt_dashing(o)) continue;
        const float tx = o->x - c->x, ty = o->y - c->y, along = tx * ux + ty * uy;
        if (along <= 0.0f) continue;
        const float rr = ri + cp_combat_body_radius(&o->prof), perp2 = tx * tx + ty * ty - along * along;
        if (perp2 >= rr * rr) continue;
        float s = along - sqrtf(rr * rr - perp2);
        if (s < 0.0f) s = 0.0f;
        if (s < best) { best = s; hit = j; }
    }
    if (hit < 0) return;
    *dx = ux * best; *dy = uy * best;
    CpCombatCreature *o = &w->c[hit];
    if (c->kbx * c->kbx + c->kby * c->kby >= CB_PT_BUMP_SPEED * CB_PT_BUMP_SPEED && !o->pt_on && !(o->phase == CB_PH_RECOVERY && o->move == CB_MOVE_NONE)) stagger(o, CB_PT_BUMP_TICKS);
}

uint64_t cp_combat_step(CpCombatWorld *w) { return cp_combat_step_pt(w, 0); }

uint64_t cp_combat_step_pt(CpCombatWorld *w, uint32_t open)
{
    Disp disp[CB_MAX_CREATURES];
    memset(disp, 0, sizeof(disp));
    w->n_ev = 0;

    /* 1. bleeding */
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive || c->bleed_t == 0) continue;
        c->hp -= CB_BLEED_DPT;
        c->dmg_taken += CB_BLEED_DPT;
        if (c->bleed_src >= 0 && c->bleed_src < w->n) w->c[c->bleed_src].dmg_dealt += CB_BLEED_DPT;
        if (c->hp <= 0.0f) kill(w, i, c->bleed_src);
    }

    /* 1b. burning (the flame): the same bookkeeping as bleeding */
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive || c->burn_t == 0) continue;
        c->hp -= CB_BURN_DPT;
        c->dmg_taken += CB_BURN_DPT;
        if (c->burn_src >= 0 && c->burn_src < w->n) w->c[c->burn_src].dmg_dealt += CB_BURN_DPT;
        if (c->hp <= 0.0f) kill(w, i, c->burn_src);
    }

    float ox[CB_MAX_CREATURES], oy[CB_MAX_CREATURES], kdx[CB_MAX_CREATURES], kdy[CB_MAX_CREATURES];
    for (int i = 0; i < w->n; i++) { ox[i] = w->c[i].x; oy[i] = w->c[i].y; kdx[i] = kdy[i] = 0.0f; }

    /* 2. verbs decide: walk, turn, or launch a move */
    for (int i = 0; i < w->n; i++) plan(w, i, &disp[i]);

    /* 3. dashes (charge, dodge) while active; then apply all movement */
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive || c->phase != CB_PH_ACTIVE || c->move == CB_MOVE_NONE) continue;
        const CpCombatMove *m = &CP_COMBAT_MOVES[c->move];
        if (c->fo_on && !(m->flags & CB_F_DASH) && CP_FACEOFF_MOVES[c->move].lunge_m > 0.0f && !c->hit_mask) {
            /* A164: a bite or a claw steps into the target along its lunge line, and stops at contact */
            float st = CP_FACEOFF_MOVES[c->move].lunge_m / (float)m->active;
            if (c->lock >= 0 && c->lock < w->n && w->c[(int)c->lock].alive) {
                /* it stops at contact, and never covers more than half the gap (the other one may step in too): two bodies never pass through each other */
                const CpCombatCreature *t = &w->c[(int)c->lock];
                float lx, ly, dd = dir_to(c, t, &lx, &ly);
                const float surf = dd - cp_combat_body_radius(&c->prof) - cp_combat_body_radius(&t->prof);
                const float room = surf <= CB_CONTACT_GAP ? 0.0f : (surf - CB_CONTACT_GAP) * 0.5f;
                if (st > room) st = room;
            }
            disp[i].dx += c->lunge_x * st; disp[i].dy += c->lunge_y * st;
            continue;
        }
        if (!(m->flags & CB_F_DASH)) continue;
        if (!(m->flags & CB_F_SWEEP) && c->hit_mask && !(m->flags & CB_F_SELF)) continue; /* dash ends on contact */
        if (standing_peck(c)) continue;
        if (!c->fo_on && c->move == CB_PECK && c->verb_target >= 0 && c->verb_target < w->n && w->c[(int)c->verb_target].alive) {
            /* the gallop homes on its target (A65): the run-up is straight but the last metres follow the target, so it does not run past */
            const CpCombatCreature *t = &w->c[(int)c->verb_target];
            float hx = t->x - c->x, hy = t->y - c->y, hl = sqrtf(hx * hx + hy * hy);
            if (hl > 1e-4f) { c->dash_x = hx / hl; c->dash_y = hy / hl; c->fx = c->dash_x; c->fy = c->dash_y; }
        }
        float step = fo_lunge_m(c, m, c->move) / (float)m->active;
        if (c->medium == CB_WATER) step *= 0.5f;
        disp[i].dx += c->dash_x * step;
        disp[i].dy += c->dash_y * step;
    }
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive) continue;
        float rad = cp_combat_body_radius(&c->prof);
        if (c->kbx != 0.0f || c->kby != 0.0f) {            /* knockback slides the body, decaying */
            kdx[i] = c->kbx * CB_DT; kdy[i] = c->kby * CB_DT;
            if (w->c[0].pt_on) pt_kb_clip(w, i, &kdx[i], &kdy[i]);   /* A232 pointer-4: a heavy knock covers more than a body width in a tick: it stops at the first body in its way (and bumps it) instead of passing through */
            disp[i].dx += kdx[i]; disp[i].dy += kdy[i];
            c->kbx *= CB_KB_DECAY; c->kby *= CB_KB_DECAY;
            if (c->kbx * c->kbx + c->kby * c->kby < 0.0025f) c->kbx = c->kby = 0.0f;
        }
        c->x = cb_clampf(c->x + disp[i].dx, rad, CB_ARENA_W - rad);
        c->y = cb_clampf(c->y + disp[i].dy, rad, CB_ARENA_H - rad);
    }
    dash_pass(w, open);
    separate(w);
    for (int i = 0; i < w->n; i++) {                       /* derived velocity (not hashed): what the next press and the projectile lead read */
        CpCombatCreature *c = &w->c[i];
        if (!c->alive) { c->vx = c->vy = c->spd = 0.0f; continue; }
        c->vx = (c->x - ox[i] - kdx[i]) / CB_DT; c->vy = (c->y - oy[i] - kdy[i]) / CB_DT;
        c->spd = sqrtf(c->vx * c->vx + c->vy * c->vy);
    }

    /* 4. hits of this tick, simultaneously */
    resolve_hits(w, open);

    /* 5. end of tick: phases, timers, stamina */
    for (int i = 0; i < w->n; i++) {
        CpCombatCreature *c = &w->c[i];
        if (!c->alive) continue;
        if (c->phase != CB_PH_IDLE) advance_phase(c);
        if(c->fear_t)c->fear_t--;
        if (c->stun_t)  c->stun_t--;
        if (c->slow_t)  c->slow_t--;
        if (c->bleed_t) c->bleed_t--;
        if (c->burn_t)  c->burn_t--;
        if (c->over_t && --c->over_t == 0 && c->phase == CB_PH_IDLE) c->mspd = 0.0f;
        if (c->phase == CB_PH_IDLE && !disp[i].sprinted && c->since_spend >= CB_REGEN_DELAY) {
            float rg = disp[i].walked ? CB_REGEN * 0.5f : CB_REGEN;
            c->stamina = c->stamina + rg;
            if (c->stamina > c->prof.stamina) c->stamina = c->prof.stamina;
        }
        if (c->since_spend < 255) c->since_spend++;
        if (c->fo_on && c->hurt_t < 250) c->hurt_t++;
        for (int k = 0; k < CB_MOVE_COUNT; k++) if (c->cd[k]) c->cd[k]--;
    }

    w->tick++;
    w->hash = cp_combat_hash(w);
    return w->hash;
}

uint64_t cp_combat_replay(const CpCombatSetup *s, const CpCombatLogEntry *log,
                          int n_log, int ticks, uint64_t *hashes)
{
    CpCombatWorld w;
    cp_combat_reset(&w, s);
    int li = 0;
    uint64_t h = w.hash;
    for (int t = 0; t < ticks; t++) {
        while (li < n_log && log[li].tick <= t) {
            if (log[li].tick == t) cp_combat_order(&w, log[li].id, &log[li].act);
            li++;
        }
        h = cp_combat_step(&w);
        if (hashes) hashes[t] = h;
    }
    return h;
}
