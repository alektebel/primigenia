/* CR-1 multi-fighter fights (docs/plans/combat-roles.md section 1). Tracker test MF1. Run by `make test` (multifight-test).
 * Covers: the roster and its cap, group joins with the A108 delay, the ring queue, attack tokens (pile-on and tell spacing), the lock (LOCK order,
 * order on another foe, soft retarget, handover on a death), kills and the rout, one-foe equivalence, snapshot and replay, and the cost per tick. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static CpStageWorld w,w2;
#define PASS(name) printf("PASS multifight: %s\n",name)
enum { ESPINODO=2,GARFIO=3 };
static int FOE=ESPINODO;   /* the foe species of mk(): Espinodo is territorial (breaks under 25 % hp in a group), Garfio aggressive (never) */
/* the event ring holds 64: count the events of the main world as they are pushed */
static unsigned evseen;static int evc[64];
static void stepw(CpStageWorld *x,const CpStageInput *in){
    cp_stage_step(x,in);
    if(x==&w){for(;evseen<x->ev_total;evseen++){const int t=x->events[evseen%CP_STAGE_MAX_EVENTS].type;if(t>=0&&t<64)evc[t]++;}}
}
static int ev_count(const CpStageWorld *x,int type){(void)x;return evc[type];}

/* n foes of one species 6..12 m from the player at the origin, in one group; the player gets `hp`; AI on */
static void mk(CpStageWorld *x,int n,int multi,int group,float hp,uint32_t seed){
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=n;su.multi=multi;su.player.hp=hp;
    for(int i=0;i<n;i++){
        const float a=.7f*(float)i,r=7.f+.8f*(float)i,px=r*cosf(a),pz=r*sinf(a);
        su.wild[i]=(CpStageSpawn){.x=px,.z=pz,.home_x=px,.home_z=pz,.species=FOE,.bot=-1,.profile=CP_STAGE_SPECIES[FOE].profile};
        su.group[i]=(uint8_t)group;
    }
    assert(cp_stage_reset(x,&su)==0);
    x->grace_until=1;
    if(x==&w){evseen=0;memset(evc,0,sizeof evc);}
}
static void attack(CpStageWorld *x,int id){
    CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=id;in.move=CB_BITE;
    stepw(x,&in);
}
static int fighting(const CpStageWorld *x){int n=0;for(int k=0;k<CP_FIGHT_FOES;k++)n+=x->fight.foe[k]>=0&&x->fight.mode[k]==CP_FOE_FIGHTING;return n;}
/* run until the fight ends, feeding the standing bite order; returns ticks */
static int until_end(CpStageWorld *x,int max){
    int t=0;
    for(;t<max;t++){
        if(x->active>=0){CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=x->active+1;in.move=CB_BITE;cp_stage_step(x,&in);}
        else if(t>3)break;
        else cp_stage_step(x,NULL);
    }
    return t;
}

/* 1. a fight with several foes of one group: they join with the delay, at most 4, the rest wait in the ring and step in */
static void roster(void){
    FOE=ESPINODO;
    mk(&w,7,1,1,100000,42);
    attack(&w,1);
    assert(w.active==0&&w.fight.used&&w.fight.foe[0]==0&&w.fight.fci[0]==1);
    assert(w.combat.n==2&&fighting(&w)==1);   /* nobody joined yet: the delay is 2.4 s at the earliest... */
    int max_f=1,max_q=0,max_n=2,seen_join=0;
    for(int t=0;t<400&&w.active>=0;t++){
        attack(&w,w.active+1);
        if(w.combat.tick<20)assert(fighting(&w)==1);   /* A108: nobody before CP_PACK_JOIN_BASE ticks */
        if(fighting(&w)>max_f)max_f=fighting(&w);
        int q=0;for(int i=0;i<32;i++)q+=w.fight.queue>>i&1u;
        if(q>max_q)max_q=q;
        if(w.combat.n>max_n)max_n=w.combat.n;
        assert(fighting(&w)<=CP_FIGHT_FOES&&w.combat.n<=CB_MAX_CREATURES);
        seen_join=ev_count(&w,CP_STAGE_EV_FOE_JOINED);
    }
    printf("  roster: max_f %d joins %d max_q %d\n",max_f,seen_join,max_q);
    assert(max_f==4&&seen_join>=3&&max_q>=1);
    PASS("up to 4 foes fight at once, the delay holds back the joiners, the rest wait in the ring");
    for(int k=0;k<CP_FIGHT_FOES;k++)if(w.active<0)assert(w.fight.foe[k]==-1);   /* the roster is cleared at the end */
    PASS("the roster is cleared when the fight ends");
}

