/* EV-1 tie-in: drives the REAL core (core/src/stage_*.c) through every transition of the abstract prologue model
 * (tools/proof/prologue_model.py) and prints what it did in the model's own vocabulary:
 *     TIE <case> <model rule> | <before as 20 numbers> | <after as 20 numbers>
 * `make proof` hands these lines to `prologue_model.py --check-tie`, which applies the same rule to the same "before" and fails when the
 * real "after" is not among the model's successors. Also asserts the numbers the model copies from the core (egg count, DNA amounts, the
 * evolve threshold read by bisection, the pack size) and the five findings about the herd (a dead leader, too few free grazers).
 * Not covered here: the GDScript half (quest.gd), see godot/game/tests/prologue_quest_tie.gd.
 * The world is the first loop's shape on flat ground (grazer herd of 4, raider mound of 5 with 2 scouts, three siblings), AI off: creatures
 * only move where this file puts them, the raid, the herd's beats, the bonds, the pack and the death rules are the core's own code. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static CpStageWorld w, w2;
static CpStageSetup su;
static int flag_egg, done_mask, checks;
enum { NEED_MODEL = CP_STAGE_FIRST_GROWTH_DNA, PUA_COST_MODEL = 8, EXTRA_UNITS_MODEL = 9, UNIT_MODEL = 12 };
enum { G0 = 0, SC0 = 4, SC1 = 5, GUARD0 = 6, LEADER_R = 8, SIB0 = 9 };
enum { RK = 2 };  /* index of the raider nest in setup.nests */
#define CHECK(c, what) do { checks++; if (!(c)) { printf("FAIL tie: %s (line %d)\n", what, __LINE__); exit(1); } } while (0)
static const char *BODY = "{\"schema\":\"cpore.creature/4\",\"name\":\"Starter\",\"nodes\":[{\"y\":1,\"z\":-2,\"r\":0.1},{\"y\":1,\"z\":-1,\"r\":0.5},{\"y\":1,\"z\":0,\"r\":0.6},{\"y\":1,\"z\":1,\"r\":0.1}],\"parts\":[{\"type\":\"pico\",\"t\":1,\"ang\":0,\"size\":1}%s],\"skin\":{\"pat\":0,\"wet\":0.3,\"scale\":7,\"cA\":\"#aabbcc\",\"cB\":\"#112233\",\"cC\":\"#ffffff\",\"sk\":\"endo\"},\"regions\":[]}";

static void steps(int n) { for (int i = 0; i < n; i++) { cp_stage_step(&w, NULL); } }
static int ev_count(int type, int move) {
    int n = 0;
    for (uint32_t k = 0; k < w.ev_total && k < CP_STAGE_MAX_EVENTS; k++) {
        const CpStageEvent *e = &w.events[(w.ev_total - 1 - k) % CP_STAGE_MAX_EVENTS];
        if (e->type == type && (move < 0 || e->move == move)) n++;
    }
    return n;
}
static void dbg(int op, int id, float x, float z, int a) {
    CpStageDebug d = { op, id, a, 0, x, z };
    (void)d;
}
static int kill_op(int idx) { CpStageDebug d; memset(&d, 0, sizeof d); d.op = CP_STAGE_DBG_KILL; d.id = idx + 1; return cp_stage_debug(&w, &d); }

#define NS 22
static int opened[NS];                 /* the state the core opens in, in the model's words */
static void absS(int o[NS]);
static void world(unsigned seed) {
    cp_stage_setup_default(&su, seed);
    su.terrain = CP_STAGE_FLAT;
    su.nest_x = su.nest_z = 0;
    su.n = 9;
    for (int i = 0; i < 4; i++) {
        su.wild[i] = (CpStageSpawn){ .x = 40 + i, .z = 40, .home_x = 40, .home_z = 40, .species = 0, .bot = -1, .profile = CP_STAGE_SPECIES[0].profile };
        su.wild[i].profile.radius_cm = 60;
        su.wild[i].profile.hp = 60;
    }
    static const int role[5] = { CP_RAIDER_SCOUT, CP_RAIDER_SCOUT, CP_RAIDER_GUARD, CP_RAIDER_GUARD, CP_RAIDER_LEADER };
    for (int j = 0; j < 5; j++) {
        CpCombatProfile p = cp_stage_raider_profile(role[j]);
        su.wild[4 + j] = (CpStageSpawn){ .x = 70 + j, .z = 3, .home_x = 70, .home_z = 3, .species = 2, .bot = -1, .profile = p };
    }
    su.player.mouth = 1;
    su.multi = 1;
    su.n_family = 3;
    for (int j = 0; j < 3; j++) su.family[j] = (CpStageSpawn){ .x = (float[]){ -4, 4, 0 }[j], .z = (float[]){ 2, 2, 7 }[j] };
    su.n_nests = 3;
    su.nests[0] = (CpStageNestSpawn){ .kind = CP_NEST_HOME, .leader = -1 };
    su.nests[1] = (CpStageNestSpawn){ .kind = CP_NEST_GRAZER, .x = 40, .z = 40, .leader = 0, .members = 0xF };
    su.nests[2] = (CpStageNestSpawn){ .kind = CP_NEST_RAIDER, .x = 70, .z = 0, .hp = 190, .leader = LEADER_R, .members = 0x1F0 };
    memset(&w, 0, sizeof w);
    CHECK(!cp_stage_reset(&w, &su), "the first-loop-shaped world resets");
    CpStageDebug d; memset(&d, 0, sizeof d);
    d.op = CP_STAGE_DBG_FLAGS; d.a = CP_STAGE_FLAG_AI_OFF | CP_STAGE_FLAG_JOIN_NOW;
    CHECK(!cp_stage_debug(&w, &d), "AI off");
    cp_stage_set_walk(&w, 1);
    flag_egg = 0; done_mask = 0;
    /* A263.2: the prologue opens with the egg on the scout (START in prologue_model.py; the tie line "start" shows it) */
    CHECK(w.nests.nest[RK].raid_kind == CP_RAID_RETURN && w.nests.nest[RK].eggs_held == 1 && w.parts.eggs == 2 && w.nests.nest[RK].raid_t == CP_RAID_OPEN_T, "the world opens on the chase");
    absS(opened);
    /* here nothing is stolen yet and the first scout waits (a mound at the player's door opens like this), so that each case below shows one rule alone */
    { CpStageNest *n = &w.nests.nest[RK]; n->raid_kind = CP_RAID_WAIT; n->raider = 0; n->eggs_held = 0; n->raid_t = 700; w.parts.eggs = 3;
      w.wild[SC0].x = w.wild[SC0].goal_x = 70; w.wild[SC0].z = w.wild[SC0].goal_z = 3; }
    (void)dbg;
}
static CpStageNest *mound(void) { return &w.nests.nest[RK]; }
static CpStageNest *herd(void) { return &w.nests.nest[1]; }
static int party_scout(void) { return (mound()->raider & (1u << SC0)) ? SC0 : (mound()->raider & (1u << SC1)) ? SC1 : -1; }
static int in_pack(int i) { return cp_stage_pack_slot(&w, i) >= 0; }

