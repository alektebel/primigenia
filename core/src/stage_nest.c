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
int cp_stage_opening(const CpStageWorld *w){
    if(w->setup.n_family)for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind==CP_NEST_RAIDER&&w->nests.nest[k].state!=CP_NEST_BROKEN)return 1;
    return 0;
}
/* Nothing of the land stands between a point `eye` metres over the ground at ax,az and one `top` metres over it at bx,bz, sampled every metre. Flat fields always
 * say yes. */
static int land_open(const CpStageWorld *w,float ax,float az,float eye,float bx,float bz,float top){
    const float a=cp_stage_ground(w,ax,az)+eye,b=cp_stage_ground(w,bx,bz)+top;
    const int n=(int)len2(bx-ax,bz-az);
    for(int i=1;i<n;i++){const float t=(float)i/(float)n;if(cp_stage_ground(w,ax+(bx-ax)*t,az+(bz-az)*t)>a+(b-a)*t)return 0;}
    return 1;
}
/* A263.2: the prologue opens after the theft: the scout has one of the player's eggs and runs home with it, in sight. It stands CP_RAID_OPEN_M from the nest, near the line
 * to its mound (a dry spot the player can walk to and see, searched to both sides: the valley's ridge hides the straight line, A257; if none is in sight, the first dry one),
 * its back to the nest, and walks from the first step. No event: nobody saw the theft in play. The draw above stays, so the nest stream (reeds, calls) is the same, and the
 * later raids keep the clock they had. A mound nearer than that, one without a scout, or a player with one egg keeps the old opening: a scout comes at raid_t. */
