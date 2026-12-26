/* C2 social layer of the creature stage (docs/P4.md sections 2.1-2.3, G75 addendum): befriending skills, gifts, trust and
 * bonds, observe (A22 chains that teach moves), intimidate, and the Q43 loop (ally / dominate per species, DNA).
 *
 * Everything here is integer logic (positions are only compared as floats, as the rest of the stage does). The state lives
 * in CpStageWorld.social, is tracked from tick 0, and is folded into the world hash only once a social verb has been
 * accepted, so runs that never use one keep their hashes (the golden logs). */
#include "cpore/world.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdarg.h>
#include <string.h>
#include <strings.h>
#include <stdlib.h>

const CpStageSkill CP_STAGE_SKILLS[CP_SOC_COUNT]={
    {"sing",2,8,2,8.f,6.f},{"dance",2,10,2,5.f,10.f},{"charm",1,6,2,4.f,4.f},{"pose",4,8,2,10.f,8.f}
};
const char *const CP_STAGE_ITEM_NAMES[CP_ITEM_COUNT]={"plant","fruit","meat","bone"};
#define GIFT_WINDUP 2
#define GIFT_ACTIVE 1
#define GIFT_RECOVERY 3
#define GIFT_RANGE 2.5f
#define GIFT_STAMINA 2.f
#define INT_WINDUP 3
#define INT_ACTIVE 6
#define INT_RECOVERY 4
#define INT_RANGE 12.f
#define INT_STAMINA 8.f
#define INT_COOLDOWN 100
#define EAT_RANGE 1.5f
#define COMBO_WINDOW 20
#define HAB_WINDOW 300
#define DECAY_IDLE 1200
#define DECAY_EVERY 600
#define HERALD_RANGE 6.f
#define HECKLE_PERMILLE 250
#define STAGGER_TICKS 20
#define CALM_TICKS 600
#define LEAVE_TICKS 200
#define AGGRO_TICKS 180
#define ALLY_NEED 3
#define HUNT_NEED 3

/* Trust deltas per skill and per gift class, by species (P4.md 2.1). */
static const struct { int8_t skill[CP_SOC_COUNT],gift[CP_ITEM_COUNT]; } PREF[CP_SOC_SPECIES]={
    {{12,8,6,-2},{6,12,-25,-10}},   /* Rondo, herbivore */
    {{6,12,8,4},{6,12,-25,-10}},    /* Zanco, herbivore */
    {{4,4,6,12},{-2,0,14,8}},       /* Espinodo, carnivore */
    {{-4,2,4,10},{-4,0,16,10}},     /* Garfio, carnivore, heckler */
    {{12,2,6,8},{-4,0,14,10}},      /* Acechalunas, nocturnal omnivore: answers a low call, takes meat and bone */
    {{4,2,12,8},{12,8,-25,-10}},
    {{4,4,8,12},{2,0,14,8}}, /* Brujula: detritus and carrion, territorial pool */
    {{8,2,12,4},{-4,0,14,8}} /* Corona: passive benthic filter feeder */     /* Babosa, slow herbivore: charmed by soft approach, eats litter and fruit */
};
static const uint8_t HERBIVORE[CP_SOC_SPECIES]={1,1,0,0,0,1,0,0};   /* 8..11 reserved: zero rows */
static const uint8_t HECKLER[CP_SOC_SPECIES]={0,0,0,1,0,0,0,0};
/* One A22 chain per species: three things to watch, then the move it teaches. Moves are combat move ids that exist in
 * CP_COMBAT_MOVES (a lore chain that names a move the table does not have is simply not listed here). */
const CpStageChain CP_STAGE_CHAINS[CP_SOC_SPECIES]={
    {"rondo.c1","sprays sap at what chases it",CB_SPIT,{
        "watch it browse the sappy reeds, a hanging droplet on its muzzle",
        "see a herd mate flinch from the spray and leave it alone",
        "watch it purse its mouth and shoot a thread of sap at a pursuer"}},
    {"zanco.c1","flicks its tail to throw off pursuers",CB_TAIL_STRIKE,{
        "watch it stand with its heavy tail low in the tall grass",
        "see a herd mate bolt, and the tail whip behind it as it runs",
        "watch the tail snap sideways at something that got too close"}},
    {"espinodo.c1","fires bone-fed dorsal spines",CB_QUILL_VOLLEY,{
        "watch a volley of dorsal spines fly, leaving pale quill wounds",
        "see it gnaw carcass bones to replenish its calcium",
        "watch its jaw and back spines work together: bone becomes a dart"}},
    {"garfio.c1","pins its prey with a fast bite",CB_BITE,{
        "watch it lie flat and still, jaws just clear of the ground",
        "see its head snap forward faster than the body follows",
        "watch it hold a bite and shake before letting go"}},
    {"acechalunas.c1","pins its prey from the dark with a quick bite",CB_BITE,{
        "see its eyes shine green where the moonlight finds them",
        "watch its head turn to a low sound long before anything is visible",
        "watch it drop from stillness onto something small and hold it"}},
    {"babosa.c1","coils into a bitter sphere and spits mucus at what presses it",CB_SPIT,{
        "watch it glide over the damp tuff leaving a bright wet trail",
        "see it curl into a tight sphere when the noon light reaches it",
        "watch it uncoil and flick a string of mucus at a nipping beetle"}},
    {"brujula.c1","braces its radial arms against a blow",CB_GUARD,{
        "watch its five arms probe in every direction without a fixed front",
        "see its tube feet fasten the disc to the wet rock",
        "watch it release its grip: a strike can reach the soft underside between raised arms"}},
    {"corona.c1","sweeps its frilled arms around the disc",CB_TAIL_STRIKE,{
        "watch its six frilled arms collect drifting particles",
        "see its sensory cirri fold when the pool is disturbed",
        "watch the arms sweep outward as it slips away"}}
};

static float len2(float x,float z){return sqrtf(x*x+z*z);}
static float dist2(const CpStageCreature *a,const CpStageCreature *b){return len2(a->x-b->x,a->z-b->z);}
static int clampi(int x,int a,int b){return x<a?a:x>b?b:x;}
static int is_dead(const CpStageCreature *e){return e->dead||e->hp<=0;}
static int skill_verb(int v){return v==CP_STAGE_BEFRIEND||v==CP_STAGE_GIFT||v==CP_STAGE_INTIMIDATE||v==CP_STAGE_EAT;}
static void push(CpStageWorld *w,int type,int target,int move,float value,float x,float z){
    w->events[w->ev_total%CP_STAGE_MAX_EVENTS]=(CpStageEvent){w->tick,type,0,target,move,value,x,z};
    w->ev_total++;
}

/* --- tiny FNV-1a for the hashed block --- */
static void hu(uint64_t *h,uint32_t v){
    for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}
}
uint64_t cp_stage_social_hash(const CpStageWorld *w){
    const CpStageSocial *s=&w->social;
    uint64_t h=14695981039346656037ULL;
    for(int i=0;i<4;i++)hu(&h,s->rng.s[i]);
    hu(&h,(uint32_t)s->dna_total);hu(&h,(uint32_t)s->dna_balance);
    for(int i=0;i<CP_ITEM_COUNT;i++)hu(&h,(uint32_t)s->items[i]);
    hu(&h,(uint32_t)s->act_verb);hu(&h,(uint32_t)s->act_target);hu(&h,(uint32_t)s->act_arg);hu(&h,(uint32_t)s->act_t);
    hu(&h,(uint32_t)s->act_len);hu(&h,(uint32_t)s->act_rhythm);hu(&h,(uint32_t)s->act_mult);
    hu(&h,(uint32_t)s->food);hu(&h,(uint32_t)s->diet);hu(&h,(uint32_t)s->stagger);hu(&h,(uint32_t)s->intimidate_cd);hu(&h,(uint32_t)s->obs_target);hu(&h,(uint32_t)s->obs_ticks);
    if(s->obs_need)hu(&h,(uint32_t)s->obs_need);
    {   /* The old 64-bit masks (bit sp*8+k) are rebuilt from the per-species bytes, so a world with species 0..7 only keeps its hash. */
        uint64_t t=0,l=0;
        for(int i=0;i<8;i++){t|=(uint64_t)s->tested[i]<<(i*8);l|=(uint64_t)s->liked[i]<<(i*8);}
        hu(&h,s->learned);hu(&h,(uint32_t)t);hu(&h,(uint32_t)l);hu(&h,s->species_seen);
        if((t|l)>>32){hu(&h,(uint32_t)(t>>32));hu(&h,(uint32_t)(l>>32));}   /* species 4 and 5 only: older worlds keep their hash */
        for(int i=8;i<CP_SOC_SPECIES;i++)if(s->tested[i]|s->liked[i]){hu(&h,(uint32_t)i);hu(&h,s->tested[i]);hu(&h,s->liked[i]);}
    }
    for(int i=0;i<CP_SOC_SPECIES;i++){
        if(i>=4&&!(s->obs_items[i]|s->kills[i]|s->latched[i]|s->resolution[i]|s->first_met[i]))continue;   /* the original four always count */
        hu(&h,(uint32_t)s->obs_items[i]);hu(&h,(uint32_t)s->kills[i]);hu(&h,(uint32_t)s->latched[i]);
        hu(&h,(uint32_t)s->resolution[i]);hu(&h,(uint32_t)s->first_met[i]);
    }
    for(int i=0;i<CP_DNA_SOURCES;i++){
        if((i==CP_DNA_SHARD||i==CP_DNA_TASK)&&!s->dna_by_source[i])continue;
        hu(&h,(uint32_t)s->dna_by_source[i]);
    }
    hu(&h,(uint32_t)s->n_explored);
    for(int i=0;i<s->n_explored;i++)hu(&h,(uint32_t)s->explored[i]);
    for(int i=0;i<w->setup.n;i++){
        const CpStageSocialCreature *c=&s->c[i];
        hu(&h,(uint32_t)(uint16_t)c->trust);hu(&h,(uint32_t)(uint16_t)c->mood);
        hu(&h,(uint32_t)c->bonded|(uint32_t)c->ever_bonded<<8|(uint32_t)c->met<<16|(uint32_t)c->combo<<24);
        hu(&h,(uint32_t)c->last_contact);hu(&h,(uint32_t)c->calm_ticks);hu(&h,(uint32_t)c->leave_ticks);hu(&h,(uint32_t)c->aggro_ticks);
        hu(&h,(uint32_t)c->last_skill);hu(&h,(uint32_t)c->last_skill_tick);hu(&h,(uint32_t)c->carcass_seen);hu(&h,(uint32_t)c->eaten);
        for(int k=0;k<CP_SOC_COUNT;k++){hu(&h,(uint32_t)c->hab_tick[k]);hu(&h,c->hab_n[k]);}
    }
    return h;
}

