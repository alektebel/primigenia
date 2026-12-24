/* Loop lab LL-1 (docs/briefs/loop-lab-1.md, plan docs/plans/loop-lab.md): befriending as song. The NOTE input, the phrase, the judging, trust,
 * walk-off, scare, recruit, inertness and save/restore. One section per brief test (LT2..LT8). Run by `make test` (song-test). */
#include "cpore/world.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
static CpStageWorld w,w2;
static CpStageSetup su;
#define PASS(name) printf("PASS song: %s\n",name)
enum { J_P=1, J_G=2, J_M=3 };

/* what the events said, counted as they pass (the ring holds 64) */
static unsigned seen;
static int ev39[8],ev32,ev33_7,last_j,last_lane,last_err,last_start_tick,walk_tick,scare_tick,j_count[4];
static uint32_t phrase_ticks[64];static int n_phrase_ticks;
static void pump(CpStageWorld *x){
    for(;seen<x->ev_total;seen++){
        const CpStageEvent *e=&x->events[seen%CP_STAGE_MAX_EVENTS];
        if(e->type==CP_STAGE_EV_SONG){
            assert(e->move>=0&&e->move<8);ev39[e->move]++;
            if(e->move==0){last_start_tick=(int)e->tick;if(n_phrase_ticks<64)phrase_ticks[n_phrase_ticks++]=e->tick;}
            if(e->move==1){last_j=(int)e->value/16;last_lane=(int)e->value%16;last_err=(int)e->x;j_count[last_j]++;}
            if(e->move==2)walk_tick=(int)e->tick;
            if(e->move==3)scare_tick=(int)e->tick;
        }
        if(e->type==CP_STAGE_EV_FRIEND_JOINED)ev32++;
        if(e->type==CP_STAGE_EV_FRIEND_LEFT&&e->move==CP_PACK_LEFT_DISBAND)ev33_7++;
    }
}
static void clear_counts(void){memset(ev39,0,sizeof ev39);ev32=ev33_7=0;memset(j_count,0,sizeof j_count);n_phrase_ticks=0;walk_tick=scare_tick=-1;}
/* Rondo (species 0) 6 m ahead, the HOME nest, `nfam` siblings (FL7), song calm flag so the timid Rondo stays for a walker */
static void mk(int nfam,uint32_t seed){
    cp_stage_setup_default(&su,seed);su.terrain=CP_STAGE_FLAT;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=6,.z=0,.home_x=6,.home_z=0,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
    su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    su.n_family=nfam;
    for(int i=0;i<nfam;i++)su.family[i]=(CpStageSpawn){.x=-4,.z=(float)(i*3-3)};
    assert(!cp_stage_reset(&w,&su));
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_SONG_CALM|CP_STAGE_FLAG_JOIN_NOW|CP_STAGE_FLAG_NO_FACEOFF,0,0,0};
    assert(!cp_stage_debug(&w,&d));
    seen=w.ev_total;clear_counts();
}
static void step(const CpStageInput *in){cp_stage_step(&w,in);pump(&w);}
static void steps(int n){for(int i=0;i<n;i++)step(NULL);}
static CpStageInput note(int move,int dir){return (CpStageInput){.verb=CP_STAGE_NOTE,.move=move,.dir=dir};}
static void song_on(void){CpStageInput in=note(-1,1);step(&in);}
static void until_phrase(int maxt){for(int t=0;t<maxt&&w.song.phase!=CP_SONG_SING;t++)step(NULL);assert(w.song.phase==CP_SONG_SING&&w.song.n==3);}

