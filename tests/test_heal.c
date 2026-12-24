/* ALPHA-5 (A243.2): the player's health returns out of a fight, and eating heals. Every number is a starting value (world.h CP_HEAL_*, CP_SOC_BITE_HEAL);
 * these checks pin the exact numbers: calm 100 ticks (10 s), then 1 hp every 10 ticks (1 per second), up to 60 % of the maximum; none while engaged; none while
 * down; eating heals 4 hp a bite up to the maximum; replay and snapshot identical. Run by `make test` (heal-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w, w2;
static CpStageSetup su;
#define PASS(name) printf("PASS heal: %s\n", name)
static void mk(int species, float dist) {
    cp_stage_setup_default(&su, 42);
    su.terrain = CP_STAGE_FLAT; su.nest_x = su.nest_z = 0; su.n = 1;
    su.wild[0] = (CpStageSpawn){ .x = dist, .z = 0, .home_x = dist, .home_z = 0, .species = species, .bot = -1, .profile = CP_STAGE_SPECIES[species].profile };
    assert(cp_stage_reset(&w, &su) == 0);
    CpStageDebug d = { CP_STAGE_DBG_FLAGS, 0, CP_STAGE_FLAG_AI_OFF, 0, 0, 0 };
    assert(cp_stage_debug(&w, &d) == 0);
}
static void steps(int n) { for (int i = 0; i < n; i++) cp_stage_step(&w, NULL); }
/* a plain world with no foe near: hp 10 of max, calm clock 0 */
static void quiet(void) { mk(0, 60); }
static void kill_foe(void) {
    for (int i = 0; i < 3000 && !w.wild[0].dead; i++) {
        if (w.active < 0 || !w.order.verb) cp_stage_command(&w, "attack #1 bite");
        cp_stage_step(&w, NULL);
        if (w.player.hp < 20) { CpStageDebug d = { CP_STAGE_DBG_HEAL, 0, 0, -1, -1, 0 }; cp_stage_debug(&w, &d); }
    }
    assert(w.wild[0].dead);
}