void cp_stage_social_reset(CpStageWorld *w){
    CpStageSocial *s=&w->social;
    memset(s,0,sizeof *s);
    cp_rng_seed(&s->rng,w->setup.seed^0x534f4349u);
    s->food=CP_SOC_FOOD_START;
    s->diet=CP_DIET_OMNIVORE;
    s->items[CP_ITEM_PLANT]=2;
    s->items[CP_ITEM_FRUIT]=2;
    s->obs_target=0;
}

/* --- queries --- */
static int species_of(const CpStageWorld *w,int i){
    const int sp=w->wild[i].species;
    assert(sp>=0&&sp<CP_SOC_SPECIES);   /* every per-species table below has CP_SOC_SPECIES rows */
    return sp;
}
/* Per-species preference memory (A208): one byte per species, so 12 species fit with no 64-bit shift. A species or key out of range is a bug
 * (the old `1ULL<<(sp*8+k)` was undefined for species 8 and up): assert, and ignore the write in a release build. */
static void pref_mark(CpStageSocial *s,int sp,int k,int liked){
    assert(sp>=0&&sp<CP_SOC_SPECIES&&k>=0&&k<8);
    if(sp<0||sp>=CP_SOC_SPECIES||k<0||k>=8)return;
    s->tested[sp]=(uint8_t)(s->tested[sp]|(1u<<k));
    if(liked)s->liked[sp]=(uint8_t)(s->liked[sp]|(1u<<k));else s->liked[sp]=(uint8_t)(s->liked[sp]&~(1u<<k));
}
int cp_stage_social_pref(const CpStageWorld *w,int species,int k){
    if(!w||species<0||species>=CP_SOC_SPECIES||k<0||k>=8)return 0;
    if(!(w->social.tested[species]>>k&1))return 0;
    return (w->social.liked[species]>>k&1)?1:-1;
}
int cp_stage_social_relationship(const CpStageWorld *w,int i){
    const CpStageSocialCreature *c=&w->social.c[i];
    if(c->bonded)return CP_REL_ALLY;
    if(c->trust>=30)return CP_REL_TRUSTED;
    if(c->met||c->trust>0)return CP_REL_NEUTRAL;
    return CP_REL_STRANGER;
}
static int beat_phase(const CpStageWorld *w,int index){
    const uint32_t id=(uint32_t)index+1;
    return (int)((((id*2654435761u)^(w->setup.seed*40503u))>>7)%CP_SOC_BEAT);
}
int cp_stage_social_beat_in(const CpStageWorld *w,int index){
    const int d=(int)((w->tick+(uint32_t)beat_phase(w,index))%CP_SOC_BEAT);
    return d==0?0:CP_SOC_BEAT-d;
}
static int beat_offset(const CpStageWorld *w,int index,uint32_t tick){
    const int d=(int)((tick+(uint32_t)beat_phase(w,index))%CP_SOC_BEAT);
    return d<CP_SOC_BEAT-d?d:CP_SOC_BEAT-d;
}
int cp_stage_social_pacified(const CpStageWorld *w,int i){
    const CpStageSocialCreature *c=&w->social.c[i];
    return c->bonded||w->social.resolution[species_of(w,i)]==CP_RES_ALLY||c->calm_ticks>0||c->leave_ticks>0;
}
int cp_stage_social_leaving(const CpStageWorld *w,int i){
    return w->social.c[i].leave_ticks>0||cp_stage_song_fleeing(w,i);
}
int cp_stage_social_shielded(const CpStageWorld *w,int i){
    return w->order.verb==CP_STAGE_GIFT&&w->order.target==i+1;
}
/* The stage's own hostility rule (territorial: the player is inside its home; aggressive: within 28 m), minus what the
 * social layer pacifies, plus a pack turned hostile by an attack on one of its bonded members. */
int cp_stage_social_hostile(const CpStageWorld *w,int i){
    const CpStageCreature *e=&w->wild[i];
    if(is_dead(e)||cp_stage_social_pacified(w,i)||cp_stage_creature_hidden(w,i))return 0;
    if(e->species==3&&w->tick<(w->grace_until?w->grace_until:CP_STAGE_GRACE_TICKS)&&
       w->social.c[i].aggro_ticks<=0)return 0; /* patrol during grace; an attack still provokes it */
    const CpStageSpecies *sp=&CP_STAGE_SPECIES[e->species];
    const float d=dist2(&w->player,e);
    const float territory=sp->temperament==CP_STAGE_TERRITORIAL?len2(w->player.x-e->home_x,w->player.z-e->home_z):d;
    int h=sp->temperament!=CP_STAGE_TIMID&&d<sp->sight&&territory<sp->hostile+cp_combat_body_radius(&e->profile)&&!w->cooldown_ticks;
    if(!h&&w->social.c[i].aggro_ticks>0&&!w->cooldown_ticks&&d<sp->sight*2)h=1;
    return h;
}
int cp_stage_social_species_present(const CpStageWorld *w){
    int mask=0,n=0;
    for(int i=0;i<w->setup.n;i++)if(!cp_stage_family(w,i)&&!(mask&(1<<w->wild[i].species))){mask|=1<<w->wild[i].species;n++;}
    return n;
}
int cp_stage_social_species_resolved(const CpStageWorld *w){
    int mask=0,n=0;
    for(int i=0;i<w->setup.n;i++){
        if(cp_stage_family(w,i))continue;
        const int sp=w->wild[i].species;
        if(!(mask&(1<<sp))){
            mask|=1<<sp;
            if(w->social.resolution[sp]!=CP_RES_OPEN)n++;
        }
    }
    return n;
}
int cp_stage_social_give(CpStageWorld *w,int item,int count){
    if(!w||item<0||item>=CP_ITEM_COUNT||count<=0||count>1000)return -1;
    w->social.items[item]+=count;
    w->social.used=1;
    w->hash=cp_stage_hash(w);
    return 0;
}
int cp_stage_social_spend(CpStageWorld *w,int amount){
    if(!w||amount<0||amount>w->social.dna_balance)return -1;
    w->social.dna_balance-=amount;
    w->social.used=1;
    w->hash=cp_stage_hash(w);
    return 0;
}

int cp_stage_social_set_diet(CpStageWorld *w,int diet){
    if(!w||diet<0||diet>CP_DIET_OMNIVORE)return -1;
    w->social.diet=diet;
    w->hash=cp_stage_hash(w);
    return 0;
}
int cp_stage_social_carcass_meat(const CpStageWorld *w,int i){
    return is_dead(&w->wild[i])?CP_SOC_CARCASS_BITES-w->social.c[i].eaten:0;
}
/* --- DNA --- */
/* Lineage hooks (L0/A13). Deeds are recorded only when the ledger is on, at the point where the award succeeds. */
static void deed(CpStageWorld *w,int kind,int target){
    if(w->ledger.enabled)cp_stage_lineage_award(w,kind,1,(uint32_t)target);
}
static void award(CpStageWorld *w,int amount,int source,int target){
    CpStageSocial *s=&w->social;
    if(amount<=0)return;
    s->dna_total+=amount;
    s->dna_balance+=amount;
    s->dna_by_source[source]+=amount;
    push(w,CP_STAGE_EV_DNA,target,source,(float)amount,(float)s->dna_total,(float)s->dna_balance);
}
/* GL-0/A206 opening rewards. Authored roles are [S]: grazer/scout easy,
 * guard fair, chief hard; GL-B3 must validate those encounter classifications.
 * The non-prologue economy remains GL-2's migration, preserving old fixtures. */
