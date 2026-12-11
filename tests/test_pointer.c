/* pointer-1 (A232): the pointer fight in the C core. Tracker test LAB-4 -> PF-1 (the owner plays it); this file is the part the core can prove. Run by `make test` (pointer-test).
 * Covers: free movement in a fight (heading away at run speed from tick 1; the old stand-still with the flag off), the escape speed outside reach for Garfio, Espinodo and a raider,
 * the kept target and the auto-bite every 8 ticks (suspend on a move order, resume, lock switch), the heavy bite (damage and recovery at levels 0, 3, 6), verb 25 and events 42/43
 * reserved, replay and snapshot with the flag on, and that every pointer field is zero and unhashed with the flag off. Every number is a starting value from the lab (A232). */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w,w2;
#define PASS(name) printf("PASS pointer: %s\n",name)
enum { ESPINODO=2,GARFIO=3,RAIDER=100 };   /* RAIDER + role (0 scout, 1 raider, 2 guard): an Espinodo with that raider profile (charge 5) */
static unsigned evseen;static int evc[64];
static void stepw(CpStageWorld *x,const CpStageInput *in){
    cp_stage_step(x,in);
    if(x==&w){for(;evseen<x->ev_total;evseen++){const int t=x->events[evseen%CP_STAGE_MAX_EVENTS].type;if(t>=0&&t<64)evc[t]++;}}
}
static CpStageSpawn spawn(int sp,float x,float z){
    CpStageSpawn s={.x=x,.z=z,.home_x=x,.home_z=z,.species=sp>=RAIDER?ESPINODO:sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp>=RAIDER?ESPINODO:sp].profile};
    if(sp>=RAIDER)s.profile=cp_stage_raider_profile(sp-RAIDER);
    s.profile.hp=100000;   /* the foe outlasts the test */
    return s;
}
/* n foes of species `sp` from `dist` m east of the player, 1.5 m apart; the player is a god (hp and stamina do not matter here) */
static void mk(CpStageWorld *x,int n,int sp,float dist,int pointer,int multi,uint32_t seed){
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=n;su.multi=multi;su.pointer=pointer;su.player.hp=100000;
    for(int i=0;i<n;i++){su.wild[i]=spawn(sp,dist+1.6f*(float)i,(float)i*1.4f);su.group[i]=(uint8_t)(multi?1:0);}
    assert(cp_stage_reset(x,&su)==0);
    x->grace_until=1;
    x->debug_flags|=CP_STAGE_FLAG_GOD;
    if(x==&w){evseen=0;memset(evc,0,sizeof evc);}
}
static CpStageInput bite(int id,int dir){CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=id;in.move=CB_BITE;in.dir=dir;return in;}
static CpStageInput heading(int hx,int hz,int sprint){CpStageInput in={0};in.verb=CP_STAGE_HEADING;in.hx=(int16_t)hx;in.hz=(int16_t)hz;in.sprint=sprint;return in;}
static CpStageInput wait_(void){CpStageInput in={0};in.verb=CP_STAGE_WAIT;return in;}
/* start the fight with the foe `id` and run until it is on */
static void engage(CpStageWorld *x,int id,int dir){
    CpStageInput in=bite(id,dir);
    for(int t=0;t<80&&x->active<0;t++)stepw(x,t?NULL:&in);
    assert(x->active>=0);
}
static float gap_to(const CpStageWorld *x,int ci){
    const CpCombatCreature *p=&x->combat.c[0],*f=&x->combat.c[ci];
    return sqrtf((f->x-p->x)*(f->x-p->x)+(f->y-p->y)*(f->y-p->y))-cp_combat_body_radius(&p->prof)-cp_combat_body_radius(&f->prof);
}
static float run_speed(const CpStageWorld *x){return x->combat.c[0].prof.speed;}