/* the quest glue of first_quest.gd/quest.gd, replicated: the flag, the five conditions, the QUEST payment (verbs only, as the game sends them) */
static const int REWARD[5] = { 10, 10, 5, 20, 25 };
static int pack_g(void) { int n = 0; for (int i = 0; i < 4; i++) n += in_pack(i) && !w.wild[i].dead; return n; }
static void qt(void) {
    if (ev_count(35, 3) > 0 || mound()->state == CP_NEST_BROKEN) flag_egg = 1;      /* quest.gd _remember (the dead-scout rule is checked separately) */
    for (int again = 1; again;) {
        again = 0;
        int d = done_mask, nw = -1;
        if (!(d & 1) && flag_egg) nw = 0;
        else if (!(d & 2) && pack_g() >= 1) nw = 1;                /* A265.3: a friend counts while the egg is away */
        else if (!(d & 4) && (d & 2) && pack_g() >= 2) nw = 2;
        else if (!(d & 8) && (d & 1) && mound()->state == CP_NEST_BROKEN) nw = 3;
        else if (!(d & 16) && (d & 4) && (d & 8) && w.ancestry.count > 1 && w.social.dna_total >= NEED_MODEL) nw = 4;
        if (nw >= 0) {
            done_mask |= 1 << nw;
            CpStageInput q = { .verb = CP_STAGE_QUEST, .target = nw, .move = REWARD[nw] };
            CHECK(cp_stage_order(&w, &q) == 0, "the QUEST payment is accepted");
            CHECK(cp_stage_order(&w, &q) == -1, "a task is never paid twice");
            again = 1;
        }
    }
}
static void run(int n) { for (int i = 0; i < n; i++) { cp_stage_step(&w, NULL); qt(); } }
static int imin(int a, int b) { return a < b ? a : b; }
/* A265.2: the player gives the first bite and then only stands there: the siblings beside them bite on. The same transition as a mound the player breaks alone. */
static int mates_break_mound(void) {
    for (int i = SC0; i <= LEADER_R; i++) if (!w.wild[i].dead) kill_op(i);
    w.player.x = mound()->x - 3; w.player.z = mound()->z;
    for (int j = 0; j < 3; j++) { w.wild[SIB0 + j].x = mound()->x - 4; w.wild[SIB0 + j].z = mound()->z + 2 * (j - 1); }
    int mates = 0;
    const int flags = w.debug_flags;
    w.debug_flags &= ~CP_STAGE_FLAG_AI_OFF;                                /* the siblings act */
    for (int t = 0; t < 1500 && mound()->state == CP_NEST_ALIVE; t++) {
        if (w.active < 0 && w.order.verb == CP_STAGE_CONTINUE && !w.nests.bite_cd) {
            CpStageInput in = { .verb = CP_STAGE_ATTACK, .target = CP_NEST_ID + RK, .move = CB_BITE };
            cp_stage_order(&w, &in);
        }
        const uint32_t ev = w.ev_total;
        run(1);
        for (uint32_t k = ev; k < w.ev_total; k++) { const CpStageEvent *e = &w.events[k % CP_STAGE_MAX_EVENTS]; mates += e->type == CP_STAGE_EV_NEST && e->move == 0 && e->by > 0; }
    }
    w.debug_flags = flags;
    CHECK(mates >= 6, "the siblings gave a good part of the bites");
    return mound()->state == CP_NEST_BROKEN;
}
/* the state in the model's vocabulary (22 numbers, see F in prologue_model.py). A243.1: the herd's leader is whoever nest.leader names now. */
static void absS(int o[NS]) {
    int sc = (!w.wild[SC0].dead) + (!w.wild[SC1].dead);
    int ps = party_scout();
    int egg = 0;
    if (mound()->eggs_held) egg = (mound()->raid_kind == CP_RAID_RETURN && ps >= 0) ? 1 : 2;
    else if (mound()->food_left == 1) egg = 3;
    const int L = herd()->leader;
    int gu = 0, gx = 0, gb = 0, gn = 0, gp = 0, sp = 0, so = 0;
    for (int i = 0; i < 4; i++) {
        const CpStageSocialCreature *c = &w.social.c[i];
        if (w.wild[i].dead) continue;
        if (i != L && !c->bonded && !c->ever_bonded) gu++;
        if (i != L && !c->bonded && c->ever_bonded) gx++;
        if (c->bonded && !in_pack(i)) { gb++; gn += !(c->ever_bonded & 2); }
        if (in_pack(i)) gp++;
    }
    for (int i = SIB0; i < SIB0 + 3 && i < w.setup.n; i++) if (cp_stage_family(&w, i) && !w.wild[i].dead) { if (in_pack(i)) sp++; else so++; }
    int v[NS] = { w.parts.lost ? 0 : w.parts.eggs, mound()->raid_kind == CP_RAID_SPINES ? CP_RAID_DONE : mound()->raid_kind /* A265.4: a fight, not a raid: it takes no egg and opens or closes no task */, sc, ps >= 0, egg, mound()->state == CP_NEST_BROKEN, flag_egg, !w.wild[L].dead, gu, gx, 0, gb, gn, gp, sp, so,
                  imin(w.social.dna_total, NEED_MODEL), imin(w.social.dna_balance, PUA_COST_MODEL), EXTRA_UNITS_MODEL, w.ancestry.count > 1, done_mask, w.parts.lost };
    memcpy(o, v, sizeof v);
    if (v[NS - 1]) { int z[NS] = { 0 }; z[NS - 1] = 1; memcpy(o, z, sizeof z); }      /* the model has one LOST state */
}
static void pr(const int a[NS]) { for (int i = 0; i < NS; i++) printf("%s%d", i ? "," : "", a[i]); }
static int pre[NS];
static void before(void) { qt(); absS(pre); }
static void after(const char *cs, const char *rule) {
    int post[NS]; qt(); absS(post);
    printf("TIE %s %s | ", cs, rule); pr(pre); printf(" | "); pr(post); printf("\n");
}
#define R_FIRES "raid fires: a scout leaves for the player's nest"
#define R_HOME "the scout reaches the player's nest (and steals the egg when the player has more than one)"
#define R_MOUND "the scout reaches the mound with the egg"
#define R_HIT "the player hits the scout that carries the egg: the egg drops"
#define R_DIECARRY "the scout dies (or is befriended) carrying the egg"
#define R_DIEEMPTY "the scout dies on its way to the nest (nothing carried)"
#define R_GIVEUP "the scout gives its sortie up alive (it runs from the fight, or 900 ticks pass)"
#define R_DIEIDLE "a scout that is not on the raid dies"
#define R_PICK "the player picks the egg up from the ground"
#define R_BREAK "the raider mound is broken"
#define R_SORTIE "a later raid (2400 ticks on) starts a sortie against the herd"
#define R_SORTIEEND "the sortie ends (600 ticks)"
#define R_DIE "the player dies and hatches again (an egg is spent)"
#define R_BOND "the herd's first welcome and call: a grazer befriends"
#define R_RECRUIT "U on a bonded grazer outside the pack: recruit"
#define R_DISBAND_F "U on a grazer in the pack: it goes home (slot freed)"
#define R_DISBAND_S "U on a sibling in the pack: it goes home (slot freed)"
#define R_REJOIN "U on a sibling at home: it rejoins"
#define R_LOST_PACK "a friend grazer in the pack dies"
#define R_ATT_PACK "a friend grazer in the pack is attacked by the player: the bond breaks"
#define R_LOST_OUT "a bonded grazer outside the pack dies"
#define R_ATT_OUT "a bonded grazer outside the pack is attacked by the player: the bond breaks"
#define R_EXDIES "an ex-friend grazer (its bond was broken) dies"
#define R_WALKIN "the grazers the ritual lacks walk in together after 20 s"
#define R_GRAZER_DIES "a not yet bonded grazer (not the leader) dies"
#define R_LEADER "the herd leader dies"
#define R_DNA "other DNA: a kill, a carcass, a find (12)"
#define R_SPEND "the player spends all the DNA in the nest shop"
#define R_EVOLVE "at the nest: edit with the spines and evolve (a new body, a new pack)"

