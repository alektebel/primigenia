/* Loop lab LL-1 (docs/briefs/loop-lab-1.md, docs/plans/loop-lab.md section 4 and 6, A192): befriending as song.
 * A calm Rondo sings a 3-note phrase, the player echoes it with the NOTE input (a lane and the millisecond inside the tick),
 * each note is judged on pitch and timing, a judgement moves trust, three misses make it walk off and a run or a bite scares it.
 * Everything is integers and the phrase is a hash of (seed, creature, phrase number), not an RNG draw, so no stream moves.
 * A world that never accepts a NOTE input has song.used = 0: the block is not hashed and nothing here runs. */
#include "cpore/world.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void hu(uint64_t *h,uint32_t v){for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}}
static void event(CpStageWorld *w,int type,int by,int target,int move,float value,float x,float z){
    w->events[w->ev_total%CP_STAGE_MAX_EVENTS]=(CpStageEvent){w->tick,type,by,target,move,value,x,z};w->ev_total++;
}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352dU;x^=x>>15;x*=0x846ca68bU;x^=x>>16;return x;}
static float dist2d(const CpStageCreature *a,const CpStageCreature *b){return hypotf(a->x-b->x,a->z-b->z);}

/* Species songs (plan 4.6, atlas 6.1; owner 2026-11-30: befriending anywhere is a song duel). Each species has a beat, a phrase length, a favourite lane and what it
 * wants: song (voice lanes only), dance (one dance gem, lane 3) or show-off (one star gem, lane 4; Garfio, the heckler, is all star gems). The motif is a hash of
 * (seed, species), not an RNG draw. Starting values [S], checked by tests/test_song.c (LT9). A species with sings = 0 has no song: it keeps the old 1-4 beat UI
 * (Babosa, Brujula, Corona: a slug, a star and a filter feeder with no mouth to sing with). Pure functions of the species, so no snapshot state. */
typedef struct { int8_t sings,notes,fav,gem,all_gems; int16_t beat; } SongVoice;
static const SongVoice VOICE[CP_STAGE_SPECIES_DEFINED]={
    {1,3,1,0,0,600},   /* Rondo: song, the first version (LL-1) */
    {1,4,2,CP_SONG_LANE_DANCE,0,400},   /* Zanco: wants a dance */
    {1,3,0,CP_SONG_LANE_POSE,0,500},    /* Espinodo: wants a show-off */
    {1,3,0,CP_SONG_LANE_POSE,1,700},    /* Garfio, heckler: star gems only */
    {1,4,0,0,0,900},   /* Acechalunas: a low call, slow */
    {0,0,0,0,0,0},{0,0,0,0,0,0},{0,0,0,0,0,0}
};
static int has_voice(int sp){return sp>=0&&sp<CP_STAGE_SPECIES_DEFINED&&VOICE[sp].sings;}
int cp_stage_song_voice(int species,int *beat_ms,int *notes,int *fav,int *gem,int *all_gems){
    if(!has_voice(species))return 0;
    const SongVoice *v=&VOICE[species];
    if(beat_ms)*beat_ms=v->beat;if(notes)*notes=v->notes;if(fav)*fav=v->fav;if(gem)*gem=v->gem;if(all_gems)*all_gems=v->all_gems;
    return 1;
}
/* the motif of a species on a seed: `notes` lanes (voice lanes below voice_n, the favourite at least once, the gem in one place), 0 when the species has no song */
int cp_stage_song_motif(uint32_t seed,int species,int voice_n,int32_t *lanes){
    if(!has_voice(species)||voice_n<1)return 0;
    const SongVoice *v=&VOICE[species];
    uint32_t h=mix(seed^0x4d4f5449u);
    h=mix(h^((uint32_t)(species+1)*0x9E3779B1u));
    const int n=v->notes;
    int fav=0;
    for(int k=0;k<n;k++){h=mix(h+0x9E3779B9u);lanes[k]=(int32_t)(h%(uint32_t)voice_n);if(lanes[k]==v->fav)fav=1;}
    if(!fav){h=mix(h+1u);lanes[h%(uint32_t)n]=v->fav;}
    if(v->all_gems){for(int k=0;k<n;k++)lanes[k]=v->gem;return n;}
    if(v->gem){
        h=mix(h+7u);int g=(int)(h%(uint32_t)n),keep=0;
        for(int k=0;k<n;k++)if(lanes[k]==v->fav&&k!=g)keep=1;
        if(!keep)g=(g+1)%n;
        lanes[g]=v->gem;
    }
    return n;
}
static int beat_of(const CpStageWorld *w){
    const int i=w->song.singer;
    return i>=0&&has_voice(w->wild[i].species)?VOICE[w->wild[i].species].beat:CP_SONG_BEAT_MS;
}

