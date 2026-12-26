/* RULE-1 (docs/briefs/rules-espinodo-starter-result.md, round 3): a bot closes the distance its attack needs, from every start distance.
 *
 * The bug: a fighter's run-in is a whole number of steps, so it stops anywhere inside the strike band. When it stopped between the reach of its bite (1.8 m) and the
 * reach of its tail (2.2 m) it chose the tail for ever and never took the last step. Whether that happened hung on the start distance, so one fixed start proved nothing.
 *
 * The sweep: every stage species and the three raiders, against a player of 42, 51, 64 and 80 cm and the species' own sizes (48, 60, 67, 84), from 0.6 to 8 m in 5 cm steps (10 cm for the last four)
 * and in 1 cm steps across the edge of every attack the bot owns (its reach and 0.92 of it, where an order starts), with the keys and with the pointer rules, the player
 * standing. Asserted for each fight of 300 ticks:
 *   1. no attack starts from beyond its own reach (also against a player who circles, with the keys);
 *   2. the fight progresses: never more than DRY_MAX ticks without damage or a new closest distance (a bot that owns no attack is left out: Brujula);
 *   3. a bot with a basic attack lands it (the raiders are left out: their charge comes first, FL3), and
 *   4. a bot never stands off: it does not start the same cooldown-free close attack more than twice running from one spot (it moved less than 0.3 m in between), out of
 *      reach of a basic attack it can pay for. (With the pointer rules each hit throws the player back and the bot walks in again, so the spot changes by itself.)
 *   5. the same for a fighter that comes tired: the stage gives a fighter as its most the stamina it comes with, so a raider that comes with less than its dodge and its
 *      charge cost together can never pay for its telegraphed charge. It circled for ever at touching distance, faster than the player can turn to bite: nobody lost hp for
 *      11,906 ticks (proof bot, seed 1). Start stamina 12 to 60, every bot, gaps 0.6 to 8 m in 20 cm steps, keys and pointer rules.
 * Not asserted: that a circling player gets hit. A committed attack tracks at most 0.15 rad a tick (A164.5), so a tight circle at a run steps out of every bite; that
 * is the face-off's own rule and has nothing to do with reach.
 *
 *   build/bot_reach_test      (make bot-reach-test) */
#include "cpore/world.h"
#include "combat_bots.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define TICKS 300
#define DRY_MAX 90      /* starting value: the longest honest wait is a drained fighter's: patience 40 + the approach + the stamina of its dearest attack (about 60 measured) */
static CpStageWorld W;
static CpStageSetup su;
static long checks,failures;
static int tired;
static void bad(const char *what,const char *who,int rad,int pointer,int circ,float g){
    failures++;
    if(failures<=20)fprintf(stderr,"FAIL %s: %s against r %d cm, pointer %d, %s, start gap %.2f m, start stamina %d (0 = full)\n",what,who,rad,pointer,circ?"circling":"standing",g,tired);
}
typedef struct { const char *name; int species, role; } Who;   /* role >= 0: a raider */
static const Who WHO[]={{"Rondo",0,-1},{"Zanco",1,-1},{"Espinodo",2,-1},{"Garfio",3,-1},{"Acechalunas",4,-1},{"Babosa",5,-1},{"Brujula",6,-1},{"Corona",7,-1},
    {"raider scout",2,CP_RAIDER_SCOUT},{"raider guard",2,CP_RAIDER_GUARD},{"raider leader",2,CP_RAIDER_LEADER}};
#define N_WHO ((int)(sizeof WHO/sizeof WHO[0]))

