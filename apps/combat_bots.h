/* Scripted combat bots and a duel runner, shared by apps/combat_tourney.c and
 * tests/test_combat.c. Not part of core/: bots read the world through the
 * public combat.h API and act only through cp_combat_order, exactly like any
 * other agent, so an action log of their orders replays bit-for-bit. */
#ifndef COMBAT_BOTS_H
#define COMBAT_BOTS_H

#include "cpore/combat.h"

enum {
    BOT_IDLE = 0,      /* does nothing                                              */
    BOT_RANDOM,        /* random verb, random legal move, re-rolled every few ticks */
    BOT_GREEDY,        /* best expected damage per committed tick          */
    BOT_COUNTER,       /* answers the opponent's current wind-up with its counter   */
    BOT_SPAM,          /* fixed attack, or defence plus a safe punish (payoff matrix)            */
    BOT_COUNTER_NAIVE, /* legacy counter rows only, P4 surprise control */
    BOT_KIND_COUNT
};

typedef struct {
    int      kind;
    CpRng    rng;
    int      spam_move;      /* BOT_SPAM; GREEDY + sidestep_first: committed lunge */
    int      filler;         /* BOT_SPAM: move used while spam_move is unavailable;
                                CB_MOVE_NONE = idle (default)                       */
    int      delay;          /* ticks to wait before the first order                */
    int      reaction;       /* COUNTER/SPAM: sees a wind-up once it is this many
                                ticks old (default 2, i.e. 200 ms)                  */
    int      ranged_commit;  /* keep a selected shot through its turn/approach     */
    int      timer;          /* BOT_RANDOM: ticks until the next re-roll; every other kind under fo_on: the back-dodge cooldown */
    /* A164 faceoff-3: the wild face-off layer. Used only for a fighter with fo_on (arena bots and goldens never read them). */
    int      sidestep_first; /* an engage move (charge, pounce, peck) is preceded by a lateral dodge and a 3-tick hold facing the foe: FL3's telegraph */
    int      stalk_t;        /* patience: ticks of stalking left before an attack attempt (-1: draw it when the foe is in the stalk band, 0: attack now) */
    int      stalk_sw;       /* ticks until the stalk circles the other way                                        */
    int      stalk_dir;      /* +1 left of the line to the foe, -1 right, 0 not drawn yet                          */
    int      fo_atk;         /* ticks an attack order has been closing in (0: none); past CB_FO_BOT_CLOSE_MAX the bot gives up and stalks */
    int      side_st;        /* sidestep_first: 0 idle, 1 dodge ordered, 2 holding, 3 lunge armed                                 */
    int      side_t;         /* sidestep_first: hold ticks left                                                    */
    int      patience_lo, patience_n;   /* stalk patience is drawn from patience_lo .. patience_lo + patience_n - 1 ticks (0, 0: by kind: greedy 10..25, others 25..40) */
} CpBot;

/* Face-off layer starting values (docs/briefs/faceoff-3.md); every one is checked by tests/test_faceoff.c. */
#define CB_FO_BOT_STALK_GAP     4.0f   /* surface gap a melee stalk circles at: the middle of the circle band (strike band edge about 2 m, circle band to 6 m) */
#define CB_FO_BOT_SPIT_GAP      11.0f  /* play-1128 bd4ec3: the gap a wild spitter holds on the stage (a little over half the spit range: it throws from range; starting value, tests/test_spit.c) */
#define CB_FO_BOT_STALK_SLACK   1.5f   /* the stalk band is the stalk gap plus this: patience counts down inside it only                */
#define CB_FO_BOT_PATIENCE_LO   10     /* ticks of stalking before an attack attempt: territorial/greedy draw 10..25, timid/counter 25..40  */
#define CB_FO_BOT_PATIENCE_MID  25
#define CB_FO_BOT_PATIENCE_HI   40
#define CB_FO_BOT_PAT_AGGR_N    10     /* aggressive creatures (Garfio): 10..19 ticks, the shortest stalk                                                */
#define CB_FO_BOT_SWITCH_LO     15     /* the stalk circles the other way every 15..30 ticks (1.5-3 s)                                    */
#define CB_FO_BOT_SWITCH_HI     30
#define CB_FO_BOT_CLOSE_MAX     60     /* an attack order that has not begun after 6 s is dropped                                          */
#define CB_FO_BOT_HOLD          3      /* sidestep_first: ticks facing the foe between the dodge and the engage move                       */
#define CB_FO_BOT_BACK_CD       15     /* ticks between two back dodges of a ranged bot                                                      */

/* New bleed contributes new_timer-1 ticks; existing timer is future damage. */
int bot_bleed_gain(int new_timer, int remaining_ticks);
/* Ticks before a creature can next start anything (0 = free now). */
int bot_locked_ticks(const CpCombatCreature *c);
const char *bot_name(int kind);
void bot_init(CpBot *b, int kind, uint32_t seed);
/* Returns 1 and fills *out if the bot wants to (re)issue a standing order. */
int  bot_decide(CpBot *b, const CpCombatWorld *w, int self, int foe, CpCombatAction *out);

/* ---- duels ---- */
typedef struct {
    int    winner;           /* 0, 1, or -1 for a draw                              */
    int    ticks;
    float  hp[2];            /* final hp                                            */
    float  dealt[2];         /* damage dealt                                        */
    float  spent[2];         /* stamina spent                                       */
    int    calcium_spent[2],volleys[2];
    int    n_hashes;
} CpDuelResult;

/* Two creatures facing each other `dist` metres apart on a flat arena. */
void duel_setup(CpCombatSetup *s, uint32_t seed, const CpCombatProfile *p0,
                const CpCombatProfile *p1, float dist);

/* Run any number of bots (one per creature, each aiming at its nearest living
 * enemy) for max_ticks, or until one team is left if stop_early. Orders are
 * logged and per-tick hashes stored as in duel_run. */
void bots_run(const CpCombatSetup *s, CpBot *bots, int max_ticks, int stop_early,
              CpCombatLogEntry *log, int log_cap, int *n_log,
              uint64_t *hashes, CpCombatWorld *final_world);

/* Run a duel between two bots until one dies or max_ticks. If `log` is non-NULL
 * every order issued is appended (up to log_cap) and *n_log is set; if `hashes`
 * is non-NULL it receives the per-tick hashes (res->ticks entries, the duel
 * stops when one creature is dead). */
void duel_run(const CpCombatSetup *s, CpBot *b0, CpBot *b1, int max_ticks,
              CpCombatLogEntry *log, int log_cap, int *n_log,
              uint64_t *hashes, CpDuelResult *res);

/* named profiles used by the tourney and the tests */
#define N_PROFILES 5
extern const char *const PROFILE_NAME[N_PROFILES];
extern const CpCombatProfile PROFILES[N_PROFILES];

#endif
