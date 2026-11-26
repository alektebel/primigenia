/* FL2: nests you can break (docs/briefs/first-loop-2.md, docs/plans/first-loop.md section 4). This file owns the state (reset, hash,
 * JSON) and the rules of the bite and the break. Walking, the fight start and the flight of the survivors need the stage's private
 * walkers and live in stage_world.c. A world with no nests in its setup never reaches any of this (nests.used is 0) and keeps every hash. */
#include "cpore/world.h"
#include <math.h>
#include <stdio.h>
#include <string.h>

static void hu(uint64_t *h,uint32_t v){for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}}
static void hf(uint64_t *h,float v){uint32_t b=0;if(v!=0.f)memcpy(&b,&v,4);hu(h,b);}
static void event(CpStageWorld *w,int type,int by,int target,int move,float value,float x,float z){
    w->events[w->ev_total%CP_STAGE_MAX_EVENTS]=(CpStageEvent){w->tick,type,by,target,move,value,x,z};w->ev_total++;
}
static float len2(float x,float z){return sqrtf(x*x+z*z);}

int cp_stage_nest_valid(const CpStageSetup *s){
    if(s->n_nests<0||s->n_nests>CP_NEST_MAX)return 0;
    for(int k=0;k<s->n_nests;k++){
        const CpStageNestSpawn *n=&s->nests[k];
        if(n->kind<CP_NEST_HOME||n->kind>CP_NEST_RAIDER||!isfinite(n->x)||!isfinite(n->z)||!isfinite(n->hp)||n->hp<0||n->hp>100000)return 0;
        if(n->leader<-1||n->leader>=s->n)return 0;
        if(s->n<32&&(n->members>>s->n))return 0;
    }
    return 1;
}
void cp_stage_nest_reset(CpStageWorld *w){
    CpStageNests *ns=&w->nests;
    memset(ns,0,sizeof *ns);
    const CpStageSetup *s=&w->setup;
    if(s->n_nests<=0)return;
    ns->used=1;
    ns->n=s->n_nests;
    cp_rng_seed(&ns->rng,s->seed^0x4e455354u);
    for(int k=0;k<ns->n;k++){
        const CpStageNestSpawn *sp=&s->nests[k];
        CpStageNest *n=&ns->nest[k];
        n->kind=sp->kind;n->x=sp->x;n->z=sp->z;
        n->hp=n->hp_max=sp->kind==CP_NEST_HOME?0.f:sp->hp;   /* a home is never targetable */
        n->leader=sp->leader;n->members=sp->members;
        n->state=CP_NEST_ALIVE;
    }
}
int cp_stage_nest_gone(const CpStageWorld *w,int index){
    if(!w->nests.used||index<0||index>=32)return 0;
    for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].gone&(1u<<index))return 1;
    return 0;
}
int cp_stage_nest_fleeing(const CpStageWorld *w,int index){
    if(!w->nests.used||index<0||index>=32)return 0;
    for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].fleeing&(1u<<index))return 1;
    return 0;
}
/* the index of the nest an ATTACK target id names, or -1 */
int cp_stage_nest_of_target(const CpStageWorld *w,int target){
    if(!w->nests.used||target<CP_NEST_ID||target>=CP_NEST_ID+CP_NEST_MAX)return -1;
    const int k=target-CP_NEST_ID;
    return k<w->nests.n?k:-1;
}
int cp_stage_nest_targetable(const CpStageWorld *w,int k){
    if(k<0||k>=w->nests.n)return 0;
    const CpStageNest *n=&w->nests.nest[k];
    return n->kind!=CP_NEST_HOME&&n->hp_max>0.f&&n->state==CP_NEST_ALIVE;
}
float cp_stage_nest_reach(const CpStageWorld *w){
    return cp_combat_body_radius(&w->player.profile)+CP_NEST_REACH;
}
/* The order check for ATTACK on a nest: 0 accepted, or a stage error code. */
int cp_stage_nest_order(const CpStageWorld *w,const CpStageInput *a){
    const int k=cp_stage_nest_of_target(w,a->target);
    if(k<0||!cp_stage_nest_targetable(w,k))return -2;
    if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
    if(a->move!=CB_BITE)return -3;
    if(w->nests.bite_cd)return CP_STAGE_ERR_ON_COOLDOWN;
    const CpStageNest *n=&w->nests.nest[k];
    if(len2(n->x-w->player.x,n->z-w->player.z)>CP_NEST_ORDER_R)return -2;
    return 0;
}
/* Nearest living defender of nest k within CP_NEST_DEFEND_R of the player that can start a fight, or -1. */
static int defender(const CpStageWorld *w,int k){
    const CpStageNest *n=&w->nests.nest[k];
    int best=-1;float bd=0;
    for(int i=0;i<w->setup.n&&i<32;i++){
        if(!(n->members&(1u<<i)))continue;
        const CpStageCreature *e=&w->wild[i];
        if(e->dead||e->hp<=0||e->returning||(n->fleeing&(1u<<i))||(n->gone&(1u<<i)))continue;
        if(cp_stage_pack_slot(w,i)>=0||cp_stage_creature_hidden(w,i))continue;
        const float d=len2(e->x-w->player.x,e->z-w->player.z);
        if(d>CP_NEST_DEFEND_R)continue;
        if(best<0||d<bd){best=i;bd=d;}
    }
    return best;
}
static void dna(CpStageWorld *w,int amount,int source){
    w->social.used=1;
    w->social.dna_total+=amount;w->social.dna_balance+=amount;w->social.dna_by_source[source]+=amount;
    event(w,CP_STAGE_EV_DNA,0,0,source,(float)amount,(float)w->social.dna_total,(float)w->social.dna_balance);
}
static void nest_break(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    n->state=CP_NEST_BROKEN;n->hp=0;
    event(w,CP_STAGE_EV_NEST,0,CP_NEST_ID+k,1,0,n->x,n->z);
    for(int i=0;i<w->setup.n&&i<32;i++){
        if(!(n->members&(1u<<i)))continue;
        const CpStageCreature *e=&w->wild[i];
        if(e->dead||e->hp<=0||cp_stage_pack_slot(w,i)>=0)continue;   /* a companion of the player stays */
        n->fleeing|=1u<<i;
    }
    w->parts.eggs+=n->eggs_held;n->eggs_held=0;
    cp_stage_part_find(w,cp_stage_part_id("pua"),CP_PART_NEST);
    dna(w,25,CP_DNA_DOMINATE);
}
/* One bite on nest k. Returns -1 when it cannot bite yet (cooldown, stamina: the order stays), else the defender index that starts
 * a fight (>= 0) or -2 for none. The caller clears the order and starts the fight. */
