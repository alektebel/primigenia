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
        float gap_last=gap0;
        for(int t=0;t<50;t++){
            const float xb=w.player.x,zb=w.player.z,pre=gap_to(&w,1),fx=w.wild[w.active].x,fz=w.wild[w.active].z;
            CpStageInput in=heading(-32767,0,0);stepw(&w,&in);
            const float v=sqrtf((w.player.x-xb)*(w.player.x-xb)+(w.player.z-zb)*(w.player.z-zb))/CB_DT;
            const float fv=sqrtf((w.wild[w.active].x-fx)*(w.wild[w.active].x-fx)+(w.wild[w.active].z-fz)*(w.wild[w.active].z-fz))/CB_DT;
            if(w.combat.c[1].move==CB_MOVE_NONE&&fv>foe_top)foe_top=fv;
            if(pre>CB_PT_REACH_M){const float r=v/fmaxf(cp_combat_chase_speed(&w.combat.c[1]),1e-3f);if(r<worst)worst=r;assert(v>=CB_PT_ESCAPE_K*cp_combat_chase_speed(&w.combat.c[1])*.999f);}
            if(w.active<0){assert(w.outcome==CP_STAGE_FLED);break;}   /* pointer-4: the foe gives up after 4 s and the runner's gap passes the lock range: the fight ends as a flight, the escape worked */
            gap_last=gap_to(&w,1);
        }
        const float gap1=gap_last;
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
    int out_at[256];int out_run=0,out_n=0;   /* pointer-4: hits now knock the body back, so the target is sometimes out of reach; the ticks out of reach between two bite starts */
    for(int t=0;t<100;t++){
        CpCombatPreview pv;cp_combat_preview(&w.combat,0,CB_BITE,1,&pv);if(!pv.in_reach)out_run++;
        const int before=n_starts;
        stepw(&w,NULL);note_starts();assert(w.active>=0);
        if(n_starts>before&&out_n<256){out_at[out_n++]=out_run;out_run=0;}
    }   /* 10 s, no further order */
    int d_ok=0,d_n=0,d_min=999,d_explained=0;
    for(int i=1;i<n_starts;i++){const int d=starts[i]-starts[i-1];d_n++;if(d==CP_PT_BITE_TICKS)d_ok++;if(d<d_min)d_min=d;if(d<=CP_PT_BITE_TICKS+out_at[i]+3)d_explained++;}
    printf("  auto-bite: %d bites in 10 s, gaps of exactly %d ticks %d of %d, shortest gap %d, gaps explained by the time the knocked-back target spent out of reach (+3 to close and wind up) %d\n",n_starts,CP_PT_BITE_TICKS,d_ok,d_n,d_min,d_explained);
    assert(n_starts>=8&&d_min>=CP_PT_BITE_TICKS&&d_explained==d_n);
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

    int on_new=0,on_old=0,old_late=0;
    const uint32_t switched=w.tick;
    for(int t=0;t<80;t++){
        stepw(&w,NULL);
        for(unsigned e=w.ev_total>8?w.ev_total-8:0;e<w.ev_total;e++){const CpStageEvent *ev=&w.events[e%CP_STAGE_MAX_EVENTS];if(ev->type==CP_STAGE_EV_HIT&&ev->by==0&&ev->tick==w.tick-1){if(ev->target==lk.target)on_new++;else{on_old++;if(ev->tick>switched+CP_COMBAT_MOVES[CB_BITE].windup+CP_COMBAT_MOVES[CB_BITE].active+CP_COMBAT_MOVES[CB_BITE].recovery)old_late++;}}}
    }
    printf("  lock switch: kept target %d -> %d; player hits after the switch: %d on the new foe, %d on the old\n",first,lk.target,on_new,on_old);
    assert(on_new>=3&&old_late==0);   /* pointer-4: a bite already winding up when the lock moves still lands on the old foe (at most one, within one bite's span); none after that */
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

