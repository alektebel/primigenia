/* play-1128 note bd4ec3 ("spit should be from far away as well kinda. it should be visible as well"): spit is a long-range attack for the
 * player and for the wild spitters, and the shot is a projectile that takes time to fly (the C sim owns the flight, so a dodge is real):
 *   1. the player's spit launches from far away (about 12 to 18 m) and the damage lands when the glob arrives, at least 0.5 s later;
 *   2. nothing is spat from beyond CB_SPIT_RANGE;
 *   3. a wild spitter (Rondo) spits from range too, not only from the circle band;
 *   4. the wind-up (the tell) comes before the shot, and a dodge made in the flight avoids the hit.
 * Run by `make test` (spit-test). */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static CpStageWorld w;
static CpStageSetup su;
#define PASS(name) printf("PASS spit: %s\n",name)

static void mk(uint32_t seed,int species,float dist,int ai_off){
    const int rooted=ai_off;   /* the dummy of the player's tests stands where it is (its fight bot cannot run in) */
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=dist,.z=0,.home_x=dist,.home_z=0,.species=species,.bot=-1,.profile=CP_STAGE_SPECIES[species].profile};
    su.wild[0].profile.hp*=20.f;   /* it survives the test */
    if(rooted)su.wild[0].profile.speed=1.f;
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|(ai_off?CP_STAGE_FLAG_AI_OFF:0),0,0,0};
    assert(cp_stage_debug(&w,&d)==0);
}
static float surface_gap(void){
    const CpCombatCreature *a=&w.combat.c[0],*c=&w.combat.c[1];
    return hypotf(a->x-c->x,a->y-c->y)-cp_combat_body_radius(&a->prof)-cp_combat_body_radius(&c->prof);
}
typedef struct {int shots,hits,first_gap_set;float first_gap,max_gap,min_flight;int flight_sum,fly_ok,tell_ticks;} Spit;
/* the player holds the standing spit order for `max` ticks; the shots and hits of the player (who=0) or of the foe (who=1) are counted */
static Spit run_player(int max){
    Spit s={0};s.min_flight=1e9f;
    int shot_tick=-1,flight=0,prev_phase=-1;float press_gap=0;
    for(int t=0;t<max;t++){
        if(w.order.verb==CP_STAGE_CONTINUE){CpStageInput in={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_SPIT};cp_stage_order(&w,&in);}
        cp_stage_step(&w,NULL);
        if(w.active<0)continue;
        {const CpCombatCreature *a=&w.combat.c[0];
         if(a->move==CB_SPIT&&a->phase==CB_PH_WINDUP&&prev_phase!=CB_PH_WINDUP)press_gap=surface_gap();   /* where the press found the foe (the foe's own bot may run in during the wind-up) */
         prev_phase=a->move==CB_SPIT?a->phase:-1;}
        for(int k=0;k<w.combat.n_ev;k++){
            const CpCombatEvent *ev=&w.combat.ev[k];
            if(ev->type==CB_EV_PROJECTILE&&ev->a==0){
                const float gap=press_gap;
                s.shots++;shot_tick=t;flight=(int)ev->amount;
                if(!s.first_gap_set){s.first_gap_set=1;s.first_gap=gap;}
                if(gap>s.max_gap)s.max_gap=gap;
                if(flight<s.min_flight)s.min_flight=(float)flight;
            }
            if(ev->type==CB_EV_HIT&&ev->a==0&&ev->move==CB_SPIT){
                s.hits++;
                if(shot_tick>=0){s.flight_sum+=t-shot_tick;if(t-shot_tick>=flight-1&&t-shot_tick>=4)s.fly_ok++;}
            }
        }
    }
    return s;
}
static void far_spit(void){
    /* a dummy 15 m away */
    mk(5,3,15.f,1);
    Spit s=run_player(200);
    printf("spit from 15 m: %d shots, first launched at %.1f m, longest %.1f m, %d hits, shortest flight %.0f ticks\n",s.shots,s.first_gap,s.max_gap,s.hits,s.min_flight);
    assert(s.shots>=1&&s.hits>=1);
    assert(s.first_gap>=12.f);                      /* it fires from far: the order does not walk up to 5 m first */
    assert(s.max_gap<=18.5f);                       /* the range ceiling */
    assert(s.min_flight>=5.f);                      /* a flight of at least 0.5 s: you can see it and move */
    assert(s.fly_ok==s.hits);                       /* the damage lands when the glob arrives, not at the press */
    PASS("the player's spit launches from far away and lands after its flight");
    /* a dummy at 24 m: it is not shot from there; the order closes in to the range first */
    mk(5,3,24.f,1);
    s=run_player(300);
    printf("spit from 24 m: first launched at %.1f m\n",s.first_gap);
    assert(s.shots>=1&&s.first_gap<=18.5f&&s.first_gap>=12.f);
    PASS("nothing is spat from beyond the range ceiling");
}
/* a wild spitter fighting the player (who bites back): how far away does it shoot, and does a dodge in the flight avoid the hit */
static void wild_spitter(int *shots,int *far_shots,float *max_gap,int *hits,int dodge,int *dodged_hits){
    *shots=*far_shots=*hits=*dodged_hits=0;*max_gap=0;
    for(uint32_t seed=1;seed<=24;seed++){
        mk(seed,0,13.f,0);
        w.wild[0].profile.hp*=1.f;
        int dodge_at=-1;
        for(int t=0;t<500;t++){
            if(w.order.verb==CP_STAGE_CONTINUE&&w.active<0){CpStageInput in={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_SPIT};cp_stage_order(&w,&in);}
            const float gap=w.active>=0?surface_gap():0;
            if(w.active>=0&&dodge_at!=t){CpStageInput in={.verb=CP_STAGE_WAIT};cp_stage_order(&w,&in);}   /* the player only stands (and dodges): the foe is the one shooting */
            if(dodge&&dodge_at==t){CpStageInput in={.verb=CP_STAGE_DODGE,.dir=2};cp_stage_order(&w,&in);}
            cp_stage_step(&w,NULL);
            if(w.active<0)continue;
            for(int k=0;k<w.combat.n_ev;k++){
                const CpCombatEvent *ev=&w.combat.ev[k];
                if(ev->type==CB_EV_PROJECTILE&&ev->a==1){
                    (*shots)++;if(gap>=8.f)(*far_shots)++;if(gap>*max_gap)*max_gap=gap;
                    if(dodge)dodge_at=t+(int)ev->amount-4;   /* a dodge that is ready when the glob lands */
                }
                if(ev->type==CB_EV_HIT&&ev->b==0&&ev->move==CB_SPIT)(*hits)++;
            }
        }
    }
    (void)dodged_hits;
}
static void foes(void){
    int shots,far_shots,hits,dh;float mg;
    wild_spitter(&shots,&far_shots,&mg,&hits,0,&dh);
    printf("wild spitter: %d shots (%d from 8 m or more), longest %.1f m, %d hits on the player\n",shots,far_shots,mg,hits);
    assert(shots>=10&&far_shots>=shots/4);
    PASS("a wild spitter shoots from range, not only from the circle band");
    int s2,f2,h2;float mg2;
    wild_spitter(&s2,&f2,&mg2,&h2,1,&dh);
    printf("with a dodge timed on each flight: %d shots, %d hits on the player (was %d)\n",s2,h2,hits);
    assert(s2>=10&&h2*2<=hits+1);
    PASS("a dodge made during the flight avoids the hit");
}
int main(void){
    far_spit();
    foes();
    printf("spit-test ok\n");
    return 0;
}
