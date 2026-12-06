/* FL2 nests you can break (docs/briefs/first-loop-2.md): the struct, the bite, the defenders, the break, the flight, save and restore.
 * One section per brief test. Run by `make test` (nest-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
static CpStageWorld w,w2;
static CpStageSetup su;
#define PASS(name) printf("PASS nest: %s\n",name)
enum { NEST_X=2 };
/* A raider nest at (NEST_X,0), the player at the origin, `n` raiders (species 2) at the given distances along +x from the origin
 * (the nest members, all of them), AI off unless `ai`. */
static void mk(int n,const float *dist,float hp,int kind,int ai){
    cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;
    su.nest_x=su.nest_z=0;
    su.n=n;
    uint32_t members=0;
    for(int i=0;i<n;i++){
        su.wild[i]=(CpStageSpawn){.x=dist[i],.z=3,.home_x=dist[i],.home_z=3,.species=2,.bot=-1,.profile=CP_STAGE_SPECIES[2].profile};
        members|=1u<<i;
    }
    su.n_nests=1;
    su.nests[0]=(CpStageNestSpawn){.kind=kind,.x=NEST_X,.z=0,.hp=hp,.leader=n?0:-1,.members=members};
    su.player.mouth=1;   /* the starter e_first: jaws at level 1 */
    assert(cp_stage_reset(&w,&su)==0);
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW|CP_STAGE_FLAG_NO_FACEOFF|(ai?0:CP_STAGE_FLAG_AI_OFF),0,0,0};
    assert(cp_stage_debug(&w,&d)==0);
}
static void steps(int n){for(int i=0;i<n;i++)cp_stage_step(&w,NULL);}
static int bite_order(int k){
    CpStageInput in={.verb=CP_STAGE_ATTACK,.target=CP_NEST_ID+k,.move=CB_BITE};
    return cp_stage_order(&w,&in);
}
static int ev_count(int type,int move){
    int n=0;
    for(uint32_t k=0;k<w.ev_total&&k<CP_STAGE_MAX_EVENTS;k++){
        const CpStageEvent *e=&w.events[(w.ev_total-1-k)%CP_STAGE_MAX_EVENTS];
        if(e->type==type&&(move<0||e->move==move))n++;
    }
    return n;
}
/* issue bites until `bites` more landed or `max` ticks passed; returns the bites that landed */
static int bite_until(int max,int stop_hp_le){
    int bites=0;
    for(int t=0;t<max&&w.active<0&&w.nests.nest[0].state==CP_NEST_ALIVE;t++){
        const float before=w.nests.nest[0].hp;
        if(w.order.verb==CP_STAGE_CONTINUE&&!w.recipes.cd[CB_BITE]&&!w.nests.bite_cd)bite_order(0);
        cp_stage_step(&w,NULL);
        if(w.nests.nest[0].hp<before)bites++;
        if(stop_hp_le>=0&&w.nests.nest[0].hp<=(float)stop_hp_le)break;
    }
    return bites;
}

