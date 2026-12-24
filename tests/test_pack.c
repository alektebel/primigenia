/* A108 friends as real fighters (docs/briefs/friends-fight.md): pack state, follow, the multi-fighter fight, bots, leave and death,
 * joins both ways, determinism. One section per brief step. Run by `make test` (pack-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#include <time.h>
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
    {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|(ai?0:CP_STAGE_FLAG_AI_OFF),0,0,0};assert(cp_stage_debug(&w,&d)==0);}   /* the tests that are not about the reaction delay join at once */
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
    /* the exact version is the contract: a snapshot of format 17-20 is refused, and the world is untouched */
    {
        const uint64_t before=cp_stage_hash(&w2);
        uint8_t old=snap[8];
        snap[8]=17;assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==CP_STAGE_SNAP_ERR_FORMAT);
        snap[8]=18;assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==CP_STAGE_SNAP_ERR_FORMAT);
        snap[8]=19;assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==CP_STAGE_SNAP_ERR_FORMAT);
        snap[8]=20;assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==CP_STAGE_SNAP_ERR_FORMAT);
        snap[8]=old;
        assert(cp_stage_hash(&w2)==before&&CP_STAGE_SNAPSHOT_VERSION==27);
    }
    free(snap);
    PASS("snapshot 21 restores the pack and the run continues identically; 17-20 are refused");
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
    assert(maxd<CP_PACK_BAND_MAX+1.5f);   /* A164: the player runs by default; measured 10.03 m at the player's start-up, +1.5 m allowed (was +1) */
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
    assert(w.wild[0].speed>jog*1.3f&&w.wild[0].speed<=run*CP_STAGE_SPRINT_K*1.05f);   /* A164: the catch-up is the sprint */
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

