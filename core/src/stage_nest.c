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
    /* FL3 only runs in an authored first-loop world with HOME and raiders.
     * First deadline drawn once, after FL2 reset; FL4 uses this same nest stream.
     * FL5 [S] caps authored HOME-family openings at 90 s to respect the 900-tick
     * stimulus band. Non-opening fixtures retain the original 700-1000 range. */
    int home=0;for(int k=0;k<ns->n;k++)home|=ns->nest[k].kind==CP_NEST_HOME;
    if(home)for(int k=0;k<ns->n;k++)if(ns->nest[k].kind==CP_NEST_RAIDER)
        ns->nest[k].raid_t=700+(int)(cp_rng_u32(&ns->rng)%(s->n_family?201:301));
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
/* "A walker is ignored, a runner scatters" (FL4) on main's gaits: the gait latch is RUN by default even when standing, so a run counts only while the body moves; the sprint latch counts at once. */
int cp_stage_player_runs(const CpStageWorld *w){return w->running==CP_GAIT_SPRINT||(w->running==CP_GAIT_RUN&&w->player.speed>1.f);}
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
    if(n->kind==CP_NEST_RAIDER){n->raid_t=0;n->raider=0;n->raid_kind=CP_RAID_DONE;}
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
static void grazer_step(CpStageWorld *w);
static void raid_step(CpStageWorld *w);
/* Per tick: survivors that reached CP_NEST_FLEE_DIST from the nest (or fled for CP_NEST_FLEE_MAX ticks) are gone for good. */
void cp_stage_nest_step(CpStageWorld *w){
    CpStageNests *ns=&w->nests;
    raid_step(w);
    grazer_step(w);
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
        PK("],\"leader\":%d,\"beat\":%d,\"call_n\":%d,\"call_i\":%d,\"call\":[%d,%d,%d,%d],\"scatter_t\":%d,\"food_id\":%d,\"food_x\":%.3f,\"food_z\":%.3f,\"food_left\":%d,\"carried_reed\":%s,\"raid_t\":%d,\"raid_kind\":%d,\"eggs_held\":%d,\"raiders\":%u}",nn->leader+1,nn->beat,nn->call_n,nn->call_i,nn->call[0],nn->call[1],nn->call[2],nn->call[3],nn->scatter_t,nn->kind==CP_NEST_RAIDER?CP_EGG_ID:CP_REED_ID+k,nn->food_x,nn->food_z,nn->food_left&3,nn->food_left&CP_REED_CARRIED?"true":"false",nn->raid_t,nn->raid_kind,nn->eggs_held,(uint32_t)nn->raider);
    }
    PK("]");
#undef PK
    return (int)n;
}

/* FL4 grazer beats: all gameplay values below come from first-loop-4.md.
 * No draws from the old social/roam streams. Non-nest social paths are untouched. */
int cp_stage_grazer_nest(const CpStageWorld *w,int i){
    if(i<0||i>=32||!w->nests.used)return -1;
    for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind==CP_NEST_GRAZER&&(w->nests.nest[k].members&(1u<<i)))return k;
    return -1;
}
void cp_stage_grazer_reset(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_GRAZER)continue;
        /* Bounded exhaustive polar search, random starting phase/radius. Reject
         * wet or disconnected candidates; no fallback on invalid ground. */
        /* FL5 [S]: prefer 30 m reeds (inside the plan's 15-30 m band),
         * checked against both route orders. Keep the two original RNG draws. */
        int start=(int)(cp_rng_u32(&w->nests.rng)%360),r0=(int)(cp_rng_u32(&w->nests.rng)%16);
        for(int j=0;j<5760;j++){
            float a=(float)((start+(w->setup.n_family?j%360:j/16))%360)*.0174532925199433f;
            float r=w->setup.n_family?30.f-(float)(j/360):15.f+(float)((r0+j%16)%16);
            float x=n->x+cosf(a)*r,z=n->z+sinf(a)*r;
            if(cp_stage_water_depth(w,x,z)>.001f||!cp_stage_walkable_from_nest(w,x,z))continue;
            n->food_x=x;n->food_z=z;n->food_left=3;break;
        }
    }
}
static int watched(const CpStageWorld *w,const CpStageNest *n){
    if(n->leader<0||n->leader>=w->setup.n||w->wild[n->leader].dead)return 0;
    const CpStageCreature *l=&w->wild[n->leader];
    float dx=w->player.x-l->x,dz=w->player.z-l->z,d=len2(dx,dz);
    return d<=15.f&&(d<.001f||dx*l->fx+dz*l->fz>=.5f*d);
}
/* A243.1 (starting values; the model is tools/proof/prologue_model.py, the checks tests/test_prologue_tie.c): the herd never ends the game.
 *  - Friends are the LIVING bonded members. The call is offered while fewer than CP_HERD_FRIENDS_MAX of them live, so a friend that dies or loses its
 *    bond gives its place back (the old rule counted every grazer that had ever bonded, so two fixed grazers were the only chance).
 *  - Any living member that is not bonded and not the leader can be befriended, one whose bond an attack broke included (it pays no bond DNA twice).
 *  - When the leader is dead the lead passes to a living unbonded member (never-bonded first, then the lowest index); no event, the nest keeps `leader`.
 *  - At the next dawn a dead member is replaced by a new grazer that walks in from CP_HERD_WALKIN_M out, while the herd is under its starting size
 *    and fewer living unbonded grazers (leader not counted) are left than the ritual still needs, or the herd has no leader. */