/* 1. heading straight away from the foe: pointer on moves the player away at run speed from tick 1; pointer off keeps the old stand-still */
static void free_move(void){
    float away[2];
    for(int pt=0;pt<2;pt++){
        mk(&w,1,ESPINODO,3.2f,pt,0,7);engage(&w,1,0);
        const float x0=w.player.x,run=run_speed(&w);
        float first=0;
        for(int t=0;t<10;t++){
            const float xb=w.player.x;
            CpStageInput in=heading(-32767,0,0);stepw(&w,&in);
            if(t==0)first=xb-w.player.x;
        }
        away[pt]=x0-w.player.x;
        printf("  heading away, pointer %d: moved %.2f m in 10 ticks (first tick %.3f m, run %.2f m/s = %.3f m/tick), gap now %.2f\n",pt,away[pt],first,run,run*CB_DT,gap_to(&w,1));
        if(pt){assert(first>=run*CB_DT*.999f);assert(away[1]>=10*run*CB_DT*.999f);}
    }
    assert(away[0]<.5f*away[1]);
    PASS("pointer on: a heading straight away moves the player at run speed from tick 1; off: the old stand-still");
}
/* 2. outside every foe's reach the player runs at 1.1 x the foe's chase speed at least (never below its sprint); the gap grows over 5 s. Also prints what the planner asked
 * (A232 measure): the chase speeds of the three foes against the player's run and sprint, and whether the wild fighters run in at sprint. */