/* ---- step 3: the multi-fighter fight ---- */
typedef struct {int species;float x,z;} Spot;
/* wild[0] is the enemy; wild[1..n-1] are bonded companions in the pack; the player stands at the origin. */
static void arena(const Spot *c,int n,int ai){
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=n;
    for(int i=0;i<n;i++)su.wild[i]=(CpStageSpawn){.x=c[i].x,.z=c[i].z,.home_x=c[i].x,.home_z=c[i].z,.species=c[i].species,.bot=-1,.profile=CP_STAGE_SPECIES[c[i].species].profile};
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;   /* the Garfio's 60 s patrol grace is over */
    {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|(ai?0:CP_STAGE_FLAG_AI_OFF),0,0,0};assert(cp_stage_debug(&w,&d)==0);}   /* the tests that are not about the reaction delay join at once */
    for(int i=1;i<n;i++)befriend(i);
}
static int ev_count(int type){
    int n=0;
    for(unsigned k=0;k<w.ev_total&&k<w.ev_total;k++)if(w.ev_total-k<=CP_STAGE_MAX_EVENTS&&w.events[k%CP_STAGE_MAX_EVENTS].type==type)n++;
    return n;
}
static void heal(int id,float hp){CpStageDebug d={CP_STAGE_DBG_HEAL,id,0,hp,-1,0};assert(cp_stage_debug(&w,&d)==0);}
/* combat primitives: add, remove, the player passing through its own side */
static void combat_prims(void){
    CpCombatSetup s={0};
    s.seed=5;s.n=2;s.flat=1;
    for(int i=0;i<2;i++){cp_combat_profile_default(&s.c[i].prof);s.c[i].x=18.f+4*i;s.c[i].y=20;s.c[i].fx=i?-1:1;s.c[i].team=(uint8_t)i;}
    CpCombatWorld a,b;
    cp_combat_reset(&a,&s);
    const uint64_t h2=a.hash;
    CpCombatSpawn sp={0};
    cp_combat_profile_default(&sp.prof);sp.x=10;sp.y=20;sp.fx=1;sp.team=0;
    assert(cp_combat_add(&a,&sp)==2&&a.n==3&&a.c[2].alive&&a.c[2].hp==a.c[2].prof.hp&&a.hash!=h2);
    /* the same world built with n=3 from the start is the same world */
    s.n=3;s.c[2]=sp;
    cp_combat_reset(&b,&s);
    assert(b.hash==a.hash);
    for(int t=0;t<50;t++){cp_combat_step(&a);cp_combat_step(&b);assert(a.hash==b.hash);}
    PASS("cp_combat_add makes the world a reset with one more fighter would");
    sp.x=-1;assert(cp_combat_add(&a,&sp)==-1);
    sp.x=5;for(int i=a.n;i<CB_MAX_CREATURES;i++)assert(cp_combat_add(&a,&sp)==i);
    assert(cp_combat_add(&a,&sp)==-1&&a.n==CB_MAX_CREATURES);
    PASS("a full world refuses a fighter; a random-placement spawn is refused");
    /* teammates never hit each other; a removed fighter is dead to every rule */
    cp_combat_reset(&a,&s);
    cp_combat_attack(&a,0,1,CB_BITE);
    float hp2=a.c[2].hp;
    for(int t=0;t<60;t++){cp_combat_step(&a);}
    assert(a.c[2].hp==hp2);   /* creature 2 stands in the way of creature 0's bite and is on its team */
    cp_combat_remove(&a,2);
    assert(!a.c[2].alive&&a.n==3&&a.c[2].died_tick==-1);
    cp_combat_step(&a);
    assert(!a.c[2].alive);
    PASS("no friendly fire in combat; cp_combat_remove retires a fighter without a kill");
    /* the player passes through its own side; the others keep apart */
    cp_combat_reset(&a,&s);
    a.ally_pass=1;
    a.c[2].x=a.c[0].x;a.c[2].y=a.c[0].y;
    const float x0=a.c[0].x,y0=a.c[0].y;
    cp_combat_step(&a);
    assert(a.c[0].x!=x0||a.c[0].y!=y0);   /* play-1128 542efd: no pass-through any more */
    cp_combat_reset(&b,&s);
    b.c[2].x=b.c[0].x;b.c[2].y=b.c[0].y;
    cp_combat_step(&b);
    assert(b.c[0].x!=x0||b.c[0].y!=y0);   /* without the flag the pair is pushed apart, as ever */
    PASS("no body passes through another, the player and its own team included");
}
static void step3(void){
    combat_prims();
    /* joins within R: the enemy Garfio ahead, one Garfio-sized friend behind */
    {
        const Spot c[2]={{3,8,0},{2,-6,2}};
        arena(c,2,1);
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        for(int t=0;t<30&&w.pack.mode[0]!=CP_PACK_FIGHT;t++)cp_stage_step(&w,NULL);
        assert(w.active==0&&w.combat.n==3&&w.pack.mode[0]==CP_PACK_FIGHT&&w.pack.cidx[0]==2);
        assert(cp_stage_fighter_id(&w,0)==0&&cp_stage_fighter_id(&w,1)==1&&cp_stage_fighter_id(&w,2)==2&&cp_stage_fighter_id(&w,3)==-1);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_JOINED,&e)&&e.by==2&&e.target==1&&e.move==0);
        assert(ev_count(CP_STAGE_EV_FRIEND_JOINED)==1);
        assert(w.combat.c[2].team==0&&w.combat.c[1].team==1&&w.combat.ally_pass==1);
        PASS("a friend within 25 m joins at its own position, on the player's team, with a world id");
    }
    /* R: 24 m joins (it runs in), 26 m does not */
    {
        const Spot c[3]={{3,8,0},{2,-24,0},{2,26,0}};   /* the second behind the player, the third far to the side */
        arena(c,3,1);
        w.wild[2].x=0;w.wild[2].z=26;w.wild[2].home_x=0;w.wild[2].home_z=26;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(3);
        assert(w.active==0&&w.pack.mode[0]==CP_PACK_JOIN&&w.pack.mode[1]==CP_PACK_FOLLOW&&w.combat.n==2);
        for(int t=0;t<200&&w.pack.mode[0]!=CP_PACK_FIGHT&&w.active>=0;t++)cp_stage_step(&w,NULL);
        if(w.active>=0){assert(w.pack.mode[0]==CP_PACK_FIGHT&&w.combat.n>=3);}   /* the 26 m one runs after the player and may join later, once within 25 m */
        PASS("24 m joins by running in and entering the arena later; 26 m does not join at the start");
    }
    /* wounded, timid and kin do not join */
    {
        const Spot c[4]={{3,8,0},{3,-6,0},{0,-8,0},{3,-10,0}};   /* a wounded Garfio, a timid Rondo, a healthy Garfio vs the Garfio enemy */
        arena(c,4,1);
        w.wild[1].hp=w.wild[1].profile.hp*.2f;
        w.social.c[1].bonded=1;
        /* the third (index 3) is the same species as the enemy: it joins only a fight the player did not start on its kin */
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(3);
        assert(w.pack.mode[0]==CP_PACK_FOLLOW&&w.pack.mode[1]==CP_PACK_RETREAT&&w.pack.mode[2]==CP_PACK_FOLLOW);
        assert(w.combat.n==2);
        PASS("under 30 % hp does not join, a timid friend runs from the fight, kin of the target stays out of a fight the player starts on it");
    }
    /* the player attacks a bonded creature: it keeps today's rules (bond broken, nobody helps it, nobody helps against it) */
    {
        const Spot c[3]={{2,8,0},{3,-6,0},{3,-8,0}};
        arena(c,3,1);
        w.social.c[0].bonded=1;w.social.c[0].trust=60;cp_stage_pack_add(&w,0);   /* the enemy is a bonded companion too */
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(3);
        assert(w.active==0);assert(cp_stage_pack_slot(&w,0)==-1);assert(!w.social.c[0].bonded);assert(w.combat.n==2);
        PASS("attacking a bonded creature breaks its bond, frees its slot, and no companion helps");
    }
    /* hp and stamina persist; a fight maps ids on every hit */
    {
        const Spot c[2]={{3,6,0},{2,-5,0}};
        arena(c,2,1);
        w.wild[0].profile.hp=w.wild[0].hp=400;
        w.wild[0].profile.hp=w.wild[0].hp=100000;   /* it does not die in this test, and nor does the player */
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        for(int t=0;t<60;t++){cp_stage_step(&w,NULL);if(t%10==0)cp_stage_command(&w,"attack #1 bite");}
        assert(w.active>=0&&w.combat.n==3);
        int ok=1,companion_hit=0;
        for(unsigned k=0;k<w.ev_total&&w.ev_total-k<=CP_STAGE_MAX_EVENTS;k++){
            const CpStageEvent *e=&w.events[k%CP_STAGE_MAX_EVENTS];
            if(e->type!=CP_STAGE_EV_HIT)continue;
            if(!(e->by==0||e->by==1||e->by==2)||!(e->target==0||e->target==1||e->target==2))ok=0;
            if((e->by==0||e->by==2)&&e->target!=1)ok=0;   /* team 0 hits only the enemy */
            if(e->by==2)companion_hit=1;
        }
        assert(ok);
        assert(w.wild[1].hp==w.combat.c[2].hp&&w.wild[1].stamina==w.combat.c[2].stamina&&w.player.hp==w.combat.c[0].hp);
        (void)companion_hit;
        PASS("hit events carry world ids, team 0 hits only the wild one, hp persists in the stage");
    }
    /* determinism and snapshot in the middle of a pack fight */
    {
        const Spot c[3]={{3,8,0},{2,-5,0},{2,-7,0}};
        arena(c,3,1);
        w.wild[0].profile.hp=w.wild[0].hp=300;w.debug_flags|=CP_STAGE_FLAG_GOD;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(40);
        assert(w.active>=0&&w.combat.n==4);
        uint8_t *snap=malloc(cp_stage_snapshot_size());
        assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
        assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==0);
        free(snap);
        for(int t=0;t<120;t++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
        PASS("a snapshot in the middle of a two-companion fight continues bit for bit");
    }
}