static void recruit_order(int idx, int expect) {
    CpStageInput in = { .verb = CP_STAGE_RECRUIT, .target = idx + 1 };
    int rc = cp_stage_order(&w, &in);
    CHECK(rc == expect, "the U order answers as expected");
    run(1);
}
/* the egg part: start a raid and put the scout where the next step of the raid needs it */
static int start_raid(void) {
    world(7);
    run(mound()->raid_t + 1);
    int s = party_scout();
    CHECK(s >= 0, "a scout is on the raid");
    return s;
}
static void scout_to(int s, float x, float z) { w.wild[s].x = x; w.wild[s].z = z; }
static int steal(void) { int s = start_raid(); scout_to(s, 0, 0); run(1); return s; }
static int bite_mound_to_break(void) {
    for (int i = GUARD0; i <= LEADER_R; i++) if (!w.wild[i].dead) kill_op(i);
    for (int i = SC0; i <= SC1; i++) if (!w.wild[i].dead && !(mound()->raider & (1u << i))) { w.wild[i].x = 400; w.wild[i].z = 400; }
    w.player.x = mound()->x; w.player.z = mound()->z;
    for (int t = 0; t < 4000 && mound()->state == CP_NEST_ALIVE; t++) {
        if (w.active < 0 && w.order.verb == CP_STAGE_CONTINUE && !w.recipes.cd[CB_BITE] && !w.nests.bite_cd) {
            CpStageInput in = { .verb = CP_STAGE_ATTACK, .target = CP_NEST_ID + RK, .move = CB_BITE };
            cp_stage_order(&w, &in);
        }
        run(1);
    }
    return mound()->state == CP_NEST_BROKEN;
}
static void prepare_herd(void) { mound()->raid_kind = CP_RAID_DONE; mound()->raid_t = 0; }   /* the scout sortie has resolved (fl5_content in tests/test_nest.c) */
static int voice(void) { return herd()->singer ? herd()->singer - 1 : herd()->leader; }      /* R2: who calls: the leader, or the second friend for itself */
static void beside_voice(void) { w.player.x = w.wild[voice()].x - 1; w.player.z = w.wild[voice()].z; }
/* Beside whoever sings, every call answered note by note until a new grazer is bonded. Returns its index, or -1 after `limit` ticks. */
static int answer_calls(int limit) {
    int was = 0;
    for (int i = 0; i < 4; i++) if (w.social.c[i].bonded) was |= 1 << i;
    for (int t = 0; t < limit; t++) {
        beside_voice();
        CpStageNest *n = herd();
        if (n->call_n && n->beat_t >= 0) {
            CpStageInput a = { .verb = CP_STAGE_BEFRIEND, .target = voice() + 1, .move = n->call[n->call_i] };
            CHECK(!cp_stage_order(&w, &a), "a note is answered");
        }
        run(1);
        for (int i = 0; i < 4; i++) if (w.social.c[i].bonded && !(was >> i & 1)) return i;
    }
    return -1;
}
/* the reed ritual in the reed sub-model's vocabulary (beat, reeds left, living friends, free grazers), see run_reeds in prologue_model.py */
static void reedS(int o[4]) {
    const int L = herd()->leader; int fr = 0, fe = 0;
    for (int i = 0; i < 4; i++) if (i != L && !w.wild[i].dead) { if (w.social.c[i].bonded) fr++; else fe++; }
    o[0] = herd()->beat; o[1] = herd()->food_left & 3; o[2] = fr; o[3] = fe;
}
static int rpre[4];
static void rbefore(void) { reedS(rpre); }
static void rafter(const char *cs, const char *rule) {
    int q[4]; reedS(q);
    printf("RTIE %s %s | %d,%d,%d,%d | %d,%d,%d,%d\n", cs, rule, rpre[0], rpre[1], rpre[2], rpre[3], q[0], q[1], q[2], q[3]);
}
#define RR_GIFT "the reed is picked and given to the leader"
#define RR_BOND "the call is answered: a grazer befriends"
#define RR_SCARE "the player scares the herd"
static void gift_one(void) {
    CpStageNest *n = herd(); const int L = n->leader;
    w.player.x = n->food_x; w.player.z = n->food_z;
    CpStageInput pick = { .verb = CP_STAGE_EAT, .target = CP_REED_ID + 1 };
    CHECK(!cp_stage_order(&w, &pick), "a reed is picked");
    w.player.x = w.wild[L].x - 1; w.player.z = w.wild[L].z;
    CpStageInput gift = { .verb = CP_STAGE_GIFT, .target = L + 1 };
    CHECK(!cp_stage_order(&w, &gift), "the reed is given to the leader");
}
/* A quiet approach and the reed (when `gift`), then the calls answered: the first friend; without them, the second. */
static int befriend(int gift) {
    CpStageNest *n = herd();
    prepare_herd();
    if (gift) {
        w.player.x = w.wild[n->leader].x - 3; w.player.z = w.wild[n->leader].z;
        run(60);
        CHECK(n->beat == 1, "the herd accepts the quiet approach once the raid is resolved");
        gift_one();
        CHECK(n->beat == 2, "one reed is the whole gift");
    }
    return answer_calls(400);
}
static void befriend_first(int *friend_idx) {
    int f = befriend(1);
    CHECK(f >= 0, "the calls bond one of the other grazers");
    *friend_idx = f;
}
/* An order to bite a member, given beside it, and withdrawn: the herd runs (R3). */
static void scare(void) {
    w.order = (CpStageInput){ .verb = CP_STAGE_ATTACK, .target = herd()->leader + 1, .move = CB_BITE };
    cp_stage_grazer_danger(&w); w.order = (CpStageInput){ 0 };
    CHECK(herd()->scatter_t > 0, "a bite scares the herd");
}
static void arrive(void) { run(CP_HERD_ARRIVE_T); }      /* R4: as long as the missing ones take to come */
static int alive_herd(void) { int n = 0; for (int i = 0; i < 4; i++) n += !w.wild[i].dead; return n; }