static int opening_tier(const CpStageWorld *w,int i){
    if(cp_stage_raider_nest(w,i)<0)return 1;
    int r=w->wild[i].profile.radius_cm;
    return r==67?3:r==48?2:1;   /* guard 48, leader 67 cm (cp_stage_raider_profile) */
}
static int encounter_reward(const CpStageWorld *w,int i,int legacy,int base){
    return w->setup.n_family&&w->nests.n>=3?base*opening_tier(w,i):legacy;
}
/* A243.1: slot i is a new creature (a grazer that walked in): drop its trust, bond and memory. A bond it held still counts in `latched`: give it back. */
void cp_stage_social_forget(CpStageWorld *w,int i){
    CpStageSocial *s=&w->social;
    CpStageSocialCreature *c=&s->c[i];
    if(c->bonded&&!cp_stage_family(w,i)){
        const int sp=w->wild[i].species;
        if(sp>=0&&sp<CP_SOC_SPECIES){
            if(s->latched[sp]>0)s->latched[sp]--;
            if(s->resolution[sp]==CP_RES_ALLY)s->resolution[sp]=CP_RES_OPEN;
        }
    }
    cp_stage_pack_remove(w,i);
    memset(c,0,sizeof *c);
}
void cp_stage_social_recruit_reward(CpStageWorld *w,int i){
    if(!w->setup.n_family||w->nests.n<3||cp_stage_family(w,i)||!w->social.c[i].bonded||(w->social.c[i].ever_bonded&2))return;
    w->social.c[i].ever_bonded|=2;
    award(w,12*opening_tier(w,i),CP_DNA_ALLY,i+1);
}
static void resolve_species(CpStageWorld *w,int sp,int how,int target){
    CpStageSocial *s=&w->social;
    s->resolution[sp]=how;
    if(how==CP_RES_ALLY)cp_stage_parts_ally(w,sp);
    push(w,CP_STAGE_EV_SPECIES_RESOLVED,target,sp,(float)how,0,0);
    if(!(w->setup.n_family&&w->nests.n>=3&&how==CP_RES_ALLY))award(w,20,how==CP_RES_ALLY?CP_DNA_ALLY:CP_DNA_DOMINATE,target);
}
/* Has this lineage ever made a friend? The deeds outlive a dead friend and a new body; the bodies say it where the ledger is off. */
static int befriended_before(const CpStageWorld *w){
    if(w->ledger.enabled&&w->ledger.deeds[CP_DEED_BEFRIENDS])return 1;
    for(int i=0;i<w->setup.n;i++)if(!cp_stage_family(w,i)&&w->social.c[i].ever_bonded)return 1;
    return 0;
}
static void check_bond(CpStageWorld *w,int i,int nest_beat){
    CpStageSocial *s=&w->social;
    CpStageSocialCreature *c=&s->c[i];
    const int sp=species_of(w,i);
    if(c->bonded||c->trust<CP_SOC_BOND_TRUST)return;
    if(cp_stage_family(w,i)){c->bonded=c->ever_bonded=1;cp_stage_pack_add(w,i);return;}
    if(!nest_beat&&cp_stage_grazer_nest(w,i)>=0)return;
    const int prologue=w->setup.n_family&&w->nests.n>=3,first=prologue&&!befriended_before(w);
    c->bonded=1;
    s->latched[sp]++;
    push(w,CP_STAGE_EV_BOND_MADE,i+1,sp,(float)c->trust,0,0);
    /* A108: the oldest three bonds are the pack; a bond made by song waits for the player's U (loop lab) */
    if(!c->ever_bonded){
        c->ever_bonded=1;
        award(w,encounter_reward(w,i,8,6),CP_DNA_BOND,i+1);
        deed(w,CP_DEED_BEFRIENDS,i+1);
    }
    if(first)cp_stage_first_friend(w,i);
    else if(!w->song.used&&!prologue)cp_stage_pack_add(w,i);   /* A263.3: in the prologue later friends wait for U, also when a slot is free (they used to slip in without a word) */
    if(s->resolution[sp]==CP_RES_OPEN&&s->latched[sp]>=ALLY_NEED)resolve_species(w,sp,CP_RES_ALLY,i+1);
}
static void add_trust(CpStageWorld *w,int i,int delta){
    CpStageSocialCreature *c=&w->social.c[i];
    c->trust=(int16_t)clampi(c->trust+delta,0,100);
    check_bond(w,i,0);
}
void cp_stage_social_nest_trust(CpStageWorld *w,int i,int delta,int bond){
    w->social.used=1;
    CpStageSocialCreature *c=&w->social.c[i];
    if(bond)c->trust=CP_SOC_BOND_TRUST;
    else c->trust=(int16_t)clampi(c->trust+delta,0,100);
    c->last_contact=(int32_t)w->tick+1;
    if(bond)check_bond(w,i,1);
}
static void add_mood(CpStageSocialCreature *c,int delta){
    c->mood=(int16_t)clampi(c->mood+delta,-50,50);
}
static void contact(CpStageWorld *w,int i){
    CpStageSocialCreature *c=&w->social.c[i];
    const int first=!c->met;
    c->met=1;
    c->last_contact=(int32_t)w->tick+1;
    if(first&&w->ledger.enabled){
        /* first meeting: a cousin of an earlier form starts with +20 trust; a Social-type perk adds +10 (serial = tick+1, one meeting per tick) */
        const int base=cp_stage_cousin_generation(w,i+1)?20:0;
        const int amount=cp_stage_lineage_perk(w,CP_TYPE_TRUST,w->tick+1,base);
        if(amount>0)add_trust(w,i,amount);
    }
}

/* Loop lab: one echo note judged. Perfect pays 70 % and Good 40 % of the species' liking for song (Rondo 12: +8 and +5), through the mood factor and the
 * night bonus, then add_trust and check_bond: the bond DNA, the event and the journal stay on today's path. No habituation on echo notes. */