int cp_stage_nest_bite(CpStageWorld *w,int k){
    const CpCombatMove *m=&CP_COMBAT_MOVES[CB_BITE];
    const float cost=cp_combat_move_stamina(&w->player.profile,CB_BITE);
    if(w->recipes.cd[CB_BITE]||w->nests.bite_cd||w->player.stamina<cost)return -1;
    CpStageNest *n=&w->nests.nest[k];
    w->player.stamina-=cost;
    w->recipes.cd[CB_BITE]=(uint16_t)(m->windup+m->active+m->recovery>m->cooldown?m->windup+m->active+m->recovery:m->cooldown);
    w->recipes.used=1;
    w->nests.bite_cd=CP_NEST_BITE_TICKS;
    n->hp-=cp_combat_move_damage(&w->player.profile,CB_BITE);
    if(n->hp<0)n->hp=0;
    event(w,CP_STAGE_EV_NEST,0,CP_NEST_ID+k,0,n->hp,n->x,n->z);
    if(n->hp<=0){nest_break(w,k);return -2;}
    return defender(w,k)>=0?defender(w,k):-2;
}
/* Per tick: survivors that reached CP_NEST_FLEE_DIST from the nest (or fled for CP_NEST_FLEE_MAX ticks) are gone for good. */
void cp_stage_nest_step(CpStageWorld *w){
    CpStageNests *ns=&w->nests;
    if(ns->bite_cd>0)ns->bite_cd--;
    for(int k=0;k<ns->n;k++){
        CpStageNest *n=&ns->nest[k];
        if(n->state!=CP_NEST_BROKEN||!n->fleeing)continue;
        n->broke_t++;
        for(int i=0;i<w->setup.n&&i<32;i++){
            if(!(n->fleeing&(1u<<i)))continue;
            const CpStageCreature *e=&w->wild[i];
            if(e->dead||e->hp<=0){n->fleeing&=~(1u<<i);continue;}
            if(len2(e->x-n->x,e->z-n->z)>=CP_NEST_FLEE_DIST||n->broke_t>=CP_NEST_FLEE_MAX||(n->broke_t>=CP_NEST_FLEE_HIDE&&len2(e->x-w->player.x,e->z-w->player.z)>=CP_NEST_FLEE_FAR)){
                n->fleeing&=~(1u<<i);n->gone|=1u<<i;
                event(w,CP_STAGE_EV_NEST,i+1,CP_NEST_ID+k,2,0,e->x,e->z);
            }
        }
    }
}
uint64_t cp_stage_nest_hash(const CpStageWorld *w){
    const CpStageNests *ns=&w->nests;
    uint64_t h=14695981039346656037ULL;
    hu(&h,0x4e455354u);hu(&h,(uint32_t)ns->n);hu(&h,(uint32_t)ns->bite_cd);
    for(int i=0;i<4;i++)hu(&h,ns->rng.s[i]);
    for(int k=0;k<ns->n;k++){
        const CpStageNest *n=&ns->nest[k];
        hu(&h,(uint32_t)n->kind);hu(&h,(uint32_t)n->state);hu(&h,(uint32_t)n->leader);hu(&h,n->members);hu(&h,n->fleeing);hu(&h,n->gone);hu(&h,(uint32_t)n->broke_t);
        hf(&h,n->x);hf(&h,n->z);hf(&h,n->hp);hf(&h,n->hp_max);
        hu(&h,(uint32_t)n->beat);hu(&h,(uint32_t)n->beat_t);
        for(int c=0;c<4;c++)hu(&h,(uint32_t)n->call[c]);
        hu(&h,(uint32_t)n->call_n);hu(&h,(uint32_t)n->call_i);hu(&h,(uint32_t)n->scatter_t);hu(&h,(uint32_t)n->raid_t);hu(&h,(uint32_t)n->raid_kind);
        hu(&h,(uint32_t)n->raider);hu(&h,(uint32_t)n->eggs_held);hf(&h,n->food_x);hf(&h,n->food_z);hu(&h,(uint32_t)n->food_left);
    }
    return h;
}
static const char *const KIND[]={"home","grazer","raider"};
int cp_stage_nest_json(const CpStageWorld *w,char *out,size_t cap){
    size_t n=0;
#define PK(...) do{int r=snprintf(out+n,n<cap?cap-n:0,__VA_ARGS__);if(r<0||(size_t)r>=cap-n)return -1;n+=(size_t)r;}while(0)
    if(!cap)return -1;
    PK("[");
    for(int k=0;k<w->nests.n;k++){
        const CpStageNest *nn=&w->nests.nest[k];
        PK("%s{\"id\":%d,\"kind\":\"%s\",\"x\":%.3f,\"z\":%.3f,\"hp\":%.3f,\"hp_max\":%.3f,\"state\":\"%s\",\"members\":[",k?",":"",CP_NEST_ID+k,KIND[nn->kind],nn->x,nn->z,nn->hp,nn->hp_max,nn->state==CP_NEST_BROKEN?"broken":"alive");
        int first=1;
        for(int i=0;i<32;i++)if(nn->members&(1u<<i)){PK("%s%d",first?"":",",i+1);first=0;}
        PK("],\"leader\":%d}",nn->leader+1);
    }
    PK("]");
#undef PK
    return (int)n;
}
