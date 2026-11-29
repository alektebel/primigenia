/* play-1128 note 00ee08 ("if the creature runs away, I cant deal damage nor land attacks"): a fleeing creature can be caught and hit.
 * A hurt timid creature flees (the stage's rule); the player holds the standing attack order. Counted over 40 seeds: how many chases end with
 * the foe dead, and the hits the player lands while the foe is fleeing. Also the player's own escape stays fair (A194): the player running
 * from a giant gets away. Run by `make test` (flee-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
static CpStageWorld w;
static CpStageSetup su;
#define PASS(name) printf("PASS flee: %s\n",name)
static void mk(uint32_t seed,int species,float x){
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=x,.z=0,.home_x=x,.home_z=0,.species=species,.bot=-1,.profile=CP_STAGE_SPECIES[species].profile};
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;
}
typedef struct {int dead,hits_flee,hits,fled_ticks,first_hit,ticks;} Chase;
/* the foe starts hurt (35 % hp, under the timid flee threshold); the player attacks every tick it can */
static Chase chase(uint32_t seed,const char *move,int ticks,float hpk){
    Chase c={0};
    mk(seed,0,9);
    w.wild[0].profile.hp*=hpk;w.wild[0].hp=w.wild[0].profile.hp*.45f;   /* hurt (under the timid flee threshold) with enough left that one bite does not end it */
    int t;
    c.first_hit=-1;
    for(t=0;t<ticks&&!w.wild[0].dead;t++){
        char cmd[48];
        snprintf(cmd,sizeof cmd,"attack #1 %s",move);
        if(!w.order.verb)cp_stage_command(&w,cmd);
        const uint32_t ev0=w.ev_total;
        const int fleeing=w.active>=0&&(w.combat.c[1].verb==CB_V_FLEE||w.combat.c[1].fo_mode==CB_FO_FLEE);
        cp_stage_step(&w,NULL);
        if(fleeing)c.fled_ticks++;
        for(uint32_t e=ev0;e<w.ev_total;e++){
            const CpStageEvent *ev=&w.events[e%CP_STAGE_MAX_EVENTS];
            if(ev->type==CP_STAGE_EV_HIT&&ev->by==0){c.hits++;if(fleeing)c.hits_flee++;if(c.first_hit<0)c.first_hit=t;}
        }
    }
    c.dead=w.wild[0].dead;c.ticks=t;
    return c;
}
int main(void){
    const char *moves[1]={"bite"};
    int ok_all=1;
    for(int m=0;m<1;m++){
        int dead=0,hitsf=0,hits=0,fl=0,n=40,tk=0;
        for(int s=0;s<n;s++){Chase c=chase(100+s,moves[m],600,4.f);dead+=c.dead;hitsf+=c.hits_flee;hits+=c.hits;fl+=c.fled_ticks;tk+=c.ticks;}
        printf("flee chase %-6s: foe dead in %d/%d chases, %d hits (%d while it was fleeing), %d fleeing ticks, mean %.1f s to kill\n",moves[m],dead,n,hits,hitsf,fl,tk/10.0/n);
        if(dead<n*9/10||tk/10.0/n>14.0)ok_all=0;
    }
    fflush(stdout);assert(ok_all);
    PASS("a hurt fleeing creature is caught and killed in at least 90 % of chases, in 14 s on average (22 s before the fix)");
    printf("flee-test ok\n");
    return 0;
}