#define CP_HERD_FRIENDS_MAX 2        /* A243.1 starting value: the two grazers "Make a friend" and "A second grazer" ask for */
#define CP_HERD_WALKIN_M 40.f        /* A243.1 starting value: metres from the herd's nest where the new grazer appears (the herd keeps within 12 m of the nest) */
#define CP_HERD_DAWN_CLOCK 2500      /* A243.1: 05:00, the start of dawn (stage_secrets.c: 500 ticks an hour) */
static int herd_alive(const CpStageWorld *w,int i){return i>=0&&i<w->setup.n&&!w->wild[i].dead&&w->wild[i].hp>0;}
static int herd_free(const CpStageWorld *w,const CpStageNest *n,int i){
    return i!=n->leader&&(n->members&(1u<<i))&&herd_alive(w,i)&&!w->social.c[i].bonded;
}
static int bonds(const CpStageWorld *w,const CpStageNest *n){
    int b=0;for(int i=0;i<w->setup.n&&i<32;i++)if(i!=n->leader&&(n->members&(1u<<i))&&herd_alive(w,i)&&w->social.c[i].bonded)b++;
    return b;
}
static int herd_free_n(const CpStageWorld *w,const CpStageNest *n){
    int f=0;for(int i=0;i<w->setup.n&&i<32;i++)f+=herd_free(w,n,i);
    return f;
}
/* A243.1: a dead leader hands the lead on (see above). */
static void herd_lead(CpStageWorld *w,CpStageNest *n){
    if(herd_alive(w,n->leader))return;
    for(int pass=0;pass<2;pass++)
        for(int i=0;i<w->setup.n&&i<32;i++){
            if(i==n->leader||!(n->members&(1u<<i))||!herd_alive(w,i)||w->social.c[i].bonded)continue;
            if(pass==0&&w->social.c[i].ever_bonded)continue;
            n->leader=i;return;
        }
}
/* A243.1 (reeds): the ritual spends three reeds (two for the first welcome, one for the second invitation). When a friend was lost, or the herd was scared
 * back a step, the ritual needs another invitation than the reeds left: while the herd waits for a reed gift (beat 1), none is left or carried, and fewer than
 * CP_HERD_FRIENDS_MAX living friends exist, a reed regrows after CP_HERD_REED_TICKS (starting value, one minute; checked by the owner's play). Without it the
 * replacement friend's invitation could never be paid (a dead end). beat_t is free at beat 1 and counts the wait. Prologue herd only. */