void cp_stage_raid_open(CpStageWorld *w){
    if(!w->setup.n_family)return;
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        const float hx=w->setup.nest_x,hz=w->setup.nest_z,d=len2(n->x-hx,n->z-hz);
        if(n->kind!=CP_NEST_RAIDER||!n->raid_t||d<45.f||w->parts.eggs<2)continue;
        int scout=-1;
        for(int i=0;i<w->setup.n&&i<32&&scout<0;i++)if((n->members&(1u<<i))&&w->wild[i].profile.radius_cm==CB_SCOUT_RADIUS_CM)scout=i;   /* FL1 scout radius .42 m, as raid_step */
        if(scout<0)continue;
        float ux=(n->x-hx)/d,uz=(n->z-hz)/d;                     /* towards the mound, leaning to the herd's side */
        for(int g=0;g<w->nests.n;g++)if(w->nests.nest[g].kind==CP_NEST_GRAZER){
            const float side=ux*(w->nests.nest[g].z-hz)-uz*(w->nests.nest[g].x-hx)>=0?1.f:-1.f;
            const float a=side*CP_RAID_OPEN_SIDE_DEG*.0174532925199433f,c=cosf(a),sn=sinf(a),vx=ux*c-uz*sn;
            uz=ux*sn+uz*c;ux=vx;break;
        }
        for(int q=0;q<50;q++){                                   /* 0, 5, -5, 10 ... 60 degrees off the straight line; then the same without asking for sight */
            const int j=q%25;
            const float a=(float)((j+1)/2*(j&1?1:-1))*5.f*.0174532925199433f,c=cosf(a),sn=sinf(a),dx=ux*c-uz*sn,dz=ux*sn+uz*c;
            const float x=hx+dx*CP_RAID_OPEN_M,z=hz+dz*CP_RAID_OPEN_M;
            if(cp_stage_water_depth(w,x,z)>.001f||!cp_stage_walkable_from_nest(w,x,z))continue;
            if(q<25&&!land_open(w,hx,hz,CP_RAID_EYE_M,x,z,CP_RAID_BACK_M))continue;
            CpStageCreature *e=&w->wild[scout];
            e->profile.hp=e->hp=CP_RAID_THIEF_HP;
            e->x=e->goal_x=x;e->z=e->goal_z=z;e->fx=dx;e->fz=dz;e->roam_ticks=0;
            w->player.fx=dx;w->player.fz=dz;                      /* the player stands in the nest looking after it, as the film leaves them */
            w->parts.eggs--;n->eggs_held++;n->raider=(int32_t)(1u<<scout);n->raid_kind=CP_RAID_RETURN;n->raid_t=CP_RAID_OPEN_T;
            break;
        }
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
int cp_stage_nest_in_hand(const CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        const CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_RAIDER||n->state!=CP_NEST_ALIVE||n->hp>=n->hp_max)continue;
        if(len2(n->x-w->player.x,n->z-w->player.z)>CP_NEST_DEFEND_R)continue;
        if(w->active>=0?w->active<32&&(n->members>>w->active&1u):w->nests.bite_cd||(w->order.verb==CP_STAGE_ATTACK&&w->order.target==CP_NEST_ID+k))return k;
    }
    return -1;
}
void cp_stage_nest_mate_bite(CpStageWorld *w,int i,int k){
    CpStageNest *n=&w->nests.nest[k];
    const float own=cp_combat_move_damage(&w->wild[i].profile,CB_BITE),plain=CP_COMBAT_MOVES[CB_BITE].damage;
    n->hp-=own>plain?own:plain;                                               /* a grazer has no jaws to fight with (0), but it pulls the thorns out: the plain bite of the table */
    if(n->hp<0)n->hp=0;
    event(w,CP_STAGE_EV_NEST,i+1,CP_NEST_ID+k,0,n->hp,n->x,n->z);
    if(n->hp<=0)nest_break(w,k);
}
static void grazer_step(CpStageWorld *w);
static void spines_step(CpStageWorld *w);
static void raid_step(CpStageWorld *w);
/* Per tick: survivors that reached CP_NEST_FLEE_DIST from the nest (or fled for CP_NEST_FLEE_MAX ticks) are gone for good. */
void cp_stage_nest_step(CpStageWorld *w){
    CpStageNests *ns=&w->nests;
    raid_step(w);
    spines_step(w);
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
        if(n->singer||n->misses||n->phrase||n->arrive_t||n->call[4]||n->call[5]){
            hu(&h,0x53494e47u);hu(&h,(uint32_t)n->singer);hu(&h,(uint32_t)n->misses);hu(&h,(uint32_t)n->phrase);hu(&h,(uint32_t)n->arrive_t);
            hu(&h,(uint32_t)n->call[4]);hu(&h,(uint32_t)n->call[5]);
        }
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
        PK("],\"leader\":%d,\"beat\":%d,\"call_n\":%d,\"call_i\":%d,\"call\":[%d,%d,%d,%d,%d,%d],\"singer\":%d,\"phrase\":%d,\"scatter_t\":%d,\"food_id\":%d,\"food_x\":%.3f,\"food_z\":%.3f,\"food_left\":%d,\"carried_reed\":%s,\"raid_t\":%d,\"raid_kind\":%d,\"eggs_held\":%d,\"raiders\":%u}",nn->leader+1,nn->beat,nn->call_n,nn->call_i,nn->call[0],nn->call[1],nn->call[2],nn->call[3],nn->call[4],nn->call[5],nn->singer?nn->singer:nn->leader+1,nn->phrase,nn->scatter_t,nn->kind==CP_NEST_RAIDER?CP_EGG_ID:CP_REED_ID+k,nn->food_x,nn->food_z,nn->food_left&3,nn->food_left&CP_REED_CARRIED?"true":"false",nn->raid_t,nn->raid_kind,nn->eggs_held,(uint32_t)nn->raider);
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
/* A straight walk in metres; every metre it climbs counts CP_CLIMB_K more. */
static float walk_cost(const CpStageWorld *w,float ax,float az,float bx,float bz){
    const float d=len2(bx-ax,bz-az);const int n=(int)d+1;
    float up=0,h=cp_stage_ground(w,ax,az);
    for(int i=1;i<=n;i++){const float t=(float)i/(float)n,g=cp_stage_ground(w,ax+(bx-ax)*t,az+(bz-az)*t);if(g>h)up+=g-h;h=g;}
    return d+CP_CLIMB_K*up;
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
        /* R2: the prologue's one reed lies on the way from the player's nest to the herd: CP_HERD_REED_M short of it, dry and reachable, on the side where the walk
         * in is easiest (searched 90 degrees to both sides of the straight line; the straight line wins on flat land). In the valley that is the foot of the ridge,
         * beside the stream (A257). The spot found above stays if there is none. The two draws above stay, so the calls are the same as before. */
        if(!w->setup.n_family)continue;
        n->food_left=1;
        const float nx=w->setup.nest_x,nz=w->setup.nest_z,hx=nx-n->x,hz=nz-n->z,d=len2(hx,hz);
        if(d<CP_HERD_REED_M+10.f)continue;
        float best=1e9f;
        for(int j=0;j<=36;j++){                                  /* 0, 5, -5, 10 ... 90 degrees */
            const float a=(float)((j+1)/2*(j&1?1:-1))*5.f*.0174532925199433f,c=cosf(a),s=sinf(a);
            const float x=n->x+(hx*c-hz*s)/d*CP_HERD_REED_M,z=n->z+(hx*s+hz*c)/d*CP_HERD_REED_M;
            if(cp_stage_water_depth(w,x,z)>.001f||!cp_stage_walkable_from_nest(w,x,z))continue;
            const float cost=walk_cost(w,nx,nz,x,z)+walk_cost(w,x,z,n->x,n->z);
            if(cost<best-.01f){best=cost;n->food_x=x;n->food_z=z;}
        }
    }
}
/* R3: near enough to hear and be heard. Where the player stands around the singer does not matter: it turns to them (cp_stage_grazer_motion). */
static int voice(const CpStageNest *n){return n->singer?n->singer-1:n->leader;}   /* R2: who calls the player now (wild index) */
static int watched(const CpStageWorld *w,const CpStageNest *n){
    const int v=voice(n);
    if(v<0||v>=w->setup.n||w->wild[v].dead)return 0;
    const CpStageCreature *l=&w->wild[v];
    return len2(w->player.x-l->x,w->player.z-l->z)<=15.f;
}
/* A243.1 (starting values; the model is tools/proof/prologue_model.py, the checks tests/test_prologue_tie.c): the herd never ends the game.
 *  - Friends are the LIVING bonded members. The call is offered while fewer than CP_HERD_FRIENDS_MAX of them live, so a friend that dies or loses its
 *    bond gives its place back (the old rule counted every grazer that had ever bonded, so two fixed grazers were the only chance).
 *  - Any living member that is not bonded and not the leader can be befriended, one whose bond an attack broke included (it pays no bond DNA twice).
 *  - When the leader is dead the lead passes to a living unbonded member (never-bonded first, then the lowest index); no event, the nest keeps `leader`.
 *  - While fewer living unbonded grazers (leader not counted) are left than the ritual still needs, or the herd has no leader, the missing ones walk in
 *    together from CP_HERD_WALKIN_M out, CP_HERD_ARRIVE_T ticks later (review-rules R4; it was one grazer at the next dawn, up to an hour of play). */