void cp_stage_social_song_trust(CpStageWorld *w,int i,int judgement){cp_stage_social_song_trust_skill(w,i,judgement,CP_SOC_SING);}
void cp_stage_social_song_trust_skill(CpStageWorld *w,int i,int judgement,int skill){
    CpStageSocial *s=&w->social;
    CpStageSocialCreature *c=&s->c[i];
    const int sp=species_of(w,i),delta=PREF[sp].skill[skill];
    s->used=1;
    contact(w,i);
    pref_mark(s,sp,skill,delta>0);
    if(delta<=0)return;
    int gain=(delta*(judgement==1?70:40)+50)/100;
    const int moodf=c->mood>=30?150:c->mood>=10?125:100;
    gain=gain*moodf/100;
    if(CP_STAGE_SPECIES[w->wild[i].species].activity==CP_ACT_NOCTURNAL&&cp_stage_daylight(w)<250)gain=gain*3/2;
    if(gain<1)gain=1;
    add_trust(w,i,gain);
}
/* --- orders --- */
static int refuses(const CpStageWorld *w,int i){
    const CpStageSocialCreature *c=&w->social.c[i];
    if(c->bonded||w->social.resolution[species_of(w,i)]==CP_RES_ALLY)return c->mood<=-20;
    if(cp_stage_social_hostile(w,i))return 1;
    if(CP_STAGE_SPECIES[w->wild[i].species].temperament==CP_STAGE_AGGRESSIVE&&c->calm_ticks<=0)return 1;
    return c->mood<=-20;
}
float cp_stage_social_reach(const CpStageWorld *w,const CpStageInput *a){
    if(a->target<1||a->target>w->setup.n)return 0;
    const float r=cp_combat_body_radius(&w->wild[a->target-1].profile);
    switch(a->verb){
        case CP_STAGE_BEFRIEND:return CP_STAGE_SKILLS[a->move<0||a->move>=CP_SOC_COUNT?0:a->move].range+r-.4f;
        case CP_STAGE_GIFT:return GIFT_RANGE+r-.4f;
        case CP_STAGE_INTIMIDATE:return INT_RANGE+r-.4f;
        case CP_STAGE_EAT:return EAT_RANGE+r-.2f;
        default:return 1e9f;   /* observe: stay where you are */
    }
}
static float verb_range(const CpStageInput *a){
    if(a->verb==CP_STAGE_BEFRIEND)return CP_STAGE_SKILLS[a->move].range;
    if(a->verb==CP_STAGE_GIFT)return GIFT_RANGE;
    if(a->verb==CP_STAGE_INTIMIDATE)return INT_RANGE;
    if(a->verb==CP_STAGE_EAT)return EAT_RANGE;
    return 1e9f;
}
static float verb_stamina(const CpStageInput *a){
    if(a->verb==CP_STAGE_BEFRIEND)return CP_STAGE_SKILLS[a->move].stamina;
    if(a->verb==CP_STAGE_GIFT)return GIFT_STAMINA;
    if(a->verb==CP_STAGE_INTIMIDATE)return INT_STAMINA;
    return 0;
}
int cp_stage_social_order_check(CpStageWorld *w,const CpStageInput *a){
    if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
    if(w->respawn_ticks>0)return CP_STAGE_ERR_IN_FIGHT;
    if(a->target<1||a->target>w->setup.n)return -2;
    const int i=a->target-1;
    if(cp_stage_creature_hidden(w,i))return -2;   /* asleep: it cannot be perceived */
    if(a->verb==CP_STAGE_OBSERVE)return 0;   /* a living creature or a carcass (its remains hold clues too) */
    if(a->verb==CP_STAGE_EAT){
        if(!is_dead(&w->wild[i])||cp_stage_social_carcass_meat(w,i)<=0)return -2;
        if(w->social.diet==CP_DIET_HERBIVORE)return CP_STAGE_ERR_DIET;
        if(w->social.food>=CP_SOC_FOOD_MAX)return CP_STAGE_ERR_FULL;
        return 0;
    }
    if(is_dead(&w->wild[i]))return -2;
    if(w->social.stagger>0)return CP_STAGE_ERR_STAGGERED;
    if(a->verb==CP_STAGE_BEFRIEND){
        if(a->move<0||a->move>=CP_SOC_COUNT)return CP_STAGE_ERR_BAD_SKILL;
        if(refuses(w,i))return CP_STAGE_ERR_REFUSES;
    }
    else if(a->verb==CP_STAGE_GIFT){
        if(a->move<0||a->move>=CP_ITEM_COUNT)return CP_STAGE_ERR_BAD_SKILL;
        if(w->social.items[a->move]<=0)return CP_STAGE_ERR_NO_ITEM;
    }
    else if(a->verb==CP_STAGE_INTIMIDATE){
        if(w->social.intimidate_cd>0)return CP_STAGE_ERR_BUSY;
    }
    if(w->player.stamina<verb_stamina(a))return CP_STAGE_ERR_NO_STAMINA;
    return 0;
}

/* --- the per-tick rules --- */
static void end_order(CpStageWorld *w){
    w->order=(CpStageInput){0};
}
static void cancel_action(CpStageWorld *w,int reason){
    CpStageSocial *s=&w->social;
    if(s->act_verb)push(w,CP_STAGE_EV_SOCIAL_CANCELLED,s->act_target,s->act_verb,(float)reason,0,0);
    s->act_verb=s->act_target=s->act_arg=s->act_t=s->act_len=s->act_rhythm=s->act_mult=0;
}
void cp_stage_social_on_fight(CpStageWorld *w,int index){
    CpStageSocial *s=&w->social;
    if(s->act_verb)cancel_action(w,3);
    s->obs_target=s->obs_ticks=s->obs_need=0;
    if(skill_verb(w->order.verb)||w->order.verb==CP_STAGE_OBSERVE)end_order(w);
    const int attacked=w->order.verb==CP_STAGE_ATTACK&&w->order.target==index+1;
    if(!attacked)return;
    const int sp=species_of(w,index);
    CpStageSocialCreature *c=&s->c[index];
    if(c->bonded){
        cp_stage_pack_remove(w,index);
        c->bonded=0;
        c->trust=0;
        if(!cp_stage_family(w,index))s->latched[sp]--;
        if(s->resolution[sp]==CP_RES_ALLY)s->resolution[sp]=CP_RES_OPEN;   /* the alliance is cancelled */
        push(w,CP_STAGE_EV_BOND_BROKEN,index+1,sp,0,0,0);
        for(int j=0;j<w->setup.n;j++)
            if(j!=index&&w->wild[j].species==sp&&cp_stage_family(w,j)==cp_stage_family(w,index)&&!is_dead(&w->wild[j])&&dist2(&w->wild[j],&w->wild[index])<45.f)s->c[j].aggro_ticks=AGGRO_TICKS;
    }
    /* hunting one herd member lowers the herd's trust */
    for(int j=0;j<w->setup.n;j++)
        if(j!=index&&w->wild[j].species==sp&&cp_stage_family(w,j)==cp_stage_family(w,index)&&!is_dead(&w->wild[j])&&dist2(&w->wild[j],&w->wild[index])<30.f)
            s->c[j].trust=(int16_t)clampi(s->c[j].trust-10,0,100);
}
void cp_stage_social_on_kill(CpStageWorld *w,int index){
    CpStageSocial *s=&w->social;
    if(cp_stage_family(w,index))return;
    const int sp=species_of(w,index);
    s->kills[sp]++;
    if(!(w->parts.kill_paid[index]&&cp_stage_grazer_nest(w,index)>=0))award(w,encounter_reward(w,index,6,12),CP_DNA_KILL,index+1);   /* R4: the herd fills up again in seconds, so each of its places pays once */
    s->items[CP_ITEM_MEAT]++;     /* a meat chunk from the carcass (gifts need a source until pick/eat exist) */
    if(s->resolution[sp]==CP_RES_OPEN&&s->kills[sp]>=HUNT_NEED)resolve_species(w,sp,CP_RES_HUNTED,index+1);
}

