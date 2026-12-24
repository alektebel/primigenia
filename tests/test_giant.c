/* A257: the giant of the pass as the alpha has it (CP_OBSTACLE_GIANT, world.h): solid, untouchable, harmless, and nobody gets past it.
 * Every number tested is a STARTING VALUE. Run by `make test` (giant-test). Flat ground, the nest at the origin, the giant 60 m north in a pass 16 m wide
 * whose walls are obstacles; it stands 5 m off the middle, as in the valley. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static CpStageWorld w,w2;
static CpStageSetup su;
static uint8_t snap[1<<20];
#define GX 5.f
#define GZ -60.f
#define R 2.5f
static void world(int giant,int n){
    cp_stage_setup_default(&su,7);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=n;su.pointer=1;su.player.radius_cm=51;
    for(int i=0;i<n;i++)su.wild[i]=(CpStageSpawn){.x=0,.z=-70.f-i*3,.home_x=0,.home_z=-70.f,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
    su.n_obstacles=0;
    for(int k=0;k<30;k++)for(int s=-1;s<=1;s+=2)su.obstacles[su.n_obstacles++]=(CpStageObstacle){s*10.f,-40.f-k*1.5f,2.f,0};
    if(giant)su.obstacles[su.n_obstacles++]=(CpStageObstacle){GX,GZ,R,CP_OBSTACLE_GIANT};
    assert(!cp_stage_reset(&w,&su));
}
static float gap(void){return hypotf(w.player.x-GX,w.player.z-GZ);}
static int shoves(uint32_t from){
    int n=0;
    for(uint32_t k=from;k<w.ev_total;k++)if(k+CP_STAGE_MAX_EVENTS>=w.ev_total)n+=w.events[k%CP_STAGE_MAX_EVENTS].type==CP_STAGE_EV_GIANT&&w.events[k%CP_STAGE_MAX_EVENTS].by==0;
    return n;
}
int main(void){
    /* the starting values make sense against the body: a shove outruns a sprint, and the guarded circle covers the pass from wall to wall */
    assert(CP_GIANT_GUARD_M>GX+8.f);
    /* somebody who only looks: 30 m away for five minutes, nothing at all happens to them */
    world(1,0);w.player.x=0;w.player.z=-30;const float hp=w.player.hp;
    for(int t=0;t<3000;t++)cp_stage_step(&w,NULL);
    assert(w.player.hp==hp&&w.player.x==0&&w.player.z==-30&&shoves(0)==0);
    puts("PASS giant: five minutes of looking from 30 m: not touched");
    /* every way in: held keys and clicks, at every gait, from every start across the pass, aimed at it, beside it and far past it */
    int runs=0;float far=0,near=99;
    for(int gait=0;gait<3;gait++)for(int sx=-7;sx<=7;sx+=2)for(int tx=-7;tx<=7;tx+=2)for(int click=0;click<2;click++){
        world(1,0);w.player.x=sx;w.player.z=-42;
        for(int t=0;t<400;t++){
            cp_stage_set_run(&w,gait==1);cp_stage_set_walk(&w,gait==2);
            CpStageInput a={.verb=CP_STAGE_GO,.x=tx,.z=-95};
            if(!click){float dx=tx-w.player.x,dz=-95-w.player.z,l=hypotf(dx,dz);a=(CpStageInput){.verb=CP_STAGE_HEADING,.hx=(int)(dx/l*32767),.hz=(int)(dz/l*32767)};}
            cp_stage_step(&w,click&&t%30?NULL:&a);
            if(-w.player.z>far)far=-w.player.z;
            if(gap()<near)near=gap();
            assert(w.player.hp==hp&&!w.player.dead);
        }
        assert(w.player.z>GZ-1.f);                                          /* never past it (held against the wall beside it at most) */
        CpStageInput home={.verb=CP_STAGE_GO,.x=0,.z=-20};assert(!cp_stage_order(&w,&home));   /* and never held: the way back is open */
        cp_stage_set_run(&w,0);cp_stage_set_walk(&w,0);
        for(int t=0;t<200;t++)cp_stage_step(&w,NULL);
        assert(hypotf(w.player.x,w.player.z+20)<1.f);
        runs++;
    }
    printf("PASS giant: %d tries to get past it: furthest %.1f m of 60, nearest %.1f m, no damage, always free to walk home\n",runs,(double)far,(double)near);
    /* soak 4: jumping past it. It took no notice of a body in the air, so held keys with sprint and Space went by */
    float over=0;int jumps=0;
    for(int gait=0;gait<2;gait++)for(int sx=-7;sx<=7;sx++)for(int tx=-7;tx<=7;tx+=2)for(int phase=0;phase<20;phase+=3){
        world(1,0);w.player.x=sx;w.player.z=-42;
        for(int t=0;t<300;t++){
            cp_stage_set_run(&w,gait==0);
            float dx=tx-w.player.x,dz=-95-w.player.z,l=hypotf(dx,dz);CpStageInput a={.verb=CP_STAGE_HEADING,.hx=(int)(dx/l*32767),.hz=(int)(dz/l*32767)};
            if(t>=phase&&w.player.z<-46)jumps+=cp_stage_jump(&w)==0;
            cp_stage_step(&w,&a);
            if(-w.player.z>over)over=-w.player.z;
        }
    }
    printf("giant: %d jumps, furthest %.1f m (it stands at 60)\n",jumps,(double)over);
    assert(over<-GZ+1.f);
    /* the same without the giant: the pass is open (the test would be empty otherwise) */
    world(0,0);w.player.z=-42;for(int t=0;t<200;t++){CpStageInput a={.verb=CP_STAGE_HEADING,.hz=-32767};cp_stage_step(&w,&a);}assert(w.player.z<-80);
    /* bites: there is nothing to target; the order that a click on it gives is refused and nothing changes */
    world(1,0);w.player.z=-54;w.player.x=GX;
    for(int id=2000;id<=2060;id++){CpStageInput a={.verb=CP_STAGE_ATTACK,.target=id};assert(cp_stage_order(&w,&a)!=0);}
    cp_stage_step(&w,NULL);assert(shoves(0)==1);
    for(int t=0;t<200;t++){CpStageInput a={.verb=CP_STAGE_ATTACK,.target=2060};cp_stage_step(&w,&a);}
    assert(w.active<0&&w.player.hp==hp&&gap()>=CP_GIANT_REACH_M);
    puts("PASS giant: it cannot be bitten; the biter is shoved out of reach");
    /* animals in the pass behind it come back in, and nobody is hurt */
    world(1,4);float whp[4];for(int i=0;i<4;i++)whp[i]=w.wild[i].hp;
    w.wild[0].x=0;w.wild[0].z=-62;w.wild[1].x=-4;w.wild[1].z=-66;
    for(int t=0;t<60;t++)cp_stage_step(&w,NULL);
    for(int i=0;i<2;i++)assert(w.wild[i].z>GZ-CP_GIANT_GUARD_M&&w.wild[i].hp==whp[i]&&!w.wild[i].dead);
    /* save in the middle of a shove: the same future */
    world(1,0);w.player.x=GX;w.player.z=GZ+4;
    for(int t=0;t<41;t++)cp_stage_step(&w,NULL);
    w.player.x=GX;w.player.z=GZ+4;
    const size_t len=cp_stage_snapshot_size();assert(len<=sizeof snap&&cp_stage_snapshot(&w,snap,sizeof snap)>=0&&cp_stage_restore(&w2,snap,len,NULL)==0);
    for(int t=0;t<100;t++){CpStageInput a={.verb=CP_STAGE_HEADING,.hz=-32767};assert(cp_stage_step(&w,&a)==cp_stage_step(&w2,&a));}
    puts("PASS giant: saved in the middle of a shove, the same hashes after loading");
    /* a save from before the giant: it is added once, nobody is left inside it, and the save made after that loads and goes on the same */
    world(0,1);w.player.x=GX;w.player.z=GZ+1;w.wild[0].x=GX+1;w.wild[0].z=GZ;
    assert(cp_stage_giant_add(&w,GX,GZ,R)==1&&cp_stage_giant_add(&w,GX,GZ,R)==0&&gap()>=R+.51f&&hypotf(w.wild[0].x-GX,w.wild[0].z-GZ)>R);
    assert(cp_stage_giant_add(&w,NAN,0,R)==-1);
    assert(cp_stage_snapshot(&w,snap,sizeof snap)>=0&&cp_stage_restore(&w2,snap,len,NULL)==0);
    float north=0;for(int t=0;t<300;t++){CpStageInput a={.verb=CP_STAGE_HEADING,.hz=-32767};assert(cp_stage_step(&w,&a)==cp_stage_step(&w2,&a));north=fminf(north,w.player.z);}
    assert(north>GZ-2.f);
    puts("PASS giant: a save without it gets it on loading");
    return 0;
}
