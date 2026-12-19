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
        else if (!(d & 2) && (d & 1) && pack_g() >= 1) nw = 1;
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
static void absS(int o[21]) {
    int sc = (!w.wild[SC0].dead) + (!w.wild[SC1].dead);
    int ps = party_scout();
    int egg = 0;
    if (mound()->eggs_held) egg = (mound()->raid_kind == CP_RAID_RETURN && ps >= 0) ? 1 : 2;
    else if (mound()->food_left == 1) egg = 3;
    int gu = 0, ever = 0, gb = 0, gn = 0, gp = 0, sp = 0, so = 0;
    for (int i = 1; i < 4; i++) {
        const CpStageSocialCreature *c = &w.social.c[i];
        if (!w.wild[i].dead && !c->ever_bonded) gu++;
        if (c->ever_bonded) ever++;
        if (!w.wild[i].dead && c->bonded && !in_pack(i)) { gb++; gn += !(c->ever_bonded & 2); }
    }
    for (int i = 0; i < 4; i++) gp += in_pack(i) && !w.wild[i].dead;
    for (int i = SIB0; i < SIB0 + 3 && i < w.setup.n; i++) if (cp_stage_family(&w, i) && !w.wild[i].dead) { if (in_pack(i)) sp++; else so++; }
    int v[21] = { w.parts.lost ? 0 : w.parts.eggs, mound()->raid_kind, sc, ps >= 0, egg, mound()->state == CP_NEST_BROKEN, flag_egg, !w.wild[0].dead, gu, ever, gb, gn, gp, sp, so,
                  imin(w.social.dna_total, NEED_MODEL), imin(w.social.dna_balance, PUA_COST_MODEL), EXTRA_UNITS_MODEL, w.ancestry.count > 1, done_mask, w.parts.lost };
    memcpy(o, v, sizeof v);
    if (v[20]) { int z[21] = { 0 }; z[20] = 1; memcpy(o, z, sizeof z); }      /* the model has one LOST state */
}
static void pr(const int a[21]) { for (int i = 0; i < 21; i++) printf("%s%d", i ? "," : "", a[i]); }
static int pre[21];
static void before(void) { qt(); absS(pre); }
static void after(const char *cs, const char *rule) {
    int post[21]; qt(); absS(post);
    printf("TIE %s %s | ", cs, rule); pr(pre); printf(" | "); pr(post); printf("\n");
}
#define R_FIRES "raid fires: a scout leaves for the player's nest"
#define R_HOME "the scout reaches the player's nest (and steals the egg when the player has more than one)"
#define R_MOUND "the scout reaches the mound with the egg"
#define R_HIT "the player hits the scout that carries the egg: the egg drops"
#define R_DIECARRY "the scout dies (or is befriended) carrying the egg"
#define R_DIEEMPTY "the scout dies on its way to the nest (nothing carried)"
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
#define R_LOST_PACK "a friend grazer is lost (dies in a fight, or the player attacks it and the bond breaks)"
#define R_LOST_OUT "a bonded grazer outside the pack is lost"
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
static void befriend_first(int *friend_idx) {
    /* a quiet approach, two reeds shared, the call answered */
    prepare_herd();
    CpStageNest *n = herd();
    w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z;
    w.wild[0].fx = 1; w.wild[0].fz = 0;
    run(60);
    CHECK(n->beat == 1, "the herd accepts the quiet approach once the raid is resolved");
    for (int reed = 0; reed < 2; reed++) {
        w.player.x = n->food_x; w.player.z = n->food_z;
        CpStageInput pick = { .verb = CP_STAGE_EAT, .target = CP_REED_ID + 1 };
        CHECK(!cp_stage_order(&w, &pick), "a reed is picked");
        w.player.x = w.wild[0].x - 1; w.player.z = w.wild[0].z;
        CpStageInput gift = { .verb = CP_STAGE_GIFT, .target = 1 };
        CHECK(!cp_stage_order(&w, &gift), "the reed is given to the leader");
    }
    w.wild[0].fx = -1; w.wild[0].fz = 0; w.player.x = w.wild[0].x - 1; w.player.z = w.wild[0].z;
    run(1);
    /* the leader faces the player: fx towards the player's side */
    w.wild[0].fx = -1;
    int count = n->call_n;
    CHECK(count == 3 || count == 4, "the leader calls three or four notes");
    for (int j = 0; j < count; j++) {
        CpStageInput a = { .verb = CP_STAGE_BEFRIEND, .target = 1, .move = n->call[j] };
        CHECK(!cp_stage_order(&w, &a), "a note is answered");
        run(1);
    }
    int f = -1;
    for (int i = 1; i < 4; i++) if (w.social.c[i].ever_bonded) f = i;
    CHECK(f > 0, "the call bonds one of the three other grazers");
    *friend_idx = f;
}