static int next_u32(CpStageSocial *s){
    return (int)(cp_rng_u32(&s->rng)>>1);
}
static void apply_skill(CpStageWorld *w,int i,int sk){
    CpStageSocial *s=&w->social;
    CpStageSocialCreature *c=&s->c[i];
    const int sp=species_of(w,i),t=(int)w->tick;
    /* the rival's roll is drawn whether or not a rival is near (fixed draws per decision) */
    const int roll=next_u32(s)%1000;
    int heckler=0;
    for(int j=0;j<w->setup.n;j++)
        if(j!=i&&HECKLER[species_of(w,j)]&&!is_dead(&w->wild[j])&&dist2(&w->wild[j],&w->wild[i])<HERALD_RANGE)heckler=1;
    if(heckler&&roll<HECKLE_PERMILLE){
        add_mood(c,-5);
        s->stagger=STAGGER_TICKS;
        push(w,CP_STAGE_EV_SOCIAL_CANCELLED,i+1,CP_STAGE_BEFRIEND,2.f,0,0);
        s->act_rhythm=-1;   /* tells the caller the skill was heckled */
        return;
    }
    const int delta=PREF[sp].skill[sk];
    pref_mark(s,sp,sk,delta>0);
    int gain,mult=100;
    if(delta<=0)gain=delta;
    else{
        const int rhythm=(sk==CP_SOC_SING||sk==CP_SOC_DANCE)&&s->act_rhythm>0;
        const int timing=rhythm?150:100,combo=c->combo==0?100:c->combo==1?150:200;
        mult=timing*combo/100;
        if(mult>200)mult=200;
        int hab=100;
        if(c->hab_tick[sk]&&t+1-c->hab_tick[sk]<HAB_WINDOW){
            if(c->hab_n[sk]<255)c->hab_n[sk]++;
        }
        else c->hab_n[sk]=0;
        hab=c->hab_n[sk]==0?100:c->hab_n[sk]==1?50:25;
        const int mood=c->mood,moodf=mood>=30?150:mood>=10?125:100;
        gain=(int)((long long)delta*moodf*mult*hab/1000000LL);
        if(gain<1)gain=1;
        /* W8, G68: a nocturnal creature trusts in the dark (+50% while the light is below a quarter) */
        if(CP_STAGE_SPECIES[w->wild[i].species].activity==CP_ACT_NOCTURNAL&&cp_stage_daylight(w)<250){
            gain=gain*3/2;
            mult=mult*3/2;
        }
    }
    c->hab_tick[sk]=t+1;
    contact(w,i);
    add_trust(w,i,gain);
    push(w,CP_STAGE_EV_SKILL,i+1,sk|(s->act_rhythm>0?256:0)|(c->combo<<9),(float)gain,(float)mult,(float)c->trust);
}
void cp_stage_social_nest_skill(CpStageWorld *w,int i,int sk){
    int old=w->social.act_rhythm;
    w->social.act_rhythm=beat_offset(w,i,w->tick)<=CP_SOC_WINDOW;
    apply_skill(w,i,sk);
    w->social.act_rhythm=old;
}
static void apply_gift(CpStageWorld *w,int i,int item){
    CpStageSocial *s=&w->social;
    CpStageSocialCreature *c=&s->c[i];
    const int sp=species_of(w,i),delta=PREF[sp].gift[item];
    s->items[item]--;
    pref_mark(s,sp,4+item,delta>0);
    contact(w,i);
    int calm=0;
    if(item==CP_ITEM_MEAT&&HERBIVORE[sp]){
        /* an insult, and the herd saw it */
        add_mood(c,-15);
        for(int j=0;j<w->setup.n;j++)
            if(j!=i&&w->wild[j].species==sp&&!is_dead(&w->wild[j])&&dist2(&w->wild[j],&w->wild[i])<20.f)
                s->c[j].trust=(int16_t)clampi(s->c[j].trust-5,0,100);
    }
    else if(delta>=10){
        add_mood(c,10);
        c->calm_ticks=CALM_TICKS;
        c->aggro_ticks=0;
        calm=1;
    }
    else if(delta<=-10)add_mood(c,delta/2);
    add_trust(w,i,delta);
    deed(w,CP_DEED_GIFTS,i+1);
    push(w,CP_STAGE_EV_GIFT,i+1,item,(float)delta,(float)calm,(float)c->trust);
}
static void apply_intimidate(CpStageWorld *w,int i){
    CpStageSocial *s=&w->social;
    const CpStageCreature *e=&w->wild[i];
    const CpStageSpecies *sp=&CP_STAGE_SPECIES[e->species];
    const int a=next_u32(s)%20,b=next_u32(s)%20;   /* two draws, always */
    const CpCombatProfile *p=&w->player.profile;
    const int mine=6*(p->mouth+p->charge+p->spit+p->tail+p->guard)+(int)(20.f*w->player.hp/p->hp)+a;
    const int base=sp->temperament==CP_STAGE_TIMID?20:sp->temperament==CP_STAGE_TERRITORIAL?60:80;
    const int theirs=base+(int)(e->profile.hp/4)+b;
    const int win=mine>theirs;
    s->intimidate_cd=INT_COOLDOWN;
    if(win){
        deed(w,CP_DEED_INTIMIDATIONS,i+1);
        s->c[i].leave_ticks=LEAVE_TICKS;
        s->c[i].aggro_ticks=0;
    }
    push(w,CP_STAGE_EV_INTIMIDATE,i+1,0,(float)win,(float)mine,(float)theirs);
}
static void begin_action(CpStageWorld *w,int i){
    CpStageSocial *s=&w->social;
    const CpStageInput *o=&w->order;
    int windup,active,recovery,sk=-1;
    if(o->verb==CP_STAGE_BEFRIEND){
        sk=o->move;
        windup=CP_STAGE_SKILLS[sk].windup;active=CP_STAGE_SKILLS[sk].active;recovery=CP_STAGE_SKILLS[sk].recovery;
    }
    else if(o->verb==CP_STAGE_GIFT){windup=GIFT_WINDUP;active=GIFT_ACTIVE;recovery=GIFT_RECOVERY;}
    else{windup=INT_WINDUP;active=INT_ACTIVE;recovery=INT_RECOVERY;}
    w->player.stamina-=verb_stamina(o);
    if(w->player.stamina<0)w->player.stamina=0;
    s->act_verb=o->verb;s->act_target=o->target;s->act_arg=o->move;s->act_t=0;s->act_len=windup+active+recovery;
    s->act_rhythm=0;s->act_mult=windup;   /* act_mult doubles as the wind-up length while the action runs */
    if(sk>=0){
        CpStageSocialCreature *c=&s->c[i];
        const int t=(int)w->tick;
        if(c->last_skill>0&&c->last_skill!=sk+1&&t-c->last_skill_tick<=COMBO_WINDOW){if(c->combo<2)c->combo++;}
        else c->combo=0;
        c->last_skill=sk+1;
        c->last_skill_tick=t;
        contact(w,i);
    }
}
static void social_events(CpStageWorld *w){
    CpStageSocial *s=&w->social;
    const int t=(int)w->tick;
    for(int i=0;i<w->setup.n;i++){
        CpStageSocialCreature *c=&s->c[i];
        if(cp_stage_family(w,i))continue; /* own species: no template discovery, drift, or trust decay */
        if(c->calm_ticks>0)c->calm_ticks--;
        if(c->leave_ticks>0)c->leave_ticks--;
        if(c->aggro_ticks>0)c->aggro_ticks--;
        if(c->last_contact>0&&c->trust>0){
            const int idle=t+1-c->last_contact;
            if(idle>=DECAY_IDLE&&(idle-DECAY_IDLE)%DECAY_EVERY==0)c->trust--;
        }
        if((t+i)%30==0){
            const uint32_t d=cp_rng_u32(&s->rng);   /* one draw per drift step, always */
            if(c->mood>0)c->mood--;else if(c->mood<0)c->mood++;
            if(d&1)add_mood(c,(d&2)?1:-1);
            /* nocturnal species shift at dusk (P4, W8): they are livelier in the dark and sullen in the light */
            if(CP_STAGE_SPECIES[w->wild[i].species].activity==CP_ACT_NOCTURNAL&&!is_dead(&w->wild[i])){
                if(cp_stage_daylight(w)<250&&c->mood<10)add_mood(c,1);
                else if(cp_stage_daylight(w)>=750&&c->mood>-10)add_mood(c,-1);
            }
        }
        if(!is_dead(&w->wild[i])){
            const int sp=w->wild[i].species;
            if(!(s->species_seen&(1u<<sp))&&dist2(&w->player,&w->wild[i])<=30.f&&!cp_stage_creature_hidden(w,i)){
                s->species_seen|=1u<<sp;
                s->first_met[sp]=t+1;
                award(w,3,CP_DNA_SEEN,i+1);
            }
        }
    }
    if(t%CP_SOC_FOOD_DECAY==CP_SOC_FOOD_DECAY-1&&s->food>0)s->food--;
    /* exploration: the first entry into each 40 m cell, 40 DNA at most */
    if(s->n_explored<CP_SOC_EXPLORE_MAX){
        const int cx=(int)floorf(w->player.x/40.f),cz=(int)floorf(w->player.z/40.f),id=(cx+1000)*2048+(cz+1000);
        int seen=0;
        for(int k=0;k<s->n_explored;k++)if(s->explored[k]==id)seen=1;
        if(!seen){
            s->explored[s->n_explored++]=id;
            award(w,1,CP_DNA_EXPLORE,0);
        }
    }
}
void cp_stage_social_step(CpStageWorld *w){
    CpStageSocial *s=&w->social;
    if(s->stagger>0)s->stagger--;
    if(s->intimidate_cd>0)s->intimidate_cd--;
    social_events(w);
    const CpStageInput *o=&w->order;
    if(s->act_verb&&(o->verb!=s->act_verb||o->target!=s->act_target))cancel_action(w,1);
    if(s->obs_target&&!(o->verb==CP_STAGE_OBSERVE&&o->target==s->obs_target)){
        if(s->obs_ticks>0)push(w,CP_STAGE_EV_SOCIAL_CANCELLED,s->obs_target,CP_STAGE_OBSERVE,1.f,0,0);
        s->obs_target=s->obs_ticks=s->obs_need=0;
    }
    if(w->active>=0)return;
    if(o->verb==CP_STAGE_GIFT){
        CpStageInput gift=*o;int handled=0;
        int rc=cp_stage_grazer_order(w,&gift,&handled);
        if(handled){if(rc){w->last_error=rc;end_order(w);}return;}
    }
    if(skill_verb(o->verb)){
        const int i=o->target-1;
        if(o->verb==CP_STAGE_EAT&&i>=0&&i<w->setup.n){
            const CpStageCreature *e=&w->wild[i];
            if(!is_dead(e)||cp_stage_social_carcass_meat(w,i)<=0||s->food>=CP_SOC_FOOD_MAX){
                if(s->act_verb)cancel_action(w,6);
                end_order(w);
                return;
            }
            if(!s->act_verb){
                if(dist2(&w->player,e)-cp_combat_body_radius(&e->profile)>EAT_RANGE+.05f)return;
                s->act_verb=CP_STAGE_EAT;s->act_target=o->target;s->act_arg=0;s->act_t=0;s->act_len=0;s->act_rhythm=0;s->act_mult=0;
                return;
            }
            if(dist2(&w->player,e)-cp_combat_body_radius(&e->profile)>EAT_RANGE+2.5f){cancel_action(w,4);end_order(w);return;}
            if(++s->act_t%CP_SOC_BITE_TICKS==0){
                CpStageSocialCreature *c=&s->c[i];
                const int before=s->food;
                int bite=CP_SOC_BITE_FOOD;
                if(w->ledger.enabled){      /* Hunter-line types get +10% carcass food per bite */
                    const int adj=cp_stage_lineage_perk(w,CP_TYPE_MEAT,w->tick+1,bite);
                    if(adj>0)bite=adj;
                    deed(w,CP_DEED_MEAT,i+1);
                }
                s->food=s->food+bite>CP_SOC_FOOD_MAX?CP_SOC_FOOD_MAX:s->food+bite;
                c->eaten++;
                cp_stage_meter_add(w,0,CP_STAGE_METERS[0].refill);
                if(w->player.hp>0){w->player.hp+=CP_SOC_BITE_HEAL;if(w->player.hp>w->player.profile.hp)w->player.hp=w->player.profile.hp;}   /* A243.2 */
                if(!c->carcass_seen){c->carcass_seen=1;award(w,encounter_reward(w,i,3,6),CP_DNA_CARCASS,i+1);}
                const int left=CP_SOC_CARCASS_BITES-c->eaten;
                if(left<=0)s->items[CP_ITEM_BONE]++;
                push(w,CP_STAGE_EV_EAT,i+1,left,(float)(s->food-before),(float)s->food,(float)s->items[CP_ITEM_BONE]);
            }
            return;
        }
        if(i<0||i>=w->setup.n||is_dead(&w->wild[i])){
            cancel_action(w,-2);
            w->last_error=-2;
            end_order(w);
            return;
        }
        const float gap=dist2(&w->player,&w->wild[i])-cp_combat_body_radius(&w->wild[i].profile),range=verb_range(o);
        if(!s->act_verb){
            if(gap>range+.05f)return;   /* still walking in */
            int rc=0;
            if(o->verb==CP_STAGE_BEFRIEND&&refuses(w,i))rc=CP_STAGE_ERR_REFUSES;
            else if(o->verb==CP_STAGE_GIFT&&s->items[o->move]<=0)rc=CP_STAGE_ERR_NO_ITEM;
            else if(o->verb==CP_STAGE_INTIMIDATE&&s->intimidate_cd>0)rc=CP_STAGE_ERR_BUSY;
            else if(s->stagger>0)rc=CP_STAGE_ERR_STAGGERED;
            else if(w->player.stamina<verb_stamina(o))rc=CP_STAGE_ERR_NO_STAMINA;
            if(rc){
                push(w,CP_STAGE_EV_SOCIAL_CANCELLED,o->target,o->verb,(float)rc,0,0);
                w->last_error=rc;
                end_order(w);
                return;
            }
            begin_action(w,i);
            return;
        }
        if(gap>range+2.5f){cancel_action(w,4);end_order(w);return;}
        s->act_t++;
        const int windup=s->act_mult;
        int active=0;
        if(o->verb==CP_STAGE_BEFRIEND)active=CP_STAGE_SKILLS[s->act_arg].active;
        else if(o->verb==CP_STAGE_GIFT)active=GIFT_ACTIVE;
        else active=INT_ACTIVE;
        if(s->act_t==windup&&o->verb==CP_STAGE_BEFRIEND)s->act_rhythm=beat_offset(w,i,w->tick)<=CP_SOC_WINDOW?1:0;
        if(s->act_t==windup+active){
            if(o->verb==CP_STAGE_BEFRIEND){
                const int sk=s->act_arg;
                apply_skill(w,i,sk);
                if(s->act_rhythm<0){          /* heckled: the skill is lost */
                    s->act_verb=0;s->act_t=s->act_len=s->act_rhythm=s->act_mult=0;
                    end_order(w);
                    return;
                }
            }
            else if(o->verb==CP_STAGE_GIFT)apply_gift(w,i,s->act_arg);
            else apply_intimidate(w,i);
        }
        if(s->act_t>=s->act_len){
            s->act_verb=0;s->act_t=s->act_len=s->act_rhythm=s->act_mult=0;
            end_order(w);
        }
        return;
    }
    if(o->verb==CP_STAGE_OBSERVE){
        const int i=o->target-1;
        if(i<0||i>=w->setup.n){
            w->last_error=-2;
            end_order(w);
            return;
        }
        const int sp=w->wild[i].species;
        if(s->obs_items[sp]>=CP_SOC_CHAIN_ITEMS){
            push(w,CP_STAGE_EV_SOCIAL_CANCELLED,o->target,CP_STAGE_OBSERVE,6.f,0,0);
            end_order(w);
            return;
        }
        const CpStageSpecies *spec=&CP_STAGE_SPECIES[sp];
        const float d=dist2(&w->player,&w->wild[i]);
        const int dead=is_dead(&w->wild[i]);
        const int seen=!dead&&(cp_stage_social_hostile(w,i)||(spec->temperament==CP_STAGE_TIMID&&d<spec->sight*.5f)||d<3.f);
        if(d>CP_SOC_OBSERVE_RANGE||seen||w->player.speed>1.f){
            if(s->obs_ticks>0)push(w,CP_STAGE_EV_SOCIAL_CANCELLED,o->target,CP_STAGE_OBSERVE,5.f,0,0);
            s->obs_ticks=s->obs_need=0;
            return;
        }
        s->obs_target=o->target;
        if(s->obs_ticks==0&&w->ledger.enabled){      /* clue start: a Wary-type perk shortens the watch by 20% (serial = tick+1) */
            const int need=cp_stage_lineage_perk(w,CP_TYPE_OBSERVE,w->tick+1,CP_SOC_OBSERVE_TICKS);
            s->obs_need=need>0&&need<CP_SOC_OBSERVE_TICKS?need:0;
        }
        if(++s->obs_ticks>=(s->obs_need?s->obs_need:CP_SOC_OBSERVE_TICKS)){
            const int item=s->obs_items[sp]++;
            if(sp==2){
                if(!dead&&w->recipes.wild_calcium[i]>=20){
                    w->recipes.wild_calcium[i]-=20;w->recipes.used=1;
                    push(w,CP_STAGE_EV_VOLLEY,i+1,CB_SPINE_VOLLEY,20,w->wild[i].x+w->wild[i].fx*7,w->wild[i].z+w->wild[i].fz*7);
                    cp_stage_recipe_clue(w,0);
                }
                if(dead&&w->recipes.quill_carcass[i])cp_stage_recipe_clue(w,2);
            }
            s->obs_ticks=0;s->obs_need=0;
            deed(w,CP_DEED_OBSERVATIONS,o->target);
            push(w,CP_STAGE_EV_OBSERVE,o->target,item,(float)sp,(float)s->obs_items[sp],0);
            if(s->obs_items[sp]>=CP_SOC_CHAIN_ITEMS){
                const int mv=CP_STAGE_CHAINS[sp].move;
                if(mv>=0&&mv<CB_MOVE_COUNT&&!(CP_COMBAT_MOVES[mv].flags&CB_F_SELF))s->learned|=1u<<mv;
                push(w,CP_STAGE_EV_CHAIN_DONE,o->target,mv,(float)sp,0,0);
                s->obs_target=0;
                end_order(w);
            }
        }
    }
}