/* ---- LT3: judging ---- */
/* start a world, song on, wait for the phrase; press the first note at `err` ms from its target in lane (note lane + lane_add). Returns the judgement (0 = none). */
static int judge_case(int err,int lane_add,int help){
    mk(0,7);song_on();
    if(help){CpStageInput h=note(-2,help);step(&h);}
    until_phrase(40);
    const int at=w.song.at_ms[0],lane=(w.song.lane[0]+lane_add)%3,p=at+err;
    assert(p>=0);
    while((int)w.tick<p/100)step(NULL);
    assert((int)w.tick==p/100);
    last_j=0;j_count[1]=j_count[2]=j_count[3]=0;
    CpStageInput in=note(lane,p%100);step(&in);
    return j_count[J_P]?J_P:j_count[J_G]?J_G:j_count[J_M]?J_M:0;
}
static void lt3(void){
    const int errs[]={0,60,70,71,150,151};const int want[]={J_P,J_P,J_P,J_G,J_G,J_M};
    for(int k=0;k<5;k++){int r=judge_case(errs[k],0,0);if(r!=want[k])fprintf(stderr,"lt3 err=%d got %d want %d\n",errs[k],r,want[k]);assert(r==want[k]);}   /* 151 is in lt3b: the press is stray, the Miss comes from the closing window */
    PASS("LT3 judging: presses late by 0/60/70/71/150 ms give P/P/P/G/G");
}
static void lt3b(void){
    /* early presses are symmetric */
    const int errs[]={-0,-60,-70,-71,-150};const int want[]={J_P,J_P,J_P,J_G,J_G};
    for(int k=0;k<5;k++){int r=judge_case(errs[k],0,0);if(r!=want[k])fprintf(stderr,"lt3 err=%d got %d want %d\n",errs[k],r,want[k]);assert(r==want[k]);}
    /* wrong lane inside the window is a Miss */
    assert(judge_case(0,1,0)==J_M);assert(judge_case(40,2,0)==J_M);
    /* 151 ms: no judgement from the press; the note is missed when its window closes */
    {
        mk(0,7);song_on();until_phrase(40);
        const int at=w.song.at_ms[0],p=at+151;
        while((int)w.tick<p/100)step(NULL);
        CpStageInput in=note(w.song.lane[0],p%100);step(&in);
        assert(j_count[J_P]==0&&j_count[J_G]==0);
        steps(5);
        assert(j_count[J_M]>=1);
    }
    /* a stray press far from every window is ignored: no event, and a later right press is still Perfect */
    {
        mk(0,7);song_on();until_phrase(40);
        CpStageInput in=note(w.song.lane[0],0);step(&in);
        assert(j_count[1]+j_count[2]+j_count[3]==0);
        const int at=w.song.at_ms[0];
        while((int)w.tick<at/100)step(NULL);
        in=note(w.song.lane[0],0);step(&in);assert(j_count[J_P]==1);
    }
    /* the rebuild (tick*100+dir) is exact for every dir 0..99, in the tick of the note and in the one before */
    for(int d=0;d<100;d++){
        mk(0,7);song_on();until_phrase(40);
        const int at=w.song.at_ms[0],lane=w.song.lane[0];
        while((int)w.tick<at/100)step(NULL);
        CpStageInput in=note(lane,d);step(&in);
        assert(j_count[d<=70?J_P:J_G]==1);
        mk(0,7);song_on();until_phrase(40);
        while((int)w.tick<at/100-1)step(NULL);
        in=note(lane,d);step(&in);
        const int e=100-d;   /* the press is at at-100+d: early by 100-d */
        assert(j_count[e<=70?J_P:J_G]==1);
    }
    /* a missing press: the Miss comes when the window closes, 150 ms after the target */
    {
        mk(0,7);song_on();until_phrase(40);
        const int at=w.song.at_ms[0];
        while(j_count[J_M]==0&&(int)w.tick<at/100+30)step(NULL);
        assert(j_count[J_M]==1&&(int)w.tick*100>=at+150);
    }
    /* help: Wide doubles the windows, Rhythm only accepts any lane */
    assert(judge_case(200,0,1)==J_G&&judge_case(130,0,1)==J_P&&judge_case(310,0,1)==J_M);
    assert(judge_case(0,1,2)==J_P);
    PASS("LT3 judging: early presses, wrong lane, stray press, every dir 0..99, the closing Miss, the help windows");
}

/* ---- LT2: the phrase ---- */
static void lt2(void){
    int fav_seen=0;
    for(uint32_t seed=1;seed<=50;seed++){
        for(int n=0;n<4;n++){
            int32_t a[8],b[8];
            cp_stage_song_phrase(seed,1,n,3,1,3,a);cp_stage_song_phrase(seed,1,n,3,1,3,b);
            int fav=0;
            for(int k=0;k<3;k++){assert(a[k]==b[k]&&a[k]>=0&&a[k]<3);if(a[k]==1)fav=1;}
            assert(fav);fav_seen+=fav;
        }
    }
    int32_t x[8],y[8],differ=0;
    for(uint32_t seed=1;seed<=50;seed++){cp_stage_song_phrase(seed,1,0,3,1,3,x);cp_stage_song_phrase(seed+1,1,0,3,1,3,y);if(memcmp(x,y,12))differ=1;}
    assert(differ);
    /* in the world: lanes < voice_n = 3, quarter notes at 0/600/1200 ms, the cycle 5.5-6.5 s */
    mk(0,7);song_on();until_phrase(40);
    assert(w.song.voice_n==3);
    for(int k=0;k<3;k++)assert(w.song.lane[k]>=0&&w.song.lane[k]<3);
    assert(w.song.at_ms[1]-w.song.at_ms[0]==600&&w.song.at_ms[2]-w.song.at_ms[1]==600&&w.song.at_ms[0]-w.song.start_ms==3000);
    assert(ev39[0]==1);
    /* the packed lanes of event 39/0 */
    CpStageEvent e=w.events[(w.ev_total-1)%CP_STAGE_MAX_EVENTS];(void)e;
    /* a perfect player: two phrase starts a cycle apart */
    clear_counts();
    for(int t=0;t<400&&n_phrase_ticks<2;t++){
        CpStageInput in={0};int send=0;
        for(int k=0;k<w.song.n;k++)if(!w.song.judge[k]&&(int)w.tick==w.song.at_ms[k]/100){in=note(w.song.lane[k],w.song.at_ms[k]%100);send=1;}
        step(send?&in:NULL);
    }
    assert(n_phrase_ticks==2);
    const int cycle=(int)(phrase_ticks[1]-phrase_ticks[0]);
    assert(cycle>=55&&cycle<=65);
    printf("  phrase cycle %d ticks (%.1f s)\n",cycle,cycle/10.f);
    PASS("LT2 phrase: deterministic on 50 seeds, lanes < 3, favourite lane present, 600 ms notes, cycle 5.5-6.5 s");
}