/* 1b. a raider nest's members are one group without any tag, and a nest defends with 3 at a time */
static void nest_cap(void){
    CpStageSetup su;cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=5;su.multi=1;su.player.hp=100000;
    for(int i=0;i<5;i++){
        const float x=5.f+(float)i*.9f,z=(i%2)?2.f:-2.f;
        su.wild[i]=(CpStageSpawn){.x=x,.z=z,.home_x=x,.home_z=z,.species=GARFIO,.bot=-1,.profile=CP_STAGE_SPECIES[GARFIO].profile};
    }
    su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=9,.z=0,.hp=300,.leader=4,.members=31u};
    assert(cp_stage_reset(&w,&su)==0);w.grace_until=1;evseen=0;memset(evc,0,sizeof evc);
    for(int i=0;i<5;i++){assert(cp_stage_group(&w,i)==100);w.wild[i].hp=w.wild[i].profile.hp=3000;}
    attack(&w,1);
    int most=0,qmax=0;
    for(int t=0;t<400&&w.active>=0;t++){
        attack(&w,w.active+1);
        int n=0;for(int k=0;k<CP_FIGHT_FOES;k++)n+=w.fight.foe[k]>=0&&w.fight.mode[k]!=CP_FOE_FREE;
        if(n>most)most=n;
        int q=0;for(int i=0;i<32;i++)q+=w.fight.queue>>i&1u;
        if(q>qmax)qmax=q;
    }
    printf("  nest: most foes at once %d, most waiting %d\n",most,qmax);
    assert(most==CP_FOE_NEST_CAP&&qmax>=5-CP_FOE_NEST_CAP);
    PASS("a nest's members join as one group, up to the cap, the remaining defenders wait in the ring");
}

/* 2. tokens: at most 2 wind-ups aimed at the player at once, 0.4 s between two wind-up starts, on 99 % of ticks and always for the spacing */
static void tokens(void){
    FOE=GARFIO;
    int ticks=0,over=0,gaps=0;
    for(uint32_t seed=1;seed<=12;seed++){
        mk(&w,4,1,1,100000,seed);
        attack(&w,1);
        if(getenv("MF_NOTOK"))w.combat.tok_on=0;   /* a check of the test itself: without tokens it must fail */
        int prev_tok=0;
        for(int t=0;t<500&&w.active>=0;t++){
            attack(&w,w.active+1);
            int on=0;
            for(int ci=1;ci<w.combat.n;ci++){
                const CpCombatCreature *c=&w.combat.c[ci];
                const int wind=c->alive&&c->team==1&&c->phase==CB_PH_WINDUP&&c->move>=0&&!(CP_COMBAT_MOVES[c->move].flags&(CB_F_SELF|CB_F_GUARD))&&c->verb_target==0;
                on+=wind;
            }
            if(w.combat.tok_last[0]&&w.combat.tok_last[0]!=prev_tok){   /* the exact tick a wind-up on the player began (tok_last is tick + 1) */
                const int st=w.combat.tok_last[0]-1;
                if(prev_tok&&st-(prev_tok-1)<CB_TOK_SPACING)gaps++;
                prev_tok=w.combat.tok_last[0];
            }
            ticks++;over+=on>2;
        }
    }
    printf("  pile-on: %d of %d ticks over 2; spacing breaks %d\n",over,ticks,gaps);
    assert(ticks>500&&over*100<=ticks&&gaps==0);
    PASS("at most 2 wind-ups on the player on 99 % of ticks, never two within 0.4 s");
}