/* --- text commands: befriend #id <skill>, gift #id <item>, observe #id, intimidate #id --- */
static int find_name(const char *name,const char *const *names,int n){
    for(int i=0;i<n;i++)if(strcasecmp(name,names[i])==0)return i;
    char *end;
    long v=strtol(name,&end,10);
    if(*name&&!*end&&v>=0&&v<n)return (int)v;
    return -1;
}
int cp_stage_social_parse(const char *text,CpStageInput *out,int *rc){
    CpStageInput a={0};
    char extra,word[32];
    const char *skill_names[CP_SOC_COUNT];
    for(int i=0;i<CP_SOC_COUNT;i++)skill_names[i]=CP_STAGE_SKILLS[i].name;
    *rc=0;
    if(sscanf(text,"befriend #%d %31s %c",&a.target,word,&extra)==2){
        a.verb=CP_STAGE_BEFRIEND;
        a.move=find_name(word,skill_names,CP_SOC_COUNT);
        if(a.move<0)*rc=CP_STAGE_ERR_BAD_SKILL;
    }
    else if(sscanf(text,"gift #%d %31s %c",&a.target,word,&extra)==2){
        a.verb=CP_STAGE_GIFT;
        a.move=find_name(word,CP_STAGE_ITEM_NAMES,CP_ITEM_COUNT);
        if(a.move<0)*rc=CP_STAGE_ERR_BAD_SKILL;
    }
    else if(sscanf(text,"observe #%d %c",&a.target,&extra)==1)a.verb=CP_STAGE_OBSERVE;
    else if(sscanf(text,"intimidate #%d %c",&a.target,&extra)==1)a.verb=CP_STAGE_INTIMIDATE;
    else if(sscanf(text,"eat #%d %c",&a.target,&extra)==1)a.verb=CP_STAGE_EAT;
    else return 0;
    *out=a;
    return 1;
}
int cp_stage_social_legal(const CpStageWorld *w,int verb){
    const CpStageSocial *s=&w->social;
    if(w->active>=0||w->respawn_ticks>0)return 0;
    if(verb==CP_STAGE_EAT){
        for(int i=0;i<w->recipes.n_stones;i++)if(w->recipes.stones[i].inspected<4&&w->recipes.mineral<100)return 1;
        for(int i=0;i<w->parts.n_nodes;i++)if(w->parts.nodes[i].inspected&&w->recipes.old_units[i]&&w->recipes.calcium<100&&s->diet!=CP_DIET_HERBIVORE)return 1;
        for(int i=0;i<w->setup.n;i++)if(cp_stage_social_carcass_meat(w,i)>0)return s->diet!=CP_DIET_HERBIVORE&&s->food<CP_SOC_FOOD_MAX;
        return 0;
    }
    if(verb==CP_STAGE_OBSERVE)return w->setup.n>0;
    /* the verbs below are listed only when at least one creature would accept them right now (the same checks as the order) */
    for(int i=0;i<w->setup.n;i++){
        if(is_dead(&w->wild[i]))continue;
        if(s->stagger>0)return 0;
        if(verb==CP_STAGE_BEFRIEND&&!refuses(w,i)&&w->player.stamina>=CP_STAGE_SKILLS[CP_SOC_SING].stamina)return 1;   /* sing is the probe skill */
        if(verb==CP_STAGE_INTIMIDATE&&s->intimidate_cd<=0&&w->player.stamina>=INT_STAMINA)return 1;
        if(verb==CP_STAGE_GIFT&&w->player.stamina>=GIFT_STAMINA){
            for(int k=0;k<CP_ITEM_COUNT;k++)if(s->items[k]>0)return 1;
        }
    }
    return 0;
}