void cp_stage_song_reset(CpStageWorld *w){
    memset(&w->song,0,sizeof w->song);
    w->song.voice_n=CP_SONG_VOICE_N;
    w->song.singer=-1;
}
/* The phrase: `count` lanes below `voice_n`, the favourite lane at least once; a pure function of (seed, id, n). */
void cp_stage_song_phrase(uint32_t seed,int id,int n,int voice_n,int fav,int count,int32_t *lanes){
    uint32_t h=mix(seed^0x534f4e47u);
    h=mix(h^((uint32_t)id*0x9E3779B1u));
    h=mix(h+(uint32_t)n*0x85EBCA6Bu);
    int has=0;
    for(int k=0;k<count;k++){
        h=mix(h+0x9E3779B9u);
        lanes[k]=(int32_t)(h%(uint32_t)voice_n);
        if(lanes[k]==fav)has=1;
    }
    if(!has){h=mix(h+1u);lanes[h%(uint32_t)count]=fav;}
}
int cp_stage_song_fleeing(const CpStageWorld *w,int i){
    return w->song.used&&w->song.fleeing&&w->song.singer==i;
}
/* the flee goal is reached: it stops there until the timer ends */
int cp_stage_song_arrived(const CpStageWorld *w,int i){
    return cp_stage_song_fleeing(w,i)&&dist2d(&w->wild[i],&w->player)*100.f>=(float)w->song.flee_cm;
}
/* The calm Rondo of the lab stays and faces you while you are in sight, unless it was scared (the SONG_CALM flag). */
int cp_stage_song_holds(const CpStageWorld *w,int i){
    if(w->wild[i].dead||w->wild[i].hp<=0||w->wild[i].returning||cp_stage_pack_slot(w,i)>=0)return 0;
    if(cp_stage_song_fleeing(w,i)||cp_stage_family(w,i)||cp_stage_creature_hidden(w,i))return 0;
    if(!has_voice(w->wild[i].species))return 0;
    if((w->debug_flags&CP_STAGE_FLAG_SONG_CALM)&&w->wild[i].species==0)
        return dist2d(&w->wild[i],&w->player)<=CP_STAGE_SPECIES[w->wild[i].species].sight;
    /* the open world (owner 2026-11-30): the creature that is being sung to is engaged like a face-off: it stops, faces you and does not leave while the song is on */
    return w->song.used&&w->song.on&&w->song.singer==i&&dist2d(&w->wild[i],&w->player)<=CP_SONG_ENGAGE_M+CP_SONG_LEAVE_M;
}
/* An engaged creature that is farther than the ring is drawn in to it (a walk); inside it stands. The lab's calm Rondo (SONG_CALM) never walks. */
int cp_stage_song_pull(const CpStageWorld *w,int i){
    if((w->debug_flags&CP_STAGE_FLAG_SONG_CALM)&&w->wild[i].species==0)return 0;
    return cp_stage_song_holds(w,i)&&dist2d(&w->wild[i],&w->player)>CP_SONG_RING_M;
}

static int win_perfect(const CpStageSong *s){return s->help==1?2*CP_SONG_PERFECT_MS:CP_SONG_PERFECT_MS;}
static int win_good(const CpStageSong *s){return s->help==1?2*CP_SONG_GOOD_MS:CP_SONG_GOOD_MS;}
static int cycle_ms(const CpStageWorld *w){const int b=beat_of(w),n=w->song.n;return n*b+2*b+n*b+2*b;}