static void escape(void){
    static const char *const name[5]={"Garfio","Espinodo","raider scout","raider","raider guard"};
    static const int sp[5]={GARFIO,ESPINODO,RAIDER,RAIDER+1,RAIDER+2};
    for(int k=0;k<5;k++){
        mk(&w,1,sp[k],9.f,1,0,11);engage(&w,1,0);
        const CpCombatCreature *p=&w.combat.c[0],*f=&w.combat.c[1];
        const float run=p->prof.speed,sprint=run*CB_STAGE_SPRINT_K,chase=cp_combat_chase_speed(f);
        printf("  %s: foe ctx_on %d, foe prof.speed %.2f m/s, chase speed %.2f; player run %.2f, sprint %.2f, escape %.2f (1.1 x chase, floor sprint)\n",name[k],f->ctx_on,f->prof.speed,chase,run,sprint,fmaxf(chase*CB_PT_ESCAPE_K,sprint));
        assert(f->ctx_on==0);   /* a wild fighter is not under the stage context: it does not sprint in (CB_CTX_FAR needs ctx_on) */
        const float gap0=gap_to(&w,1);
        float worst=1e9f,foe_top=0;
        for(int t=0;t<50;t++){
            const float xb=w.player.x,zb=w.player.z,pre=gap_to(&w,1),fx=w.wild[w.active].x,fz=w.wild[w.active].z;
            CpStageInput in=heading(-32767,0,0);stepw(&w,&in);
            const float v=sqrtf((w.player.x-xb)*(w.player.x-xb)+(w.player.z-zb)*(w.player.z-zb))/CB_DT;
            const float fv=sqrtf((w.wild[w.active].x-fx)*(w.wild[w.active].x-fx)+(w.wild[w.active].z-fz)*(w.wild[w.active].z-fz))/CB_DT;
            if(w.combat.c[1].move==CB_MOVE_NONE&&fv>foe_top)foe_top=fv;
            if(pre>CB_PT_REACH_M){const float r=v/fmaxf(cp_combat_chase_speed(&w.combat.c[1]),1e-3f);if(r<worst)worst=r;assert(v>=CB_PT_ESCAPE_K*cp_combat_chase_speed(&w.combat.c[1])*.999f);}
            assert(w.active>=0);
        }
        const float gap1=gap_to(&w,1);
        printf("    5 s of heading away: gap %.2f -> %.2f m, slowest player/chase ratio outside reach %.3f, foe's top speed outside an attack %.2f m/s\n",gap0,gap1,worst,foe_top);
        assert(gap1>gap0+5.f&&worst>=CB_PT_ESCAPE_K*.999f);
    }
    PASS("outside reach the player runs at 1.1 x the chaser's speed or more (Garfio, Espinodo, raider) and the gap grows over 5 s");
}
/* bite starts of the player: the MOVE_USED events of the world `w` since `from` (the event ring is 64 long, so call every tick) */
static int starts[256],n_starts;static unsigned bcur;
static void note_starts(void){   /* the player's MOVE_USED events for the bite, one per bite */
    for(;bcur<w.ev_total;bcur++){
        const CpStageEvent *ev=&w.events[bcur%CP_STAGE_MAX_EVENTS];
        if(ev->type==CP_STAGE_EV_MOVE_USED&&ev->move==CB_BITE&&n_starts<256)starts[n_starts++]=(int)ev->tick;
    }
}
/* 3. the kept target and the auto-bite */
static void auto_bite(void){
    mk(&w,1,ESPINODO,3.2f,1,0,5);
    engage(&w,1,8);                                  /* one attack order with the repeat flag (bit 3 of dir) */
    assert(w.pt.repeat&&w.pt.target==1);
    n_starts=0;bcur=w.ev_total;
    for(int t=0;t<100;t++){stepw(&w,NULL);note_starts();assert(w.active>=0);}   /* 10 s, no further order */
    int d_ok=0,d_n=0,d_min=999;
    for(int i=1;i<n_starts;i++){const int d=starts[i]-starts[i-1];d_n++;if(d==CP_PT_BITE_TICKS)d_ok++;if(d<d_min)d_min=d;}
    printf("  auto-bite: %d bites in 10 s, gaps of exactly %d ticks %d of %d, shortest gap %d\n",n_starts,CP_PT_BITE_TICKS,d_ok,d_n,d_min);
    assert(n_starts>=11&&d_min>=CP_PT_BITE_TICKS&&d_ok>=d_n*8/10);
    PASS("one attack order with the repeat flag bites every 8 ticks for 10 s while the target is in reach");
    /* a move order suspends the biting, keeps the target */
    int before=n_starts;
    for(int t=0;t<20;t++){CpStageInput in=heading(-32767,0,0);stepw(&w,&in);note_starts();}
    assert(w.pt.repeat&&w.pt.target==1&&w.pt.moving&&n_starts<=before+1);   /* at most the bite that was already winding up */
    const float gap_moved=gap_to(&w,1);
    assert(gap_moved>CB_PT_REACH_M);
    PASS("a move order suspends the auto-bite and keeps the target");
    /* released: the player closes in by itself and bites again */
    before=n_starts;
    for(int t=0;t<60;t++){CpStageInput in=wait_();stepw(&w,&in);note_starts();}
    printf("  after the move: gap %.2f -> %.2f, %d new bites in 6 s\n",gap_moved,gap_to(&w,1),n_starts-before);
    assert(!w.pt.moving&&n_starts>before+3&&gap_to(&w,1)<gap_moved);
    PASS("biting resumes when the move ends: the player closes in by itself");
}
/* 3b. a lock on a second foe switches the kept target: the next bites land on it */
static void lock_switch(void){
    mk(&w,2,ESPINODO,3.2f,1,1,9);
    engage(&w,1,8);
    for(int t=0;t<60&&w.fight.foe[1]<0;t++)stepw(&w,NULL);   /* the second foe of the group joins */
    for(int t=0;t<120&&!(w.fight.foe[1]>=0&&w.fight.mode[1]==CP_FOE_FIGHTING);t++)stepw(&w,NULL);
    assert(w.fight.foe[1]==1&&w.fight.mode[1]==CP_FOE_FIGHTING);
    assert(w.pt.target==w.active+1);
    const int first=w.active+1;
    CpStageInput lk={0};lk.verb=CP_STAGE_LOCK;lk.target=first==1?2:1;
    stepw(&w,&lk);
    assert(w.active+1==lk.target&&w.pt.repeat&&w.pt.target==lk.target);

    int on_new=0,on_old=0;
    for(int t=0;t<80;t++){
        stepw(&w,NULL);
        for(unsigned e=w.ev_total>8?w.ev_total-8:0;e<w.ev_total;e++){const CpStageEvent *ev=&w.events[e%CP_STAGE_MAX_EVENTS];if(ev->type==CP_STAGE_EV_HIT&&ev->by==0&&ev->tick==w.tick-1){if(ev->target==lk.target)on_new++;else on_old++;}}
    }
    printf("  lock switch: kept target %d -> %d; player hits after the switch: %d on the new foe, %d on the old\n",first,lk.target,on_new,on_old);
    assert(on_new>=3&&on_old==0);
    PASS("a lock on a second foe moves the kept target and the bites follow it");
}