/* 3. the lock: LOCK order, an order on another foe, the soft retarget, the handover when the locked foe dies */
static void lock(void){
    FOE=GARFIO;
    mk(&w,4,1,1,100000,42);
    for(int i=0;i<4;i++)w.wild[i].x=w.wild[i].home_x=3.f+(float)i*1.2f,w.wild[i].z=w.wild[i].home_z=(i%2)?2.f:-2.f;
    {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};assert(cp_stage_debug(&w,&d)==0);}
    attack(&w,1);
    for(int t=0;t<12;t++)attack(&w,w.active+1);
    assert(fighting(&w)==4);
    const int first=w.active;
    CpStageInput lk={0};lk.verb=CP_STAGE_LOCK;
    assert(cp_stage_order(&w,&lk)==0&&w.active!=first);
    const int second=w.active;
    assert(w.fight.foe[0]==second&&w.fight.fci[0]==1&&w.combat.c[1].alive&&cp_stage_fighter_id(&w,1)==second+1);
    PASS("the LOCK order moves the lock to the next foe; slot 1 follows it");
    lk.target=first+1;
    assert(cp_stage_order(&w,&lk)==0&&w.active==first);
    lk.target=999;assert(cp_stage_order(&w,&lk)<0);
    int other=-1;for(int k=1;k<CP_FIGHT_FOES;k++)if(w.fight.foe[k]>=0)other=w.fight.foe[k];
    CpStageInput at={0};at.verb=CP_STAGE_ATTACK;at.target=other+1;at.move=CB_BITE;
    assert(cp_stage_order(&w,&at)==0&&w.active==other&&w.order.target==other+1);
    PASS("an order on another foe of the fight moves the lock there");
    /* soft retarget: an attack held towards a foe inside the strike band */
    {
        const CpCombatCreature *p=&w.combat.c[0];
        int best=-1;float bd=1e9f;
        for(int k=1;k<CP_FIGHT_FOES;k++)if(w.fight.foe[k]>=0){const CpCombatCreature *c=&w.combat.c[w.fight.fci[k]];const float d=hypotf(c->x-p->x,c->y-p->y);if(d<bd){bd=d;best=k;}}
        const CpCombatCreature *c=&w.combat.c[w.fight.fci[best]];
        const int target=w.fight.foe[best];
        const float gap=bd-cp_combat_body_radius(&p->prof)-cp_combat_body_radius(&c->prof);
        if(gap<=3.f){
            at.target=w.active+1;at.hx=(int16_t)((c->x-p->x)/bd*30000.f);at.hz=(int16_t)((c->y-p->y)/bd*30000.f);
            assert(cp_stage_order(&w,&at)==0&&w.active==target);
            PASS("an attack held towards a foe within 30 degrees in the strike band retargets the lock");
        }else printf("  (soft retarget not exercised: nearest foe at %.1f m)\n",gap);
    }
    /* a locked foe dies: the lock goes to a foe that is still fighting, the fight goes on, one kill each */
    int kills=0,handovers=0;
    for(int t=0;t<2000&&w.active>=0;t++){
        const int before=w.active;
        attack(&w,w.active+1);
        if(w.active>=0&&w.active!=before&&w.wild[before].dead)handovers++;
        if(w.active>=0)assert(w.combat.c[1].alive&&w.fight.foe[0]==w.active&&cp_stage_fighter_id(&w,1)==w.active+1);
    }
    for(int i=0;i<4;i++)kills+=w.wild[i].dead;
    printf("  end: active %d outcome %d tick %d fighting %d hp %.0f\n",w.active,w.outcome,w.combat.tick,fighting(&w),w.combat.c[0].hp);
    assert(w.active<0&&w.outcome==CP_STAGE_VICTORY&&kills>=1);
    assert(ev_count(&w,CP_STAGE_EV_KILL)==kills);
    printf("  kills %d, handovers %d, left events %d\n",kills,handovers,ev_count(&w,CP_STAGE_EV_FOE_LEFT));
    PASS("the lock hands over when the locked foe dies; every kill is booked once");
}