#define CP_HERD_REED_TICKS 600
static void herd_reed(CpStageWorld *w,CpStageNest *n){
    if(n->beat!=1||(n->food_left&3)||(n->food_left&CP_REED_CARRIED)||bonds(w,n)>=CP_HERD_FRIENDS_MAX){if(n->beat==1)n->beat_t=0;return;}
    if(++n->beat_t>=CP_HERD_REED_TICKS){n->food_left=(n->food_left&~3)|1;n->beat_t=0;}
}
/* A243.1: the dawn walk-in (rule above). One new grazer per herd per dawn: the lowest-index dead member is made new where the herd is not looking. */
static void herd_walk_in(CpStageWorld *w,CpStageNest *n){
    int size=0,alive=0,dead=-1;
    for(int i=0;i<w->setup.n&&i<32;i++)if(n->members&(1u<<i)){size++;if(herd_alive(w,i))alive++;else if(dead<0)dead=i;}
    if(dead<0||alive>=size)return;
    if(herd_alive(w,n->leader)){
        int need=CP_HERD_FRIENDS_MAX-bonds(w,n);if(need<0)need=0;
        if(herd_free_n(w,n)>=need)return;
    }
    float x=n->x,z=n->z;
    for(int r=0;r<3;r++){
        int found=0;
        for(int j=0;j<360&&!found;j++){
            float a=(float)((int)((float)dead*137.50776f)+j)*.0174532925199433f,d=CP_HERD_WALKIN_M-10.f*(float)r;
            float cx=n->x+cosf(a)*d,cz=n->z+sinf(a)*d;
            if(cp_stage_water_depth(w,cx,cz)>.001f||!cp_stage_walkable_from_nest(w,cx,cz))continue;
            if(len2(cx-w->player.x,cz-w->player.z)<12.f)continue;   /* never pops up next to the player */
            x=cx;z=cz;found=1;
        }
        if(found)break;
    }
    cp_stage_wild_respawn(w,dead,x,z);
    herd_lead(w,n);
}
static void beat_event(CpStageWorld *w,int k,int move,float value){
    CpStageNest *n=&w->nests.nest[k];event(w,CP_STAGE_EV_BEAT,n->leader+1,CP_NEST_ID+k,move,value,n->x,n->z);
}
static void scatter(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    if(n->scatter_t)return;
    n->scatter_t=200;if(n->beat>0)n->beat--;n->beat_t=n->call_n=n->call_i=0;
    if(w->setup.n_family&&n->beat==1&&!(n->food_left&3)&&!(n->food_left&CP_REED_CARRIED))n->food_left=1;
    beat_event(w,k,5,(float)n->beat);
}
void cp_stage_grazer_danger(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_GRAZER||n->leader<0||n->leader>=w->setup.n)continue;
        if(!(cp_stage_player_runs(w)||w->order.sprint||(w->order.verb==CP_STAGE_ATTACK&&w->order.move==CB_BITE)))continue;
        for(int i=0;i<w->setup.n&&i<32;i++)if((n->members&(1u<<i))&&!w->wild[i].dead&&len2(w->player.x-w->wild[i].x,w->player.z-w->wild[i].z)<=15.f){scatter(w,k);break;}
    }
}
/* A won nearby raider fight completes one current beat, once. */
static int fl3_consume_grazer_help(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    if(!n->raid_kind)return 0;
    n->raid_kind=0;n->call_n=n->call_i=n->beat_t=0;return 1;
}
/* FL5 [S], checked by test_nest/fl5_content and the six routes: the herd
 * accepts an approach only after the scout sortie has resolved. No clock gate. */