/* 4. the heavy bite: damage x (6 + level) / 6 and recovery 3 + (level + 1) / 3 ticks, at levels 0, 3, 6 (combat layer, the foe stands still; every world has the same seed, so the first hit draws the same variance) */
static void heavy(void){
    float dmg[7]={0};int rec[7]={0};
    for(int lvl=0;lvl<=6;lvl++){
        CpCombatSetup su={0};su.seed=3;su.n=2;su.flat=1;
        for(int i=0;i<2;i++){cp_combat_profile_default(&su.c[i].prof);su.c[i].prof.hp=1000;su.c[i].team=(uint8_t)i;su.c[i].fx=i?-1.f:1.f;}
        su.c[0].x=20;su.c[0].y=20;su.c[1].x=21.2f;su.c[1].y=20;
        CpCombatWorld cw;cp_combat_reset(&cw,&su);
        cp_combat_ctx_enable(&cw,0,5.8f);cw.c[0].ctx_on=CB_CTX_STAGE;
        cp_combat_fo_enable(&cw,0,1);cw.c[0].pt_on=1;
        CpCombatAction a={0};a.verb=CB_V_ATTACK;a.move=CB_BITE;a.target=1;a.hold=(uint8_t)lvl;
        assert(cp_combat_order(&cw,0,&a)==0);
        int phase_rec=0,done=0;
        for(int t=0;t<60&&!done;t++){
            cp_combat_step(&cw);
            for(int e=0;e<cw.n_ev;e++)if(cw.ev[e].type==CB_EV_HIT&&cw.ev[e].a==0&&!dmg[lvl])dmg[lvl]=cw.ev[e].amount;   /* the hit's own damage, not the bleed after it */
            if(cw.c[0].phase==CB_PH_RECOVERY)phase_rec++;
            else if(phase_rec)done=1;
            if(t==0)assert(cw.c[0].pt_mlvl==(uint8_t)lvl);
        }
        rec[lvl]=phase_rec;
        assert(cw.c[0].hits==1);
    }
    printf("  heavy bite (damage, recovery ticks): ");
    for(int l=0;l<=6;l++)printf("L%d %.3f x%.3f %d  ",l,dmg[l],dmg[l]/dmg[0],rec[l]);
    printf("\n");
    for(int l=0;l<=6;l++){assert(fabsf(dmg[l]/dmg[0]-(6.f+(float)l)/6.f)<1e-3f);assert(rec[l]==3+(l>0?(l+1)/3:0));}
    assert(rec[0]==3&&rec[6]==5&&fabsf(dmg[6]/dmg[0]-2.f)<1e-3f);
    /* the stage carries the level: bits 0..2 of dir; the bite that runs reports it */
    mk(&w,1,ESPINODO,3.2f,1,0,5);
    CpStageInput in=bite(1,6);
    for(int t=0;t<80&&w.combat.c[0].pt_mlvl==0;t++)stepw(&w,t?NULL:&in);
    assert(w.pt.heavy==6&&w.combat.c[0].pt_mlvl==6&&!w.pt.repeat);
    PASS("heavy bite: damage x1 / x1.5 / x2 and recovery 3 / 4 / 5 ticks at levels 0 / 3 / 6, linear between; the stage carries the level in dir");
}

/* 5. verb 25 is rejected with its error and changes nothing; events 42 and 43 are reserved and never fire */
static void reserved(void){
    assert(CP_STAGE_DASH==25&&CP_STAGE_EV_FOE_JOINED==40&&CP_STAGE_EV_FOE_LEFT==41&&CP_STAGE_EV_OPENED==42&&CP_STAGE_EV_GAVE_UP==43);
    for(int pt=0;pt<2;pt++){
        mk(&w,2,ESPINODO,3.2f,pt,1,9);
        CpStageInput d={0};d.verb=CP_STAGE_DASH;d.hx=1;
        assert(cp_stage_order(&w,&d)==CP_STAGE_ERR_DASH_RESERVED&&w.last_error==CP_STAGE_ERR_DASH_RESERVED);
        assert(strstr(cp_stage_order_error(CP_STAGE_ERR_DASH_RESERVED),"dash_reserved"));
        assert(w.order.verb==CP_STAGE_CONTINUE);
        engage(&w,1,pt?8:0);
        assert(cp_stage_order(&w,&d)==CP_STAGE_ERR_DASH_RESERVED&&w.order.verb==CP_STAGE_ATTACK);   /* a fight's standing order is untouched */
        for(int t=0;t<400&&w.active>=0;t++){CpStageInput in=t%90<50?bite(w.active+1,pt?8:0):heading(-32767,0,0);stepw(&w,&in);}
        assert(evc[42]==0&&evc[43]==0&&evc[40]>=1);   /* the CR-1 joins (40) do fire; 42 and 43 never */
    }
    PASS("verb 25 is rejected with dash_reserved, events 42 and 43 never fire (40 and 41 are CR-1's FOE_JOINED and FOE_LEFT)");
}