static void phrase_end(CpStageSong *s){s->phase=CP_SONG_IDLE;}
static void begin_flee(CpStageWorld *w,int kind){
    CpStageSong *s=&w->song;
    const int i=s->singer;
    CpStageSocialCreature *c=&w->social.c[i];
    const int cost=kind==2?5:10;
    c->trust=(int16_t)(c->trust-cost<0?0:c->trust-cost);
    s->fleeing=kind;s->flee_t=CP_SONG_SULK_TICKS;s->flee_cm=kind==2?CP_SONG_WALK_CM:CP_SONG_SCARE_CM;
    s->misses=0;s->phrase_miss=0;
    phrase_end(s);
    event(w,CP_STAGE_EV_SONG,i+1,i+1,kind,(float)c->trust,(float)cost,0);
}
/* One note judged: 1 Perfect, 2 Good, 3 Miss. err is the press error in ms, -1 for a note nobody pressed. */
static void judged(CpStageWorld *w,int k,int j,int err){
    CpStageSong *s=&w->song;
    const int i=s->singer;
    s->judge[k]=j;s->last_j=j;s->last_lane=s->lane[k];s->last_err=err;
    if(j==CP_SONG_J_MISS){s->misses++;s->phrase_miss++;}
    else{
        if(j==CP_SONG_J_PERFECT)s->perfects++;else s->goods++;
        cp_stage_social_song_trust_skill(w,i,j,s->lane[k]==CP_SONG_LANE_DANCE?CP_SOC_DANCE:s->lane[k]==CP_SONG_LANE_POSE?CP_SOC_POSE:CP_SOC_SING);
    }
    event(w,CP_STAGE_EV_SONG,i+1,i+1,1,(float)(j*16+s->lane[k]),(float)err,(float)w->social.c[i].trust);
    if(w->social.c[i].bonded){phrase_end(s);s->misses=0;return;}
    if(j==CP_SONG_J_MISS&&s->misses>=3){begin_flee(w,CP_SONG_WALKOFF);return;}
    int all=1;
    for(int q=0;q<s->n;q++)if(!s->judge[q])all=0;
    if(all&&s->phrase_miss==0)s->misses=0;   /* a clean phrase clears the count */
}

static int eligible(const CpStageWorld *w,int i,float range);
/* The NOTE input (instant, never replaces the current order): move -1 song mode (dir 1 on, 0 off; on with a `target` names the creature you sing to, 0 = the
 * nearest, as before), -2 song help (dir 0..2), 0..8 a lane
 * with dir = the millisecond inside the tick (0..99). The press time is rebuilt as tick*100+dir: tick is the number of steps done, the
 * press happened in the 100 ms that this step ends. */
int cp_stage_song_input(CpStageWorld *w,const CpStageInput *a){
    CpStageSong *s=&w->song;
    if(a->move==-1){
        if(a->dir<0||a->dir>1||a->target<0||a->target>w->setup.n)return -1;
        s->used=1;
        if(a->dir&&a->target>0&&s->singer!=a->target-1&&!s->fleeing&&eligible(w,a->target-1,CP_SONG_ENGAGE_M+CP_SONG_LEAVE_M)){
            s->singer=a->target-1;s->misses=s->phrase_miss=0;s->n=0;phrase_end(s);   /* the step keeps an engaged singer while it is eligible (owner 2026-12-22: "social any creature") */
        }
        if(s->on!=a->dir){
            s->on=a->dir;
            if(!s->on){s->phase=CP_SONG_IDLE;s->n=0;}
            event(w,CP_STAGE_EV_SONG,0,0,4,(float)s->on,0,0);
        }
        return 0;
    }
    if(a->move==-2){
        if(a->dir<0||a->dir>2)return -1;
        s->used=1;s->help=a->dir;
        return 0;
    }
    if(a->move<0||a->move>=CP_SONG_LANES||a->dir<0||a->dir>99)return -1;   /* lanes 0..voice_n-1 are notes, 3 is the dance step, 4 the show-off */
    if(!s->on||s->singer<0||s->phase==CP_SONG_IDLE)return 0;   /* nothing to answer: ignored */
    const int press=(int)w->tick*100+a->dir;
    for(int k=0;k<s->n;k++){
        if(s->judge[k])continue;
        const int err=abs(press-s->at_ms[k]);
        if(err>win_good(s))continue;
        const int right=s->help==2||a->move==s->lane[k];
        judged(w,k,!right?CP_SONG_J_MISS:err<=win_perfect(s)?CP_SONG_J_PERFECT:CP_SONG_J_GOOD,err);
        return 0;
    }
    return 0;   /* a stray press outside every window */
}

