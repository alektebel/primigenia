/* The combat pass (docs/briefs/combat-pass.md, A265), one section per change. Run by `make test` (combat-pass-test).
 * The world is the first loop's shape on flat ground, as in test_review_rules.c. */
#include "cpore/world.h"
#include "cpore/steer.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
static CpStageWorld w;
static CpStageSetup su;
#define PASS(...) do{printf("PASS combat-pass: ");printf(__VA_ARGS__);printf("\n");}while(0)
enum { G0=0, SC0=4, GUARD0=6, BIG=8, HERD=1, MOUND=2 };
static void world(uint32_t seed){
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=9;su.pointer=1;
    for(int i=0;i<4;i++)su.wild[i]=(CpStageSpawn){.x=39+i%2*3,.z=44+i/2*3,.home_x=40,.home_z=45,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
    static const int role[5]={CP_RAIDER_SCOUT,CP_RAIDER_SCOUT,CP_RAIDER_GUARD,CP_RAIDER_GUARD,CP_RAIDER_LEADER};
    for(int j=0;j<5;j++)su.wild[SC0+j]=(CpStageSpawn){.x=73+j,.z=(float)(j%2*4),.home_x=75,.home_z=0,.species=2,.bot=-1,.profile=cp_stage_raider_profile(role[j])};
    su.player.mouth=2;su.player.carnivore=1;su.player.radius_cm=51;
    su.multi=1;su.n_family=3;
    for(int j=0;j<3;j++)su.family[j]=(CpStageSpawn){.x=(float[]){-4,4,0}[j],.z=(float[]){2,2,7}[j]};
    su.n_nests=3;
    su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    su.nests[HERD]=(CpStageNestSpawn){.kind=CP_NEST_GRAZER,.x=40,.z=45,.leader=0,.members=0xF};
    su.nests[MOUND]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=75,.hp=190,.leader=BIG,.members=0x1F0};
    assert(!cp_stage_reset(&w,&su));
}
/* ---- 1 (A265.1): the thief warns 15 ticks, then 10; a guard keeps the foe's 6 ---- */
static int fighter(int j){for(int k=1;k<w.combat.n;k++)if(cp_stage_fighter_id(&w,k)==j+1)return k;return -1;}
static void windups_of(int j,int *seen,int want){
    world(5);
    w.player.x=w.wild[j].x-2;w.player.z=w.wild[j].z;
    int n=0,was=0;
    for(int t=0;t<900&&n<want;t++){
        CpStageInput a={0};
        if(w.active<0)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=j+1,.move=CB_BITE};
        cp_stage_step(&w,&a);
        const int k=fighter(j);if(w.active<0||k<0){was=0;continue;}
        CpCombatCreature *c=&w.combat.c[k];
        w.combat.c[0].hp=w.combat.c[0].prof.hp;c->hp=c->prof.hp;             /* nobody falls: the clock is what is tested */
        if(c->phase==CB_PH_WINDUP&&c->move==CB_BITE&&was!=CB_PH_WINDUP)seen[n++]=c->plen;
        was=c->phase;
    }
    printf("  creature %d: bite wind-ups %d %d %d\n",j,seen[0],seen[1],seen[2]);
    assert(n==want);
}
static void windups(void){
    int s[3]={0},g[3]={0};
    windups_of(SC0,s,3);windups_of(GUARD0,g,3);
    assert(s[0]==15&&s[1]==10&&s[2]==10);
    assert(g[0]==6&&g[1]==6&&g[2]==6);
    const CpCombatProfile sc=cp_stage_raider_profile(CP_RAIDER_SCOUT),gu=cp_stage_raider_profile(CP_RAIDER_GUARD);
    assert(cp_combat_is_scout_profile(&sc)&&!cp_combat_is_scout_profile(&gu)&&!cp_combat_is_scout_profile(&CP_STAGE_SPECIES[2].profile));
    assert(CB_PT_OPEN_K==2.f);                                                /* the bite on an open foe: measured in test_pointer.c opening_hit */
    PASS("the thief's first bite is warned 15 ticks, the later ones 10; a guard keeps 6");
}
/* ---- 2 (A265.2): the pack breaks the mound with the player ---- */
static int mound_events(int by_mate){
    int n=0;
    for(uint32_t k=0;k<w.ev_total&&k<CP_STAGE_MAX_EVENTS;k++){const CpStageEvent *e=&w.events[(w.ev_total-1-k)%CP_STAGE_MAX_EVENTS];n+=e->type==CP_STAGE_EV_NEST&&e->move==0&&(e->by>0)==by_mate;}
    return n;
}
/* ticks from the player's first bite to the fall, with `mates` siblings (the rest dead) and `guards` alive beside it; -1 when it stands after 1500 */
static int breaking(uint32_t seed,int mates,int guards,int *bites,int *fights,int *helped){
    world(seed);
    for(int i=SC0;i<=BIG;i++)if(i!=GUARD0||!guards){w.wild[i].dead=1;w.wild[i].hp=0;}
    w.player.x=71;w.player.z=0;
    for(int i=0,m=0;i<w.setup.n;i++)if(cp_stage_family(&w,i)){
        if(m++<mates){w.wild[i].x=66;w.wild[i].z=(float)(m*2-4);}else{w.wild[i].dead=1;w.wild[i].hp=0;}
    }
    int t0=-1;*fights=*helped=0;
    for(int t=0;t<2500;t++){
        CpStageInput a={0};
        if(w.active>=0){
            w.combat.c[0].hp=w.combat.c[0].prof.hp;                             /* the player lives: the pace is what is tested */
            if(t%6==0)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=w.active+1,.move=CB_BITE};
        }
        else if(w.order.verb==CP_STAGE_CONTINUE&&!w.nests.bite_cd)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=CP_NEST_ID+MOUND,.move=CB_BITE};
        const int before=w.active;
        cp_stage_step(&w,&a);
        *fights+=before<0&&w.active>=0;
        if(w.active>=0)for(int k=0;k<CP_PACK_MAX;k++)*helped|=w.pack.mode[k]==CP_PACK_FIGHT;
        const CpStageNest *n=&w.nests.nest[MOUND];
        if(t0<0&&n->hp<n->hp_max){t0=t;assert(mound_events(0)==1&&mound_events(1)==0);}      /* the player begins it */
        if(n->state==CP_NEST_BROKEN){*bites=mound_events(1);return t-t0;}
    }
    return -1;
}
static void pack_on_mound(void){
    int b,f,h;
    const int alone=breaking(3,0,0,&b,&f,&h);assert(b==0);
    const int three=breaking(3,3,0,&b,&f,&h);
    printf("  the mound falls %d ticks after the first bite alone, %d with three siblings (%d of their bites)\n",alone,three,b);
    assert(alone>=450&&alone<=700&&three>=80&&three<=200&&b>=9);
    const int guarded=breaking(3,3,1,&b,&f,&h);
    printf("  a guard alive: %d ticks, %d fights, %d bites of theirs, a sibling fought it: %d\n",guarded,f,b,h);
    assert(guarded>0&&f>=1&&h&&b>=5);
    /* the same ticks give the same mound, and a world saved in the middle goes on alike */
    static CpStageWorld copy;
    breaking(3,3,1,&b,&f,&h);const uint64_t one=cp_stage_hash(&w);breaking(3,3,1,&b,&f,&h);assert(cp_stage_hash(&w)==one);
    world(3);w.player.x=71;w.player.z=0;for(int i=0;i<w.setup.n;i++)if(cp_stage_family(&w,i)){w.wild[i].x=66;w.wild[i].z=(float)(i%3*2);}
    for(int i=SC0;i<=BIG;i++){w.wild[i].dead=1;w.wild[i].hp=0;}
    CpStageInput bite={.verb=CP_STAGE_ATTACK,.target=CP_NEST_ID+MOUND,.move=CB_BITE};
    cp_stage_step(&w,&bite);for(int t=0;t<30;t++)cp_stage_step(&w,NULL);
    assert(w.nests.nest[MOUND].hp<w.nests.nest[MOUND].hp_max);
    copy=w;
    for(int t=0;t<40;t++)cp_stage_step(&w,NULL);
    const uint64_t end=cp_stage_hash(&w);w=copy;for(int t=0;t<40;t++)cp_stage_step(&w,NULL);assert(cp_stage_hash(&w)==end);
    /* walk away and they come along: nobody bites a mound the player left */
    w.player.x=20;const float left=w.nests.nest[MOUND].hp;for(int t=0;t<80;t++)cp_stage_step(&w,NULL);assert(w.nests.nest[MOUND].hp==left);
    PASS("the pack bites the mound with the player: %d ticks instead of %d; one of them fights the guard",three,alone);
}
/* ---- 4 (A265.4): spines hurt what bites them ---- */
static CpCombatWorld cw;
/* fighter 1 bites fighter 0 until `bites` landed; returns the health it lost to the spines on each */
static int bitten(int thorns,uint16_t hp,int pointer,float *bite,float *prick,int want){
    CpCombatSetup s={0};s.flat=1;s.n=2;s.seed=9;
    for(int i=0;i<2;i++){s.c[i].prof=i?cp_stage_raider_profile(CP_RAIDER_SCOUT):CP_STAGE_SPECIES[0].profile;s.c[i].x=16+i*1.6f;s.c[i].y=20;s.c[i].team=(uint8_t)i;}
    s.c[0].prof.hp=5000;s.c[1].prof.hp=hp;if(thorns)s.c[0].prof.grip_traits|=CB_TRAIT_THORNS;
    cp_combat_reset(&cw,&s);cw.c[0].pt_on=(uint8_t)pointer;
    int n=0;
    for(int t=0;t<3000&&n<want&&cw.c[1].alive;t++){
        cw.c[1].stamina=100;
        cp_combat_attack(&cw,1,0,CB_BITE);
        const float before=cw.c[1].hp;
        cp_combat_step(&cw);
        for(int k=0;k<cw.n_ev;k++)if(cw.ev[k].type==CB_EV_HIT&&cw.ev[k].a==1){
            bite[n]=cw.ev[k].amount;prick[n]=before-cw.c[1].hp;
            int told=0;for(int q=0;q<cw.n_ev;q++)told+=cw.ev[q].type==CB_EV_HIT&&cw.ev[q].a==0&&cw.ev[q].b==1&&cw.ev[q].move==CB_MOVE_THORNS&&(!cw.c[1].alive||fabsf(cw.ev[q].amount-prick[n])<1e-2f);
            assert(told==(thorns?1:0));
            n++;
        }
    }
    return n;
}
static void spines_hurt(void){
    float b[20],p[20];
    for(int pt=0;pt<2;pt++){
        assert(bitten(1,5000,pt,b,p,20)==20);
        for(int i=0;i<20;i++){assert(b[i]>0);assert(fabsf(p[i]-fmaxf(3.f,.3f*b[i]))<1e-2f);}
        printf("  a bite of %.1f costs the biter %.1f\n",b[0],p[0]);
        assert(bitten(0,5000,pt,b,p,20)==20);for(int i=0;i<20;i++)assert(p[i]==0);
    }
    const int n=bitten(1,5,1,b,p,20);assert(n>=1&&n<=2&&!cw.c[1].alive);        /* it can die of it */
    /* the mark: in C exactly the parts that parts.json marks, and no species' own profile */
    static char json[400000];FILE *f=fopen("godot/game/data/parts.json","rb");assert(f);json[fread(json,1,sizeof json-1,f)]=0;fclose(f);
    int parts=0,marked=0;
    for(const char *q=strstr(json,"\"parts\"");q&&(q=strstr(q,"\"id\""));){
        char id[64];assert(sscanf(q,"\"id\" : \"%63[^\"]",id)==1||sscanf(q,"\"id\": \"%63[^\"]",id)==1);
        const char *next=strstr(q+4,"\"id\""),*m=strstr(q,"\"thorns\": true");
        const int is=m&&(!next||m<next);
        char g[256];snprintf(g,sizeof g,"{\"nodes\":[{\"y\":0,\"r\":1}],\"parts\":[{\"type\":\"%s\"}]}",id);
        CpCombatProfile pr={0};assert(!cp_stage_grip_project(g,&pr));
        assert(!!(pr.grip_traits&CP_GRIP_THORNS)==is);
        parts++;marked+=is;q=next;
    }
    assert(parts>30&&marked==1);
    for(int i=0;i<CP_STAGE_SPECIES_COUNT;i++)assert(!(CP_STAGE_SPECIES[i].profile.grip_traits&CP_GRIP_THORNS));
    for(int r=0;r<CP_RAIDER_ROLES;r++)assert(!(cp_stage_raider_profile(r).grip_traits&CP_GRIP_THORNS));
    PASS("the raider that bites the spined body loses 30 %% of its own bite, never under 3, on every bite; %d of %d parts carry the mark",marked,parts);
}
/* the mound broken and spines on: one raider comes, once */
static void spines_fight(void){
    int lo=9999,hi=0,felt=0;
    for(uint32_t seed=1;seed<=30;seed++)for(int dead=0;dead<2;dead++){
        world(seed);
        CpStageNest *n=&w.nests.nest[MOUND];
        w.player.x=4;w.player.z=4;
        n->hp=1;for(int i=SC0;i<=BIG;i++){if(dead){w.wild[i].dead=1;w.wild[i].hp=0;}else n->gone|=1u<<i;}
        n->raid_kind=CP_RAID_DONE;n->raider=0;n->hp=0;n->state=CP_NEST_BROKEN;n->raid_t=0;w.parts.eggs+=n->eggs_held;n->eggs_held=0;
        for(int t=0;t<700;t++){cp_stage_step(&w,NULL);assert(n->raid_kind==CP_RAID_DONE&&w.active<0);}      /* no spines: nobody */
        w.player.profile.grip_traits|=CP_GRIP_THORNS;w.setup.player.grip_traits|=CP_GRIP_THORNS;
        int t=0,first=-1;float lost=0;
        for(;t<1500&&w.active<0;t++)cp_stage_step(&w,NULL);
        assert(w.active>=0&&n->raid_kind==CP_RAID_SPINES&&((uint32_t)n->raider>>w.active&1u));
        if(t<lo)lo=t;
        if(t>hi)hi=t;
        const int foe=w.active;
        for(int q=0;q<900&&w.active>=0;q++){                                     /* the player only stands there */
            const float hp=w.combat.c[0].hp,it=w.combat.c[1].hp;
            cp_stage_step(&w,NULL);
            if(first<0&&w.active>=0)for(int k=0;k<w.combat.n_ev;k++){const CpCombatEvent *ev=&w.combat.ev[k];if(ev->type==CB_EV_HIT&&(ev->a==1||ev->b==1)){first=ev->a==1||ev->move==CB_MOVE_THORNS||w.combat.c[1].stamina_spent>=1.f;lost=it-w.combat.c[1].hp;break;}}
            (void)hp;
        }
        assert(first==1);                                                        /* it bites first: before anybody hurt it (one bite in 60 found nobody) */
        felt+=lost>=3.f;                                                         /* and the bite costs it, but for the few that a sibling in between takes */
        for(int q=0;q<5&&w.active<0;q++)cp_stage_step(&w,NULL);
        assert(w.active>=0||n->raid_kind==CP_RAID_DONE);
        for(int q=0;q<1500;q++)cp_stage_step(&w,NULL);
        assert(n->raid_kind==CP_RAID_DONE&&n->raid_t==-1&&!cp_stage_raid_spines(&w,foe));       /* and never again */
    }
    printf("  it is at the player %.1f to %.1f s after they have spines; its first bite is on the spines in %d of 60\n",lo/10.,hi/10.,felt);
    assert(felt>=48);
    assert(lo>=200&&hi<=400);
    /* it cannot reach them: given up at 60 s */
    world(4);CpStageNest *n=&w.nests.nest[MOUND];
    for(int i=SC0;i<=BIG;i++)n->gone|=1u<<i;
    n->raider=0;n->eggs_held=0;n->state=CP_NEST_BROKEN;n->raid_kind=CP_RAID_DONE;n->raid_t=0;w.player.profile.grip_traits|=CP_GRIP_THORNS;
    int t=0;
    for(;t<700;t++){cp_stage_step(&w,NULL);if(n->raid_kind==CP_RAID_DONE&&t>1)break;for(int i=SC0;i<=BIG;i++)if(cp_stage_raid_spines(&w,i)){w.wild[i].x=60;w.wild[i].z=-60;}}
    assert(t>=598&&t<=602);
    PASS("one raider comes for the spined player and bites first; given up after 60 s when it cannot");
}
/* ---- 6 (A266.4): the pack is back at the nest ---- */
static void pack_back(void){
    int worst=0;
    for(uint32_t seed=1;seed<=20;seed++){
        world(seed);
        w.player.x=74;w.player.z=0;
        int who[CP_PACK_MAX],n=0;
        for(int i=0;i<w.setup.n;i++)if(cp_stage_family(&w,i)){w.wild[i].x=66;w.wild[i].z=(float)(n++*2);}
        for(int t=0;t<5;t++)cp_stage_step(&w,NULL);
        int t=0;const uint32_t eggs=w.parts.eggs;
        for(;t<3000&&!w.respawn_ticks;t++){                                       /* a guard kills them */
            CpStageInput a={0};
            if(w.active<0&&t%5==0)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=GUARD0+1,.move=CB_BITE};
            if(w.active>=0)w.combat.c[0].hp=fminf(w.combat.c[0].hp,3);
            cp_stage_step(&w,&a);
        }
        assert(w.respawn_ticks&&w.parts.eggs+1==eggs+0u*seed);
        n=0;for(int k=0;k<CP_PACK_MAX;k++)if(w.pack.slot[k]>=0&&!w.wild[w.pack.slot[k]].dead)who[n++]=w.pack.slot[k];
        assert(n>=1);
        while(w.respawn_ticks)cp_stage_step(&w,NULL);
        int near=0;
        for(t=0;t<100&&near<n;t++){cp_stage_step(&w,NULL);near=0;for(int q=0;q<n;q++)near+=cp_stage_pack_slot(&w,who[q])>=0&&w.social.c[who[q]].bonded&&hypotf(w.wild[who[q]].x-w.player.x,w.wild[who[q]].z-w.player.z)<=CP_PACK_BAND_MAX;}
        assert(near==n);
        if(t>worst)worst=t;
    }
    PASS("the living pack is beside the hatched player within %.1f s, on 20 seeds",worst/10.);
}
/* ---- A277: a raider that defends the mound gives up 40 m from it, walks home, and fights again when the player is back ---- */
static float from_mound(const CpStageCreature *e){return hypotf(e->x-w.nests.nest[MOUND].x,e->z-w.nests.nest[MOUND].z);}
static void lead_out(int j,float *gave,int *after,int *again){
    world(3);
    for(int i=SC0;i<=BIG;i++)if(i!=j){w.wild[i].dead=1;w.wild[i].hp=0;}                    /* alone, so that it is this one that follows */
    w.player.x=w.wild[j].x-2;w.player.z=w.wild[j].z;w.wild[j].profile.speed=w.player.profile.speed;
    CpStageInput bite={.verb=CP_STAGE_ATTACK,.target=j+1,.move=CB_BITE};
    cp_stage_step(&w,&bite);assert(w.active==j);
    int out=0;*after=0;*again=0;*gave=0;
    for(int t=0;t<600&&!out;t++){                                                          /* a step at a time, so that it keeps up */
        CpStageInput a={.verb=t%4==0?CP_STAGE_GO:CP_STAGE_WAIT,.x=20,.z=0};
        w.combat.c[0].hp=w.combat.c[0].prof.hp;
        cp_stage_step(&w,&a);
        assert(w.wild[j].returning==CP_GAVE_UP||w.active==j);
        if(w.wild[j].returning==CP_GAVE_UP){out=1;*gave=from_mound(&w.wild[j]);}
    }
    assert(out&&from_mound(&w.player)>=CP_NEST_CHASE_M);
    const float at=from_mound(&w.wild[j]);
    for(int t=0;t<60;t++){                                                                 /* the player stays there: nothing is begun, nothing hits */
        cp_stage_step(&w,NULL);
        for(int q=0;q<w.combat.n_ev;q++)*after+=w.combat.ev[q].type==CB_EV_HIT&&w.combat.ev[q].a==1;
        if(w.active==j)assert(w.combat.c[1].move==CB_MOVE_NONE);
        assert(w.wild[j].returning==CP_GAVE_UP);
    }
    assert(from_mound(&w.wild[j])<at-5);
    for(int t=0;t<400&&!*again;t++){                                                       /* and comes back */
        CpStageInput a={.verb=CP_STAGE_GO,.x=w.wild[j].x,.z=w.wild[j].z};
        if(w.active>=0)w.combat.c[0].hp=w.combat.c[0].prof.hp;
        cp_stage_step(&w,t%5?NULL:&a);
        if(from_mound(&w.player)<CP_NEST_CHASE_M)assert(w.wild[j].returning!=CP_GAVE_UP);
        if(w.active>=0)for(int q=0;q<w.combat.n_ev;q++)*again|=w.combat.ev[q].type==CB_EV_HIT&&w.combat.ev[q].a==1;
    }
}
/* All five raiders against a player who steps over the line and back, on 40 seeds: whoever had given up before a tick hurts nobody in it (by world id: the combat slots of the foes
 * change places when the lock moves, so a slot read after the tick may be another raider's). */
