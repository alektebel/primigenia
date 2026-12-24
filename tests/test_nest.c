/* FL2 nests you can break (docs/briefs/first-loop-2.md): the struct, the bite, the defenders, the break, the flight, save and restore.
 * One section per brief test. Run by `make test` (nest-test). */
#include "cpore/world.h"
#include "../apps/combat_bots.h"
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
    /* hashes of a world with no nests. Re-recorded 2026-12-09 at stage 8 / snapshot 24 after the merge of main's bite work (foe wind-up 6 ticks, foe bite x1.55,
     * core/include/cpore/combat.h): with the knobs at their old values (cp_combat_set_foe_bite_windup(3), cp_combat_set_foe_bite_damage(1.0)) the previous
     * values (seed 1 final 0x008a20a6a2ea1a09, seed 7 0xa571d9df0e54dcf9, seed 42 0x7d4bd97b06ea5eaf) are reproduced exactly, so the FL3/CR-1 code does not touch a nest-less world. */
    /* Re-recorded 2026-12-19 (ALPHA-5, A243.2): the player's health now returns out of a fight (core/src/stage_world.c heal_step, snapshot 26). The fuzz player fights, so its hp,
     * and with it the hashes, differ from here on; with heal_step switched off the values above are reproduced exactly (checked), so nothing else touched a nest-less world. */
    /* A251: even without nests this roster includes two roaming Espinodos. */
    /* Re-recorded 2026-12-22 (review-rules R6): the fuzz player fights tired, and a fighter's maximum stamina is now its body's own. Before: seed 1 0x66f0ee1b988cd49c /
     * 0xdc55e365e2b3141c, seed 7 0x6bbb5cffa0777ab5 (final unchanged) / 0x5f022e3b80343ee6, seed 42 0xec38206173b78a1b / 0x6ddcc5d4e71e2b26. */
    static const struct {uint32_t seed;uint64_t final,acc;} MAIN[3]={
        {1,0x543781eccfaa2912ULL,0x81901c79ba18c647ULL},{7,0x6bbb5cffa0777ab5ULL,0xe7d3bbadeeb39fe3ULL},{42,0x36d04f4c91d16168ULL,0x628d0ac4286cb152ULL}};
    for(int i=0;i<3;i++){
        uint64_t f,a;
        fuzz_world(MAIN[i].seed,&f,&a);
        if(f!=MAIN[i].final||a!=MAIN[i].acc){printf("fuzz seed %u: 0x%016llx, 0x%016llx\n",MAIN[i].seed,(unsigned long long)f,(unsigned long long)a);fflush(stdout);}
        assert(f==MAIN[i].final&&a==MAIN[i].acc);
    }
    PASS("no nests: the 10 000 tick fuzz hashes are bit-identical to the stage-10 baseline (seeds 1, 7, 42)");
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
    assert(CP_STAGE_SNAPSHOT_VERSION==27);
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
    int count=n->call_n;assert(count>=3&&count<=5);
    for(int j=0;j<count;j++){
        CpStageInput a={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[j]};
        assert(!cp_stage_order(&w,&a));steps(1);
    }
}
/* A quiet approach is relative to the live leader, including before beat 1. */
static void fl5_quiet(void){
    grazer(42);cp_stage_set_walk(&w,1);
    float x=0,z=0;
    assert(cp_stage_grazer_motion(&w,0,&x,&z));
    assert(x==w.wild[0].x&&z==w.wild[0].z);
    PASS("FL5 leader holds position during the initial quiet approach");
}
/* FL5 [S] opening content: raid before trust, one reed for the herd (review-rules R2: it was two, and a third for the second friend),
 * two phrases for the first friend, and the second friend sings for itself. the first growth needs 60 lifetime DNA (A242.11). */