static int eligible(const CpStageWorld *w,int i,float range){
    const CpStageCreature *e=&w->wild[i];
    if(!has_voice(e->species)||e->dead||e->hp<=0||e->returning||cp_stage_creature_hidden(w,i))return 0;
    if(w->social.c[i].bonded||cp_stage_pack_slot(w,i)>=0||cp_stage_family(w,i)||cp_stage_grazer_nest(w,i)>=0)return 0;   /* a grazer nest bonds through its own three beats (the leader's call), never through trust alone */
    if(!(w->debug_flags&CP_STAGE_FLAG_SONG_CALM)&&cp_stage_social_hostile(w,i))return 0;   /* the open world: only a calm creature takes the duel */
    return dist2d(e,&w->player)<=range;
}
static void start_phrase(CpStageWorld *w,int i){
    CpStageSong *s=&w->song;
    if(s->singer!=i){s->singer=i;s->misses=0;}
    s->phrase_n++;
    s->phrase_miss=0;
    const int beat=beat_of(w);
    s->n=cp_stage_song_motif(w->setup.seed,w->wild[i].species,s->voice_n,s->lane);   /* the species' motif: learnable, the same every phrase */
    s->start_ms=(int)(w->tick+1)*100;
    s->answer_ms=s->start_ms+(s->n+2)*beat;
    for(int k=0;k<s->n;k++){s->at_ms[k]=s->answer_ms+k*beat;s->judge[k]=0;}
    s->phase=CP_SONG_SING;
    CpStageCreature *e=&w->wild[i];
    const float dx=w->player.x-e->x,dz=w->player.z-e->z,d=hypotf(dx,dz);
    if(d>.01f){e->fx=dx/d;e->fz=dz/d;}   /* it turns to you to sing */
    int packed=0;
    for(int k=0;k<s->n;k++)packed|=s->lane[k]<<(4*k);
    event(w,CP_STAGE_EV_SONG,i+1,i+1,0,(float)packed,(float)beat,(float)s->phrase_n);
}

/* Once a tick, before the wild creatures move. */
void cp_stage_song_step(CpStageWorld *w){
    CpStageSong *s=&w->song;
    if(!s->used)return;
    const int now=(int)(w->tick+1)*100;
    int i=s->singer;
    if(i>=0&&(w->wild[i].dead||w->wild[i].hp<=0)){s->singer=i=-1;phrase_end(s);s->fleeing=0;}
    if(s->fleeing&&--s->flee_t<=0){s->fleeing=0;s->flee_t=0;}
    /* a run, a sprint or a bite scares the creature that is being sung to */
    if(i>=0&&!s->fleeing&&!w->social.c[i].bonded){
        const float d=dist2d(&w->wild[i],&w->player);
        const int bite=(w->order.verb==CP_STAGE_ATTACK&&w->order.target==i+1)||w->active==i;
        if(bite||(d<=CP_SONG_RANGE_M&&(cp_stage_player_runs(w)||w->order.sprint)))begin_flee(w,CP_SONG_SCARE);
    }
    /* you walked away from the duel: it ends, the creature is free again */
    if(i>=0&&!s->fleeing&&!w->social.c[i].bonded&&dist2d(&w->wild[i],&w->player)>CP_SONG_ENGAGE_M+CP_SONG_LEAVE_M){s->singer=i=-1;phrase_end(s);}
    /* the windows that closed with no press are Misses */
    if(i>=0&&s->phase!=CP_SONG_IDLE){
        for(int k=0;k<s->n&&s->phase!=CP_SONG_IDLE&&!s->fleeing;k++)
            if(!s->judge[k]&&s->at_ms[k]+win_good(s)<now)judged(w,k,CP_SONG_J_MISS,-1);
    }
    /* where the cycle is */
    if(s->phase!=CP_SONG_IDLE){
        const int beat=beat_of(w),el=now-s->start_ms,sing=s->n*beat,count=sing+2*beat,answer=count+s->n*beat;
        if(el>=cycle_ms(w))phrase_end(s);
        else s->phase=el<sing?CP_SONG_SING:el<count?CP_SONG_COUNTIN:el<answer?CP_SONG_ANSWER:CP_SONG_REST;
    }
    /* idle with the song on: the nearest calm singer inside the engage range is engaged (it stops, faces you, is drawn to the ring); within 10 m and with you
     * still or slow, it starts its phrase */
    if(s->phase==CP_SONG_IDLE&&s->on&&!s->fleeing&&w->active<0&&w->respawn_ticks==0){
        int best=-1;float bd=0;
        if(i>=0&&eligible(w,i,CP_SONG_ENGAGE_M+CP_SONG_LEAVE_M)){best=i;bd=0;}
        else for(int c=0;c<w->setup.n;c++){
            if(!eligible(w,c,CP_SONG_ENGAGE_M))continue;
            const float d=dist2d(&w->wild[c],&w->player);
            if(best<0||d<bd){best=c;bd=d;}
        }
        if(best>=0){
            if(s->singer!=best){s->singer=best;s->misses=0;}
            if(w->player.speed<=2.f&&dist2d(&w->wild[best],&w->player)<=CP_SONG_RANGE_M)start_phrase(w,best);
        }
        else if(i>=0&&!s->fleeing&&!w->social.c[i].bonded)s->singer=-1;   /* it went out of reach: the duel is over */
    }
}