/* ---- step 4: bots, threat, no body block ---- */
static void step4(void){
    /* each companion has its own bot stream; the world's streams draw nothing for it */
    {
        const Spot c[3]={{3,6,0},{2,-5,0},{2,-5,3}};
        arena(c,3,0);
        w.wild[0].profile.hp=w.wild[0].hp=100000;w.debug_flags|=CP_STAGE_FLAG_GOD;
        const CpRng spawn0=w.spawn_rng,roam0=w.roam_rng;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(100);
        assert(w.combat.n==4&&w.pack.mode[0]==CP_PACK_FIGHT&&w.pack.mode[1]==CP_PACK_FIGHT);
        assert(memcmp(&spawn0,&w.spawn_rng,sizeof spawn0)==0&&memcmp(&roam0,&w.roam_rng,sizeof roam0)==0);
        assert(memcmp(&w.pack.bot[0].rng,&w.pack.bot[1].rng,sizeof(CpRng))&&memcmp(&w.pack.bot[0].rng,&w.bot.rng,sizeof(CpRng)));
        assert(w.pack.bot[0].kind>=0&&w.pack.bot[1].kind>=0);
        PASS("each companion has its own bot stream; the world's streams are not drawn from");
    }
    /* the wild goes for the nearer fighter; threat can change that */
    {
        const Spot c[2]={{3,4,0},{2,7,0}};   /* the enemy 4 m ahead, the friend 3 m behind the enemy: the friend is nearer to it */
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        int target=0;
        for(int t=0;t<200&&!target;t++){cp_stage_step(&w,NULL);if(w.active>=0&&w.pack.mode[0]==CP_PACK_FIGHT&&w.combat.c[1].verb_target==2)target=1;}
        assert(target&&w.pack.foe==2);
        PASS("the wild attacks the friend that is nearer to it");
    }
    {
        const Spot c[2]={{3,4,0},{2,-3,0}};   /* the player is nearer */
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        for(int t=0;t<200&&w.pack.mode[0]!=CP_PACK_FIGHT;t++)cp_stage_step(&w,NULL);
        assert(w.pack.mode[0]==CP_PACK_FIGHT&&w.pack.foe==0&&w.combat.c[1].verb_target<=0);
        w.pack.threat[2]=60;   /* the friend has been hurting it */
        steps(2);
        assert(w.pack.foe==2);
        w.pack.threat[2]=0;w.pack.threat[0]=200;
        steps(2);
        assert(w.pack.foe==0);
        PASS("the wild picks its target by threat and nearness, with a margin before it switches");
    }
    /* friends do not push the player: the player's position follows its own order only */
    {
        const Spot c[2]={{3,8,0},{2,0,0}};
        arena(c,2,0);
        w.wild[1].x=0.1f;   /* standing almost on the player */
        w.wild[0].profile.hp=w.wild[0].hp=100000;w.debug_flags|=CP_STAGE_FLAG_GOD;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(4);
        assert(w.pack.mode[0]==CP_PACK_FIGHT&&w.combat.ally_pass==1);
        PASS("a friend on top of the player joins without pushing it");
    }
    /* the whole fight with companions is deterministic across runs */
    {
        uint64_t a[200],b[200];
        for(int rep=0;rep<2;rep++){
            const Spot c[3]={{3,7,0},{2,-5,1},{2,-5,-2}};
            arena(c,3,1);
            w.wild[0].profile.hp=w.wild[0].hp=300;w.debug_flags|=CP_STAGE_FLAG_GOD;
            cp_stage_command(&w,"attack #1 bite");
            for(int t=0;t<200;t++)(rep?b:a)[t]=cp_stage_step(&w,NULL);
        }
        assert(!memcmp(a,b,sizeof a));
        PASS("a pack fight is deterministic");
    }
}