#define CP_HERD_FRIENDS_MAX 2        /* A243.1 starting value: the two grazers "Make a friend" and "A second grazer" ask for */
#define CP_HERD_WALKIN_M 40.f        /* A243.1 starting value: metres from the herd's nest where the new grazer appears (the herd keeps within 12 m of the nest) */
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
/* R4: who the ritual lacks now: a living leader, and as many free grazers as friends are still to be made. */
static int herd_lacks(const CpStageWorld *w,const CpStageNest *n){
    const int need=CP_HERD_FRIENDS_MAX-bonds(w,n),lack=(need>0?need:0)-herd_free_n(w,n);
    return (lack>0?lack:0)+!herd_alive(w,n->leader);
}
/* The dead members are made new on the far side of the herd from the player, side by side, and walk in (cp_stage_grazer_motion). */
static void herd_walk_in(CpStageWorld *w,CpStageNest *n){
    int lack=herd_lacks(w,n);
    if(!lack){n->arrive_t=0;return;}
    if(++n->arrive_t<CP_HERD_ARRIVE_T)return;
    n->arrive_t=0;
    float ux=n->x-w->player.x,uz=n->z-w->player.z;const float d=len2(ux,uz);
    if(d>.01f){ux/=d;uz/=d;}else{ux=1;uz=0;}
    int turn=0;                                                  /* 0, 10, -10, 20 ... 180 degrees off that side; a place the land hides from the player first (A257) */
    for(int i=0;i<w->setup.n&&i<32&&lack;i++){
        if(!(n->members&(1u<<i))||herd_alive(w,i))continue;
        float x=n->x,z=n->z;
        for(int found=0;turn<36*4&&!found;turn++){               /* then in the open, then the same 10 and 20 m nearer, where 40 m out is sea or cliff */
            const int j=turn%36,lap=turn/36,ring=lap?lap-1:0;
            const float a=(float)((j+1)/2*(j&1?1:-1))*10.f*.0174532925199433f,c=cosf(a),s=sinf(a),r=CP_HERD_WALKIN_M-10.f*(float)ring;
            const float cx=n->x+(ux*c-uz*s)*r,cz=n->z+(ux*s+uz*c)*r;
            if(cp_stage_water_depth(w,cx,cz)>.001f||!cp_stage_walkable_from_nest(w,cx,cz)||len2(cx-w->player.x,cz-w->player.z)<20.f)continue;   /* never pops up next to the player */
            if(!lap&&land_open(w,w->player.x,w->player.z,CP_HERD_CAMERA_M,cx,cz,1.f))continue;
            x=cx;z=cz;found=1;
        }
        const int seen=w->social.c[i].carcass_seen;
        cp_stage_wild_respawn(w,i,x,z);w->social.c[i].carcass_seen=seen;lack--;   /* its slot paid for its remains (and its kill, cp_stage_social_on_kill) once: killing the herd again and again earns nothing */
    }
    herd_lead(w,n);
}
static void beat_event(CpStageWorld *w,int k,int move,float value){
    CpStageNest *n=&w->nests.nest[k];event(w,CP_STAGE_EV_BEAT,voice(n)+1,CP_NEST_ID+k,move,value,n->x,n->z);
}
static void scatter(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    if(n->scatter_t)return;
    n->scatter_t=200;if(n->beat==1)n->beat=0;n->beat_t=n->call_n=n->call_i=n->misses=0;   /* R3: a herd that took the gift stays at the gift; one that had only let you near asks for that again */
    if(w->setup.n_family&&n->beat==1&&!(n->food_left&3)&&!(n->food_left&CP_REED_CARRIED))n->food_left=1;
    beat_event(w,k,5,(float)n->beat);
}
/* R3: what makes the herd run. (a) An order to bite one of its members, given inside 15 m (FL4's distance). (b) While it has not taken a gift yet: running AT one of
 * them, that is inside 30 degrees of the way the player faces, within 15 m of the leader or 8 m (starting value) of the others. Running past, running away, a wrong
 * note, or biting a raider beside it do not. */
