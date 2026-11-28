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
/* Per tick: survivors that reached CP_NEST_FLEE_DIST from the nest (or fled for CP_NEST_FLEE_MAX ticks) are gone for good. */
void cp_stage_nest_step(CpStageWorld *w){
    CpStageNests *ns=&w->nests;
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
        PK("],\"leader\":%d,\"beat\":%d,\"call_n\":%d,\"call_i\":%d,\"call\":[%d,%d,%d,%d],\"scatter_t\":%d,\"food_id\":%d,\"food_x\":%.3f,\"food_z\":%.3f,\"food_left\":%d,\"carried_reed\":%s}",nn->leader+1,nn->beat,nn->call_n,nn->call_i,nn->call[0],nn->call[1],nn->call[2],nn->call[3],nn->scatter_t,CP_REED_ID+k,nn->food_x,nn->food_z,nn->food_left&3,nn->food_left&CP_REED_CARRIED?"true":"false");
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
        int start=(int)(cp_rng_u32(&w->nests.rng)%360),r0=(int)(cp_rng_u32(&w->nests.rng)%16);
        for(int j=0;j<5760;j++){
            float a=(float)((start+j/16)%360)*.0174532925199433f,r=15.f+(float)((r0+j%16)%16);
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
static int bonds(const CpStageWorld *w,const CpStageNest *n){
    int b=0;for(int i=0;i<w->setup.n&&i<32;i++)if(i!=n->leader&&(n->members&(1u<<i))&&w->social.c[i].ever_bonded)b++;
    return b;
}
static void beat_event(CpStageWorld *w,int k,int move,float value){
    CpStageNest *n=&w->nests.nest[k];event(w,CP_STAGE_EV_BEAT,n->leader+1,CP_NEST_ID+k,move,value,n->x,n->z);
}
static void scatter(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    if(n->scatter_t)return;
    n->scatter_t=200;if(n->beat>0)n->beat--;n->beat_t=n->call_n=n->call_i=0;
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
/* Named FL3 integration stub: FL3 has not landed. It will consume its help
 * flag here and announce the completed current beat with move 1..3. */
static int fl3_consume_grazer_help(CpStageWorld *w,int k){(void)w;(void)k;return 0;}
static void grazer_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];if(n->kind!=CP_NEST_GRAZER||n->leader<0||n->leader>=w->setup.n)continue;
        if(n->scatter_t>0){if(--n->scatter_t==0)n->scatter_t=-199;continue;}
        if(n->scatter_t<0){n->scatter_t++;continue;}
        float d=len2(w->player.x-w->wild[n->leader].x,w->player.z-w->wild[n->leader].z);
        if(d<=15.f&&(cp_stage_player_runs(w)||w->order.sprint||(w->order.verb==CP_STAGE_ATTACK&&w->order.move==CB_BITE))){scatter(w,k);continue;}
        if(fl3_consume_grazer_help(w,k)){if(n->beat<3)n->beat++;beat_event(w,k,n->beat,0);}
        if(n->beat==0){
            if(d<=12.f&&w->order.verb!=CP_STAGE_ATTACK){if(++n->beat_t>=50){n->beat=1;n->beat_t=0;beat_event(w,k,1,0);}}
            else n->beat_t=0;
        }
        if(n->call_n){if(!watched(w,n)||++n->beat_t>40)scatter(w,k);continue;}
        if(n->beat>=2&&bonds(w,n)<2&&watched(w,n)){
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
        if(k>=w->nests.n||w->nests.nest[k].kind!=CP_NEST_GRAZER)return -2;
        CpStageNest *n=&w->nests.nest[k];
        if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(!(n->food_left&3)||len2(n->food_x-w->player.x,n->food_z-w->player.z)>cp_stage_nest_reach(w))return -2;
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
        n->food_left&=3;n->beat=2;n->beat_t=0;w->order=(CpStageInput){0};
        for(int i=0;i<w->setup.n&&i<32;i++)if(n->members&(1u<<i)){cp_stage_social_nest_trust(w,i,25,0);w->social.c[i].calm_ticks=600;w->social.c[i].aggro_ticks=0;
            w->social.c[i].mood=(int16_t)(w->social.c[i].mood>40?50:w->social.c[i].mood+10);}
        beat_event(w,k,2,0);return 0;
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
            for(int i=0;i<w->setup.n&&i<32;i++)if(i!=n->leader&&(n->members&(1u<<i))&&!w->wild[i].dead&&!w->social.c[i].ever_bonded&&(best<0||w->social.c[i].trust>w->social.c[best].trust))best=i;
            if(best>=0){cp_stage_social_nest_trust(w,best,0,1);n->beat=3;beat_event(w,k,3,(float)(best+1));beat_event(w,k,6,(float)(best+1));}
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
    if(i==n->leader&&len2(e->x-w->player.x,e->z-w->player.z)<=15.f&&n->beat>=1){
        if(!n->call_n){float d=len2(w->player.x-e->x,w->player.z-e->z);if(d>.01f){e->fx=(w->player.x-e->x)/d;e->fz=(w->player.z-e->z)/d;}}
        *x=e->x;*z=e->z;return 1;
    }
    if(w->social.c[i].bonded&&cp_stage_pack_slot(w,i)<0){*x=n->x;*z=n->z;return 1;}
    if(len2(e->x-n->x,e->z-n->z)>12.f){*x=n->x;*z=n->z;return 1;}
    return 0;
}
