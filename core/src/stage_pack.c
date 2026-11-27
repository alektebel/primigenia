/* A108 pack: bonded companions that follow the player and fight beside it (docs/briefs/friends-fight.md).
 * This file owns the state (slots, hash, JSON). Movement and the fight itself need the stage's private walkers and live in stage_world.c. */
#include "cpore/world.h"
#include <stdio.h>
#include <string.h>

static void hu(uint64_t *h,uint32_t v){for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}}
static void hf(uint64_t *h,float v){uint32_t b=0;if(v!=0.f)memcpy(&b,&v,4);hu(h,b);}

void cp_stage_pack_reset(CpStageWorld *w){
    CpStagePack *p=&w->pack;
    memset(p,0,sizeof *p);
    for(int k=0;k<CP_PACK_MAX;k++){p->slot[k]=-1;p->cidx[k]=-1;}
    p->exempt_species=-1;
}
int cp_stage_pack_slot(const CpStageWorld *w,int index){
    if(index<0)return -1;
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.slot[k]==index)return k;
    return -1;
}
int cp_stage_pack_count(const CpStageWorld *w){
    int n=0;
    for(int k=0;k<CP_PACK_MAX;k++)n+=w->pack.slot[k]>=0;
    return n;
}
int cp_stage_pack_fighting(const CpStageWorld *w,int index){
    const int k=cp_stage_pack_slot(w,index);
    return k>=0&&w->pack.mode[k]==CP_PACK_FIGHT;
}
int cp_stage_pack_add(CpStageWorld *w,int index){
    if(!w||index<0||index>=w->setup.n||w->wild[index].dead||w->wild[index].hp<=0)return -1;
    if(cp_stage_pack_slot(w,index)>=0)return -1;
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.slot[k]<0){
        CpStagePack *p=&w->pack;
        p->used=1;
        p->slot[k]=index;
        p->mode[k]=CP_PACK_FOLLOW;
        p->timer[k]=0;
        p->cidx[k]=-1;
        p->path_n[k]=p->path_i[k]=0;
        p->goal[k][0]=p->goal[k][1]=0;
        memset(p->path[k],0,sizeof p->path[k]);
        memset(&p->bot[k],0,sizeof p->bot[k]);
        return k;
    }
    return -1;
}
void cp_stage_pack_remove(CpStageWorld *w,int index){
    const int k=cp_stage_pack_slot(w,index);
    if(k<0)return;
    CpStagePack *p=&w->pack;
    p->slot[k]=-1;
    p->mode[k]=CP_PACK_FOLLOW;
    p->timer[k]=0;
    p->cidx[k]=-1;
    p->path_n[k]=p->path_i[k]=0;
    memset(p->path[k],0,sizeof p->path[k]);
    p->goal[k][0]=p->goal[k][1]=0;
    memset(&p->bot[k],0,sizeof p->bot[k]);
}
void cp_stage_pack_clear(CpStageWorld *w){
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.slot[k]>=0)cp_stage_pack_remove(w,w->pack.slot[k]);
}
uint64_t cp_stage_pack_hash(const CpStageWorld *w){
    const CpStagePack *p=&w->pack;
    uint64_t h=14695981039346656037ULL;
    hu(&h,0x5041434bu);
    hu(&h,(uint32_t)p->left_mask);hu(&h,(uint32_t)p->exempt_all);hu(&h,(uint32_t)p->exempt_species);hu(&h,(uint32_t)p->foe);
    for(int i=0;i<CB_MAX_CREATURES;i++)hf(&h,p->threat[i]);
    for(int k=0;k<CP_PACK_MAX;k++){
        hu(&h,(uint32_t)p->slot[k]);
        if(p->slot[k]<0)continue;
        hu(&h,(uint32_t)p->mode[k]);hu(&h,(uint32_t)p->timer[k]);hu(&h,(uint32_t)p->cidx[k]);
        hu(&h,(uint32_t)p->path_n[k]);hu(&h,(uint32_t)p->path_i[k]);hf(&h,p->goal[k][0]);hf(&h,p->goal[k][1]);
        for(int i=0;i<p->path_n[k]&&i<CP_PACK_PATH;i++){hf(&h,p->path[k][i][0]);hf(&h,p->path[k][i][1]);}
        const CpStageBot *b=&p->bot[k];
        for(int i=0;i<4;i++)hu(&h,b->rng.s[i]);
        hu(&h,(uint32_t)b->kind);hu(&h,(uint32_t)b->spam_move);hu(&h,(uint32_t)b->delay);hu(&h,(uint32_t)b->reaction);hu(&h,(uint32_t)b->ranged_commit);hu(&h,(uint32_t)b->timer);
        hu(&h,(uint32_t)b->sidestep_first);hu(&h,(uint32_t)b->stalk_t);hu(&h,(uint32_t)b->stalk_sw);hu(&h,(uint32_t)b->stalk_dir);hu(&h,(uint32_t)b->fo_atk);hu(&h,(uint32_t)b->side_st);hu(&h,(uint32_t)b->side_t);hu(&h,(uint32_t)b->patience_lo);hu(&h,(uint32_t)b->patience_n);
    }
    return h;
}
static const char *const MODE[]={"follow","home","join","fight","retreat"};
int cp_stage_pack_json(const CpStageWorld *w,char *out,size_t cap){
    size_t n=0;
    int first=1;
#define PK(...) do{int r=snprintf(out+n,n<cap?cap-n:0,__VA_ARGS__);if(r<0||(size_t)r>=cap-n)return -1;n+=(size_t)r;}while(0)
    if(!cap)return -1;
    PK("[");
    for(int k=0;k<CP_PACK_MAX;k++){
        const int i=w->pack.slot[k];
        if(i<0)continue;
        PK("%s{\"id\":%d,\"slot\":%d,\"mode\":\"%s\",\"hp\":%.3f}",first?"":",",i+1,k,MODE[w->pack.mode[k]],w->wild[i].hp);
        first=0;
    }
    PK("]");
#undef PK
    return (int)n;
}