static int reset(const Who *q,int rad,int pointer,float gap){
    cp_stage_setup_default(&su,3);
    su.terrain=CP_STAGE_FLAT;su.nest_x=su.nest_z=0;su.n=1;su.pointer=pointer;
    su.player.radius_cm=(uint16_t)rad;
    const float x=gap+rad*.01f;
    const CpCombatProfile p=q->role>=0?cp_stage_raider_profile(q->role):CP_STAGE_SPECIES[q->species].profile;
    su.wild[0]=(CpStageSpawn){.x=x,.z=0,.home_x=x,.home_z=0,.species=q->species,.bot=-1,.profile=p};
    if(q->role>=0){su.multi=1;su.n_nests=1;su.nests[0]=(CpStageNestSpawn){.kind=CP_NEST_RAIDER,.x=x+8,.hp=300,.leader=0,.members=1};}
    if(cp_stage_reset(&W,&su))return -1;
    W.grace_until=1;
    CpStageDebug d={CP_STAGE_DBG_FLAGS,0,CP_STAGE_FLAG_GOD,0,0,0};
    return cp_stage_debug(&W,&d);
}
static float gap_now(int rad){return hypotf(W.combat.c[0].x-W.combat.c[1].x,W.combat.c[0].y-W.combat.c[1].y)-rad*.01f;}
static int longest_dry;   /* tired: 0: the profile's stamina; else the stamina it comes to the fight with (5) */
static void fight(const Who *q,int rad,int pointer,int circ,float gap){
    if(reset(q,rad,pointer,gap)){bad("setup",q->name,rad,pointer,circ,gap);return;}
    if(tired)W.wild[0].stamina=(float)tired;
    int basic=0,basic_hit=0,offence=0,run=0,last=-1,fought=0,run_worst=0,far=0,mark=0,dry=0;
    float best=1e9f,lx=1e9f,lz=1e9f;
    for(int t=0;t<TICKS;t++){
        CpStageInput in={0};
        in.verb=CP_STAGE_WAIT;
        if(!W.started){in.verb=CP_STAGE_ATTACK;in.target=1;in.move=CB_BITE;}
        else if(circ&&W.active>=0){
            const float ux=W.combat.c[1].x-W.combat.c[0].x,uz=W.combat.c[1].y-W.combat.c[0].y,l=hypotf(ux,uz)+1e-6f;
            in.verb=CP_STAGE_HEADING;in.hx=(int16_t)(-uz/l*32767);in.hz=(int16_t)(ux/l*32767);
        }
        const int was=W.active>=0;
        const CpCombatCreature pre=W.combat.c[1];
        const float g0=was?gap_now(rad):0;
        cp_stage_step(&W,&in);
        if(W.active<0)continue;
        const CpCombatCreature *f=&W.combat.c[1];
        if(!fought){
            fought=1;mark=t;
            for(int m=0;m<CB_MOVE_COUNT;m++)if(!(CP_COMBAT_MOVES[m].flags&(CB_F_SELF|CB_F_GUARD))&&cp_combat_move_available(f,m)&&cp_combat_move_equipped(f,m)){
                if(tired&&(CP_COMBAT_MOVES[m].role!=CB_ROLE_BASIC||tired<cp_combat_move_stamina(&f->prof,m)))continue;   /* it can always pay for this one */
                offence=1;
                if(CP_COMBAT_MOVES[m].role==CB_ROLE_BASIC)basic=1;
            }
        }
        const float g=gap_now(rad);
        if(g<best-.02f){best=g;mark=t;}
        if(f->phase==CB_PH_WINDUP&&was&&pre.phase==CB_PH_IDLE&&f->move>=0&&!(CP_COMBAT_MOVES[f->move].flags&(CB_F_SELF|CB_F_GUARD))){
            const CpCombatMove *mv=&CP_COMBAT_MOVES[f->move];
            CpCombatPreview pv;cp_combat_preview(&W.combat,1,f->move,0,&pv);
            if(!pv.in_reach&&g0>mv->reach)far++;                       /* 1 */
            const int longer=mv->role!=CB_ROLE_BASIC&&mv->role!=CB_ROLE_ENGAGE&&!(mv->flags&CB_F_RANGED)&&!mv->cooldown;
            CpCombatPreview pb;cp_combat_preview(&W.combat,1,CB_BITE,0,&pb);
            if(longer&&basic&&!pb.in_reach&&pre.stamina>=cp_combat_move_stamina(&pre.prof,CB_BITE)){
                run=last==f->move&&hypotf(W.wild[0].x-lx,W.wild[0].z-lz)<.3f?run+1:1;if(run>run_worst)run_worst=run;
                lx=W.wild[0].x;lz=W.wild[0].z;
            }
            else run=0;
            last=f->move;
        }
        for(int e=0;e<W.combat.n_ev;e++)if(W.combat.ev[e].type==CB_EV_HIT&&W.combat.ev[e].a==1){
            mark=t;
            if(CP_COMBAT_MOVES[(int)W.combat.ev[e].move].role==CB_ROLE_BASIC)basic_hit++;
        }
        if(t-mark>dry)dry=t-mark;
    }
    checks++;if(!fought){bad("no fight",q->name,rad,pointer,circ,gap);return;}
    checks++;if(far)bad("an attack started from beyond its reach",q->name,rad,pointer,circ,gap);
    if(!offence||circ)return;
    if(dry>longest_dry)longest_dry=dry;
    checks++;if(dry>DRY_MAX)bad("no progress (no damage, no closing)",q->name,rad,pointer,circ,gap);
    if(!basic||tired)return;
    checks++;if(run_worst>2)bad("stands off with a longer attack while its basic attack is ready",q->name,rad,pointer,circ,gap);
    if(q->role>=0)return;   /* a raider's opener is its charge (FL3), and it can spend all its breath on charges that land */
    checks++;if(!basic_hit)bad("the basic attack never lands on a standing player",q->name,rad,pointer,circ,gap);
}
int main(void){
    static const int RAD[]={42,51,64,80,48,60,67,84};
    for(int q=0;q<N_WHO;q++){
        longest_dry=0;
        const long c0=checks,f0=failures;
        for(int r=0;r<8;r++)for(int pointer=0;pointer<2;pointer++)for(int circ=0;circ<(pointer?1:2);circ++){
            for(int k=12;k<=160;k+=r<4?1:2)fight(&WHO[q],RAD[r],pointer,circ,k*.05f);
            if(circ)continue;
            const CpCombatProfile p=WHO[q].role>=0?cp_stage_raider_profile(WHO[q].role):CP_STAGE_SPECIES[WHO[q].species].profile;
            CpCombatLoadout lo;cp_combat_loadout_default(&lo,&p);
            for(int m=0;m<CB_MOVE_COUNT;m++){
                if((CP_COMBAT_MOVES[m].flags&(CB_F_SELF|CB_F_GUARD))||cp_combat_loadout_slot_of(&lo,m)<0)continue;
                for(int e=0;e<2;e++)for(int k=-8;k<=8;k++)fight(&WHO[q],RAD[r],pointer,0,CP_COMBAT_MOVES[m].reach*(e?.92f:1.f)+k*.01f);
            }
        }
        static const int TIRED[]={12,20,26,32,38,45,60};
        for(int r=0;r<4;r++)for(int pointer=0;pointer<2;pointer++)for(int i=0;i<7;i++){
            tired=TIRED[i];
            for(int k=3;k<=40;k++)fight(&WHO[q],RAD[r],pointer,0,k*.2f);
        }
        tired=0;
        printf("  %-14s %7ld checks, %ld failures, longest wait %d ticks\n",WHO[q].name,checks-c0,failures-f0,longest_dry);
    }
    printf("%s bot_reach: %ld checks, %ld failures\n",failures?"FAIL":"PASS",checks,failures);
    return failures?1:0;
}