static void fl5_content(void){
    grazer(42);
    su.n_family=1;su.family[0]=(CpStageSpawn){.x=1,.z=0};
    su.n_nests=3;
    su.nests[1]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    su.nests[2]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=75,.hp=300,.leader=-1};
    assert(!cp_stage_reset(&w,&su));
    CpStageDebug dbg={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_AI_OFF|CP_STAGE_FLAG_JOIN_NOW,0,0,0};
    assert(!cp_stage_debug(&w,&dbg));cp_stage_set_walk(&w,1);
    CpStageNest *n=&w.nests.nest[0];
    steps(60);assert(n->beat==0);
    w.nests.nest[2].raid_kind=CP_RAID_DONE;w.nests.nest[2].raid_t=0;
    steps(50);assert(n->beat==1);
    float lx=0,lz=0;assert(cp_stage_grazer_motion(&w,0,&lx,&lz));
    assert(lx==w.wild[0].x&&lz==w.wild[0].z);
    {
        w.player.x=n->food_x;w.player.z=n->food_z;assert(n->food_left==1);
        CpStageInput pick={.verb=CP_STAGE_EAT,.target=CP_REED_ID};assert(!cp_stage_order(&w,&pick));
        int left=n->food_left;assert(cp_stage_order(&w,&pick)<0&&n->food_left==left);
        w.player.x=w.wild[0].x;w.player.z=w.wild[0].z;
        CpStageInput gift={.verb=CP_STAGE_GIFT,.target=1};assert(!cp_stage_order(&w,&gift));
        assert(n->beat==2);
    }
    w.wild[0].fx=1;w.wild[0].fz=0;w.player.x=w.wild[0].x+1;
    steps(1);assert(n->call_n==3);int first[3];memcpy(first,n->call,sizeof first);
    answer();assert(n->beat==2&&!w.social.dna_by_source[CP_DNA_BOND]);
    steps(CP_HERD_AGAIN_T+1);assert(n->call_n==4&&!memcmp(first,n->call,sizeof first));   /* the same phrase and one note more */
    answer();assert(n->beat==3);
    assert(w.social.dna_by_source[CP_DNA_BOND]==6);
    /* Family fills one slot, so the first grazer automatically recruits. */
    assert(w.social.dna_by_source[CP_DNA_ALLY]==12);
    int friend=cp_stage_pack_slot(&w,1)>=0?1:2;
    cp_stage_pack_remove(&w,friend);assert(cp_stage_pack_add(&w,friend)>=0);
    assert(w.social.dna_by_source[CP_DNA_ALLY]==12);
    w.nests.nest[2].members=7;
    int radii[3]={42,48,67};   /* A251 + owner 2026-12-22 option A */
    for(int j=0;j<3;j++){w.wild[j].profile.radius_cm=radii[j];cp_stage_social_on_kill(&w,j);}
    assert(w.social.dna_by_source[CP_DNA_KILL]==12+24+36);
    /* Carcass pays the same tier as that creature's kill; one award per carcass. */
    w.active=-1;w.wild[0].dead=1;w.wild[0].hp=0;
    w.player.x=w.wild[0].x;w.player.z=w.wild[0].z;w.social.food=0;
    CpStageInput eat={.verb=CP_STAGE_EAT,.target=1};assert(!cp_stage_order(&w,&eat));
    steps(12);assert(w.social.dna_by_source[CP_DNA_CARCASS]==6);
    steps(12);assert(w.social.dna_by_source[CP_DNA_CARCASS]==6);
    PASS("FL5 raid-gated herd, one reed, two phrases and nonfarmable GL-0 DNA");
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
    /* review-rules R3: a wrong note repeats the call (it scattered the herd and took a beat); so does standing behind the leader (nothing happens at all). */
    int mood=w.social.c[0].mood;assert(!cp_stage_order(&w,&wrong));assert(w.social.c[0].mood==mood);steps(1);assert(!n->scatter_t&&n->beat==2&&n->call_n==3&&n->misses==1&&ev_count(36,5)==0&&ev_count(36,7)==1&&ev_count(36,4)==2);
    grazer(42);n=&w.nests.nest[0];n->beat=2;steps(1);w.player.x=12;steps(1);assert(!n->scatter_t&&n->beat==2&&n->call_n==3);
    grazer(42);n=&w.nests.nest[0];w.player.x=-8;
    CpStageInput run={.verb=CP_STAGE_GO,.x=20,.sprint=1};assert(!cp_stage_order(&w,&run));
    for(int j=0;j<10&&!n->scatter_t;j++)steps(1);                      /* it takes a stride or two to run at them */
    assert(n->scatter_t>0);
    grazer(42);n=&w.nests.nest[0];w.player.x=-8;run.x=-60;assert(!cp_stage_order(&w,&run));steps(20);assert(!n->scatter_t);   /* running away from them does not */
    grazer(42);n=&w.nests.nest[0];n->beat=2;w.player.x=-8;run.x=2;assert(!cp_stage_order(&w,&run));steps(20);assert(!n->scatter_t&&n->beat==2);   /* nor does running once they took the gift */
    grazer(42);n=&w.nests.nest[0];n->beat=2;w.social.c[1].trust=5;w.social.c[2].trust=30;
    steps(1);answer();assert(w.social.c[2].bonded&&!w.social.c[1].bonded);
    /* Walkers do not trigger the ordinary timid flee branch at 5 m. */
    grazer(7);n=&w.nests.nest[0];w.player.x=1;
    w.debug_flags&=~CP_STAGE_FLAG_AI_OFF;
    for(int j=0;j<3;j++){w.wild[j].goal_x=w.wild[j].x;w.wild[j].goal_z=w.wild[j].z;w.wild[j].roam_ticks=1000;}
    float px=w.wild[0].x,pz=w.wild[0].z;steps(1);
    assert(!n->scatter_t&&hypotf(w.wild[0].x-px,w.wild[0].z-pz)<.5f);   /* it does not walk off; the 1 m test spacing is closer than two bodies, so the keep-apart pass may nudge it (play-1128 542efd) */
    w.player.x=-8;w.player.speed=0;cp_stage_set_run(&w,1);
    {CpStageInput at={.verb=CP_STAGE_GO,.x=6};assert(!cp_stage_order(&w,&at));}
    for(int j=0;j<10&&!n->scatter_t;j++)steps(1);
    assert(n->scatter_t>0);
    grazer(7);n=&w.nests.nest[0];n->beat=1;
    w.debug_flags&=~CP_STAGE_FLAG_AI_OFF;w.wild[0].speed=1;
    steps(20);assert(w.wild[0].speed<.05f);
    /* R3: a note that never comes repeats the call; a bite scatters, and the gift they took still counts. */
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    steps(41);assert(!n->scatter_t&&n->beat==2&&n->misses==1&&n->call_n==3&&!n->call_i);
    grazer(7);n=&w.nests.nest[0];n->beat=2;
    CpStageInput bite={.verb=CP_STAGE_ATTACK,.target=4,.move=CB_BITE};
    assert(!cp_stage_order(&w,&bite));steps(1);assert(!n->scatter_t);      /* #4 is a raider beside them: no threat to them */
    grazer(7);n=&w.nests.nest[0];n->beat=2;bite.target=2;assert(!cp_stage_order(&w,&bite));steps(1);assert(n->scatter_t&&n->beat==2);
    /* Snapshot halfway through a call retains notes, cursor and deadline. */
    grazer(7);n=&w.nests.nest[0];n->beat=2;steps(1);
    CpStageInput first={.verb=CP_STAGE_BEFRIEND,.target=1,.move=n->call[0]};assert(!cp_stage_order(&w,&first));
    uint8_t *snap=malloc(cp_stage_snapshot_size());assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));free(snap);
    for(int j=0;j<30;j++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
    /* AI enabled: scatter runs out, then returns home rather than disappearing. */
    grazer(7);n=&w.nests.nest[0];n->beat=1;w.player.x=-9;
    CpStageInput bad={.verb=CP_STAGE_GO,.x=6};assert(!cp_stage_order(&w,&bad));
    for(int j=0;j<20&&!n->scatter_t;j++)steps(1);
    assert(n->scatter_t>0&&w.active<0);w.order=(CpStageInput){0};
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
    PASS("FL4 approach, 50 seed reeds, deterministic calls, two bonds, full slots, wrong/late notes repeat, run-at and bite scatter");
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
/* FL3: scheduled raid state survives snapshots; egg custody is conserved. */
static void raid_setup(uint32_t seed){
    float d[]={70,73,76};mk(3,d,300,CP_NEST_RAIDER,0);
    su.seed=seed;su.multi=1;su.n_nests=3;su.nests[0].x=70;
    for(int i=0;i<2;i++){su.wild[i].profile.radius_cm=42;su.wild[i].profile.hp=45;}
    su.nests[1]=(CpStageNestSpawn){.kind=CP_NEST_GRAZER,.x=40,.z=40,.leader=-1};
    su.nests[2]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    assert(!cp_stage_reset(&w,&su));
    w.debug_flags=CP_STAGE_FLAG_AI_OFF;
}
static void fl3(void){
    for(uint32_t seed=1;seed<=50;seed++){
        raid_setup(seed);int due=w.nests.nest[0].raid_t;
        assert(due>=700&&due<=1000);
        assert(!cp_stage_reset(&w2,&su));assert(w2.nests.nest[0].raid_t==due);
        steps(due);assert(!ev_count(35,0));steps(1);assert(ev_count(35,0)==1);
        assert(w.nests.nest[0].raider!=0);
    }
    raid_setup(7);CpStageNest *n=&w.nests.nest[0];steps(n->raid_t+1);
    int i=0;while(!(n->raider&(1u<<i)))i++;
    int eggs=w.parts.eggs;w.wild[i].x=w.wild[i].z=0;steps(1);
    assert(w.parts.eggs==eggs-1&&n->eggs_held==1&&ev_count(35,1)==1);
    cp_stage_raid_hit(&w,i);assert(!n->eggs_held&&n->food_left==1&&ev_count(35,2)==1);
    w.player.x=n->food_x;w.player.z=n->food_z;
    CpStageInput pick={.verb=CP_STAGE_EAT,.target=3300};
    assert(!cp_stage_order(&w,&pick));assert(w.parts.eggs==eggs&&!n->food_left&&ev_count(35,3)==1);
    assert(cp_stage_order(&w,&pick)<0);
    raid_setup(7);n=&w.nests.nest[0];w.parts.eggs=1;steps(n->raid_t+1);
    i=0;while(!(n->raider&(1u<<i)))i++;w.wild[i].x=w.wild[i].z=0;steps(1);
    assert(w.parts.eggs==1&&!n->eggs_held);
    raid_setup(7);n=&w.nests.nest[0];steps(n->raid_t+1);i=0;while(!(n->raider&(1u<<i)))i++;
    w.wild[i].x=w.wild[i].z=0;steps(1);w.wild[i].x=n->x;w.wild[i].z=n->z;steps(1);
    assert(n->eggs_held==1);cp_stage_raid_hit(&w,i);assert(n->eggs_held==1&&!n->food_left);
    /* ALPHA-3: the scout dies on its way back without a hit event (a kill by an ally, a fall): the egg drops where it died and can be picked up. */
    {raid_setup(7);n=&w.nests.nest[0];int eg=w.parts.eggs;steps(n->raid_t+1);i=0;while(!(n->raider&(1u<<i)))i++;
     w.wild[i].x=w.wild[i].z=0;steps(1);assert(n->eggs_held==1&&n->raid_kind==CP_RAID_RETURN);
     w.wild[i].x=-5;w.wild[i].z=-6;w.wild[i].dead=1;w.wild[i].hp=0;steps(1);
     assert(!n->eggs_held&&n->food_left==1&&n->raid_kind==CP_RAID_DONE&&ev_count(35,2)==1);
     assert(n->food_x==-5.f&&n->food_z==-6.f);
     w.player.x=n->food_x;w.player.z=n->food_z;
     CpStageInput pk={.verb=CP_STAGE_EAT,.target=3300};assert(!cp_stage_order(&w,&pk));assert(w.parts.eggs==eg&&ev_count(35,3)==1);}
    /* Broken mound returns the stolen egg; existing FL2 break tests cover reward and flight. */
    w.player.x=n->x;w.player.z=n->z;w.debug_flags=CP_STAGE_FLAG_AI_OFF;
    for(int j=0;j<3;j++)w.wild[j].dead=1;
    assert(!bite_order(0));bite_until(2000,0);assert(n->state==CP_NEST_BROKEN&&!n->eggs_held);
    raid_setup(42);n=&w.nests.nest[0];int first=n->raid_t;steps(first+2401);
    assert(ev_count(35,4)==1);steps(2400);assert(ev_count(35,4)==2);
    n->state=CP_NEST_BROKEN;steps(2400);assert(ev_count(35,4)==2);
    /* Mid-raid save/restore and a real hit through CR-1's roster. */
    raid_setup(7);n=&w.nests.nest[0];steps(n->raid_t+1);i=0;while(!(n->raider&(1u<<i)))i++;
    w.wild[i].x=w.wild[i].z=0;steps(1);
    uint8_t *snap=malloc(cp_stage_snapshot_size());assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));free(snap);
    for(int t=0;t<20;t++){cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);assert(w.hash==w2.hash);}
    for(int t=0;t<250&&!n->food_left;t++){
        CpStageInput in={.verb=CP_STAGE_ATTACK,.target=i+1,.move=CB_BITE};cp_stage_step(&w,&in);
    }
    assert(n->food_left==1&&!n->eggs_held&&w.bot.sidestep_first);
    /* Grazer raid damage floors at 70%, even after prolonged contact, and
     * never heals a grazer that was already hurt by another source. */
    raid_setup(42);n=&w.nests.nest[0];n->raid_kind=CP_RAID_GRAZER;n->raider=1;
    w.nests.nest[1].leader=2;w.nests.nest[1].members=4;
    w.wild[0].x=44;w.wild[0].z=40;w.wild[2].x=45;w.wild[2].z=40;
    n->members&=~4u;float full=w.wild[2].profile.hp;steps(100);
    assert(w.wild[2].hp>=full*.7f&&w.wild[2].hp<full&&!w.wild[2].dead&&w.nests.nest[1].scatter_t);
    w.wild[2].hp=full*.5f;steps(1);assert(w.wild[2].hp==full*.5f);
    /* A won raider fight near grazers advances exactly one current beat;
     * deferred while scattering, with no repeat advancement. */
    n->raid_kind=CP_RAID_DONE;n->raider=0;w.active=0;w.player.x=40;w.player.z=40;cp_stage_raid_win(&w);w.active=-1;
    w.nests.nest[1].scatter_t=0;w.nests.nest[1].beat=1;cp_stage_set_walk(&w,1);steps(1);
    assert(w.nests.nest[1].beat==2&&!w.nests.nest[1].raid_kind);steps(1);assert(w.nests.nest[1].beat==2);
    w.active=0;w.player.x=-100;cp_stage_raid_win(&w);w.active=-1;assert(!w.nests.nest[1].raid_kind);
    PASS("FL3 50 seed timing/replay, theft, last egg, drop/pick, home custody, break, grazer cadence");
}
/* A song duel outranks the raid walk (stage_world.c: nest flee, song hold, raid motion, grazer motion): a raider on its sortie that is being sung to stops
 * heading for the egg while the duel holds, and with the duel over without a bond the raid rule takes it again (it keeps walking HOME). */