static int opening_raid_resolved(const CpStageWorld *w){
    if(!w->setup.n_family)return 1;
    for(int k=0;k<w->nests.n;k++){
        const CpStageNest *r=&w->nests.nest[k];
        if(r->kind==CP_NEST_RAIDER&&r->state!=CP_NEST_BROKEN&&
           (r->raid_kind==CP_RAID_WAIT||r->raid_kind==CP_RAID_HOME||r->raid_kind==CP_RAID_RETURN||r->food_left))return 0;
    }
    return 1;
}
static void grazer_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];if(n->kind!=CP_NEST_GRAZER||n->leader<0||n->leader>=w->setup.n)continue;
        herd_lead(w,n);   /* A243.1 */
        if(w->clock%CP_STAGE_DAY_TICKS==CP_HERD_DAWN_CLOCK&&w->setup.n_family)herd_walk_in(w,n);   /* A243.1; only the prologue's herd (n_family) */
        if(w->setup.n_family&&n->scatter_t==0)herd_reed(w,n);   /* A243.1 reeds */
        if(n->scatter_t>0){if(--n->scatter_t==0)n->scatter_t=-199;continue;}
        if(n->scatter_t<0){n->scatter_t++;continue;}
        float d=len2(w->player.x-w->wild[n->leader].x,w->player.z-w->wild[n->leader].z);
        if(d<=15.f&&(cp_stage_player_runs(w)||w->order.sprint||(w->order.verb==CP_STAGE_ATTACK&&w->order.move==CB_BITE))){scatter(w,k);continue;}
        if(fl3_consume_grazer_help(w,k)){if(n->beat<3)n->beat++;beat_event(w,k,n->beat,0);}
        if(n->beat==0){
            if(d<=12.f&&w->order.verb!=CP_STAGE_ATTACK&&opening_raid_resolved(w)){if(++n->beat_t>=50){n->beat=1;n->beat_t=0;beat_event(w,k,1,0);}}
            else n->beat_t=0;
        }
        if(n->call_n){if(!watched(w,n)||++n->beat_t>40)scatter(w,k);continue;}
        if(n->beat>=2&&bonds(w,n)<CP_HERD_FRIENDS_MAX&&herd_free_n(w,n)>0&&watched(w,n)){   /* A243.1: living friends, and someone left to befriend */
            n->call_n=bonds(w,n)?4:3;n->call_i=n->beat_t=0;int packed=0;
            for(int j=0;j<n->call_n;j++){n->call[j]=(int)(cp_rng_u32(&w->nests.rng)%CP_SOC_COUNT);packed|=n->call[j]<<(2*j);}
            beat_event(w,k,4,(float)packed);
        }
    }
}
int cp_stage_grazer_order(CpStageWorld *w,const CpStageInput *a,int *handled){
    *handled=0;
    if(a->verb==CP_STAGE_EAT&&a->target>=CP_REED_ID&&a->target<CP_REED_ID+CP_NEST_MAX){
        *handled=1;int k=a->target-CP_REED_ID;
        if(a->target==CP_EGG_ID)for(int j=0;j<w->nests.n;j++)
            if(w->nests.nest[j].kind==CP_NEST_RAIDER&&w->nests.nest[j].food_left){k=j;break;}
        if(k>=w->nests.n)return -2;
        if(w->nests.nest[k].kind==CP_NEST_RAIDER){
            CpStageNest *n=&w->nests.nest[k];
            if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
            if(a->target!=CP_EGG_ID||!n->food_left||len2(n->food_x-w->player.x,n->food_z-w->player.z)>cp_stage_nest_reach(w))return -2;
            n->food_left=0;w->parts.eggs++;
            event(w,CP_STAGE_EV_RAID,0,a->target,3,1,n->food_x,n->food_z);return 0;
        }
        if(w->nests.nest[k].kind!=CP_NEST_GRAZER)return -2;
        CpStageNest *n=&w->nests.nest[k];
        if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(!(n->food_left&3)||(w->setup.n_family&&(n->food_left&CP_REED_CARRIED))||len2(n->food_x-w->player.x,n->food_z-w->player.z)>cp_stage_nest_reach(w))return -2;
        n->food_left=((n->food_left&3)-1)|CP_REED_CARRIED;
        event(w,CP_STAGE_EV_EAT,0,a->target,0,1,n->food_x,n->food_z);return 0;
    }
    if(a->target<1||a->target>w->setup.n)return 0;
    int k=cp_stage_grazer_nest(w,a->target-1);if(k<0)return 0;
    CpStageNest *n=&w->nests.nest[k];
    if(a->target!=n->leader+1)return 0;
    if(a->verb==CP_STAGE_GIFT&&(n->food_left&CP_REED_CARRIED)){
        *handled=1;if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(n->scatter_t||n->beat!=1)return -2;
        if(len2(w->wild[n->leader].x-w->player.x,w->wild[n->leader].z-w->player.z)>cp_stage_social_reach(w,a)){
            w->order=*a;w->social.used=1;return 0;
        }
        n->food_left&=3;
        /* Three authored reeds: two share the first welcome across the herd;
         * the remaining one is the second friend's own invitation. */
        n->beat=w->setup.n_family&&!bonds(w,n)&&(n->food_left&3)>1?1:2;n->beat_t=0;w->order=(CpStageInput){0};
        for(int i=0;i<w->setup.n&&i<32;i++)if(n->members&(1u<<i)){cp_stage_social_nest_trust(w,i,25,0);w->social.c[i].calm_ticks=600;w->social.c[i].aggro_ticks=0;
            w->social.c[i].mood=(int16_t)(w->social.c[i].mood>40?50:w->social.c[i].mood+10);}
        beat_event(w,k,n->beat,0);return 0;
    }
    if(a->verb==CP_STAGE_BEFRIEND){
        *handled=1;if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(a->move<0||a->move>=CP_SOC_COUNT)return CP_STAGE_ERR_BAD_SKILL;
        if(n->scatter_t||!n->call_n)return CP_STAGE_ERR_BUSY;
        if(cp_stage_player_runs(w)||w->order.sprint||a->sprint){scatter(w,k);return 0;}
        if(w->player.stamina<CP_STAGE_SKILLS[a->move].stamina)return CP_STAGE_ERR_NO_STAMINA;
        w->order=(CpStageInput){0};
        w->player.stamina-=CP_STAGE_SKILLS[a->move].stamina;
        if(!watched(w,n)||n->beat_t>40||a->move!=n->call[n->call_i]){scatter(w,k);return 0;}
        cp_stage_social_nest_skill(w,n->leader,a->move);
        n->beat_t=0;
        if(++n->call_i==n->call_n){
            int best=-1;
            for(int i=0;i<w->setup.n&&i<32;i++)if(herd_free(w,n,i)&&(best<0||w->social.c[i].trust>w->social.c[best].trust))best=i;
            if(best>=0){cp_stage_social_nest_trust(w,best,0,1);n->beat=w->setup.n_family&&bonds(w,n)==1?1:3;beat_event(w,k,3,(float)(best+1));beat_event(w,k,6,(float)(best+1));}
            n->call_n=n->call_i=n->beat_t=0;
        }
        return 0;
    }
    return 0;
}
int cp_stage_grazer_motion(CpStageWorld *w,int i,float *x,float *z){
    int k=cp_stage_grazer_nest(w,i);if(k<0)return 0;
    CpStageNest *n=&w->nests.nest[k];CpStageCreature *e=&w->wild[i];
    if(n->scatter_t>0){
        /* Stable directions spread the herd; radii 25,30,35 m (brief). */
        float a=(float)i*2.39996323f,r=25.f+5.f*(i%3);
        *x=n->x+cosf(a)*r;*z=n->z+sinf(a)*r;return 1;
    }
    if(n->scatter_t<0){*x=n->x;*z=n->z;return 1;}
    /* The opening's leader receives the herd at the nest, rather than roaming
     * toward its food and accidentally collapsing both foraging journeys. */
    if(i==n->leader&&w->setup.n_family){
        if(!n->call_n&&len2(w->player.x-e->x,w->player.z-e->z)>.01f){
            float d=len2(w->player.x-e->x,w->player.z-e->z);e->fx=(w->player.x-e->x)/d;e->fz=(w->player.z-e->z)/d;
        }
        /* Holding the exact live position also preserves the facing picked
         * above: walking the last centimetres home would overwrite it. */
        if(len2(w->player.x-e->x,w->player.z-e->z)<=15.f){*x=e->x;*z=e->z;}
        else{*x=n->x;*z=n->z;}
        return 1;
    }
    if(i==n->leader&&len2(e->x-w->player.x,e->z-w->player.z)<=15.f&&!cp_stage_player_runs(w)){
        if(!n->call_n){float d=len2(w->player.x-e->x,w->player.z-e->z);if(d>.01f){e->fx=(w->player.x-e->x)/d;e->fz=(w->player.z-e->z)/d;}}
        *x=e->x;*z=e->z;return 1;
    }
    if(w->social.c[i].bonded&&cp_stage_pack_slot(w,i)<0){*x=n->x;*z=n->z;return 1;}
    if(len2(e->x-n->x,e->z-n->z)>12.f){*x=n->x;*z=n->z;return 1;}
    return 0;
}