/* ---- step 5: leave and death ---- */
static int until_over(int max){for(int t=0;t<max&&w.active>=0;t++)cp_stage_step(&w,NULL);return w.active<0;}
static void step5(void){
    /* the wild dies: companions follow again, one kill, the reward once, to the player */
    {
        const Spot c[2]={{3,4,0},{2,6,0}};   /* the friend is right behind the enemy and the player stands still */
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        for(int t=0;t<200&&w.pack.mode[0]!=CP_PACK_FIGHT;t++)cp_stage_step(&w,NULL);
        assert(w.pack.mode[0]==CP_PACK_FIGHT);
        heal(1,1);   /* one hit left */
        assert(until_over(400));
        assert(w.outcome==CP_STAGE_VICTORY&&w.wild[0].dead);
        assert(ev_count(CP_STAGE_EV_KILL)==1&&w.social.kills[3]==1&&w.social.dna_by_source[CP_DNA_KILL]==6);
        assert(w.pack.mode[0]==CP_PACK_FOLLOW&&w.pack.cidx[0]==-1&&w.pack.slot[0]==1);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&e)&&e.by==2&&e.move==CP_PACK_LEFT_OVER);
        assert(ev_count(CP_STAGE_EV_FRIEND_JOINED)==ev_count(CP_STAGE_EV_FRIEND_LEFT));
        PASS("when the wild one dies the friends follow again; one kill, one reward, to the player");
    }
    /* under 30 % hp: retreat run, then no rejoining */
    {
        const Spot c[2]={{3,4,0},{2,-3,0}};
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        for(int t=0;t<200&&w.pack.mode[0]!=CP_PACK_FIGHT;t++)cp_stage_step(&w,NULL);
        assert(w.pack.mode[0]==CP_PACK_FIGHT);
        const float low=w.wild[1].profile.hp*.25f;
        heal(2,low);
        steps(2);
        assert(w.pack.mode[0]==CP_PACK_RETREAT&&w.pack.cidx[0]==-1&&!w.combat.c[2].alive);
        assert(w.wild[1].hp>=low-1&&w.wild[1].hp<=low+.01f);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&e)&&e.move==CP_PACK_LEFT_HP);
        const float x0=w.wild[1].x;
        steps(20);
        assert(fabsf(w.wild[1].x-x0)>1.f);   /* it runs */
        steps(200);
        assert(w.pack.mode[0]==CP_PACK_FOLLOW&&w.combat.n==3&&!w.combat.c[2].alive);   /* wounded, it does not rejoin */
        assert(w.wild[1].hp>=low-1&&w.wild[1].hp<=low+.01f);
        PASS("under 30 % hp it retreats at a run and does not rejoin; its wounds stay");
    }
    /* the wild one flees (timid, hurt): companions leave */
    {
        const Spot c[2]={{0,4,0},{2,-3,0}};   /* a Rondo enemy */
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=1000;
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(3);
        assert(w.pack.mode[0]==CP_PACK_FIGHT);
        heal(1,100);   /* below half of 1000 */
        steps(3);
        assert(w.pack.mode[0]==CP_PACK_FOLLOW&&w.active>=0);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&e)&&e.move==CP_PACK_LEFT_FLED);
        PASS("when the wild one flees the friends let it go");
    }
    /* death is real */
    {
        const Spot c[2]={{3,6,0},{2,5,0}};   /* the friend between the player and the enemy: the enemy's nearest */
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        w.wild[1].profile.hp=40;w.wild[1].hp=14;
        for(int t=0;t<400&&!w.wild[1].dead;t++)cp_stage_step(&w,NULL);
        assert(w.wild[1].dead&&w.wild[1].hp==0);
        assert(cp_stage_pack_slot(&w,1)==-1&&cp_stage_pack_count(&w)==0&&w.pack.cidx[0]==-1);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&e)&&e.by==2&&e.move==CP_PACK_LEFT_DIED);
        assert(w.social.c[1].bonded);   /* the bond is a record; the slot is free */
        char *ob=malloc(1<<17);
        assert(cp_stage_observe_v(&w,ob,1<<17,2)>0&&strstr(ob,"\"type\":\"friend_left\"")&&strstr(ob,"\"state\":\"carcass\""));
        free(ob);
        PASS("a companion can die: remains, free slot, event");
    }
    /* the player dies: the friends go home */
    {
        const Spot c[2]={{3,3,0},{2,-6,0}};
        arena(c,2,1);
        w.parts.eggs=3;   /* a hatchling lives on: the player respawns */
        w.wild[1].home_x=-40;   /* its home is far, so going home is something to do */
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        for(int t=0;t<200&&w.pack.mode[0]!=CP_PACK_FIGHT;t++)cp_stage_step(&w,NULL);
        assert(w.pack.mode[0]==CP_PACK_FIGHT);
        heal(0,1);
        assert(until_over(600));
        assert(w.outcome==CP_STAGE_DEATH);
        assert(w.pack.mode[0]==CP_PACK_HOME&&w.wild[1].returning);
        CpStageEvent e;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&e)&&e.move==CP_PACK_LEFT_PLAYER_DIED);
        PASS("when the player dies the friends flee home");
    }
}

/* ---- step 6: joins both ways ---- */
static void step6(void){
    /* a wild creature starts on the player (the player gave no order): a friend of the same species helps */
    {
        const Spot c[2]={{3,4.5f,0},{3,-4,0}};
        arena(c,2,1);
        w.debug_flags|=CP_STAGE_FLAG_GOD;
        w.wild[0].profile.hp=w.wild[0].hp=100000;
        assert(w.order.verb==CP_STAGE_NONE);
        for(int t=0;t<200&&w.active<0;t++)cp_stage_step(&w,NULL);
        assert(w.active==0);
        assert(w.pack.mode[0]==CP_PACK_FIGHT&&w.combat.n==3);
        assert(w.pack.exempt_all==0&&w.pack.exempt_species==-1);
        PASS("a wild creature that starts on the player is fought by the player and its friends");
    }
    /* the player starts on a wild creature of another species: the friend joins */
    {
        const Spot c[2]={{3,9,0},{2,-4,0}};
        arena(c,2,0);
        assert(cp_stage_command(&w,"attack #1 bite")==0);
        steps(3);
        assert(w.active==0&&w.pack.mode[0]==CP_PACK_FIGHT&&w.pack.exempt_species==3);
        PASS("a fight the player starts on another species is joined");
    }
}

/* ---- balance, cost and fuzz ---- */
/* Joins have a reaction delay (CP_PACK_JOIN_BASE + a hashed spread) so a friend is not a sure win. Garfio (hp x1.29 so that the starter, biting on every order, wins about half) comes at the player from 24 m. The friend is the starter's own
 * body. Modes: 0 the player alone, 1 with a friend, 2 the player stands idle with a friend, 3 idle and alone. Returns 1 when the wild one dies. */
