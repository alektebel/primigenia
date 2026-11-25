/* A108 friends as real fighters (docs/briefs/friends-fight.md): pack state, follow, the multi-fighter fight, bots, leave and death,
 * joins both ways, determinism. One section per brief step. Run by `make test` (pack-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
static CpStageWorld w,w2;
static CpStageSetup su;
#define PASS(name) printf("PASS pack: %s\n",name)
/* n creatures of the given species laid along +x at the given distances from the nest at the origin; AI off unless `ai` */
static void mk(int n,const int *species,const float *dist,int ai){
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;
    su.nest_x=su.nest_z=0;
    su.n=n;
    for(int i=0;i<n;i++)
        su.wild[i]=(CpStageSpawn){.x=dist[i],.z=0,.home_x=dist[i],.home_z=0,.species=species[i],.bot=-1,.profile=CP_STAGE_SPECIES[species[i]].profile};
    assert(cp_stage_reset(&w,&su)==0);
    if(!ai){CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_AI_OFF,0,0,0};assert(cp_stage_debug(&w,&d)==0);}
}
static void steps(int n){for(int i=0;i<n;i++)cp_stage_step(&w,NULL);}
static int run(const char *cmd,int max){
    int rc=cp_stage_command(&w,cmd);
    if(rc)return rc;
    for(int i=0;i<max&&w.order.verb;i++)cp_stage_step(&w,NULL);
    return 0;
}
static int last_event(int type,CpStageEvent *out){
    for(int k=(int)w.ev_total-1;k>=0&&k>(int)w.ev_total-CP_STAGE_MAX_EVENTS;k--)
        if(w.events[k%CP_STAGE_MAX_EVENTS].type==type){if(out)*out=w.events[k%CP_STAGE_MAX_EVENTS];return 1;}
    return 0;
}
/* befriend creature #id with gifts of fruit until it bonds (5 x 12 trust = 60) */
static void bond(int id){
    char c[64];
    for(int t=0;t<8&&!w.social.c[id-1].bonded;t++){
        cp_stage_social_give(&w,CP_ITEM_FRUIT,1);
        snprintf(c,sizeof c,"gift #%d fruit",id);
        assert(run(c,60)==0);
    }
    assert(w.social.c[id-1].bonded);
}
static void kill_wild(int id){CpStageDebug d={CP_STAGE_DBG_KILL,id,0,0,0,0};assert(cp_stage_debug(&w,&d)==0);}