static void in_and_out(void){
    int hits=0,crossed=0,landing=0,all=0;
    for(uint32_t seed=1;seed<=40;seed++){
        world(seed);
        w.nests.nest[MOUND].raid_kind=CP_RAID_DONE;w.nests.nest[MOUND].raid_t=1000000;
        w.player.x=68;w.player.z=0;
        for(int t=0;t<3000;t++){
            uint32_t gave=0;int on=0;
            for(int i=SC0;i<=BIG;i++)if(w.wild[i].returning==CP_GAVE_UP){gave|=1u<<i;}
            for(int i=SC0;i<=BIG;i++)on+=fighter(i)>0&&!(gave>>i&1u);
            const int out=(t/((int)seed%7*10+60))%2;                                       /* out of the line, and in again, at another beat on every seed */
            CpStageInput a={.verb=CP_STAGE_GO,.x=out?24:w.active<0?72:37+(float)(seed%5)*4,.z=(float)(seed%3)*4};
            if(w.active>=0&&!out&&t%9==0)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=w.active+1,.move=CB_BITE};
            w.player.hp=w.player.profile.hp;if(w.active>=0)w.combat.c[0].hp=w.combat.c[0].prof.hp;
            const uint32_t seen=w.ev_total;
            cp_stage_step(&w,t%3?NULL:&a);
            for(uint32_t e=seen;e<w.ev_total;e++){
                const CpStageEvent *ev=&w.events[e%CP_STAGE_MAX_EVENTS];
                if(ev->type!=CP_STAGE_EV_HIT||ev->by<=SC0||ev->by>BIG+1)continue;
                all++;hits+=gave>>(ev->by-1)&1u;
                landing+=!(gave>>(ev->by-1)&1u)&&w.wild[ev->by-1].returning==CP_GAVE_UP;   /* the bite that lands in the very tick it gives up */
            }
            for(int i=SC0;i<=BIG;i++)crossed+=w.wild[i].returning==CP_GAVE_UP&&!(gave>>i&1u);
        }
    }
    printf("  in and out of the line: %d times a raider gave up; hits by one that had given up %d; hits landing in the tick it gives up %d; of %d hits by raiders\n",crossed,hits,landing,all);
    assert(crossed>200&&all>200&&!hits);
}
static void chase_line(void){
    in_and_out();
    float g,b;int ag,ab_,rg,rb;
    lead_out(GUARD0,&g,&ag,&rg);lead_out(BIG,&b,&ab_,&rb);
    printf("  the guard gave up at %.1f m, the leader at %.1f m; hits after it %d and %d\n",g,b,ag,ab_);
    assert(g<CP_NEST_CHASE_M+4&&b<CP_NEST_CHASE_M+4&&!ag&&!ab_&&rg&&rb);
    world(4);                                                                              /* the thief carries the egg home from beyond the line: it never gives up */
    CpStageNest *n=&w.nests.nest[MOUND];
    w.parts.eggs=2;n->raider=1<<SC0;n->raid_kind=CP_RAID_RETURN;n->eggs_held=1;n->raid_t=2400;w.wild[SC0].x=6;w.wild[SC0].z=0;
    int home=0;for(int t=0;t<900&&!home;t++){cp_stage_step(&w,NULL);assert(w.wild[SC0].returning!=CP_GAVE_UP);home=n->raid_kind==CP_RAID_DONE&&n->eggs_held==1;}
    assert(home);
    PASS("a guard and the leader turn back %.0f m from the mound, hit nobody on the way and fight again inside it; the thief brings the egg home",(double)CP_NEST_CHASE_M);
}
int main(void){setvbuf(stdout,NULL,_IONBF,0);windups();chase_line();pack_on_mound();spines_hurt();spines_fight();pack_back();return 0;}
