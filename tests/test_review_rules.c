/* review-rules (owner 2026-12-22, "Fix em all"): the prologue rules changed after the hostile playability review, one section per fix, and the review's own hostile
 * reproductions with a bound on each. Every number tested here is a STARTING VALUE (world.h, stage_nest.c). Run by `make test` (review-rules-test).
 * The world is the first loop's shape on flat ground: home at the origin with three siblings, the herd of four at (40,45), the raider mound at (75,0). AI on. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static CpStageWorld w,w2;
static CpStageSetup su;
#define PASS(...) do{printf("PASS review-rules: ");printf(__VA_ARGS__);printf("\n");}while(0)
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
static CpStageNest *herd(void){return &w.nests.nest[HERD];}
static CpStageNest *mound(void){return &w.nests.nest[MOUND];}
static float me_to(float x,float z){return hypotf(w.player.x-x,w.player.z-z);}
static void idle(int n){for(int i=0;i<n;i++)cp_stage_step(&w,NULL);}
static int events(int type,int move){
    int n=0;
    for(uint32_t k=0;k<w.ev_total&&k<CP_STAGE_MAX_EVENTS;k++){const CpStageEvent *e=&w.events[(w.ev_total-1-k)%CP_STAGE_MAX_EVENTS];n+=e->type==type&&e->move==move;}
    return n;
}
/* ---- A263.2: the opening is a chase ---- */
/* The player starts after `wait` ticks and runs at the scout, or bites it with one order when `click`. Returns the tick the egg falls, or -1 when it is in the mound. */
static int chase(uint32_t seed,int wait,int click){
    world(seed);const CpStageCreature *s=&w.wild[SC0];
    for(int t=0;t<900;t++){
        if(mound()->food_left)return t;
        if(mound()->raid_kind!=CP_RAID_RETURN)return -1;
        CpStageInput a={0};
        if(t>=wait){
            if(w.active>=0){if(t%6==0)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=w.active+1,.move=CB_BITE};}
            else if(click){if(t==wait)a=(CpStageInput){.verb=CP_STAGE_ATTACK,.target=SC0+1,.move=CB_BITE};}
            else{const float dx=s->x-w.player.x,dz=s->z-w.player.z,d=hypotf(dx,dz);a=(CpStageInput){.verb=CP_STAGE_HEADING,.hx=(int)(dx/d*32767),.hz=(int)(dz/d*32767)};}
        }
        cp_stage_step(&w,&a);
        if(w.active>=0&&t<wait+3&&me_to(s->x,s->z)>CP_RAID_GRAB_M+1.f)assert(!"the scout turned to fight from afar");
    }
    return -1;
}
static void r1_opening(void){
    int worst=0;
    static const uint32_t bots[3]={1,7,42};                                         /* the seeds of the chase bots (opening_chase_test.gd, which asks the same in the valley) */
    float off=0;
    for(int k=0;k<3;k++){
        world(bots[k]);const CpStageCreature *s=&w.wild[SC0];const CpStageCreature *me=&w.player;
        const float dx=s->x-me->x,dz=s->z-me->z,a=fabsf(atan2f(me->fx*dz-me->fz*dx,me->fx*dx+me->fz*dz))*57.29578f;
        assert(!w.tick&&fabsf(hypotf(me->fx,me->fz)-1.f)<1e-4f&&a<1.f);             /* the player looks at the thief at tick 0; 1 degree: what an eye cannot see in the cut from the film */
        if(a>off)off=a;
    }
    printf("A263.2: at tick 0 the player looks at the thief, at most %.3f degrees off (seeds 1, 7, 42)\n",(double)off);
    for(uint32_t seed=1;seed<=50;seed++){
        world(seed);
        const CpStageCreature *s=&w.wild[SC0];const float d0=hypotf(s->x,s->z);
        assert(fabsf(d0-CP_RAID_OPEN_M)<.1f&&s->fx*s->x+s->fz*s->z>.98f*d0);     /* in sight, its back to the nest */
        assert(mound()->raid_kind==CP_RAID_RETURN&&mound()->eggs_held==1&&w.parts.eggs==2&&cp_stage_raid_carries(&w,SC0)&&mound()->raid_t==CP_RAID_OPEN_T);
        idle(10);assert(hypotf(s->x,s->z)>d0+1.f);                              /* and it runs from the first second */
        float top=0;int t=10;
        for(;t<600&&mound()->raid_kind==CP_RAID_RETURN;t++){idle(1);if(s->speed>top)top=s->speed;}
        assert(mound()->raid_kind==CP_RAID_DONE&&mound()->eggs_held==1&&w.parts.eggs==2);   /* nobody follows: the egg is in the mound */
        assert(top>2.4f&&top<2.9f);                                             /* slower than the scout without an egg (2.92) and half the player's run (5.36) */
        assert(!events(CP_STAGE_EV_RAID,0)&&!events(CP_STAGE_EV_RAID,1));       /* the theft is told by the cinematic, not by an event of play */
        if((int)w.tick>worst)worst=(int)w.tick;
    }
    assert(worst<400);
    /* one order at the hatch runs it down; an order is not a fight at 14 m; who waits long enough loses it */
    int slow=0;
    for(uint32_t seed=1;seed<=20;seed++){
        const int one=chase(seed,5,1);assert(one>30&&one<150);
        assert(chase(seed,250,0)<0);
        for(int wait=0;wait<250;wait+=10)if(chase(seed,wait,1)>=0&&wait>slow)slow=wait;
    }
    printf("A263.2: left alone the egg is in the mound at tick %d; the last start that still catches it, on flat ground: %.0f s\n",worst,slow/10.);
    assert(slow>=60&&slow<200);
    /* the later raids keep their clock */
    world(3);while(w.tick<CP_RAID_OPEN_T+1u)idle(1);assert(mound()->raid_kind==CP_RAID_GRAZER);
    /* a mound at the player's door, one with no scout keeps the old clock and every egg */
    world(3);su.nests[MOUND].x=30;assert(!cp_stage_reset(&w,&su)&&mound()->raid_t>=700&&mound()->raid_t<=900&&w.parts.eggs==3&&!mound()->eggs_held);
    world(3);su.wild[SC0].profile.radius_cm=su.wild[SC0+1].profile.radius_cm=48;assert(!cp_stage_reset(&w,&su)&&mound()->raid_t>=700&&w.parts.eggs==3);
    PASS("A263.2 the scout is %.0f m away with the egg and running; caught by one order at the hatch, lost by who waits",(double)CP_RAID_OPEN_M);
}
/* ---- R1b (hostile review 2, run 3): the herd answers however the scout's sortie ends ---- */
static int herd_answers(int limit){          /* ticks until the herd takes notice of a player who stands with it, or -1 */
    for(int t=0;t<limit;t++){
        const CpStageCreature *l=&w.wild[herd()->leader];w.player.x=l->x-4;w.player.z=l->z;
        idle(1);if(herd()->beat>=1)return t;
    }
    return -1;
}
static void r1_ends(void){
    int worst=0;
    static const char *const how[]={"killed on its way in","routed on its way in","befriended","stuck on its way in","stuck with the egg","killed with the egg"};
    for(int c=0;c<6;c++)for(uint32_t seed=1;seed<=10;seed++){
        world(seed);CpStageCreature *s=&w.wild[SC0];
        if(c<4){mound()->raid_kind=CP_RAID_HOME;mound()->eggs_held=0;w.parts.eggs=3;}      /* the way in: no longer how the prologue opens, still a rule of the core */
        idle(3);
        assert(mound()->raid_kind==(c>=4?CP_RAID_RETURN:CP_RAID_HOME));
        if(c==0||c==5){s->hp=0;s->dead=1;}
        if(c==1)cp_stage_raid_quit(&w,SC0);
        if(c==2)w.social.c[SC0].bonded=1;
        const float sx=s->x,sz=s->z;const uint32_t from=w.tick;
        if(c==3||c==4)while(w.tick<from+CP_RAID_SORTIE_T&&mound()->raid_kind!=CP_RAID_DONE){s->x=sx;s->z=sz;idle(1);}
        idle(2);
        if(mound()->raid_kind!=CP_RAID_DONE)printf("scout %s: the raid is still on (kind %d)\n",how[c],mound()->raid_kind);
        assert(mound()->raid_kind==CP_RAID_DONE);
        if(c==5){assert(mound()->food_left==1&&!mound()->eggs_held);mound()->food_left=0;}      /* the egg lies there; the player takes it */
        const int t=herd_answers(200);assert(t>=0);if(t>worst)worst=t;
    }
    PASS("R1b the scout killed, routed, befriended or stuck: the herd answers after %d ticks at most (it was over 2000)",worst);
}
/* ---- R3: a wrong key costs a repeat ---- */
static int key(int move){
    CpStageInput a={.verb=CP_STAGE_BEFRIEND,.target=herd()->singer?herd()->singer:herd()->leader+1,.move=move};
    return cp_stage_order(&w,&a);
}
/* The herd has taken the gift and calls; the player stands 6 m from the leader. */
static void at_call(uint32_t seed){
    world(seed);
    mound()->raid_kind=CP_RAID_DONE;mound()->raid_t=0;herd()->beat=2;
    w.wild[SC0].x=75;w.wild[SC0].z=2;
    const CpStageCreature *l=&w.wild[herd()->leader];w.player.x=l->x-6;w.player.z=l->z;cp_stage_set_walk(&w,1);
    for(int i=0;i<200&&!herd()->call_n;i++)idle(1);
    assert(herd()->call_n>0);
}
static int friends(void){int n=0;for(int i=0;i<4;i++)n+=w.social.c[i].bonded&&!w.wild[i].dead;return n;}
/* Answers every call it hears, one key every `every` ticks, until `want` friends live. Returns the ticks it took, or -1 after `limit`. */
static int sing_on(int want,int every,int limit){
    for(int t=0;t<limit;t++){
        if(friends()>=want)return t;
        const CpStageNest *n=herd();
        if(n->call_n&&n->beat_t>=0&&t%every==0)key(n->call[n->call_i]);
        idle(1);
    }
    return -1;
}
static void r3_missed(void){
    at_call(3);const CpStageNest *n=herd();int call[CP_HERD_NOTES];memcpy(call,n->call,sizeof call);const int notes=n->call_n;
    key(n->call[0]);assert(n->call_i==1);key((n->call[1]+1)%4);
    assert(n->call_n==notes&&n->call_i==0&&!memcmp(call,n->call,sizeof call)&&!n->scatter_t&&n->beat==2);   /* the same phrase, at once */
    assert(events(CP_STAGE_EV_BEAT,7)==1&&events(CP_STAGE_EV_BEAT,4)==2&&events(CP_STAGE_EV_BEAT,5)==0);
    key((call[0]+1)%4);assert(n->misses==1);                                /* a key in the breath before it is not a note */
    /* with nobody answering it calls five times, rests and calls again: for ever, and never runs */
    at_call(3);for(int i=0;i<1000;i++){idle(1);assert(!herd()->scatter_t&&herd()->beat==2);}
    int t=sing_on(1,8,400);assert(t>0);
    /* leaving earshot ends the call, coming back starts it again */
    at_call(4);const float x=w.player.x;w.player.x-=20;idle(3);assert(!herd()->call_n&&!herd()->scatter_t);
    w.player.x=x;idle(CP_HERD_AGAIN_T+2);assert(herd()->call_n);
    /* behind the leader is as good as in front */
    at_call(4);w.player.x+=12;idle(3);assert(herd()->call_n&&!herd()->scatter_t);
    printf("review-rules R3: after 100 s of silence the friend is made %d ticks later\n",t);
    PASS("R3 a missed note repeats the phrase at once, %d times, then a rest of %.0f s; the herd stays",CP_HERD_TRIES,CP_HERD_REST_T/10.);
}
/* ---- R2: one reed on the way, then songs ---- */
static void r2_song(void){
    for(uint32_t seed=1;seed<=50;seed++){
        world(seed);const CpStageNest *n=herd();
        const float d=hypotf(n->food_x-n->x,n->food_z-n->z),to=(n->food_x-n->x)*-n->x+(n->food_z-n->z)*-n->z;
        assert(n->food_left==1&&fabsf(d-CP_HERD_REED_M)<.1f&&to>.99f*d*hypotf(n->x,n->z));     /* on the straight way here */
    }
    int notes=0,t1=0,t2=0;at_call(5);
    CpStageNest *n=herd();const int leader=n->leader;
    n->food_left=0;                                                        /* the only reed is spent */
    for(int t=0;t<2000&&friends()<2;t++){
        if(friends()&&!t1){t1=t;assert(n->beat==3);
            for(int i=0;i<4;i++)assert(!w.social.c[i].bonded||i!=leader);
            w.player.x-=9;                                                 /* the player steps away: the next one comes over */
            for(int j=0;j<w.setup.n;j++)if(cp_stage_family(&w,j)&&cp_stage_pack_slot(&w,j)>=0){cp_stage_pack_remove(&w,j);break;}
            for(int i=0;i<4;i++)if(w.social.c[i].bonded&&cp_stage_pack_slot(&w,i)<0)assert(cp_stage_pack_add(&w,i)>=0);
        }
        if(n->call_n&&n->beat_t>=0&&t%10==0){
            if(t1){assert(n->singer&&n->singer-1!=leader);const CpStageCreature *s=&w.wild[n->singer-1];assert(me_to(s->x,s->z)<=15.f&&(w.player.x-s->x)*s->fx+(w.player.z-s->z)*s->fz>0);}
            key(n->call[n->call_i]);notes++;
        }
        idle(1);t2=t;
    }
    assert(friends()==2&&notes==3+4+4+5);
    printf("review-rules R2: 16 notes, one a second: first friend after %d ticks, the second %d later (it walks over and calls by itself)\n",t1,t2-t1);
    PASS("R2 one reed on the way to the herd; each friend asks for two phrases; the second friend comes and sings for itself");
}
/* ---- A263.3: the first friend joins at once, the first time only ---- */
static void a263_first_friend(void){
    for(uint32_t seed=1;seed<=20;seed++){
        at_call(seed);const int leader=herd()->leader;int far=-1,f1=-1;
        assert(cp_stage_pack_count(&w)==3);
        for(int t=0;t<400&&!friends();t++){
            far=-1;for(int j=0;j<w.setup.n;j++)if(cp_stage_family(&w,j)&&(far<0||me_to(w.wild[j].x,w.wild[j].z)>me_to(w.wild[far].x,w.wild[far].z)))far=j;
            if(herd()->call_n&&herd()->beat_t>=0&&t%8==0)key(herd()->call[herd()->call_i]);
            if(!friends())idle(1);
        }
        for(int i=0;i<4;i++)if(w.social.c[i].bonded)f1=i;
        assert(f1>=0&&f1!=leader&&cp_stage_pack_slot(&w,f1)>=0&&cp_stage_pack_count(&w)==3);          /* in the tick of the last note, no key */
        assert(cp_stage_pack_slot(&w,far)<0&&w.wild[far].returning&&!w.social.c[leader].bonded);       /* the farthest sibling goes home by itself; the leader stays */
        assert(events(CP_STAGE_EV_FRIEND_LEFT,CP_PACK_LEFT_DISBAND)==1);
        const int at=(int)w.tick;for(int t=0;t<300&&!herd()->call_n;t++)idle(1);
        assert((int)w.tick-at>=CP_HERD_REST_T&&(int)w.tick-at<=CP_HERD_REST_T+60);                     /* a breath of 5 s, then the second one calls (not the 30 s of a friend that waits outside) */
        for(int t=0;t<900&&friends()<2;t++){
            const CpStageNest *n=herd();if(n->singer){w.player.x=w.wild[n->singer-1].x-2;w.player.z=w.wild[n->singer-1].z;}
            if(n->call_n&&n->beat_t>=0&&t%8==0)key(n->call[n->call_i]);
            idle(1);
        }
        assert(friends()==2&&cp_stage_pack_count(&w)==3);
        for(int i=0;i<4;i++)if(w.social.c[i].bonded&&i!=f1)assert(cp_stage_pack_slot(&w,i)<0);          /* the second waits for room and U, as before */
    }
    /* with room nobody goes home */
    at_call(3);for(int j=0;j<w.setup.n;j++)if(cp_stage_family(&w,j)){cp_stage_pack_remove(&w,j);break;}
    assert(sing_on(1,8,400)>0&&cp_stage_pack_count(&w)==3&&!events(CP_STAGE_EV_FRIEND_LEFT,CP_PACK_LEFT_DISBAND));
    /* two siblings short (dead at the mound first): there is room for the second friend too, and it still waits for U */
    at_call(9);for(int j=0,out=0;j<w.setup.n&&out<2;j++)if(cp_stage_family(&w,j)){cp_stage_pack_remove(&w,j);out++;}
    assert(sing_on(1,8,400)>0&&cp_stage_pack_count(&w)==2);
    int f1=-1,f2=-1;for(int i=0;i<4;i++)if(w.social.c[i].bonded)f1=i;
    for(int t=0;t<1200&&friends()<2;t++){
        const CpStageNest *n=herd();if(n->singer){w.player.x=w.wild[n->singer-1].x-2;w.player.z=w.wild[n->singer-1].z;}
        if(n->call_n&&n->beat_t>=0&&t%8==0)key(n->call[n->call_i]);
        idle(1);
    }
    for(int i=0;i<4;i++)if(w.social.c[i].bonded&&i!=f1)f2=i;
    assert(f2>=0&&cp_stage_pack_count(&w)==2&&cp_stage_pack_slot(&w,f2)<0);
    w.player.x=w.wild[f2].x-2;w.player.z=w.wild[f2].z;
    assert(cp_stage_order(&w,&(CpStageInput){.verb=CP_STAGE_RECRUIT,.target=f2+1})==0&&cp_stage_pack_slot(&w,f2)>=0&&cp_stage_pack_count(&w)==3);
    PASS("A263.3 the first friend is in the pack in the tick of the last note, the farthest sibling goes home; the second one waits for U, with a full pack and with room");
}
/* Hostile reproduction 1: 40 wrong keys during the call. Bound: playing right from then on, the friend is there within 20 s. */
static void h_wrong_keys(void){
    int worst=0;
    for(uint32_t seed=1;seed<=20;seed++){
        at_call(seed);
        for(int i=0;i<40;i++){const CpStageNest *n=herd();key(n->call_n?(n->call[n->call_i]+1)%4:i%4);idle(2);}
        assert(!herd()->scatter_t&&herd()->beat==2&&events(CP_STAGE_EV_BEAT,5)==0);
        const int t=sing_on(1,8,400);assert(t>=0&&t<=200);if(t>worst)worst=t;
    }
    PASS("hostile: 40 wrong keys, then right ones: a friend within %d ticks (bound 200; it was a herd lost for 40 s per key)",worst);
}
/* ---- R4, hostile reproduction 2: attack all four grazers, then try to befriend ---- */
static void fall(int i){
    w.wild[i].hp=0;w.wild[i].dead=1;w.wild[i].speed=0;cp_stage_social_on_kill(&w,i);cp_stage_parts_kill(&w,i);
}
/* The whole ritual from wherever the player is, by orders only: walk up slowly, wait, give, sing. Ticks, or -1. */
static int ritual(int limit){
    const int from=(int)w.tick;cp_stage_set_walk(&w,1);
    while((int)w.tick-from<limit){
        CpStageNest *n=herd();if(friends()>=1)return (int)w.tick-from;
        const int who=n->singer?n->singer-1:n->leader;
        if(w.wild[who].dead||n->scatter_t){idle(1);continue;}
        const float d=me_to(w.wild[who].x,w.wild[who].z);
        if(!(n->food_left&CP_REED_CARRIED)&&(n->food_left&3)&&n->beat<2){
            CpStageInput a={.verb=CP_STAGE_GO,.x=n->food_x,.z=n->food_z};
            if(me_to(n->food_x,n->food_z)<1.5f){a=(CpStageInput){.verb=CP_STAGE_EAT,.target=CP_REED_ID+HERD};}
            cp_stage_order(&w,&a);
        }else if(d>6){CpStageInput a={.verb=CP_STAGE_GO,.x=w.wild[who].x,.z=w.wild[who].z};if(w.tick%10==0)cp_stage_order(&w,&a);}
        else if(n->beat==1&&w.order.verb!=CP_STAGE_GIFT){CpStageInput a={.verb=CP_STAGE_GIFT,.target=who+1};cp_stage_order(&w,&a);}
        else if(n->beat==0){CpStageInput a={.verb=CP_STAGE_WAIT};cp_stage_order(&w,&a);}
        else if(n->call_n&&n->beat_t>=0&&w.tick%8==0)key(n->call[n->call_i]);
        idle(1);
    }
    return -1;
}
static void h_kill_herd(void){
    int back=0,made=0;
    for(uint32_t seed=1;seed<=20;seed++){
        world(seed);mound()->raid_kind=CP_RAID_DONE;mound()->raid_t=0;w.wild[SC0].x=75;w.wild[SC0].z=2;w.player.x=20;w.player.z=25;
        const int dna0=w.social.dna_by_source[CP_DNA_KILL];
        for(int i=0;i<4;i++)fall(i);
        const int paid=w.social.dna_by_source[CP_DNA_KILL]-dna0;assert(paid==4*12);
        int t=0;for(;t<600&&(w.wild[herd()->leader].dead||hypotf(w.wild[herd()->leader].x-40,w.wild[herd()->leader].z-45)>12.f);t++){
            idle(1);
            for(int i=0;i<4;i++)if(t==CP_HERD_ARRIVE_T&&!w.wild[i].dead)assert(me_to(w.wild[i].x,w.wild[i].z)>=20.f);
        }
        assert(t<=400);if(t>back)back=t;
        int alive=0;for(int i=0;i<4;i++)alive+=!w.wild[i].dead;
        assert(alive==3);                                                  /* a leader and the two friends the quest asks for: the missing roles, no more */
        const int m=ritual(900);assert(m>0);if(m>made)made=m;
        for(int i=0;i<4;i++)if(!w.wild[i].dead)fall(i);
        assert(w.social.dna_by_source[CP_DNA_KILL]-dna0==paid);            /* killing them again pays nothing */
    }
    printf("review-rules R4: an emptied herd is back at its nest after at most %d ticks; a friend at most %d ticks later\n",back,made);
    PASS("R4 hostile: four grazers killed: a leader and two grazers are back within 40 s and can be befriended (it was one a day, at dawn)");
}
/* ---- R5, hostile reproduction 3: die three times (and more) at the mound ---- */
static void h_die_at_mound(void){
    world(7);w.debug_flags|=CP_STAGE_FLAG_AI_OFF;mound()->raid_kind=CP_RAID_DONE;mound()->raid_t=0;mound()->eggs_held=0;w.parts.eggs=3;   /* the egg is back */
    const float full=w.player.profile.hp;
    for(int death=1;death<=6;death++){
        w.player.x=74;w.player.z=0;w.player.hp=0;cp_stage_parts_death(&w);
        assert(!w.parts.lost&&w.parts.eggs==(death<2?2:1)&&w.respawn_ticks==20);
        idle(20);
        assert(w.respawn_ticks==0&&w.player.hp==full&&w.player.profile.hp==full&&!w.parts.hatchling&&me_to(0,0)<.1f);
    }
    /* once the mound is broken the old rule is back: an egg is a life and the new body is a hatchling */
    mound()->state=CP_NEST_BROKEN;w.parts.eggs=2;w.player.hp=0;cp_stage_parts_death(&w);
    assert(w.parts.hatchling==1200&&fabsf(w.player.profile.hp-full*.6f)<.01f&&w.parts.eggs==1);
    w.player.hp=0;cp_stage_parts_death(&w);assert(w.parts.lost);
    PASS("R5 hostile: six deaths at the mound: back at the nest 2 s later each time, full adult health, one egg always left");
}
/* ---- Hostile reproduction 4: walk away for five minutes ---- */
static void h_walk_away(void){
    int worst=0;
    for(uint32_t seed=1;seed<=20;seed++){
        world(seed);CpStageInput far={.verb=CP_STAGE_GO,.x=-120,.z=-60};assert(!cp_stage_order(&w,&far));
        idle(3000);
        assert(!w.parts.lost&&w.player.hp>0&&w.parts.eggs>=2&&!w.wild[herd()->leader].dead);
        assert(mound()->raid_kind==CP_RAID_DONE||mound()->raid_kind==CP_RAID_GRAZER);        /* the egg is in the mound: the task card sends the player there */
        mound()->raid_t=0;mound()->raid_kind=CP_RAID_DONE;                                    /* one sortie less, so only the walk and the ritual are timed */
        w.player.x=15;w.player.z=15;
        const int m=ritual(1200);assert(m>0);if(m>worst)worst=m;
    }
    PASS("hostile: five minutes away: nothing is lost, and back near home a friend is made within %d ticks",worst);
}
int main(void){
    r1_opening();r1_ends();r3_missed();r2_song();a263_first_friend();h_wrong_keys();h_kill_herd();h_die_at_mound();h_walk_away();
    puts("review-rules: all passed");
    return 0;
}