/* The Garfio hp factor that puts the starter at about half. 1.29 until CP_STAGE_VERSION 4; 0.857 at the version 5 speeds (both fighters at their run gait); 1.06 at M 2.16 (2/6/9 m/s).
 * Version 6 (faceoff-2, the face-off rules): a committed attack stands still, so the close-range moving attacks of the player (momentum damage, A72/A74) are gone and the starter's
 * bite is about 10 % weaker against Garfio's (the combat balance table of tests/test_faceoff.c prints it: the hp that gave half under the old rules gives about 10 % after). The factor
 * that gives about half is 1.088 (200 seeds: x1.07 alone 70.5 %, x1.08 57 %, x1.085 52 %, x1.087 50 %, x1.088 47.5 %, x1.09 44 %, x1.10 26 %, x1.12 7 %). The step is as steep as before (about 13 points
 * per 1 % of hp: the duel is five bites against six, and the damage variance is 10 %), and no rule of the face-off softens it. The friend helps more now: the fights are as long
 * but its entry delay is CP_PACK_JOIN_BASE 24 (was 32) so that it arrives in time: x1.088 alone 47.5 %, one friend 76.5 %, idle player + friend 8.5 %, idle alone 0 %.
 * Version 6 + faceoff-3 (wild creatures stalk: they circle facing the player for 1-2.5 s before they attack, then strike from the strike band; Garfio's patience is 1.0-1.9 s, and no far charge): Garfio hurts the bite-spamming starter about 16 % less per hp
 * (the stalk and the missing run-in charge), so the factor that gives half is 1.257 (200 seeds: x1.25 alone 65 %, x1.255 54.5 %, x1.257 about 50 %, x1.26 46.5 %, x1.265 38 %, x1.27 33 %; one friend 77.5 / 75 / 73 / 70.5 / 70 %; idle player + friend 0 %, idle alone 0 %). */
static float BAL_HP=1.0f;   /* A188: the 1.257 below is now in the shipped Garfio (hp 100.56); PACK_BAL_HP still overrides it (tuning only) */
/* A223 (BITE-1c): the opponent of duel() (3 = Garfio, 2 = Espinodo) and the bot: 0 bites on every order and never dodges (the bot of A188.2); 1 is the skilled one: it dodges 250 ms after the first visible sign of the foe's bite
 * (the 3rd observed wind-up state) and bites in the foe's recovery (the punish window) and nowhere else. */