/* 4. rout: the leader goes, the healthy foes fight on and the hurt ones break */
static void rout(void){
    FOE=GARFIO;
    mk(&w,4,1,1,100000,7);
    for(int i=0;i<4;i++)w.wild[i].x=w.wild[i].home_x=3.f+(float)i*1.2f,w.wild[i].z=w.wild[i].home_z=(i%2)?2.f:-2.f;
    {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};assert(cp_stage_debug(&w,&d)==0);}
    attack(&w,1);
    for(int t=0;t<12;t++)attack(&w,w.active+1);
    assert(fighting(&w)==4);
    /* wound wild 3 and 4 to half, keep 2 healthy, then kill the leader (wild 1) */
    for(int i=2;i<4;i++){CpStageDebug d={CP_STAGE_DBG_HEAL,i+1,0,w.wild[i].profile.hp*.5f,-1,0};cp_stage_debug(&w,&d);}
    {CpStageDebug d={CP_STAGE_DBG_HEAL,1,0,1.f,-1,0};cp_stage_debug(&w,&d);}
    for(int t=0;t<2&&w.active>=0;t++)stepw(&w,NULL);
    for(int t=0;t<60&&w.fight.used&&!w.fight.routed;t++)attack(&w,w.active+1);
    assert(w.fight.routed||w.active<0);
    int left=0;for(int i=0;i<4;i++)left+=(w.fight.gone>>i&1u);
    printf("  routed=%d gone=%d left_events=%d\n",w.fight.routed,left,ev_count(&w,CP_STAGE_EV_FOE_LEFT));
    assert(ev_count(&w,CP_STAGE_EV_FOE_LEFT)>=1);
    PASS("losing the leader breaks the hurt foes; the rest fight on");
    int safety=0;while(w.active>=0&&safety++<3000)attack(&w,w.active+1);
    assert(w.active<0&&w.outcome==CP_STAGE_VICTORY);
    PASS("the fight ends in a victory");
}

/* 5. one foe with multi on is the old fight: the positions and hp of every tick agree with multi off (only the hash may differ) */
static void one_foe(void){
    FOE=ESPINODO;
    for(uint32_t seed=1;seed<=6;seed++){
        mk(&w,1,0,0,300,seed);mk(&w2,1,1,0,300,seed);
        int steps=0;
        for(int t=0;t<900;t++,steps++){
            if(w.active>=0||t<3){CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=1;in.move=CB_BITE;cp_stage_step(&w,&in);cp_stage_step(&w2,&in);}
            else{cp_stage_step(&w,NULL);cp_stage_step(&w2,NULL);}
            assert(w.active==w2.active&&memcmp(&w.player.x,&w2.player.x,sizeof(float)*9)==0&&memcmp(&w.wild[0].x,&w2.wild[0].x,sizeof(float)*9)==0);
            if(w.active<0&&t>200)break;
        }
        assert(steps>50);
    }
    PASS("one foe with multi on is trace-identical to multi off (positions, hp, speeds)");
    /* with a friend that joins */
    for(uint32_t seed=1;seed<=4;seed++){
        CpStageWorld *a=&w,*b=&w2;
        for(int m=0;m<2;m++){
            CpStageSetup su;cp_stage_setup_default(&su,seed);
            su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=2;su.multi=m;su.player.hp=400;
            su.wild[0]=(CpStageSpawn){.x=7,.z=0,.home_x=7,.home_z=0,.species=ESPINODO,.bot=-1,.profile=CP_STAGE_SPECIES[ESPINODO].profile};
            su.wild[1]=(CpStageSpawn){.x=-4,.z=3,.home_x=-4,.home_z=3,.species=ESPINODO,.bot=-1,.profile=CP_STAGE_SPECIES[ESPINODO].profile};
            assert(cp_stage_reset(m?b:a,&su)==0);
            (m?b:a)->grace_until=1;
            assert(cp_stage_pack_add(m?b:a,1)==0);
        }
        for(int t=0;t<700;t++){
            CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=1;in.move=CB_BITE;
            const CpStageInput *p=(a->active>=0||t<3)?&in:NULL;
            cp_stage_step(a,p);cp_stage_step(b,p);
            assert(a->active==b->active&&memcmp(&a->player.x,&b->player.x,sizeof(float)*9)==0&&memcmp(&a->wild[0].x,&b->wild[0].x,sizeof(float)*9)==0&&memcmp(&a->wild[1].x,&b->wild[1].x,sizeof(float)*9)==0);
            if(a->active<0&&t>200)break;
        }
    }
    PASS("with a companion too");
}