/* ---- scripted players ---- */
/* press every pending note at its target + err; stop when `stop()` or after max ticks. Returns ticks run. */
static int pressed_phrase=-1;static int pressed_mask;
static void play_tick(int err,int skip_phrases){
    CpStageInput in={0};int send=0;
    if(pressed_phrase!=w.song.phrase_n){pressed_phrase=w.song.phrase_n;pressed_mask=0;}
    if(w.song.phase!=CP_SONG_IDLE&&w.song.phrase_n>skip_phrases)
        for(int k=0;k<w.song.n;k++){
            const int p=w.song.at_ms[k]+err;
            if(!w.song.judge[k]&&!(pressed_mask&(1<<k))&&(int)w.tick==p/100){in=note(w.song.lane[k],p%100);send=1;pressed_mask|=1<<k;ev39[7]++;}
        }
    step(send?&in:NULL);
}
static int bond_run(int err,int max_ticks){
    pressed_phrase=-1;
    for(int t=0;t<max_ticks&&!w.social.c[0].bonded;t++)play_tick(err,0);
    return w.social.c[0].bonded;
}
static void lt4(void){
    mk(0,7);song_on();assert(w.social.c[0].trust==0);
    assert(bond_run(0,3000));
    const int phr=ev39[0],sent=ev39[7];
    printf("  all-Perfect: bonded after %d phrases, %d notes, trust %d\n",phr,j_count[J_P]+j_count[J_G]+j_count[J_M],w.social.c[0].trust);
    assert(phr==3&&j_count[J_G]==0&&j_count[J_M]==0);
    assert(ev39[1]==sent&&ev39[1]==j_count[J_P]);
    assert(j_count[J_P]==8&&w.social.c[0].trust==64);   /* Perfect +8 (70 % of 12) */
    mk(0,7);song_on();
    assert(bond_run(100,3000));
    printf("  Good-only: bonded after %d phrases, %d notes\n",ev39[0],j_count[J_G]);
    assert(ev39[0]>=4&&ev39[0]<=5&&j_count[J_P]==0&&j_count[J_G]==12&&w.social.c[0].trust==60);   /* Good +5 (40 % of 12) */
    assert(ev39[1]==ev39[7]);
    /* the bond latches, but the Rondo does not join by itself, even with a free slot */
    mk(2,7);song_on();assert(bond_run(0,3000));steps(20);
    assert(cp_stage_pack_slot(&w,0)<0&&cp_stage_pack_count(&w)==2&&ev32==0);
    PASS("LT4 trust: all-Perfect bonds in 3 phrases (+8), Good-only in 4 (+5), event 39/1 = notes pressed + missed, no auto-join");
}

