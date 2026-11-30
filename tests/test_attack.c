/* play-1128 note eef720 ("in the attack interface, it just pushes out garfio") and the older "I start pushing the creature when I want to
 * attack it": an ATTACK order on a wild creature must start the fight and land a hit, whatever state the creature is in. The bug: a creature
 * that was walking home (e->returning, after a fight or a flight) was never engaged by the player's order, so the player walked into its body
 * and shoved it along. Run by `make test` (attack-test). */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static CpStageWorld w;
static CpStageSetup su;
#define PASS(name) printf("PASS attack: %s\n",name)

/* the player at the origin; one wild of `species` at (dist,0); `ai` on; the player's jaws at level 1 */
static void mk(int species,float dist,int returning){
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;
    su.nest_x=su.nest_z=0;
    su.n=1;
    su.wild[0]=(CpStageSpawn){.x=dist,.z=0,.home_x=dist+30,.home_z=0,.species=species,.bot=-1,.profile=CP_STAGE_SPECIES[species].profile};
    su.player.mouth=1;
    assert(cp_stage_reset(&w,&su)==0);
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};
    assert(cp_stage_debug(&w,&d)==0);
    w.wild[0].returning=returning;
}
/* press the bite on creature 1 for `max` ticks; returns the tick the fight started (-1 never) and how far the creature was shoved */
static int attack(int max,float *shoved,float *hp_lost){
    const float x0=w.wild[0].x,z0=w.wild[0].z,hp0=w.wild[0].hp;
    int started=-1;
    *shoved=0;
    for(int t=0;t<max;t++){
        if(w.order.verb==CP_STAGE_CONTINUE&&w.active<0&&!w.recipes.cd[CB_BITE]){
            CpStageInput in={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_BITE};
            cp_stage_order(&w,&in);
        }
        cp_stage_step(&w,NULL);
        if(w.active>=0&&started<0)started=t;
        if(started<0){float d=hypotf(w.wild[0].x-x0,w.wild[0].z-z0);if(d>*shoved)*shoved=d;}
    }
    *hp_lost=hp0-w.wild[0].hp;
    return started;
}
int main(void){
    for(int sp=0;sp<4;sp++){
        for(int ret=0;ret<2;ret++){
            mk(sp,10.f,ret);
            float shoved,lost;
            const int started=attack(400,&shoved,&lost);
            printf("  species %d returning %d: fight started at tick %d, shoved %.2f m before it, hp lost %.1f\n",sp,ret,started,shoved,lost);
            assert(started>=0);          /* the order starts the fight... */
            assert(shoved<1.5f);         /* ...without pushing the creature around first */
            assert(lost>0.f);            /* ...and the bite lands */
        }
    }
    PASS("an ATTACK order starts the fight and lands a hit on a standing or a returning creature");
    /* just after a fight (the 80-tick cooldown): the order waits for the cooldown, it does not shove */
    mk(0,10.f,0);
    w.cooldown_ticks=80;
    float shoved,lost;
    const int started=attack(400,&shoved,&lost);
    printf("  after a fight: started %d, hp lost %.1f\n",started,lost);
    assert(started>=70&&lost>0.f);   /* it waits for the cooldown (80 ticks), then the fight starts and the bite lands */
    PASS("an ATTACK order during the post-fight cooldown still lands once the cooldown ends");
    /* play-1128 note 2b9ab0 ("im walking over the creature"): the player's body does not enter a standing wild creature's body */
    for(int sp=0;sp<2;sp++){
        mk(sp,6.f,0);
        CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|CP_STAGE_FLAG_AI_OFF,0,0,0};
        assert(cp_stage_debug(&w,&d)==0);
        const float rp=cp_combat_body_radius(&w.player.profile),rw=cp_combat_body_radius(&w.wild[0].profile);
        float closest=1e9f;
        CpStageInput go={.verb=CP_STAGE_GO,.x=14.f,.z=0.f};
        cp_stage_order(&w,&go);
        for(int t=0;t<400;t++){
            cp_stage_step(&w,NULL);
            const float dd=hypotf(w.player.x-w.wild[0].x,w.player.z-w.wild[0].z);
            if(dd<closest)closest=dd;
        }
        printf("  species %d: closest centre distance %.2f m (radii %.2f + %.2f)\n",sp,closest,rp,rw);
        assert(closest>=.75f*(rp+rw));
    }
    PASS("the player cannot walk through a standing wild creature");
    return 0;
}