/* FL3 raid, brief values: 3 m grab, 2400 ticks between grazer parties,
 * 20 m scatter, grazer damage capped at 70% of full hp. */
CpCombatProfile cp_stage_raider_profile(int role){
    /* Starting values, FL3 population table in test_nest: all six bands pass.
     * A251 + owner 2026-12-22 option A: guard and leader are at 80 % size like the
     * starter (60 -> 48, 84 -> 67 cm); the scout keeps .42 m. No combat constants change. */
    static const float hp[CP_RAIDER_ROLES]={45,81,90};
    static const uint16_t radius[CP_RAIDER_ROLES]={42,48,67};
    CpCombatProfile p=CP_STAGE_SPECIES[2].profile;
    if(role<0||role>=CP_RAIDER_ROLES)return p;
    p.hp=hp[role];p.radius_cm=radius[role];p.charge=CB_RAIDER_CHARGE;return p;
}
int cp_stage_raider_nest(const CpStageWorld *w,int i){
    if(i<0||i>=32)return -1;
    for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind==CP_NEST_RAIDER&&(w->nests.nest[k].members&(1u<<i)))return k;
    return -1;
}
static int raid_available(const CpStageWorld *w,int i){
    return !w->wild[i].dead&&w->wild[i].hp>0&&!w->wild[i].returning&&cp_stage_pack_slot(w,i)<0&&!w->social.c[i].bonded&&!cp_stage_nest_fleeing(w,i)&&!cp_stage_nest_gone(w,i);
}
/* Smallest living bodies first: FL1's two .7 scouts, then the guards. */
static uint32_t raid_party(const CpStageWorld *w,const CpStageNest *n,int count){
    uint32_t party=0;
    for(int j=0;j<count;j++){
        int best=-1;
        for(int i=0;i<w->setup.n&&i<32;i++)if((n->members&(1u<<i))&&!(party&(1u<<i))&&raid_available(w,i)&&
            (best<0||cp_combat_body_radius(&w->wild[i].profile)<cp_combat_body_radius(&w->wild[best].profile)))best=i;
        if(best<0)break;
        party|=1u<<best;
    }
    return party;
}
void cp_stage_raid_hit(CpStageWorld *w,int i){
    int k=cp_stage_raider_nest(w,i);if(k<0)return;
    CpStageNest *n=&w->nests.nest[k];
    if(n->raid_kind!=CP_RAID_RETURN||!(n->raider&(1u<<i))||!n->eggs_held)return;
    n->eggs_held--;n->food_left=1;n->food_x=w->wild[i].x;n->food_z=w->wild[i].z;
    n->raid_kind=CP_RAID_DONE;n->raider=0;
    event(w,CP_STAGE_EV_RAID,i+1,CP_EGG_ID,2,1,n->food_x,n->food_z);
}
void cp_stage_raid_win(CpStageWorld *w){
    int raider=cp_stage_raider_nest(w,w->active)>=0;
    if(w->fight.used)for(int i=0;i<w->setup.n&&i<32;i++)if((w->fight.gone&(1u<<i))&&cp_stage_raider_nest(w,i)>=0)raider=1;
    if(!raider)return;
    /* A defeated party abandons this sortie, including routed survivors.
     * finish_by sends those bodies home; their raid goals must not override it. */
    const int group=cp_stage_group(w,w->active);
    for(int k=0;k<w->nests.n;k++)if(group==100+k&&w->nests.nest[k].kind==CP_NEST_RAIDER&&w->nests.nest[k].raid_kind==CP_RAID_GRAZER){
        w->nests.nest[k].raider=0;w->nests.nest[k].raid_kind=CP_RAID_DONE;
    }
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind==CP_NEST_GRAZER&&len2(w->player.x-n->x,w->player.z-n->z)<=30.f)n->raid_kind=1;
    }
}
int cp_stage_raid_motion(CpStageWorld *w,int i,float *x,float *z){
    int k=cp_stage_raider_nest(w,i);if(k<0)return 0;
    CpStageNest *n=&w->nests.nest[k];
    if(n->state!=CP_NEST_ALIVE||!(n->raider&(1u<<i)))return 0;
    if(n->raid_kind==CP_RAID_HOME){*x=w->setup.nest_x;*z=w->setup.nest_z;return 1;}
    if(n->raid_kind==CP_RAID_RETURN){*x=n->x;*z=n->z;return 1;}
    if(n->raid_kind==CP_RAID_GRAZER)for(int g=0;g<w->nests.n;g++)if(w->nests.nest[g].kind==CP_NEST_GRAZER){
        const CpStageNest *gn=&w->nests.nest[g];int best=-1;float bd=0;
        for(int j=0;j<w->setup.n&&j<32;j++)if((gn->members&(1u<<j))&&!w->wild[j].dead&&cp_stage_pack_slot(w,j)<0){
            float d=len2(w->wild[i].x-w->wild[j].x,w->wild[i].z-w->wild[j].z);
            if(best<0||d<bd){best=j;bd=d;}
        }
        *x=best<0?gn->x:w->wild[best].x;*z=best<0?gn->z:w->wild[best].z;return 1;}
    return 0;
}
static void raid_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_RAIDER||n->state!=CP_NEST_ALIVE||!n->raid_t)continue;
        if(w->tick>=(uint32_t)n->raid_t){
            int first=n->raid_kind==CP_RAID_WAIT;
            n->raider=(int32_t)raid_party(w,n,first?1:2);
            if(first)for(int i=0;i<w->setup.n&&i<32;i++)if(((uint32_t)n->raider&(1u<<i))&&w->wild[i].profile.radius_cm!=42)n->raider=0; /* FL1 scout radius .42 m */
            n->raid_kind=first?CP_RAID_HOME:CP_RAID_GRAZER;
            n->raid_t+=2400;n->beat_t=0;
            for(int i=0;i<w->setup.n&&i<32;i++)if((uint32_t)n->raider&(1u<<i))w->wild[i].roam_ticks=0;
            if(n->raider)event(w,CP_STAGE_EV_RAID,0,CP_NEST_ID+k,first?0:4,0,n->x,n->z);
        }
        /* A grazer sortie lasts at most 600 ticks [S, test_nest]. */
        if(n->raid_kind==CP_RAID_GRAZER&&++n->beat_t>600){
            for(int i=0;i<w->setup.n&&i<32;i++)if((uint32_t)n->raider&(1u<<i))w->wild[i].returning=1;
            n->raider=0;n->raid_kind=CP_RAID_DONE;
        }
        for(int i=0;i<w->setup.n&&i<32;i++){
            if(!((uint32_t)n->raider&(1u<<i)))continue;
            CpStageCreature *e=&w->wild[i];
            if(e->dead||e->hp<=0||w->social.c[i].bonded){
                /* ALPHA-3: a scout that dies (or is bonded) on its way back with the egg drops it where it stands, as a hit would; without this the
                 * egg stays on the mound and "Get your egg back" cannot be finished (owner's play, 2026-12-19). */
                if(n->raid_kind==CP_RAID_RETURN&&n->eggs_held){
                    n->eggs_held--;n->food_left=1;n->food_x=e->x;n->food_z=e->z;n->raid_kind=CP_RAID_DONE;
                    event(w,CP_STAGE_EV_RAID,i+1,CP_EGG_ID,2,1,n->food_x,n->food_z);
                }
                n->raider&=~(1u<<i);continue;
            }
            if(i==w->active||cp_stage_foe_fighting(w,i))continue;
            if(n->raid_kind==CP_RAID_HOME&&len2(e->x-w->setup.nest_x,e->z-w->setup.nest_z)<=3.f){
                if(w->parts.eggs>1){w->parts.eggs--;n->eggs_held++;event(w,CP_STAGE_EV_RAID,i+1,CP_NEST_ID+k,1,1,e->x,e->z);}
                n->raid_kind=CP_RAID_RETURN;
            }
            else if(n->raid_kind==CP_RAID_RETURN&&len2(e->x-n->x,e->z-n->z)<=3.f){n->raid_kind=CP_RAID_DONE;n->raider=0;}
            else if(n->raid_kind==CP_RAID_GRAZER)for(int g=0;g<w->nests.n;g++){
                CpStageNest *gn=&w->nests.nest[g];if(gn->kind!=CP_NEST_GRAZER)continue;
                if(len2(e->x-gn->x,e->z-gn->z)<=20.f&&gn->scatter_t==0)gn->scatter_t=200;
                for(int j=0;j<w->setup.n&&j<32;j++)if((gn->members&(1u<<j))&&!w->wild[j].dead){
                    CpStageCreature *v=&w->wild[j];float d=len2(e->x-v->x,e->z-v->z);
                    if(d<=20.f&&gn->scatter_t==0)gn->scatter_t=200;
                    if(d<=3.f&&v->hp>v->profile.hp*.7f)v->hp=fmaxf(v->profile.hp*.7f,v->hp-1.f); /* 1 hp/tick [S], bounded by FL3's floor, test_nest */
                }

            }
        }
    }
}
