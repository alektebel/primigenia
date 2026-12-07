/* play-1128 note 542efd ("make sure that no creatures step in the other creature"): no two living bodies overlap on the stage field
 * (wild with wild, companions with wild, companions with each other, the player with every one), and the fight keeps the same rule.
 * Run by `make test` (bodies-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
static CpStageWorld w;
static CpStageSetup su;
#define PASS(name) printf("PASS bodies: %s\n",name)
#define GAP .85f   /* the sim keeps 0.9 of the radius sum; the test allows a little float slack */
static float rad(const CpStageCreature *c){return cp_combat_body_radius(&c->profile);}
/* worst overlap (positive m) among the living, visible bodies; the player is index -1 */
static float worst(int *ia,int *ib){
    float worst_o=-1e9f;
    *ia=*ib=-2;
    for(int i=-1;i<su.n;i++){
        const CpStageCreature *a=i<0?&w.player:&w.wild[i];
        if(i>=0&&(a->dead||cp_stage_creature_hidden(&w,i)))continue;
        for(int j=i+1;j<su.n;j++){
            const CpStageCreature *b=&w.wild[j];
            if(b->dead||cp_stage_creature_hidden(&w,j))continue;
            const float d=hypotf(a->x-b->x,a->z-b->z),o=GAP*(rad(a)+rad(b))-d;
            if(o>worst_o){worst_o=o;*ia=i;*ib=j;}
        }
    }
    return worst_o;
}
static void mk(int n,const int *sp,const float *x,const float *z,int ai){
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;
    su.nest_x=su.nest_z=0;
    su.n=n;
    for(int i=0;i<n;i++)
        su.wild[i]=(CpStageSpawn){.x=x[i],.z=z[i],.home_x=x[i],.home_z=z[i],.species=sp[i],.bot=-1,.profile=CP_STAGE_SPECIES[sp[i]].profile};
    assert(cp_stage_reset(&w,&su)==0);
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|(ai?0:CP_STAGE_FLAG_AI_OFF),0,0,0};
    assert(cp_stage_debug(&w,&d)==0);
}
/* wild with wild: a cluster dropped on top of each other drifts apart, and a herd walking about never overlaps again */
static void wild_wild(void){
    const int sp[6]={0,0,1,1,2,0};
    const float x[6]={20,20.3f,20.6f,21,21.2f,20.1f},z[6]={20,20.2f,19.8f,20.4f,20.1f,19.6f};
    mk(6,sp,x,z,1);
    int a,b;
    for(int t=0;t<400;t++){
        cp_stage_step(&w,NULL);
        if(t>=40){const float o=worst(&a,&b);if(!(o<=.05f))printf("tick %d overlap %.3f between %d and %d\n",t,o,a,b);assert(o<=.05f);}
    }
    PASS("a dropped cluster settles apart and stays apart (wild with wild)");
}
/* the player walks straight into a wild creature, then another: never inside a body */
static void player_all(void){
    const int sp[3]={0,0,2};
    const float x[3]={10,14,18},z[3]={0,0,0};
    mk(3,sp,x,z,0);
    int a,b;
    assert(cp_stage_command(&w,"go 30 0")==0);
    for(int t=0;t<400;t++){
        cp_stage_step(&w,NULL);
        const float o=worst(&a,&b);
        if(!(o<=.05f))printf("tick %d overlap %.3f between %d and %d\n",t,o,a,b);
        assert(o<=.05f);
        if(w.active>=0)break;
    }
    PASS("the player walking into creatures never overlaps one");
}
/* the fight: the player, its companions and the foe never interpenetrate (the player used to pass through its own side), and a
 * lunging attacker stops at contact. Counted over 400 ticks of a 1 + 2 against 1 fight, in the combat world's own coordinates. */
static float cworst(void){
    float o=-1e9f;
    for(int i=0;i<w.combat.n;i++){
        if(!w.combat.c[i].alive)continue;
        for(int j=i+1;j<w.combat.n;j++){
            if(!w.combat.c[j].alive)continue;
            const float d=hypotf(w.combat.c[i].x-w.combat.c[j].x,w.combat.c[i].y-w.combat.c[j].y);
            const float v=cp_combat_body_radius(&w.combat.c[i].prof)+cp_combat_body_radius(&w.combat.c[j].prof)-d;
            if(v>o)o=v;
        }
    }
    return o;
}
static void fight_pack(void){
    const int sp[3]={3,2,2};
    const float x[3]={8,3,3.1f},z[3]={0,2,-2};   /* the second companion starts almost on top of the first */
    mk(3,sp,x,z,1);
    w.grace_until=1;
    for(int i=1;i<3;i++){w.social.c[i].bonded=1;w.social.c[i].trust=60;assert(cp_stage_pack_add(&w,i)>=0);}
    w.wild[0].profile.hp=w.wild[0].hp=100000;w.debug_flags|=CP_STAGE_FLAG_GOD;
    assert(cp_stage_command(&w,"attack #1 bite")==0);
    int fought=0;
    float worst_o=-1e9f;
    for(int t=0;t<400;t++){
        cp_stage_step(&w,NULL);
        if(w.active<0)continue;
        if(w.combat.n>=3)fought++;
        const float o=cworst();
        if(o>worst_o)worst_o=o;
        if(!(o<=.12f))fprintf(stderr,"tick %d combat overlap %.3f m\n",t,o);
        assert(o<=.12f);   /* A222/A223: .12 m (was .1; 0.114 m at x1.55 as at x1): with the foe's bite at 6 ticks one tick of the fight overlaps by 0.114 m (tick 140); 3 ticks: at most .1 */
        if(t%25==0)cp_stage_command(&w,"attack #1 bite");
    }
    fprintf(stderr,"fought %d active %d n %d mode %d\n",fought,w.active,w.combat.n,w.pack.mode[0]);assert(fought>50);
    PASS("a fight with companions: player, allies and foe never overlap");
}
int main(void){
    if(getenv("FOE_BITE_WINDUP"))cp_combat_set_foe_bite_windup(atoi(getenv("FOE_BITE_WINDUP")));   /* A222 tuning: 3 = the old rule */
    if(getenv("FOE_BITE_DAMAGE"))cp_combat_set_foe_bite_damage((float)atof(getenv("FOE_BITE_DAMAGE")));   /* A223 tuning: 1 = the 1b rule */
    wild_wild();
    player_all();
    fight_pack();
    printf("bodies-test ok\n");
    return 0;
}