static void fl3_song_over_raid(void){
    raid_setup(7);w.debug_flags=CP_STAGE_FLAG_NO_FACEOFF;
    CpStageNest *n=&w.nests.nest[0];steps(n->raid_t+1);
    int i=0;while(!(n->raider&(1u<<i)))i++;
    assert(n->raid_kind==CP_RAID_HOME);
    const float hx=(float)w.setup.nest_x,hz=(float)w.setup.nest_z;
#define HOME_D(j) (sqrtf((w.wild[j].x-hx)*(w.wild[j].x-hx)+(w.wild[j].z-hz)*(w.wild[j].z-hz)))
    for(int t=0;t<400&&w.wild[i].x>52.f;t++)steps(1);
    assert(w.wild[i].x<=52.f&&w.wild[i].x>20.f);                 /* on its way, not yet home */
    w.player.x=w.wild[i].x;w.player.z=w.wild[i].z+12.f;          /* beside its path, away from its own home: it is not hostile, and the pull to the ring does not carry it towards the egg */
    CpStageInput on={.verb=CP_STAGE_NOTE,.move=-1,.dir=1};cp_stage_step(&w,&on);
    steps(2);
    assert(w.song.singer==i&&cp_stage_song_holds(&w,i));
    const float d0=HOME_D(i);float dmin=d0;
    for(int t=0;t<60;t++){
        w.player.x=w.wild[i].x;w.player.z=w.wild[i].z+12.f;      /* the player keeps its place beside the raider */
        steps(1);
        const float d=HOME_D(i);if(d<dmin)dmin=d;
        assert(w.song.singer==i&&n->raid_kind==CP_RAID_HOME&&!n->eggs_held);
    }
    /* it did not walk on towards the egg: free, 60 ticks would be 12 m or more at its jog */
    assert(dmin>d0-1.5f);
    assert(!w.social.c[i].bonded&&n->raider&(1u<<i));
    CpStageInput off={.verb=CP_STAGE_NOTE,.move=-1,.dir=0};cp_stage_step(&w,&off);
    steps(2);
    assert(!cp_stage_song_holds(&w,i));
    const float d1=HOME_D(i);
    steps(60);
    assert(HOME_D(i)<d1-6.f&&n->raid_kind==CP_RAID_HOME&&(n->raider&(1u<<i)));   /* the raid walk took it again */
    PASS("FL3 a raider that is sung to holds while the duel does and resumes its walk home when it ends");
}
static void fl3_party(void){
    raid_setup(42);CpStageNest *n=&w.nests.nest[0];
    n->members=3;n->raid_kind=CP_RAID_DONE;n->raid_t=1;
    CpStageNest *g=&w.nests.nest[1];g->members=4;g->leader=2;
    w.wild[2].species=0;w.wild[2].profile=CP_STAGE_SPECIES[0].profile;
    w.wild[2].hp=w.wild[2].profile.hp;w.wild[2].home_x=w.wild[2].x=g->x;w.wild[2].home_z=w.wild[2].z=g->z;
    w.player.x=-100;w.player.z=-100;w.debug_flags=0;int scatter_seen=0;
    for(int t=0;t<600;t++){
        steps(1);scatter_seen|=g->scatter_t>0;
        assert(!w.wild[2].dead&&w.wild[2].hp>=w.wild[2].profile.hp*.7f);
    }
    assert(ev_count(35,4)==1&&scatter_seen);
    raid_setup(42);n=&w.nests.nest[0];n->members=3;n->raider=3;n->raid_kind=CP_RAID_GRAZER;
    w.wild[0].x=3;w.wild[0].z=0;w.wild[1].x=5;w.wild[1].z=2;
    CpStageInput in={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_BITE};
    for(int t=0;t<10&&w.active<0;t++)cp_stage_step(&w,&in);
    assert(w.active==0&&w.fight.used&&cp_stage_foe_fighting(&w,1));
    assert(w.combat.tick<=1&&w.bot.sidestep_first&&w.fight.bot[1].sidestep_first);
    /* Exercise finish_by's real victory hook, not just the help flag helper.
     * Leader stays far enough from the player that quiet approach cannot
     * advance this beat on its own; its nest is within the help radius. */
    g=&w.nests.nest[1];g->members=4;g->leader=2;g->x=0;g->z=20;g->beat=0;
    for(int ci=1;ci<w.combat.n;ci++)if(w.combat.c[ci].team==1)w.combat.c[ci].hp=1;
    cp_stage_set_walk(&w,1);
    for(int t=0;t<200&&w.active>=0;t++){
        in.target=w.active+1;cp_stage_step(&w,&in);
    }
    assert(w.outcome==CP_STAGE_VICTORY&&g->raid_kind==1&&!n->raider); /* help waits for the scattered herd */
    n->raid_kind=CP_RAID_DONE;n->raider=0;g->scatter_t=0;steps(1);
    assert(g->beat==1&&!g->raid_kind);
    PASS("FL3 moving grazer raid scatters without killing; CR-1 tick-zero party and real victory help hook");
}
/* FL3 population table uses the real stage roster, delayed family joins and face-off.
 * Player policy: cover the pack for 20 ticks, then bite every five ticks and rest
 * below cost. Dodge policy reads the visible tell, leaves the attack uncommitted,
 * and uses the existing counter bot's contact-time dodge (no future RNG reads).
 * FL3's requested two siblings are measured separately from A174's three at hatch. */