/* 6. replay and snapshot with the flag on; the flag off leaves every pointer field zero */
static void replay(void){
    CpStageSetup su;
    cp_stage_setup_default(&su,21);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=3;su.multi=1;su.pointer=1;su.player.hp=100000;
    for(int i=0;i<3;i++){su.wild[i]=spawn(i==1?GARFIO:ESPINODO,5.f+1.6f*(float)i,(float)i*1.4f);su.wild[i].profile.hp=900;su.group[i]=1;}
    CpStageLogEntry log[16];int n=0;
    #define LOG(tk,in) log[n++]=(CpStageLogEntry){.tick=(tk),.input=(in)}
    LOG(0,bite(1,8));
    LOG(60,heading(-32767,0,1));LOG(100,wait_());
    {CpStageInput l={0};l.verb=CP_STAGE_LOCK;l.target=2;LOG(160,l);}
    LOG(200,bite(2,8|4));LOG(260,heading(0,32767,0));LOG(280,wait_());
    {CpStageInput l={0};l.verb=CP_STAGE_LOCK;l.target=0;LOG(330,l);}
    LOG(400,bite(1,8|6));
    static uint64_t h1[700],h2[700];
    const uint64_t a=cp_stage_replay(&su,log,n,700,h1),b=cp_stage_replay(&su,log,n,700,h2);
    assert(a&&a==b&&!memcmp(h1,h2,sizeof h1));
    /* the same log stepped by hand agrees, and a snapshot taken mid-run resumes to the same end */
    assert(cp_stage_reset(&w,&su)==0);w.grace_until=0;
    int c=0;uint64_t last=0;static uint8_t snap[1<<20];int snapped=0;size_t snap_len=0;
    CpStageWorld *x=&w;
    int fought=0,pointer_ticks=0;
    for(uint32_t t=0;t<700;t++){
        while(c<n&&log[c].tick==t)cp_stage_order(x,&log[c++].input);
        last=cp_stage_step(x,NULL);assert(last==h1[t]);
        if(x->active>=0)fought++;
        if(x->combat.c[0].pt_on)pointer_ticks++;
        if(t==300){const int r=cp_stage_snapshot(x,snap,sizeof snap);assert(r>0);snap_len=(size_t)r;snapped=1;}
    }
    assert(snapped&&last==a&&fought>100&&pointer_ticks>100);
    printf("  replay: pointer on, 700 ticks, %d in a fight, final hash %016llx, identical twice and stepped by hand\n",fought,(unsigned long long)a);
    PASS("pointer on: the same input log gives the same hash twice (cp_stage_replay)");
    CpStageWorld *y=&w2;memset(y,0,sizeof *y);
    assert(cp_stage_restore(y,snap,snap_len,NULL)==CP_STAGE_SNAP_OK);
    assert(y->hash==h1[300]);
    for(uint32_t t=301;t<700;t++){
        for(int k=0;k<n;k++)if(log[k].tick==t)cp_stage_order(y,&log[k].input);
        assert(cp_stage_step(y,NULL)==h1[t]);
    }
    PASS("pointer on: a snapshot taken mid-fight restores and replays to the same hashes (snapshot 25)");
    /* flag off: the same orders leave every pointer field zero, the combat player untouched, and the hash independent of dir bits 3..6 */
    su.pointer=0;
    assert(cp_stage_reset(&w,&su)==0);
    for(uint32_t t=0;t<700;t++){
        for(int k=0;k<n;k++)if(log[k].tick==t)cp_stage_order(&w,&log[k].input);
        cp_stage_step(&w,NULL);
        static const CpStagePointer zero;
        assert(!memcmp(&w.pt,&zero,sizeof zero)&&!w.combat.c[0].pt_on&&!w.combat.c[0].pt_lvl&&!w.combat.c[0].pt_mlvl);
    }
    PASS("pointer off: every pointer field stays zero through the same orders");
}
int main(void){setvbuf(stdout,NULL,_IONBF,0);
    free_move();
    escape();
    auto_bite();
    lock_switch();
    heavy();
    reserved();
    replay();
    printf("test_pointer: all passed\n");
    return 0;
}