/* ---- LT5: walk-off and scare ---- */
static float rondo_dist(void){return hypotf(w.wild[0].x-w.player.x,w.wild[0].z-w.player.z);}
static void lt5(void){
    mk(0,7);song_on();w.social.c[0].trust=30;w.social.used=1;
    for(int t=0;t<200&&walk_tick<0;t++)step(NULL);
    assert(walk_tick>=0);
    assert(ev39[1]==3&&j_count[J_M]==3&&ev39[2]==1);
    const int tw=walk_tick;
    assert(w.social.c[0].trust==25);
    steps(150);
    assert(rondo_dist()>=15.f);
    printf("  walk-off at tick %d: Rondo %.1f m away after 15 s, trust %d\n",tw,rondo_dist(),w.social.c[0].trust);
    /* no phrase for 200 ticks, even if the Rondo is put back in range every tick */
    const int starts=ev39[0];
    while((int)w.tick<tw+199){w.wild[0].x=4;w.wild[0].z=0;step(NULL);assert(ev39[0]==starts);}
    for(int t=0;t<20&&ev39[0]==starts;t++){w.wild[0].x=4;w.wild[0].z=0;step(NULL);}
    assert(ev39[0]==starts+1&&(int)last_start_tick>=tw+200-1);
    /* a sprint at 8 m: scare, -10, a flee of 25 m */
    mk(0,7);song_on();until_phrase(40);w.wild[0].x=8;w.social.c[0].trust=30;
    cp_stage_set_run(&w,1);assert(w.running==CP_GAIT_SPRINT);
    step(NULL);
    assert(ev39[3]==1&&w.social.c[0].trust==20);
    steps(200);
    assert(rondo_dist()>=25.f);
    printf("  scare: Rondo %.1f m away, trust %d\n",rondo_dist(),w.social.c[0].trust);
    /* a bite */
    mk(0,7);song_on();until_phrase(40);w.social.c[0].trust=30;
    assert(!cp_stage_command(&w,"attack #1 bite"));step(NULL);
    assert(ev39[3]==1&&w.social.c[0].trust==20);
    /* a walker at 5 m changes nothing */
    mk(0,7);song_on();until_phrase(40);w.wild[0].x=5;w.social.c[0].trust=30;
    cp_stage_set_walk(&w,1);
    CpStageInput go={.verb=CP_STAGE_GO,.x=1.5f,.z=0};assert(!cp_stage_order(&w,&go));
    steps(15);
    assert(ev39[3]==0&&ev39[2]==0&&w.social.c[0].trust==30&&w.song.fleeing==0);
    /* standing in the default (run) gait is not running either */
    mk(0,7);song_on();until_phrase(40);w.social.c[0].trust=30;steps(20);
    assert(ev39[3]==0&&w.song.fleeing==0);
    PASS("LT5 walk-off (3 misses, 15 m, -5, 200 ticks) and scare (sprint or bite, 25 m, -10); a walker is ignored");
}

/* ---- LT6: recruit ---- */
static int last_ev(int type,CpStageEvent *out){
    for(unsigned k=0;k<w.ev_total&&k<CP_STAGE_MAX_EVENTS;k++){
        const CpStageEvent *e=&w.events[(w.ev_total-1-k)%CP_STAGE_MAX_EVENTS];
        if(e->type==type){*out=*e;return 1;}
    }
    return 0;
}
static void lt6(void){
    CpStageEvent ev;
    /* a free slot: U joins it with event 32 */
    mk(2,7);song_on();assert(bond_run(0,3000));steps(10);
    CpStageInput u={.verb=CP_STAGE_RECRUIT,.target=1};
    assert(!cp_stage_order(&w,&u));pump(&w);
    assert(ev32==1&&last_ev(CP_STAGE_EV_FRIEND_JOINED,&ev)&&ev.by==1&&cp_stage_pack_slot(&w,0)>=0&&cp_stage_pack_count(&w)==3);
    /* full: refused, send one home, then it joins */
    mk(3,7);song_on();assert(bond_run(0,3000));steps(10);
    assert(cp_stage_pack_count(&w)==3&&cp_stage_pack_slot(&w,0)<0);
    assert(cp_stage_order(&w,&u)==CP_STAGE_ERR_PACK_FULL);
    CpStageInput sib={.verb=CP_STAGE_RECRUIT,.target=4};
    assert(!cp_stage_order(&w,&sib));pump(&w);
    assert(ev33_7==1&&cp_stage_pack_count(&w)==2);
    steps(600);
    assert(hypotf(w.wild[3].x-w.setup.nest_x,w.wild[3].z-w.setup.nest_z)<=11.1f);
    assert(!cp_stage_order(&w,&u));pump(&w);
    assert(ev32==1&&cp_stage_pack_slot(&w,0)>=0&&cp_stage_pack_count(&w)==3);
    PASS("LT6 recruit: a bonded Rondo waits, U joins a free slot (32), is refused when full, send home (33/7, home in 600 ticks), then joins");
}