/* 6. companions: the foes and friends together fill 8 slots; a friend that leaves frees its slot for the next joiner */
static void friends(void){
    CpStageSetup su;cp_stage_setup_default(&su,42);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=7;su.multi=1;su.player.hp=100000;
    for(int i=0;i<7;i++){
        const float x=i<4?7.f+i:-5.f-(float)(i-4),z=i<4?(float)(i%2?3:-3):(float)(i-5)*2.5f;
        const int sp=i<4?GARFIO:ESPINODO;
        su.wild[i]=(CpStageSpawn){.x=x,.z=z,.home_x=x,.home_z=z,.species=sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp].profile};
        if(i<4)su.group[i]=1;
    }
    assert(cp_stage_reset(&w,&su)==0);w.grace_until=1;
    for(int i=0;i<4;i++)w.wild[i].hp=w.wild[i].profile.hp=3000;
    for(int i=4;i<7;i++){assert(cp_stage_pack_add(&w,i)>=0);w.wild[i].hp=w.wild[i].profile.hp=3000;}
    attack(&w,1);
    int maxn=0;
    for(int t=0;t<500&&w.active>=0;t++){
        attack(&w,w.active+1);
        if(w.combat.n>maxn)maxn=w.combat.n;
        assert(w.combat.n<=CB_MAX_CREATURES);
        for(int ci=0;ci<w.combat.n&&w.active>=0;ci++)if(w.combat.c[ci].alive){const int id=cp_stage_fighter_id(&w,ci);if(id<0)printf("  unmapped ci %d team %d tick %d n %d active %d foes %d/%d %d/%d %d/%d %d/%d\n",ci,w.combat.c[ci].team,w.combat.tick,w.combat.n,w.active,w.fight.foe[0],w.fight.mode[0],w.fight.foe[1],w.fight.mode[1],w.fight.foe[2],w.fight.mode[2],w.fight.foe[3],w.fight.mode[3]);assert(id>=0);}
    }
    printf("  max combat slots %d\n",maxn);
    assert(maxn>=7);
    PASS("the player, 3 friends and 4 foes share the 8 combat slots");
}

/* 7. snapshot, restore and replay: a 4-foe fight saved every 50th tick gives equal hashes */
static void snap(void){
    FOE=GARFIO;
    mk(&w,5,1,1,100000,99);
    attack(&w,1);
    uint8_t *buf=malloc(cp_stage_snapshot_size());
    for(int t=0;t<300&&w.active>=0;t++){
        attack(&w,w.active+1);
        if(t%50==49){
            assert(cp_stage_snapshot(&w,buf,cp_stage_snapshot_size())>0);
            assert(cp_stage_restore(&w2,buf,cp_stage_snapshot_size(),NULL)==0);
            assert(cp_stage_hash(&w2)==cp_stage_hash(&w));
            CpStageWorld *copy=malloc(sizeof *copy);*copy=w2;
            for(int k=0;k<20&&w.active>=0;k++){
                CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=w.active+1;in.move=CB_BITE;
                cp_stage_step(&w,&in);cp_stage_step(copy,&in);
                assert(w.hash==copy->hash);
            }
            free(copy);
            if(w.active<0)break;
            attack(&w,w.active+1);
        }
    }
    free(buf);
    PASS("snapshot and restore through a 5-foe fight give equal hashes");
    CpStageWorld *a=malloc(sizeof *a),*b=malloc(sizeof *b);
    mk(a,5,1,1,100000,99);mk(b,5,1,1,100000,99);
    for(int t=0;t<400;t++){
        CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=a->active>=0?a->active+1:1;in.move=CB_BITE;
        cp_stage_step(a,&in);cp_stage_step(b,&in);
        assert(a->hash==b->hash);
    }
    free(a);free(b);
    PASS("two runs of the same fight agree on every tick");
}

