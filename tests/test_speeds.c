/* faceoff-1 (tracker test SP1, plan docs/plans/faceoff.md section 3): one game speed multiplier M (motion.jog_k = 1.87), run by default,
 * Shift sprints (run x 1.5, drains the bar), Alt walks. Everything goes through the public world API.
 *   build/speeds_test */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w,w2;
static float heights[256*256];
static CpStageField field={256,128,.5f,64,heights,NULL,987};
static CpStageInput east={.verb=CP_STAGE_HEADING,.hx=32767};
static int checks;
#define CHECK(c) do{checks++;if(!(c)){fprintf(stderr,"FAIL %s:%d %s\n",__FILE__,__LINE__,#c);exit(1);}}while(0)
static void reset_w(CpStageWorld *x,int radius_cm){
    CpStageSetup s;cp_stage_setup_default(&s,1);s.n=0;s.nest_x=-3;s.nest_z=0;
    s.terrain=CP_STAGE_FIELD;s.player.radius_cm=(uint16_t)radius_cm;
    memset(x,0,sizeof *x);assert(!cp_stage_attach_field(x,&field));assert(!cp_stage_reset(x,&s));
    x->player.x=-55;x->player.z=0;x->player.fx=1;x->player.fz=0;
}
/* the physical law: v = sqrt(Fr g h) x M, h = 0.56 r */
static float law(float fr,int radius_cm){return sqrtf(fr*9.81f*.56f*(radius_cm*.01f))*CP_STAGE_GAME_K;}
/* steady speed after `ticks` ticks heading east in a gait: 0 run, 1 sprint, 2 walk */
static float steady(int radius_cm,int gait,int ticks){
    reset_w(&w,radius_cm);
    if(gait==CP_GAIT_SPRINT)cp_stage_set_run(&w,1);
    if(gait==CP_GAIT_WALK)cp_stage_set_walk(&w,1);
    for(int i=0;i<ticks;i++)cp_stage_step(&w,&east);
    return w.player.speed;
}
/* ticks from standing to 95 % of the run speed */
static int ticks_to_95(int radius_cm,float top){
    reset_w(&w,radius_cm);
    for(int i=1;i<80;i++){cp_stage_step(&w,&east);if(w.player.speed>=.95f*top)return i;}
    return -1;
}
/* length of a jump (m) and its airtime (ticks), from a steady gait */
static float jump_len(int radius_cm,int gait,int *air){
    reset_w(&w,radius_cm);
    if(gait==CP_GAIT_SPRINT)cp_stage_set_run(&w,1);
    if(gait==CP_GAIT_WALK)cp_stage_set_walk(&w,1);
    if(gait==3){for(int i=0;i<5;i++)cp_stage_step(&w,NULL);}
    else for(int i=0;i<30;i++)cp_stage_step(&w,&east);
    const float x0=w.player.x;assert(cp_stage_jump(&w)==0);
    int n=0;while(w.falling&&n<100){cp_stage_step(&w,gait==3?NULL:&east);n++;}
    *air=n;return w.player.x-x0;
}
/* RULE-1 / A251. Drive the real steering on flat ground. Roam toward +x,
 * flee from a player behind, or chase a player just inside the territory. */