int main(void) {
    int f = 0;
    /* ---- the numbers the model copies ---- */
    world(7);
    CHECK(w.parts.eggs == 3, "the player starts with 3 eggs");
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
    { int s = start_raid(); before(); w.wild[s].dead = 1; w.wild[s].hp = 0; run(1); after("dies-empty", R_DIEEMPTY); }
    { int s = start_raid(); int o = s == SC0 ? SC1 : SC0; before(); kill_op(o); run(1); after("idle-dies", R_DIEIDLE); }
    { int s = steal(); w.wild[s].dead = 1; w.wild[s].hp = 0; run(1); w.player.x = mound()->food_x; w.player.z = mound()->food_z;
      before(); CpStageInput pk = { .verb = CP_STAGE_EAT, .target = CP_EGG_ID }; CHECK(!cp_stage_order(&w, &pk), "pick up"); run(1);
      after("pickup", R_PICK); CHECK(w.parts.eggs == 3 && ev_count(35, 3) == 1, "the egg is back and event 35/3 is sent"); }
    { int s = steal(); scout_to(s, mound()->x, mound()->z); run(1); before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-egg-in-mound", R_BREAK);
      CHECK(w.parts.eggs == 3, "a broken mound gives the egg back"); }
    { int s = steal(); (void)s; before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-egg-on-scout", R_BREAK); CHECK(w.parts.eggs == 3, "even while the scout still walks"); }
    { world(7); before(); CHECK(bite_mound_to_break(), "the mound breaks"); after("break-plain", R_BREAK); }
    { int s = steal(); int t = mound()->raid_t; before(); while ((int)w.tick < t) run(1); run(1); after("sortie", R_SORTIE); CHECK(mound()->raid_kind == CP_RAID_GRAZER, "a sortie"); (void)s; }
    { int s = steal(); (void)s; int t = mound()->raid_t; while ((int)w.tick < t) run(1); run(1); before(); run(602); after("sortie-end", R_SORTIEEND); }
    { world(7); before(); cp_stage_parts_death(&w); after("death-1", R_DIE); CHECK(w.parts.eggs == 2 && !w.parts.lost, "a death costs an egg"); }
    { world(7); w.parts.eggs = 1; before(); cp_stage_parts_death(&w); after("death-last", R_DIE); CHECK(w.parts.lost, "the last egg: the lineage is lost"); }

    /* ---- the herd, the pack, the friends ---- */
    { world(7); prepare_herd(); before(); int fr; befriend_first(&fr); after("bond-pack-full", R_BOND);
      CHECK(!in_pack(fr) && w.social.c[fr].bonded, "pack full: the friend is bonded and waits outside the pack");
      CHECK(w.social.dna_by_source[CP_DNA_BOND] == 6, "a bond pays 6 (a grazer is tier 1)"); }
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
      after("friend-attacked", R_LOST_PACK); CHECK(!w.social.c[fr].bonded && !in_pack(fr) && w.social.c[fr].ever_bonded, "attacking a friend breaks the bond; ever_bonded stays"); }
    { world(7); int fr; befriend_first(&fr); before(); kill_op(fr); run(1); after("outside-friend-dies", R_LOST_OUT); }
    { world(7); before(); kill_op(2); run(1); after("grazer-dies", R_GRAZER_DIES); }
    { world(7); before(); kill_op(0); run(1); after("leader-dies", R_LEADER); }
    { world(7); before(); cp_stage_social_on_kill(&w, SC0); after("other-dna", R_DNA); }
    { world(7); w.social.dna_total = w.social.dna_balance = 50; before(); CHECK(!cp_stage_social_spend(&w, w.social.dna_balance), "spend all"); after("spend-all", R_SPEND); }

    /* ---- the herd findings (the model's dead ends, checked on the real core) ---- */
    { world(7); kill_op(0); mound()->raid_kind = CP_RAID_DONE; mound()->raid_t = 0; CpStageNest *n = herd();
      w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z; run(60);
      int reached = n->beat; for (int t = 0; t < 600; t++) run(1);
      CHECK(n->call_n == 0 && !w.social.c[1].ever_bonded && !w.social.c[2].ever_bonded && !w.social.c[3].ever_bonded, "FINDING: with the leader dead no call is ever made and nobody bonds");
      printf("FINDING leader-dead: beat=%d after 660 ticks near the dead leader, call_n=%d, bonds=0 (the first friend can never be made)\n", reached, n->call_n); }
    { world(7); int fr; befriend_first(&fr); int bonds = 0; for (int i = 1; i < 4; i++) bonds += w.social.c[i].ever_bonded;
      CHECK(bonds == 1, "one bonded"); /* the second friend: the ritual is open while fewer than two ever bonded */
      CHECK(herd()->beat >= 1, "the herd continues after the first bond"); printf("FINDING ritual-limit: bonds=%d (the model allows %d)\n", bonds, 2); }

    { /* two grazers have ever bonded (one may be dead or have lost its bond): the herd offers no third call, so a second live friend can never be made */
      world(7); mound()->raid_kind = CP_RAID_DONE; mound()->raid_t = 0; w.social.c[1].ever_bonded = 1; w.social.c[2].ever_bonded = 1; kill_op(1);
      CpStageNest *n = herd(); n->beat = 2; w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z; w.wild[0].fx = -1; w.wild[0].fz = 0;
      int calls = 0; for (int t = 0; t < 800; t++) { run(1); calls += n->call_n > 0; }
      CHECK(calls == 0, "FINDING: after two ever bonded (one now dead) the herd never calls again");
      printf("FINDING friend-lost: two bonds used, one friend dead -> no call in 800 ticks (calls=%d): a second live grazer friend can never be made\n", calls);
      world(7); mound()->raid_kind = CP_RAID_DONE; mound()->raid_t = 0; w.social.c[1].ever_bonded = 1; n = herd(); n->beat = 2;
      w.player.x = w.wild[0].x - 3; w.player.z = w.wild[0].z; w.wild[0].fx = -1; w.wild[0].fz = 0; calls = 0;
      for (int t = 0; t < 800 && !calls; t++) { run(1); calls += n->call_n > 0; }
      CHECK(calls == 1, "with one ever bonded the herd does call for the second friend"); }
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