/* --- observation --- */
typedef struct { char *out;size_t cap,used;int failed; } Buf;
static void bp(Buf *b,const char *fmt,...){
    if(b->failed)return;
    va_list args;
    va_start(args,fmt);
    const int n=vsnprintf(b->out+b->used,b->cap-b->used,fmt,args);
    va_end(args);
    if(n<0||(size_t)n>=b->cap-b->used){b->failed=1;return;}
    b->used+=(size_t)n;
}
static const char *TEMPER[3]={"timid","territorial","aggressive"};
static const char *REL[4]={"stranger","neutral","trusted","ally"};
static const char *RES[3]={"open","ally","hunted"};
static const char *mood_label(int m){return m<=-20?"upset":m<0?"wary":m<20?"calm":"joyful";}
static const char *trust_band(const CpStageSocialCreature *c){
    return c->bonded?"bonded":c->trust>=40?"high":c->trust>=15?"mid":c->trust>0?"low":"none";
}
int cp_stage_social_creature_json(const CpStageWorld *w,int i,char *out,size_t cap){
    const CpStageSocial *s=&w->social;
    const CpStageSocialCreature *c=&s->c[i];
    const int sp=species_of(w,i);
    Buf b={out,cap,0,0};
    bp(&b,",\"temper\":\"%s\",\"diet\":\"%s\",\"relationship\":\"%s\",\"trust\":%d,\"trust_band\":\"%s\",\"bonded\":%s,\"mood\":\"%s\",\"mood_n\":%d,\"beat_in\":%d,\"hostile\":%s,\"calm\":%s,\"leaving\":%s,\"refuses_social\":%s",
       TEMPER[CP_STAGE_SPECIES[sp].temperament],HERBIVORE[sp]?"herbivore":(sp==4||sp==6)?"omnivore":"carnivore",REL[cp_stage_social_relationship(w,i)],c->trust,trust_band(c),c->bonded?"true":"false",
       mood_label(c->mood),c->mood,cp_stage_social_beat_in(w,i),cp_stage_social_hostile(w,i)?"true":"false",c->calm_ticks>0?"true":"false",c->leave_ticks>0?"true":"false",refuses(w,i)?"true":"false");
    bp(&b,",\"known_likes\":[");
    int n=0;
    for(int k=0;k<8;k++)if(cp_stage_social_pref(w,sp,k)>0){
        bp(&b,"%s\"%s\"",n++?",":"",k<4?CP_STAGE_SKILLS[k].name:CP_STAGE_ITEM_NAMES[k-4]);
    }
    bp(&b,"],\"known_dislikes\":[");
    n=0;
    for(int k=0;k<8;k++)if(cp_stage_social_pref(w,sp,k)<0){
        bp(&b,"%s\"%s\"",n++?",":"",k<4?CP_STAGE_SKILLS[k].name:CP_STAGE_ITEM_NAMES[k-4]);
    }
    bp(&b,"]");
    return b.failed?-1:(int)b.used;
}
int cp_stage_social_json(const CpStageWorld *w,char *out,size_t cap){
    const CpStageSocial *s=&w->social;
    Buf b={out,cap,0,0};
    bp(&b,"{\"first_growth_dna\":%d,\"dna_total\":%d,\"dna_balance\":%d,\"dna_sources\":{\"kill\":%d,\"bond\":%d,\"ally\":%d,\"dominate\":%d,\"carcass\":%d,\"explore\":%d,\"species_seen\":%d,\"duplicate_part\":%d,\"fossil\":%d,\"old_carcass\":%d,\"shard\":%d},",
       CP_STAGE_FIRST_GROWTH_DNA,s->dna_total,s->dna_balance,s->dna_by_source[CP_DNA_KILL],s->dna_by_source[CP_DNA_BOND],s->dna_by_source[CP_DNA_ALLY],s->dna_by_source[CP_DNA_DOMINATE],
       s->dna_by_source[CP_DNA_CARCASS],s->dna_by_source[CP_DNA_EXPLORE],s->dna_by_source[CP_DNA_SEEN],s->dna_by_source[CP_DNA_DUPLICATE],s->dna_by_source[CP_DNA_FOSSIL],s->dna_by_source[CP_DNA_OLD_CARCASS],s->dna_by_source[CP_DNA_SHARD]);
    bp(&b,"\"food\":{\"meter\":%d,\"max\":%d,\"diet\":\"%s\"},",s->food,CP_SOC_FOOD_MAX,s->diet==CP_DIET_HERBIVORE?"herbivore":s->diet==CP_DIET_CARNIVORE?"carnivore":"omnivore");
    bp(&b,"\"inventory\":{");
    for(int k=0;k<CP_ITEM_COUNT;k++)bp(&b,"%s\"%s\":%d",k?",":"",CP_STAGE_ITEM_NAMES[k],s->items[k]);
    bp(&b,"},\"progress\":{\"resolved\":%d,\"total\":%d},\"species\":[",cp_stage_social_species_resolved(w),cp_stage_social_species_present(w));
    int comma=0,mask=0;
    for(int i=0;i<w->setup.n;i++){
        if(cp_stage_family(w,i))continue;
        const int sp=w->wild[i].species;
        if(mask&(1<<sp))continue;
        mask|=1<<sp;
        bp(&b,"%s{\"name\":\"%s\",\"temper\":\"%s\",\"seen\":%s,\"bonded\":%d,\"kills\":%d,\"need\":%d,\"resolution\":\"%s\"}",comma?",":"",CP_STAGE_SPECIES[sp].name,
           TEMPER[CP_STAGE_SPECIES[sp].temperament],(s->species_seen&(1u<<sp))?"true":"false",s->latched[sp],s->kills[sp],ALLY_NEED,RES[s->resolution[sp]]);
        comma=1;
    }
    bp(&b,"],\"observe\":[");
    comma=0;
    mask=0;
    for(int i=0;i<w->setup.n;i++){
        if(cp_stage_family(w,i))continue;
        const int sp=w->wild[i].species;
        if(mask&(1<<sp))continue;
        mask|=1<<sp;
        const int n=s->obs_items[sp];
        if(n==0&&s->obs_target!=i+1)continue;
        bp(&b,"%s{\"species\":\"%s\",\"chain\":\"%s\",\"revealed\":[",comma?",":"",CP_STAGE_SPECIES[sp].name,CP_STAGE_CHAINS[sp].id);
        for(int k=0;k<n;k++){
            bp(&b,"%s\"%s\"",k?",":"",CP_STAGE_CHAINS[sp].observe[k]);
        }
        bp(&b,"],\"total\":%d,\"complete\":%s,\"progress\":%d,\"progress_max\":%d",CP_SOC_CHAIN_ITEMS,n>=CP_SOC_CHAIN_ITEMS?"true":"false",
           s->obs_target==i+1?s->obs_ticks:0,s->obs_need?s->obs_need:CP_SOC_OBSERVE_TICKS);
        if(n>=CP_SOC_CHAIN_ITEMS)bp(&b,",\"trait\":\"%s\",\"teaches\":\"%s\"",CP_STAGE_CHAINS[sp].trait,CP_STAGE_CHAINS[sp].move>=0?cp_combat_move_name(CP_STAGE_CHAINS[sp].move):"none");
        bp(&b,"}");
        comma=1;
    }
    bp(&b,"],\"skills\":[");
    for(int k=0;k<CP_SOC_COUNT;k++){
        const CpStageSkill *sk=&CP_STAGE_SKILLS[k];
        bp(&b,"%s{\"id\":%d,\"name\":\"%s\",\"windup_ticks\":%d,\"active_ticks\":%d,\"recover_ticks\":%d,\"range_m\":%.1f,\"stamina_cost\":%.1f}",k?",":"",k,sk->name,sk->windup,sk->active,sk->recovery,sk->range,sk->stamina);
    }
    bp(&b,"],\"beat_ticks\":%d,\"rhythm_window\":%d,\"stagger\":%d,\"intimidate_cooldown\":%d,\"action\":",CP_SOC_BEAT,CP_SOC_WINDOW,s->stagger,s->intimidate_cd);
    if(s->act_verb)bp(&b,"{\"verb\":\"%s\",\"target\":%d,\"t\":%d,\"len\":%d,\"windup\":%d}",s->act_verb==CP_STAGE_BEFRIEND?"befriend":s->act_verb==CP_STAGE_GIFT?"gift":s->act_verb==CP_STAGE_EAT?"eat":"intimidate",s->act_target,s->act_t,s->act_len,s->act_mult);
    else bp(&b,"null");
    bp(&b,"}");
    return b.failed?-1:(int)b.used;
}
static const char *source_name(int k){
    static const char *n[CP_DNA_SOURCES]={"kill","bond","ally","dominate","carcass","explore","species_seen","duplicate_part","fossil","old_carcass","shard","task"};
    return k>=0&&k<CP_DNA_SOURCES?n[k]:"unknown";
}
int cp_stage_social_event_json(const CpStageEvent *e,char *out,size_t cap){
    Buf b={out,cap,0,0};
    switch(e->type){
        case CP_STAGE_EV_SKILL:
            bp(&b,"{\"tick\":%u,\"type\":\"skill\",\"target\":%d,\"skill\":\"%s\",\"trust_gain\":%.0f,\"trust\":%.0f,\"multiplier\":%.0f,\"in_rhythm\":%s,\"combo\":%d}",e->tick,e->target,CP_STAGE_SKILLS[e->move&255].name,
               e->value,e->z,e->x,(e->move&256)?"true":"false",(e->move>>9)&3);break;
        case CP_STAGE_EV_GIFT:
            bp(&b,"{\"tick\":%u,\"type\":\"gift\",\"target\":%d,\"item\":\"%s\",\"trust_change\":%.0f,\"trust\":%.0f,\"calmed\":%s}",e->tick,e->target,CP_STAGE_ITEM_NAMES[e->move],e->value,e->z,e->x>0?"true":"false");break;
        case CP_STAGE_EV_BOND_MADE:bp(&b,"{\"tick\":%u,\"type\":\"bond_made\",\"target\":%d,\"species\":\"%s\"}",e->tick,e->target,CP_STAGE_SPECIES[e->move].name);break;
        case CP_STAGE_EV_BOND_BROKEN:bp(&b,"{\"tick\":%u,\"type\":\"bond_broken\",\"target\":%d,\"species\":\"%s\"}",e->tick,e->target,CP_STAGE_SPECIES[e->move].name);break;
        case CP_STAGE_EV_SPECIES_RESOLVED:bp(&b,"{\"tick\":%u,\"type\":\"species_resolved\",\"species\":\"%s\",\"how\":\"%s\"}",e->tick,CP_STAGE_SPECIES[e->move].name,e->value==CP_RES_ALLY?"ally":"dominate");break;
        case CP_STAGE_EV_DNA:bp(&b,"{\"tick\":%u,\"type\":\"dna\",\"amount\":%.0f,\"source\":\"%s\",\"dna_total\":%.0f,\"dna_balance\":%.0f}",e->tick,e->value,source_name(e->move),e->x,e->z);break;
        case CP_STAGE_EV_OBSERVE:bp(&b,"{\"tick\":%u,\"type\":\"observe\",\"target\":%d,\"species\":\"%s\",\"clue_index\":%d,\"revealed\":%.0f,\"clue\":\"%s\"}",e->tick,e->target,CP_STAGE_SPECIES[(int)e->value].name,e->move,e->x,CP_STAGE_CHAINS[(int)e->value].observe[e->move]);break;
        case CP_STAGE_EV_CHAIN_DONE:bp(&b,"{\"tick\":%u,\"type\":\"chain_complete\",\"target\":%d,\"species\":\"%s\",\"chain\":\"%s\",\"learned\":\"%s\"}",e->tick,e->target,CP_STAGE_SPECIES[(int)e->value].name,CP_STAGE_CHAINS[(int)e->value].id,e->move>=0&&e->move<CB_MOVE_COUNT?cp_combat_move_name(e->move):"none");break;
        case CP_STAGE_EV_INTIMIDATE:bp(&b,"{\"tick\":%u,\"type\":\"intimidate\",\"target\":%d,\"success\":%s,\"display\":%.0f,\"resolve\":%.0f}",e->tick,e->target,e->value>0?"true":"false",e->x,e->z);break;
        case CP_STAGE_EV_SOCIAL_CANCELLED:{
            const int r=(int)e->value;
            const char *why=r<0?cp_stage_order_error(r):r==1?"order_changed":r==2?"rival_heckle":r==3?"fight":r==4?"out_of_range":r==5?"seen":r==6?"nothing_to_learn":"cancelled";
            bp(&b,"{\"tick\":%u,\"type\":\"social_cancelled\",\"target\":%d,\"reason\":\"%s\"}",e->tick,e->target,why);
            break;
        }
        case CP_STAGE_EV_RECIPE:bp(&b,"{\"tick\":%u,\"type\":\"recipe_state\",\"recipe\":\"bone_spines\",\"state\":%d,\"source\":%d}",e->tick,e->move,e->target);break;
        case CP_STAGE_EV_VOLLEY:bp(&b,"{\"tick\":%u,\"type\":\"spine_volley\",\"target\":%d,\"x\":%.3f,\"z\":%.3f}",e->tick,e->target,e->x,e->z);break;
        case CP_STAGE_EV_EAT:bp(&b,"{\"tick\":%u,\"type\":\"eat\",\"target\":%d,\"bites_left\":%d,\"food_gain\":%.0f,\"food\":%.0f,\"bones\":%.0f}",e->tick,e->target,e->move,e->value,e->x,e->z);break;
        case CP_STAGE_EV_PART_FOUND:{
            static const char *sources[]={"kill","ally","carcass","fossil","old_carcass"};
            if(e->target<0||e->target>=CP_STAGE_PART_COUNT||e->move<0||e->move>4)return 0;
            bp(&b,"{\"tick\":%u,\"type\":\"part_found\",\"part\":\"%s\",\"source\":\"%s\",\"duplicate\":%s}",e->tick,CP_STAGE_PARTS[e->target].id,sources[e->move],e->value?"true":"false");break;
        }
        case CP_STAGE_EV_INSPECTED:bp(&b,"{\"tick\":%u,\"type\":\"inspected\",\"target\":%d}",e->tick,e->target);break;
        case CP_STAGE_EV_PART_BOUGHT:bp(&b,"{\"tick\":%u,\"type\":\"part_bought\",\"part\":\"%s\",\"kind\":%d,\"price\":%.0f}",e->tick,CP_STAGE_PARTS[e->target].id,e->move,e->value);break;
        case CP_STAGE_EV_EDIT_ACCEPTED:bp(&b,"{\"tick\":%u,\"type\":\"edit_accepted\"}",e->tick);break;
        case CP_STAGE_EV_SHARD_FOUND:
            if(e->move<0||e->move>=CP_STAGE_SHARDS)return 0;
            bp(&b,"{\"tick\":%u,\"type\":\"shard_found\",\"target\":%d,\"index\":%d,\"name\":\"%s\",\"found\":%.0f,\"total\":%d,\"line\":\"%s\",\"line_es\":\"%s\"}",e->tick,e->target,e->move,CP_STAGE_SHARD_NAMES[e->move],e->value,CP_STAGE_SHARDS,CP_STAGE_SHARD_LINES_EN[e->move],CP_STAGE_SHARD_LINES_ES[e->move]);break;
        case CP_STAGE_EV_CAVE:bp(&b,"{\"tick\":%u,\"type\":\"cave\",\"stage\":\"%s\"}",e->tick,e->move==2?"chamber":"passage");break;
        default:return 0;
    }
    return b.failed?0:(int)b.used;
}
int cp_stage_social_carcass_json(const CpStageWorld *w,int i,char *out,size_t cap){
    const int meat=cp_stage_social_carcass_meat(w,i);
    Buf b={out,cap,0,0};
    bp(&b,",\"meat\":%d,\"edible\":%s,\"species_name\":\"%s\"",meat,meat>0&&w->social.diet!=CP_DIET_HERBIVORE?"true":"false",CP_STAGE_SPECIES[w->wild[i].species].name);
    return b.failed?-1:(int)b.used;
}