/* ---- LT6b: own species (A136/A174): kin joins on U alone, a sent-home sibling is recalled ---- */
static void lt6b(void){
    CpStageEvent ev;
    /* four of your kind: the first three fill the pack at hatch, the fourth waits unbonded near the nest */
    mk(4,7);steps(5);
    assert(cp_stage_pack_count(&w)==3&&cp_stage_pack_slot(&w,4)<0&&!w.social.c[4].bonded&&cp_stage_family(&w,4));
    CpStageInput kin={.verb=CP_STAGE_RECRUIT,.target=5};
    /* full: refused, and the kin stays unbonded */
    assert(cp_stage_order(&w,&kin)==CP_STAGE_ERR_PACK_FULL&&!w.social.c[4].bonded);
    /* send a sibling home, then U on the kin joins it with no song */
    CpStageInput sib={.verb=CP_STAGE_RECRUIT,.target=2};
    assert(!cp_stage_order(&w,&sib));steps(2);
    assert(cp_stage_pack_count(&w)==2);
    assert(!cp_stage_order(&w,&kin));pump(&w);
    assert(cp_stage_pack_slot(&w,4)>=0&&w.social.c[4].bonded&&cp_stage_pack_count(&w)==3&&!w.song.used);
    assert(last_ev(CP_STAGE_EV_FRIEND_JOINED,&ev)&&ev.by==5);
    /* the sibling that went home is recalled with U once the pack has room: send the kin home again, then U on the sibling */
    assert(!cp_stage_order(&w,&kin));steps(2);assert(cp_stage_pack_count(&w)==2);
    steps(300);
    assert(!cp_stage_order(&w,&sib));pump(&w);
    assert(cp_stage_pack_slot(&w,1)>=0&&cp_stage_pack_count(&w)==3);
    /* a sibling at the nest but farther than 15 m from the player is recalled by a player standing at the nest */
    mk(3,7);steps(5);
    assert(!cp_stage_order(&w,&sib));steps(2);assert(cp_stage_pack_slot(&w,1)<0);
    w.wild[1].x=w.setup.nest_x-9.f;w.wild[1].z=w.setup.nest_z;
    w.player.x=w.setup.nest_x+9.f;w.player.z=w.setup.nest_z;
    assert(hypotf(w.player.x-w.wild[1].x,w.player.z-w.wild[1].z)>15.f);
    assert(!cp_stage_order(&w,&sib));pump(&w);
    assert(cp_stage_pack_slot(&w,1)>=0);
    /* but a stray sibling far from the nest is out of reach */
    assert(!cp_stage_order(&w,&sib));steps(2);
    w.wild[1].x=w.setup.nest_x-30.f;w.player.x=w.setup.nest_x+9.f;
    assert(cp_stage_order(&w,&sib)==-2);
    PASS("LT6b own species: kin waits unbonded at the nest, U joins it with no song, refused when full; a sent-home sibling is recalled, also across the nest");
}

/* ---- LT7: inert ---- */
static void lt7(void){
    mk(0,7);
    for(int t=0;t<300;t++)step(NULL);
    assert(!w.song.used&&ev39[0]+ev39[1]+ev39[2]+ev39[3]==0);
    const uint64_t h=cp_stage_hash(&w);
    CpStageWorld *c=malloc(sizeof *c);memcpy(c,&w,sizeof w);
    c->song.phase=CP_SONG_SING;c->song.n=2;c->song.misses=2;c->song.start_ms=77;c->song.singer=0;
    assert(cp_stage_hash(c)==h);   /* the song block is folded in only once a note input was accepted */
    free(c);
    /* a plain world without the lab flag: the debug flags make the hash differ, as they always did; song-free worlds stay song-free */
    cp_stage_setup_default(&su,42);su.terrain=CP_STAGE_FLAT;assert(!cp_stage_reset(&w,&su));
    for(int t=0;t<1000;t++)cp_stage_step(&w,NULL);
    assert(!w.song.used);
    /* a rejected lane does not switch it on */
    CpStageInput bad=note(5,0);assert(cp_stage_order(&w,&bad)<0&&!w.song.used);
    PASS("LT7 inert: with no NOTE input the song block is never hashed or touched");
}