#define CP_HERD_NEAR_M 8.f
void cp_stage_grazer_danger(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_GRAZER||n->leader<0||n->leader>=w->setup.n)continue;
        const int bite=w->order.verb==CP_STAGE_ATTACK&&w->order.move==CB_BITE,runs=n->beat<2&&w->player.speed>1.f&&(cp_stage_player_runs(w)||w->order.sprint);
        if(!bite&&!runs)continue;
        for(int i=0;i<w->setup.n&&i<32;i++){
            if(!(n->members&(1u<<i))||w->wild[i].dead||w->social.c[i].bonded)continue;
            const float dx=w->wild[i].x-w->player.x,dz=w->wild[i].z-w->player.z,d=len2(dx,dz);
            if((bite&&w->order.target==i+1&&d<=15.f)||(runs&&d<=(i==n->leader?15.f:CP_HERD_NEAR_M)&&dx*w->player.fx+dz*w->player.fz>=.866f*d)){scatter(w,k);break;}
        }
    }
}
/* The singer calls: the same event starts a call and repeats it. */
static void sing(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];int packed=0;
    for(int j=0;j<n->call_n;j++)packed|=n->call[j]<<(2*j);
    beat_event(w,k,4,(float)packed);
}
/* R3: a wrong note, or none in time. The singer says the same phrase again at once; after CP_HERD_TRIES misses it rests and then calls anew. Nothing is lost. */
static void missed(CpStageWorld *w,int k){
    CpStageNest *n=&w->nests.nest[k];
    beat_event(w,k,7,(float)n->call_i);
    n->call_i=0;
    if(++n->misses<CP_HERD_TRIES){n->beat_t=-CP_HERD_AGAIN_T;sing(w,k);return;}
    n->misses=n->call_n=0;n->beat_t=-CP_HERD_REST_T;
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
/* The free member that trusts the player most: the next friend. */
static int next_friend(const CpStageWorld *w,const CpStageNest *n){
    int best=-1;
    for(int i=0;i<w->setup.n&&i<32;i++)if(herd_free(w,n,i)&&(best<0||w->social.c[i].trust>w->social.c[best].trust))best=i;
    return best;
}
/* R2: the leader sings for the first friend. Once one lives, the next free grazer sings for itself. */
static void herd_singer(CpStageWorld *w,CpStageNest *n){
    if(n->singer&&!herd_free(w,n,n->singer-1)){n->singer=n->phrase=n->misses=n->call_n=n->call_i=0;}
    if(!n->singer&&n->beat>=2&&bonds(w,n)&&bonds(w,n)<CP_HERD_FRIENDS_MAX){n->singer=next_friend(w,n)+1;n->phrase=n->misses=n->call_n=n->call_i=0;}
}
static int friend_waits(const CpStageWorld *w,const CpStageNest *n){
    for(int i=0;i<w->setup.n&&i<32;i++)if((n->members&(1u<<i))&&herd_alive(w,i)&&w->social.c[i].bonded&&cp_stage_pack_slot(w,i)<0)return 1;
    return 0;
}
static void grazer_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];if(n->kind!=CP_NEST_GRAZER||n->leader<0||n->leader>=w->setup.n)continue;
        herd_lead(w,n);   /* A243.1 */
        if(w->setup.n_family)herd_walk_in(w,n);   /* only the prologue's herd */
        if(w->setup.n_family)herd_singer(w,n);
        if(n->scatter_t>0){if(--n->scatter_t==0)n->scatter_t=-199;continue;}
        if(n->scatter_t<0){n->scatter_t++;continue;}
        float d=len2(w->player.x-w->wild[n->leader].x,w->player.z-w->wild[n->leader].z);
        if(fl3_consume_grazer_help(w,k)){if(n->beat<3)n->beat++;beat_event(w,k,n->beat,0);}
        if(n->beat==0){
            if(d<=12.f&&w->order.verb!=CP_STAGE_ATTACK&&opening_raid_resolved(w)){if(++n->beat_t>=50){n->beat=1;n->beat_t=0;beat_event(w,k,1,0);}}
            else n->beat_t=0;
        }
        if(n->call_n){
            if(!watched(w,n)){n->call_n=n->call_i=0;n->beat_t=-CP_HERD_AGAIN_T;}   /* out of earshot: it calls again when the player is back */
            else if(++n->beat_t>CP_HERD_NOTE_T)missed(w,k);
            continue;
        }
        if(n->beat>=2&&n->beat_t<0){
            n->beat_t++;
            if(n->beat_t<-CP_HERD_REST_T&&!friend_waits(w,n))n->beat_t=-CP_HERD_AGAIN_T;      /* R2: the first friend is in the pack: no reason to wait */
            continue;
        }
        if(n->beat>=2&&bonds(w,n)<CP_HERD_FRIENDS_MAX&&herd_free_n(w,n)>0&&watched(w,n)){   /* A243.1: living friends, and someone left to befriend */
            n->call_n=(bonds(w,n)?4:3)+n->phrase;n->call_i=n->beat_t=0;
            for(int j=n->phrase?n->call_n-1:0;j<n->call_n;j++)n->call[j]=(int)(cp_rng_u32(&w->nests.rng)%CP_SOC_COUNT);
            sing(w,k);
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
    if(a->target!=n->leader+1&&!(a->verb==CP_STAGE_BEFRIEND&&a->target==n->singer))return 0;
    if(a->verb==CP_STAGE_GIFT&&(n->food_left&CP_REED_CARRIED)){
        *handled=1;if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(n->scatter_t||n->beat!=1)return -2;
        if(len2(w->wild[n->leader].x-w->player.x,w->wild[n->leader].z-w->player.z)>cp_stage_social_reach(w,a)){
            w->order=*a;w->social.used=1;return 0;
        }
        n->food_left&=3;
        n->beat=2;n->beat_t=0;w->order=(CpStageInput){0};
        for(int i=0;i<w->setup.n&&i<32;i++)if(n->members&(1u<<i)){cp_stage_social_nest_trust(w,i,25,0);w->social.c[i].calm_ticks=600;w->social.c[i].aggro_ticks=0;
            w->social.c[i].mood=(int16_t)(w->social.c[i].mood>40?50:w->social.c[i].mood+10);}
        beat_event(w,k,n->beat,0);return 0;
    }
    if(a->verb==CP_STAGE_BEFRIEND){
        *handled=1;if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(a->move<0||a->move>=CP_SOC_COUNT)return CP_STAGE_ERR_BAD_SKILL;
        if(n->scatter_t||!n->call_n)return CP_STAGE_ERR_BUSY;
        if(n->beat_t<0)return 0;                                                /* the breath before it repeats */
        if(!watched(w,n))return CP_STAGE_ERR_BUSY;
        if(n->beat_t>CP_HERD_NOTE_T||a->move!=n->call[n->call_i]){missed(w,k);return 0;}
        if(w->player.stamina<CP_STAGE_SKILLS[a->move].stamina)return CP_STAGE_ERR_NO_STAMINA;
        w->order=(CpStageInput){0};
        w->player.stamina-=CP_STAGE_SKILLS[a->move].stamina;
        cp_stage_social_nest_skill(w,voice(n),a->move);
        n->beat_t=0;
        if(++n->call_i==n->call_n){
            if(w->setup.n_family&&n->phrase+1<CP_HERD_PHRASES){                     /* R2: the same phrase and one note more */
                n->phrase++;n->call_n=n->call_i=n->misses=0;n->beat_t=-CP_HERD_AGAIN_T;return 0;
            }
            n->phrase=0;
            const int best=n->singer?n->singer-1:next_friend(w,n);
            if(best>=0){cp_stage_social_nest_trust(w,best,0,1);n->beat=3;beat_event(w,k,3,(float)(best+1));beat_event(w,k,6,(float)(best+1));}
            n->call_n=n->call_i=n->beat_t=n->misses=0;
            if(w->setup.n_family)n->beat_t=friend_waits(w,n)?-CP_HERD_PACK_T:-CP_HERD_REST_T;   /* A263.3: the first friend is in the pack already: a breath, then the next one calls */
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
    if((i==n->leader||i+1==n->singer)&&w->setup.n_family){
        const float away=len2(w->player.x-e->x,w->player.z-e->z);
        if(i+1==n->singer&&away>CP_HERD_BESIDE_M&&w->active<0&&len2(w->player.x-n->x,w->player.z-n->z)<=CP_HERD_COME_M){*x=w->player.x;*z=w->player.z;return 1;}   /* R2: it comes to the player */
        if(away>.01f){e->fx=(w->player.x-e->x)/away;e->fz=(w->player.z-e->z)/away;}
        /* Holding the exact live position also preserves the facing picked
         * above: walking the last centimetres home would overwrite it. */
        if(away<=15.f){*x=e->x;*z=e->z;}
        else{*x=n->x;*z=n->z;}
        return 1;
    }
    if(i==n->leader&&len2(e->x-w->player.x,e->z-w->player.z)<=15.f&&!cp_stage_player_runs(w)){
        float d=len2(w->player.x-e->x,w->player.z-e->z);if(d>.01f){e->fx=(w->player.x-e->x)/d;e->fz=(w->player.z-e->z)/d;}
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
    static const uint16_t radius[CP_RAIDER_ROLES]={CB_SCOUT_RADIUS_CM,48,67};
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
/* It is on its way home with an egg. */
int cp_stage_raid_carries(const CpStageWorld *w,int i){
    const int k=cp_stage_raider_nest(w,i);if(k<0)return 0;
    const CpStageNest *n=&w->nests.nest[k];
    return n->raid_kind==CP_RAID_RETURN&&((uint32_t)n->raider>>i&1u)&&n->eggs_held>0;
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
/* A scout that runs from a fight on its way to the nest gives its sortie up. (When it is the player who runs or dies, it goes on.) */
void cp_stage_raid_quit(CpStageWorld *w,int i){
    const int k=cp_stage_raider_nest(w,i);if(k<0)return;
    CpStageNest *n=&w->nests.nest[k];
    if(n->raid_kind==CP_RAID_HOME)n->raider&=~(1u<<i);   /* raid_step ends a sortie with nobody left on it */
}
int cp_stage_raid_motion(CpStageWorld *w,int i,float *x,float *z){
    int k=cp_stage_raider_nest(w,i);if(k<0)return 0;
    CpStageNest *n=&w->nests.nest[k];
    if(cp_stage_raid_spines(w,i)){*x=w->player.x;*z=w->player.z;return 1;}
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
/* --- A265.4: one fight with the spines ------------------------------------------------------------------------------------------------------------------------------------------------
 * The mound is broken and the player has a body with thorns: one of the mound's own comes back for them, a scout (it always bites, and warns first). It uses the fields of the raid clock,
 * which a broken mound no longer needs, and the slot of a raider that is gone or dead. It comes once; it is over when its fight is, or after CP_SPINES_WAIT_T. */
int cp_stage_raid_spines(const CpStageWorld *w,int i){
    const int k=cp_stage_raider_nest(w,i);
    return k>=0&&w->nests.nest[k].state==CP_NEST_BROKEN&&w->nests.nest[k].raid_kind==CP_RAID_SPINES&&((uint32_t)w->nests.nest[k].raider>>i&1u);
}
static int spines_slot(const CpStageWorld *w,const CpStageNest *n){
    int best=-1,score=0;
    for(int i=0;i<w->setup.n&&i<32;i++){
        if(!(n->members&(1u<<i))||w->social.c[i].bonded||cp_stage_pack_slot(w,i)>=0||i==w->active)continue;
        const CpStageCreature *e=&w->wild[i];
        const int away=(n->gone>>i&1u)||len2(e->x-w->player.x,e->z-w->player.z)>30.f;                 /* nobody sees its remains go */
        const int s=1+4*away+2*(w->setup.wild[i].profile.radius_cm==CB_SCOUT_RADIUS_CM)+(int)(n->gone>>i&1u);
        if(s>score){score=s;best=i;}
    }
    return best;
}
static void spines_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_RAIDER||n->state!=CP_NEST_BROKEN||!w->setup.n_family)continue;             /* only the prologue's mound */
        if(n->raid_kind!=CP_RAID_SPINES){
            if(n->raid_t||w->active>=0||w->respawn_ticks||w->player.hp<=0||!(w->player.profile.grip_traits&CB_TRAIT_THORNS))continue;
            n->raid_kind=CP_RAID_SPINES;n->raid_t=(int32_t)w->tick+CP_SPINES_WAIT_T;n->raider=0;n->beat_t=0;
        }
        const int late=(int)w->tick>=n->raid_t;
        int i=0;while(i<w->setup.n&&i<32&&!((uint32_t)n->raider>>i&1u))i++;
        if(!n->raider){
            if(late){n->raid_kind=CP_RAID_DONE;n->raid_t=-1;continue;}
            if((int)w->tick<n->raid_t-CP_SPINES_WAIT_T+CP_SPINES_DELAY_T||w->active>=0||w->respawn_ticks||w->tick%5)continue;
            const int s=spines_slot(w,n);
            if(s<0)continue;
            float ux=n->x-w->player.x,uz=n->z-w->player.z;const float d=len2(ux,uz);
            if(w->player.speed>1.f){ux=w->player.fx;uz=w->player.fz;}                                 /* a player on the move meets it on their way: from behind it never caught them (49 s and more) */
            else if(d>.01f){ux/=d;uz/=d;}else{ux=1;uz=0;}
            const int ahead=w->player.speed>1.f?33:0;                                                 /* on the move: 50 degrees to either side of their way, 40, 50 and 60 m on */
            for(int turn=0;turn<ahead+36*2&&!n->raider;turn++){                                       /* else from the side of the mound, turning away from it; a place the land hides first */
                const int j=turn<ahead?turn%11:(turn-ahead)%36;
                const float r=CP_SPINES_FROM_M+(turn<ahead?10.f*(float)(turn/11):0.f);
                const float a=(float)((j+1)/2*(j&1?1:-1))*10.f*.0174532925199433f,c=cosf(a),q=sinf(a);
                const float x=w->player.x+(ux*c-uz*q)*r,z=w->player.z+(ux*q+uz*c)*r;
                if(cp_stage_water_depth(w,x,z)>.001f||!cp_stage_walkable_from_nest(w,x,z))continue;
                if(turn<ahead+36&&land_open(w,w->player.x,w->player.z,CP_HERD_CAMERA_M,x,z,1.f))continue;
                const int seen=w->social.c[s].carcass_seen;
                cp_stage_wild_respawn(w,s,x,z);w->social.c[s].carcass_seen=seen;                       /* its slot paid once, as a herd's (herd_walk_in) */
                CpStageCreature *e=&w->wild[s];
                e->profile=cp_stage_raider_profile(CP_RAIDER_SCOUT);e->profile.hp=e->hp=CP_RAID_THIEF_HP;e->roam_ticks=0;
                n->gone&=~(1u<<s);n->fleeing&=~(1u<<s);n->raider=(int32_t)(1u<<s);
            }
            continue;
        }
        CpStageCreature *e=&w->wild[i];
        const int fights=w->active==i||cp_stage_foe_fighting(w,i);
        if(fights){n->beat_t=1;continue;}
        if(!n->beat_t&&!late&&!e->dead&&len2(e->x-w->player.x,e->z-w->player.z)>CP_SPINES_LOST_M){n->gone|=1u<<i;n->raider=0;continue;}
        if(e->dead||e->hp<=0||w->social.c[i].bonded||n->beat_t||late){                                /* its fight is over, or it never got here */
            if(!e->dead&&e->hp>0&&!w->social.c[i].bonded){n->fleeing|=1u<<i;n->broke_t=0;}
            n->raider=0;n->raid_kind=CP_RAID_DONE;n->raid_t=-1;
        }
    }
}
static void raid_step(CpStageWorld *w){
    for(int k=0;k<w->nests.n;k++){
        CpStageNest *n=&w->nests.nest[k];
        if(n->kind!=CP_NEST_RAIDER||n->state!=CP_NEST_ALIVE||!n->raid_t)continue;
        if(w->tick>=(uint32_t)n->raid_t){
            int first=n->raid_kind==CP_RAID_WAIT;
            n->raider=(int32_t)raid_party(w,n,first?1:2);
            if(first)for(int i=0;i<w->setup.n&&i<32;i++)if(((uint32_t)n->raider&(1u<<i))&&w->wild[i].profile.radius_cm!=CB_SCOUT_RADIUS_CM)n->raider=0; /* FL1 scout radius .42 m */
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
        /* The scout's sortie is over when nobody is left on it, wherever they fell (hostile review 2: killed on its way in, it stayed open for 2400 ticks and the herd
         * waited for it), or when it has lasted longer than any walk there and back. An egg it holds by then is at its mound, as if it had arrived. */
        if((n->raid_kind==CP_RAID_HOME||n->raid_kind==CP_RAID_RETURN)&&(!n->raider||(int)w->tick-(n->raid_t-2400)>=CP_RAID_SORTIE_T)){
            n->raider=0;n->raid_kind=CP_RAID_DONE;
        }
    }
}
