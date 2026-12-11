/* CR-1 multi-fighter fight: the roster state, its hash and JSON (docs/plans/combat-roles.md 1). The rules that need the stage's private walkers
 * and bots (join, target choice, leave, rout, lock switch) live in stage_world.c next to the A108 pack code. */
#include "cpore/world.h"
#include <stdio.h>
#include <string.h>

static void hu(uint64_t *h,uint32_t v){for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}}
static void hf(uint64_t *h,float v){uint32_t b=0;if(v!=0.f)memcpy(&b,&v,4);hu(h,b);}

void cp_stage_fight_reset(CpStageWorld *w){
    CpStageFight *f=&w->fight;
    memset(f,0,sizeof *f);
    for(int k=0;k<CP_FIGHT_FOES;k++){f->foe[k]=-1;f->fci[k]=-1;f->tgt[k]=0;}
    for(int k=0;k<CP_PACK_MAX;k++)f->ftgt[k]=1;
    f->leader=-1;
}
int cp_stage_foe_slot(const CpStageWorld *w,int wild){
    if(!w->fight.used||wild<0)return -1;
    for(int k=0;k<CP_FIGHT_FOES;k++)if(w->fight.foe[k]==wild&&w->fight.mode[k]!=CP_FOE_FREE)return k;
    return -1;
}
int cp_stage_foe_fighting(const CpStageWorld *w,int wild){
    const int k=cp_stage_foe_slot(w,wild);
    return k>=0&&w->fight.mode[k]==CP_FOE_FIGHTING;
}
/* The group a wild creature fights with: the setup's own tag, else its raider or grazer nest (100 + nest index), else 0. */
int cp_stage_group(const CpStageWorld *w,int i){
    if(i<0||i>=w->setup.n)return 0;
    if(w->setup.group[i])return w->setup.group[i];
    if(i<32)for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind!=CP_NEST_HOME&&(w->nests.nest[k].members>>i&1u))return 100+k;
    return 0;
}
uint64_t cp_stage_fight_hash(const CpStageWorld *w){
    const CpStageFight *f=&w->fight;
    uint64_t h=14695981039346656037ULL;
    hu(&h,0x464f4531u);
    hu(&h,f->queue);hu(&h,f->gone);hu(&h,(uint32_t)f->leader);hu(&h,(uint32_t)f->group);hu(&h,(uint32_t)f->group_n);hu(&h,(uint32_t)f->lost);
    hu(&h,(uint32_t)f->routed);hu(&h,(uint32_t)f->no_kill);hu(&h,(uint32_t)f->joined);
    for(int k=0;k<CP_PACK_MAX;k++)hu(&h,(uint32_t)f->ftgt[k]);
    for(int k=0;k<CP_FIGHT_FOES;k++){
        hu(&h,(uint32_t)f->foe[k]);
        if(f->foe[k]<0)continue;
        hu(&h,(uint32_t)f->mode[k]);hu(&h,(uint32_t)f->fci[k]);hu(&h,(uint32_t)f->tgt[k]);
        if(k==0)continue;
        for(int i=0;i<CB_MAX_CREATURES;i++)hf(&h,f->threat[k][i]);
        const CpStageBot *b=&f->bot[k];
        for(int i=0;i<4;i++)hu(&h,b->rng.s[i]);
        hu(&h,(uint32_t)b->kind);hu(&h,(uint32_t)b->spam_move);hu(&h,(uint32_t)b->delay);hu(&h,(uint32_t)b->reaction);hu(&h,(uint32_t)b->ranged_commit);hu(&h,(uint32_t)b->timer);
        hu(&h,(uint32_t)b->sidestep_first);hu(&h,(uint32_t)b->stalk_t);hu(&h,(uint32_t)b->stalk_sw);hu(&h,(uint32_t)b->stalk_dir);hu(&h,(uint32_t)b->fo_atk);hu(&h,(uint32_t)b->side_st);hu(&h,(uint32_t)b->side_t);hu(&h,(uint32_t)b->patience_lo);hu(&h,(uint32_t)b->patience_n);
    }
    return h;
}
/* "[{id,mode,hp,aim}]" of the roster, then the queue: a viewer shows the foes and the ring from this. `aim` is the world id a foe's current wind-up is for, else -1. */
int cp_stage_fight_json(const CpStageWorld *w,char *out,size_t cap){
    size_t n=0;
#define PK(...) do{int r=snprintf(out+n,n<cap?cap-n:0,__VA_ARGS__);if(r<0||(size_t)r>=cap-n)return -1;n+=(size_t)r;}while(0)
    if(!cap)return -1;
    const CpStageFight *f=&w->fight;
    PK("{\"foes\":[");
    int first=1;
    for(int k=0;k<CP_FIGHT_FOES;k++){
        if(f->foe[k]<0||f->mode[k]==CP_FOE_FREE)continue;
        const int ci=f->fci[k];
        int aim=-1,wind=0;
        if(ci>=0&&ci<w->combat.n){
            const CpCombatCreature *c=&w->combat.c[ci];
            wind=c->alive&&(c->phase==CB_PH_WINDUP);
            if(c->alive&&(c->phase==CB_PH_WINDUP||c->phase==CB_PH_ACTIVE)&&c->move>=0&&!(CP_COMBAT_MOVES[c->move].flags&(CB_F_SELF|CB_F_GUARD))&&c->verb_target>=0)aim=cp_stage_fighter_id(w,c->verb_target);
        }
        PK("%s{\"id\":%d,\"mode\":\"%s\",\"locked\":%s,\"hp\":%.3f,\"aim\":%d,\"windup\":%s}",first?"":",",f->foe[k]+1,f->mode[k]==CP_FOE_FIGHTING?"fight":"join",k==0?"true":"false",w->wild[f->foe[k]].hp,aim,wind?"true":"false");
        first=0;
    }
    PK("],\"queue\":[");
    first=1;
    for(int i=0;i<32;i++)if(f->queue>>i&1u){PK("%s%d",first?"":",",i+1);first=0;}
    PK("]}");
#undef PK
    return (int)n;
}
/* A232 pointer mode state (snapshot 25): hashed only while setup.pointer is set (the caller checks), so every other world hashes as before. */
uint64_t cp_stage_pointer_hash(const CpStageWorld *w){
    const CpStagePointer *p=&w->pt;
    uint64_t h=14695981039346656037ULL;
    hu(&h,0x50545231u);
    hu(&h,(uint32_t)p->repeat);hu(&h,(uint32_t)p->target);hu(&h,(uint32_t)p->bite_cd);hu(&h,(uint32_t)p->heavy);hu(&h,(uint32_t)p->moving);
    hu(&h,(uint32_t)p->dash_charges);hu(&h,(uint32_t)p->dash_refill);hu(&h,(uint32_t)p->dash_invuln);hu(&h,(uint32_t)p->dash_state);
    for(int i=0;i<CP_STAGE_MAX_WILD;i++){
        hu(&h,(uint32_t)(uint16_t)p->chase_t[i]);hu(&h,(uint32_t)(uint16_t)p->giveup_t[i]);hu(&h,(uint32_t)(uint16_t)p->open_t[i]);hu(&h,(uint32_t)(uint16_t)p->repo_t[i]);hu(&h,p->wedge[i]);
    }
    for(int k=0;k<CP_PACK_MAX;k++)hu(&h,(uint32_t)p->friend_rest[k]);
    return h;
}