uint64_t cp_stage_song_hash(const CpStageWorld *w){
    const CpStageSong *s=&w->song;
    uint64_t h=14695981039346656037ULL;
    hu(&h,0x534f4e47u);
    hu(&h,(uint32_t)s->on);hu(&h,(uint32_t)s->help);hu(&h,(uint32_t)s->voice_n);hu(&h,(uint32_t)s->singer);hu(&h,(uint32_t)s->phase);
    hu(&h,(uint32_t)s->phrase_n);hu(&h,(uint32_t)s->n);hu(&h,(uint32_t)s->start_ms);hu(&h,(uint32_t)s->answer_ms);
    for(int k=0;k<CP_SONG_MAXN;k++){hu(&h,(uint32_t)s->lane[k]);hu(&h,(uint32_t)s->at_ms[k]);hu(&h,(uint32_t)s->judge[k]);}
    hu(&h,(uint32_t)s->misses);hu(&h,(uint32_t)s->phrase_miss);hu(&h,(uint32_t)s->perfects);hu(&h,(uint32_t)s->goods);
    hu(&h,(uint32_t)s->fleeing);hu(&h,(uint32_t)s->flee_t);hu(&h,(uint32_t)s->flee_cm);
    hu(&h,(uint32_t)s->last_j);hu(&h,(uint32_t)s->last_lane);hu(&h,(uint32_t)s->last_err);
    return h;
}
static const char *const PHASE[]={"idle","sing","countin","answer","rest"};
int cp_stage_song_json(const CpStageWorld *w,char *out,size_t cap){
    const CpStageSong *s=&w->song;
    size_t n=0;
#define PK(...) do{int r=snprintf(out+n,n<cap?cap-n:0,__VA_ARGS__);if(r<0||(size_t)r>=cap-n)return -1;n+=(size_t)r;}while(0)
    if(!cap)return -1;
    const int trust=s->singer>=0?w->social.c[s->singer].trust:0;
    PK("{\"on\":%d,\"help\":%d,\"voice_n\":%d,\"phase\":\"%s\",\"singer\":%d,\"phrase\":%d,\"now_ms\":%d,\"start_ms\":%d,\"answer_ms\":%d,\"beat_ms\":%d,\"n\":%d,\"lanes\":[",
       s->on,s->help,s->voice_n,s->fleeing?(s->fleeing==CP_SONG_WALKOFF?"walkoff":"scared"):PHASE[s->phase],s->singer>=0?s->singer+1:0,s->phrase_n,(int)w->tick*100,s->start_ms,s->answer_ms,beat_of(w),s->n);
    for(int k=0;k<s->n;k++)PK("%s%d",k?",":"",s->lane[k]);
    PK("],\"at_ms\":[");
    for(int k=0;k<s->n;k++)PK("%s%d",k?",":"",s->at_ms[k]);
    PK("],\"judge\":[");
    for(int k=0;k<s->n;k++)PK("%s%d",k?",":"",s->judge[k]);
    PK("],\"misses\":%d,\"perfects\":%d,\"goods\":%d,\"flee_t\":%d,\"trust\":%d,\"last\":{\"j\":%d,\"lane\":%d,\"err\":%d}}",
       s->misses,s->perfects,s->goods,s->flee_t,trust,s->last_j,s->last_lane,s->last_err);
#undef PK
    return (int)n;
}