int main(void) {
    int f = 0;
    /* ---- the numbers the model copies ---- */
    world(7);
    CHECK(w.parts.eggs == 3, "the lineage has 3 eggs");
    printf("TIESTART "); for (int i = 0; i < NS; i++) printf("%s%d", i ? "," : "", opened[i]); printf("\n");
    CHECK(CP_PACK_MAX == 3, "the pack holds 3");
    CHECK(cp_stage_pack_count(&w) == 3, "the three siblings fill the pack at hatch");
    CHECK(strcmp(CP_STAGE_PARTS[cp_stage_part_id("pua")].id, "pua") == 0 && CP_STAGE_PARTS[cp_stage_part_id("pua")].cost == PUA_COST_MODEL, "pua costs 8");
    int pool = 0, scoutk = 0;
    for (int i = 4; i < 9; i++) {      /* what a kill of each non-grazer wild creature pays */
        world(7);
        int t0 = w.social.dna_total;
        cp_stage_social_on_kill(&w, i);
        if (i == SC0) scoutk = w.social.dna_total - t0;
        pool += w.social.dna_total - t0;
    }
    CHECK(scoutk == UNIT_MODEL, "a scout kill pays 12");
    CHECK(pool >= EXTRA_UNITS_MODEL * UNIT_MODEL, "the pool of raider kills alone is at least the model's nine units (108 DNA)");
    printf("TIECONST eggs=3 pack=3 pua_cost=8 scout_kill=%d raider_kill_pool=%d\n", scoutk, pool);

    /* ---- raid and egg ---- */
    { world(7); before(); run(mound()->raid_t + 1); after("raid-with-scouts", R_FIRES); }
    { world(7); kill_op(SC0); kill_op(SC1); before(); run(mound()->raid_t + 1); after("raid-no-scout", R_FIRES);
      CHECK(!mound()->raider, "with both scouts dead nobody raids"); }
    { int s = start_raid(); scout_to(s, 0, 0); before(); run(1); after("steals", R_HOME); CHECK(mound()->eggs_held == 1 && w.parts.eggs == 2, "the egg is stolen: 3 -> 2"); }
    { int s = start_raid(); w.parts.eggs = 1; scout_to(s, 0, 0); before(); run(1); after("last-egg-kept", R_HOME); CHECK(!mound()->eggs_held, "the last egg is never stolen"); }
    { int s = steal(); scout_to(s, mound()->x, mound()->z); before(); run(1); after("reaches-mound", R_MOUND);
      CHECK(mound()->eggs_held == 1 && mound()->raid_kind == CP_RAID_DONE, "the egg is in the mound"); }
    { int s = steal(); before(); cp_stage_raid_hit(&w, s); after("hit", R_HIT); CHECK(mound()->food_left == 1, "a hit drops the egg"); }
    { int s = steal(); before(); w.wild[s].dead = 1; w.wild[s].hp = 0; run(1); after("dies-carrying", R_DIECARRY);
      CHECK(mound()->food_left == 1 && !mound()->eggs_held, "ALPHA-3: a scout that dies carrying the egg drops it"); }
    { int s = start_raid(); before(); w.wild[s].dead = 1; w.wild[s].hp = 0; run(1); after("dies-empty", R_DIEEMPTY); CHECK(mound()->raid_kind == CP_RAID_DONE, "nobody on it: the sortie is over"); }
    { int s = start_raid(); before(); cp_stage_raid_quit(&w, s); run(1); after("runs-away", R_GIVEUP); }
    { (void)start_raid(); before(); run(CP_RAID_SORTIE_T + 1); after("stuck-on-the-way", R_GIVEUP); }
    { (void)steal(); before(); run(CP_RAID_SORTIE_T + 1); after("stuck-with-the-egg", R_GIVEUP); CHECK(mound()->eggs_held == 1, "the egg is at the mound"); }
    { int s = start_raid(); int o = s == SC0 ? SC1 : SC0; before(); kill_op(o); run(1); after("idle-dies", R_DIEIDLE); }
    { int s = steal(); w.wild[s].dead = 1; w.wild[s].hp = 0; run(1); w.player.x = mound()->food_x; w.player.z = mound()->food_z;
      before(); CpStageInput pk = { .verb = CP_STAGE_EAT, .target = CP_EGG_ID }; CHECK(!cp_stage_order(&w, &pk), "pick up"); run(1);
      after("pickup", R_PICK); CHECK(w.parts.eggs == 3 && ev_count(35, 3) == 1, "the egg is back and event 35/3 is sent"); }
    { int s = steal(); scout_to(s, mound()->x, mound()->z); run(1); before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-egg-in-mound", R_BREAK);
      CHECK(w.parts.eggs == 3, "a broken mound gives the egg back"); }
    { int s = steal(); (void)s; before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-egg-on-scout", R_BREAK); CHECK(w.parts.eggs == 3, "even while the scout still walks"); }
    { world(7); before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-plain", R_BREAK); }
    { world(7); for (int i = SC0; i <= LEADER_R; i++) if (!w.wild[i].dead) kill_op(i); before(); CHECK(mates_break_mound(), "the pack breaks the mound"); after("break-by-the-pack", R_BREAK); }
    { int s = steal(); int t = mound()->raid_t; before(); while ((int)w.tick < t) run(1); run(1); after("sortie", R_SORTIE); CHECK(mound()->raid_kind == CP_RAID_GRAZER, "a sortie"); (void)s; }
    { int s = steal(); (void)s; int t = mound()->raid_t; while ((int)w.tick < t) run(1); run(1); before(); run(602); after("sortie-end", R_SORTIEEND); }
    { world(7); before(); cp_stage_parts_death(&w); after("death-1", R_DIE); CHECK(w.parts.eggs == 2 && !w.parts.lost, "a death costs an egg"); }
    { world(7); w.parts.eggs = 1; before(); cp_stage_parts_death(&w); after("death-last-opening", R_DIE);
      CHECK(!w.parts.lost && w.parts.eggs == 1 && !w.parts.hatchling, "R5: while the mound stands the last egg is not spent and the new body is an adult"); }
    { world(7); CHECK(bite_mound_to_break(), "the mound breaks"); w.parts.eggs = 1; before(); cp_stage_parts_death(&w); after("death-last", R_DIE); CHECK(w.parts.lost, "the last egg: the lineage is lost"); }

    /* ---- the herd, the pack, the friends ---- */
    { world(7); prepare_herd(); w.wild[SIB0 + 1].x = 9; before(); int fr; befriend_first(&fr); after("bond-pack-full", R_BOND);
      CHECK(in_pack(fr) && w.social.c[fr].bonded && cp_stage_pack_count(&w) == 3, "A263.3, pack full: the first friend is in the pack at once");
      int home = 0; for (int i = 0; i < 3; i++) home += !in_pack(SIB0 + i); CHECK(home == 1, "and one sibling went home by itself");
      CHECK(w.social.dna_by_source[CP_DNA_BOND] == 6, "a bond pays 6 (a grazer is tier 1)");
      recruit_order(fr, 0); kill_op(fr); run(1); for (int i = 0; i < 3; i++) if (!in_pack(SIB0 + i)) { w.player.x = w.wild[SIB0 + i].x; w.player.z = w.wild[SIB0 + i].z; recruit_order(SIB0 + i, 0); }
      CHECK(cp_stage_pack_count(&w) == 3, "three siblings again"); before(); int f2 = answer_calls(800); after("bond-later-full", R_BOND);
      CHECK(f2 >= 0 && !in_pack(f2) && cp_stage_pack_count(&w) == 3, "a later friend waits outside a full pack, also when the first one is dead");
    }
    { world(7); /* room first: a sibling goes home */
      recruit_order(SIB0, 0); prepare_herd(); before(); int fr; befriend_first(&fr); after("bond-room", R_BOND);
      CHECK(in_pack(fr) && w.social.dna_by_source[CP_DNA_ALLY] == 12, "with room the friend joins and the recruit reward is 12"); }
    { world(7); recruit_order(SIB0, 0); int fr; befriend_first(&fr); recruit_order(fr, 0); /* it was in the pack: U sends it home */
      before(); recruit_order(fr, 0); after("recruit", R_RECRUIT); CHECK(in_pack(fr), "U puts the friend in the pack"); }
    { world(7); recruit_order(SIB0, 0); int fr; befriend_first(&fr); before(); recruit_order(fr, 0); after("disband-friend", R_DISBAND_F); CHECK(!in_pack(fr), "U sends a pack friend home"); }
    { world(7); before(); recruit_order(SIB0, 0); after("disband-sibling", R_DISBAND_S); CHECK(cp_stage_pack_count(&w) == 2, "a sibling goes home"); }
    { world(7); recruit_order(SIB0, 0); before(); recruit_order(SIB0, 0); after("rejoin-sibling", R_REJOIN); CHECK(cp_stage_pack_count(&w) == 3, "it rejoins"); }
    { world(7); recruit_order(SIB0, 0); int fr; befriend_first(&fr); before(); kill_op(fr); run(1); after("friend-dies", R_LOST_PACK); CHECK(!in_pack(fr), "a dead friend leaves the pack"); }
    { world(7); recruit_order(SIB0, 0); int fr; befriend_first(&fr); before();
      w.player.x = w.wild[fr].x - 1; w.player.z = w.wild[fr].z; CpStageInput at = { .verb = CP_STAGE_ATTACK, .target = fr + 1, .move = CB_BITE };
      CHECK(!cp_stage_order(&w, &at), "attack the friend"); for (int t = 0; t < 40 && w.active < 0; t++) run(1);
      after("friend-attacked", R_ATT_PACK); CHECK(!w.social.c[fr].bonded && !in_pack(fr) && w.social.c[fr].ever_bonded, "attacking a friend breaks the bond; ever_bonded stays"); }
    { world(7); int fr; befriend_first(&fr); recruit_order(fr, 0); before(); kill_op(fr); run(1); after("outside-friend-dies", R_LOST_OUT); }
    { world(7); before(); kill_op(2); run(1); after("grazer-dies", R_GRAZER_DIES); }
    { world(7); before(); kill_op(0); run(1); after("leader-dies", R_LEADER); }
    { world(7); before(); cp_stage_social_on_kill(&w, SC0); after("other-dna", R_DNA); }
    { world(7); w.social.dna_total = w.social.dna_balance = 50; before(); CHECK(!cp_stage_social_spend(&w, w.social.dna_balance), "spend all"); after("spend-all", R_SPEND); }

    /* ---- A243.1 on the real core: an ex-friend, the dawn walk-in, and the three findings of EV-1 shown fixed ---- */
    { world(7); int fr; befriend_first(&fr); recruit_order(fr, 0); before();       /* outside the pack: the player attacks it, the bond breaks, it is alive */
      w.player.x = w.wild[fr].x - 1; w.player.z = w.wild[fr].z; CpStageInput at = { .verb = CP_STAGE_ATTACK, .target = fr + 1, .move = CB_BITE };
      CHECK(!cp_stage_order(&w, &at), "attack the outside friend"); for (int t = 0; t < 40 && w.active < 0; t++) run(1);
      after("outside-friend-attacked", R_ATT_OUT); CHECK(!w.social.c[fr].bonded && !w.wild[fr].dead && w.social.c[fr].ever_bonded, "an attacked friend is alive and unbonded"); }
    { world(7); int fr; befriend_first(&fr); w.player.x = w.wild[fr].x - 1; w.player.z = w.wild[fr].z; CpStageInput at = { .verb = CP_STAGE_ATTACK, .target = fr + 1, .move = CB_BITE };
      CHECK(!cp_stage_order(&w, &at), "attack the friend"); for (int t = 0; t < 40 && w.active < 0; t++) run(1);
      before(); kill_op(fr); run(1); if (!w.wild[fr].dead) { w.wild[fr].dead = 1; w.wild[fr].hp = 0; w.active = -1; run(1); } after("ex-friend-dies", R_EXDIES); CHECK(w.wild[fr].dead && w.active < 0, "the ex-friend died"); }
    { world(7); kill_op(1); kill_op(2); before(); arrive(); after("walk-in-grazer", R_WALKIN);       /* leader + 1 free < 2 needed */
      CHECK(alive_herd() == 3 && !w.wild[1].dead, "R4: the missing grazer walked in (the lowest dead slot)");
      CHECK(hypotf(w.wild[1].x - herd()->x, w.wild[1].z - herd()->z) > 19.f, "it walks in from outside the herd"); }
    { world(7); kill_op(0); kill_op(1); kill_op(2); kill_op(3); run(1); before(); arrive(); after("walk-in-herd", R_WALKIN);
      CHECK(alive_herd() == 3 && !w.wild[herd()->leader].dead, "R4: with the whole herd dead a leader and two grazers walk in together"); }
    { world(7); kill_op(1); run(1); arrive(); CHECK(alive_herd() == 3 && w.wild[1].dead, "A243.1: leader and two free grazers are enough: nobody walks in (a count, not a refill)"); }
    { world(7); arrive(); CHECK(alive_herd() == 4, "A243.1: a full herd gets no new grazer"); }
    { world(7); kill_op(1); kill_op(2); run(CP_HERD_ARRIVE_T - 1); CHECK(alive_herd() == 2, "R4: nobody walks in before its time"); run(1); CHECK(alive_herd() == 3, "R4: and then it does"); }
    { /* rebond: the only candidate left is the ex-friend: it can be befriended again and pays no bond DNA a second time */
      world(7); recruit_order(SIB0, 0); int fr; befriend_first(&fr); int bonds_dna = w.social.dna_by_source[CP_DNA_BOND];
      /* the player's attack order reaches the friend: the real fight start calls this, the fight itself is not needed here */
      w.order = (CpStageInput){ .verb = CP_STAGE_ATTACK, .target = fr + 1, .move = CB_BITE }; cp_stage_social_on_fight(&w, fr); w.order = (CpStageInput){ 0 };
      for (int i = 1; i < 4; i++) if (i != fr) kill_op(i);
      CHECK(w.social.c[fr].ever_bonded && !w.social.c[fr].bonded && !w.wild[fr].dead, "the ex-friend lives, unbonded");
      herd()->beat = 2; herd()->scatter_t = herd()->beat_t = 0; w.wild[fr].hp = w.wild[fr].profile.hp;
      before(); prepare_herd(); CHECK(answer_calls(150) == fr, "A243.1: the herd calls again for the ex-friend");
      CHECK(w.social.c[fr].bonded, "the ex-friend is befriended again"); CHECK(w.social.dna_by_source[CP_DNA_BOND] == bonds_dna, "no bond DNA the second time");
      after("rebond-ex-friend", R_BOND); }
    { /* FIXED 1 (EV-1 finding 1): the leader is dead before the first friend; the lead passes on and the first friend can be made */
      world(7); kill_op(0); run(1); CpStageNest *n = herd();
      CHECK(n->leader != 0 && !w.wild[n->leader].dead, "A243.1: the lead passes to a living grazer");
      int fr = befriend(1);
      CHECK(fr > 0 && w.social.c[fr].bonded, "A243.1: the first friend is made with the old leader dead");
      printf("FIXED leader-dead: the old leader is dead, grazer %d leads, friend %d bonded\n", n->leader, fr); }
    { /* FIXED 2 (finding 2): two friends have bonded, one died: the herd calls again and a second live friend can be made */
      world(7); recruit_order(SIB0, 0); int f1; befriend_first(&f1);
      int f2 = befriend(0); CHECK(f2 >= 0 && f2 != f1, "the second friend is made");
      CHECK(w.social.c[f1].bonded && w.social.c[f2].bonded, "two living friends");
      kill_op(f1); run(1);
      CHECK(!w.social.c[f1].bonded || w.wild[f1].dead, "the first friend is dead");
      /* with one living friend the ritual is open: a grazer calls (the old rule: two ever bonded -> never) */
      int f3 = answer_calls(800);
      CHECK(f3 >= 0, "A243.1: after a friend dies the herd calls again and a new friend is made");
      printf("FIXED friend-lost: two bonds made, one friend dead -> the herd called again and grazer %d bonded\n", f3); }
    { /* FIXED 3 (finding 3): two free grazers die before they bond; one walks in and both friends can still be made */
      world(7); kill_op(1); kill_op(2); arrive(); CHECK(alive_herd() == 3, "one walked in");
      recruit_order(SIB0, 0); int fr = befriend(1); CHECK(fr >= 0, "a first friend");
      int f2 = befriend(0); CHECK(f2 >= 0 && f2 != fr, "A243.1: and a second friend");
      printf("FIXED grazers-gone: two free grazers killed, a new one walked in, friends %d and %d bonded\n", fr, f2); }

    { /* FIXED 4 (reeds; review-rules R2, R3): there is one reed; whatever happens after it is given, no friend needs another */
      world(7); recruit_order(SIB0, 0); CpStageNest *n = herd(); prepare_herd();
      w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z; run(60); CHECK(n->beat == 1, "quiet approach");
      rbefore(); scare(); rafter("scare-before-gift", RR_SCARE); CHECK(n->beat == 0, "scared before the gift: the approach again");
      run(450); w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z; run(60); CHECK(n->beat == 1 && n->food_left == 1, "and the reed is still there");
      rbefore(); gift_one(); rafter("reed-gift", RR_GIFT); CHECK(!(n->food_left & 3), "the only reed is given");
      rbefore(); scare(); rafter("scare-after-gift", RR_SCARE); CHECK(n->beat == 2, "scared after the gift: the gift still counts");
      run(400);
      rbefore(); int f1 = answer_calls(400); rafter("bond-1", RR_BOND); CHECK(f1 >= 0, "the first friend");
      kill_op(f1); run(1);
      rbefore(); int f2 = answer_calls(400); rafter("bond-replacement", RR_BOND); CHECK(f2 >= 0 && f2 != f1, "the replacement friend, with no reed");
      rbefore(); int f3 = answer_calls(800); rafter("bond-2", RR_BOND); CHECK(f3 >= 0 && f3 != f1 && f3 != f2, "and the second living friend, with no reed");
      printf("FIXED one-reed: friend %d lost, friends %d and %d bonded with no other gift\n", f1, f2, f3); }

    /* ---- the evolve threshold, read from the core by bisection ---- */
    int T = -1;
    for (int k = 0; k <= 200; k++) {
        world(7);
        char gen[4096]; snprintf(gen, sizeof gen, BODY, ",{\"type\":\"pua\",\"t\":0.55,\"ang\":0,\"size\":0.3,\"len\":0.12}");
        char plain[4096]; snprintf(plain, sizeof plain, BODY, "");
        CHECK(!cp_stage_start_genome(&w, plain), "start genome");
        CHECK(!cp_stage_part_find(&w, cp_stage_part_id("pua"), CP_PART_NEST), "pua found");
        w.social.dna_total = k; w.social.dna_balance = 200;
        int rc = cp_stage_edit(&w, gen);
        if (rc == 0) { T = k; break; }
        if (rc != CP_STAGE_ERR_NO_DNA) printf("DBG k=%d rc=%d\n", k, rc); CHECK(rc == CP_STAGE_ERR_NO_DNA, "below the threshold the refusal is NO_DNA");
    }
    CHECK(T == NEED_MODEL, "the first evolve opens at exactly the model's DNA need");
    printf("TIECONST evolve_need=%d\n", T);
    { /* a pack friend, then evolve: pack cleared, three new siblings, the friend waits outside */
      world(7); char gen[4096], plain[4096]; snprintf(plain, sizeof plain, BODY, ""); CHECK(!cp_stage_start_genome(&w, plain), "start genome");
      recruit_order(SIB0, 0); int fr; befriend_first(&fr);
      snprintf(gen, sizeof gen, BODY, ",{\"type\":\"pua\",\"t\":0.55,\"ang\":0,\"size\":0.3,\"len\":0.12}"); 
      CHECK(bite_mound_to_break(), "mound broken, pua found");
      w.player.x = w.setup.nest_x; w.player.z = w.setup.nest_z; w.active = -1;
      w.social.dna_total = NEED_MODEL; w.social.dna_balance = PUA_COST_MODEL;
      before(); CHECK(!cp_stage_edit(&w, gen), "evolve with spines at the first-growth DNA and 8 spendable"); after("evolve", R_EVOLVE);
      CHECK(w.ancestry.count == 2 && cp_stage_pack_count(&w) == 3 && !in_pack(fr) && w.social.c[fr].bonded, "evolve: new pack of siblings, the friend stays bonded outside");
      /* and with less than 8 spendable it is refused */
      world(7); CHECK(!cp_stage_start_genome(&w, plain), "start genome"); cp_stage_part_find(&w, cp_stage_part_id("pua"), CP_PART_NEST);
      w.social.dna_total = NEED_MODEL; w.social.dna_balance = PUA_COST_MODEL - 1; CHECK(cp_stage_edit(&w, gen) == CP_STAGE_ERR_NO_DNA, "7 spendable DNA do not pay for the spines"); }
    printf("TIE-DONE checks=%d\n", checks);
    (void)f; (void)w2;
    return 0;
}