/* 5. verb 25 is refused with its error and changes nothing while the pointer fight is off or no fight runs; events 42 and 43 are reserved and never fire */
static void reserved(void){
    assert(CP_STAGE_DASH==25&&CP_STAGE_EV_FOE_JOINED==40&&CP_STAGE_EV_FOE_LEFT==41&&CP_STAGE_EV_OPENED==42&&CP_STAGE_EV_GAVE_UP==43);
    for(int pt=0;pt<2;pt++){
        mk(&w,2,ESPINODO,3.2f,pt,1,9);
        CpStageInput d={0};d.verb=CP_STAGE_DASH;d.hx=1;
        assert(cp_stage_order(&w,&d)==CP_STAGE_ERR_DASH_RESERVED&&w.last_error==CP_STAGE_ERR_DASH_RESERVED);   /* no fight yet, flag on or off */
        assert(strstr(cp_stage_order_error(CP_STAGE_ERR_DASH_RESERVED),"dash_reserved"));
        assert(w.order.verb==CP_STAGE_CONTINUE);
        engage(&w,1,pt?8:0);
        const int rc=cp_stage_order(&w,&d);
        if(!pt)assert(rc==CP_STAGE_ERR_DASH_RESERVED&&w.order.verb==CP_STAGE_ATTACK&&!w.combat.c[0].pt_on);   /* flag off: refused in a fight, the fight's standing order is untouched */
        else assert(rc==0&&w.order.verb==CP_STAGE_ATTACK);                                                     /* flag on: accepted, and still the standing order is untouched */
        for(int t=0;t<400&&w.active>=0;t++){CpStageInput in=t%90<50?bite(w.active+1,pt?8:0):heading(-32767,0,0);stepw(&w,&in);}
        assert(evc[40]>=1&&(pt||(evc[42]==0&&evc[43]==0)));   /* the CR-1 joins (40) do fire; 42 and 43 only with the flag on (pointer-4 emits them), never with it off */
    }
    mk(&w,1,ESPINODO,40.f,1,0,9);   /* pointer on, a foe far away: still no fight */
    {CpStageInput d={0};d.verb=CP_STAGE_DASH;d.hx=1;assert(w.active<0&&cp_stage_order(&w,&d)==CP_STAGE_ERR_DASH_RESERVED);}
    PASS("verb 25 is refused with dash_reserved without the pointer flag or outside a fight (kept name: the code now means 'the dash needs pointer mode and a fight'); events 42 and 43 never fire with the flag off");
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

/* ---- pointer-2 (A232 / PF-1): the dash, verb 25. Every number is a starting value from the lab (move-dash brief): 2 charges, one back every 16 ticks, 2 active ticks x 2.5 m at level 0
 * and 3 ticks and 8 m at level 6 (linear between, 3 ticks from level 3), damage 12 to 18, the first 2 ticks unhittable. ---- */
static CpCombatWorld cw;
static CpStageInput dashin(int hx,int hz,int lvl){CpStageInput in={0};in.verb=CP_STAGE_DASH;in.hx=(int16_t)hx;in.hz=(int16_t)hz;in.dir=lvl;return in;}
/* a combat world: creature 0 (the player, pointer mode) and the others as (x,y,fx,fy) of team 1, all default bodies with 1000 hp, no face-off */
static void cmk(int n,const float *pos){
    CpCombatSetup su={0};su.seed=3;su.n=n;su.flat=1;
    for(int i=0;i<n;i++){
        cp_combat_profile_default(&su.c[i].prof);su.c[i].prof.hp=1000;su.c[i].team=(uint8_t)(i?1:0);
        su.c[i].x=pos[4*i];su.c[i].y=pos[4*i+1];su.c[i].fx=pos[4*i+2];su.c[i].fy=pos[4*i+3];
    }
    cp_combat_reset(&cw,&su);
    cw.c[0].pt_on=1;
}
static int dash_hits_on(int def){int n=0;for(int k=0;k<cw.n_ev;k++)if(cw.ev[k].type==CB_EV_HIT&&cw.ev[k].a==0&&cw.ev[k].b==def&&cw.ev[k].move==CB_MOVE_NONE)n++;return n;}

/* 7. combat layer: distance, ticks and damage at levels 0, 3, 6 and between */
static void dash_geometry(void){
    static const float far_[8]={10,20,1,0, 35,20,-1,0};
    for(int lvl=0;lvl<=6;lvl++){
        const int want_ticks=lvl>=3?3:2;const float want_len=5.f+.5f*(float)lvl;
        assert(cp_combat_dash_ticks(lvl)==want_ticks&&fabsf(cp_combat_dash_len(lvl)-want_len)<1e-5f&&fabsf(cp_combat_dash_damage(lvl)-(12.f+(float)lvl))<1e-5f);
        cmk(2,far_);
        assert(cp_combat_pt_dash(&cw,0,32767,0,lvl)==CB_PT_DASH_OK&&cp_combat_pt_dashing(&cw.c[0])&&cp_combat_pt_invuln(&cw.c[0])==2);
        int n=0;float prev=cw.c[0].x;
        while(cp_combat_pt_dashing(&cw.c[0])&&n<8){
            cp_combat_step(&cw);n++;
            const float st=cw.c[0].x-prev;prev=cw.c[0].x;
            assert(fabsf(st-want_len/(float)want_ticks)<.05f*want_len/(float)want_ticks);
        }
        const float dist=cw.c[0].x-10.f;
        printf("  dash level %d: %d ticks, %.3f m (expected %d ticks, %.2f m), then phase %d\n",lvl,n,dist,want_ticks,want_len,cw.c[0].phase);
        assert(n==want_ticks&&fabsf(dist-want_len)<=.05f*want_len&&cw.c[0].phase==CB_PH_IDLE&&cw.c[0].pt_mlvl==0&&fabsf(cw.c[0].y-20.f)<1e-4f);
    }
    PASS("dash: level 0 / 3 / 6 (and between) cover 5 / 6.5 / 8 m in 2 / 3 / 3 active ticks, damage 12 / 15 / 18, within 5 %");
}
/* 8. combat layer: through bodies, each crossed foe once, a foe beside the path untouched, the end inside a foe pushed out along the dash */
static void dash_hits(void){
    /* the player at 10, dash level 6 (8 m, 3 ticks of 2.667) to 18; foe A at 15.5 (the player overlaps it on the way), foe B at 17.5 (the dash ends inside it), foe C beside the path, foe D behind the start */
    static const float pos[20]={10,20,1,0, 15.5f,20,-1,0, 17.5f,20,-1,0, 15.5f,23.5f,-1,0, 4,20,1,0};
    cmk(5,pos);
    assert(cp_combat_pt_dash(&cw,0,32767,0,6)==0);
    int hits[5]={0};float lowest_gap=1e9f;
    for(int t=0;t<3;t++){
        cp_combat_step(&cw);
        for(int d=1;d<5;d++)hits[d]+=dash_hits_on(d);
        const float dx=cw.c[0].x-cw.c[1].x,dy=cw.c[0].y-cw.c[1].y;const float g=sqrtf(dx*dx+dy*dy);if(g<lowest_gap)lowest_gap=g;
    }
    const float r=cp_combat_body_radius(&cw.c[0].prof)+cp_combat_body_radius(&cw.c[1].prof);
    printf("  dash through foes: hits A %d B %d C(beside) %d D(behind) %d, hp A %.1f B %.1f C %.1f D %.1f, closest to A %.2f (touching at %.2f), player ends at x=%.3f\n",hits[1],hits[2],hits[3],hits[4],cw.c[1].hp,cw.c[2].hp,cw.c[3].hp,cw.c[4].hp,lowest_gap,r,cw.c[0].x);
    assert(hits[1]==1&&hits[2]==1&&hits[3]==0&&hits[4]==0);
    assert(fabsf(cw.c[1].hp-982.f)<1e-3f&&fabsf(cw.c[2].hp-982.f)<1e-3f&&cw.c[3].hp==1000.f&&cw.c[4].hp==1000.f);   /* 18 each, once */
    assert(lowest_gap<r*.5f);                                    /* it really overlapped foe A on the way: bodies are passed through */
    assert(cw.c[0].x>=17.5f+r&&cw.c[0].phase==CB_PH_IDLE);        /* pushed on along the dash out of foe B */
    cp_combat_step(&cw);                                          /* one tick after: nothing overlaps (the normal separation runs again) */
    for(int j=1;j<5;j++){
        const float dx=cw.c[0].x-cw.c[j].x,dy=cw.c[0].y-cw.c[j].y,rr=cp_combat_body_radius(&cw.c[0].prof)+cp_combat_body_radius(&cw.c[j].prof);
        assert(dx*dx+dy*dy>=rr*rr*.9999f);
    }
    for(int t=0;t<5;t++){cp_combat_step(&cw);for(int d=1;d<5;d++)assert(dash_hits_on(d)==0);}   /* no second hit after the dash */
    /* a level 0 dash does 12 */
    cmk(5,pos);assert(cp_combat_pt_dash(&cw,0,32767,0,0)==0);cp_combat_step(&cw);cp_combat_step(&cw);
    assert(fabsf(cw.c[1].hp-988.f)<1e-3f&&cw.c[2].hp==1000.f);   /* 5 m: ends at 15 inside A's reach only */
    PASS("dash: passes through bodies, hits each crossed foe once (12 / 18 damage), spares a foe beside the path, and ends outside every body (pushed on along the dash)");
}
/* 9. combat layer: the unhittable start. A foe bite that is active on dash tick 1 or 2 does nothing; on tick 3 it hits; both cost the foe its normal recovery. The foe's bite is put in its
 * active tick by hand (a foe that walks in would need the player in reach at its wind-up too, which a 2.7 m per tick dash never keeps), then real rules run: reach, cone, counters, recovery. */
static float bite_world(float px,float py,float fx_,float fy_,int dash_level,int bite_at,int *foe_rec){
    float pos[8]={px,py,1,0, fx_,fy_,-1,0};
    cmk(2,pos);
    const float hp0=cw.c[0].hp;*foe_rec=0;
    if(dash_level>=0)assert(cp_combat_pt_dash(&cw,0,32767,0,dash_level)==CB_PT_DASH_OK);
    for(int t=0;t<6;t++){
        if(t==bite_at){CpCombatCreature *f=&cw.c[1];f->move=CB_BITE;f->phase=CB_PH_ACTIVE;f->ptick=0;f->plen=CP_COMBAT_MOVES[CB_BITE].active;f->hit_mask=0;f->verb=CB_V_ATTACK;f->verb_target=0;f->verb_move=CB_BITE;f->verb_started=1;}
        cp_combat_step(&cw);
        if(t==bite_at)*foe_rec=(cw.c[1].hit_mask&1u)&&cw.c[1].phase==CB_PH_RECOVERY;   /* the bite is spent and now recovers: damage or not */
    }
    return hp0-cw.c[0].hp;
}
static void dash_invuln(void){
    const float step=8.f/3.f;
    for(int k=1;k<=3;k++){   /* control: no dash, the player stands where the dash's tick k ends, the foe stands 1.3 m ahead of it on the dash line, facing it */
        int rec;const float lost=bite_world(10.f+step*(float)k,20,10.f+step*(float)k+1.3f,20,-1,0,&rec);
        assert(lost>0&&rec);
    }
    for(int k=1;k<=3;k++){
        int rec;const float lost=bite_world(10.f,20,10.f+step*(float)k+1.3f,20,6,k-1,&rec);   /* level 6: the bite's active tick is the dash's tick k */
        printf("  bite on dash tick %d: player lost %.2f hp, foe's bite spent and recovering %d\n",k,lost,rec);
        if(k<=2)assert(lost==0.f);
        else assert(lost>0.f);
        assert(rec);   /* the foe recovers as usual, hit or not */
    }
    {   /* level 0: only 2 ticks, both unhittable */
        int rec;
        for(int k=1;k<=2;k++){const float lost=bite_world(10.f,20,10.f+2.5f*(float)k+1.3f,20,0,k-1,&rec);assert(lost==0.f&&rec);}
    }
    PASS("dash: a bite whose active tick falls in the dash's first 2 ticks does no damage (the foe still recovers), the same bite on tick 3 does");
}

/* ---- stage layer ---- */
/* a fight with one foe `dist` m east of the player (foe hp huge, the player a god), the player standing still */
static void dash_fight(float dist,int seed,int multi){
    mk(&w,1,ESPINODO,dist,1,multi,(uint32_t)seed);
    engage(&w,1,dist<6.f?8:0);
    CpStageInput in=wait_();for(int t=0;t<3;t++)stepw(&w,t?NULL:&in);
}
/* 10. stage: verb 25 end to end: encoding, distance and timing at levels 0 / 3 / 6, the bridge fields, the hit event */
static void dash_stage(void){
    for(int lvl=0;lvl<=6;lvl+=3){
        dash_fight(18.f,13,0);
        const float x0=w.player.x,z0=w.player.z;
        CpStageInput d=dashin(-32767,0,lvl);
        assert(cp_stage_order(&w,&d)==0&&w.last_error==0&&w.pt.dash_charges==1&&w.pt.dash_refill==CP_PT_DASH_REFILL&&w.pt.dash_invuln==2&&w.pt.dash_state==1);
        assert(w.order.verb==CP_STAGE_WAIT);   /* the standing order is untouched */
        int n=0,inv[4]={0};
        for(;n<6;n++){stepw(&w,NULL);if(!w.pt.dash_state)break;inv[n]=w.pt.dash_invuln;}
        const float dist=sqrtf((w.player.x-x0)*(w.player.x-x0)+(w.player.z-z0)*(w.player.z-z0));
        const int want_ticks=lvl>=3?3:2;const float want=5.f+.5f*(float)lvl;
        printf("  stage dash level %d: %d ticks, %.3f m (expected %d, %.2f m), invulnerable left per tick %d %d %d, charges %d refill %d\n",lvl,n,dist,want_ticks,want,inv[0],inv[1],inv[2],w.pt.dash_charges,w.pt.dash_refill);
        assert(n==want_ticks&&fabsf(dist-want)<=.05f*want&&inv[0]==1&&inv[1]==0&&w.pt.dash_state==0&&w.pt.dash_invuln==0);
        assert(fabsf(w.player.z-z0)<1e-3f&&w.player.x<x0);
    }
    /* through a foe: a level 6 dash east hits it once with the dash's own event (move -1 = the heavy hit T4 reads) */
    dash_fight(7.f,17,0);
    const float hp0=w.wild[0].hp;
    const float ddx=w.wild[0].x-w.player.x,ddz=w.wild[0].z-w.player.z,dl=sqrtf(ddx*ddx+ddz*ddz);
    CpStageInput d=dashin((int)(ddx/dl*32767.f),(int)(ddz/dl*32767.f),6);   /* straight at the foe */
    assert(cp_stage_order(&w,&d)==0);
    int ev=0,bites=0;
    for(int t2=0;t2<6;t2++){
        stepw(&w,NULL);
        for(unsigned e=w.ev_total>8?w.ev_total-8:0;e<w.ev_total;e++){
            const CpStageEvent *x=&w.events[e%CP_STAGE_MAX_EVENTS];
            if(x->type==CP_STAGE_EV_HIT&&x->by==0&&x->target==1&&x->tick==w.tick-1){if(x->move==-1){ev++;assert(fabsf(x->value-18.f)<1e-3f);}else bites++;}
        }
    }
    printf("  stage dash through the foe: %d dash hit event(s) of 18, %d bites, foe hp %.1f -> %.1f\n",ev,bites,hp0,w.wild[0].hp);
    assert(ev==1&&hp0-w.wild[0].hp>=18.f-1e-3f);
    /* the text form and the argument checks */
    CpStageInput p;
    assert(cp_stage_parse("dash -32767 0 4",&p)==0&&p.verb==CP_STAGE_DASH&&p.hx==-32767&&p.hz==0&&p.dir==4);
    assert(cp_stage_parse("dash 100 -100",&p)==0&&p.verb==CP_STAGE_DASH&&p.hx==100&&p.hz==-100&&p.dir==0);
    assert(cp_stage_parse("dash",&p)!=0);
    dash_fight(18.f,13,0);
    {CpStageInput z=dashin(0,0,3),hi=dashin(1,0,7),lo=dashin(1,0,-1);
     assert(cp_stage_order(&w,&z)==-1&&cp_stage_order(&w,&hi)==-1&&cp_stage_order(&w,&lo)==-1&&w.pt.dash_charges==2&&!cp_combat_pt_dashing(&w.combat.c[0]));}
    assert(cp_stage_command(&w,"dash 32767 0 2")==0&&w.pt.dash_charges==1);
    PASS("dash: verb 25 moves the player along the heading, 5 / 6.5 / 8 m in 2 / 3 / 3 ticks, hx hz = the HEADING encoding, dir = level 0..6; the standing order stays; one dash event per crossed foe; text form 'dash hx hz [level]'");
}
/* 11. stage: two charges, one back every 16 ticks; a third dash is refused without any state change; refusals while busy, stunned, staggered */
static void dash_charges(void){
    dash_fight(18.f,13,0);
    /* t = steps since the first order */
    CpStageInput d=dashin(-32767,0,0);
    int charges_at[40],refill_at[40];
    int refused_third=0,third_rc=0,t=0;
    CpStagePointer before;uint64_t chash=0;
    for(;t<40;t++){
        charges_at[t]=w.pt.dash_charges;refill_at[t]=w.pt.dash_refill;
        if(t==0)assert(cp_stage_order(&w,&d)==0);
        if(t==1)assert(cp_stage_order(&w,&d)==CP_STAGE_ERR_BUSY);   /* the first dash is still running */
        if(t==2)assert(cp_stage_order(&w,&d)==0&&w.pt.dash_charges==0);
        if(t==5){before=w.pt;chash=cp_combat_hash(&w.combat);third_rc=cp_stage_order(&w,&d);refused_third=1;
            assert(third_rc==CP_STAGE_ERR_ON_COOLDOWN&&!memcmp(&before,&w.pt,sizeof before)&&chash==cp_combat_hash(&w.combat)&&!cp_combat_pt_dashing(&w.combat.c[0]));}
        if(t==15){CpStageInput x=dashin(-32767,0,0);before=w.pt;assert(cp_stage_order(&w,&x)==CP_STAGE_ERR_ON_COOLDOWN&&!memcmp(&before,&w.pt,sizeof before));}   /* 15 ticks after the first: still refused */
        stepw(&w,NULL);
    }
    printf("  charges by tick: t0 %d, t3 %d, t15 %d, t16 %d, t31 %d, t32 %d, t39 %d (refill clock at t16: %d)\n",charges_at[0],charges_at[3],charges_at[15],charges_at[16],charges_at[31],charges_at[32],charges_at[39],refill_at[16]);
    assert(refused_third&&charges_at[0]==2&&charges_at[3]==0&&charges_at[15]==0&&charges_at[16]==1&&charges_at[31]==1&&charges_at[32]==2&&charges_at[39]==2&&refill_at[32]==0&&refill_at[16]==CP_PT_DASH_REFILL);
    /* the third dash is allowed on tick 16 */
    dash_fight(18.f,13,0);
    for(t=0;t<17;t++){
        if(t==0||t==2)assert(cp_stage_order(&w,&d)==0);
        if(t==16)assert(cp_stage_order(&w,&d)==0);
        stepw(&w,NULL);
    }
    /* busy, stunned, staggered: refused and nothing changes */
    dash_fight(18.f,13,0);
    CpStageInput x=dashin(-32767,0,3);
    w.combat.c[0].stun_t=3;before=w.pt;chash=cp_combat_hash(&w.combat);
    assert(cp_stage_order(&w,&x)==CP_STAGE_ERR_STAGGERED&&!memcmp(&before,&w.pt,sizeof before)&&chash==cp_combat_hash(&w.combat));
    w.combat.c[0].stun_t=0;
    w.combat.c[0].phase=CB_PH_RECOVERY;w.combat.c[0].ptick=0;w.combat.c[0].plen=3;before=w.pt;chash=cp_combat_hash(&w.combat);   /* a stagger: no move, recovering */
    assert(cp_stage_order(&w,&x)==CP_STAGE_ERR_STAGGERED&&!memcmp(&before,&w.pt,sizeof before)&&chash==cp_combat_hash(&w.combat));
    PASS("dash: 2 charges, the third refused (no state change) until 16 ticks after the first, both back after 32; refused while stunned or staggered or already dashing");
}
/* 12. stage: a dash in a bite's recovery cancels it, in its wind-up is refused; the auto-bite is suspended during the dash and resumes on the kept target */
static void dash_order_interplay(void){
    mk(&w,1,ESPINODO,3.2f,1,0,5);
    engage(&w,1,8);
    int windup_refused=0,recovery_taken=0,bites_before=0;
    for(int t=0;t<80&&!recovery_taken;t++){
        const CpCombatCreature *pc=&w.combat.c[0];
        if(pc->move==CB_BITE&&pc->phase==CB_PH_WINDUP&&!windup_refused){CpStageInput d=dashin(-32767,0,3);assert(cp_stage_order(&w,&d)==CP_STAGE_ERR_BUSY&&!cp_combat_pt_dashing(pc));windup_refused=1;}
        if(pc->move==CB_BITE&&pc->phase==CB_PH_RECOVERY&&windup_refused){
            assert(w.pt.target==1&&w.pt.repeat);
            CpStageInput d=dashin(-32767,0,3);
            assert(cp_stage_order(&w,&d)==0);
            assert(w.combat.c[0].move==CB_MOVE_NONE&&cp_combat_pt_dashing(&w.combat.c[0])&&w.combat.c[0].verb==CB_V_IDLE);   /* the recovery is gone, its order spent */
            recovery_taken=1;break;
        }
        stepw(&w,NULL);
        if(w.pt.bite_cd==CP_PT_BITE_TICKS)bites_before++;   /* a bite began this tick */
    }
    assert(windup_refused&&recovery_taken);
    /* during the dash no bite starts, the kept target stays; afterwards the bites go on at the same foe */
    int in_dash=0,bite_in_dash=0,resumed=0,after=0;
    for(int t=0;t<80;t++){
        const int dashing=cp_combat_pt_dashing(&w.combat.c[0]);
        stepw(&w,NULL);
        if(dashing||w.pt.dash_state){in_dash++;if(w.combat.c[0].move==CB_BITE||w.pt.bite_cd==CP_PT_BITE_TICKS)bite_in_dash++;assert(w.pt.target==1&&w.pt.repeat);}
        else{after++;if(w.pt.bite_cd==CP_PT_BITE_TICKS)resumed++;}
    }
    printf("  dash and the auto-bite: %d bites before, dash ticks %d (bites started inside: %d), %d bites started in the next %d ticks on the kept target %d\n",bites_before,in_dash,bite_in_dash,resumed,after,w.pt.target);
    assert(in_dash>=3&&bite_in_dash==0&&resumed>=2&&w.pt.target==1&&w.pt.repeat);
    PASS("dash: refused in a bite's wind-up, cancels a bite's recovery; the auto-bite pauses for the dash and resumes on the kept target");
}
/* 13. stage: a dash toward the sea stops on land (a FIELD island: land west of x=0, sea east) */
static void dash_sea(void){
    enum { N=64 };
    static float h[N*N];static CpStageField fld;
    for(int j=0;j<N;j++)for(int i=0;i<N;i++)h[j*N+i]=i<32?3.f:-4.f;
    fld=(CpStageField){N,N*4.f,4.f,N*4.f/2,h,NULL,0x9e3779b97f4a7c15ULL};
    CpStageSetup su;
    cp_stage_setup_default(&su,31);
    su.terrain=CP_STAGE_FIELD;su.nest_x=-6.f;su.nest_z=0;su.n=1;su.pointer=1;su.player.hp=100000;
    su.wild[0]=spawn(ESPINODO,-20.f,0.f);
    memset(&w,0,sizeof w);
    assert(cp_stage_attach_field(&w,&fld)==0&&cp_stage_reset(&w,&su)==0);
    w.grace_until=1;w.debug_flags|=CP_STAGE_FLAG_GOD;evseen=0;memset(evc,0,sizeof evc);
    assert(cp_stage_ground(&w,-6.f,0)>0&&cp_stage_ground(&w,6.f,0)<0);
    engage(&w,1,0);
    CpStageInput in=wait_();for(int t=0;t<3;t++)stepw(&w,t?NULL:&in);
    const float x0=w.player.x,z0=w.player.z;
    assert(w.active>=0&&cp_stage_ground(&w,x0,z0)>0);
    CpStageInput d=dashin(32767,0,6);
    assert(cp_stage_order(&w,&d)==0);
    for(int t=0;t<6;t++){
        stepw(&w,NULL);
        assert(cp_stage_ground(&w,w.player.x,w.player.z)>0);                       /* never in the sea, any tick */
        assert(cp_stage_can_walk(&w,x0,z0,w.player.x,w.player.z,cp_combat_body_radius(&w.player.profile)));
    }
    const float moved=w.player.x-x0;
    printf("  dash toward the sea: from x=%.2f a level 6 dash (8 m) ended at x=%.2f (moved %.2f m, ground %.2f), blocked reason %d, dashing %d\n",x0,w.player.x,moved,cp_stage_ground(&w,w.player.x,w.player.z),w.blocked_reason,cp_combat_pt_dashing(&w.combat.c[0]));
    assert(moved>1.f&&moved<7.f&&!cp_combat_pt_dashing(&w.combat.c[0])&&w.pt.dash_state==0);
    PASS("dash: toward the sea it stops at the last walkable point, on land, and ends");
}
/* 14. replay and snapshot with dashes in the log; snapshot taken in the middle of a dash */
static void dash_replay(void){
    CpStageSetup su;
    cp_stage_setup_default(&su,23);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=2;su.multi=1;su.pointer=1;su.player.hp=100000;
    for(int i=0;i<2;i++){su.wild[i]=spawn(ESPINODO,6.f+1.6f*(float)i,(float)i*1.4f);su.wild[i].profile.hp=900;su.group[i]=1;}
    CpStageLogEntry log[16];int n=0;
    #define LOG(tk,in) log[n++]=(CpStageLogEntry){.tick=(tk),.input=(in)}
    LOG(0,bite(1,8));
    LOG(40,dashin(32767,0,6));LOG(60,dashin(-32767,0,0));LOG(63,dashin(-20000,20000,3));LOG(66,dashin(1,1,5));   /* the third spent charge is refused in the log too */
    LOG(120,heading(0,-32767,1));LOG(130,dashin(32767,0,4));LOG(200,bite(2,8|2));LOG(230,dashin(0,32767,6));LOG(246,dashin(-32767,0,1));
    static uint64_t h1[400],h2[400];
    const uint64_t a=cp_stage_replay(&su,log,n,400,h1),b=cp_stage_replay(&su,log,n,400,h2);
    assert(a&&a==b&&!memcmp(h1,h2,sizeof h1));
    assert(cp_stage_reset(&w,&su)==0);w.grace_until=0;
    int c=0,snap_tick=-1,dash_ticks=0,mid=0;static uint8_t snap[1<<20];size_t snap_len=0;
    for(uint32_t t=0;t<400;t++){
        while(c<n&&log[c].tick==t)cp_stage_order(&w,&log[c++].input);
        assert(cp_stage_step(&w,NULL)==h1[t]);
        if(w.pt.dash_state)dash_ticks++;
        if(snap_tick<0&&t>=40&&w.pt.dash_state&&cp_combat_pt_dashing(&w.combat.c[0])){   /* inside a dash: more ticks to come */
            const int r=cp_stage_snapshot(&w,snap,sizeof snap);assert(r>0);snap_len=(size_t)r;snap_tick=(int)t;mid=w.combat.c[0].ptick;
        }
    }
    assert(snap_tick>=40&&dash_ticks>=8);
    printf("  dash replay: 400 ticks, %d dash ticks, snapshot at tick %d (dash tick %d done), final hash %016llx, identical twice and by hand\n",dash_ticks,snap_tick,mid,(unsigned long long)a);
    PASS("dash: the same input log (with verb 25) gives the same hash twice");
    CpStageWorld *y=&w2;memset(y,0,sizeof *y);
    assert(cp_stage_restore(y,snap,snap_len,NULL)==CP_STAGE_SNAP_OK&&y->hash==h1[snap_tick]&&cp_combat_pt_dashing(&y->combat.c[0])&&y->pt.dash_state==1);
    for(int k=0;k<n;k++)(void)k;
    for(uint32_t t=(uint32_t)snap_tick+1;t<400;t++){
        for(int k=0;k<n;k++)if(log[k].tick==t)cp_stage_order(y,&log[k].input);
        assert(cp_stage_step(y,NULL)==h1[t]);
    }
    PASS("dash: a snapshot taken in the middle of a dash restores and replays to the same hashes (no snapshot change)");
}

/* ---- pointer-4 item 1: the opening --------------------------------------------------------------------------------------------------------------------------------------------------- */
/* A foe (species `sp`, hp high) a few metres away; the player waits in its reach until a bite wind-up starts with the player in the wedge (w.pt.wedge), then does `how`: 0 runs away, 1 dashes
 * away, 2 stays. Returns the ticks run; fills the tick the event 42 fired (-1 none), the foe's open_t right after it, its phase and plen right after, and the wedge seen. */
typedef struct { int wedge_tick,ev_tick,open_after,phase_after,plen_after,move_after,n42,hp_taken; } OpenRun;
static OpenRun opening_run(int sp,uint32_t seed,int how,int ticks){
    OpenRun r={-1,-1,0,0,0,0,0,0};
    mk(&w,1,sp,3.2f,1,0,seed);engage(&w,1,0);
    for(int t=0;t<ticks&&w.active>=0;t++){
        CpStageInput in=wait_();
        if(r.wedge_tick>=0&&how==0)in=heading(-32767,0,0);
        if(r.wedge_tick>=0&&how==1)in=dashin(-32767,0,3);
        const int before=evc[42];
        stepw(&w,&in);
        if(r.wedge_tick<0&&w.pt.wedge[0]==1){r.wedge_tick=t;}
        if(evc[42]>before&&r.ev_tick<0){r.ev_tick=t;r.open_after=w.pt.open_t[0];r.phase_after=w.combat.c[1].phase;r.plen_after=w.combat.c[1].plen;r.move_after=w.combat.c[1].move;}
        if(r.wedge_tick>=0&&how==2&&t>r.wedge_tick+20)break;
    }
    r.n42=evc[42];
    return r;
}
static void opening(void){
    int found=0;
    for(uint32_t seed=1;seed<40&&found<3;seed++){
        const OpenRun a=opening_run(ESPINODO,seed,0,80);
        if(a.wedge_tick<0)continue;
        found++;
        printf("  seed %u: wedge at tick %d, event 42 at %d (%d times), open %d, foe phase %d move %d plen %d after it\n",seed,a.wedge_tick,a.ev_tick,a.n42,a.open_after,a.phase_after,a.move_after,a.plen_after);
        assert(a.ev_tick>a.wedge_tick&&a.n42==1&&a.open_after==CP_PT_OPEN_TICKS&&a.move_after==CB_MOVE_NONE&&a.phase_after==CB_PH_RECOVERY&&a.plen_after==CP_PT_OPEN_STAGGER);
        {   /* the same, by a dash out of the wedge */
            const OpenRun d=opening_run(ESPINODO,seed,1,80);
            assert(d.wedge_tick==a.wedge_tick&&d.n42==1&&d.open_after==CP_PT_OPEN_TICKS);
        }
        {   /* it stayed: the bite lands (or not), no opening */
            const OpenRun s2=opening_run(ESPINODO,seed,2,80);
            assert(s2.wedge_tick==a.wedge_tick&&s2.n42==0);
        }
    }
    assert(found>=3);
    PASS("opening: the player inside the wedge at wind-up start who walks out (or dashes out) opens the foe 12 ticks and staggers it 5 once; one who stays gets none");
    /* never inside: a runner that keeps running is never in a wedge, so no foe opens and the wedge flag never sets */
    for(uint32_t seed=1;seed<6;seed++){
        mk(&w,1,ESPINODO,9.f,1,0,seed);engage(&w,1,0);
        for(int t=0;t<120&&w.active>=0;t++){CpStageInput in=heading(-32767,0,0);stepw(&w,&in);assert(w.pt.wedge[0]==0&&w.pt.open_t[0]==0);}
        assert(evc[42]==0);
    }
    PASS("opening: a player who was never inside a wedge opens nobody");
}
/* the hit on an open foe: x2 and it clears; it runs out at 12 untouched. Two identical worlds, in one the foe is held open by hand (the same hit variance draw, so the ratio is exact). */
static CpStageWorld w3;
static void opening_hit(void){
    float taken[2],after_hp[2];
    int T=-1;   /* the step of the first hit in the plain world */
    for(int ob=0;ob<2;ob++){
        CpStageWorld *x=ob?&w3:&w2;
        mk(x,1,ESPINODO,3.2f,1,0,5);engage(x,1,8);                            /* repeat flag: the auto-bite */
        const float hp0=x->combat.c[1].hp;
        int t=0;
        for(;t<80&&x->combat.c[1].hp>=hp0;t++){
            if(ob&&t==T-3)x->pt.open_t[0]=CP_PT_OPEN_TICKS;                   /* held open three ticks before the plain world's first hit */
            cp_stage_step(x,NULL);
        }
        if(!ob)T=t-1;
        taken[ob]=hp0-x->combat.c[1].hp;after_hp[ob]=(float)x->pt.open_t[0];
        printf("  open %d: first hit took %.3f hp at step %d, open_t now %.0f\n",ob,taken[ob],t-1,after_hp[ob]);
    }
    assert(taken[0]>0&&fabsf(taken[1]/taken[0]-CB_PT_OPEN_K)<1e-3f&&after_hp[1]==0);
    PASS("opening: the next player hit on an open foe does x2 and clears the opening");
    /* it expires untouched at 12: the player keeps away (no hit), then bites: plain damage */
    mk(&w2,1,ESPINODO,9.f,1,0,5);engage(&w2,1,8);
    w2.pt.open_t[0]=CP_PT_OPEN_TICKS;
    int left=CP_PT_OPEN_TICKS;
    for(int t=0;t<CP_PT_OPEN_TICKS;t++){
        assert(w2.pt.open_t[0]==left);
        CpStageInput in=heading(-32767,0,0);cp_stage_step(&w2,&in);left--;
    }
    assert(w2.pt.open_t[0]==0);
    PASS("opening: untouched, the opening runs out after exactly 12 ticks");
}

/* ---- pointer-4 items 2 and 3: heavy hits interrupt a wind-up; knockback on every hit ---------------------------------------------------------------------------------------------------- */
/* the player at (10,20) facing +x, a foe 1.7 m ahead in the middle of a long bite wind-up (put there by hand, 40 ticks, so nothing else of it matters). `how`: 0..6 a bite of that hold level,
 * 10 a level 0 bite on a foe held open, 20 a level 3 dash. Returns the foe's state after the hit tick: 1 = its wind-up was cancelled (move NONE, recovery of CB_PT_INT_STAGGER ticks). */
static int interrupt_case(int how,float *kb_out,float *hp_taken){
    static const float pos[8]={10,20,1,0, 11.7f,20,-1,0};
    cmk(2,pos);
    CpCombatCreature *f=&cw.c[1];
    f->move=CB_BITE;f->phase=CB_PH_WINDUP;f->ptick=0;f->plen=40;f->verb=CB_V_IDLE;
    if(how==20)assert(cp_combat_pt_dash(&cw,0,32767,0,3)==CB_PT_DASH_OK);
    else{CpCombatAction a={0};a.verb=CB_V_ATTACK;a.move=CB_BITE;a.target=1;a.hold=(uint8_t)(how==10?0:how);assert(cp_combat_order(&cw,0,&a)==CB_OK);}
    const float hp0=f->hp;
    for(int t=0;t<20;t++){
        cp_combat_step_pt(&cw,how==10?1u<<1:0u);
        int hit=0;for(int k=0;k<cw.n_ev;k++)if(cw.ev[k].type==CB_EV_HIT&&cw.ev[k].a==0&&cw.ev[k].b==1)hit=1;
        if(hit){
            *kb_out=sqrtf(f->kbx*f->kbx+f->kby*f->kby);*hp_taken=hp0-f->hp;
            return f->move==CB_MOVE_NONE&&f->phase==CB_PH_RECOVERY&&f->plen==CB_PT_INT_STAGGER;
        }
    }
    assert(!"no hit landed");
    return -1;
}
static void heavy_interrupt(void){
    static const char *const name[]={"bite 0","bite 1","bite 2","bite 3","bite 4","bite 5","bite 6"};
    for(int how=0;how<=6;how++){
        float kb,hp;const int c=interrupt_case(how,&kb,&hp);
        printf("  %s: wind-up %s, hit took %.2f hp, knockback start %.1f m/s\n",name[how],c?"cancelled":"kept",hp,kb);
        assert(c==(how>=CB_PT_HEAVY_FROM));
    }
    {float kb,hp;assert(interrupt_case(10,&kb,&hp)==1);printf("  opening hit (level 0 on an open foe): cancelled, hit took %.2f hp, knockback %.1f m/s\n",hp,kb);}
    {float kb,hp;assert(interrupt_case(20,&kb,&hp)==1);printf("  level 3 dash: cancelled, hit took %.2f hp, knockback %.1f m/s\n",hp,kb);}
    PASS("heavy hits interrupt: bites of level 0..2 leave a wind-up alone; levels 3..6, an opening hit and any dash hit cancel it and stagger the foe 5 ticks");
}
/* knockback distances on flat ground: a foe that stands idle after the hit slides CB_PT_KB speed / 0.6 x 0.1 m: 1.2 / 2.5 / 4.0 within 10 %; the player knocked by a foe hit too */
static float slide(int how){
    static const float pos[8]={10,20,1,0, 11.7f,20,-1,0};
    cmk(2,pos);
    CpCombatCreature *f=&cw.c[1];
    if(how==20){assert(cp_combat_pt_dash(&cw,0,32767,0,6)==CB_PT_DASH_OK);}   /* level 6: 8 m, it ends 2.3 m beyond where the foe is knocked to, so nothing stops the slide */
    else{CpCombatAction a={0};a.verb=CB_V_ATTACK;a.move=CB_BITE;a.target=1;a.hold=(uint8_t)how;assert(cp_combat_order(&cw,0,&a)==CB_OK);}
    float x_at_hit=-1;int hit_tick=-1;
    for(int t=0;t<60;t++){
        cp_combat_step(&cw);
        for(int k=0;k<cw.n_ev;k++)if(cw.ev[k].type==CB_EV_HIT&&cw.ev[k].a==0&&cw.ev[k].b==1&&hit_tick<0){hit_tick=t;x_at_hit=f->x;}
        if(hit_tick>=0&&t>=hit_tick+14)break;
    }
    assert(hit_tick>=0);
    return f->x-x_at_hit;
}
static void knockback(void){
    static const struct{int how;const char *name;float want;}c[]={{0,"light bite",1.2f},{3,"heavy bite (level 3)",2.5f},{6,"heavy bite (level 6)",2.5f},{20,"dash",4.0f}};
    for(int i=0;i<4;i++){
        const float d=slide(c[i].how);
        printf("  %s: the foe slid %.2f m after the hit (want %.1f +-10%%)\n",c[i].name,d,c[i].want);
        assert(fabsf(d-c[i].want)<=.1f*c[i].want);
    }
    PASS("knockback: a light hit slides the foe 1.2 m, a heavy one 2.5 m, a dash 4.0 m (within 10 %), the A72 cap of 4.5 m/s lifted");
}
/* knockback never pushes a body off walkable ground: the player waits on the last metres of the island while a foe from the west bites it east; every hit slides it toward the sea */
static void knockback_sea(void){
    enum { N=64 };
    static float h[N*N];static CpStageField fld;
    for(int j=0;j<N;j++)for(int i=0;i<N;i++)h[j*N+i]=i<32?3.f:-4.f;
    fld=(CpStageField){N,N*4.f,4.f,N*4.f/2,h,NULL,0x9e3779b97f4a7c15ULL};
    CpStageSetup su;
    cp_stage_setup_default(&su,31);
    su.terrain=CP_STAGE_FIELD;su.nest_x=-6.f;su.nest_z=0;su.n=1;su.pointer=1;su.player.hp=100000;
    su.wild[0]=spawn(ESPINODO,-14.f,0.f);
    memset(&w,0,sizeof w);
    assert(cp_stage_attach_field(&w,&fld)==0&&cp_stage_reset(&w,&su)==0);
    w.grace_until=1;w.debug_flags|=CP_STAGE_FLAG_GOD;evseen=0;memset(evc,0,sizeof evc);
    assert(cp_stage_ground(&w,-6.f,0)>0);
    engage(&w,1,0);
    for(int t=0;t<80&&cp_stage_ground(&w,w.player.x+1.6f,w.player.z)>0;t++){CpStageInput in=heading(32767,0,0);stepw(&w,&in);}   /* walk to the shore: the sea is within 1.6 m ahead */
    assert(w.active>=0&&cp_stage_ground(&w,w.player.x,w.player.z)>0);
    int foe_hits=0,max_kb_ticks=0;float maxx=-1e9f;
    for(int t=0;t<200&&w.active>=0;t++){
        CpStageInput in=wait_();stepw(&w,&in);
        if(w.combat.c[0].kbx>.5f)max_kb_ticks++;
        assert(cp_stage_ground(&w,w.player.x,w.player.z)>0);
        if(w.player.x>maxx)maxx=w.player.x;
        for(int k=0;k<w.combat.n_ev;k++)if(w.combat.ev[k].type==CB_EV_HIT&&w.combat.ev[k].a==1&&w.combat.ev[k].b==0)foe_hits++;
    }
    printf("  knockback toward the sea: %d foe hits, %d ticks of knockback on the player, furthest east x=%.2f (ground %.2f)\n",foe_hits,max_kb_ticks,maxx,cp_stage_ground(&w,maxx,0));
    assert(foe_hits>=2&&max_kb_ticks>=2);
    PASS("knockback: a body pushed toward the sea stays on walkable ground (the put-back), tick by tick");
}

/* ---- pointer-4 item 4: the chase gives up --------------------------------------------------------------------------------------------------------------------------------------------- */
static int foe_attacking(const CpStageWorld *x,int ci){const CpCombatCreature *f=&x->combat.c[ci];return f->move!=CB_MOVE_NONE&&!(CP_COMBAT_MOVES[f->move].flags&(CB_F_SELF|CB_F_GUARD));}
static void giveup(void){
    /* a foe chasing a runner: the 40th counted tick it gives up, the clock reads 20, event 43 fires once */
    mk(&w,1,ESPINODO,9.f,1,0,11);engage(&w,1,0);
    int first=-1,gave=-1,n43=0,max_before=0,prev=0,skipped=0;
    for(int t=0;t<80&&w.active>=0;t++){
        CpStageInput in=heading(-32767,0,0);
        const int e0=evc[43];
        stepw(&w,&in);
        if(first<0&&w.pt.chase_t[0]==1)first=t;
        if(gave<0&&w.pt.giveup_t[0]==CP_PT_GIVEUP_TICKS){gave=t;max_before=w.pt.chase_t[0];assert(prev==CP_PT_GIVEUP_AT-1);}   /* the 40th counted tick */
        if(evc[43]>e0)n43++;
        if(gave<0){assert(w.pt.chase_t[0]<=prev+1);if(w.pt.chase_t[0]==prev&&first>=0)skipped++;prev=w.pt.chase_t[0];}   /* one per counted tick, none on a tick the foe was not chasing (an attack) */
    }
    printf("  give-up: the count began at tick %d, the foe gave up at tick %d after %d counted ticks (%d ticks not counted: an attack or a hit in between), clock %d, event 43 x %d\n",first,gave,CP_PT_GIVEUP_AT,skipped,CP_PT_GIVEUP_TICKS,n43);
    assert(first>=0&&gave>first&&n43==1&&max_before==0);
    {   /* the event's payload: by = the foe's id, target 0 (the player), value = the hold ticks, x z = where the foe stands */
        int found=0;
        for(unsigned e=0;e<w.ev_total&&e<CP_STAGE_MAX_EVENTS;e++){const CpStageEvent *ev=&w.events[e%CP_STAGE_MAX_EVENTS];if(ev->type==CP_STAGE_EV_GAVE_UP){found++;assert(ev->by==1&&ev->target==0&&ev->value==(float)CP_PT_GIVEUP_TICKS);}}
        (void)found;
    }
    PASS("give-up: a foe that runs after a runner out of its reach gives up on the 40th counted tick (clock 20, event 43 once)");
    /* during the clock it does not attack and holds about 6 m away: put the player in its reach by hand and see the 20 ticks, then the attack */
    mk(&w,1,ESPINODO,3.2f,1,0,11);engage(&w,1,0);
    int atk_in=0,atk_after=0,max_gap=0;(void)max_gap;
    for(int t=0;t<3;t++){CpStageInput in=wait_();stepw(&w,&in);}
    w.pt.giveup_t[0]=CP_PT_GIVEUP_TICKS;
    for(int t=0;t<CP_PT_GIVEUP_TICKS;t++){
        CpStageInput in=wait_();stepw(&w,&in);
        if(foe_attacking(&w,1)&&w.pt.giveup_t[0]>0)atk_in++;
    }
    for(int t=0;t<40;t++){CpStageInput in=wait_();stepw(&w,&in);if(foe_attacking(&w,1))atk_after++;}
    printf("  during the clock: %d foe attack ticks in 20 ticks with the player in reach; after it %d in 40\n",atk_in,atk_after);
    assert(atk_in==0&&atk_after>0);
    mk(&w,1,ESPINODO,3.2f,1,0,11);engage(&w,1,0);
    w.pt.giveup_t[0]=CP_PT_GIVEUP_TICKS;
    float g=0;int n=0;
    for(int t=0;t<20;t++){CpStageInput in=wait_();stepw(&w,&in);if(t>=14){g+=gap_to(&w,1);n++;}}
    printf("  the foe circles a standing player at gap %.2f m (it holds the gap it has: the face-off movement drops a backward heading; beyond %.1f m it holds still)\n",g/(float)n,CB_FO_CIRCLE_GAP);
    PASS("give-up: during the 20 ticks the foe does not attack (it circles at the gap it has, or holds beyond the circle gap), then it attacks again");
    /* a hit it lands or takes resets the count */
    for(int who=0;who<2;who++){
        mk(&w,1,ESPINODO,3.2f,1,0,5);engage(&w,1,who?8:0);
        int reset=0;
        for(int t=0;t<60&&!reset;t++){
            if(t==0)w.pt.chase_t[0]=25;
            CpStageInput in=wait_();stepw(&w,&in);
            for(int k=0;k<w.combat.n_ev;k++){
                const CpCombatEvent *ev=&w.combat.ev[k];
                if(ev->type==CB_EV_HIT&&((who==0&&ev->a==1&&ev->b==0)||(who==1&&ev->a==0&&ev->b==1))){reset=1;assert(w.pt.chase_t[0]==0);}
            }
        }
        assert(reset);
    }
    PASS("give-up: a hit the foe lands, and a hit it takes, resets the chase count");
}

/* ---- pointer-4 item 5: the soft push ---------------------------------------------------------------------------------------------------------------------------------------------------- */
/* six idle foes in a ring (centres 1.25 m from the player, touching), the player walks out with a heading order: the ticks until it stands 3 m from where it began (past the ring: foes at 1.25 m, bodies 0.6 m; the foe in its way is shoved ahead, which costs it a tenth of its speed); `share` is the player's part of an
 * overlap (the old rule 0.5, the soft push CB_PT_SOFT_PLAYER). Foes that are not under orders only get pushed, which is the worst case for a ring that pins. */
static int ring_exit(int six,float *dist_out){
    float pos[28];
    pos[0]=20;pos[1]=20;pos[2]=1;pos[3]=0;
    for(int k=0;k<six;k++){const float a=6.2831853f*(float)k/(float)six;pos[4+4*k]=20.f+1.25f*cosf(a);pos[5+4*k]=20.f+1.25f*sinf(a);pos[6+4*k]=-cosf(a);pos[7+4*k]=-sinf(a);}
    cmk(six+1,pos);
    cp_combat_fo_enable(&cw,0,1);
    for(int k=1;k<=six;k++){cp_combat_fo_enable(&cw,k,0);cw.c[k].prof.hp=100000;}
    CpCombatAction a={0};a.verb=CB_V_MOVE;a.dir=-1;a.heading_x=32767;a.heading_y=0;
    int t=0;
    for(;t<60;t++){
        assert(cp_combat_order(&cw,0,&a)==CB_OK);
        for(int k=1;k<=six;k++)cp_combat_fo_lock(&cw,k,0);
        cp_combat_step(&cw);
        if(cw.c[0].x-20.f>=3.0f){t++;break;}   /* 3 m from where it stood: past the ring (foes 1.25 m out, bodies 0.6 m) */
    }
    *dist_out=cw.c[0].x-20.f;
    return t;
}
static void soft_push(void){
    float d;
    const int t=ring_exit(6,&d);
    printf("  a ring of six foes: the player is 3 m out of the ring after %d ticks (%.1f s), %.2f m east of the start\n",t,(float)t*CB_DT,d);
    assert(t<=30);
    /* the share: the player gives way 0.1 of an overlap with a foe, 0.5 of one with a friend */
    static const float pos[16]={20,20,1,0, 20.6f,20,-1,0, 20,20,1,0, 20,20,1,0};
    for(int friend=0;friend<2;friend++){
        cmk(2,pos);cw.c[1].team=friend?0:1;
        cp_combat_step(&cw);
        const float moved_p=fabsf(cw.c[0].x-20.f),moved_o=fabsf(cw.c[1].x-20.6f);
        printf("  overlap with a %s: the player gave way %.3f m, the other %.3f m\n",friend?"friend":"foe",moved_p,moved_o);
        if(friend)assert(fabsf(moved_p-moved_o)<1e-4f);
        else assert(moved_p>0&&fabsf(moved_p/(moved_p+moved_o)-CB_PT_SOFT_PLAYER)<1e-3f);
    }
    PASS("soft push: the player takes 0.1 of an overlap with a foe (the foe 0.9, friends 0.5 each); a player in a ring of six foes walks out within 3 s");
}

/* ---- pointer-4 item 6: foes move between attacks -------------------------------------------------------------------------------------------------------------------------------------- */
static void reposition(void){
    int seen[16]={0},n_end=0,min_wait=999,short_wait=0;
    for(uint32_t seed=1;seed<=12;seed++){
        mk(&w,1,ESPINODO,3.2f,1,0,seed);engage(&w,1,0);
        int was=0,end_t=-1,r=0;
        for(int t=0;t<400&&w.active>=0;t++){
            CpStageInput in=wait_();stepw(&w,&in);
            const int now=foe_attacking(&w,1)||w.combat.c[1].phase!=CB_PH_IDLE;   /* the move or its stagger runs */
            if(was&&!now&&w.combat.c[1].move==CB_MOVE_NONE){   /* the attack ended on its own */
                end_t=t;r=w.pt.repo_t[0];
                if(r>=CP_PT_REPO_LO&&r<CP_PT_REPO_LO+CP_PT_REPO_N){seen[r]++;n_end++;}
                else if(r!=0)assert(!"repo_t outside 6..12");
            }
            if(!was&&now&&end_t>=0&&r>0){const int wait=t-end_t;if(wait<min_wait)min_wait=wait;if(wait<r)short_wait++;end_t=-1;}
            was=now;
        }
    }
    printf("  reposition: %d attack ends drew a clock; values 6..12 seen:",n_end);
    int distinct=0;for(int v=CP_PT_REPO_LO;v<CP_PT_REPO_LO+CP_PT_REPO_N;v++){printf(" %d:x%d",v,seen[v]);if(seen[v])distinct++;}
    printf("; shortest wait to the next attack %d ticks, waits shorter than their clock %d\n",min_wait,short_wait);
    assert(n_end>=20&&distinct>=4&&short_wait==0&&min_wait>=CP_PT_REPO_LO);
    PASS("reposition: after an attack a foe waits 6..12 ticks (drawn from its bot's stream) before the next one while the player is within 4 m");
}

/* ---- pointer-4 item 7: bump stagger ------------------------------------------------------------------------------------------------------------------------------------------------------- */
static void bump(void){
    int staggered[2]={0,0};
    for(int light=0;light<2;light++){
        static const float pos[12]={10,20,1,0, 11.7f,20,-1,0, 13.0f,20,-1,0};
        cmk(3,pos);
        CpCombatCreature *g=&cw.c[2];
        g->move=CB_BITE;g->phase=CB_PH_WINDUP;g->ptick=0;g->plen=40;g->verb=CB_V_IDLE;   /* the foe behind, mid wind-up */
        CpCombatAction a={0};a.verb=CB_V_ATTACK;a.move=CB_BITE;a.target=1;a.hold=(uint8_t)(light?0:6);assert(cp_combat_order(&cw,0,&a)==CB_OK);
        int hit_t=-1;
        for(int t=0;t<20;t++){
            cp_combat_step(&cw);
            for(int k=0;k<cw.n_ev;k++)if(cw.ev[k].type==CB_EV_HIT&&cw.ev[k].a==0&&cw.ev[k].b==1&&hit_t<0)hit_t=t;
            if(hit_t>=0&&t>=hit_t+2)break;
        }
        assert(hit_t>=0);
        /* did the foe behind get staggered (its wind-up cancelled, a recovery of 3)? look at the ticks after the hit */
        staggered[light]=cw.c[2].move==CB_MOVE_NONE&&cw.c[2].phase==CB_PH_RECOVERY&&cw.c[2].plen==CB_PT_BUMP_TICKS;
        printf("  %s bite on the foe in front: the foe behind %s (move %d phase %d plen %d); the player staggered %d\n",light?"light":"level 6",staggered[light]?"was staggered":"was not staggered",cw.c[2].move,cw.c[2].phase,cw.c[2].plen,cw.c[0].move==CB_MOVE_NONE&&cw.c[0].phase==CB_PH_RECOVERY);
    }
    assert(staggered[0]==1&&staggered[1]==1);   /* both knocks start above 3 m/s (7.2 and 15) */
    PASS("bump: a body knocked (>= 3 m/s) into another staggers it 3 ticks");
}

/* ---- pointer-4 runner: a scripted player fights 6 s, then runs ------------------------------------------------------------------------------------------------------------------------- */
/* the foes of `kind`: 0 Garfio, 1 Espinodo, 2 a raider trio (scout, raider, guard; one group). The player has its real hp and is not a god; the foes outlast the test. Returns 1 if the player is alive
 * after 6 s of fighting (repeat bite) and 15 s more of running straight away, 0 if it died. */
#ifndef RUNNER_TRIO_HP
#define RUNNER_TRIO_HP 400
#endif
static int runner(int kind,uint32_t seed,int *outcome){
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.pointer=1;
    if(kind==2)su.player.hp=RUNNER_TRIO_HP;   /* three raiders kill the default 100 hp player in about 3 s, before the 6 s of fighting are over: the trio is tested with a player that lives to run */
    const int n=kind==2?3:1;su.n=n;su.multi=kind==2;
    for(int i=0;i<n;i++){su.wild[i]=spawn(kind==0?GARFIO:kind==1?ESPINODO:RAIDER+i,4.5f+1.6f*(float)i,(float)i*1.4f);su.group[i]=(uint8_t)(kind==2);}
    assert(cp_stage_reset(&w,&su)==0);
    w.grace_until=1;evseen=0;memset(evc,0,sizeof evc);
    CpStageInput in=bite(1,8);
    int t=0;
    for(;t<80&&w.active<0;t++)stepw(&w,t?NULL:&in);
    if(w.active<0)return 1;   /* no fight began: nothing to survive */
    const uint32_t fight_t0=w.tick;
    int alive=1;
    for(;w.tick<fight_t0+60+150;){
        CpStageInput x=w.tick<fight_t0+60?bite(w.active+1,8):heading(-32767,0,0);
        if(w.tick>=fight_t0+60&&w.active<0)break;   /* the fight ended: fled (or dead) */
        if(w.tick<fight_t0+60&&w.active<0)break;
        stepw(&w,&x);
        if(w.player.hp<=0||w.outcome==CP_STAGE_DEATH){alive=0;break;}
    }
    *outcome=w.outcome;
    return alive&&w.outcome!=CP_STAGE_DEATH;
}
static void runner_survival(void){
    static const char *const name[3]={"Garfio","Espinodo","raider trio"};
    for(int k=0;k<3;k++){
        int ok=0,fled=0,died=0;
        for(uint32_t seed=1;seed<=20;seed++){
            int oc=0;const int r=runner(k,seed,&oc);
            ok+=r;if(oc==CP_STAGE_FLED)fled++;if(!r)died++;
        }
        printf("  runner vs %s: survived %d of 20 seeds (%d fights ended as a flight, %d deaths)\n",name[k],ok,fled,died);
        assert(ok>=16);
    }
    PASS("runner: a scripted player that fights 6 s then runs survives the next 15 s against Garfio, Espinodo and a raider trio in at least 80 % of 20 seeds each");
}

/* ---- pointer-4 replay: a snapshot taken while the new clocks run restores and replays to the same hashes ---------------------------------------------------------------------------------- */
static CpStageInput script_in(uint32_t t){return t<70?(t==0?bite(1,8):wait_()):(t<200?heading(-32767,0,0):(t<260?wait_():bite(1,8)));}
static void clocks_replay(void){
    static uint64_t h[500];static uint8_t snap[1<<20];
    int cases=0;
    for(uint32_t seed=1;seed<=6;seed++){
        mk(&w,3,ESPINODO,5.f,1,1,seed);w.debug_flags=0;w.setup.player.hp=100000;
        for(int i=0;i<3;i++)w.wild[i].profile.hp=100000;
        const CpStageSetup su=w.setup;
        uint32_t snap_t=0;size_t snap_len=0;int which=0;
        for(uint32_t t=0;t<500;t++){
            CpStageInput in=script_in(t);
            h[t]=cp_stage_step(&w,&in);
            if(!snap_len&&w.active>=0){
                int clock=0;
                for(int k=0;k<CP_STAGE_MAX_WILD;k++)clock|=(w.pt.giveup_t[k]>0?1:0)|(w.pt.open_t[k]>0?2:0)|(w.pt.repo_t[k]>0?4:0)|(w.pt.chase_t[k]>0?8:0);
                if(clock&(1|2)){const int r=cp_stage_snapshot(&w,snap,sizeof snap);assert(r>0);snap_len=(size_t)r;snap_t=t;which=clock;}
            }
        }
        if(!snap_len)continue;
        CpStageWorld *y=&w2;memset(y,0,sizeof *y);
        assert(cp_stage_restore(y,snap,snap_len,NULL)==CP_STAGE_SNAP_OK&&y->hash==h[snap_t]);
        for(uint32_t t=snap_t+1;t<500;t++){CpStageInput in=script_in(t);assert(cp_stage_step(y,&in)==h[t]);}
        cases++;
        printf("  seed %u: snapshot at tick %u with clocks (give-up/open/reposition/chase bits %d), replay identical to tick 500\n",seed,snap_t,which);
        (void)su;
    }
    assert(cases>=3);
    PASS("pointer-4: a snapshot taken while the give-up, opening, reposition or chase clocks run restores and replays to the same hashes");
}

/* ---- pointer-4 addition: charging (dir bit 4) pauses the auto-bite -------------------------------------------------------------------------------------------------------------------- */
static void charging(void){
    for(int pt=0;pt<2;pt++){
        mk(&w,1,ESPINODO,3.2f,pt,0,5);engage(&w,1,8);
        for(int t=0;t<12;t++)stepw(&w,NULL);
        n_starts=0;bcur=w.ev_total;
        { CpStageInput in=bite(w.active+1,8|16);stepw(&w,&in);note_starts(); }
        assert(pt?(w.pt.heavy&CP_PT_CHARGING)!=0:w.pt.heavy==0);
        for(int t=0;t<20;t++){stepw(&w,NULL);note_starts();}
        const int during=n_starts;
        if(!pt){assert(during>=1);continue;}   /* pointer off: bit 4 is ignored, the old rules keep biting (a plain attack order) */
        assert(w.pt.repeat&&w.pt.target==w.active+1&&(w.pt.heavy&CP_PT_CHARGING));
        CpCombatPreview pv;cp_combat_preview(&w.combat,0,CB_BITE,1,&pv);
        printf("  charging: %d bites in 20 ticks while holding (in reach %d)\n",during,pv.in_reach);
        assert(during<=1&&pv.in_reach);   /* at most the bite that was already winding up when the hold began */
        for(int t=0;t<10;t++){stepw(&w,NULL);note_starts();}
        assert(n_starts==during);
        /* release: a level 6 bite starts on the next tick and hits x2 */
        const float hp0=w.combat.c[1].hp;
        CpStageInput rel=bite(w.active+1,8|6);stepw(&w,&rel);note_starts();
        assert(!(w.pt.heavy&CP_PT_CHARGING)&&n_starts==during+1&&w.combat.c[0].move==CB_BITE&&w.combat.c[0].pt_mlvl==6);
        const int rel_t=(int)w.tick;
        for(int t=0;t<60;t++){stepw(&w,NULL);note_starts();}
        printf("  release: heavy bite began at tick %d, %d bites in the next 60 ticks, foe hp %.1f -> %.1f\n",rel_t,n_starts-during-1,hp0,w.combat.c[1].hp);
        assert(n_starts-during-1>=5&&w.combat.c[1].hp<hp0);
        for(int i=during+1;i<n_starts-1&&i+1<256;i++)assert(starts[i+1]-starts[i]>=CP_PT_BITE_TICKS);
        /* a move order clears the flag; so does a dash */
        { CpStageInput in=bite(w.active+1,8|16);stepw(&w,&in);assert(w.pt.heavy&CP_PT_CHARGING);
          in=heading(-32767,0,0);stepw(&w,&in);assert(!(w.pt.heavy&CP_PT_CHARGING)&&w.pt.repeat);
          in=bite(w.active+1,8|16);stepw(&w,&in);assert(w.pt.heavy&CP_PT_CHARGING);
          in=dashin(-32767,0,0);stepw(&w,&in);assert(!(w.pt.heavy&CP_PT_CHARGING));
          in=bite(w.active+1,8|16);stepw(&w,&in);assert(w.pt.heavy&CP_PT_CHARGING);
          in=wait_();stepw(&w,&in);assert(w.pt.heavy&CP_PT_CHARGING);   /* a wait keeps it */
          CpStageInput fl={0};fl.verb=CP_STAGE_FLEE;cp_stage_order(&w,&fl);assert(!(w.pt.heavy&CP_PT_CHARGING)); }
    }
    PASS("charging: dir bit 4 pauses the auto-bite (kept target and repeat stay); the release bites heavy at once and the cadence resumes; a move order, a dash and a flee clear it; pointer off ignores it");
}

/* ---- pointer-6 (A232.3): friends in the pointer fight. Tracker test PF-3 is the owner's; this is the part the core can prove. Every number a lab starting value (world.h), the table of item 7 is a measurement. ---------- */
static CpStageSpawn friend_spawn(float x,float z){
    CpStageSpawn s={.x=x,.z=z,.home_x=x,.home_z=z,.species=GARFIO,.bot=-1,.profile=CP_STAGE_SPECIES[GARFIO].profile};
    return s;
}
/* three foes east of the player: kind 0 raider trio (scout, raider, guard), 1 first-loop raid (two scouts and a raider), 2 three Espinodo that outlast the test; `nfr` bonded Garfio friends west of it.
 * god: the player cannot die; join_now: the friends enter the fight at once (no reaction delay) */
static float friend_hp;   /* 0: the species' own hp (Garfio, 101); else the friends' hp (the tests that are not about their health use a very high one) */
static void fmk(CpStageWorld *x,int kind,int nfr,uint32_t seed,int god,int join_now,int pointer){
    static const int roles[2][3]={{0,1,2},{0,0,1}};
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.pointer=pointer;su.multi=1;su.n=3+nfr;
    for(int i=0;i<3;i++){
        if(kind==2)su.wild[i]=spawn(ESPINODO,5.f+1.6f*(float)i,1.4f*(float)i);
        else{su.wild[i]=spawn(RAIDER+roles[kind][i],5.f+1.6f*(float)i,1.4f*(float)i);su.wild[i].profile=cp_stage_raider_profile(roles[kind][i]);}
        su.group[i]=1;
    }
    for(int j=0;j<nfr;j++){su.wild[3+j]=friend_spawn(-2.5f,(j&1?1.8f:-1.8f));if(friend_hp>0)su.wild[3+j].profile.hp=friend_hp;}
    if(god)su.player.hp=100000;
    assert(cp_stage_reset(x,&su)==0);
    x->grace_until=1;
    if(god)x->debug_flags|=CP_STAGE_FLAG_GOD;
    if(join_now)x->debug_flags|=CP_STAGE_FLAG_JOIN_NOW;
    for(int j=0;j<nfr;j++){x->social.c[3+j].bonded=1;x->social.c[3+j].trust=60;assert(cp_stage_pack_add(x,3+j)>=0);}
    if(x==&w){evseen=0;memset(evc,0,sizeof evc);}
}
static float d_pl,d_fr;static int fh_on[CP_STAGE_MAX_WILD+1];   /* damage by the player and by the friends; friend hits per target world id */
static void tally_reset(void){d_pl=d_fr=0;memset(fh_on,0,sizeof fh_on);}
static void tally(const CpStageWorld *x){
    for(int k=0;k<x->combat.n_ev;k++){
        const CpCombatEvent *ev=&x->combat.ev[k];
        if(ev->type!=CB_EV_HIT||x->combat.c[ev->b].team!=1)continue;
        if(ev->a==0)d_pl+=ev->amount;
        else if(x->combat.c[ev->a].team==0){d_fr+=ev->amount;const int id=cp_stage_fighter_id(x,ev->b);if(id>=0&&id<=CP_STAGE_MAX_WILD)fh_on[id]++;}
    }
}
static int fstep(CpStageWorld *x,const CpStageInput *in){cp_stage_step(x,in);tally(x);return x->active>=0;}
static int friends_fighting(const CpStageWorld *x){int n=0;for(int k=0;k<CP_PACK_MAX;k++)n+=x->pack.slot[k]>=0&&x->pack.mode[k]==CP_PACK_FIGHT&&x->pack.cidx[k]>=0&&x->combat.c[x->pack.cidx[k]].alive;return n;}
static int friend_target_id(const CpStageWorld *x,int k){return cp_stage_fighter_id(x,x->fight.ftgt[k]);}
static int foe_target_ci(const CpStageWorld *x,int ci){
    for(int k=0;k<CP_FIGHT_FOES;k++)if(x->fight.foe[k]>=0&&x->fight.mode[k]==CP_FOE_FIGHTING&&x->fight.fci[k]==ci)return k==0?x->pack.foe:x->fight.tgt[k];
    return -1;
}
static void fstart(CpStageWorld *x,int dir){   /* click foe 1 (dir 8 = the repeat flag: a kept target; 0 = one bite, no kept target) and run until all friends are in the fight */
    CpStageInput in=bite(1,dir);
    for(int t=0;t<80&&x->active<0;t++)fstep(x,t?NULL:&in);
    assert(x->active>=0);
    for(int t=0;t<120&&friends_fighting(x)<(int)(x->pack.used?cp_stage_pack_count(x):0);t++)fstep(x,NULL);
}
/* 1. follow the click */
static void friends_follow(void){
    friend_hp=100000;
    int sum=0,ok=0,mn=999;
    for(uint32_t seed=1;seed<=8;seed++){
        fmk(&w,2,2,seed,1,1,1);fstart(&w,8);
        assert(w.pt.target==w.active+1&&friends_fighting(&w)==2);
        const int first=w.active+1;
        for(int t=0;t<5;t++)fstep(&w,NULL);
        for(int k=0;k<CP_PACK_MAX;k++)if(w.pack.mode[k]==CP_PACK_FIGHT)assert(friend_target_id(&w,k)==first);
        tally_reset();
        for(int t=0;t<100;t++)fstep(&w,NULL);
        printf("  follow the click, seed %u: friends landed %d hits on the clicked foe %d in 10 s\n",seed,fh_on[first],first);
        sum+=fh_on[first];ok+=fh_on[first]>=10;if(fh_on[first]<mn)mn=fh_on[first];
    }
    printf("  follow the click: mean %.1f hits in 10 s over 8 seeds, %d of 8 seeds reached 10, fewest %d\n",(double)sum/8.,ok,mn);
    assert(mn>=10);   /* every seed lands >= 10 hits on the clicked foe in 10 s */
    fmk(&w,2,2,3,1,1,1);fstart(&w,8);
    const int first=w.active+1;
    /* switch the kept target */
    CpStageInput lk={0};lk.verb=CP_STAGE_LOCK;lk.target=first==1?2:1;
    tally_reset();fstep(&w,&lk);
    assert(w.pt.target==lk.target);
    int retarget=-1,first_hit=-1;
    for(int t=0;t<40;t++){
        int all=1;for(int k=0;k<CP_PACK_MAX;k++)if(w.pack.mode[k]==CP_PACK_FIGHT&&friend_target_id(&w,k)!=lk.target)all=0;
        if(all&&retarget<0)retarget=t;
        if(fh_on[lk.target]>0&&first_hit<0)first_hit=t;
        fstep(&w,NULL);
    }
    printf("  switch: both friends ordered onto foe %d after %d ticks, first friend hit on it after %d ticks (limit 20)\n",lk.target,retarget,first_hit);
    assert(retarget>=0&&retarget<=2&&first_hit>=0&&first_hit<=20);
    PASS("friends land >= 10 hits on the clicked foe in 10 s; a new kept target moves them within 2 s");
}
/* 2. no kept target: spread, and the foes they tie up go for them */
static void friends_spread(void){
    friend_hp=100000;
    int diff=0,ticks=0,tie_n=0,tie_ok=0;
    for(uint32_t seed=1;seed<=5;seed++){
        fmk(&w,2,2,seed,1,1,1);fstart(&w,0);   /* one bite, no repeat: no kept target */
        assert(w.pt.target==0);
        for(int t=0;t<100;t++){
            fstep(&w,NULL);
            if(w.active<0)break;
            int ids[CP_PACK_MAX],n=0;
            for(int k=0;k<CP_PACK_MAX;k++)if(w.pack.mode[k]==CP_PACK_FIGHT&&w.pack.cidx[k]>=0&&w.combat.c[w.pack.cidx[k]].alive)ids[n++]=k;
            if(n<2)continue;
            ticks++;diff+=w.fight.ftgt[ids[0]]!=w.fight.ftgt[ids[1]];
            for(int a=0;a<n;a++){
                const int fc=w.pack.cidx[ids[a]],tc=w.fight.ftgt[ids[a]];
                const CpCombatCreature *f=&w.combat.c[fc],*e=&w.combat.c[tc];
                const float g=sqrtf((f->x-e->x)*(f->x-e->x)+(f->y-e->y)*(f->y-e->y))-cp_combat_body_radius(&f->prof)-cp_combat_body_radius(&e->prof);
                if(g<=CP_PT_TIE_REACH){tie_n++;tie_ok+=foe_target_ci(&w,tc)==fc;}
            }
        }
    }
    printf("  spread: two friends on two different foes %d of %d ticks (%.0f %%); a foe a friend is on within %.1f m goes for that friend %d of %d friend-ticks (%.0f %%)\n",diff,ticks,100.f*(float)diff/(float)(ticks?ticks:1),CP_PT_TIE_REACH,tie_ok,tie_n,100.f*(float)tie_ok/(float)(tie_n?tie_n:1));
    assert(ticks>=100&&diff*10>=ticks*7&&tie_n>=20&&tie_ok*10>=tie_n*7);
    PASS("with no kept target two friends are on two different foes >= 70 % of ticks, and the foes they are on within reach go for them (>= 70 %)");
}
/* 3. rest at 25 %, heal, return at 50 % */
static void friends_rest(void){
    friend_hp=300;   /* a friend with room to heal in a few seconds: its hp is set by hand */
    fmk(&w,2,1,4,1,1,1);fstart(&w,8);
    int fk=-1;for(int k=0;k<CP_PACK_MAX;k++)if(w.pack.mode[k]==CP_PACK_FIGHT)fk=k;
    assert(fk>=0);
    const int ci=w.pack.cidx[fk],slot=w.pack.slot[fk];
    const float max=w.wild[slot].profile.hp;
    assert(!(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST));
    /* just above the line: no rest; just below: rest from the next tick */
    w.combat.c[ci].hp=max*.26f;fstep(&w,NULL);assert(!(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST)||w.combat.c[ci].hp<max*.25f);
    if(!(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST)){w.combat.c[ci].hp=max*.24f;fstep(&w,NULL);}
    assert(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST&&w.pack.mode[fk]==CP_PACK_FIGHT&&!(w.pack.left_mask>>fk&1));
    int calm_ticks=0,attacked_far=0,far_ticks=0,heal_ok=0,back_at=-1;float hp_prev=w.combat.c[ci].hp;int calm_t0=-1;
    uint32_t hits_on_friend=0;
    for(int t=0;t<400;t++){
        const int resting=(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST)!=0;
        const CpCombatCreature *f=&w.combat.c[ci];
        float gap=1e9f;for(int j=1;j<w.combat.n;j++){const CpCombatCreature *c=&w.combat.c[j];if(j==ci||!c->alive||c->team==f->team)continue;float g=sqrtf((f->x-c->x)*(f->x-c->x)+(f->y-c->y)*(f->y-c->y))-cp_combat_body_radius(&c->prof)-cp_combat_body_radius(&f->prof);if(g<gap)gap=g;}
        const int far=resting&&gap>CP_PT_FRIEND_CALM_R;
        if(far){far_ticks++;if(calm_t0<0)calm_t0=t;}
        fstep(&w,NULL);
        if(w.active<0)break;
        if(far){   /* it was far when the orders were given: no foe was ordered onto it, no foe hit it */
            for(int j=1;j<w.combat.n;j++){const CpCombatCreature *c=&w.combat.c[j];if(j==ci||!c->alive||c->team==w.combat.c[ci].team)continue;if(c->verb_target==ci&&(c->verb==CB_V_ATTACK||c->verb==CB_V_APPROACH))attacked_far++;}
            for(int k=0;k<w.combat.n_ev;k++)if(w.combat.ev[k].type==CB_EV_HIT&&w.combat.ev[k].b==ci)hits_on_friend++;
        }
        const float hp=w.combat.c[ci].hp;
        if(far&&resting&&hp>hp_prev){calm_ticks++;if(fabsf((hp-hp_prev)-CP_PT_FRIEND_HEAL)<0.01f||hp>=max-0.01f)heal_ok++;}
        hp_prev=hp;
        if(resting&&!(w.pt.friend_rest[fk]&CP_PT_FRIEND_REST)&&back_at<0){back_at=t;assert(hp>=max*CP_PT_FRIEND_RETURN-0.01f);}
        if(back_at>=0)break;
    }
    printf("  rest: friend at %.0f of %.0f hp rested, %d ticks farther than %.0f m from every foe (healed %.1f hp a tick on %d of %d, foes aimed at it on %d, hits on it %u), back in the fight at tick %d with %.1f hp\n",max*.24f,max,far_ticks,CP_PT_FRIEND_CALM_R,CP_PT_FRIEND_HEAL,heal_ok,calm_ticks,attacked_far,hits_on_friend,back_at,w.combat.c[ci].hp);
    assert(far_ticks>=10&&calm_ticks>=10&&heal_ok==calm_ticks&&attacked_far==0&&hits_on_friend==0&&back_at>=0);
    /* it fights again */
    tally_reset();
    for(int t=0;t<60;t++)fstep(&w,NULL);
    assert(w.active>=0&&fh_on[1]+fh_on[2]+fh_on[3]>=2);
    PASS("a friend under 25 % rests (not the permanent leave), heals 1.5 hp a tick while far from every foe, is not attacked while far, and bites again from 50 %");
}
/* 4. pointer off: the friends' state stays zero and the old leave rule stands */
static void friends_off(void){
    friend_hp=0;
    fmk(&w,2,2,5,1,1,0);fstart(&w,0);
    for(int t=0;t<200;t++){fstep(&w,NULL);for(int k=0;k<CP_PACK_MAX;k++)assert(w.pt.friend_rest[k]==0);}
    PASS("pointer off: friend_rest stays zero with friends fighting");
}
/* the scripted player of item 7: the kept target and the auto-bite, and a dash across a foe's wedge (a foe whose wind-up began with the player in its reach and arc) while a charge is left */
static int script_dash=1;   /* 0: the player only keeps the target and bites (pointer-4's measure: it stands in the wedge) */
static CpStageInput pscript(CpStageWorld *x){
    if(x->active<0)return wait_();
    const CpCombatCreature *p=&x->combat.c[0];
    if(script_dash&&x->pt.dash_charges>0&&p->alive&&!cp_combat_pt_dashing(p)){
        for(int ci=1;ci<x->combat.n;ci++){
            const CpCombatCreature *c=&x->combat.c[ci];
            if(!c->alive||c->team!=1||c->phase!=CB_PH_WINDUP)continue;
            const int wid=cp_stage_fighter_id(x,ci);
            if(wid<1||!x->pt.wedge[wid-1])continue;
            const float dx=p->x-c->x,dy=p->y-c->y,l=sqrtf(dx*dx+dy*dy);
            if(l<1e-3f)continue;
            float hx=-dy/l,hy=dx/l;if(wid&1){hx=-hx;hy=-hy;}
            return dashin((int)(hx*32767.f),(int)(hy*32767.f),0);
        }
    }
    return x->pt.repeat?wait_():bite(x->active+1,8);
}
typedef struct { int win,died,ticks,friend_dead; float d_pl,d_fr; } FRun;
static FRun frun(int kind,int nfr,uint32_t seed){
    FRun r={0};friend_hp=0;
    fmk(&w,kind,nfr,seed,0,0,1);tally_reset();
    CpStageInput in=bite(1,8);
    int t=0;
    for(;t<80&&w.active<0;t++)fstep(&w,t?NULL:&in);
    uint32_t t0=w.tick;
    for(;w.active>=0&&w.tick<t0+900;){CpStageInput x=pscript(&w);fstep(&w,&x);}
    r.ticks=(int)(w.tick-t0);
    r.win=w.active<0&&w.outcome==CP_STAGE_VICTORY;r.died=w.outcome==CP_STAGE_DEATH;
    r.d_pl=d_pl;r.d_fr=d_fr;
    for(int j=0;j<nfr;j++)r.friend_dead+=w.wild[3+j].dead;
    return r;
}
static void friends_table(void){
    static const char *const kname[2]={"raider trio (scout, raider, guard)","first-loop raid (2 scouts, raider)"};
    for(int dash=1;dash>=0;dash--)for(int kind=0;kind<2;kind++)for(int nfr=0;nfr<3;nfr++){
        script_dash=dash;
        int wins=0,deaths=0,fd=0;double secs_w=0,secs_all=0,secs_d=0,dpl=0,dfr=0;
        for(uint32_t seed=1;seed<=20;seed++){
            const FRun r=frun(kind,nfr,seed);
            wins+=r.win;deaths+=r.died;fd+=r.friend_dead;secs_all+=r.ticks*.1;if(r.win)secs_w+=r.ticks*.1;if(r.died)secs_d+=r.ticks*.1;dpl+=r.d_pl;dfr+=r.d_fr;
        }
        const double share=dpl+dfr>0?100.*dfr/(dpl+dfr):0;
        printf("  TABLE %s %-36s friends %d: win %3d %%, fight %.1f s mean over wins (%.1f s over all), player died %2d of 20 (%.1f s mean), friend damage share %.0f %%, friends dead %d\n",dash?"dashes":"no dash",kname[kind],nfr,wins*5,wins?secs_w/wins:0.,secs_all/20,deaths,deaths?secs_d/deaths:0.,share,fd);
    }
    script_dash=1;
    PASS("item 7 table printed (a measurement; the share of the trio with two friends is the brief's 30-50 % check, reported not tuned)");
}
/* 5. replay and snapshot with the friends' clocks running */
static CpStageInput fscript(uint32_t t){(void)t;return pscript(&w);}
static void friends_replay(void){
    friend_hp=0;
    static uint64_t h[700];static uint8_t snap[1<<20];
    int cases=0;
    for(uint32_t seed=1;seed<=6;seed++){
        fmk(&w,0,2,seed,0,0,1);
        size_t snap_len=0;uint32_t snap_t=0;int rested=0;
        CpStageInput in=bite(1,8);
        for(uint32_t t=0;t<700;t++){
            CpStageInput x=t==0?in:(w.active>=0?pscript(&w):wait_());
            h[t]=cp_stage_step(&w,&x);
            for(int k=0;k<CP_PACK_MAX;k++)if(w.pt.friend_rest[k]&CP_PT_FRIEND_REST)rested=1;
            if(!snap_len&&w.active>=0&&rested){const int r=cp_stage_snapshot(&w,snap,sizeof snap);assert(r>0);snap_len=(size_t)r;snap_t=t;}
        }
        if(!snap_len)continue;
        CpStageWorld *y=&w2;memset(y,0,sizeof *y);
        assert(cp_stage_restore(y,snap,snap_len,NULL)==CP_STAGE_SNAP_OK&&y->hash==h[snap_t]);
        for(uint32_t t=snap_t+1;t<700;t++){CpStageInput x=y->active>=0?pscript(y):wait_();assert(cp_stage_step(y,&x)==h[t]);}
        cases++;
        printf("  seed %u: snapshot at tick %u with a friend resting, replay identical to tick 700\n",seed,snap_t);
    }
    assert(cases>=1);
    (void)fscript;
    PASS("pointer-6: a snapshot taken while a friend rests restores and replays to the same hashes");
}
/* ---- ALPHA-1: bots against what the prologue throws at the player (the egg scout alone, the raid alone, the raid with one and two friends) ----------------------------------------------- */
/* careful = pscript with dashes (dashes out of a wedge while a wind-up has it inside), masher = keeps the target and bites only, runner = fights 6 s then heads away for 15 s.
 * kind 0: one raider scout; 1: the first-loop raid (two scouts and a raider). The player is the real 100 hp starter, not a god; friends are bonded Garfio. */
static void pmk(CpStageWorld *x,int kind,int nfr,uint32_t seed){
    static const int roles[2][3]={{0,0,0},{0,0,1}};
    const int nf=kind==0?1:3;
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.pointer=1;su.multi=nf>1;su.n=nf+nfr;
    for(int i=0;i<nf;i++){su.wild[i]=spawn(RAIDER+roles[kind][i],5.f+1.6f*(float)i,1.4f*(float)i);su.wild[i].profile=cp_stage_raider_profile(roles[kind][i]);su.group[i]=(uint8_t)(nf>1);}
    for(int j=0;j<nfr;j++)su.wild[nf+j]=friend_spawn(-2.5f,(j&1?1.8f:-1.8f));
    assert(cp_stage_reset(x,&su)==0);
    x->grace_until=1;
    for(int j=0;j<nfr;j++){x->social.c[nf+j].bonded=1;x->social.c[nf+j].trust=60;assert(cp_stage_pack_add(x,nf+j)>=0);}
    if(x==&w){evseen=0;memset(evc,0,sizeof evc);}
}
typedef struct { int win,died,ticks; float hp; } BRun;
/* style 0 careful, 1 masher, 2 runner (fights 6 s then leaves), 3 runner2s (fights 2 s then leaves) (win = alive and the fight over 15 s after the flight began, with the fight not won) */
static BRun brun(int style,int kind,int nfr,uint32_t seed){
    BRun r={0};
    pmk(&w,kind,nfr,seed);
    CpStageInput in=bite(1,8);
    int t=0;
    for(;t<80&&w.active<0;t++)fstep(&w,t?NULL:&in);
    const uint32_t t0=w.tick;
    if(style>=2){const int fight_t=style==2?60:20;
        if(w.active<0){r.win=w.player.hp>0;r.hp=w.player.hp;return r;}
        for(;w.tick<t0+fight_t+150;){
            CpStageInput x=w.tick<t0+fight_t?bite(w.active+1,8):heading(-32767,0,0);
            if(w.active<0)break;
            fstep(&w,&x);
            if(w.player.hp<=0||w.outcome==CP_STAGE_DEATH)break;
        }
        r.died=w.player.hp<=0||w.outcome==CP_STAGE_DEATH;r.win=!r.died;r.ticks=(int)(w.tick-t0);r.hp=w.player.hp;
        return r;
    }
    script_dash=style==0;
    for(;w.active>=0&&w.tick<t0+900;){CpStageInput x=pscript(&w);fstep(&w,&x);}
    script_dash=1;
    r.ticks=(int)(w.tick-t0);
    r.win=w.active<0&&w.outcome==CP_STAGE_VICTORY;r.died=w.outcome==CP_STAGE_DEATH;
    r.hp=r.died?0.f:w.player.hp;
    return r;
}
static double bot_row(const char *style,int st,int kind,int nfr,double *time_out){
    int wins=0,deaths=0;double secs=0,hp=0,secs_all=0;
    for(uint32_t seed=1;seed<=20;seed++){
        const BRun r=brun(st,kind,nfr,seed);
        wins+=r.win;deaths+=r.died;secs_all+=r.ticks*.1;
        if(r.win){secs+=r.ticks*.1;hp+=r.hp;}
    }
    const double pct=wins*5.;
    printf("  BOT %-7s %-22s friends %d: %s %3.0f %%, time %.1f s mean over %s (%.1f s over all), hp left %.0f (mean over %s), died %2d of 20\n",
        style,kind==0?"egg scout alone":"raid (2 scouts+raider)",nfr,st>=2?"escaped":"win",pct,wins?secs/wins:0.,st>=2?"escapes":"wins",secs_all/20,wins?hp/wins:0.,st>=2?"escapes":"wins",deaths);
    if(time_out)*time_out=wins?secs/wins:0.;
    return pct;
}
static void bots_table(void){
    double t=0;
    /* the brief's targets (starting values; the owner's play decides): the bands are printed beside the numbers, nothing here is asserted but the table running */
    bot_row("careful",0,0,0,&t);bot_row("masher",1,0,0,NULL);bot_row("runner",2,0,0,NULL);bot_row("runner2s",3,0,0,NULL);
    bot_row("careful",0,1,0,NULL);bot_row("masher",1,1,0,NULL);bot_row("runner",2,1,0,NULL);bot_row("runner2s",3,1,0,NULL);
    bot_row("careful",0,1,1,NULL);bot_row("masher",1,1,1,NULL);
    bot_row("careful",0,1,2,NULL);bot_row("masher",1,1,2,NULL);
    PASS("ALPHA-1 bot table printed (careful, masher, runner against the scout, the raid, the raid with one and two friends; 20 seeds each)");
}
int main(void){setvbuf(stdout,NULL,_IONBF,0);
    free_move();
    escape();
    auto_bite();
    lock_switch();
    heavy();
    reserved();
    replay();
    dash_geometry();
    dash_hits();
    dash_invuln();
    dash_stage();
    dash_charges();
    dash_order_interplay();
    dash_sea();
    dash_replay();
    opening();
    opening_hit();
    heavy_interrupt();
    knockback();
    knockback_sea();
    giveup();
    soft_push();
    reposition();
    bump();
    runner_survival();
    clocks_replay();
    charging();
    friends_follow();
    friends_spread();
    friends_rest();
    friends_off();
    friends_replay();
    friends_table();
    bots_table();
    printf("test_pointer: all passed\n");
    return 0;
}