/* ---- LT8: save and restore ---- */
static void teleport_both(float x,float z){
    CpStageDebug d={CP_STAGE_DBG_TELEPORT,1,0,x,z,0};
    assert(!cp_stage_debug(&w,&d));assert(!cp_stage_debug(&w2,&d));
}
static void lt8(void){
    mk(3,7);
    uint8_t *snap=malloc(cp_stage_snapshot_size());
    song_on();
    CpStageInput in;int phase=0,done=0,t_send=0;pressed_phrase=-1;
    for(int t=0;t<4000&&!done;t++){
        if(t%50==0){assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);assert(!cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL));assert(w.hash==w2.hash);}
        in=(CpStageInput){0};int send=0;
        if(phase==0&&walk_tick>=0)phase=1;   /* the first phrase went unanswered: walk-off */
        if(phase==1&&(int)w.tick>=walk_tick+210){teleport_both(6.f,0);phase=2;}
        if(phase==2&&w.social.c[0].bonded)phase=3;
        if(phase==2&&w.song.phase!=CP_SONG_IDLE){
            if(pressed_phrase!=w.song.phrase_n){pressed_phrase=w.song.phrase_n;pressed_mask=0;}
            for(int k=0;k<w.song.n;k++)if(!w.song.judge[k]&&!(pressed_mask&(1<<k))&&(int)w.tick==w.song.at_ms[k]/100){in=note(w.song.lane[k],w.song.at_ms[k]%100);send=1;pressed_mask|=1<<k;}
        }
        if(phase==3){CpStageInput u={.verb=CP_STAGE_RECRUIT,.target=1};assert(cp_stage_order(&w,&u)==CP_STAGE_ERR_PACK_FULL);assert(cp_stage_order(&w2,&u)==CP_STAGE_ERR_PACK_FULL);phase=4;}
        if(phase==4){CpStageInput s={.verb=CP_STAGE_RECRUIT,.target=4};assert(!cp_stage_order(&w,&s));assert(!cp_stage_order(&w2,&s));t_send=t;phase=5;}
        if(phase==5&&t>=t_send+600){CpStageInput u={.verb=CP_STAGE_RECRUIT,.target=1};assert(!cp_stage_order(&w,&u));assert(!cp_stage_order(&w2,&u));phase=6;}
        cp_stage_step(&w,send?&in:NULL);cp_stage_step(&w2,send?&in:NULL);pump(&w);
        assert(w.hash==w2.hash);
        if(phase==6&&cp_stage_pack_slot(&w,0)>=0&&cp_stage_pack_slot(&w2,0)>=0)done=1;
    }
    assert(done&&walk_tick>=0&&w.social.c[0].bonded);
    /* snapshots 19 and 20 (and 17, 18) are refused, exact version */
    assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    const uint64_t before=cp_stage_hash(&w2);uint8_t old=snap[8];
    for(int v=17;v<=20;v++){snap[8]=(uint8_t)v;assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==CP_STAGE_SNAP_ERR_FORMAT);}
    snap[8]=old;assert(cp_stage_hash(&w2)==before&&CP_STAGE_SNAPSHOT_VERSION==27);
    free(snap);
    PASS("LT8 save/restore every 50th tick through walk-off, bond, refused recruit, send home and recruit: hashes equal; snapshots 17-20 refused");
}

static void ids(void){
    assert(CP_STAGE_EV_SONG==39&&CP_STAGE_EV_BEAT==36&&CP_STAGE_NOTE==CP_STAGE_RECRUIT+1);
    mk(0,7);
    assert(!cp_stage_command(&w,"song on")&&w.song.on==1);
    assert(!cp_stage_command(&w,"songhelp 2")&&w.song.help==2);
    assert(!cp_stage_command(&w,"note 1 40")&&cp_stage_command(&w,"note 9 40")!=0);
    assert(!cp_stage_command(&w,"songhelp 0")&&!cp_stage_command(&w,"song off")&&w.song.on==0);
    char *json=malloc(1<<17);
    assert(cp_stage_observe_v(&w,json,1<<17,2)>0&&strstr(json,"\"song\":{"));
    free(json);
    PASS("ids: event 39, NOTE after RECRUIT, text commands, the observation song block");
}