/* 8. cost per stage tick at 2, 4, 6 and 8 fighters, bots and stage glue included */
static double now_s(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec*1e-9;}
static void cost(void){
    static const int foes[4]={1,2,3,4},friends_[4]={0,1,1,1};
    (void)friends_;
    for(int c=0;c<4;c++){
        const int nfoe=foes[c],nfr=c<2?c==0?0:nfoe+1==2?1:0:0;
        (void)nfr;
        /* fighters = 1 + foes + friends: 2 = 1v1, 4 = 1+2+1, 6 = 1+3+2, 8 = 1+4+3 */
        const int fr=c==0?0:c==1?1:c==2?2:3;
        double total=0;long ticks=0;double worst=0;static double dts[20000];
        for(uint32_t seed=1;seed<=12;seed++){
            CpStageSetup su;cp_stage_setup_default(&su,seed);
            su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=nfoe+fr;su.multi=1;su.player.hp=100000;
            for(int i=0;i<su.n;i++){
                const int foe=i<nfoe;
                const float a=.7f*(float)i,r=foe?6.f+.8f*(float)i:4.f+(float)(i-nfoe),px=(foe?1.f:-1.f)*r*cosf(a),pz=r*sinf(a);
                {const int sp=foe?GARFIO:ESPINODO;   /* a friend of the foes' own species would not help (A108) */
                su.wild[i]=(CpStageSpawn){.x=px,.z=pz,.home_x=px,.home_z=pz,.species=sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp].profile};}
                if(foe)su.group[i]=1;
            }
            assert(cp_stage_reset(&w,&su)==0);w.grace_until=1;
            for(int i=nfoe;i<su.n;i++){assert(cp_stage_pack_add(&w,i)>=0);w.wild[i].profile.hp=w.wild[i].hp=100000;}
            {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_JOIN_NOW,0,0,0};assert(cp_stage_debug(&w,&d)==0);}
            for(int i=0;i<nfoe;i++)w.wild[i].profile.hp=w.wild[i].hp=100000;   /* nobody dies: the cost is measured with everyone attacking */
            attack(&w,1);
            for(int t=0;t<400;t++){
                CpStageInput in={0};in.verb=CP_STAGE_ATTACK;in.target=w.active>=0?w.active+1:1;in.move=CB_BITE;
                const double t0=now_s();
                cp_stage_step(&w,&in);
                const double dt=now_s()-t0;
                if(w.active<0)break;
                if(w.combat.tick<60)continue;   /* the full roster is in */
                if(w.combat.n<1+nfoe+fr)printf("  cost setup: n %d want %d foes %d friends %d tick %d\n",w.combat.n,1+nfoe+fr,fighting(&w),fr,w.combat.tick);
                assert(w.combat.n>=1+nfoe+fr);
                if(ticks<20000)dts[ticks]=dt;
                total+=dt;ticks++;if(dt>worst)worst=dt;
            }
        }
        const long nn=ticks<20000?ticks:20000;
        for(long a=1;a<nn;a++){const double v=dts[a];long b=a-1;while(b>=0&&dts[b]>v){dts[b+1]=dts[b];b--;}dts[b+1]=v;}
        printf("  COST fighters=%d: mean %.2f us per stage tick, p95 %.1f us, worst %.1f us (%ld ticks)\n",1+nfoe+fr,ticks?total/(double)ticks*1e6:0.0,nn?dts[nn*95/100]*1e6:0.0,worst*1e6,ticks);
        if(c==3)assert(ticks>1000&&total/(double)ticks<50e-6);
    }
    PASS("the stage tick with 8 fighters stays under 50 us mean");
}

int main(int argc,char **argv){
    setvbuf(stdout,NULL,_IONBF,0);
    roster();nest_cap();tokens();lock();rout();one_foe();friends();snap();
    if(argc<2||strcmp(argv[1],"--nocost"))cost();
    printf("test_multifight: all passed\n");
    return 0;
}