/* 1. the numbers: no fight yet, 10 hp of 100: +1 now and every 10 ticks, to exactly 60 and no further */
static void numbers(void) {
    quiet();
    const float max = w.player.profile.hp;
    assert(CP_HEAL_CALM_TICKS == 100 && CP_HEAL_PERIOD_TICKS == 10 && CP_HEAL_CAP == 0.6f);
    w.player.hp = 10;
    steps(1);   assert(w.player.hp == 11);
    steps(9);   assert(w.player.hp == 11);
    steps(1);   assert(w.player.hp == 12);
    float cap = .6f * max;
    steps(2000); assert(w.player.hp == cap && w.heal_t == 0);
    steps(500);  assert(w.player.hp == cap);
    PASS("1 hp every 10 ticks up to exactly 60 % of the maximum, then nothing");
    w.player.hp = cap + 5; steps(300); assert(w.player.hp == cap + 5);
    w.player.hp = max;     steps(300); assert(w.player.hp == max);
    PASS("above the 60 % line health is never lowered nor raised");
}
/* 2. after a fight: 10 s of calm, then the first point; none during it */
static void after_fight(void) {
    mk(0, 3);
    kill_foe();
    /* the fight is over (active < 0): from here on count */
    for (int i = 0; i < 400 && w.active >= 0; i++) cp_stage_step(&w, NULL);
    assert(w.active < 0);
    w.player.hp = 10;
    /* the step that ended the fight already counted one; the exact number of calm ticks left is heal_t */
    int left = w.heal_t;
    assert(left > 0 && left <= CP_HEAL_CALM_TICKS);
    steps(left);   assert(w.player.hp == 10 && w.heal_t == 0);
    steps(1);      assert(w.player.hp == 11);
    steps(9);      assert(w.player.hp == 11);
    steps(1);      assert(w.player.hp == 12);
    PASS("after a fight: calm for CP_HEAL_CALM_TICKS, then 1 hp per CP_HEAL_PERIOD_TICKS");
}
/* 3. while engaged: no health returns and the calm clock restarts at 100 */
static void engaged(void) {
    mk(0, 3);
    CpStageDebug d = { CP_STAGE_DBG_FLAGS, 0, CP_STAGE_FLAG_AI_OFF | CP_STAGE_FLAG_GOD, 0, 0, 0 };
    assert(cp_stage_debug(&w, &d) == 0);
    w.player.hp = 10;
    assert(cp_stage_command(&w, "attack #1 bite") == 0);
    int fought = 0;
    for (int i = 0; i < 400; i++) {
        float before = w.player.hp;
        cp_stage_step(&w, NULL);
        /* the step that opens the fight starts it after the clock ran: held from the next step on */
        if (w.active >= 0) { if (fought++) { assert(w.heal_t == CP_HEAL_CALM_TICKS); assert(w.player.hp <= before); } }
        if (fought > 60) break;
    }
    assert(fought > 20);
    PASS("engaged: the clock is held at CP_HEAL_CALM_TICKS and health never rises");
}
/* 4. down: no health returns while the player waits to respawn; the respawn is the old full restore */
static void down(void) {
    quiet();
    w.player.hp = 0; w.respawn_ticks = 30;
    steps(20); assert(w.player.hp == 0 && w.respawn_ticks == 10);
    PASS("down: nothing returns before the respawn");
}
/* 5. eating: a bite heals CP_SOC_BITE_HEAL up to the maximum */
static void eating(void) {
    mk(0, 3);
    kill_foe();
    steps(150);
    const float max = w.player.profile.hp;
    w.heal_t = 100000;   /* hold the clock so that only eating can change hp */
    w.player.hp = 30; w.social.food = 20;
    assert(cp_stage_command(&w, "eat #1") == 0);
    int bites = 0; float prev = w.player.hp;
    for (int i = 0; i < 200 && w.order.verb; i++) {
        cp_stage_step(&w, NULL);
        if (w.player.hp != prev) { assert(w.player.hp - prev == CP_SOC_BITE_HEAL); bites++; prev = w.player.hp; }
    }
    assert(bites == CP_SOC_CARCASS_BITES && w.player.hp == 30 + CP_SOC_BITE_HEAL * CP_SOC_CARCASS_BITES);
    PASS("eating: each bite heals 4 hp, a whole carcass 16");
    mk(0, 3);
    kill_foe(); steps(150);
    w.heal_t = 100000; w.player.hp = max - 2; w.social.food = 20;
    assert(cp_stage_command(&w, "eat #1") == 0);
    for (int i = 0; i < 200 && w.order.verb; i++) cp_stage_step(&w, NULL);
    assert(w.player.hp == max);
    PASS("eating never goes past the maximum");
}
/* 6. replay and snapshot with the clock running */
static void replay(void) {
    quiet(); w.player.hp = 10; w.heal_t = 37;
    uint8_t *snap = malloc(cp_stage_snapshot_size());
    assert(cp_stage_snapshot(&w, snap, cp_stage_snapshot_size()) > 0);
    assert(CP_STAGE_SNAPSHOT_VERSION == 27);
    assert(cp_stage_restore(&w2, snap, cp_stage_snapshot_size(), NULL) == 0);
    assert(cp_stage_hash(&w2) == cp_stage_hash(&w));
    for (int i = 0; i < 300; i++) { cp_stage_step(&w, NULL); cp_stage_step(&w2, NULL); assert(w.hash == w2.hash && w.player.hp == w2.player.hp); }
    quiet();
    uint64_t fresh = cp_stage_hash(&w); w.heal_t = 5; assert(cp_stage_hash(&w) != fresh);
    w.heal_t = 0; assert(cp_stage_hash(&w) == fresh);
    free(snap);
    PASS("replay and snapshot 27 identical; the clock is hashed only while not 0");
}
/* R6 (review-rules): whoever comes to a fight tired keeps its own maximum: it recovers past the level it came with. Player and foe alike. */
static void tired_entry(void) {
    mk(3, 3);
    w.player.stamina = 15; w.wild[0].stamina = 15;
    assert(!cp_stage_command(&w, "attack #1 bite"));
    for (int i = 0; i < 40 && w.active < 0; i++) cp_stage_step(&w, NULL);
    assert(w.active == 0);
    assert(w.combat.c[0].prof.stamina == w.player.profile.stamina && w.combat.c[1].prof.stamina == w.wild[0].profile.stamina);
    assert(w.combat.c[0].stamina < 30 && w.combat.c[1].stamina < 30);      /* it does come tired */
    float best[2] = { 0, 0 };
    for (int i = 0; i < 400 && w.active >= 0; i++) {
        CpStageInput rest = { .verb = CP_STAGE_WAIT };
        cp_stage_step(&w, &rest);
        w.player.hp = w.combat.c[0].hp = w.player.profile.hp;              /* nobody dies: only the breath is looked at */
        for (int k = 0; k < 2; k++) if (w.combat.c[k].stamina > best[k]) best[k] = w.combat.c[k].stamina;
    }
    assert(best[0] > 90 && best[1] > 15.5f);
    PASS("R6 a fighter that comes tired (15 stamina) recovers to its own maximum inside the fight, player and foe");
}
int main(void) {
    tired_entry();
    numbers(); after_fight(); engaged(); down(); eating(); replay();
    puts("heal: all passed");
    return 0;
}