/* ---- 1: no nests, nothing changes ---- */
static void fuzz_world(uint32_t seed,uint64_t *final,uint64_t *acc){
    static CpStageWorld f;
    CpStageSetup s;
    cp_stage_setup_default(&s,seed);s.terrain=CP_STAGE_FLAT;s.n=6;
    for(int i=0;i<6;i++){const int sp=i%3;s.wild[i]=(CpStageSpawn){.x=20+i*9,.z=(i%2?-1:1)*12,.home_x=20+i*9,.home_z=(i%2?-1:1)*12,.species=sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp].profile};}
    assert(cp_stage_reset(&f,&s)==0);
    assert(!f.nests.used);
    uint32_t r=seed*2654435761u+1;uint64_t a=14695981039346656037ULL;
    for(int t=0;t<10000;t++){
        r=r*1664525u+1013904223u;
        CpStageInput in={0};
        if((r>>24)%25==0){
            switch((r>>8)%6){
            case 0:in.verb=CP_STAGE_GO;in.x=(float)((int)((r>>4)%200)-100);in.z=(float)((int)((r>>12)%200)-100);break;
            case 1:in.verb=CP_STAGE_HEADING;in.hx=(int16_t)((r>>3)%20000-10000);in.hz=(int16_t)((r>>11)%20000-10000);break;
            case 2:in.verb=CP_STAGE_ATTACK;in.target=1+(r>>5)%6;in.move=0;break;
            case 3:in.verb=CP_STAGE_WAIT;break;
            case 4:in.verb=CP_STAGE_GO_NEST;break;
            default:in.verb=CP_STAGE_FLEE;}
        }
        cp_stage_step(&f,&in);
        a^=f.hash;a*=1099511628211ULL;
    }
    *final=f.hash;*acc=a;
}
static void t1(void){
    /* hashes recorded on main (CP_STAGE_VERSION 4, snapshot 17) before this branch changed anything */
    static const struct {uint32_t seed;uint64_t final,acc;} MAIN[3]={
        {1,0xb72a4978edc2dec7ULL,0x9646ed0d95f34aeaULL},{7,0xce8d958adf5792eeULL,0xecf5ff34f16860f4ULL},{42,0x10e1f573dbe32880ULL,0x71b87ae0d6a34490ULL}};
    for(int i=0;i<3;i++){
        uint64_t f,a;
        fuzz_world(MAIN[i].seed,&f,&a);
        if(CP_STAGE_VERSION==4)assert(f==MAIN[i].final&&a==MAIN[i].acc);
    }
    PASS("no nests: the 10 000 tick fuzz hashes are the ones recorded on main (seeds 1, 7, 42)");
    float d[1]={9};
    mk(1,d,300,CP_NEST_RAIDER,0);
    assert(w.nests.used&&w.nests.n==1&&w.nests.nest[0].hp==300&&w.nests.nest[0].hp_max==300&&w.nests.nest[0].state==CP_NEST_ALIVE);
    const uint64_t h=w.hash;
    cp_stage_step(&w,NULL);
    assert(w.hash!=h);
    PASS("a world with a nest hashes the block");
}
/* ---- 2: the bite ---- */
static void t2(void){
    float d[1]={40};
    mk(1,d,300,CP_NEST_RAIDER,0);
    w.player.x=0;w.player.z=0;
    const float dmg=cp_combat_move_damage(&w.player.profile,CB_BITE);
    assert(dmg>0);
    assert(bite_order(0)==0);
    steps(3);
    assert(fabsf(w.nests.nest[0].hp-(300-dmg))<1e-3f);
    assert(ev_count(CP_STAGE_EV_NEST,0)==1);
    CpStageEvent e=w.events[(w.ev_total-1)%CP_STAGE_MAX_EVENTS];
    PASS("a bite on the nest lowers its hp by the bite damage and pushes event 34/0");
    (void)e;
    /* cooldown: the next bite is refused at once, accepted later */
    assert(bite_order(0)==CP_STAGE_ERR_ON_COOLDOWN);
    steps(CP_NEST_BITE_TICKS);
    assert(bite_order(0)==0);
    PASS("the bite cooldown is respected");
    /* out of reach: a nest 100 m away is refused */
    w.nests.nest[0].x=100;
    assert(bite_order(0)==-2);
    w.nests.nest[0].x=NEST_X;
    /* a nest 20 m away is walked to */
    w.nests.nest[0].x=20;
    w.order=(CpStageInput){0};w.player.x=0;w.player.speed=0;   /* the earlier bite order is still standing and run is the default gait: start from rest */
    steps(CP_NEST_BITE_TICKS);
    const float hp0=w.nests.nest[0].hp;
    assert(bite_order(0)==0);
    for(int t=0;t<200&&w.nests.nest[0].hp==hp0;t++)cp_stage_step(&w,NULL);
    assert(w.nests.nest[0].hp<hp0);
    const float gap=w.nests.nest[0].x-w.player.x;
    assert(gap<=cp_stage_nest_reach(&w)+0.3f&&gap>0.2f);
    PASS("out of reach (100 m) is refused with -2; 20 m is walked to and bitten");
    /* during a fight */
    float d2[2]={4,40};
    mk(2,d2,300,CP_NEST_RAIDER,0);
    w.nests.nest[0].members=2;   /* only the far one defends: the near one is a wild creature to fight */
    assert(cp_stage_command(&w,"attack #1 bite")==0);
    for(int t=0;t<100&&w.active<0;t++)cp_stage_step(&w,NULL);
    assert(w.active==0);
    assert(bite_order(0)==CP_STAGE_ERR_IN_FIGHT);
    PASS("a bite order during a fight is refused (CP_STAGE_ERR_IN_FIGHT)");
}
/* ---- 3: defenders ---- */
static void t3(void){
    float d[1]={20};
    mk(1,d,300,CP_NEST_RAIDER,0);
    w.wild[0].z=0;
    assert(bite_order(0)==0);
    steps(3);
    assert(w.active==0);
    PASS("a guard 20 m away starts a fight at the first bite");
    float d2[1]={26};
    mk(1,d2,300,CP_NEST_RAIDER,0);
    w.wild[0].z=0;
    assert(bite_order(0)==0);
    steps(3);
    assert(w.active<0&&w.nests.nest[0].hp<300);
    PASS("a guard 26 m away does not");
}
/* ---- 4: a home is never a target ---- */
static void t4(void){
    float d[1]={5};
    mk(1,d,300,CP_NEST_HOME,0);
    assert(w.nests.nest[0].hp_max==0);
    assert(bite_order(0)==-2);
    steps(200);
    assert(w.nests.nest[0].state==CP_NEST_ALIVE&&ev_count(CP_STAGE_EV_NEST,-1)==0);
    PASS("a HOME nest is never a target and never breaks");
}
/* ---- 5: how many bites ---- */
static void t5(void){
    float d[3]={12,14,16};
    mk(3,d,300,CP_NEST_RAIDER,0);
    w.wild[0].z=w.wild[1].z=w.wild[2].z=300;   /* defenders far away: just the nest */
    w.wild[0].x=w.wild[1].x=w.wild[2].x=300;
    int bites=0,ticks=0;
    for(;ticks<5000&&w.nests.nest[0].state==CP_NEST_ALIVE;ticks++){
        const float before=w.nests.nest[0].hp;
        if(!w.recipes.cd[CB_BITE]&&!w.nests.bite_cd&&w.order.verb==CP_STAGE_CONTINUE)bite_order(0);
        cp_stage_step(&w,NULL);
        if(w.nests.nest[0].hp<before)bites++;
    }
    printf("nest: hp 300 breaks in %d bites, %d ticks (%.1f s) with the starter's bite (%.1f dmg, %.1f stamina)\n",bites,ticks,ticks/10.0,
           cp_combat_move_damage(&w.player.profile,CB_BITE),cp_combat_move_stamina(&w.player.profile,CB_BITE));
    assert(w.nests.nest[0].state==CP_NEST_BROKEN&&bites>=25&&bites<=35);
    PASS("hp 300 breaks in 25-35 bites");
}
/* ---- 6: the break ---- */
static void t6(void){
    float d[3]={14,16,18};
    mk(3,d,40,CP_NEST_RAIDER,0);
    for(int i=0;i<3;i++)w.wild[i].z=0;
    w.wild[1].z=w.wild[2].z=0;
    
    const int eggs0=w.parts.eggs;
    w.nests.nest[0].eggs_held=1;
    /* far enough that the bites do not start fights (defenders at 14-18 m would): move them to 30 m */
    for(int i=0;i<3;i++)w.wild[i].x=30+i;
    bite_until(2000,-1);
    assert(w.nests.nest[0].state==CP_NEST_BROKEN);
    assert(ev_count(CP_STAGE_EV_NEST,1)==1);
    assert(w.parts.discovered&(1ULL<<cp_stage_part_id("pua")));
    assert(w.social.dna_by_source[CP_DNA_DOMINATE]==25&&!w.social.dna_by_source[CP_DNA_DUPLICATE]);   /* the other sources (explore, seen) are the walk, not the nest */
    assert(w.parts.eggs==eggs0+1&&w.nests.nest[0].eggs_held==0);
    {
        int found=0;
        for(uint32_t k=0;k<w.ev_total&&k<CP_STAGE_MAX_EVENTS;k++){
            const CpStageEvent *e=&w.events[(w.ev_total-1-k)%CP_STAGE_MAX_EVENTS];
            if(e->type==CP_STAGE_EV_PART_FOUND&&e->move==CP_PART_NEST)found=1;
        }
        assert(found);
    }
    assert(bite_order(0)==-2);
    PASS("the break: event 34/1, spines found with source 5, +25 DNA, eggs back, the mound stays and is no longer a target");
    CpStageDebug dd={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};
    assert(cp_stage_debug(&w,&dd)==0);   /* the AI on */
    for(int i=0;i<3;i++)assert(w.nests.nest[0].fleeing&(1u<<i));
    int t=0;
    for(;t<CP_NEST_FLEE_HIDE+10&&w.nests.nest[0].gone!=7u;t++)cp_stage_step(&w,NULL);
    printf("nest: all three survivors gone after %d ticks (gone mask %u, d=%.0f %.0f %.0f)\n",t,w.nests.nest[0].gone,w.wild[0].x,w.wild[1].x,w.wild[2].x);
    assert(w.nests.nest[0].gone==7u&&!w.nests.nest[0].fleeing);
    assert(ev_count(CP_STAGE_EV_NEST,2)==3);
    for(int i=0;i<3;i++){
        assert(cp_stage_creature_hidden(&w,i));
        CpStageInput in={.verb=CP_STAGE_ATTACK,.target=i+1,.move=CB_BITE};
        assert(cp_stage_order(&w,&in)==-2);
    }
    const int dna=w.social.dna_by_source[CP_DNA_DOMINATE];
    float px=w.player.x,pz=w.player.z;
    for(int i=0;i<3;i++){w.wild[i].x=px+2;w.wild[i].z=pz;}   /* even next to the player they do not fight or come back */
    steps(600);
    assert(w.active<0&&w.social.dna_by_source[CP_DNA_DOMINATE]==dna&&w.nests.nest[0].gone==7u);
    for(int i=0;i<3;i++)assert(fabsf(w.wild[i].x-(px+2))<1e-3f);
    assert(ev_count(CP_STAGE_EV_NEST,1)==1);
    PASS("survivors run away, become gone within 400 ticks, never target, fight or return; DNA paid once");
}
/* ---- 7: save and restore ---- */
static void t7(void){
    float d[3]={14,16,18};
    mk(3,d,120,CP_NEST_RAIDER,1);
    for(int i=0;i<3;i++){w.wild[i].x=100+i;w.wild[i].z=0;}
    CpStageDebug dd={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};
    assert(cp_stage_debug(&w,&dd)==0);
    const size_t sz=cp_stage_snapshot_size();
    uint8_t *snap=malloc(sz);
    int checked=0;
    for(int t=0;t<1000;t++){
        if(!w.recipes.cd[CB_BITE]&&!w.nests.bite_cd&&w.order.verb==CP_STAGE_CONTINUE&&w.active<0&&w.nests.nest[0].state==CP_NEST_ALIVE)bite_order(0);
        cp_stage_step(&w,NULL);
        if(t%50==0){
            assert(cp_stage_snapshot(&w,snap,sz)>0);
            assert(cp_stage_restore(&w2,snap,sz,NULL)==0);
            assert(cp_stage_hash(&w2)==w.hash);
            for(int k=0;k<60;k++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
            checked++;
        }
    }
    assert(w.nests.nest[0].state==CP_NEST_BROKEN&&checked==20);
    free(snap);
    PASS("save at every 50th tick of a full break run, restore, run on: hashes equal");
    /* the state JSON */
    char *ob=malloc(1<<17);
    assert(cp_stage_observe_v(&w,ob,1<<17,2)>0&&strstr(ob,"\"nests\":[{\"id\":3200,\"kind\":\"raider\"")&&strstr(ob,"\"state\":\"broken\""));
    free(ob);
    PASS("the nests are in the state JSON");
    assert(CP_STAGE_SNAPSHOT_VERSION==23);
}
/* FL4 fixtures keep AI still to isolate the beats from wandering. */
static void grazer(uint32_t seed){
    cp_stage_setup_default(&su,seed);su.terrain=CP_STAGE_FLAT;su.n=5;
    for(int i=0;i<5;i++)su.wild[i]=(CpStageSpawn){.x=6+i,.z=0,.home_x=6,.home_z=0,.species=i==3?2:0,.bot=-1,.profile=CP_STAGE_SPECIES[i==3?2:0].profile};
    su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_GRAZER,.x=6,.leader=0,.members=7};
    assert(!cp_stage_reset(&w,&su));
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_AI_OFF|CP_STAGE_FLAG_JOIN_NOW,0,0,0};cp_stage_debug(&w,&d);
    w.wild[0].fx=-1;w.wild[0].fz=0;
}
static void answer(void){
    CpStageNest *n=&w.nests.nest[0];
    int count=n->call_n;assert(count==3||count==4);
    for(int j=0;j<count;j++){
        CpStageInput a={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[j]};
        assert(!cp_stage_order(&w,&a));steps(1);
    }
}
static void fl4(void){
    grazer(7);
    CpStageInput invalid={.verb=CP_STAGE_BEFRIEND,.target=INT32_MIN,.move=0};
    assert(cp_stage_order(&w,&invalid)==-2);

    for(uint32_t seed=1;seed<=50;seed++){
        grazer(seed);su.terrain=CP_STAGE_ANALYTIC;assert(!cp_stage_reset(&w,&su));
        CpStageNest *n=&w.nests.nest[0];
        float d=hypotf(n->food_x-n->x,n->food_z-n->z);
        assert(d>=15&&d<=30&&n->food_left==3);
        assert(cp_stage_water_depth(&w,n->food_x,n->food_z)==0&&cp_stage_walkable_from_nest(&w,n->food_x,n->food_z));
    }
    grazer(42);steps(49);assert(w.nests.nest[0].beat==0);steps(1);assert(w.nests.nest[0].beat==1);
    CpStageNest *n=&w.nests.nest[0];
    w.social.c[1].trust=40;w.social.c[2].trust=35;
    w.player.x=n->food_x;w.player.z=n->food_z;
    CpStageInput pick={.verb=CP_STAGE_EAT,.target=3300};
    for(int j=0;j<3;j++)assert(!cp_stage_order(&w,&pick));
    assert(cp_stage_order(&w,&pick)<0);
    w.player.x=0;w.player.z=0;
    cp_stage_set_walk(&w,1);   /* run is the default gait on main: a walker is ignored, so the approach walks (Alt) */
    CpStageInput gift={.verb=CP_STAGE_GIFT,.target=1,.move=0};assert(!cp_stage_order(&w,&gift));
    for(int j=0;j<100&&n->beat==1;j++)steps(1);
    assert(n->beat==2);assert(w.social.c[1].trust==65&&w.social.c[2].trust==60&&!w.social.c[2].bonded);steps(1);assert(n->call_n==3);
    int notes[4];memcpy(notes,n->call,sizeof notes);
    answer();assert(n->beat==3&&!w.social.c[0].bonded&&w.social.c[1].bonded&&!w.social.c[2].bonded);
    assert(cp_stage_pack_slot(&w,1)>=0);
    steps(1);assert(n->call_n==4);
    /* Full pack: a second bond waits at home. */
    w.social.c[3].bonded=1;assert(cp_stage_pack_add(&w,3)>=0);
    w.social.c[4].bonded=1;assert(cp_stage_pack_add(&w,4)>=0);
    answer();assert(w.social.c[2].bonded&&cp_stage_pack_slot(&w,2)<0);
    /* FL7 integration uses these existing slot primitives (verbs land in FL7). */
    cp_stage_pack_remove(&w,3);assert(cp_stage_pack_add(&w,2)>=0);
    grazer(42);n=&w.nests.nest[0];n->beat=2;steps(1);assert(!memcmp(notes,n->call,3*sizeof(int)));
    CpStageInput wrong={.verb=CP_STAGE_BEFRIEND,.target=1,.move=(n->call[0]+1)%CP_SOC_COUNT};
    int mood=w.social.c[0].mood;assert(!cp_stage_order(&w,&wrong));assert(w.social.c[0].mood==mood);steps(1);assert(n->scatter_t>0&&n->beat==1&&ev_count(36,5)==1);
    steps(400);assert(!n->scatter_t);
    grazer(42);n=&w.nests.nest[0];n->beat=2;steps(1);w.player.x=12;steps(1);assert(n->scatter_t>0&&n->beat==1);
    grazer(42);n=&w.nests.nest[0];w.player.x=-8;
    CpStageInput run={.verb=CP_STAGE_GO,.x=20,.sprint=1};assert(!cp_stage_order(&w,&run));steps(1);assert(n->scatter_t>0);
    grazer(42);steps(1);assert(!w.nests.nest[0].scatter_t);cp_stage_set_run(&w,1);steps(1);assert(w.nests.nest[0].scatter_t>0);
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    for(int j=0;j<2;j++){CpStageInput note={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[j]};assert(!cp_stage_order(&w,&note));}
    cp_stage_set_run(&w,1);
    CpStageInput last={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[2]};
    assert(!cp_stage_order(&w,&last));assert(n->scatter_t&&!w.social.c[1].bonded);
    grazer(42);n=&w.nests.nest[0];n->beat=2;w.social.c[1].trust=5;w.social.c[2].trust=30;
    steps(1);answer();assert(w.social.c[2].bonded&&!w.social.c[1].bonded);
    /* Walkers do not trigger the ordinary timid flee branch at 5 m. */
    grazer(7);n=&w.nests.nest[0];w.player.x=1;
    w.debug_flags&=~CP_STAGE_FLAG_AI_OFF;
    for(int j=0;j<3;j++){w.wild[j].goal_x=w.wild[j].x;w.wild[j].goal_z=w.wild[j].z;w.wild[j].roam_ticks=1000;}
    float px=w.wild[0].x,pz=w.wild[0].z;steps(1);
    assert(!n->scatter_t&&hypotf(w.wild[0].x-px,w.wild[0].z-pz)<.5f);   /* it does not walk off; the 1 m test spacing is closer than two bodies, so the keep-apart pass may nudge it (play-1128 542efd) */
    w.player.x=-3;cp_stage_set_run(&w,1);steps(1);assert(n->scatter_t>0);
    grazer(7);n=&w.nests.nest[0];n->beat=1;
    w.debug_flags&=~CP_STAGE_FLAG_AI_OFF;w.wild[0].speed=1;
    steps(20);assert(w.wild[0].speed<.05f);
    /* Timeout and bite fail once, keep mood, and lose exactly one beat. */
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    steps(41);assert(n->scatter_t&&n->beat==1);
    grazer(7);n=&w.nests.nest[0];n->beat=2;
    CpStageInput bite={.verb=CP_STAGE_ATTACK,.target=4,.move=CB_BITE};
    assert(!cp_stage_order(&w,&bite));steps(1);assert(n->scatter_t&&n->beat==1);
    /* Snapshot halfway through a call retains notes, cursor and deadline. */
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    CpStageInput first={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[0]};assert(!cp_stage_order(&w,&first));
    uint8_t *snap=malloc(cp_stage_snapshot_size());assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));free(snap);
    for(int j=0;j<30;j++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
    /* AI enabled: scatter runs out, then returns home rather than disappearing. */
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    CpStageInput bad={.verb=CP_STAGE_BEFRIEND,.target=1,.move=(n->call[0]+1)%4};assert(!cp_stage_order(&w,&bad));
    w.debug_flags&=~CP_STAGE_FLAG_AI_OFF;w.player.x=-100;w.player.z=-100;
    steps(180);for(int i=0;i<3;i++)assert(hypotf(w.wild[i].x-n->x,w.wild[i].z-n->z)>=24);
    steps(220);assert(!n->scatter_t&&!n->gone);
    for(int i=0;i<3;i++){assert(hypotf(w.wild[i].x-n->x,w.wild[i].z-n->z)<3);}
    /* A nest grazer fights; the same bonded Rondo outside a nest retreats. */
    for(int nest=0;nest<2;nest++){
        grazer(7);if(!nest)w.nests.nest[0].members&=~2u;
        w.social.c[1].bonded=1;assert(cp_stage_pack_add(&w,1)>=0);
        w.wild[1].x=1;w.wild[1].z=0;w.wild[3].x=3;w.wild[3].z=0;
        assert(!cp_stage_command(&w,"attack #4 bite"));
        for(int j=0;j<50&&w.active<0;j++)steps(1);
        assert(w.active==3);steps(1);
        int slot=cp_stage_pack_slot(&w,1);assert(slot>=0);
        assert(nest?w.pack.mode[slot]==CP_PACK_FIGHT:w.pack.mode[slot]==CP_PACK_RETREAT);
    }
    PASS("FL4 approach, 50 seed reeds, deterministic calls, two bonds, full slots, wrong/behind/run scatter");
}
/* FL7 HOME owns its family, while n_family=0 retains the old setup and hash. */
static void fl7_home(void){
    cp_stage_setup_default(&su,1);su.terrain=CP_STAGE_FLAT;su.n=0;su.n_nests=1;
    su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    assert(!cp_stage_reset(&w,&su));uint64_t empty=w.hash;
    su.n_family=3;for(int j=0;j<3;j++){su.family[j].x=su.nest_x+(float)(j+1)*2;su.family[j].z=su.nest_z;}
    assert(!cp_stage_reset(&w,&su)&&w.nests.nest[0].members==7);
    assert(!cp_stage_nest_targetable(&w,0));
    assert(cp_stage_social_species_present(&w)==0);
    /* Expanded setup round-trips without appending another family. */
    assert(!cp_stage_reset(&w2,&w.setup));assert(w2.hash==w.hash&&w2.setup.n==3);
    su.n_family=0;assert(!cp_stage_reset(&w,&su)&&w.hash==empty);
    su.n_family=3;su.family[0].x=su.nest_x+12;
    assert(cp_stage_reset(&w,&su)==-1);
    PASS("FL7 HOME membership, stable reset, opt-out hash and authored 11m bound");
}
int main(void){
    fl7_home();t1();t2();t3();t4();t5();t6();t7();fl4();
    printf("nest: all passed\n");
    return 0;
}