static int fl3_charges,fl3_dodges;
static CpCombatProfile fl3_player;
static float fl3_tired,fl3_tired_foes;   /* R6: the stamina everybody on that side comes with (0 = full) */
static void fl3_starter(void){
    char json[16384];FILE *f=fopen("godot/game/data/starters/e_first.json","rb");assert(f);
    size_t n=fread(json,1,sizeof json-1,f);fclose(f);json[n]=0;
    CpLineageForm form;assert(!cp_stage_genome_form(json,&form));fl3_player=form.profile;
    assert(fl3_player.radius_cm==51);   /* A251, same projection as Profile.from_studio */
    printf("FL3 starter mouth=%d carnivore=%d radius=%d hp=%.0f\n",fl3_player.mouth,fl3_player.carnivore,fl3_player.radius_cm,fl3_player.hp);
}
static int raid_duel(uint32_t seed,int foes,int friends,int dodge,int scout,int *lost){
    cp_stage_setup_default(&su,seed);su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.multi=1;
    su.player=fl3_player;
    su.n=foes+1;su.n_family=friends>0?2:0;
    su.wild[foes]=(CpStageSpawn){.x=-150,.z=-150,.home_x=-150,.home_z=-150,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile}; /* stable family ids in paired +grazer runs */
    for(int j=0;j<su.n_family;j++)su.family[j]=(CpStageSpawn){.x=-3,.z=(float)(j*4-2)};
    su.n_nests=2;su.nests[1]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=8,.hp=300,.leader=0,.members=(1u<<foes)-1};
    for(int j=0;j<foes;j++){
        int role=scout?CP_RAIDER_SCOUT:(foes==3&&j==2?CP_RAIDER_LEADER:CP_RAIDER_GUARD);
        CpCombatProfile p=cp_stage_raider_profile(role);
        su.wild[j]=(CpStageSpawn){.x=7+j,.z=(float)(j*3-3),.home_x=8,.species=2,.bot=-1,.profile=p};
    }
    if(friends==3){su.wild[foes]=(CpStageSpawn){.x=-2,.z=4,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
        su.n_nests=3;su.nests[2]=(CpStageNestSpawn){.kind=CP_NEST_GRAZER,.leader=foes,.members=1u<<foes,.x=-2,.z=4};}
    assert(!cp_stage_reset(&w,&su));w.grace_until=1;
    if(fl3_tired>0)w.player.stamina=fl3_tired;
    if(fl3_tired_foes>0)for(int j=0;j<foes;j++)w.wild[j].stamina=fl3_tired_foes;
    if(friends==3){w.social.c[foes].bonded=1;assert(cp_stage_pack_add(&w,foes)>=0);}
    CpBot reactor;bot_init(&reactor,BOT_SPAM,seed^1234);reactor.spam_move=CB_DODGE;
    for(int t=0;t<1800;t++){
        CpStageInput in={0};CpCombatAction defence={0};
        int react=dodge&&w.active>=0&&bot_decide(&reactor,&w.combat,0,1,&defence)&&defence.verb==CB_V_DODGE;
        if(react){in.verb=CP_STAGE_DODGE;in.target=w.active+1;in.dir=defence.dir;}
        else if(w.active>=0&&w.combat.tick<20){in.verb=CP_STAGE_HEADING;in.hx=-32767;}
        else if((t%5==0||!w.started)&&w.player.stamina>12&&(!dodge||w.active<0||(w.bot.side_st!=2&&w.combat.c[1].move!=CB_CHARGE))){in.verb=CP_STAGE_ATTACK;in.target=w.active>=0?w.active+1:1;in.move=CB_BITE;}
        cp_stage_step(&w,&in);
        if(w.active>=0&&w.combat.c[1].move==CB_CHARGE&&w.combat.c[1].phase==CB_PH_WINDUP&&w.combat.c[1].ptick==1)fl3_charges++;
        if(in.verb==CP_STAGE_DODGE&&w.accepted[0])fl3_dodges++;
        if(w.started&&w.active<0)break;
    }
    *lost=0;for(int i=0;i<w.setup.n;i++)if(cp_stage_family(&w,i)&&w.wild[i].dead)(*lost)++;
    return w.outcome==CP_STAGE_VICTORY;
}
/* A chosen lunge must survive the target walking closer during the tell. */
static void fl3_committed_tell(void){
    CpCombatSetup s={0};s.flat=1;s.n=2;s.seed=42;
    for(int i=0;i<2;i++){s.c[i].prof=CP_STAGE_SPECIES[2].profile;s.c[i].x=16+i*5;s.c[i].y=20;s.c[i].team=i;}
    CpCombatWorld cw;cp_combat_reset(&cw,&s);cp_combat_fo_enable(&cw,1,0);
    CpBot b;bot_init(&b,BOT_GREEDY,42);b.sidestep_first=1;
    b.side_st=2;b.side_t=0;b.fo_atk=5;b.spam_move=CB_CHARGE;
    /* The original charge was chosen at range; now bite is the greedy winner. */
    cw.c[1].x=cw.c[0].x+1.5f;
    CpCombatAction a;assert(bot_decide(&b,&cw,1,0,&a));
    assert(a.verb==CB_V_ATTACK&&a.move==CB_CHARGE);
    PASS("FL3 a telegraphed lunge stays committed when the target closes");
}
/* A223 amendment: a raider's face-off bite does x1.0, the same bite by another foe (same body, same target, same distance) does the A223 factor. */
static void fl3_raider_bite_factor(void){
    const float k=cp_combat_foe_bite_damage();
    assert(k>1.01f);   /* the factor is on: the test is about who is exempt */
    CpCombatProfile raider=cp_stage_raider_profile(CP_RAIDER_GUARD),plain=raider;
    assert(cp_combat_is_raider_profile(&raider));
    plain.charge=1;assert(!cp_combat_is_raider_profile(&plain));   /* the wild Espinodo has charge 1 */
    float dmg[2];
    for(int v=0;v<2;v++){
        CpCombatSetup s={0};s.flat=1;s.n=2;s.seed=42;
        for(int i=0;i<2;i++){s.c[i].prof=v==1&&i==1?plain:raider;s.c[i].x=16+i*1.0f;s.c[i].y=20;s.c[i].team=i;}
        CpCombatWorld cw;cp_combat_reset(&cw,&s);cp_combat_fo_enable(&cw,1,0);
        CpCombatPreview p;cp_combat_preview(&cw,1,CB_BITE,0,&p);
        assert(p.damage>0);dmg[v]=p.damage;
    }
    assert(fabsf(dmg[1]/dmg[0]-k)<1e-3f);
    PASS("FL3 a raider's bite does x1.0, another foe's bite the A223 factor");
}
static void fl3_balance(void){
    fl3_starter();
    const int foes[]={1,1,3,3,1,1},friends[]={2,2,2,3,0,0};
    int wins[6],losses[6];
    for(int row=0;row<6;row++){
        int win=0,lost=0;fl3_charges=fl3_dodges=0;
        for(int seed=1;seed<=200;seed++){int l;win+=raid_duel(seed,foes[row],friends[row],row==5,row==0,&l);lost+=l;}
        wins[row]=win;losses[row]=lost;
        printf("FL3 balance row=%d foes=%d friends=%d dodge=%d wins=%.1f%% siblings_lost=%.3f\n",row,foes[row],friends[row],row==5,win*.5,lost/200.);printf("  charges=%d accepted_dodges=%d\n",fl3_charges,fl3_dodges);
    }
    assert(wins[0]>=196&&wins[1]>=170);
    assert(wins[2]>=100&&wins[2]<=150&&wins[3]>=140);
    assert(wins[4]>=80&&wins[4]<=120&&wins[5]-wins[4]>=20);
    assert(losses[2]<=140&&losses[3]<=140);
    PASS("FL3 all six 200-seed balance bands and mean sibling loss <=0.7");
}
/* R6 (review-rules): the same fights when a side comes tired from the fight before. The maximum is the body's own, so a tired fighter recovers inside the fight;
 * before R6 it was whatever it came with. Measured, not banded: only "coming tired is worse than coming rested, and never hopeless" is asked. */
static void fl3_tired_table(void){
    static const int foes[]={1,3,3,1},friends[]={0,2,3,2};
    for(int row=0;row<4;row++)for(int who=0;who<3;who++){
        fl3_tired=who==1?0:20.f;fl3_tired_foes=who==0?0:20.f;int win=0;
        for(int seed=1;seed<=200;seed++){int l;win+=raid_duel(seed,foes[row],friends[row],0,0,&l);}
        printf("R6 tired foes=%d friends=%d %s come with 20 stamina: wins=%.1f%%\n",foes[row],friends[row],who==0?"player":who==1?"raiders":"both",win*.5);
    }
    fl3_tired=fl3_tired_foes=0;
}
int main(void){
    fl5_content();fl5_quiet();fl3_committed_tell();fl3_raider_bite_factor();fl3_balance();fl3_tired_table();fl3();fl3_song_over_raid();fl3_party();fl7_home();t1();t2();t3();t4();t5();t6();t7();fl4();
    printf("nest: all passed\n");
    return 0;
}