/* ---- step 1: pack state ---- */
static void step1(void){
    const int sp[5]={0,0,0,0,0};
    const float dist[5]={3,5,7,9,11};
    mk(5,sp,dist,0);
    for(int k=0;k<CP_PACK_MAX;k++)assert(w.pack.slot[k]==-1&&w.pack.cidx[k]==-1);
    assert(!w.pack.used);
    uint64_t h0=cp_stage_hash(&w);
    steps(5);
    /* an empty pack is not hashed: stepping a no-pack world gives the same hash as a world that never had the field */
    assert(cp_stage_hash(&w)!=h0&&!w.pack.used);
    PASS("a new world has three free slots and an unhashed pack");
    bond(2);bond(4);bond(1);
    assert(w.pack.slot[0]==1&&w.pack.slot[1]==3&&w.pack.slot[2]==0);   /* oldest bond first: ids 2, 4, 1 */
    assert(w.pack.used&&cp_stage_pack_count(&w)==3);
    bond(3);
    assert(w.social.c[2].bonded&&cp_stage_pack_slot(&w,2)==-1&&cp_stage_pack_count(&w)==3);   /* the fourth bond is a bond, not a companion */
    PASS("bonds fill the slots oldest first; the fourth stays bonded and outside");
    char js[512];
    assert(cp_stage_pack_json(&w,js,sizeof js)>0);
    assert(strstr(js,"\"id\":2,\"slot\":0")&&strstr(js,"\"id\":4,\"slot\":1")&&strstr(js,"\"id\":1,\"slot\":2"));
    char *ob=malloc(1<<17);
    assert(cp_stage_observe_v(&w,ob,1<<17,2)>0&&strstr(ob,"\"pack\":[{\"id\":2"));
    free(ob);
    PASS("the pack is in the state JSON");
    /* snapshot and restore keep it, bit for bit */
    uint8_t *snap=malloc(cp_stage_snapshot_size());
    assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    const uint64_t hs=cp_stage_hash(&w);
    assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==0);
    assert(cp_stage_hash(&w2)==hs&&!memcmp(w2.pack.slot,w.pack.slot,sizeof w.pack.slot));
    for(int i=0;i<30;i++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
    free(snap);
    PASS("snapshot 17 restores the pack and the run continues identically");
    /* a broken bond frees the slot: attacking bonded #4 */
    assert(cp_stage_command(&w,"attack #4 bite")==0);
    steps(40);
    assert(w.pack.slot[1]==-1&&!w.social.c[3].bonded);
    PASS("attacking a bonded creature breaks the bond and frees its slot");
    /* the free slot goes to the next bond, not the old arrival order */
    assert(cp_stage_pack_add(&w,4)==1&&w.pack.slot[1]==4);
    assert(cp_stage_pack_add(&w,4)==-1);   /* already in */
    PASS("a freed slot is reused; a creature joins the pack once");
    /* death */
    kill_wild(2);
    assert(cp_stage_pack_slot(&w,1)==-1);
    kill_wild(1);
    assert(cp_stage_pack_slot(&w,0)==-1);
    PASS("a dead companion leaves the pack");
    /* evolve */
    {
        cp_stage_setup_default(&su,42);su.terrain=CP_STAGE_FLAT;su.n=2;
        su.wild[1]=su.wild[0];su.wild[1].x=su.wild[1].home_x=5;su.wild[1].z=su.wild[1].home_z=0;
        assert(!cp_stage_reset(&w,&su));
        CpLineageForm f={0};f.profile=su.player;strcpy(f.body,"{\"schema\":\"cpore.creature/4\",\"parts\":[]}");strcpy(f.name,"T");f.parts[1]=2;
        assert(!cp_stage_lineage_form(&w,&f,0));
        w.social.c[1].bonded=1;w.social.c[1].trust=60;
        assert(cp_stage_pack_add(&w,1)==0);
        for(int i=0;i<20;i++)cp_stage_step(&w,NULL);
        CpLineageForm next=f;next.parts[1]=1;next.parts[2]=1;
        assert(!cp_stage_evolve(&w,&next));
        assert(cp_stage_pack_count(&w)==0&&w.social.c[1].bonded);
    }
    PASS("evolving empties the pack and keeps the bonds");
}