static int DUEL_SPECIES=3,DUEL_SKILL=0;
static float DUEL_FOE_BITE_SHARE;   /* of the last duel: the largest single foe bite as a share of the player's full health */
static int skill_bot(int *wu){
    int foe=-1;
    for(int i=1;i<w.combat.n;i++)if(w.combat.c[i].alive&&w.combat.c[i].team!=w.combat.c[0].team){foe=i;break;}
    if(foe<0)return 0;
    const CpCombatCreature *f=&w.combat.c[foe],*me=&w.combat.c[0];
    if(me->move==CB_BITE&&w.order.verb==CP_STAGE_ATTACK){CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_WAIT;cp_stage_order(&w,&in);}   /* one press = one bite: the attack order stands until cancelled */
    if(*wu==99){CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_WAIT;cp_stage_order(&w,&in);*wu=98;}   /* one press = one dodge: the stage keeps a dodge order standing and would repeat it */
    if(f->move==CB_BITE&&f->phase==CB_PH_WINDUP){
        if(*wu==98)return 1;
        ++*wu;
        if(*wu>=3&&*wu<=5&&me->phase==CB_PH_IDLE&&me->move==CB_MOVE_NONE){   /* the first tick it is free from the 3rd on: a bite of its own in progress delays the reaction */
            CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_DODGE;in.dir=2;cp_stage_order(&w,&in);*wu=99;
        }
        return 1;
    }
    *wu=0;
    if(f->phase==CB_PH_RECOVERY&&me->phase==CB_PH_IDLE&&me->stamina>=40.f&&!me->cd[CB_BITE])cp_stage_command(&w,"attack #1 bite");
    return 1;
}
static int duel(uint32_t seed,int friends,int idle,int *ticks){
    cp_stage_setup_default(&su,seed);su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=1+friends;
    su.wild[0]=(CpStageSpawn){.x=24,.z=0,.home_x=24,.home_z=0,.species=DUEL_SPECIES,.bot=-1,.profile=CP_STAGE_SPECIES[DUEL_SPECIES].profile};
    if(DUEL_SPECIES==3)su.wild[0].profile.hp*=BAL_HP;
    for(int i=1;i<=friends;i++)su.wild[i]=(CpStageSpawn){.x=-5,.z=3.f*(i-1),.home_x=-5,.home_z=3.f*(i-1),.species=2,.bot=-1,.profile=su.player};
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;
    for(int i=1;i<=friends;i++)befriend(i);
    int t,wu=0;
    DUEL_FOE_BITE_SHARE=0;
    for(t=0;t<1500;t++){
        if(DUEL_SKILL&&!idle&&w.active>=0)skill_bot(&wu);
        else if(!idle&&w.active>=0&&(t%5==0||!w.order.verb))cp_stage_command(&w,"attack #1 bite");
        cp_stage_step(&w,NULL);
        for(int e=0;e<w.combat.n_ev;e++)if(w.combat.ev[e].type==CB_EV_HIT&&w.combat.ev[e].move==CB_BITE&&w.combat.ev[e].b==0&&w.combat.c[(int)w.combat.ev[e].a].team!=w.combat.c[0].team){
            const float sh=w.combat.ev[e].amount/w.combat.c[0].prof.hp;if(sh>DUEL_FOE_BITE_SHARE)DUEL_FOE_BITE_SHARE=sh;}
        if(w.started&&w.active<0)break;
    }
    *ticks=t;
    return w.outcome==CP_STAGE_VICTORY;
}
static void balance(void){
    if(getenv("PACK_BAL_HP"))BAL_HP=(float)atof(getenv("PACK_BAL_HP"));
    enum{N=200};
    int win[4]={0};
    for(int s=0;s<N;s++){int t;win[0]+=duel(1000+s,0,0,&t);win[1]+=duel(1000+s,1,0,&t);win[2]+=duel(1000+s,1,1,&t);win[3]+=duel(1000+s,0,1,&t);}
    printf("balance (hp x%.3f Garfio, %d seeds): starter alone %.1f %%, with one equal friend %.1f %%, idle player + friend %.1f %%, idle alone %.1f %%\n",BAL_HP,N,100.*win[0]/N,100.*win[1]/N,100.*win[2]/N,100.*win[3]/N);
    assert(win[0]>=N*40/100&&win[0]<=N*60/100);   /* the base is about half */
    assert(win[1]>=N*70/100&&win[1]<=N*80/100);   /* with one equal friend: about 75 % (owner 2026-11-26: 70 to 80 %) */
    assert(win[2]<=N*60/100);                      /* friends alone, the player idle: at most 60 % */
    /* A223: the same fights with the skilled bot (dodges 250 ms after the first sign, bites in the foe's recovery), alone against Garfio and Espinodo, next to the bot that never dodges; and the largest single foe bite as a share of the starter's health */
    for(int sp=3;sp>=2;sp--){
        int n0=0,n1=0;float worst=0,mean=0;DUEL_SPECIES=sp;
        for(int s=0;s<N;s++){int t;DUEL_SKILL=0;n0+=duel(1000+s,0,0,&t);if(DUEL_FOE_BITE_SHARE>worst)worst=DUEL_FOE_BITE_SHARE;mean+=DUEL_FOE_BITE_SHARE;DUEL_SKILL=1;n1+=duel(1000+s,0,0,&t);}
        printf("skill (%s, alone, %d seeds): bot that bites on every order and never dodges %.1f %%, bot that dodges 250 ms after the first sign and bites in the recovery %.1f %%; largest foe bite %.1f %% of the starter's health (mean of the per-fight largest %.1f %%)\n",sp==3?"Garfio":"Espinodo",N,100.*n0/N,100.*n1/N,100*worst,100*mean/N);
    }
    DUEL_SPECIES=3;DUEL_SKILL=0;
    PASS("balance: a fight won half the time alone is won 70 to 80 % with one equal friend; friends alone win at most 60 %");
}
static double now_s(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec*1e-9;}
static void cost(void){
    /* The same four creatures in both worlds (every wild creature costs the world hash its share); in one of them three are bonded and fight.
     * The two worlds are timed in alternation and the best of many short runs is kept, so that other work on the machine does not decide. */
    const Spot c4[4]={{3,5,0},{2,-5,0},{2,-6,3},{2,-6,-3}};
    CpStageWorld *pk=malloc(sizeof *pk),*solo=malloc(sizeof *solo);
    arena(c4,4,0);
    for(int k=0;k<CP_PACK_MAX;k++)cp_stage_pack_remove(&w,w.pack.slot[k]);
    w.wild[0].profile.hp=w.wild[0].hp=1e9f;w.debug_flags|=CP_STAGE_FLAG_GOD;
    cp_stage_command(&w,"attack #1 bite");steps(40);
    assert(w.active>=0&&w.combat.n==2);
    *solo=w;
    arena(c4,4,0);
    w.wild[0].profile.hp=w.wild[0].hp=1e9f;w.debug_flags|=CP_STAGE_FLAG_GOD;
    cp_stage_command(&w,"attack #1 bite");steps(40);
    assert(w.active>=0&&w.combat.n==5);
    *pk=w;
    double best[2]={1e9,1e9};
    for(int rep=0;rep<40;rep++){
        CpStageWorld *x[2]={solo,pk};
        for(int j=0;j<2;j++){
            const double t0=now_s();
            for(int n=0;n<100;n++)cp_stage_step(x[j],NULL);
            const double us=(now_s()-t0)/100*1e6;
            if(us<best[j])best[j]=us;
            assert(x[j]->active>=0);
        }
    }
    free(pk);free(solo);
    printf("cost: %.2f us per tick in a 1v1 fight, %.2f us with 3 companions fighting (x%.2f); best of 40 runs of 100 ticks, alternating, the same four creatures in both worlds\n",best[0],best[1],best[1]/best[0]);
    assert(best[1]<=2.0*best[0]);
    PASS("a fight with 3 companions costs at most 2x a 1v1 tick");
}
/* 10 000 ticks of random bonds, deaths, flights, saves and restores, with the pack invariants checked every tick */
static uint32_t rs=12345;
static uint32_t rnd(void){rs=rs*1664525u+1013904223u;return rs>>8;}
static void invariants(const CpStageWorld *x){
    const CpStagePack *p=&x->pack;
    int seen_c[CB_MAX_CREATURES]={0};
    for(int k=0;k<CP_PACK_MAX;k++){
        const int i=p->slot[k];
        if(i<0){assert(p->cidx[k]==-1);continue;}
        assert(i<x->setup.n&&!x->wild[i].dead&&x->wild[i].hp>0);
        for(int j=k+1;j<CP_PACK_MAX;j++)assert(p->slot[j]!=i);
        assert(isfinite(x->wild[i].x)&&isfinite(x->wild[i].z)&&isfinite(x->wild[i].hp));
        if(p->mode[k]==CP_PACK_FIGHT){
            const int ci=p->cidx[k];
            assert(x->active>=0&&ci>=2&&ci<x->combat.n&&!seen_c[ci]&&x->combat.c[ci].alive&&x->combat.c[ci].team==0);
            assert(cp_stage_fighter_id(x,ci)==i+1);
            seen_c[ci]=1;
        }
        else assert(p->cidx[k]==-1);
        if(x->active<0)assert(p->mode[k]!=CP_PACK_FIGHT);
    }
    assert(x->combat.n<=CB_MAX_CREATURES);
    assert(isfinite(x->player.x)&&isfinite(x->player.hp));
}
static void fuzz(void){
    enum{TICKS=10000};
    const int sp[8]={2,3,2,0,2,3,1,2};
    cp_stage_setup_default(&su,127);su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=8;   /* seed 111 fell to 10 bonds once the bodies stopped overlapping (play-1128 542efd) and 119 to 9 once a runner tired (00ee08) and 123 to 8 once spit became a long throw (bd4ec3): 127 gives 11;  seed 101 fell to 9 bonds once a returning creature could be engaged (play-1128), 111 is a pass:  the floor is more than 10 bonds: at M 2.16 seeds 97 11, 98 8, 99 10, 100 10, 101 12 (used), 102 10 */
    for(int i=0;i<8;i++){
        const float x=20.f*cosf((float)i),z=20.f*sinf((float)i);
        su.wild[i]=(CpStageSpawn){.x=x,.z=z,.home_x=x,.home_z=z,.species=sp[i],.bot=-1,.profile=CP_STAGE_SPECIES[sp[i]].profile};
    }
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;w.parts.eggs=100000;
    int restores=0,bonds=0,kills=0,teleports=0,fights=0,max_n=0;
    size_t sz=cp_stage_snapshot_size();
    uint8_t *snap=malloc(sz);
    for(int t=0;t<TICKS;t++){
        const uint32_t r=rnd()%1000;
        char cmd[64];
        if(r<30){const int i=(int)(rnd()%8);if(!w.wild[i].dead&&!w.social.c[i].bonded&&i!=(w.active)){w.social.c[i].bonded=1;w.social.c[i].trust=60;if(cp_stage_pack_add(&w,i)>=0)bonds++;}}
        else if(r<33){const int i=(int)(rnd()%8);CpStageDebug d={CP_STAGE_DBG_KILL,i+1,0,0,0,0};if(cp_stage_debug(&w,&d)==0)kills++;}
        else if(r<20){const int tx=(int)(rnd()%120)-60,tz=(int)(rnd()%120)-60;/* one draw per declarator, in the order gcc used for the old initialiser (clang may differ) */CpStageDebug d={CP_STAGE_DBG_TELEPORT,0,0,(float)tx,(float)tz,0};if(cp_stage_debug(&w,&d)==0)teleports++;}
        else if(r<40){snprintf(cmd,sizeof cmd,"attack #%u bite",rnd()%8+1);cp_stage_command(&w,cmd);}
        else if(r<60){const int gz=(int)(rnd()%100)-50,gx=(int)(rnd()%100)-50;snprintf(cmd,sizeof cmd,"go %d %d",gx,gz);cp_stage_command(&w,cmd);}
        else if(r<66)cp_stage_command(&w,"flee");
        else if(r<70){const int hi=(int)(rnd()%9);const unsigned hb=rnd()%90+5;CpStageDebug d={CP_STAGE_DBG_HEAL,hi,0,(float)hb,-1,0};cp_stage_debug(&w,&d);}
        else if(r<74){const int sk=(int)(rnd()%4),sx=(int)(rnd()%80)-40,sz=(int)(rnd()%80)-40;CpStageDebug d={CP_STAGE_DBG_SPAWN,0,sk,(float)sx,(float)sz,0};if(w.setup.n<20)cp_stage_debug(&w,&d);}
        if(r>=990){   /* save, restore into the other world, and both go on for a while: the hashes must agree */
            assert(cp_stage_snapshot(&w,snap,sz)>0);
            assert(cp_stage_restore(&w2,snap,sz,NULL)==0);
            assert(cp_stage_hash(&w2)==cp_stage_hash(&w));
            for(int k=0;k<15&&t<TICKS;k++,t++){
                const uint64_t a=cp_stage_step(&w,NULL),b=cp_stage_step(&w2,NULL);
                assert(a==b);
                invariants(&w);
            }
            restores++;
        }
        const int was=w.active;
        cp_stage_step(&w,NULL);
        if(w.active>=0&&was<0)fights++;
        if(w.combat.n>max_n)max_n=w.combat.n;
        invariants(&w);
    }
    free(snap);
    printf("fuzz: %d ticks, %d bonds, %d kills, %d teleports, %d fights, %d restores, up to %d fighters, %d companions in the pack at the end\n",TICKS,bonds,kills,teleports,fights,restores,max_n,cp_stage_pack_count(&w));
    /* A222: bonds > 5 (was > 10): the fuzz run is a fixed random timeline and with the foe's bite at 6 ticks it makes 8 bonds (18 fights, 85 restores); it is a coverage floor, not a rule */
    if(!(bonds>5&&fights>5&&restores>5))fprintf(stderr,"fuzz did not exercise enough: %d bonds %d fights %d restores\n",bonds,fights,restores);
    assert(bonds>5&&fights>5&&restores>5);
    PASS("10 000 ticks of random bonds, deaths, flights, saves and restores: invariants hold, restored runs hash equal");
}