static float wild_speed(int species,int radius,int intent){
    CpStageSetup s;cp_stage_setup_default(&s,1);
    s.terrain=CP_STAGE_FLAT;s.n=1;s.nest_x=-30;s.nest_z=0;s.player.radius_cm=51;
    s.wild[0]=(CpStageSpawn){.species=species,.bot=-1,.profile=CP_STAGE_SPECIES[species].profile};
    s.wild[0].profile.radius_cm=(uint16_t)radius;
    memset(&w,0,sizeof w);CHECK(!cp_stage_reset(&w,&s));
    w.player.x=intent>0?8:-30;w.player.z=0;
    w.tick=CP_STAGE_GRACE_TICKS+1;
    if(intent<0)w.social.c[0].leave_ticks=40;
    CpStageCreature *e=&w.wild[0];
    e->fx=1;e->fz=0;e->goal_x=20;e->goal_z=0;e->roam_ticks=40;
    for(int t=0;t<7;t++)cp_stage_step(&w,NULL);
    CHECK(w.active<0&&e->x>0);
    return e->speed;
}
static void rule_one(void){
    const int sizes[]={42,48,67};   /* the raid sizes: A251 + owner 2026-12-22 option A */
    for(int i=0;i<3;i++){
        int r=sizes[i];
        float walk=wild_speed(2,r,0),flee=wild_speed(2,r,-1);
        CHECK(fabsf(walk/wild_speed(0,r,0)-.6f)<.005f);
        CHECK(fabsf(flee/wild_speed(0,r,-1)-.6f)<.005f);
        CHECK(fabsf(wild_speed(2,r,1)-flee)<.005f);
        for(int t=0;t<30&&w.active<0;t++)cp_stage_step(&w,NULL);
        CHECK(w.active==0);
        CHECK(fabsf(w.combat.c[1].prof.speed-law(2.2f,r))<.005f);
        /* A raid uses the pack planner and the undamped sprint gait. */
        CpStageSetup s;cp_stage_setup_default(&s,1);
        s.terrain=CP_STAGE_FLAT;s.n=1;s.n_nests=2;
        s.wild[0]=(CpStageSpawn){.x=70,.home_x=70,.species=2,.bot=-1,.profile=CP_STAGE_SPECIES[2].profile};
        s.wild[0].profile.radius_cm=r;
        s.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=70,.hp=300,.leader=0,.members=1};
        s.nests[1]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
        CHECK(!cp_stage_reset(&w,&s));
        w.nests.nest[0].raid_kind=CP_RAID_HOME;
        w.nests.nest[0].raider=1;
        w.nests.nest[0].raid_t=(int)w.tick+2400;   /* it set out now, as raid_step leaves it: a sortie older than CP_RAID_SORTIE_T ends */
        w.wild[0].fx=-1;w.wild[0].fz=0;
        for(int t=0;t<20;t++)cp_stage_step(&w,NULL);
        CHECK(fabsf(w.wild[0].speed/law(2.2f,r)-.6f)<.005f);
        printf("Espinodo %d cm walk %.3f chase/flee %.3f m/s\n",r,walk,flee);
    }
    float starter=steady(51,CP_GAIT_WALK,40);
    CHECK(fabsf(cp_stage_nest_reach(&w)-2.01f)<.001f);
    CHECK(fabsf(starter/law(.24f,64)-sqrtf(51.f/64))<.005f);
    float chase=wild_speed(2,60,1),garfio=wild_speed(3,50,1);
    printf("starter walk %.3f vs Espinodo %.3f and Garfio %.3f m/s\n",starter,chase,garfio);
    CHECK(chase<starter&&starter<garfio);
    /* Click-to-bite with the projected starter against each valley body.
     * Garfio uses garfio_profile (50 cm), the other three use 60 cm. */
    for(int sp=0;sp<4;sp++){
        CpStageSetup s;cp_stage_setup_default(&s,1);
        s.terrain=CP_STAGE_FLAT;s.n=1;s.pointer=1;s.nest_x=s.nest_z=0;
        s.player=(CpCombatProfile){.radius_cm=51,.mouth=2,.hp=100,.stamina=100,.speed=4,.carnivore=1};
        s.wild[0]=(CpStageSpawn){.x=3,.home_x=3,.species=sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp].profile};
        s.wild[0].profile.radius_cm=sp==3?50:60;
        CHECK(!cp_stage_reset(&w,&s));
        CpStageInput eat={.verb=CP_STAGE_EAT,.target=1};
        CHECK(cp_stage_social_reach(&w,&eat)>.51f+cp_combat_body_radius(&w.wild[0].profile));
        CpStageInput bite={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_BITE,.dir=8};
        const float hp=w.wild[0].hp;
        for(int t=0;t<80&&w.wild[0].hp>=hp;t++)cp_stage_step(&w,t?NULL:&bite);
        CHECK(w.wild[0].hp<hp);
    }
}
int main(void){
    for(int j=0;j<256;j++)for(int i=0;i<256;i++)heights[j*256+i]=0;
    rule_one();
    /* 1. Starter B (b_runner: C profile radius 64 cm, hip 0.358 m): walk / run / sprint 2.0 / 6.0 / 9.0 +- 0.1 m/s on flat ground (owner numbers, M = 2.16) */
    const float walkB=steady(64,CP_GAIT_WALK,40),runB=steady(64,CP_GAIT_RUN,40),sprintB=steady(64,CP_GAIT_SPRINT,40);
    printf("real starter (r 0.64): walk %.2f run %.2f sprint %.2f m/s\n",walkB,runB,sprintB);
    CHECK(fabsf(walkB-2.0f)<.1f&&fabsf(runB-6.0f)<.1f&&fabsf(sprintB-9.0f)<.1f);
    /* bodies of other sizes follow sqrt(r) x M (Froude number kept, A39), within 2 % */
    const int radii[]={45,60,64,85,150,300};
    for(unsigned k=0;k<sizeof radii/sizeof *radii;k++){
        const float a=steady(radii[k],CP_GAIT_WALK,50),b=steady(radii[k],CP_GAIT_RUN,50),c=steady(radii[k],CP_GAIT_SPRINT,50);
        printf("  r %.2f m: walk %.2f (law %.2f) run %.2f (law %.2f) sprint %.2f (law %.2f)\n",radii[k]*.01f,a,law(.24f,radii[k]),b,law(2.2f,radii[k]),c,law(2.2f,radii[k])*CP_STAGE_SPRINT_K);
        CHECK(fabsf(a/law(.24f,radii[k])-1)<.02f);
        CHECK(fabsf(b/law(2.2f,radii[k])-1)<.02f);
        CHECK(fabsf(c/(law(2.2f,radii[k])*CP_STAGE_SPRINT_K)-1)<.02f);
    }
    /* 2. the sprint drains 10 a tick, refuses to start under 150 and drops at 0; run and walk never drain */
    reset_w(&w,85);cp_stage_set_run(&w,1);
    for(int i=0;i<5;i++){cp_stage_step(&w,&east);CHECK(w.run_stamina==1000-10*(i+1));}
    int n=0;while(w.running==CP_GAIT_SPRINT&&n<300){cp_stage_step(&w,&east);n++;}
    CHECK(w.run_stamina==0&&w.running==CP_GAIT_RUN&&n>90&&n<100);   /* about 10 s from full */
    cp_stage_step(&w,&east);CHECK(w.run_stamina==5);                /* the default run does not drain: the bar refills (+5 a tick) */
    w.run_stamina=149;cp_stage_set_run(&w,1);CHECK(w.running!=CP_GAIT_SPRINT);
    w.run_stamina=150;cp_stage_set_run(&w,1);CHECK(w.running==CP_GAIT_SPRINT);
    reset_w(&w,85);for(int i=0;i<60;i++)cp_stage_step(&w,&east);CHECK(w.run_stamina==1000);
    reset_w(&w,85);cp_stage_set_walk(&w,1);for(int i=0;i<60;i++)cp_stage_step(&w,&east);CHECK(w.run_stamina==1000&&w.running==CP_GAIT_WALK);
    /* 3. from standing to 95 % of the run speed: 5 ticks (0.5 s). The same measure on main before this change: 5 ticks for a run (set_run) and 6 for the
     * default walk, starter B (the brief said 'about 0.9 s'; the measured value is 0.5-0.6 s, and the new one is inside +-10 % of it plus one tick of resolution) */
    const int t95=ticks_to_95(64,runB);
    printf("stand to 95 %% of run: %d ticks (%.1f s)\n",t95,t95*.1f);
    CHECK(t95>=5&&t95<=6);
    /* 5. a running jump covers 2.4-3.2 m, a standing one stays under 0.1 m (the jump itself is unchanged: apex 0.8 x hip) */
    printf("jump (r cm, gait): length m / air ticks\n");
    const int jr[]={60,85,64};   /* 64 cm is the C profile radius of Starter B (b_runner) */
    for(int k=0;k<3;k++){
        int a0,a1,a2,a3;
        const float lw=jump_len(jr[k],CP_GAIT_WALK,&a0),lr=jump_len(jr[k],CP_GAIT_RUN,&a1),ls=jump_len(jr[k],CP_GAIT_SPRINT,&a2),lz=jump_len(jr[k],3,&a3);
        printf("  r %d: walk %.2f m (%d ticks), run %.2f m (%d), sprint %.2f m (%d), standing %.2f m (%d)\n",jr[k],lw,a0,lr,a1,ls,a2,lz,a3);
        /* the brief's band (2.4-3.2 m at run) holds for the r 0.6 body (2.52 m); starter B's hop lasts 6 ticks (0.6 s: the apex .8 x 0.476 m = 0.38 m
         * is 0.56 s of air, rounded up to the 10 Hz tick), so at 5.99 m/s it is 3.59 m, over the band. The jump is not changed (owner A166): it is
         * reported, and checked here only as run speed x airtime. */
        if(jr[k]==60)CHECK(lr>=2.4f&&lr<=3.2f);
        if(jr[k]==64)CHECK(lr>=2.4f&&lr<=3.2f);
        CHECK(fabsf(lr-steady(jr[k],CP_GAIT_RUN,40)*.1f*a1)<.08f*lr);
        CHECK(lz<.1f);
        CHECK(lw<lr&&lr<ls);
    }
    /* 6. in a fight the combat profile speed of the player is its run gait (the arena keeps its own); the combat goldens are a separate test */
    {
        CpStageSetup s;cp_stage_setup_default(&s,5);s.terrain=CP_STAGE_FLAT;s.n=1;s.nest_x=-30;s.nest_z=0;s.player.radius_cm=85;
        s.wild[0]=(CpStageSpawn){.x=3,.z=0,.home_x=3,.home_z=0,.species=3,.bot=-1,.profile=CP_STAGE_SPECIES[3].profile};
        memset(&w,0,sizeof w);assert(!cp_stage_reset(&w,&s));w.player.x=0;w.player.z=0;
        CpStageInput atk={.verb=CP_STAGE_ATTACK,.target=1,.move=CB_BITE};
        for(int i=0;i<60&&w.active<0;i++)cp_stage_step(&w,&atk);
        CHECK(w.active==0);
        const float runp=sqrtf(2.2f*9.81f*.56f*.85f)*w.motion.jog_k,runw=sqrtf(2.2f*9.81f*.56f*cp_combat_body_radius(&w.wild[0].profile))*w.motion.jog_k;
        printf("fight profile speed: player %.2f (run %.2f), wild %.2f (run %.2f)\n",w.combat.c[0].prof.speed,runp,w.combat.c[1].prof.speed,runw);
        CHECK(fabsf(w.combat.c[0].prof.speed-runp)<1e-3f&&fabsf(w.combat.c[1].prof.speed-runw)<1e-3f);
        CHECK(w.combat.c[0].ctx_on==CB_CTX_STAGE);
    }
    /* 7. same seed and same inputs: same hash. A version-4 gait byte is not supported (CP_STAGE_VERSION 5 refuses version-4 snapshots). */
    {
        uint64_t h1=0,h2=0;
        for(int rep=0;rep<2;rep++){
            reset_w(&w,85);
            for(int i=0;i<120;i++){
                if(i==20)cp_stage_set_run(&w,1);
                if(i==70)cp_stage_set_run(&w,0);
                if(i==80)cp_stage_set_walk(&w,1);
                cp_stage_step(&w,&east);
            }
            if(rep)h2=cp_stage_hash(&w);else h1=cp_stage_hash(&w);
        }
        CHECK(h1==h2&&h1!=0);
        reset_w(&w2,85);size_t sz=cp_stage_snapshot_size();uint8_t *b=malloc(sz);
        CHECK(cp_stage_snapshot(&w2,b,sz)>0);b[12]=4;   /* the engine version field of the 48-byte header */
        CHECK(cp_stage_restore(&w,b,sz,&field)!=0);free(b);
    }
    printf("PASS speeds (%d checks)\n",checks);
    return 0;
}