/* ---- LT9: the open world (owner 2026-11-30): a song duel anywhere, species motifs, dance and show-off lanes ---- */
/* species `sp` at `dist` m east of the player, no SONG_CALM flag (the open world), no fights; the home nest stays so U works */
static void mk_open(int sp,float dist,uint32_t seed){
    cp_stage_setup_default(&su,seed);su.terrain=CP_STAGE_FLAT;su.n=1;
    su.wild[0]=(CpStageSpawn){.x=dist,.z=0,.home_x=dist,.home_z=0,.species=sp,.bot=-1,.profile=CP_STAGE_SPECIES[sp].profile};
    su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};
    assert(!cp_stage_reset(&w,&su));
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_NO_FACEOFF|CP_STAGE_FLAG_JOIN_NOW,0,0,0};
    assert(!cp_stage_debug(&w,&d));
    seen=w.ev_total;clear_counts();
}
static float gap(void){return hypotf(w.wild[0].x-w.player.x,w.wild[0].z-w.player.z);}
static float facing(void){const float dx=w.player.x-w.wild[0].x,dz=w.player.z-w.wild[0].z,d=hypotf(dx,dz);return d>0?(w.wild[0].fx*dx+w.wild[0].fz*dz)/d:1;}
/* answer every note of the phrase on its time: the perfect player (a dance or show-off lane is pressed on its own key) */
static void perfect_tick(void){
    CpStageInput in={0};int send=0;
    for(int k=0;k<w.song.n;k++)if(!w.song.judge[k]&&(int)w.tick==w.song.at_ms[k]/100){in=note(w.song.lane[k],w.song.at_ms[k]%100);send=1;}
    step(send?&in:NULL);
}
static void lt9(void){
    /* the motifs: a pure function of (seed, species): species 0..4 sing, 5..7 have no song; the favourite lane, the gems, the lengths */
    int32_t a[8],b[8];int differ_seed=0,differ_sp=0;
    for(uint32_t seed=1;seed<=60;seed++){
        for(int sp=0;sp<8;sp++){
            const int n=cp_stage_song_motif(seed,sp,3,a);
            int beat,notes,fav,gem,all;const int has=cp_stage_song_voice(sp,&beat,&notes,&fav,&gem,&all);
            assert(has==(sp<=4)&&(n>0)==has);
            if(!has)continue;
            assert(n==notes&&n==cp_stage_song_motif(seed,sp,3,b)&&!memcmp(a,b,sizeof(int32_t)*(size_t)n));
            int favs=0,gems=0;
            for(int k=0;k<n;k++){assert(a[k]>=0&&a[k]<CP_SONG_LANES);if(a[k]==fav)favs++;if(a[k]>=3){gems++;assert(a[k]==gem);}else assert(!all);}
            if(all)assert(gems==n);else{assert(favs>=1);assert(gems==(gem?1:0));}
            cp_stage_song_motif(seed+1,sp,3,b);if(memcmp(a,b,sizeof(int32_t)*(size_t)n))differ_seed=1;
            if(sp==0||sp==4){int32_t c[8];cp_stage_song_motif(seed,sp==0?4:0,3,c);if(sp==0&&memcmp(a,c,12))differ_sp=1;}
        }
    }
    assert(differ_seed&&differ_sp);
    {int beat,notes,fav,gem,all;assert(cp_stage_song_voice(0,&beat,&notes,&fav,&gem,&all)&&beat==600&&notes==3);assert(cp_stage_song_voice(1,&beat,&notes,&fav,&gem,&all)&&beat==400&&notes==4&&gem==CP_SONG_LANE_DANCE);assert(!cp_stage_song_voice(5,NULL,NULL,NULL,NULL,NULL));}
    PASS("LT9a motifs: a hash of (seed, species), favourite lane kept, one dance gem (Zanco) or show-off gem (Espinodo), star gems only (Garfio), no song for species 5-7");

    /* control: with no song a Zanco 10 m away runs from you (timid inside half its sight) */
    mk_open(1,10.f,7);
    steps(60);assert(gap()>11.f);
    /* the duel: it stops, turns to you and does not drift away while you sing, 600 ticks, the phrase of its own beat */
    mk_open(1,10.f,7);song_on();
    float worst=0,facing_min=1;int started=0;
    for(int t=0;t<600;t++){
        perfect_tick();
        if(gap()>worst)worst=gap();
        if(t>5&&facing()<facing_min)facing_min=facing();
        if(w.song.phase==CP_SONG_SING&&!started){started=1;assert(w.song.n==4&&w.song.at_ms[1]-w.song.at_ms[0]==400&&w.song.singer==0);}
    }
    assert(started&&worst<=10.2f&&facing_min>.9f&&w.song.perfects>=4);
    assert(ev39[0]>=2&&j_count[J_P]>=4&&!w.social.c[0].bonded==!(w.social.c[0].trust>=60));
    PASS("LT9b engaged: a Zanco that runs from a walker stops, faces you and stays within 10 m for 600 ticks of singing; its phrase is 4 notes at 400 ms");

    /* drawn in: a Rondo 15 m away walks to the ring, then phrases */
    mk_open(0,15.f,7);song_on();
    steps(45);
    assert(gap()<=CP_SONG_RING_M+.6f&&gap()>2.f&&facing()>.9f&&w.song.singer==0);
    assert(w.song.phrase_n>0);
    /* released: you go 30 m away and it is free again (the singer is cleared); a hostile or songless creature is never engaged */
    w.player.x=-30.f;steps(5);assert(w.song.singer==-1);
    mk_open(5,8.f,7);song_on();steps(100);assert(w.song.singer==-1&&w.song.phrase_n==0);
    PASS("LT9c ring and release: a farther creature walks in to the ring, you leave and it is released, a species with no song is not engaged (old beat UI)");

    /* the dance gem pays the species' liking for dance (Zanco 12: Perfect +8), the star gem the liking for show-off (Espinodo 12) */
    mk_open(1,6.f,7);song_on();
    int gem_seen=0,dance_gain=0;
    for(int t=0;t<400&&!gem_seen;t++){
        const int before=w.social.c[0].trust,tk=(int)w.tick;
        int k_gem=-1;for(int k=0;k<w.song.n;k++)if(w.song.lane[k]==CP_SONG_LANE_DANCE&&!w.song.judge[k]&&tk==w.song.at_ms[k]/100)k_gem=k;
        perfect_tick();
        if(k_gem>=0){gem_seen=1;dance_gain=w.social.c[0].trust-before;assert(w.song.judge[k_gem]==CP_SONG_J_PERFECT);}
    }
    assert(gem_seen&&dance_gain==8);
    mk_open(2,6.f,7);song_on();
    gem_seen=0;int pose_gain=0;
    for(int t=0;t<400&&!gem_seen;t++){
        const int before=w.social.c[0].trust,tk=(int)w.tick;
        int k_gem=-1;for(int k=0;k<w.song.n;k++)if(w.song.lane[k]==CP_SONG_LANE_POSE&&!w.song.judge[k]&&tk==w.song.at_ms[k]/100)k_gem=k;
        perfect_tick();
        if(k_gem>=0){gem_seen=1;pose_gain=w.social.c[0].trust-before;}
    }
    assert(gem_seen&&pose_gain==8);
    PASS("LT9d body lanes: the dance gem (lane 3) and the show-off gem (lane 4) are judged like a note and pay the species' liking for dance / show-off");

    /* a grazer-nest member is not engaged: its bond is the nest's three beats (first-loop), so the song never takes it and the nest ritual keeps its 1-4 UI */
    cp_stage_setup_default(&su,7);su.terrain=CP_STAGE_FLAT;su.n=3;
    for(int k=0;k<3;k++)su.wild[k]=(CpStageSpawn){.x=6.f+(float)k,.z=(float)k,.home_x=6.f+(float)k,.home_z=(float)k,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
    su.n_nests=2;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.leader=-1};su.nests[1]=(CpStageNestSpawn){.kind=CP_NEST_GRAZER,.x=8,.z=0,.leader=0,.members=7};
    assert(!cp_stage_reset(&w,&su));seen=w.ev_total;clear_counts();
    song_on();steps(120);
    assert(w.song.singer==-1&&w.song.phrase_n==0);
    PASS("LT9f nest members: a Rondo of a grazer nest is not engaged by song (the nest's beats bond it)");

    /* a bond in the open world waits for U (no auto-join), and a replay agrees: two worlds fed the same inputs, one restored from a snapshot mid-duel */
    mk_open(1,6.f,11);song_on();
    uint8_t *snap=malloc(cp_stage_snapshot_size());
    for(int t=0;t<120;t++)perfect_tick();
    assert(cp_stage_snapshot(&w,snap,cp_stage_snapshot_size())>0);
    assert(cp_stage_restore(&w2,snap,cp_stage_snapshot_size(),NULL)==0);
    assert(cp_stage_hash(&w)==cp_stage_hash(&w2));
    for(int t=0;t<400;t++){
        CpStageInput in={0};int send=0;
        for(int k=0;k<w.song.n;k++)if(!w.song.judge[k]&&(int)w.tick==w.song.at_ms[k]/100){in=note(w.song.lane[k],w.song.at_ms[k]%100);send=1;}
        cp_stage_step(&w,send?&in:NULL);cp_stage_step(&w2,send?&in:NULL);
        assert(w.hash==w2.hash);
    }
    assert(w.social.c[0].bonded&&cp_stage_pack_slot(&w,0)<0);
    free(snap);
    PASS("LT9e replay: a duel restored from a snapshot stays bit-identical; the bond waits for U");
}