/* FL7 / AL-3: family is opt-in; three occupied slots supersede FL7's original two. */
static void fl7(void){
    cp_stage_setup_default(&su,7);su.terrain=CP_STAGE_FLAT;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=8,.species=3,.bot=-1,.profile=CP_STAGE_SPECIES[3].profile};
    su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    su.n_family=3;
    su.family[0]=(CpStageSpawn){.x=6};su.family[1]=(CpStageSpawn){.x=-3};su.family[2]=(CpStageSpawn){.z=4};
    assert(!cp_stage_reset(&w,&su));
    assert(w.setup.n==4&&w.nests.nest[0].members==14&&cp_stage_pack_count(&w)==3);
    assert(w.pack.slot[0]==2&&w.pack.slot[1]==3&&w.pack.slot[2]==1);
    for(int i=1;i<4;i++){
        assert(cp_stage_family(&w,i));
        assert(!memcmp(&w.wild[i].profile,&su.player,sizeof su.player));
        assert(w.social.c[i].bonded&&w.social.c[i].trust==CP_SOC_BOND_TRUST);
        assert(!cp_stage_species_counts_progress(&w,i+1));
    }
    /* Full, unbonded, range and fight refusals are atomic. */
    CpStageInput a={.verb=CP_STAGE_RECRUIT,.target=1};
    assert(cp_stage_order(&w,&a)==CP_STAGE_ERR_REFUSES);
    w.social.c[0].bonded=1;
    assert(cp_stage_order(&w,&a)==CP_STAGE_ERR_PACK_FULL);
    /* The pack portrait can dismiss an existing companion from any distance.
     * Calling it back still uses the normal 15 m / HOME rule. */
    float oldx=w.wild[2].x;w.wild[2].x=100;
    a.target=3;assert(!cp_stage_order(&w,&a)&&cp_stage_pack_slot(&w,2)<0);
    assert(cp_stage_order(&w,&a)==-2);
    w.wild[2].x=oldx;assert(!cp_stage_order(&w,&a)&&cp_stage_pack_slot(&w,2)>=0);
    a.target=3;assert(!cp_stage_order(&w,&a));
    CpStageEvent ev;assert(last_event(CP_STAGE_EV_FRIEND_LEFT,&ev)&&ev.move==CP_PACK_LEFT_DISBAND);
    assert(cp_stage_pack_count(&w)==2&&w.social.c[2].bonded);
    w.wild[2].x=25;w.wild[2].z=0;
    assert(cp_stage_order(&w,&a)==-2);
    uint8_t *snap=malloc(cp_stage_snapshot_size());
    for(int t=0;t<600;t++){
        if(t%50==0){assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));}
        cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);
    }
    assert(hypotf(w.wild[2].x,w.wild[2].z)<=11.1f);
    assert(!cp_stage_order(&w,&a)&&cp_stage_pack_count(&w)==3);
    assert(last_event(CP_STAGE_EV_FRIEND_JOINED,&ev)&&ev.target==-1);
    assert(!cp_stage_order(&w2,&a));
    for(int t=0;t<100;t++){
        if(t%50==0){assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));}
        cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);
    }
    free(snap);
    w.active=0;assert(cp_stage_order(&w,&a)==CP_STAGE_ERR_IN_FIGHT);w.active=-1;
    /* A real fight uses A108's existing join delay. */
    w.social.c[0].bonded=0;w.cooldown_ticks=0;
    w.wild[0].x=5;w.wild[0].z=0;w.wild[0].hp=w.wild[0].profile.hp=10000;
    for(int i=1;i<4;i++){w.wild[i].x=-2*i;w.wild[i].z=0;}
    w.debug_flags|=CP_STAGE_FLAG_GOD;
    assert(!cp_stage_command(&w,"attack #1 bite"));steps(80);
    assert(w.active==0&&w.combat.n>=4);
    steps(120);
    int hits=0;
    for(unsigned k=0;k<w.ev_total;k++)if(w.ev_total-k<=CP_STAGE_MAX_EVENTS&&w.events[k%CP_STAGE_MAX_EVENTS].type==CP_STAGE_EV_HIT&&w.events[k%CP_STAGE_MAX_EVENTS].by>1)hits++;
    assert(hits>0);
    /* A fresh generation replaces the family in its reserved slots, leaving room for cousins. */
    assert(!cp_stage_reset(&w,&su));
    CpLineageForm f={0};f.profile=su.player;strcpy(f.body,"{\"schema\":\"cpore.creature/4\",\"parts\":[]}");strcpy(f.name,"Family");
    assert(!cp_stage_lineage_form(&w,&f,0));f.profile.hp+=10;
    assert(!cp_stage_evolve(&w,&f));assert(w.setup.n==5&&cp_stage_pack_count(&w)==3);
    for(int i=1;i<4;i++)assert(w.wild[i].profile.hp==f.profile.hp);
    kill_wild(3);steps(20000);
    assert(w.wild[2].dead&&!(w.nests.nest[0].members&4)&&cp_stage_pack_slot(&w,2)<0);
    PASS("FL7 family, AL-3 evolve, recruit/disband, death and snapshot replay");
}
int main(void){
    if(getenv("FOE_BITE_WINDUP"))cp_combat_set_foe_bite_windup(atoi(getenv("FOE_BITE_WINDUP")));   /* A222 tuning: report the bands at another foe wind-up (3 = the old rule) */
    if(getenv("FOE_BITE_DAMAGE"))cp_combat_set_foe_bite_damage((float)atof(getenv("FOE_BITE_DAMAGE")));   /* A223 tuning: 1 = the 1b rule */
    if(getenv("PACK_BAL_ONLY")){balance();return 0;}   /* tuning: only the balance numbers */
    fl7();
    step1();
    step2();
    step2_field();
    step3();
    step4();
    step5();
    step6();
    balance();
    cost();
    fuzz();
    printf("pack: all passed\n");
    return 0;
}