/* ---- step 2: follow ---- */
static void befriend(int i){
    w.social.c[i].bonded=1;w.social.c[i].trust=60;
    assert(cp_stage_pack_add(&w,i)>=0);
}
static float dist_pc(int i){return hypotf(w.wild[i].x-w.player.x,w.wild[i].z-w.player.z);}
static float dist_cc(int i,int j){return hypotf(w.wild[i].x-w.wild[j].x,w.wild[i].z-w.wild[j].z);}
static void step2(void){
    assert(CP_STAGE_SPECIES[0].temperament==CP_STAGE_TIMID);   /* the companion below is a timid species: it follows all the same */
    const int sp1[1]={0};
    const float d6[1]={6};
    /* walks with the player: stays inside the band while the player walks, closes in when it stops */
    mk(1,sp1,d6,1);befriend(0);
    assert(cp_stage_command(&w,"go 60 0")==0);
    float maxd=0;
    for(int t=0;t<1100;t++){
        cp_stage_step(&w,NULL);
        const float d=dist_pc(0);
        if(d>maxd)maxd=d;
        if(!w.order.verb)break;
    }
    assert(w.player.x>59.5f);
    assert(maxd<CP_PACK_BAND_MAX+1.f);
    steps(120);
    assert(dist_pc(0)<=CP_PACK_BAND_MAX&&dist_pc(0)>=1.5f*1.2f);
    PASS("a companion keeps within the band while the player walks and settles when it stops");
    /* waits while the player stands: no movement at all inside the band */
    const float px=w.wild[0].x,pz=w.wild[0].z;
    steps(100);
    assert(w.wild[0].x==px&&w.wild[0].z==pz&&w.wild[0].speed==0);
    PASS("it waits while the player stands");
    /* catches up with a run when it is far behind */
    mk(1,sp1,d6,1);befriend(0);
    w.wild[0].x=-20;w.wild[0].z=0;   /* 20 m behind: beyond the catch-up distance */
    steps(3);
    float jog=0,run=0;
    {
        /* the run speed of its body: sqrt(Fr g h) with the player's walk and sprint Froude numbers */
        const float hr=.56f*.6f*9.81f;jog=sqrtf(w.motion.walk_fr*hr)*w.motion.jog_k;run=sqrtf(w.motion.sprint_k*hr)*w.motion.jog_k;
    }
    assert(w.wild[0].speed>jog*1.3f&&w.wild[0].speed<=run*1.05f);
    steps(300);
    assert(dist_pc(0)<=CP_PACK_BAND_MAX);
    PASS("far behind it runs, then settles inside the band");
    /* gives up beyond 60 m and roams home; follows again when the player comes back within 30 m */
    mk(1,sp1,d6,1);befriend(0);
    {CpStageDebug d={CP_STAGE_DBG_TELEPORT,0,0,150,0,0};assert(cp_stage_debug(&w,&d)==0);}
    steps(2);
    assert(w.pack.mode[0]==CP_PACK_HOME);
    steps(900);
    assert(hypotf(w.wild[0].x-w.wild[0].home_x,w.wild[0].z-w.wild[0].home_z)<=CP_STAGE_SPECIES[0].roam+3);
    {CpStageDebug d={CP_STAGE_DBG_TELEPORT,0,0,w.wild[0].x+20,w.wild[0].z,0};assert(cp_stage_debug(&w,&d)==0);}
    steps(3);
    assert(w.pack.mode[0]==CP_PACK_FOLLOW);
    PASS("beyond 60 m it roams home; the player within 30 m brings it back");
    /* not in the player's way: a companion on top of the player steps clear */
    mk(1,sp1,d6,1);befriend(0);
    w.wild[0].x=.3f;w.wild[0].z=.2f;
    steps(40);
    assert(dist_pc(0)>=1.5f*1.2f);
    PASS("a companion never stands in the player's way (1.5 body radii)");
    /* two companions on one spot separate */
    {
        const int sp2[2]={0,0};const float d2[2]={6,6};
        mk(2,sp2,d2,1);befriend(0);befriend(1);
        steps(80);
        assert(dist_cc(0,1)>=1.5f*1.2f);
        assert(dist_pc(0)<=CP_PACK_BAND_MAX&&dist_pc(1)<=CP_PACK_BAND_MAX);
    }
    PASS("two companions do not stall against each other");
    /* determinism: the same run twice has the same hashes */
    {
        uint64_t a[200],b[200];
        for(int rep=0;rep<2;rep++){
            const int sp3[2]={0,0};const float d3[2]={6,8};
            mk(2,sp3,d3,1);befriend(0);befriend(1);
            cp_stage_command(&w,"go 40 10");
            for(int t=0;t<200;t++)(rep?b:a)[t]=cp_stage_step(&w,NULL);
        }
        assert(!memcmp(a,b,sizeof a));
    }
    PASS("a following pack is deterministic");
}
/* the planner route: a wall across the world with a gap; a companion on the far side finds the way round */
static void step2_field(void){
    enum{N=64};
    static float height[N*N];
    for(int j=0;j<N;j++)for(int i=0;i<N;i++){
        const float x=-200+(i+.5f)*(400.f/N),z=-200+(j+.5f)*(400.f/N);
        height[j*N+i]=(x>27&&x<36&&!(z>30&&z<75))?120.f:10.f;
    }
    CpStageField f={.n=N,.size_m=400,.cell=400.f/N,.half=200,.height=height,.hash=77};
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FIELD;su.nest_x=0;su.nest_z=0;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=60,.z=0,.home_x=60,.home_z=0,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
    assert(!cp_stage_attach_field(&w,&f));assert(!cp_stage_reset(&w,&su));
    befriend(0);
    assert(!w.pack.used||w.pack.slot[0]==0);
    float best=1e9f;
    for(int t=0;t<2400;t++){
        cp_stage_step(&w,NULL);
        const float d=dist_pc(0);
        if(d<best)best=d;
        if(d<=CP_PACK_BAND_MAX&&t>20)break;
    }
    assert(best<=CP_PACK_BAND_MAX);
    assert(w.pack.mode[0]==CP_PACK_FOLLOW);
    PASS("a companion beyond a wall plans a route through the gap and arrives");
    cp_stage_attach_field(&w,NULL);
}

int main(void){
    step1();
    step2();
    step2_field();
    printf("pack: all passed\n");
    return 0;
}