/* ---- LT10: a named singer ("social any creature", owner 2026-12-22): "song on" with a target sings to that creature, not to the nearest; without one, the nearest ---- */
static void lt10(void){
    for(int named=0;named<2;named++){
        cp_stage_setup_default(&su,11);su.terrain=CP_STAGE_FLAT;su.n=2;
        for(int i=0;i<2;i++)su.wild[i]=(CpStageSpawn){.x=6+3*i,.z=0,.home_x=6+3*i,.home_z=0,.species=0,.bot=-1,.profile=CP_STAGE_SPECIES[0].profile};
        assert(!cp_stage_reset(&w,&su));seen=w.ev_total;
        CpStageInput on=note(-1,1),off=note(-1,0);
        on.target=named?2:0;
        step(&on);until_phrase(60);
        assert(w.song.singer==(named?1:0));
        /* leave, and choose the other one beside it: the song goes to the one named, at once */
        step(&off);assert(!w.song.on);
        on.target=named?1:0;
        step(&on);until_phrase(60);
        assert(w.song.singer==0);
        /* a target that does not exist is refused; one that cannot sing now (dead) changes nothing */
        CpStageInput bad=note(-1,1);bad.target=99;
        assert(cp_stage_song_input(&w,&bad)==-1);
        w.wild[1].dead=1;bad.target=2;
        assert(cp_stage_song_input(&w,&bad)==0&&w.song.singer==0);
    }
    PASS("LT10 a named singer is the one that sings; no name = the nearest, as before");
}
int main(void){
    ids();
    lt2();
    lt3();
    lt3b();
    lt4();
    lt5();
    lt6();
    lt6b();
    lt7();
    lt8();
    lt9();
    lt10();
    printf("song: all passed\n");
    return 0;
}
