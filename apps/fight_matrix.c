/* Loop lab LL-2: the fight matrix pre-pass (docs/briefs/loop-lab-2-matrix.md, docs/plans/loop-lab.md 12.5, DESIGN A193, A194).
 *
 * Runs every scenario of data/fight-matrix/scenarios.json on the C stage world (the same setup and the same player orders as the arenas: a standing
 * ATTACK order, face-off headings, dodges), with no Godot. Fight scenarios: 4 bots (masher, decent, skilled, escape) x N seeds. Social scenarios: a
 * scripted player on the song arena (walk, run or bite, then echo song or gift, then U).
 *
 * It DROPS a scenario when the decent bot shows: no contact in 20 s, a fight under 3 s or over 90 s, a stuck foe. It RECORDS duration, win %, hits,
 * distances, tell visibility, the escape share, and checks the numbers against the intended tier (A194). It also looks for the owner's bug of
 * 2026-11-28, "attack pushes the foe away instead of hitting": a player attack order that ends with the gap grown and no damage dealt.
 *
 *   build/fight_matrix                      write docs/evidence/fight-matrix/prepass.json and prepass.md
 *   build/fight_matrix --selftest           the drop filters on built bad cases (MT3) and determinism
 *   build/fight_matrix --trace ID BOT SEED  one fight, tick by tick
 *   build/fight_matrix --grid-column ID     one column of the combat grid (CR-0): every grid attack against creature ID; see tools/combatgrid/grid.py
 *   options: --scenarios P --standins P --json P --md P --seeds N --only ID
 * Not core: it reads the world through the public API and acts only through orders and debug ops, so a run replays bit for bit. */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* A small JSON reader (the data files are ours; no escapes beyond \" \\ \n)                                                                  */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
typedef struct J J;
struct J { int t; double n; char *s; J **a; char **k; int len; };   /* t: 0 null, 1 bool, 2 number, 3 string, 4 array, 5 object */
static const char *jp;
static void jws(void){while(*jp==' '||*jp=='\n'||*jp=='\t'||*jp=='\r')jp++;}
static J *jnew(int t){J *j=calloc(1,sizeof *j);j->t=t;return j;}
static J *jparse(void);
static char *jstring(void){
    size_t cap=64,n=0;char *b=malloc(cap);
    jp++;
    while(*jp&&*jp!='"'){
        if(n+2>=cap){cap*=2;b=realloc(b,cap);}
        if(*jp=='\\'){jp++;if(*jp=='n')b[n++]='\n';else if(*jp=='u'){jp+=4;b[n++]='?';}else b[n++]=*jp;jp++;}
        else b[n++]=*jp++;
    }
    jp++;b[n]=0;return b;
}
static J *jparse(void){
    jws();
    if(*jp=='{'){
        J *o=jnew(5);jp++;jws();
        while(*jp&&*jp!='}'){
            jws();char *k=jstring();jws();jp++;
            J *v=jparse();
            o->a=realloc(o->a,(size_t)(o->len+1)*sizeof *o->a);o->k=realloc(o->k,(size_t)(o->len+1)*sizeof *o->k);
            o->a[o->len]=v;o->k[o->len]=k;o->len++;
            jws();if(*jp==',')jp++;jws();
        }
        jp++;return o;
    }
    if(*jp=='['){
        J *o=jnew(4);jp++;jws();
        while(*jp&&*jp!=']'){
            J *v=jparse();
            o->a=realloc(o->a,(size_t)(o->len+1)*sizeof *o->a);o->a[o->len++]=v;
            jws();if(*jp==',')jp++;jws();
        }
        jp++;return o;
    }
    if(*jp=='"'){J *o=jnew(3);o->s=jstring();return o;}
    if(!strncmp(jp,"true",4)){J *o=jnew(1);o->n=1;jp+=4;return o;}
    if(!strncmp(jp,"false",5)){J *o=jnew(1);jp+=5;return o;}
    if(!strncmp(jp,"null",4)){jp+=4;return jnew(0);}
    {J *o=jnew(2);char *e;o->n=strtod(jp,&e);jp=e;return o;}
}
static J *jget(const J *o,const char *k){if(!o||o->t!=5)return NULL;for(int i=0;i<o->len;i++)if(!strcmp(o->k[i],k))return o->a[i];return NULL;}
static double jnum(const J *o,const char *k,double d){J *v=jget(o,k);return v&&(v->t==2||v->t==1)?v->n:d;}
static const char *jstr(const J *o,const char *k,const char *d){J *v=jget(o,k);return v&&v->t==3?v->s:d;}
static int jbool(const J *o,const char *k){J *v=jget(o,k);return v&&(v->t==1||v->t==2)&&v->n!=0;}
static J *jload(const char *path){
    FILE *f=fopen(path,"rb");if(!f){fprintf(stderr,"cannot open %s\n",path);exit(2);}
    fseek(f,0,SEEK_END);long n=ftell(f);fseek(f,0,SEEK_SET);
    char *b=malloc((size_t)n+1);if(fread(b,1,(size_t)n,f)!=(size_t)n){fprintf(stderr,"read %s\n",path);exit(2);}
    b[n]=0;fclose(f);jp=b;return jparse();
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* scenarios                                                                                                                                  */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
#define MAX_FOES 4
typedef struct { CpCombatProfile prof; int species,bot,flees,ambush; float x,z; char role[16]; } FoeSpec;
typedef struct {
    char id[24],title[200],tier[16],needs_c[200],situation[16],attack[16];
    int standin,n_foes,siblings,seeds,clock;   /* clock: world clock at tick 0 (0 = 6000, noon, the matrix default) */
    float hp_share;
    FoeSpec foe[MAX_FOES];
    CpCombatProfile player;
} Fight;
typedef struct {
    char id[24],title[200],species[16],approach[8],method[8],slots[8],recruit[16],exp_result[10],exp_reason[12],exp_act[10],exp_act_reason[12];
    int species_id,gift_item,family,kin,seeds;
} Social;

static J *STAND;
static void apply_parts(CpCombatProfile *p,const J *parts){
    if(!parts)return;
    J *v;
    if((v=jget(parts,"mouth")))p->mouth=(uint8_t)v->n;
    if((v=jget(parts,"charge")))p->charge=(uint8_t)v->n;
    if((v=jget(parts,"spit")))p->spit=(uint8_t)v->n;
    if((v=jget(parts,"tail")))p->tail=(uint8_t)v->n;
    if((v=jget(parts,"guard")))p->guard=(uint8_t)v->n;
    if((v=jget(parts,"fire")))p->fire=(uint8_t)v->n;
    if((v=jget(parts,"extra"))&&v->t==5)for(int i=0;i<v->len;i++)p->extra[atoi(v->k[i])&7]=(uint8_t)v->a[i]->n;
}
/* The same resolver as ring_foes.gd's matrix foes: species profile, role parts, hp (role x size^1.5), radius (60 or species radius x scales, clamped), speed. */
static void resolve_foe(FoeSpec *f,const J *role,float size_scale){
    const int sp=(int)jnum(role,"species",0);
    CpCombatProfile p=CP_STAGE_SPECIES[sp].profile;
    apply_parts(&p,jget(role,"parts"));
    const double rs=jnum(role,"scale",1.0)*size_scale,hpm=jnum(role,"hp_mult",1.0)*pow(size_scale,jnum(STAND,"size_hp_exponent",1.5));
    p.hp=(float)(jget(role,"hp")?jnum(role,"hp",p.hp)*pow(size_scale,jnum(STAND,"size_hp_exponent",1.5)):p.hp*hpm);
    p.speed=(float)(p.speed*jnum(role,"speed_mult",1.0));
    {
        const int base=p.radius_cm?p.radius_cm:60;
        int r=(int)floor(base*rs+0.5);
        const int lo=(int)jnum(STAND,"radius_min_cm",40),hi=(int)jnum(STAND,"radius_max_cm",400);
        if(r<lo)r=lo;
        if(r>hi)r=hi;
        p.radius_cm=(uint16_t)r;
    }
    f->prof=p;f->species=sp;f->bot=-1;
}
static void player_body(CpCombatProfile *p,const char *attack){
    cp_combat_profile_default(p);
    const J *b=jget(STAND,"player_body");
    p->mouth=(uint8_t)jnum(b,"mouth",1);p->charge=(uint8_t)jnum(b,"charge",0);p->spit=(uint8_t)jnum(b,"spit",1);
    p->tail=(uint8_t)jnum(b,"tail",0);p->guard=(uint8_t)jnum(b,"guard",0);p->fire=0;
    p->hp=(float)jnum(b,"hp",100);p->stamina=(float)jnum(b,"stamina",100);p->speed=(float)jnum(b,"speed",4);p->radius_cm=(uint16_t)jnum(b,"radius_cm",64);
    apply_parts(p,b);
    const J *order=jget(STAND,"attack_order"),*sets=jget(STAND,"attack_sets");
    for(int i=0;i<order->len;i++){
        apply_parts(p,jget(jget(sets,order->a[i]->s),"add"));
        if(!strcmp(order->a[i]->s,attack))break;
    }
}
static void load_fight(Fight *f,const J *s){
    memset(f,0,sizeof *f);
    snprintf(f->id,sizeof f->id,"%s",jstr(s,"id",""));snprintf(f->title,sizeof f->title,"%s",jstr(s,"title",""));
    snprintf(f->tier,sizeof f->tier,"%s",jstr(s,"tier",""));snprintf(f->needs_c,sizeof f->needs_c,"%s",jstr(s,"needs_c",""));
    snprintf(f->situation,sizeof f->situation,"%s",jstr(s,"situation","face-off"));
    f->standin=jget(s,"standins")&&jget(s,"standins")->len>0;
    f->seeds=(int)jnum(s,"seeds",40);
    f->hp_share=(float)jnum(jget(s,"player"),"hp_share",1.0);
    snprintf(f->attack,sizeof f->attack,"%s",jstr(jget(s,"player"),"attack","starter"));
    f->siblings=(int)jnum(jget(s,"allies"),"siblings",0);
    if(jbool(jget(s,"allies"),"friend_standin"))f->siblings=(int)jnum(jget(s,"allies"),"siblings",1);
    player_body(&f->player,f->attack);
    const J *foes=jget(s,"foes");
    f->n_foes=foes->len>MAX_FOES?MAX_FOES:foes->len;
    for(int i=0;i<f->n_foes;i++){
        const J *fj=foes->a[i];
        resolve_foe(&f->foe[i],jget(jget(STAND,"roles"),jstr(fj,"role","melee")),(float)jnum(fj,"size_scale",1.0));
        f->foe[i].x=(float)jnum(fj,"x",0);f->foe[i].z=(float)jnum(fj,"z",14);
        f->foe[i].flees=jbool(fj,"flees");f->foe[i].ambush=jbool(fj,"ambush");
        snprintf(f->foe[i].role,sizeof f->foe[i].role,"%s",jstr(fj,"role",""));
    }
}
static void load_social(Social *c,const J *s){
    memset(c,0,sizeof *c);
    snprintf(c->id,sizeof c->id,"%s",jstr(s,"id",""));snprintf(c->title,sizeof c->title,"%s",jstr(s,"title",""));
    const J *ax=jget(s,"axes"),*ex=jget(s,"expect"),*foe=jget(s,"foe");
    snprintf(c->species,sizeof c->species,"%s",jstr(ax,"species",""));snprintf(c->approach,sizeof c->approach,"%s",jstr(ax,"approach",""));
    snprintf(c->method,sizeof c->method,"%s",jstr(ax,"method",""));snprintf(c->slots,sizeof c->slots,"%s",jstr(ax,"slots",""));
    snprintf(c->recruit,sizeof c->recruit,"%s",jstr(ax,"recruit",""));
    snprintf(c->exp_result,sizeof c->exp_result,"%s",jstr(ex,"result",""));snprintf(c->exp_reason,sizeof c->exp_reason,"%s",jstr(ex,"reason",""));
    snprintf(c->exp_act,sizeof c->exp_act,"%s",jstr(jget(ex,"act"),"result",""));snprintf(c->exp_act_reason,sizeof c->exp_act_reason,"%s",jstr(jget(ex,"act"),"reason",""));
    c->species_id=(int)jnum(foe,"species",0);c->gift_item=(int)jnum(foe,"gift_item",1);
    c->family=(int)jnum(s,"family",3);c->kin=(int)jnum(s,"kin",0);c->seeds=(int)jnum(s,"seeds",10);
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* the world: the ring's setup (flat plane with a wall, the HOME nest and the siblings of the loop lab)                                        */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
static const float NEST_X=-12.f,NEST_Z=-10.f;
static void add_wall(CpStageSetup *s){
    const float half=40.f,r=1.2f,step=r*1.8f;
    const int n=(int)ceilf(2.f*(half+r)/step);
    int k=0;
    for(int i=0;i<=n&&k+4<=CP_STAGE_MAX_OBSTACLES;i++){
        const float t=-half-r+(float)i*step;
        s->obstacles[k++]=(CpStageObstacle){t,half+r,r,0};
        s->obstacles[k++]=(CpStageObstacle){t,-half-r,r,0};
        s->obstacles[k++]=(CpStageObstacle){half+r,t,r,0};
        s->obstacles[k++]=(CpStageObstacle){-half-r,t,r,0};
    }
    s->n_obstacles=k;
}
static void add_family(CpStageSetup *s,int n,const CpCombatProfile *player){
    if(n<=0)return;
    const float sx[4]={3,7,0,-5},sz[4]={4,2,5,4};
    s->nest_x=NEST_X;s->nest_z=NEST_Z;
    s->n_nests=1;s->nests[0]=(CpStageNestSpawn){.kind=CP_NEST_HOME,.x=NEST_X,.z=NEST_Z,.leader=-1};
    s->n_family=n;
    for(int i=0;i<n;i++)s->family[i]=(CpStageSpawn){.x=NEST_X+sx[i],.z=NEST_Z+sz[i],.profile=*player,.species=2};
}
static int build_fight(CpStageWorld *w,const Fight *f,uint32_t seed){
    CpStageSetup su;
    cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.player=f->player;su.start_clock=f->clock?f->clock:6000;
    su.n=f->n_foes;
    for(int i=0;i<f->n_foes;i++){
        const FoeSpec *e=&f->foe[i];
        su.wild[i]=(CpStageSpawn){.x=e->x,.z=e->z,.home_x=e->x,.home_z=e->z,.species=e->species,.bot=e->bot,.profile=e->prof};
    }
    if(f->n_foes>1){su.multi=1;for(int i=0;i<f->n_foes;i++)su.group[i]=1;}   /* CR-1: a scenario with several foes is one group in one multi-fighter fight */
    add_wall(&su);
    add_family(&su,f->siblings,&f->player);
    if(cp_stage_reset(w,&su))return -1;
    if(f->hp_share<1.f){CpStageDebug d={CP_STAGE_DBG_HEAL,0,0,f->player.hp*f->hp_share,-1.f,0};cp_stage_debug(w,&d);}
    return 0;
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* player bots                                                                                                                                */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
enum { B_MASHER, B_DECENT, B_SKILLED, B_ESCAPE, B_COUNT, B_GUARD=B_COUNT, B_IDLE };   /* B_GUARD, B_IDLE: only the self test (a player who only guards; one who starts the fight and then does nothing) */
static const char *const BOT_NAME[B_COUNT]={"masher","decent","skilled","escape"};
typedef struct { int kind; uint32_t rs; int strafe_t,strafe_dir,dodge_alt,last_wind_tick,dodge_roll_done; } PBot;
static uint32_t rnd(PBot *b){b->rs=b->rs*1664525u+1013904223u;return b->rs>>8;}
static float surf_gap(const CpStageWorld *w){
    const CpCombatCreature *a=&w->combat.c[0],*c=&w->combat.c[1];
    return hypotf(c->x-a->x,c->y-a->y)-cp_combat_body_radius(&a->prof)-cp_combat_body_radius(&c->prof);
}
static float world_gap(const CpStageWorld *w,int wi){
    const CpStageCreature *e=&w->wild[wi];
    return hypotf(e->x-w->player.x,e->z-w->player.z)-cp_combat_body_radius(&w->player.profile)-cp_combat_body_radius(&e->profile);
}
static int nearest_foe(const CpStageWorld *w,int n_foes){
    int best=-1;float bd=1e9f;
    for(int i=0;i<n_foes;i++){
        if(w->wild[i].dead)continue;
        const float d=hypotf(w->wild[i].x-w->player.x,w->wild[i].z-w->player.z);
        if(d<bd){bd=d;best=i;}
    }
    return best;
}
static int G_RECIPE=0;  /* combat grid: the bone-spines recipe is known and the calcium meter is full every tick (the spine volley is gated by it) */
static int G_HOLD=0;    /* combat grid: the attack key is held for a spit (A74: a charged glob). Off for every matrix scenario. */
static void in_attack(CpStageInput *in,int target,int move){memset(in,0,sizeof *in);in->verb=CP_STAGE_ATTACK;in->target=target;in->move=move;if(G_HOLD&&move==CB_SPIT)in->dir=1;}
static void in_heading(CpStageInput *in,const CpStageWorld *w,int wi,float fwd,float left,int sprint){
    float ux=w->wild[wi].x-w->player.x,uz=w->wild[wi].z-w->player.z,l=hypotf(ux,uz);
    if(l<1e-4f){ux=1;uz=0;l=1;}
    ux/=l;uz/=l;
    float hx=ux*fwd-uz*left,hz=uz*fwd+ux*left;const float hl=hypotf(hx,hz);
    memset(in,0,sizeof *in);
    in->verb=CP_STAGE_HEADING;in->hx=(int16_t)(hx/hl*32767);in->hz=(int16_t)(hz/hl*32767);in->sprint=sprint;
}
/* The move to press at this gap: the equipped, ready, affordable one with the best damage per committed tick whose reach covers the gap. */
static int pick_move(const CpStageWorld *w,float gap,int prefer_fast){
    int best=-1;float bs=-1;
    for(int s=0;s<CB_LOADOUT_SLOTS;s++){
        const int m=w->loadout.slot[s];
        if(m<0||(CP_COMBAT_MOVES[m].flags&CB_F_SELF))continue;
        if(w->active>=0&&w->combat.c[0].cd[m])continue;
        if(w->recipes.cd[m])continue;
        if(w->combat.c[0].stamina<cp_combat_move_stamina(&w->player.profile,m))continue;
        const CpCombatMove *mv=&CP_COMBAT_MOVES[m];
        float reach=mv->reach;
        if(mv->flags&CB_F_RANGED)reach=(m==CB_SPIT?CB_LOB_REACH:mv->reach);
        if(gap>reach+0.4f)continue;
        if((mv->flags&CB_F_DASH)&&gap<1.0f)continue;               /* a lunge is for the circle band, not for a foe that is touching */
        if(m==CB_ROAR||m==CB_STOMP){if(gap>mv->reach)continue;}
        float score=cp_combat_move_damage(&w->player.profile,m)/(float)(mv->windup+mv->active+mv->recovery+1);
        if(prefer_fast)score=cp_combat_move_damage(&w->player.profile,m)/(float)(mv->windup+1);
        if(m==CB_FLAME&&gap>mv->reach)continue;
        if(score>bs){bs=score;best=m;}
    }
    return best;
}
static int is_visible_windup(const CpCombatCreature *c,int react){
    return c->alive&&c->phase==CB_PH_WINDUP&&c->move>=0&&!(CP_COMBAT_MOVES[c->move].flags&(CB_F_SELF|CB_F_GUARD))&&c->ptick>=react;
}
/* One tick of the scripted player. Outside a fight every bot sends the standing ATTACK order the ring sends (or runs, for the escape bot). */
static void bot_input(PBot *b,const CpStageWorld *w,int n_foes,CpStageInput *in,int *run){
    *run=0;
    const int target=w->active>=0?w->active:nearest_foe(w,n_foes);
    if(target<0){memset(in,0,sizeof *in);in->verb=CP_STAGE_WAIT;return;}
    const int engage=w->loadout.slot[0]>=0?w->loadout.slot[0]:CB_BITE;
    if(b->kind==B_GUARD){if(w->active<0){in_attack(in,target+1,engage);*run=1;}else{memset(in,0,sizeof *in);in->verb=CP_STAGE_GUARD;}return;}
    if(b->kind==B_IDLE){if(w->active<0)in_attack(in,target+1,engage);else{memset(in,0,sizeof *in);in->verb=CP_STAGE_WAIT;}return;}
    if(b->kind==B_ESCAPE){in_heading(in,w,target,-1,0,1);*run=1;return;}
    if(w->active<0){
        int mv=engage;
        if(b->kind!=B_MASHER){const int m=pick_move(w,world_gap(w,target),0);if(m>=0)mv=m;}
        in_attack(in,target+1,mv);*run=1;return;
    }
    if(b->kind==B_MASHER){in_attack(in,w->active+1,engage);return;}
    const CpCombatCreature *me=&w->combat.c[0],*foe=&w->combat.c[1];
    const float gap=surf_gap(w);
    /* CR-1: with several foes the tell that matters is the one aimed at the player, whichever foe throws it */
    const CpCombatCreature *wf=foe;
    for(int ci=2;ci<w->combat.n&&!is_visible_windup(foe,b->kind==B_SKILLED?2:3);ci++){
        const CpCombatCreature *o=&w->combat.c[ci];
        if(o->alive&&o->team==foe->team&&o->verb_target==0&&is_visible_windup(o,3)){wf=o;break;}
    }
    const float wgap=wf==foe?gap:hypotf(wf->x-me->x,wf->y-me->y)-cp_combat_body_radius(&me->prof)-cp_combat_body_radius(&wf->prof);
    const int skilled=b->kind==B_SKILLED;
    const int react=skilled?2:3;
    /* a retreat for the skilled bot: under 30 % hp with the foe still above half */
    if(skilled&&me->hp<0.3f*me->prof.hp&&foe->hp>0.5f*foe->prof.hp){in_heading(in,w,w->active,-1,0,1);*run=1;return;}
    /* the skilled bot guards a short melee wind-up it can see (a bite is 3 ticks: only 150 ms of reaction is fast enough) */
    if(skilled&&is_visible_windup(wf,react)&&(me->phase==CB_PH_IDLE||me->move==CB_MOVE_NONE)&&me->move!=CB_GUARD&&cp_combat_part_level(&me->prof,CB_PART_GUARD)>0){
        const CpCombatMove *fm=&CP_COMBAT_MOVES[wf->move];
        if(!(fm->flags&(CB_F_RANGED|CB_F_DASH))&&wgap<=fm->reach+0.8f&&wf->move!=CB_ROAR&&wf->move!=CB_STOMP){
            if(b->last_wind_tick!=w->combat.tick-wf->ptick){b->last_wind_tick=w->combat.tick-wf->ptick;b->dodge_roll_done=(int)(rnd(b)%100)<95;}
            if(b->dodge_roll_done){memset(in,0,sizeof *in);in->verb=CP_STAGE_GUARD;return;}
        }
    }
    /* dodge a visible wind-up (the decent bot 60 % of the time after 250 ms, the skilled one 95 % after 150 ms) */
    if(is_visible_windup(wf,react)&&me->move!=CB_DODGE&&(me->phase==CB_PH_IDLE||me->move==CB_MOVE_NONE)){
        const CpCombatMove *fm=&CP_COMBAT_MOVES[wf->move];
        const float reach=(fm->flags&CB_F_RANGED)?20.f:fm->reach+1.5f;
        if(wgap<=reach){
            if(b->last_wind_tick!=w->combat.tick-wf->ptick){b->last_wind_tick=w->combat.tick-wf->ptick;b->dodge_roll_done=(int)(rnd(b)%100)<(skilled?95:60);}
            if(b->dodge_roll_done){memset(in,0,sizeof *in);in->verb=CP_STAGE_DODGE;in->dir=(b->dodge_alt++&1)?2:6;return;}
        }
    }
    /* punish a recovery: the foe is open (the skilled bot only attacks into an opening, or into a foe that is doing nothing, one time in three) */
    const int open=foe->phase==CB_PH_RECOVERY||foe->stun_t>0;
    const int idle_foe=foe->phase==CB_PH_IDLE&&foe->move<0;
    if(open){
        const int mv=pick_move(w,gap,1);
        if(mv>=0){in_attack(in,w->active+1,mv);return;}
    }
    if(idle_foe&&gap<=2.4f&&(!skilled||(rnd(b)%3)==0)){
        const int mv=pick_move(w,gap,0);
        if(mv>=0){in_attack(in,w->active+1,mv);return;}
    }
    if(!skilled&&gap<=2.2f&&foe->phase!=CB_PH_WINDUP){
        const int mv=pick_move(w,gap,0);
        if(mv>=0){in_attack(in,w->active+1,mv);return;}
    }
    /* spacing: close in from far, strafe inside the circle band, hold in the strike band */
    if(gap>7.f){in_heading(in,w,w->active,1,0,0);return;}
    {
        const int mv=gap>2.6f?pick_move(w,gap,0):-1;
        if(mv>=0&&(CP_COMBAT_MOVES[mv].flags&(CB_F_DASH|CB_F_RANGED))&&(rnd(b)%4)==0){in_attack(in,w->active+1,mv);return;}
    }
    if(b->strafe_t--<=0){b->strafe_t=15+(int)(rnd(b)%16);b->strafe_dir=(rnd(b)&1)?1:-1;}
    if(gap>3.2f)in_heading(in,w,w->active,0.6f,0.8f*(float)b->strafe_dir,0);
    else in_heading(in,w,w->active,0,(float)b->strafe_dir,0);
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* one fight                                                                                                                                  */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
#define MAX_TICKS 1000          /* 100 s: the 90 s limit is read against this */
typedef struct {
    int outcome;                /* 0 timeout, 1 win, 2 death, 3 fled (the player, or the foe ran off), 4 escaped (no fight at the end) */
    int contact_tick,end_tick,dur;      /* contact = first tick of a fight; dur = end - contact */
    int hits_given,hits_taken;float dmg_given,dmg_taken;
    double gap_sum;int gap_n;float gap_min;
    int winds,wind_ticks,wind_faced,wind_visible;
    int stuck;
    int ep_n,ep_flag,ep_push,ep_back,ep_over,ep_flee,ep_fear,ep_dodge,ep_step;   /* attack-order episodes; flagged (gap grew, no damage, foe not running away); by cause; ep_flee = the foe was fleeing (not the bug) */
    int moves_started;
    int mf_ticks,mf_over,mf_gaps,mf_max,mf_joined,mf_left;   /* CR-1 multi-fighter fights: fight ticks, ticks with more than 2 wind-ups on the player, wind-up starts closer than 0.4 s, most foes at once, joins, leaves */
    float foe_loss;             /* combat grid: hp the foes lost over the run (hits, bleed and burn) */
    int st_mask;                /* combat grid: statuses seen on the foe after the player's hits (1 stun, 2 bleed, 4 slow, 8 fear, 16 burn) */
    int hits_flee,fl_orders,fl_hit,flee_ticks;   /* play-1128 00ee08: hits the player landed on a fleeing foe; attack orders given while the foe fled, and how many of them hit; ticks the foe fled */
    uint64_t hash;
} Run;
typedef struct { float px,py,fx,fy;int n,hits,guard; } StuckWatch;
typedef struct { int open,start_tick,started_move,moved_done,foe_fled,p_feared,foe_dodged,foe_stepped;float gap0,foe_x0,foe_z0,pl_x0,pl_z0;float dmg;int foe_id; } Ep;

static void ep_close(Run *r,Ep *e,const CpStageWorld *w){
    if(!e->open)return;
    e->open=0;
    r->ep_n++;
    if(e->foe_fled){r->fl_orders++;if(e->dmg>0.f)r->fl_hit++;}
    if(e->dmg>0.f||w->active<0)return;
    const float gap1=surf_gap(w),grow=gap1-e->gap0;
    if(grow<1.0f)return;
    if(e->foe_fled){r->ep_flee++;return;}
    if(e->p_feared){r->ep_fear++;return;}      /* a roar made the player run (fear status): the control move working, not a push */
    if(e->foe_dodged){r->ep_dodge++;return;}
    if(e->foe_stepped){r->ep_step++;return;}   /* the foe was strafing or stepping back (the face-off spacing, the hurt retreat): it left, nothing pushed it */   /* the foe's dodge or lunge took it out of reach: a miss, not a push */      /* the foe ran away on its own order: the gap grew because it fled */
    r->ep_flag++;
    const CpCombatCreature *a=&w->combat.c[0],*c=&w->combat.c[1];
    /* the foe's displacement away from where the player was, and the player's own displacement away from the foe */
    float ux=e->foe_x0-e->pl_x0,uy=e->foe_z0-e->pl_z0;const float l=hypotf(ux,uy);if(l>1e-4f){ux/=l;uy/=l;}
    const float foe_away=(c->x-e->foe_x0)*ux+(c->y-e->foe_z0)*uy;
    const float pl_away=-((a->x-e->pl_x0)*ux+(a->y-e->pl_z0)*uy);
    if(getenv("FM_WHY"))fprintf(stderr,"flag: grow %.2f foe_away %.2f pl_away %.2f foe move %d verb %d fo_mode %d kb %.2f,%.2f hurt %d | me move %d\n",grow,foe_away,pl_away,c->move,c->verb,c->fo_mode,c->kbx,c->kby,c->hurt_t,a->move);
    if(foe_away>=0.5f*grow)r->ep_push++;
    else if(pl_away>=0.5f*grow)r->ep_back++;
    else r->ep_over++;
}

static void run_fight(const Fight *f,int bot,uint32_t seed,Run *r,int trace){
    static CpStageWorld W;
    memset(r,0,sizeof *r);r->gap_min=1e9f;r->contact_tick=-1;
    if(build_fight(&W,f,seed)){r->outcome=-1;return;}
    PBot b;memset(&b,0,sizeof b);b.kind=bot;b.rs=seed*2654435761u+(uint32_t)bot*977u+13u;b.last_wind_tick=-99;
    Ep ep;memset(&ep,0,sizeof ep);
    StuckWatch sw;memset(&sw,0,sizeof sw);
    int prev_move=CB_MOVE_NONE,prev_foe_move=CB_MOVE_NONE,prev_foe_phase=0,prev_tok=0;
    int ended=0,away_ticks=0;
    for(int t=0;t<MAX_TICKS&&!ended;t++){
        CpStageInput in;int run=0;
        if(G_RECIPE){
            W.recipes.state=CP_RECIPE_KNOWN;W.recipes.calcium=100;
            if(W.loadout.slot[3]>=0&&CP_COMBAT_MOVES[W.loadout.slot[3]].role!=CB_ROLE_SIGNATURE)W.loadout.slot[3]=CB_MOVE_NONE;
            W.loadout.known|=1u<<CB_SPINE_VOLLEY;W.loadout.sig_slot=3;W.loadout.slot[3]=CB_SPINE_VOLLEY;
            if(W.active>=0)W.combat.c[0].calcium=100;
        }
        bot_input(&b,&W,f->n_foes,&in,&run);
        const int was_active=W.active>=0;
        const int ordered_attack=in.verb==CP_STAGE_ATTACK;
        cp_stage_set_run(&W,run);
        const uint32_t ev0=W.ev_total;
        const int foe_fleeing=W.active>=0&&(W.combat.c[1].verb==CB_V_FLEE||W.combat.c[1].fo_mode==CB_FO_FLEE);
        cp_stage_step(&W,&in);
        if(foe_fleeing)r->flee_ticks++;
        float dealt=0;
        for(uint32_t e=ev0;e<W.ev_total;e++){
            const CpStageEvent *ev=&W.events[e%CP_STAGE_MAX_EVENTS];
            if(ev->type==CP_STAGE_EV_FOE_JOINED)r->mf_joined++;
            if(ev->type==CP_STAGE_EV_FOE_LEFT)r->mf_left++;
            if(ev->type==CP_STAGE_EV_HIT){
                if(ev->by==0){r->hits_given++;r->dmg_given+=ev->value;dealt+=ev->value;if(foe_fleeing)r->hits_flee++;}
                else if(ev->target==0){r->hits_taken++;r->dmg_taken+=ev->value;}
            }
        }
        if(dealt>0.f&&W.active>=0){
            const CpCombatCreature *fc=&W.combat.c[1];
            if(fc->stun_t)r->st_mask|=1;
            if(fc->bleed_t)r->st_mask|=2;
            if(fc->slow_t)r->st_mask|=4;
            if(fc->fear_t)r->st_mask|=8;
            if(fc->burn_t)r->st_mask|=16;
        }
        if(W.active>=0){
            if(r->contact_tick<0)r->contact_tick=t;
            const CpCombatCreature *a=&W.combat.c[0],*c=&W.combat.c[1];
            const float gap=surf_gap(&W);
            r->gap_sum+=gap;r->gap_n++;if(gap<r->gap_min)r->gap_min=gap;
            /* tells: every wind-up of the foe, its length and whether the player faced it */
            if(c->move>=0&&c->phase==CB_PH_WINDUP&&(prev_foe_move!=c->move||prev_foe_phase!=CB_PH_WINDUP)&&!(CP_COMBAT_MOVES[c->move].flags&(CB_F_SELF|CB_F_GUARD))){
                r->winds++;r->wind_ticks+=c->plen;
                const float dx=c->x-a->x,dy=c->y-a->y,dl=hypotf(dx,dy);
                const int faced=dl>1e-3f&&(a->fx*dx+a->fy*dy)/dl>0.5f;
                if(faced)r->wind_faced++;
                if(faced&&c->plen>=3)r->wind_visible++;
            }
            prev_foe_move=c->move;prev_foe_phase=c->phase;
            if(W.fight.used){   /* CR-1: the pile-on and the tell spacing, read from the combat world */
                int on=0,foes=0;
                for(int ci=1;ci<W.combat.n;ci++){
                    const CpCombatCreature *o=&W.combat.c[ci];
                    if(!o->alive||o->team!=1)continue;
                    foes++;
                    if(o->phase==CB_PH_WINDUP&&o->move>=0&&!(CP_COMBAT_MOVES[o->move].flags&(CB_F_SELF|CB_F_GUARD))&&o->verb_target==0)on++;
                }
                r->mf_ticks++;if(on>2)r->mf_over++;if(foes>r->mf_max)r->mf_max=foes;
                if(W.combat.tok_last[0]&&W.combat.tok_last[0]!=prev_tok){if(prev_tok&&W.combat.tok_last[0]-prev_tok<CB_TOK_SPACING)r->mf_gaps++;prev_tok=W.combat.tok_last[0];}
            }
            /* the owner's bug: an attack order (the standing ATTACK of the arena) that ends with the gap grown and no damage dealt */
            const int p_attacking=ordered_attack&&was_active;
            if(p_attacking&&!ep.open){
                memset(&ep,0,sizeof ep);ep.open=1;ep.start_tick=t;ep.gap0=gap;
                ep.foe_x0=c->x;ep.foe_z0=c->y;ep.pl_x0=a->x;ep.pl_z0=a->y;
            }
            if(ep.open){
                ep.dmg+=dealt;
                if(c->verb==CB_V_FLEE||c->fo_mode==CB_FO_FLEE)ep.foe_fled=1;
                if(a->fear_t>0)ep.p_feared=1;
                if(c->verb==CB_V_MOVE)ep.foe_stepped=1;
                if(c->move>=0&&(CP_COMBAT_MOVES[c->move].flags&CB_F_DASH))ep.foe_dodged=1;
                if(a->move>=0&&prev_move!=a->move&&!(CP_COMBAT_MOVES[a->move].flags&CB_F_SELF)){ep.started_move=1;r->moves_started++;}
                const int move_done=ep.started_move&&a->move<0&&a->phase==CB_PH_IDLE;
                if(!p_attacking||move_done||t-ep.start_tick>=30||dealt>0.f)ep_close(r,&ep,&W);
            }
            prev_move=a->move;
            /* stuck (plan 12.5): in 5 s of a fight nobody moved 0.5 m, nobody was hit and nobody was guarding */
            if(sw.n==0){sw.px=a->x;sw.py=a->y;sw.fx=c->x;sw.fy=c->y;sw.hits=r->hits_given+r->hits_taken;sw.guard=0;}
            if(a->move==CB_GUARD||a->move==CB_CURL_UP||c->move==CB_GUARD||c->move==CB_CURL_UP)sw.guard=1;
            if(++sw.n>=50){
                if(!sw.guard&&hypotf(a->x-sw.px,a->y-sw.py)<0.5f&&hypotf(c->x-sw.fx,c->y-sw.fy)<0.5f&&sw.hits==r->hits_given+r->hits_taken)r->stuck++;
                sw.n=0;
            }
        }else if(ep.open)ep_close(r,&ep,&W);
        if(trace){
            const CpCombatCreature *a=&W.combat.c[0],*c=&W.combat.c[1];
            printf("t%3d act %d  gap %.2f  me %d/%d hp %.0f  foe %d/%d hp %.0f  in %d mv %d  hits %d/%d err %d\n",t,W.active,W.active>=0?surf_gap(&W):world_gap(&W,0),
                W.active>=0?a->move:-9,W.active>=0?a->phase:-1,W.active>=0?a->hp:W.player.hp,W.active>=0?c->move:-9,W.active>=0?c->phase:-1,W.active>=0?c->hp:W.wild[0].hp,
                in.verb,in.move,r->hits_given,r->hits_taken,W.last_error);
        }
        if(was_active&&W.active<0){
            if(W.player.hp<=0||W.outcome==CP_STAGE_DEATH){r->outcome=2;ended=1;}      /* a double KO is a death */
            else if(W.outcome==CP_STAGE_VICTORY){r->outcome=1;ended=1;}
            else if(W.outcome==CP_STAGE_FLED){
                int by_player=0;
                for(uint32_t e=ev0;e<W.ev_total;e++){const CpStageEvent *ev=&W.events[e%CP_STAGE_MAX_EVENTS];if(ev->type==CP_STAGE_EV_FLED&&ev->by==0)by_player=1;}
                if(by_player){r->outcome=3;ended=1;}       /* the player left; a wild creature that ran off is chased again */
            }
        }
        if(!ended&&W.player.hp<=0){r->outcome=2;ended=1;}
        {
            int all_dead=1;for(int i=0;i<f->n_foes;i++)if(!W.wild[i].dead)all_dead=0;
            if(!ended&&all_dead&&W.active<0&&W.player.hp>0){r->outcome=1;ended=1;}
        }
        /* an escape: no fight, the nearest foe far away for 5 s */
        if(!ended&&r->contact_tick>=0&&W.active<0){
            const int n=nearest_foe(&W,f->n_foes);
            if(n>=0&&hypotf(W.wild[n].x-W.player.x,W.wild[n].z-W.player.z)>24.f){if(++away_ticks>=50){r->outcome=4;ended=1;}}else away_ticks=0;
        }
        else if(!ended&&r->contact_tick<0&&bot==B_ESCAPE){
            const int n=nearest_foe(&W,f->n_foes);
            if(n>=0&&hypotf(W.wild[n].x-W.player.x,W.wild[n].z-W.player.z)>30.f){if(++away_ticks>=50){r->outcome=4;ended=1;}}else away_ticks=0;
        }
        if(ended)r->end_tick=t+1;
    }
    if(!ended){r->end_tick=MAX_TICKS;r->outcome=0;}
    if(ep.open)ep_close(r,&ep,&W);
    r->dur=r->contact_tick>=0?r->end_tick-r->contact_tick:0;
    for(int i=0;i<f->n_foes;i++){const float h=W.wild[i].dead?0.f:fmaxf(0.f,W.wild[i].hp);r->foe_loss+=f->foe[i].prof.hp-h;}
    r->hash=W.hash;
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* a scenario: 4 bots x seeds, the drops, the tier                                                                                            */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
typedef struct {
    int runs[B_COUNT],wins[B_COUNT],deaths[B_COUNT],escapes[B_COUNT];
    double dur_sum[B_COUNT];int dur_n[B_COUNT];
    int contact[B_COUNT],short_fights[B_COUNT],long_fights[B_COUNT],stuck[B_COUNT];
    int dur_med[B_COUNT];
    long hits_given[B_COUNT],hits_taken[B_COUNT];double dmg_given[B_COUNT],dmg_taken[B_COUNT];
    double gap_sum[B_COUNT];long gap_n[B_COUNT];float gap_min[B_COUNT];
    long winds[B_COUNT],wind_ticks[B_COUNT],wind_faced[B_COUNT],wind_visible[B_COUNT];
    long ep_n[B_COUNT],ep_flag[B_COUNT],ep_push[B_COUNT],ep_back[B_COUNT],ep_over[B_COUNT],ep_flee[B_COUNT],ep_fear[B_COUNT],ep_dodge[B_COUNT],ep_step[B_COUNT];int runs_with_flag[B_COUNT];
    long hits_flee[B_COUNT],fl_orders[B_COUNT],fl_hit[B_COUNT],flee_ticks[B_COUNT];
    long mf_ticks[B_COUNT],mf_over[B_COUNT],mf_gaps[B_COUNT],mf_joined[B_COUNT],mf_left[B_COUNT];int mf_max[B_COUNT];
    uint64_t hash;
} Stats;
typedef struct {
    char drop[24];          /* "" or no_contact, under_3s, over_90s, stuck */
    char measured[16];
    double win[B_COUNT],gap_skill;
    double med_s,escape_pct;
} Verdict;
static void stats_add(Stats *s,int bt,const Run *r){
    s->hash=s->hash*1099511628211ULL^r->hash;
    s->runs[bt]++;
    if(r->outcome==1)s->wins[bt]++;
    if(r->outcome==2)s->deaths[bt]++;
    if(r->outcome==4||(r->outcome==3&&bt==B_ESCAPE))s->escapes[bt]++;
    if(r->contact_tick>=0&&r->contact_tick<=200)s->contact[bt]++;
    if(r->contact_tick>=0){
        s->dur_sum[bt]+=r->dur;s->dur_n[bt]++;
        if(r->dur<30&&r->outcome!=0)s->short_fights[bt]++;
        if(r->dur>900)s->long_fights[bt]++;
    }
    if(r->stuck)s->stuck[bt]++;
    s->hits_given[bt]+=r->hits_given;s->hits_taken[bt]+=r->hits_taken;s->dmg_given[bt]+=r->dmg_given;s->dmg_taken[bt]+=r->dmg_taken;
    s->gap_sum[bt]+=r->gap_sum;s->gap_n[bt]+=r->gap_n;if(r->gap_min<s->gap_min[bt])s->gap_min[bt]=r->gap_min;
    s->winds[bt]+=r->winds;s->wind_ticks[bt]+=r->wind_ticks;s->wind_faced[bt]+=r->wind_faced;s->wind_visible[bt]+=r->wind_visible;
    s->ep_n[bt]+=r->ep_n;s->ep_flag[bt]+=r->ep_flag;s->ep_push[bt]+=r->ep_push;s->ep_back[bt]+=r->ep_back;s->ep_over[bt]+=r->ep_over;s->ep_flee[bt]+=r->ep_flee;s->ep_fear[bt]+=r->ep_fear;s->ep_dodge[bt]+=r->ep_dodge;s->ep_step[bt]+=r->ep_step;
    s->hits_flee[bt]+=r->hits_flee;s->fl_orders[bt]+=r->fl_orders;s->fl_hit[bt]+=r->fl_hit;s->flee_ticks[bt]+=r->flee_ticks;
    s->mf_ticks[bt]+=r->mf_ticks;s->mf_over[bt]+=r->mf_over;s->mf_gaps[bt]+=r->mf_gaps;s->mf_joined[bt]+=r->mf_joined;s->mf_left[bt]+=r->mf_left;if(r->mf_max>s->mf_max[bt])s->mf_max[bt]=r->mf_max;
    if(r->ep_flag)s->runs_with_flag[bt]++;
}
static int cmp_int(const void *a,const void *b){return *(const int *)a-*(const int *)b;}
static void medians(Stats *s,int bt,const int *durs,int nd){
    int *c=malloc((size_t)(nd?nd:1)*sizeof(int));memcpy(c,durs,(size_t)nd*sizeof(int));
    if(nd){qsort(c,(size_t)nd,sizeof(int),cmp_int);s->dur_med[bt]=c[nd/2];}
    free(c);
}
static void stats_init(Stats *s){memset(s,0,sizeof *s);for(int bt=0;bt<B_COUNT;bt++)s->gap_min[bt]=1e9f;}
static void run_scenario(const Fight *f,int seeds,Stats *s){
    stats_init(s);
    for(int bt=0;bt<B_COUNT;bt++){
        int *durs=calloc((size_t)seeds,sizeof(int));int nd=0;
        for(int k=0;k<seeds;k++){
            Run r;run_fight(f,bt,(uint32_t)(k+1),&r,0);
            stats_add(s,bt,&r);
            if(r.contact_tick>=0)durs[nd++]=r.dur;
        }
        medians(s,bt,durs,nd);
        free(durs);
    }
}
static double pct(int a,int b){return b?100.0*a/b:0.0;}
/* The drops (plan 12.5), read on the decent bot's runs: the median fight and the share of runs with contact. */
static void judge(const Fight *f,const Stats *s,Verdict *v){
    memset(v,0,sizeof *v);
    for(int b=0;b<B_COUNT;b++)v->win[b]=pct(s->wins[b],s->runs[b]);
    v->gap_skill=v->win[B_SKILLED]-v->win[B_MASHER];
    v->escape_pct=pct(s->escapes[B_ESCAPE],s->runs[B_ESCAPE]);
    v->med_s=s->dur_med[B_DECENT]/10.0;
    const int n=s->runs[B_DECENT];
    if(pct(s->contact[B_DECENT],n)<50.0&&pct(s->contact[B_MASHER],s->runs[B_MASHER])<50.0)snprintf(v->drop,sizeof v->drop,"no_contact");
    else if(s->dur_n[B_DECENT]&&s->dur_med[B_DECENT]<30)snprintf(v->drop,sizeof v->drop,"under_3s");
    else if(pct(s->stuck[B_DECENT],n)>=25.0)snprintf(v->drop,sizeof v->drop,"stuck");
    else if(s->dur_n[B_DECENT]&&(s->dur_med[B_DECENT]>900||pct(s->long_fights[B_DECENT],s->dur_n[B_DECENT])>50.0))snprintf(v->drop,sizeof v->drop,"over_90s");
    /* the measured tier from the numbers (A194) */
    if(v->win[B_DECENT]<=10.0&&v->escape_pct>=70.0)snprintf(v->measured,sizeof v->measured,"must_flee");
    else if(v->win[B_SKILLED]>=75.0&&v->win[B_MASHER]<=35.0&&v->gap_skill>=40.0)snprintf(v->measured,sizeof v->measured,"hard");
    else if(v->win[B_DECENT]>=85.0)snprintf(v->measured,sizeof v->measured,"easy");
    else if(v->win[B_DECENT]>=55.0&&v->win[B_DECENT]<=75.0)snprintf(v->measured,sizeof v->measured,"fair");
    else snprintf(v->measured,sizeof v->measured,"none");
}
/* The checks of the intended tier (A194): empty when the numbers sit inside the tier. */
static void flag_text(const Fight *f,const Verdict *v,char *out,size_t cap){
    out[0]=0;
    char tmp[120];
#define ADD(...) do{snprintf(tmp,sizeof tmp,__VA_ARGS__);if(out[0])strncat(out,"; ",cap-strlen(out)-1);strncat(out,tmp,cap-strlen(out)-1);}while(0)
    if(!strcmp(f->tier,"easy")){
        if(v->win[B_DECENT]<85.0||v->win[B_DECENT]>95.0)ADD("decent win %.0f%% (easy 85-95)",v->win[B_DECENT]);
        if(v->med_s>25.0)ADD("median fight %.0f s (easy up to 25 s)",v->med_s);
    }
    else if(!strcmp(f->tier,"fair")){if(v->win[B_DECENT]<55.0||v->win[B_DECENT]>75.0)ADD("decent win %.0f%% (fair 55-75)",v->win[B_DECENT]);}
    else if(!strcmp(f->tier,"hard")){
        if(v->win[B_SKILLED]<75.0)ADD("skilled win %.0f%% (hard needs 75+)",v->win[B_SKILLED]);
        if(v->win[B_MASHER]>35.0)ADD("masher win %.0f%% (hard needs 35 or less)",v->win[B_MASHER]);
        if(v->gap_skill<40.0)ADD("skill gap %.0f points (hard needs 40+)",v->gap_skill);
    }
    else if(!strcmp(f->tier,"must_flee")){
        if(v->win[B_DECENT]>10.0)ADD("decent win %.0f%% (must flee: 10 or less)",v->win[B_DECENT]);
        if(v->escape_pct<70.0)ADD("escape %.0f%% (must flee: 70+)",v->escape_pct);
    }
#undef ADD
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* social scenarios: the song arena                                                                                                          */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
typedef struct {
    int act_bonded;char act_reason[12];       /* the befriend step */
    char result[10],reason[12];               /* the end of the chain: bonded/joined/refused + why */
    int ticks,contact,stuck,fight,phrase_seen;
    int joined_events;
    uint64_t hash;
} SRun;
static void s_reason(char *dst,const char *r){snprintf(dst,12,"%s",r);}
static CpStageWorld SW;
static void s_step(CpStageWorld *w,const CpStageInput *in,int *tick){cp_stage_step(w,in);(*tick)++;}
static int s_events(CpStageWorld *w,uint32_t *seen,int type,int by){
    int n=0;
    for(;*seen<w->ev_total;(*seen)++){
        const CpStageEvent *e=&w->events[*seen%CP_STAGE_MAX_EVENTS];
        if(e->type==type&&(by<0||e->by==by))n++;
    }
    return n;
}
static int walk_to(CpStageWorld *w,float x,float z,int gait_run,int *tick,int maxt,float *moved,int *stuck){
    /* GO to (x,z): walk gait or run gait; returns 1 when reached. Tracks "stuck": under 0.5 m in 5 s while the order stands. */
    float px=w->player.x,pz=w->player.z;int quiet=0;
    for(int t=0;t<maxt;t++){
        CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_GO;in.x=x;in.z=z;
        cp_stage_set_run(w,gait_run);cp_stage_set_walk(w,!gait_run);
        s_step(w,&in,tick);
        if(w->active>=0)return -1;
        if(hypotf(w->player.x-x,w->player.z-z)<0.8f)return 1;
        if(t%50==49){if(hypotf(w->player.x-px,w->player.z-pz)<0.5f)quiet++;px=w->player.x;pz=w->player.z;}
    }
    if(quiet)*stuck=1;
    (void)moved;
    return 0;
}
static void run_social(const Social *c,uint32_t seed,SRun *r){
    CpStageWorld *w=&SW;
    memset(r,0,sizeof *r);
    CpStageSetup su;cp_stage_setup_default(&su,seed);
    su.terrain=CP_STAGE_FLAT;su.start_clock=6000;su.n=1;
    cp_combat_profile_default(&su.player);
    {CpCombatProfile pp;player_body(&pp,"starter");su.player=pp;}
    su.wild[0]=(CpStageSpawn){.x=0,.z=12,.home_x=0,.home_z=12,.species=c->species_id,.bot=-1,.profile=CP_STAGE_SPECIES[c->species_id].profile};
    add_wall(&su);
    add_family(&su,c->family+c->kin,&su.player);
    if(cp_stage_reset(w,&su)){snprintf(r->result,sizeof r->result,"error");return;}
    {CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_SONG_CALM,0,0,0};cp_stage_debug(w,&d);}
    if(!strcmp(c->method,"gift"))cp_stage_social_give(w,c->gift_item,8);
    uint32_t seen=w->ev_total;
    int tick=0;
    const float tx=0.f,tz=12.f;
    const int run_gait=!strcmp(c->approach,"run");
    const int echo=!strcmp(c->method,"echo");
    /* approach: song range is 10 m (stop 8 m short), a gift needs 2 m */
    const float stop=echo?8.f:2.0f;
    int rc=walk_to(w,tx,tz-stop,run_gait,&tick,400,NULL,&r->stuck);
    if(rc<0){r->fight=1;}
    {
        const float d=hypotf(w->wild[0].x-w->player.x,w->wild[0].z-w->player.z);
        if(d<=12.f)r->contact=1;
        if(rc==0&&d>14.f){r->contact=0;}
    }
    /* settle: the walker slows to a stop; a runner has run into song range, so a scare has been seen */
    cp_stage_set_run(w,0);cp_stage_set_walk(w,1);
    for(int i=0;i<6&&!r->fight;i++){CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_WAIT;s_step(w,&in,&tick);if(w->active>=0)r->fight=1;}
    if(!strcmp(c->approach,"bite")&&!r->fight){
        /* a bite order at the creature for two ticks, then the player stands down */
        for(int i=0;i<2;i++){CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_ATTACK;in.target=1;in.move=CB_BITE;s_step(w,&in,&tick);}
        {CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_WAIT;s_step(w,&in,&tick);}
        if(w->active>=0)r->fight=1;
    }
    /* the befriend step */
    int act_done=0;
    if(!r->fight){
        if(echo){
            CpStageInput on;memset(&on,0,sizeof on);on.verb=CP_STAGE_NOTE;on.move=-1;on.dir=1;
            cp_stage_order(w,&on);
            int pressed[CP_SONG_MAXN];memset(pressed,0,sizeof pressed);
            int last_phrase=0;
            for(int t=0;t<500&&!act_done;t++){
                CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_WAIT;
                cp_stage_set_run(w,0);cp_stage_set_walk(w,1);
                const CpStageSong *sg=&w->song;
                int press=-1,dir=0;
                if(sg->phase!=CP_SONG_IDLE&&sg->singer>=0){
                    if(sg->phrase_n!=last_phrase){last_phrase=sg->phrase_n;memset(pressed,0,sizeof pressed);}
                    for(int k=0;k<sg->n;k++)if(!pressed[k]&&!sg->judge[k]&&(int)((w->tick+1))==sg->at_ms[k]/100){pressed[k]=1;press=sg->lane[k];dir=sg->at_ms[k]%100;break;}
                }
                if(sg->phrase_n>0)r->phrase_seen=1;
                if(press>=0){CpStageInput n;memset(&n,0,sizeof n);n.verb=CP_STAGE_NOTE;n.move=press;n.dir=dir;cp_stage_order(w,&n);}
                s_step(w,&in,&tick);
                if(w->active>=0){r->fight=1;break;}
                if(w->social.c[0].bonded){r->act_bonded=1;act_done=1;}
                else if(w->song.fleeing){s_reason(r->act_reason,"scared");act_done=1;}
                else if(t>=300&&!r->phrase_seen){s_reason(r->act_reason,"no_voice");act_done=1;}
            }
            if(!act_done&&!r->fight)s_reason(r->act_reason,r->phrase_seen?"timeout":"no_voice");
            {CpStageInput off;memset(&off,0,sizeof off);off.verb=CP_STAGE_NOTE;off.move=-1;off.dir=0;cp_stage_order(w,&off);}
        }else{
            for(int g=0;g<8&&!act_done;g++){
                CpStageInput in;memset(&in,0,sizeof in);in.verb=CP_STAGE_GIFT;in.target=1;in.move=c->gift_item;
                const int orc=cp_stage_order(w,&in);
                if(orc){
                    s_reason(r->act_reason,orc==CP_STAGE_ERR_REFUSES?"hostile":"no_gift");act_done=1;break;
                }
                for(int t=0;t<40&&w->order.verb==CP_STAGE_GIFT;t++){cp_stage_set_walk(w,1);s_step(w,NULL,&tick);if(w->active>=0){r->fight=1;break;}}
                if(r->fight)break;
                if(w->social.c[0].bonded){r->act_bonded=1;act_done=1;}
                else if(w->wild[0].returning||hypotf(w->wild[0].x-w->player.x,w->wild[0].z-w->player.z)>8.f){s_reason(r->act_reason,"scared");act_done=1;}
            }
            if(!act_done&&!r->fight)s_reason(r->act_reason,"timeout");
        }
    }
    if(r->fight){s_reason(r->act_reason,!strcmp(c->approach,"bite")?"fight":"hostile");}
    else if(!r->act_bonded&&!r->act_reason[0])s_reason(r->act_reason,"scared");
    /* a refused befriend step ends the chain, except for kin (U on your own kin needs no song or gift) */
    const int kin=!strcmp(c->recruit,"kin");
    if(!r->act_bonded&&(!kin||r->fight)){
        snprintf(r->result,sizeof r->result,"refused");s_reason(r->reason,r->act_reason);
        r->ticks=tick;r->hash=cp_stage_hash(w);
        return;
    }
    /* the recruit step */
    CpStageInput u;memset(&u,0,sizeof u);u.verb=CP_STAGE_RECRUIT;
    int joined=0,orc=0;
    s_events(w,&seen,CP_STAGE_EV_FRIEND_JOINED,-1);
    if(kin){
        const int kin_id=1+c->family+c->kin;       /* wild index 1 + 3 siblings = the 4th family member; id = index + 1 */
        walk_to(w,NEST_X,NEST_Z,0,&tick,400,NULL,&r->stuck);
        u.target=kin_id;
        orc=cp_stage_order(w,&u);s_step(w,NULL,&tick);
        joined=s_events(w,&seen,CP_STAGE_EV_FRIEND_JOINED,kin_id)>0;
    }else if(!strcmp(c->recruit,"bonded_nonkin")){
        u.target=1;orc=cp_stage_order(w,&u);s_step(w,NULL,&tick);
        joined=s_events(w,&seen,CP_STAGE_EV_FRIEND_JOINED,1)>0;
    }else{
        /* send one home (U on a pack member), then U on it again */
        u.target=2;orc=cp_stage_order(w,&u);s_step(w,NULL,&tick);
        const int left=s_events(w,&seen,CP_STAGE_EV_FRIEND_LEFT,2)>0;
        for(int i=0;i<10;i++)s_step(w,NULL,&tick);
        if(left){orc=cp_stage_order(w,&u);s_step(w,NULL,&tick);joined=s_events(w,&seen,CP_STAGE_EV_FRIEND_JOINED,2)>0;}
        else joined=0;
    }
    if(joined){snprintf(r->result,sizeof r->result,"joined");r->reason[0]=0;}
    else{
        snprintf(r->result,sizeof r->result,"refused");
        s_reason(r->reason,orc==CP_STAGE_ERR_PACK_FULL?"slots_full":orc==CP_STAGE_ERR_REFUSES?"not_bonded":orc==CP_STAGE_ERR_IN_FIGHT?"fight":orc==-2?"unreachable":"other");
    }
    r->ticks=tick;r->hash=cp_stage_hash(w);
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* output                                                                                                                                     */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
typedef struct { Fight f;Stats s;Verdict v;int ran; } FightRes;
typedef struct { Social c;int n,pass,act_pass;int sig[16];SRun last;char result[10],reason[12];int dropped;char drop[24];int under3,over90,stuck,nocontact,mismatch;double mean_s; } SocialRes;

static void jesc(FILE *o,const char *s){fputc('"',o);for(;*s;s++){if(*s=='"'||*s=='\\')fputc('\\',o);fputc(*s,o);}fputc('"',o);}
static void emit_bot(FILE *o,const Stats *s,int b,const Verdict *v){
    const int n=s->runs[b];
    fprintf(o,"\"%s\":{\"runs\":%d,\"win_pct\":%.1f,\"death_pct\":%.1f,\"escape_pct\":%.1f,\"median_fight_s\":%.1f,\"mean_fight_s\":%.1f,\"contact_pct\":%.1f,"
        "\"hits_given\":%.2f,\"hits_taken\":%.2f,\"dmg_given\":%.1f,\"dmg_taken\":%.1f,\"mean_gap_m\":%.2f,\"min_gap_m\":%.2f,"
        "\"windups\":%ld,\"windup_ticks_mean\":%.2f,\"windup_faced_pct\":%.1f,\"windup_visible_pct\":%.1f,"
        "\"attack_orders\":%ld,\"push_orders_foe_fleeing\":%ld,\"push_explained_fear\":%ld,\"push_explained_foe_dodge\":%ld,\"push_explained_foe_step\":%ld,\"push_orders\":%ld,\"push_foe\":%ld,\"push_player_back\":%ld,\"push_overshoot\":%ld,\"runs_with_push\":%d,\"hits_on_fleeing\":%ld,\"orders_on_fleeing\":%ld,\"orders_on_fleeing_hit\":%ld,\"fleeing_ticks\":%ld",
        BOT_NAME[b],n,v->win[b],pct(s->deaths[b],n),pct(s->escapes[b],n),s->dur_med[b]/10.0,s->dur_n[b]?s->dur_sum[b]/s->dur_n[b]/10.0:0.0,pct(s->contact[b],n),
        n?(double)s->hits_given[b]/n:0.0,n?(double)s->hits_taken[b]/n:0.0,n?s->dmg_given[b]/n:0.0,n?s->dmg_taken[b]/n:0.0,
        s->gap_n[b]?s->gap_sum[b]/(double)s->gap_n[b]:0.0,s->gap_min[b]>1e8f?0.0:(double)s->gap_min[b],
        s->winds[b],s->winds[b]?(double)s->wind_ticks[b]/(double)s->winds[b]:0.0,s->winds[b]?100.0*s->wind_faced[b]/(double)s->winds[b]:0.0,s->winds[b]?100.0*s->wind_visible[b]/(double)s->winds[b]:0.0,
        s->ep_n[b],s->ep_flee[b],s->ep_fear[b],s->ep_dodge[b],s->ep_step[b],s->ep_flag[b],s->ep_push[b],s->ep_back[b],s->ep_over[b],s->runs_with_flag[b],s->hits_flee[b],s->fl_orders[b],s->fl_hit[b],s->flee_ticks[b]);
    if(s->mf_ticks[b])fprintf(o,",\"multi\":{\"fight_ticks\":%ld,\"pile_over_2_pct\":%.2f,\"spacing_breaks\":%ld,\"max_foes\":%d,\"joins_per_run\":%.2f,\"leaves_per_run\":%.2f}",s->mf_ticks[b],100.0*(double)s->mf_over[b]/(double)s->mf_ticks[b],s->mf_gaps[b],s->mf_max[b],(double)s->mf_joined[b]/n,(double)s->mf_left[b]/n);
    fputc('}',o);
}
static int push_scenario(const Stats *s){   /* the owner's bug shows in this scenario: attack orders that ended with the gap grown and no damage */
    long flag=0;int runs=0,n=0;
    for(int b=0;b<B_ESCAPE;b++){flag+=s->ep_flag[b];runs+=s->runs_with_flag[b];n+=s->runs[b];}
    return flag>0&&runs*10>=n;      /* at least 10 % of the runs of the three attacking bots */
}
static void write_json(const char *path,FightRes *fr,int nf,SocialRes *sr,int ns,int seeds_override,double secs){
    FILE *o=fopen(path,"w");if(!o){perror(path);exit(2);}
    fprintf(o,"{\n \"format\":\"primigenia.fight-matrix.prepass/1\",\"tick_hz\":10,\"max_fight_s\":100,\"seeds_per_bot\":%d,\"run_seconds\":%.1f,\n \"fight\":[\n",seeds_override,secs);
    for(int i=0;i<nf;i++){
        FightRes *r=&fr[i];
        fprintf(o,"  {\"id\":");jesc(o,r->f.id);fprintf(o,",\"title\":");jesc(o,r->f.title);fprintf(o,",\"intended_tier\":\"%s\",\"standin\":%s",r->f.tier,r->f.standin?"true":"false");
        if(!r->ran){
            fprintf(o,",\"status\":\"needs_c\",\"needs_c\":");jesc(o,r->f.needs_c);fprintf(o,"}%s\n",i+1<nf?",":"");continue;
        }
        char fl[240];flag_text(&r->f,&r->v,fl,sizeof fl);
        const int dropped=r->v.drop[0]!=0;
        fprintf(o,",\"status\":\"%s\",\"drop_reason\":\"%s\",\"measured_tier\":\"%s\",\"tier_ok\":%s,\"tier_flags\":",dropped?"dropped":"ok",r->v.drop,r->v.measured,fl[0]?"false":"true");jesc(o,fl);
        fprintf(o,",\"skill_gap\":%.1f,\"escape_pct\":%.1f,\"median_fight_s\":%.1f,\"push_instead_of_hit\":%s,\n   \"bots\":{",r->v.gap_skill,r->v.escape_pct,r->v.med_s,push_scenario(&r->s)?"true":"false");
        for(int b=0;b<B_COUNT;b++){if(b)fprintf(o,",");emit_bot(o,&r->s,b,&r->v);}
        fprintf(o,"}}%s\n",i+1<nf?",":"");
    }
    fprintf(o," ],\n \"social\":[\n");
    for(int i=0;i<ns;i++){
        SocialRes *r=&sr[i];
        fprintf(o,"  {\"id\":");jesc(o,r->c.id);fprintf(o,",\"title\":");jesc(o,r->c.title);
        fprintf(o,",\"expect\":{\"result\":\"%s\",\"reason\":\"%s\",\"act\":\"%s\",\"act_reason\":\"%s\"},\"got\":{\"result\":\"%s\",\"reason\":\"%s\",\"act_bonded\":%s,\"act_reason\":\"%s\"},",
            r->c.exp_result,r->c.exp_reason,r->c.exp_act,r->c.exp_act_reason,r->result,r->reason,r->last.act_bonded?"true":"false",r->last.act_reason);
        fprintf(o,"\"pass_pct\":%.1f,\"act_pass_pct\":%.1f,\"mean_s\":%.1f,\"status\":\"%s\",\"drop_reason\":\"%s\",\"mismatch\":%s}%s\n",
            pct(r->pass,r->n),pct(r->act_pass,r->n),r->mean_s,r->dropped?"dropped":"ok",r->drop,r->mismatch?"true":"false",i+1<ns?",":"");
    }
    fprintf(o," ]\n}\n");
    fclose(o);
}
static void write_md(const char *path,FightRes *fr,int nf,SocialRes *sr,int ns,int seeds,double secs){
    FILE *o=fopen(path,"w");if(!o){perror(path);exit(2);}
    int ran=0,drop=0,needs=0,tier_bad=0,push_sc=0,stand=0;long ep_flag_all=0,ep_all=0;int push_runs=0,runs_all=0;
    int by_cause[3]={0,0,0};long flee_all=0,fear_all=0,dodge_all=0,step_all=0,fl_ord=0,fl_hit=0,fl_hits=0,fl_ticks=0;
    for(int i=0;i<nf;i++){
        if(fr[i].f.standin)stand++;
        if(!fr[i].ran){needs++;continue;}
        ran++;
        if(fr[i].v.drop[0])drop++;
        char fl[240];flag_text(&fr[i].f,&fr[i].v,fl,sizeof fl);
        if(fl[0]&&!fr[i].v.drop[0])tier_bad++;
        if(push_scenario(&fr[i].s))push_sc++;
        for(int b=0;b<B_ESCAPE;b++){fl_ord+=fr[i].s.fl_orders[b];fl_hit+=fr[i].s.fl_hit[b];fl_hits+=fr[i].s.hits_flee[b];fl_ticks+=fr[i].s.flee_ticks[b];flee_all+=fr[i].s.ep_flee[b];fear_all+=fr[i].s.ep_fear[b];dodge_all+=fr[i].s.ep_dodge[b];step_all+=fr[i].s.ep_step[b];ep_flag_all+=fr[i].s.ep_flag[b];ep_all+=fr[i].s.ep_n[b];push_runs+=fr[i].s.runs_with_flag[b];runs_all+=fr[i].s.runs[b];
            by_cause[0]+=(int)fr[i].s.ep_push[b];by_cause[1]+=(int)fr[i].s.ep_back[b];by_cause[2]+=(int)fr[i].s.ep_over[b];}
    }
    fprintf(o,"# Fight matrix pre-pass (LL-2)\n\n");
    fprintf(o,"Made by `make fight-matrix` (apps/fight_matrix.c) on the C stage world: %d seeds per bot, 4 bots (masher, decent, skilled, escape), %.0f s on the CPU. "
        "Same orders as the arenas (standing ATTACK, face-off headings, dodges), no Godot. Scenarios: `data/fight-matrix/scenarios.json`. Machine-readable: `prepass.json`.\n\n",seeds,secs);
    fprintf(o,"## Summary\n\n");
    fprintf(o,"- Fight scenarios: **%d** (%d run on the C core, **%d need C**, %d carry a STAND-IN; up to 4 wild foes at once since CR-1).\n",nf,ran,needs,stand);
    fprintf(o,"- Dropped by the filters (never reach the owner): **%d** of %d.\n",drop,ran);
    fprintf(o,"- Tier mismatches among the %d kept: **%d**. A mismatch is reported, not tuned.\n",ran-drop,tier_bad);
    fprintf(o,"- **\"Attack pushes the foe away instead of hitting\"** (an attack order of the masher, decent or skilled bot that ends with the gap grown by 1 m or more and no damage dealt): "
        "**%d of %d** runnable fight scenarios show it in at least 10%% of the runs; %ld of %ld attack orders (%.1f%%) end that way, in %d of %d runs (%.1f%%). "
        "Cause by displacement: the foe moved away %d, the player moved away %d, overshoot or other %d. A further %ld orders also ended with the gap grown and no damage, but the foe was fleeing on its own order (chase-downs): not counted. Explained, not counted: %ld ended with the player feared by a roar (the control move working) %ld with the foe dodging or lunging out of reach (a miss) and %ld with the foe strafing or stepping back (face-off spacing, hurt retreat).\n",
        push_sc,ran,ep_flag_all,ep_all,ep_all?100.0*(double)ep_flag_all/(double)ep_all:0.0,push_runs,runs_all,runs_all?100.0*push_runs/runs_all:0.0,by_cause[0],by_cause[1],by_cause[2],flee_all,fear_all,dodge_all,step_all);
    fprintf(o,"- **Chasing a fleeing foe** (play-1128 note 00ee08; masher, decent, skilled): %ld attack orders were given while the foe fled; %ld of them (%.1f%%) landed damage; the player landed **%ld hits on fleeing foes** in %ld fleeing ticks (%.1f s per hit).\n",fl_ord,fl_hit,fl_ord?100.0*(double)fl_hit/(double)fl_ord:0.0,fl_hits,fl_ticks,fl_hits?(double)fl_ticks/10.0/(double)fl_hits:0.0);
    int s_ok=0,s_drop=0,s_mis=0;for(int i=0;i<ns;i++){if(sr[i].dropped)s_drop++;else if(sr[i].mismatch)s_mis++;else s_ok++;}
    fprintf(o,"- Social scenarios: **%d**; pass condition met in all seeds: %d; dropped: %d; result differs from the intended one: **%d**.\n\n",ns,s_ok,s_drop,s_mis);
    fprintf(o,"## Fight scenarios\n\n| id | title | intended | measured | decent | skilled | masher | gap | escape | median s | push %% runs | status | tier check |\n|---|---|---|---|---|---|---|---|---|---|---|---|---|\n");
    for(int i=0;i<nf;i++){
        const FightRes *r=&fr[i];
        char title[100];snprintf(title,sizeof title,"%s%s",r->f.standin?"**STAND-IN** ":"",r->f.title);
        if(!r->ran){fprintf(o,"| %s | %s | %s | - | - | - | - | - | - | - | - | **needs C** | %s |\n",r->f.id,title,r->f.tier,r->f.needs_c);continue;}
        char fl[240];flag_text(&r->f,&r->v,fl,sizeof fl);
        int fr_runs=0,nn=0;for(int b=0;b<B_ESCAPE;b++){fr_runs+=r->s.runs_with_flag[b];nn+=r->s.runs[b];}
        fprintf(o,"| %s | %s | %s | %s | %.0f%% | %.0f%% | %.0f%% | %.0f | %.0f%% | %.1f | %.0f%% | %s | %s |\n",r->f.id,title,r->f.tier,r->v.measured,r->v.win[B_DECENT],r->v.win[B_SKILLED],r->v.win[B_MASHER],
            r->v.gap_skill,r->v.escape_pct,r->v.med_s,pct(fr_runs,nn),r->v.drop[0]?r->v.drop:"ok",r->v.drop[0]?"dropped":fl[0]?fl:"ok");
    }
    fprintf(o,"\n## Distances, hits and tells (decent bot)\n\n| id | mean gap m | min gap m | hits given | hits taken | wind-ups | wind-up ticks | faced %% | visible %% |\n|---|---|---|---|---|---|---|---|---|\n");
    for(int i=0;i<nf;i++){
        const FightRes *r=&fr[i];if(!r->ran)continue;const Stats *s=&r->s;const int b=B_DECENT,n=s->runs[b];
        fprintf(o,"| %s | %.2f | %.2f | %.2f | %.2f | %ld | %.1f | %.0f | %.0f |\n",r->f.id,s->gap_n[b]?s->gap_sum[b]/(double)s->gap_n[b]:0.0,s->gap_min[b]>1e8f?0.0:(double)s->gap_min[b],
            n?(double)s->hits_given[b]/n:0.0,n?(double)s->hits_taken[b]/n:0.0,s->winds[b],s->winds[b]?(double)s->wind_ticks[b]/(double)s->winds[b]:0.0,
            s->winds[b]?100.0*s->wind_faced[b]/(double)s->winds[b]:0.0,s->winds[b]?100.0*s->wind_visible[b]/(double)s->winds[b]:0.0);
    }
    fprintf(o,"\n## Push instead of hit, per scenario (masher, decent, skilled)\n\n| id | attack orders | ended with no damage and the gap grown 1 m+ | foe moved away | player moved away | overshoot | runs with it | foe was fleeing (not counted) |\n|---|---|---|---|---|---|---|---|\n");
    for(int i=0;i<nf;i++){
        const FightRes *r=&fr[i];if(!r->ran)continue;
        long n=0,fl=0,pu=0,bk=0,ov=0,fe=0;int rw=0,rn=0;
        for(int b=0;b<B_ESCAPE;b++){n+=r->s.ep_n[b];fl+=r->s.ep_flag[b];pu+=r->s.ep_push[b];bk+=r->s.ep_back[b];ov+=r->s.ep_over[b];fe+=r->s.ep_flee[b];rw+=r->s.runs_with_flag[b];rn+=r->s.runs[b];}
        fprintf(o,"| %s | %ld | %ld | %ld | %ld | %ld | %d of %d | %ld |\n",r->f.id,n,fl,pu,bk,ov,rw,rn,fe);
    }
    fprintf(o,"\n## Chasing a fleeing foe, per scenario (masher, decent, skilled; only scenarios where a foe fled)\n\n| id | orders while the foe fled | of them with damage | hits on the fleeing foe | fleeing ticks | median fight s (decent) |\n|---|---|---|---|---|---|\n");
    for(int i=0;i<nf;i++){
        const FightRes *r=&fr[i];if(!r->ran)continue;
        long o1=0,h1=0,hf=0,ft=0;
        for(int b=0;b<B_ESCAPE;b++){o1+=r->s.fl_orders[b];h1+=r->s.fl_hit[b];hf+=r->s.hits_flee[b];ft+=r->s.flee_ticks[b];}
        if(!ft)continue;
        fprintf(o,"| %s | %ld | %ld | %ld | %ld | %.1f |\n",r->f.id,o1,h1,hf,ft,r->v.med_s);
    }
    {
        int any=0;
        for(int i=0;i<nf;i++)if(fr[i].ran&&fr[i].s.mf_ticks[B_DECENT])any=1;
        if(any){
            fprintf(o,"\n## Several wild fighters at once (CR-1; decent bot unless marked)\n\nOne fight, up to 4 foes (the group of the scenario), the player and its siblings. Pile-on: ticks with more than 2 wind-ups aimed at the player at once (plan 5.2: at most 1 %% of ticks). Spacing breaks: wind-up starts on the player closer than 0.4 s (must be 0). Joins and leaves are per run.\n\n| id | foes | most foes at once | pile-on over 2 %% of ticks | spacing breaks | joins | leaves | decent win | skilled win | masher win |\n|---|---|---|---|---|---|---|---|---|---|\n");
            for(int i=0;i<nf;i++){
                const FightRes *r=&fr[i];if(!r->ran||!r->s.mf_ticks[B_DECENT])continue;
                const Stats *s=&r->s;long ov=0,tk=0,gp=0;int mx=0;
                for(int b=0;b<B_COUNT;b++){ov+=s->mf_over[b];tk+=s->mf_ticks[b];gp+=s->mf_gaps[b];if(s->mf_max[b]>mx)mx=s->mf_max[b];}
                fprintf(o,"| %s | %d | %d | %.2f | %ld | %.2f | %.2f | %.0f%% | %.0f%% | %.0f%% |\n",r->f.id,r->f.n_foes,mx,tk?100.0*(double)ov/(double)tk:0.0,gp,
                    s->runs[B_DECENT]?(double)s->mf_joined[B_DECENT]/s->runs[B_DECENT]:0.0,s->runs[B_DECENT]?(double)s->mf_left[B_DECENT]/s->runs[B_DECENT]:0.0,r->v.win[B_DECENT],r->v.win[B_SKILLED],r->v.win[B_MASHER]);
            }
        }
    }
    fprintf(o,"\n## Social scenarios (song arena)\n\nPass condition: the chain ends as intended (bonded, joined, or refused with the right reason). Sequence: approach (walk, run, bite), befriend (echo song or gift), then U (kin, bonded non-kin, send home and recruit again). "
        "Only Rondo sings (stage_song.c); a gift has no key in the Godot arena yet, so gift scenarios are watch-only there.\n\n| id | scenario | intended | got | pass %% | act intended | act got | mean s | status |\n|---|---|---|---|---|---|---|---|---|\n");
    for(int i=0;i<ns;i++){
        const SocialRes *r=&sr[i];
        char exp[40],got[40],aexp[40],agot[40];
        snprintf(exp,sizeof exp,"%s%s%s",r->c.exp_result,r->c.exp_reason[0]?": ":"",r->c.exp_reason);
        snprintf(got,sizeof got,"%s%s%s",r->result,r->reason[0]?": ":"",r->reason);
        snprintf(aexp,sizeof aexp,"%s%s%s",r->c.exp_act,r->c.exp_act_reason[0]?": ":"",r->c.exp_act_reason);
        snprintf(agot,sizeof agot,"%s%s%s",r->last.act_bonded?"bonded":"refused",r->last.act_bonded?"":": ",r->last.act_bonded?"":r->last.act_reason);
        fprintf(o,"| %s | %s | %s | %s | %.0f%% | %s | %s | %.1f | %s |\n",r->c.id,r->c.title,exp,got,pct(r->pass,r->n),aexp,agot,r->mean_s,r->dropped?r->drop:r->mismatch?"differs":"ok");
    }
    fprintf(o,"\n## Notes\n\n- Bots: masher presses the first slot every tick; decent keeps the strike band, punishes recovery, dodges a visible wind-up 60%% of the time after 250 ms; skilled dodges 95%% after 150 ms, always punishes, retreats under 30%% hp; escape runs from tick 0.\n");
    fprintf(o,"- Drops: no contact in 20 s, median fight under 3 s or over 90 s, a foe idle and still for 5 s with the player far.\n- Intended tiers: Easy decent 85-95%% and short; Fair 55-75%%; Hard skilled 75%%+, masher 35%% or less, gap 40+; Must flee decent 10%% or less and escape 70%%+ (A194).\n");
    fclose(o);
}


/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* the combat grid (CR-0, docs/briefs/cr0-gallery.md, docs/plans/combat-roles.md 5.3): one column = one creature against every grid attack.       */
/* A cell: an attacker body with only that attack (plus dodge and guard) against the creature with its own card (its species AI), two bots     */
/* (decent, skilled) x N seeds. It reads the same world as the matrix, so a cell replays in the arena (`-- --arena=grid:ATTACK:CREATURE`).     */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
static void grid_player(CpCombatProfile *p,const J *body){
    cp_combat_profile_default(p);
    p->mouth=p->charge=p->spit=p->tail=0;p->guard=2;p->fire=0;
    memset(p->extra,0,sizeof p->extra);
    p->hp=100.f;p->stamina=100.f;p->speed=4.f;p->radius_cm=64;
    apply_parts(p,body);
}
typedef struct {
    int runs,contact,kills,hits,wins[2],n[2],st[5];
    double dmg,dmg_taken,loss;long ticks;
    int *kdur,nk;uint64_t hash;
} GCell;
static int grid_attack_on(const J *a){return jbool(a,"grid");}
static void grid_cell(const J *atk,const J *cr,int seeds,GCell *c,float *hp_out,int *rad_out){
    static Fight f;
    memset(&f,0,sizeof f);memset(c,0,sizeof *c);
    snprintf(f.id,sizeof f.id,"gc");f.n_foes=1;f.hp_share=1.f;f.seeds=seeds;
    snprintf(f.attack,sizeof f.attack,"grid");
    grid_player(&f.player,jget(atk,"body"));
    resolve_foe(&f.foe[0],cr,1.0f);
    f.foe[0].bot=(int)jnum(cr,"bot",-1);f.foe[0].x=0;f.foe[0].z=14;
    if(CP_STAGE_SPECIES[f.foe[0].species].activity!=CP_ACT_DIURNAL)f.clock=1;   /* a night creature is awake at midnight (clock 1 = 00:00:01; 0 means the default noon) */
    *hp_out=f.foe[0].prof.hp;*rad_out=f.foe[0].prof.radius_cm;
    G_HOLD=jbool(atk,"hold");G_RECIPE=jbool(atk,"recipe");
    if(G_RECIPE)f.player.carnivore=1;
    c->kdur=calloc((size_t)(2*seeds),sizeof(int));
    /* the neutral reference stands still, so a decent bot never sees an opening: it is read with a masher (one attack at a time, whatever the gap) and a decent bot */
    const int bots[2]={jbool(cr,"ref")?B_MASHER:B_DECENT,jbool(cr,"ref")?B_DECENT:B_SKILLED};
    for(int bi=0;bi<2;bi++)for(int k=1;k<=seeds;k++){
        Run r;run_fight(&f,bots[bi],(uint32_t)k,&r,0);
        c->runs++;c->n[bi]++;
        if(r.contact_tick>=0&&r.contact_tick<=200)c->contact++;
        if(r.outcome==1){c->wins[bi]++;c->kills++;c->kdur[c->nk++]=r.dur;}
        c->hits+=r.hits_given;c->dmg+=r.dmg_given;c->loss+=r.foe_loss;c->dmg_taken+=r.dmg_taken;c->ticks+=r.dur;
        for(int s=0;s<5;s++)if(r.st_mask&(1<<s))c->st[s]++;
        c->hash=c->hash*1099511628211ULL^r.hash;
    }
    G_HOLD=0;G_RECIPE=0;
}
static void grid_emit_cell(FILE *o,const J *atk,const GCell *c,float hp){
    static const char *const SN[5]={"stun","bleed","slow","fear","burn"};
    const double secs=c->ticks/10.0,dps=secs>0?c->loss/secs:0.0;
    int *d=malloc((size_t)(c->nk?c->nk:1)*sizeof(int));memcpy(d,c->kdur,(size_t)c->nk*sizeof(int));
    if(c->nk)qsort(d,(size_t)c->nk,sizeof(int),cmp_int);
    fprintf(o,"{\"attack\":\"%s\",\"runs\":%d,\"contact_pct\":%.1f,\"win_pct\":%.1f,\"win_decent\":%.1f,\"win_skilled\":%.1f,\"kills\":%d,",
        jstr(atk,"id",""),c->runs,pct(c->contact,c->runs),pct(c->kills,c->runs),pct(c->wins[0],c->n[0]),pct(c->wins[1],c->n[1]),c->kills);
    if(c->nk)fprintf(o,"\"ttk_kill_s\":%.1f,",d[c->nk/2]/10.0);else fprintf(o,"\"ttk_kill_s\":null,");
    if(dps>0)fprintf(o,"\"ttk_est_s\":%.2f,",(double)hp/dps);else fprintf(o,"\"ttk_est_s\":null,");
    fprintf(o,"\"loss_per_s\":%.4f,\"hits\":%d,\"dmg_per_hit\":%.4f,\"dmg_taken\":%.2f,\"statuses\":{",dps,c->hits,c->hits?c->dmg/c->hits:0.0,c->runs?c->dmg_taken/c->runs:0.0);
    for(int s=0;s<5;s++)fprintf(o,"%s\"%s\":%d",s?",":"",SN[s],c->st[s]);
    fprintf(o,"},\"hash\":\"%016llx\"}",(unsigned long long)c->hash);
    free(d);
}
/* One column to `out`: {"creature":ID,"hp":..,"radius_cm":..,"cells":[..]}, the grid attacks in file order. */
static int grid_column(const char *attacks,const char *creatures,const char *id,int seeds,const char *out){
    J *A=jload(attacks),*C=jload(creatures);
    const J *al=jget(A,"attacks"),*cl=jget(C,"creatures"),*cr=NULL;
    for(int i=0;i<cl->len;i++)if(!strcmp(jstr(cl->a[i],"id",""),id))cr=cl->a[i];
    {const J *hl=jget(C,"helpers");if(hl)for(int i=0;i<hl->len;i++)if(!strcmp(jstr(hl->a[i],"id",""),id))cr=hl->a[i];}
    if(!cr){fprintf(stderr,"no creature %s\n",id);return 1;}
    FILE *o=out?fopen(out,"w"):stdout;if(!o){perror(out);return 2;}
    fprintf(o,"{\"creature\":\"%s\",\"cells\":[",id);
    float hp=0;int rad=0;int first=1;
    GCell c;
    for(int i=0;i<al->len;i++){
        if(!grid_attack_on(al->a[i]))continue;
        grid_cell(al->a[i],cr,seeds,&c,&hp,&rad);
        fprintf(o,"%s\n ",first?"":",");first=0;
        grid_emit_cell(o,al->a[i],&c,hp);
        free(c.kdur);
    }
    fprintf(o,"\n],\"hp\":%.2f,\"radius_cm\":%d}\n",hp,rad);
    if(out)fclose(o);
    return 0;
}

/* ---------------------------------------------------------------------------------------------------------------------------------------- */
/* self test (MT3) and main                                                                                                                  */
/* ---------------------------------------------------------------------------------------------------------------------------------------- */
static int CHECKS;
#define CHECK(c) do{CHECKS++;if(!(c)){fprintf(stderr,"FAIL %s:%d %s\n",__FILE__,__LINE__,#c);exit(1);}}while(0)
static void bad_fight(Fight *f,const char *kind){
    /* one foe of Garfio's kind in front of the player; each case bends it into a broken scenario */
    memset(f,0,sizeof *f);
    snprintf(f->id,sizeof f->id,"bad_%s",kind);snprintf(f->tier,sizeof f->tier,"fair");
    player_body(&f->player,"starter");f->hp_share=1.f;f->n_foes=1;f->seeds=6;
    FoeSpec *e=&f->foe[0];
    e->species=3;e->bot=-1;e->prof=CP_STAGE_SPECIES[3].profile;e->prof.radius_cm=64;e->x=0;e->z=14;
    if(!strcmp(kind,"out_of_reach")){e->species=7;e->bot=0;e->prof=CP_STAGE_SPECIES[7].profile;e->x=0;e->z=70;e->prof.speed=0.5f;}      /* an idle dummy out of reach (the wall is at 40 m) */
    if(!strcmp(kind,"one_hit")){e->prof.hp=1.f;e->z=3;e->bot=0;}
    if(!strcmp(kind,"two_guarders")){e->prof.hp=20000.f;e->prof.stamina=20000.f;e->prof.guard=5;f->player.hp=20000.f;f->player.stamina=20000.f;f->player.guard=5;}
    if(!strcmp(kind,"pinned")){e->species=7;e->bot=0;e->prof=CP_STAGE_SPECIES[7].profile;e->prof.speed=0.5f;e->prof.hp=1e5f;e->x=0;e->z=2;}   /* a foe that never moves, a player who does nothing */
}
/* a case: the runs of `bot` stand in the decent bot's slot, then the verdict */
static void case_verdict(const Fight *f,int bot,int seeds,Stats *s,Verdict *v){
    stats_init(s);
    int durs[16];int nd=0;
    for(int k=0;k<seeds&&k<16;k++){Run r;run_fight(f,bot,(uint32_t)(k+1),&r,0);stats_add(s,B_DECENT,&r);if(r.contact_tick>=0)durs[nd++]=r.dur;}
    medians(s,B_DECENT,durs,nd);
    for(int b=0;b<B_COUNT;b++)s->runs[b]=s->runs[b]?s->runs[b]:s->runs[B_DECENT];
    judge(f,s,v);
}
static int selftest(void){
    Stats s;Verdict v;Fight f;
    bad_fight(&f,"out_of_reach");case_verdict(&f,B_DECENT,6,&s,&v);
    printf("  dummy out of reach: contact %.0f%% -> drop '%s'\n",pct(s.contact[B_DECENT],s.runs[B_DECENT]),v.drop);
    CHECK(!strcmp(v.drop,"no_contact"));
    bad_fight(&f,"one_hit");case_verdict(&f,B_DECENT,6,&s,&v);
    printf("  one-hit kill: median fight %.1f s -> drop '%s'\n",v.med_s,v.drop);
    CHECK(!strcmp(v.drop,"under_3s"));
    bad_fight(&f,"two_guarders");case_verdict(&f,B_GUARD,3,&s,&v);
    printf("  two guarders: median fight %.1f s, runs over 90 s %d of %d -> drop '%s'\n",v.med_s,s.long_fights[B_DECENT],s.dur_n[B_DECENT],v.drop);
    CHECK(!strcmp(v.drop,"over_90s"));
    bad_fight(&f,"pinned");case_verdict(&f,B_IDLE,3,&s,&v);
    printf("  foe pinned, player idle: stuck runs %d of %d -> drop '%s'\n",s.stuck[B_DECENT],s.runs[B_DECENT],v.drop);
    CHECK(!strcmp(v.drop,"stuck"));
    /* a scenario that must pass the filters: the starter against Garfio */
    bad_fight(&f,"ok");run_scenario(&f,6,&s);judge(&f,&s,&v);
    printf("  Garfio 1v1: drop '%s', decent win %.0f%%\n",v.drop,v.win[B_DECENT]);
    CHECK(v.drop[0]==0);
    /* determinism: the same scenario twice gives the same hashes */
    Stats s2;run_scenario(&f,6,&s2);
    CHECK(s.hash==s2.hash&&s.wins[B_DECENT]==s2.wins[B_DECENT]&&s.ep_flag[B_MASHER]==s2.ep_flag[B_MASHER]);
    printf("PASS fight matrix: the four drop filters fire on built bad cases, a normal fight passes, two runs hash the same (%d checks)\n",CHECKS);
    return 0;
}

int main(int argc,char **argv){
    const char *scen="data/fight-matrix/scenarios.json",*stand="data/fight-matrix/standins.json";
    const char *jout="docs/evidence/fight-matrix/prepass.json",*mdout="docs/evidence/fight-matrix/prepass.md",*only=NULL;
    const char *gcol=NULL,*gattacks="data/combat-grid/attacks.json",*gcreatures="data/combat-grid/creatures.json",*gout=NULL;int gseeds=20;
    int seeds_cap=0,do_selftest=0,do_trace=0;const char *tr_id=NULL;int tr_bot=1,tr_seed=1;
    for(int i=1;i<argc;i++){
        if(!strcmp(argv[i],"--scenarios")&&i+1<argc)scen=argv[++i];
        else if(!strcmp(argv[i],"--standins")&&i+1<argc)stand=argv[++i];
        else if(!strcmp(argv[i],"--json")&&i+1<argc)jout=argv[++i];
        else if(!strcmp(argv[i],"--md")&&i+1<argc)mdout=argv[++i];
        else if(!strcmp(argv[i],"--seeds")&&i+1<argc)seeds_cap=atoi(argv[++i]);
        else if(!strcmp(argv[i],"--only")&&i+1<argc)only=argv[++i];
        else if(!strcmp(argv[i],"--selftest"))do_selftest=1;
        else if(!strcmp(argv[i],"--grid-column")&&i+1<argc)gcol=argv[++i];
        else if(!strcmp(argv[i],"--grid-attacks")&&i+1<argc)gattacks=argv[++i];
        else if(!strcmp(argv[i],"--grid-creatures")&&i+1<argc)gcreatures=argv[++i];
        else if(!strcmp(argv[i],"--grid-seeds")&&i+1<argc)gseeds=atoi(argv[++i]);
        else if(!strcmp(argv[i],"--grid-out")&&i+1<argc)gout=argv[++i];
        else if(!strcmp(argv[i],"--trace")&&i+3<argc){do_trace=1;tr_id=argv[++i];tr_bot=atoi(argv[++i]);tr_seed=atoi(argv[++i]);}
    }
    STAND=jload(stand);
    if(gcol)return grid_column(gattacks,gcreatures,gcol,gseeds,gout);
    if(do_selftest)return selftest();
    J *root=jload(scen);
    const J *jf=jget(root,"fight"),*js=jget(root,"social");
    const int nf=jf->len,ns=js->len;
    FightRes *fr=calloc((size_t)nf,sizeof *fr);SocialRes *sr=calloc((size_t)ns,sizeof *sr);
    for(int i=0;i<nf;i++)load_fight(&fr[i].f,jf->a[i]);
    for(int i=0;i<ns;i++)load_social(&sr[i].c,js->a[i]);
    if(do_trace){
        for(int i=0;i<nf;i++)if(!strcmp(fr[i].f.id,tr_id)){Run r;run_fight(&fr[i].f,tr_bot,(uint32_t)tr_seed,&r,1);
            printf("outcome %d contact %d dur %d hits %d/%d episodes %d flagged %d\n",r.outcome,r.contact_tick,r.dur,r.hits_given,r.hits_taken,r.ep_n,r.ep_flag);return 0;}
        fprintf(stderr,"no fight scenario %s\n",tr_id);return 1;
    }
    struct timespec t0,t1;clock_gettime(CLOCK_MONOTONIC,&t0);
    int seeds_used=0;
    for(int i=0;i<nf;i++){
        FightRes *r=&fr[i];
        if(only&&strcmp(only,r->f.id))continue;
        if(r->f.n_foes>CP_FIGHT_FOES){r->ran=0;continue;}   /* CR-1: up to 4 wild foes run; the 19 scenarios that needed C do now */
        int seeds=seeds_cap>0?seeds_cap:r->f.seeds;if(seeds>seeds_used)seeds_used=seeds;
        run_scenario(&r->f,seeds,&r->s);judge(&r->f,&r->s,&r->v);r->ran=1;
        fprintf(stderr,"%s %-9s decent %3.0f%% skilled %3.0f%% masher %3.0f%% escape %3.0f%% med %.1fs drop '%s' measured %s push-orders %ld/%ld\n",r->f.id,r->f.tier,r->v.win[B_DECENT],r->v.win[B_SKILLED],r->v.win[B_MASHER],
            r->v.escape_pct,r->v.med_s,r->v.drop,r->v.measured,r->s.ep_flag[B_MASHER]+r->s.ep_flag[B_DECENT]+r->s.ep_flag[B_SKILLED],r->s.ep_n[B_MASHER]+r->s.ep_n[B_DECENT]+r->s.ep_n[B_SKILLED]);
    }
    for(int i=0;i<ns;i++){
        SocialRes *r=&sr[i];
        if(only&&strcmp(only,r->c.id))continue;
        int seeds=seeds_cap>0?seeds_cap:r->c.seeds;
        r->n=seeds;
        int ticks_sum=0,sig_k=0;
        for(int k=0;k<seeds;k++){
            SRun sr1;run_social(&r->c,(uint32_t)(k+1),&sr1);
            ticks_sum+=sr1.ticks;
            const int res_ok=!strcmp(sr1.result,r->c.exp_result)&&!strcmp(sr1.reason,r->c.exp_reason);
            const int act_ok=(sr1.act_bonded?!strcmp(r->c.exp_act,"bonded"):(!strcmp(r->c.exp_act,"refused")&&!strcmp(sr1.act_reason,r->c.exp_act_reason)));
            if(res_ok)r->pass++;
            if(act_ok)r->act_pass++;
            if(sr1.ticks<30)r->under3++;
            if(sr1.ticks>=900)r->over90++;
            if(sr1.stuck)r->stuck++;
            if(!sr1.contact&&!sr1.fight)r->nocontact++;
            if(k==0){r->last=sr1;snprintf(r->result,sizeof r->result,"%s",sr1.result);snprintf(r->reason,sizeof r->reason,"%s",sr1.reason);}
            (void)sig_k;
        }
        r->mean_s=seeds?ticks_sum/10.0/seeds:0;
        r->mismatch=r->pass*2<r->n;
        if(r->nocontact*2>r->n)snprintf(r->drop,sizeof r->drop,"no_contact");
        else if(r->mean_s<3.0)snprintf(r->drop,sizeof r->drop,"under_3s");
        else if(r->over90*2>r->n)snprintf(r->drop,sizeof r->drop,"over_90s");
        else if(r->stuck*4>=r->n)snprintf(r->drop,sizeof r->drop,"stuck");
        r->dropped=r->drop[0]!=0;
        fprintf(stderr,"%s %-48s intended %s%s%s got %s%s%s pass %.0f%% act %.0f%% %.1fs %s\n",r->c.id,r->c.title,r->c.exp_result,r->c.exp_reason[0]?": ":"",r->c.exp_reason,r->result,r->reason[0]?": ":"",r->reason,
            pct(r->pass,r->n),pct(r->act_pass,r->n),r->mean_s,r->dropped?r->drop:"");
    }
    clock_gettime(CLOCK_MONOTONIC,&t1);
    const double secs=(double)(t1.tv_sec-t0.tv_sec)+(double)(t1.tv_nsec-t0.tv_nsec)/1e9;
    /* the run time goes in the report, so two runs of the file differ only by it: --json and --md can be made reproducible with FM_NO_TIME */
    const double shown=getenv("FM_NO_TIME")?0.0:secs;
    write_json(jout,fr,nf,sr,ns,seeds_used,shown);
    write_md(mdout,fr,nf,sr,ns,seeds_used,shown);
    printf("wrote %s and %s (%d fight, %d social, %.1f s)\n",jout,mdout,nf,ns,secs);
    return 0;
}
