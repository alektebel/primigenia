#include "cpore/world.h"
#include "cpore/steer.h"
#include "../../apps/combat_bots.h"
#include <math.h>
#include <stdio.h>
#include <stdarg.h>
#include <string.h>
#include <strings.h>
#include <stdlib.h>
#include <stddef.h>
#ifdef NAV_STATS
#include <time.h>
#endif
/* Lasting species keys (A208): the lore slug, lore/creatures/<slug>.json `id`. One table, append-only; 8..11 have no row yet. */
static const char *const SPECIES_SLUG[CP_STAGE_SPECIES_COUNT]={"rondo","zanco","espinodo","garfio","acechalunas","babosa","brujula","corona"};
const char *cp_stage_species_slug(int species){return species>=0&&species<CP_STAGE_SPECIES_COUNT?SPECIES_SLUG[species]:NULL;}
int cp_stage_species_by_slug(const char *slug){
    if(!slug)return -1;
    for(int i=0;i<CP_STAGE_SPECIES_COUNT;i++)if(SPECIES_SLUG[i]&&!strcmp(SPECIES_SLUG[i],slug))return i;
    return -1;
}
const CpStageSpecies CP_STAGE_SPECIES[CP_STAGE_SPECIES_COUNT]={
    {
        "Rondo",4.4f,20,22,0,CP_STAGE_TIMID,{
            0,0,2,0,0,60,100,4.4f,0,0
        },CP_ACT_DIURNAL
    },
    {
        "Zanco",5.2f,24,26,0,CP_STAGE_TIMID,{
            0,0,2,1,0,70,100,5.2f,0,0
        },CP_ACT_DIURNAL
    },
    {
        "Espinodo",4,24,22,8,CP_STAGE_TERRITORIAL,{
            2,1,0,2,1,100,100,4,0,0
        },CP_ACT_DIURNAL
    },
    {
        "Garfio",5.8f,28,24,28,CP_STAGE_AGGRESSIVE,{
            3,0,0,1,0,100.56f,100,5.8f,0,0     /* hp 80 x 1.257 (A188): the face-off Garfio stalks and hurts the starter ~16 % less per hp; 1.257 puts it back at about half (tests/test_pack.c, 200 seeds). Starting value. */
        },CP_ACT_DIURNAL
    },
    {
        /* C2 secrets (W8, G68): the nocturnal creature. Asleep and hidden while the day is bright, a stealthy ambusher at night. */
        "Acechalunas",5.4f,30,28,6,CP_STAGE_TERRITORIAL,{
            1,0,0,2,0,70,100,5.4f,0,0
        },CP_ACT_NOCTURNAL
    },
    {
        /* The sixth species: a slow herbivore that hunkers into its mucus sphere in the noon light. */
        "Babosa",2.4f,16,14,0,CP_STAGE_TIMID,{
            0,0,2,0,2,80,100,2.4f,0,0
        },CP_ACT_CREPUSCULAR
    },
    {"Brujula",2.0f,14,10,0,CP_STAGE_TERRITORIAL,{0,0,0,0,2,70,100,2.0f,0},CP_ACT_DIURNAL},
    {"Corona",1.4f,10,8,0,CP_STAGE_TIMID,{0,0,1,0,1,50,100,1.4f,0},CP_ACT_CREPUSCULAR}
    /* 8..11: reserved capacity (zero rows) for the food-web species (T11) and flying species (A59); never spawned (CP_STAGE_SPECIES_DEFINED) */
};
static float clamp(float x,float a,float b){
    return x<a?a:x>b?b:x;
}
static float ab(float x){
    return x<0?-x:x;
}
static float length(float x,float z){
    return sqrtf(x*x+z*z);
}
static float dist(const CpStageCreature *a,const CpStageCreature *b){
    return length(a->x-b->x,a->z-b->z);
}
static float mix(float a,float b,float t){
    return a+(b-a)*t;
}
static int floor_int(float x){
    int i=(int)x;
    return x<i?i-1:i;
}
/* exp(-x), range reduction + reciprocal Taylor; no libm transcendental. */
static float decay(float x){
    if(x>32)return 0;
    float v=x/32;
    float p=1+v*(1+v*(.5f+v*(1.0f/6+v*(1.0f/24+v/120))));
    p=1/p;
    for(int i=0;i<5;i++)p*=p;
    return p;
}
static uint32_t mulberry(uint32_t *a){
    *a+=0x6D2B79F5u;
    uint32_t t=(*a^(*a>>15))*(1u|*a);
    t^=t+(t^(t>>7))*(61u|t);
    return t^(t>>14);
}
static void seed_noise(CpStageWorld *w){
    uint32_t a=w->setup.terrain_seed*7919u+13;
    uint8_t p[256];
    for(int i=0;i<256;i++)p[i]=(uint8_t)i;
    for(int i=255;i>0;i--){
        int j=(int)(((uint64_t)mulberry(&a)*(uint32_t)(i+1))>>32);
        uint8_t t=p[i];
        p[i]=p[j];
        p[j]=t;
    }
    for(int i=0;i<512;i++)w->noise[i]=p[i&255];
}
static float noise(const CpStageWorld *w,float x,float z){
    int ix=floor_int(x),iz=floor_int(z);
    float u=x-ix,v=z-iz;
    u=u*u*(3-2*u);
    v=v*v*(3-2*v);
    float a=w->noise[w->noise[ix&255]+(iz&255)]/255.f,b=w->noise[w->noise[(ix+1)&255]+(iz&255)]/255.f;
    float c=w->noise[w->noise[ix&255]+((iz+1)&255)]/255.f,d=w->noise[w->noise[(ix+1)&255]+((iz+1)&255)]/255.f;
    return mix(mix(a,b,u),mix(c,d,u),v);
}
static float fbm(const CpStageWorld *w,float x,float z,int n){
    float a=.5f,f=1,s=0,total=0;
    for(int i=0;i<n;i++){
        s+=a*noise(w,x*f,z*f);
        total+=a;
        a*=.5f;
        f*=2.03f;
    }
    return s/total;
}
/* --- FIELD mode (PLAN-heights H1): the generated island heights, read through a pointer ---------------
 * Same surface as godot/game/island/terrain_data.gd ground(): cell-centred samples, two triangles per quad
 * with the (i+1,j)-(i,j+1) diagonal, clamped at the edge. Only + - * / and floor, so it is deterministic. */
static int clampi(int x,int a,int b){
    return x<a?a:x>b?b:x;
}
static int field_ok(const CpStageField *f){
    return f&&f->n>=2&&f->height&&isfinite(f->size_m)&&isfinite(f->cell)&&isfinite(f->half)&&f->cell>0&&f->half>0;
}
static float field_ground(const CpStageField *f,float x,float z){
    const float lim=(float)f->n;
    float u=clamp((x+f->half)/f->cell-.5f,-1,lim),v=clamp((z+f->half)/f->cell-.5f,-1,lim);
    int i=clampi(floor_int(u),0,f->n-2),j=clampi(floor_int(v),0,f->n-2);
    float fu=clamp(u-i,0,1),fv=clamp(v-j,0,1);
    const float *h=f->height+(size_t)j*f->n+i;
    return fu>=fv?h[0]+fu*(h[1]-h[0])+fv*(h[f->n+1]-h[1]):h[0]+fv*(h[f->n]-h[0])+fu*(h[f->n+1]-h[f->n]);
}
/* --- island-realism M3: the field's cover (speed) and trunks (circle obstacles). Static and derived: no snapshot change. --- */
static void seal_u32(uint64_t *h,uint32_t v){for(int i=0;i<4;i++){*h^=(uint8_t)(v>>(8*i));*h*=1099511628211ULL;}}
static void seal_f(uint64_t *h,float v){uint32_t b=0;if(v!=0.f)memcpy(&b,&v,4);seal_u32(h,b);}
void cp_stage_field_seal(CpStageField *f,uint64_t terrain_hash){
    if(!f)return;
    uint64_t h=terrain_hash;
    if(f->cover||f->trunks){
        seal_u32(&h,0x4d33434fu);   /* "M3CO" */
        seal_u32(&h,(uint32_t)CP_STAGE_HASH_VERSION);
        if(f->cover){
            const size_t nn=(size_t)f->n*(size_t)f->n;
            seal_u32(&h,(uint32_t)f->n);
            for(size_t i=0;i<nn;i++){h^=f->cover[i];h*=1099511628211ULL;}
        }
        if(f->trunks){
            seal_u32(&h,(uint32_t)f->trunks->count);
            for(int i=0;i<f->trunks->count;i++){
                const CpStageTrunk *t=&f->trunks->rec[i];
                seal_f(&h,t->x);seal_f(&h,t->z);seal_f(&h,t->r);seal_f(&h,t->h);seal_u32(&h,(uint32_t)t->species);
            }
        }
        seal_f(&h,f->cover_slow);seal_f(&h,f->trail_bonus);
    }
    f->hash=h;
}
float cp_stage_ground_speed(const CpStageWorld *w,float x,float z){
    if(!w||w->setup.terrain!=CP_STAGE_FIELD||!field_ok(w->field)||!w->field->cover)return 1.f;
    const CpStageField *f=w->field;
    if(f->cover_slow==0.f&&f->trail_bonus==0.f)return 1.f;
    const float lim=(float)f->n;
    const int i=clampi(floor_int(clamp((x+f->half)/f->cell,-1,lim)),0,f->n-1),j=clampi(floor_int(clamp((z+f->half)/f->cell,-1,lim)),0,f->n-1);
    const uint8_t c=f->cover[(size_t)j*f->n+i];
    return c==0?1.f+f->trail_bonus:1.f-f->cover_slow*((float)c*(1.f/255.f));
}
/* The first trunk the segment (x,z)->(x+dx,z+dz) of a body of radius r runs into, or -1. A body that already overlaps a trunk (a spawn, a
 * teleport) may move away from it: only a move that gets closer, or crosses it, is refused. */
static int trunk_in_way(const CpStageWorld *w,float x,float z,float dx,float dz,float r,int lenient){
    if(w->setup.terrain!=CP_STAGE_FIELD||!field_ok(w->field)||!w->field->trunks||w->field->trunks->count<1)return -1;
    const CpStageField *f=w->field;
    const CpStageTrunks *tr=f->trunks;
    const float pad=r+CP_TRUNK_RMAX,ex=x+dx,ez=z+dz;
    const float lo_x=(x<ex?x:ex)-pad,hi_x=(x>ex?x:ex)+pad,lo_z=(z<ez?z:ez)-pad,hi_z=(z>ez?z:ez)+pad;
    const int cn=tr->cell_n;
    const int i0=clampi(floor_int((lo_x+f->half)/tr->cell),0,cn-1),i1=clampi(floor_int((hi_x+f->half)/tr->cell),0,cn-1);
    const int j0=clampi(floor_int((lo_z+f->half)/tr->cell),0,cn-1),j1=clampi(floor_int((hi_z+f->half)/tr->cell),0,cn-1);
    const float d2=dx*dx+dz*dz;
    for(int j=j0;j<=j1;j++)for(int i=i0;i<=i1;i++){
        const int c=j*cn+i;
        for(int q=tr->start[c];q<tr->start[c+1];q++){
            const CpStageTrunk *t=&tr->rec[tr->index[q]];
            const float u=d2>0?clamp(((t->x-x)*dx+(t->z-z)*dz)/d2,0,1):0;
            const float reach=t->r+r;
            if(length(x+dx*u-t->x,z+dz*u-t->z)>=reach)continue;
            /* already inside and not going deeper: the closest point of the move is its start (it never gets nearer). Comparing only the end
             * points let a move that runs clean through the trunk pass when it began inside the margin (can_walk at r 4.0 refused what r 4.5 allowed). */
            if(lenient&&length(x-t->x,z-t->z)<reach&&(t->x-x)*dx+(t->z-z)*dz<=0)continue;
            return tr->index[q];
        }
    }
    return -1;
}
int cp_stage_trunk_hit(const CpStageWorld *w,float x,float z,float r){
    return trunk_in_way(w,x,z,0,0,r,0)>=0;
}
static float bound_of(int terrain,const CpStageField *f){
    return terrain==CP_STAGE_FIELD&&field_ok(f)?f->half-2*f->cell:195.f;
}
float cp_stage_bound(const CpStageWorld *w){
    return bound_of(w->setup.terrain,w->field);
}
/* Depth of standing water at (x,z): sea below 0 m, ponds (depression-filled level well above the ground),
 * the FLAT circle; 0 on dry land. FIELD uses the nearest cell, like TerrainData.is_pond/is_sea. */
float cp_stage_water_depth(const CpStageWorld *w,float x,float z){
    if(!isfinite(x)||!isfinite(z))return 0;
    if(w->setup.terrain==CP_STAGE_FIELD){
        const CpStageField *f=w->field;
        if(!field_ok(f))return 0;
        const float lim=(float)f->n;
        int i=clampi(floor_int(clamp((x+f->half)/f->cell,-1,lim)),0,f->n-1),j=clampi(floor_int(clamp((z+f->half)/f->cell,-1,lim)),0,f->n-1);
        size_t k=(size_t)j*f->n+i;
        float h=f->height[k];
        if(h<=0)return -h;
        if(f->water_level&&f->water_level[k]-h>.5f)return f->water_level[k]-h;
        return 0;
    }
    if(w->setup.terrain==CP_STAGE_FLAT)return length(x-w->setup.water_x,z-w->setup.water_z)<w->setup.water_radius?1.f:0.f;
    return 0;
}
float cp_stage_height(const CpStageWorld *w,float x,float z){
    if(!isfinite(x)||!isfinite(z)||ab(x)>100000||ab(z)>100000)return 0;
    if(w->setup.terrain==CP_STAGE_FIELD)return field_ok(w->field)?cp_stage_secrets_ground(w,x,z,field_ground(w->field,x,z)):0;
    if(w->setup.terrain==CP_STAGE_FLAT){
        float d=length(x-w->setup.water_x,z-w->setup.water_z);
        return d<w->setup.water_radius?-1:w->setup.flat_height;
    }
    float d=length(x,z),h=(fbm(w,x*.006f+10,z*.006f+10,4)-.5f)*30+4;
    float c=decay(d*d/1600)*.8f;
    h=h*(1-c)+3*c;
    float lx=x-70,lz=z+55;
    h-=12*decay((lx*lx+lz*lz)/1500);
    float m=clamp((d/320-.42f)/.48f,0,1);
    m=m*m*(3-2*m);
    float rid=1-ab(fbm(w,x*.004f+50,z*.004f+50,5)*2-1);
    return h+m*(25+rid*rid*150)+m*m*30;
}
/* Same 256x256 triangular surface used by the stage mesh. W11 replaces this
 * interface without changing movement or perception. */
float cp_stage_ground(const CpStageWorld *w,float x,float z){
    if(!isfinite(x)||!isfinite(z))return 0;
    if(w->setup.terrain==CP_STAGE_FLAT||w->setup.terrain==CP_STAGE_FIELD)return cp_stage_height(w,x,z);
    float fx=clamp((x+320)/2.5f,0,255.999f),fz=clamp((z+320)/2.5f,0,255.999f);
    int ix=(int)fx,iz=(int)fz;
    float u=fx-ix,v=fz-iz,px=ix*2.5f-320,pz=iz*2.5f-320;
    float a=cp_stage_height(w,px,pz),b=cp_stage_height(w,px,pz+2.5f),c=cp_stage_height(w,px+2.5f,pz+2.5f),d=cp_stage_height(w,px+2.5f,pz);
    return u+v<=1?a+u*(d-a)+v*(b-a):c+(1-u)*(b-c)+(1-v)*(d-c);
}
int cp_stage_can_walk(const CpStageWorld *w,float x,float z,float nx,float nz,float radius){
    if(!isfinite(x)||!isfinite(z)||!isfinite(nx)||!isfinite(nz)||!isfinite(radius)||radius<0)return 0;
    if(ab(x)>10000||ab(z)>10000||ab(nx)>cp_stage_bound(w)||ab(nz)>cp_stage_bound(w))return 0;
    const int field=w->setup.terrain==CP_STAGE_FIELD;
    const float dx=nx-x,dz=nz-z,distance=length(dx,dz);
    const int steps=(int)(distance/.25f)+1;
    float previous=cp_stage_ground(w,x,z);
    for(int i=1;i<=steps;i++){
        const float t=(float)i/steps,height=cp_stage_ground(w,x+dx*t,z+dz*t);
        if((field?cp_stage_water_depth(w,x+dx*t,z+dz*t)>.7f:height<-.7f)||ab(height-previous)>distance/steps*1.2f+.04f)return 0;
        previous=height;
    }
    for(int i=0;i<w->setup.n_obstacles;i++){
        const CpStageObstacle *o=&w->setup.obstacles[i];
        const float t=distance>0?clamp(((o->x-x)*dx+(o->z-z)*dz)/(distance*distance),0,1):0;
        if(length(x+dx*t-o->x,z+dz*t-o->z)<o->r+radius)return 0;
    }
    if(trunk_in_way(w,x,z,dx,dz,radius,1)>=0)return 0;
    return 1;
}
/* A body does not follow a planned line to the centimetre (yaw inertia, turn radius), so a route may not skim blocking water:
 * the planner, its shortcuts and the waypoint following also want `clear` metres of dry-enough ground either side of the line.
 * Carved deep rivers are one cell wide, so without this a plan threads the corner between two deep cells and the body drives
 * into the channel. Field terrain only (the other terrains have no narrow channels). */
#define WATER_MARGIN 1.f
#define TRUNK_MARGIN .5f
/* The one clearance rule for trunks: the centre of a body of radius r keeps r + margin from a trunk's surface (the planner's cell edges, the
 * string-pulled segments, the bend points and the follower's avoidance all ask this function). */
static float trunk_clear(float r){return r+TRUNK_MARGIN;}
/* Distance from (x,z) to the nearest trunk's surface, `cap` when none is nearer. */
static float trunk_gap(const CpStageWorld *w,float x,float z,float cap){
    if(w->setup.terrain!=CP_STAGE_FIELD||!field_ok(w->field)||!w->field->trunks||w->field->trunks->count<1)return cap;
    const CpStageField *f=w->field;
    const CpStageTrunks *tr=f->trunks;
    const float pad=cap+CP_TRUNK_RMAX;
    const int cn=tr->cell_n;
    const int i0=clampi(floor_int((x-pad+f->half)/tr->cell),0,cn-1),i1=clampi(floor_int((x+pad+f->half)/tr->cell),0,cn-1);
    const int j0=clampi(floor_int((z-pad+f->half)/tr->cell),0,cn-1),j1=clampi(floor_int((z+pad+f->half)/tr->cell),0,cn-1);
    float best=cap;
    for(int j=j0;j<=j1;j++)for(int i=i0;i<=i1;i++){
        const int c=j*cn+i;
        for(int q=tr->start[c];q<tr->start[c+1];q++){
            const CpStageTrunk *t=&tr->rec[tr->index[q]];
            const float d=length(x-t->x,z-t->z)-t->r;
            if(d<best)best=d;
        }
    }
    return best;
}
/* The trunk whose clearance disc (radius clear + its own) holds (x,z) deepest, or -1. */
static int trunk_deepest(const CpStageWorld *w,float x,float z,float clear){
    if(w->setup.terrain!=CP_STAGE_FIELD||!field_ok(w->field)||!w->field->trunks||w->field->trunks->count<1)return -1;
    const CpStageField *f=w->field;
    const CpStageTrunks *tr=f->trunks;
    const float pad=clear+CP_TRUNK_RMAX;
    const int cn=tr->cell_n;
    const int i0=clampi(floor_int((x-pad+f->half)/tr->cell),0,cn-1),i1=clampi(floor_int((x+pad+f->half)/tr->cell),0,cn-1);
    const int j0=clampi(floor_int((z-pad+f->half)/tr->cell),0,cn-1),j1=clampi(floor_int((z+pad+f->half)/tr->cell),0,cn-1);
    int best=-1;float depth=0;
    for(int j=j0;j<=j1;j++)for(int i=i0;i<=i1;i++){
        const int c=j*cn+i;
        for(int q=tr->start[c];q<tr->start[c+1];q++){
            const CpStageTrunk *t=&tr->rec[tr->index[q]];
            const float d=clear+t->r-length(x-t->x,z-t->z);
            if(d>depth||(d==depth&&d>0&&tr->index[q]<best)){depth=d;best=tr->index[q];}
        }
    }
    return best;
}
static int water_clear(const CpStageWorld *w,float x,float z,float nx,float nz,float clear){
    if(w->setup.terrain!=CP_STAGE_FIELD)return 1;
    const float dx=nx-x,dz=nz-z,distance=length(dx,dz);
    if(distance<1e-4f)return 1;
    const float px=-dz/distance*clear,pz=dx/distance*clear;
    const int steps=(int)(distance/1.f)+1;
    for(int i=0;i<=steps;i++){
        const float t=(float)i/steps,cx=x+dx*t,cz=z+dz*t;
        if(cp_stage_water_depth(w,cx+px,cz+pz)>.7f||cp_stage_water_depth(w,cx-px,cz-pz)>.7f)return 0;
    }
    return 1;
}
/* Shared planning/shortcut/following rule: directional climb, full-gradient holding limit and lateral clearance.
 * Clearance keeps inertial steering away from bank facets that the centre line alone could skirt. */
static void ground_grad(const CpStageWorld *w,float x,float z,float *gx,float *gz,float h);
#define CP_LEAVE_STEEP_M 2.f   /* A243.3 starting value */
static int walk_leave;   /* A243.3: 1 only while the PLAYER's own plan and walk run (companions and wild creatures keep the old rule: their paths decide fights) */
static int walk_ok(const CpStageWorld *w,float x,float z,float nx,float nz,float radius,float climb,float grip){
    /* Keep the planner's existing conservative contour margin, capped by actual grip.
     * Larger holding ability must not route inertial bodies along bank edges. */
    const float comfort=climb*w->motion.stall_mul*w->motion.slide_mul;
    const float hold=(grip<comfort?grip:comfort)+.0001f;
    if(!cp_stage_can_walk(w,x,z,nx,nz,radius))return 0;
    const float dx=nx-x,dz=nz-z,distance=length(dx,dz);
    const int steps=(int)(distance/1.f)+1;
    float previous=cp_stage_ground(w,x,z);
    const float run=distance/steps;
    const float px=distance>0?-dz/distance:0,pz=distance>0?dx/distance:0;
    const float hold2=hold*hold;
    /* A243.3 (starting value 2 m): a body that stands on ground steeper than it climbs (a bite or a push put it there; it holds, grade < grip) may always walk DOWN off it:
     * for the first CP_LEAVE_STEEP_M metres, and only in the player's own plan and walk (walk_leave) and only for the segment that starts exactly where the player stands, the lateral-clearance probes are waived and the climb test too on a step that does not rise. The centre line must still hold (grade <= grip) and water, trunks, obstacles are unchanged. */
    int leaving=0;
    {float gx0,gz0;ground_grad(w,x,z,&gx0,&gz0,.25f);leaving=walk_leave&&x==w->player.x&&z==w->player.z&&gx0*gx0+gz0*gz0>climb*climb&&gx0*gx0+gz0*gz0<=hold2;}
    for(int i=0;i<=steps;i++){
        const float t=(float)i/steps,height=cp_stage_ground(w,x+dx*t,z+dz*t);
        float gx,gz;
        ground_grad(w,x+dx*t,z+dz*t,&gx,&gz,.25f);
        if(gx*gx+gz*gz>hold2)return 0;
        if(distance>0&&!(leaving&&(float)i*run<=CP_LEAVE_STEEP_M)){
            ground_grad(w,x+dx*t+px,z+dz*t+pz,&gx,&gz,.25f);
            if(gx*gx+gz*gz>hold2)return 0;
            ground_grad(w,x+dx*t-px,z+dz*t-pz,&gx,&gz,.25f);
            if(gx*gx+gz*gz>hold2)return 0;
        }
        if(ab(height-previous)>(climb+.0001f)*run&&!(leaving&&height<=previous&&(float)i*run<=CP_LEAVE_STEEP_M))return 0;
        previous=height;
    }
    if(trunk_in_way(w,x,z,nx-x,nz-z,trunk_clear(radius),1)>=0)return 0;   /* the body does not hold a line to the centimetre: keep clear of the trunks too */
    return water_clear(w,x,z,nx,nz,radius+WATER_MARGIN);
}
/* A cell edge or a straightened segment that a trunk blocks may still be walkable round it: one bend point beside the first trunk in the way,
 * on whichever side is shorter (ties: the left of the heading), clear of the trunk by trunk_clear + BEND_EXTRA. Both legs must pass walk_ok
 * as they are. Returns 0 straight, 1 with the bend in (*bx,*bz), -1 no way (also when something other than a trunk blocks). Cells are
 * 7.8 m, so a gap between two trunks that is wide enough for the body but not centred on a cell line is only found this way. */
#define BEND_EXTRA .1f
static int walk_bend(const CpStageWorld *w,float x,float z,float nx,float nz,float radius,float climb,float grip,float *bx,float *bz){
    if(walk_ok(w,x,z,nx,nz,radius,climb,grip))return 0;
    const float dx=nx-x,dz=nz-z,len=length(dx,dz);
    if(len<1e-4f)return -1;
    const int t=trunk_in_way(w,x,z,dx,dz,trunk_clear(radius),1);
    if(t<0)return -1;
    const CpStageTrunk *tk=&w->field->trunks->rec[t];
    const float ux=dx/len,uz=dz/len,R=trunk_clear(radius)+tk->r+BEND_EXTRA;
    float best=1e30f;int found=0;
    for(int side=0;side<2;side++){
        const float s=side?-1.f:1.f,px=tk->x-uz*s*R,pz=tk->z+ux*s*R;
        const float cost=length(px-x,pz-z)+length(nx-px,nz-pz);
        if(cost>=best)continue;
        if(!walk_ok(w,x,z,px,pz,radius,climb,grip)||!walk_ok(w,px,pz,nx,nz,radius,climb,grip))continue;
        best=cost;*bx=px;*bz=pz;found=1;
    }
    return found?1:-1;
}
static float player_climb(const CpStageWorld *w){
    CpSteerBody body;
    cp_steer_creature(&w->motion,&w->player,&body);
    return body.climb;
}
int cp_stage_walkable_from_nest(const CpStageWorld *w,float x,float z){
    return walk_ok(w,w->setup.nest_x,w->setup.nest_z,x,z,cp_combat_body_radius(&w->player.profile),player_climb(w),cp_stage_grip_grade(&w->player.profile,w->player.legs));
}
/* --- C1-nav: events, block reasons, the walk grid and the GO planner (docs/godot/NAV.md) ---------------- */
static void ev_push(CpStageWorld *w,int type,int by,int target,int move,float value,float x,float z){
    w->events[w->ev_total%CP_STAGE_MAX_EVENTS]=(CpStageEvent){w->tick,type,by,target,move,value,x,z};
    w->ev_total++;
}
void cp_stage_ack_events(CpStageWorld *w){
    if(w)w->ev_acked=w->ev_total;
}
/* Why cp_stage_can_walk refuses the straight move: the same checks, in the same order, naming the first failure. */
static int block_reason(const CpStageWorld *w,float x,float z,float nx,float nz,float radius){
    const float bound=cp_stage_bound(w);
    if(!isfinite(nx)||!isfinite(nz)||ab(nx)>bound||ab(nz)>bound)return CP_STAGE_BLOCK_EDGE;
    const int field=w->setup.terrain==CP_STAGE_FIELD;
    const float dx=nx-x,dz=nz-z,distance=length(dx,dz);
    const int steps=(int)(distance/.25f)+1;
    float previous=cp_stage_ground(w,x,z);
    for(int i=1;i<=steps;i++){
        const float t=(float)i/steps,height=cp_stage_ground(w,x+dx*t,z+dz*t);
        if(field?cp_stage_water_depth(w,x+dx*t,z+dz*t)>.7f:height<-.7f)return CP_STAGE_BLOCK_WATER;
        if(ab(height-previous)>distance/steps*1.2f+.04f)return CP_STAGE_BLOCK_CLIFF;
        previous=height;
    }
    for(int i=0;i<w->setup.n_obstacles;i++){
        const CpStageObstacle *o=&w->setup.obstacles[i];
        const float t=distance>0?clamp(((o->x-x)*dx+(o->z-z)*dz)/(distance*distance),0,1):0;
        if(length(x+dx*t-o->x,z+dz*t-o->z)<o->r+radius)return CP_STAGE_BLOCK_OBSTACLE;
    }
    if(trunk_in_way(w,x,z,dx,dz,radius,1)>=0)return CP_STAGE_BLOCK_OBSTACLE;
    return CP_STAGE_BLOCK_CLIFF;
}
/* The walk grid: cells of ~4 m over the walkable square, 8 passability bits per cell computed with
 * cp_stage_can_walk between cell centres for the player's body radius. It is a pure function of the attached
 * field, the obstacles and the radius, so it lives in static derived storage (not in the world, not in the
 * snapshot, not hashed) and is filled lazily, one cell the first time the search expands it. A signature of its
 * inputs decides when it is thrown away. */
/* Native and WASM use the same planner: resource-node placement probes it too.
 * The world WASM target reserves enough memory for these derived caches. */
#define NAV_DIM 1024
#define NAV_EXPAND 500000
#define NAV_HEAP (1<<21)
#define NAV_CELLS ((size_t)NAV_DIM*NAV_DIM)
static uint8_t nav_mask[NAV_CELLS];
static float nav_gr[NAV_CELLS];   /* memoised ground height at the cell centre (NaN = not yet sampled); same value cp_stage_ground returns */
static int32_t nav_g[NAV_CELLS];
static uint32_t nav_stamp[NAV_CELLS];
static uint8_t nav_dir[NAV_CELLS];
static uint64_t nav_heap[NAV_HEAP];
static int32_t nav_cells[NAV_EXPAND+2];
static struct {
    uint64_t sig;
    int dim,valid;
    float cs,bound,radius,climb,grip;
    uint32_t gen;
} nav;
#define NAV_NODE_CACHE 4096   /* direct-mapped by cell index: an edge test and the string pull ask for the same few cells again and again */
static struct {int32_t idx;float x,z;} nav_node_cache[NAV_NODE_CACHE];
static const int NAV_DX[8]={1,1,0,-1,-1,-1,0,1},NAV_DZ[8]={0,1,1,1,0,-1,-1,-1};
static void sig_u32(uint64_t *h,uint32_t v){
    for(int i=0;i<4;i++){
        *h^=(uint8_t)(v>>(8*i));
        *h*=1099511628211ULL;
    }
}
static void sig_fl(uint64_t *h,float v){
    uint32_t bits=0;
    memcpy(&bits,&v,4);
    sig_u32(h,bits);
}
static int nav_ready(const CpStageWorld *w){
    if(NAV_DIM<4||w->setup.terrain!=CP_STAGE_FIELD||!field_ok(w->field))return 0;
    const float radius=cp_combat_body_radius(&w->player.profile),bound=cp_stage_bound(w);
    uint64_t h=14695981039346656037ULL;
    sig_u32(&h,(uint32_t)w->field->hash);
    sig_u32(&h,(uint32_t)(w->field->hash>>32));
    sig_u32(&h,(uint32_t)w->field->n);
    sig_fl(&h,w->field->size_m);
    sig_u32(&h,(uint32_t)(uintptr_t)w->field->height);
    sig_u32(&h,(uint32_t)((uint64_t)(uintptr_t)w->field->height>>32));
    sig_fl(&h,radius);
    CpSteerBody body;
    cp_steer_creature(&w->motion,&w->player,&body);
    sig_fl(&h,body.climb);sig_fl(&h,cp_stage_grip_grade(&w->player.profile,w->player.legs));
    sig_fl(&h,w->motion.stall_mul);
    sig_fl(&h,w->motion.slide_mul);
    /* the carved cave changes the walkable ground (stage_secrets.c), so it is part of the signature */
    sig_u32(&h,(uint32_t)w->secrets.cave_on);
    if(w->secrets.cave_on){sig_fl(&h,w->secrets.cave_x);sig_fl(&h,w->secrets.cave_z);sig_fl(&h,w->secrets.cave_fx);sig_fl(&h,w->secrets.cave_fz);
        sig_fl(&h,w->secrets.cave_floor);sig_fl(&h,w->secrets.cave_half);sig_fl(&h,w->secrets.cave_length);sig_fl(&h,w->secrets.cave_radius);}
    sig_u32(&h,(uint32_t)w->setup.n_obstacles);
    for(int i=0;i<w->setup.n_obstacles;i++){
        sig_fl(&h,w->setup.obstacles[i].x);
        sig_fl(&h,w->setup.obstacles[i].z);
        sig_fl(&h,w->setup.obstacles[i].r);
    }
    if(nav.valid&&nav.sig==h)return 1;
    int dim=(int)(2*bound/4+.999f);
    if(dim<2)dim=2;
    if(dim>NAV_DIM)dim=NAV_DIM;
    nav.sig=h;
    nav.dim=dim;
    nav.cs=2*bound/dim;
    nav.bound=bound;
    nav.radius=radius;
    nav.climb=body.climb;nav.grip=cp_stage_grip_grade(&w->player.profile,w->player.legs);   /* the creature's own grip: nav cost and holding limit */
    nav.valid=1;
    memset(nav_mask,0,(size_t)dim*dim*sizeof *nav_mask);
    memset(nav_gr,0xFF,(size_t)dim*dim*sizeof *nav_gr);
    for(int k=0;k<NAV_NODE_CACHE;k++)nav_node_cache[k].idx=-1;
    return 1;
}
float cp_stage_nav_cell(const CpStageWorld *w){
    return w&&nav_ready(w)?nav.cs:0;
}
static float nav_c(int i){
    return -nav.bound+((float)i+.5f)*nav.cs;
}
/* Where the planner stands for cell (i,j): the cell centre, pushed out of any trunk's clearance disc (a few passes, deepest first). A 7.8 m cell
 * has a trunk inside its centre's clearance for a 4 m body about a third of the time; a node there could never be left or entered. With no
 * trunk near, the centre itself (bit-identical to the plain grid). */
static void nav_node_place(const CpStageWorld *w,int i,int j,float *x,float *z);
static void nav_node(const CpStageWorld *w,int i,int j,float *x,float *z){
    const int32_t idx=(int32_t)(j*nav.dim+i);
    uint32_t h=(uint32_t)idx*2654435761u;h>>=20;   /* 12 bits */
    if(nav_node_cache[h].idx==idx){*x=nav_node_cache[h].x;*z=nav_node_cache[h].z;return;}
    nav_node_place(w,i,j,x,z);
    nav_node_cache[h].idx=idx;nav_node_cache[h].x=*x;nav_node_cache[h].z=*z;
}
static void nav_node_place(const CpStageWorld *w,int i,int j,float *x,float *z){
    float px=nav_c(i),pz=nav_c(j);
    const float clear=trunk_clear(nav.radius);
    {   /* among the centre and its 8 neighbours at a third of a cell, the spot with the most room (the first of equals): nodes sit in the
         * pockets between the trunks, so two neighbouring nodes see each other through the gap more often */
        const float cap=clear+1.5f,step=nav.cs*(1.f/3.f);
        float bg=trunk_gap(w,px,pz,cap);
        if(bg<cap){
            const float cx=px,cz=pz;
            for(int k=0;k<9;k++){
                const int dx=k%3-1,dz=k/3-1;
                if(!dx&&!dz)continue;
                const float qx=cx+dx*step,qz=cz+dz*step,g=trunk_gap(w,qx,qz,cap);
                if(g>bg+1e-3f){bg=g;px=qx;pz=qz;}
            }
        }
    }
    for(int pass=0;pass<6;pass++){
        const int t=trunk_deepest(w,px,pz,clear);
        if(t<0)break;
        const CpStageTrunk *tk=&w->field->trunks->rec[t];
        float ux=px-tk->x,uz=pz-tk->z;
        const float ul=length(ux,uz);
        if(ul<1e-4f){ux=1;uz=0;}
        else{ux/=ul;uz/=ul;}
        const float R=clear+tk->r+.05f;
        px=tk->x+ux*R;
        pz=tk->z+uz*R;
    }
    *x=px;*z=pz;
}
static int nav_index_of(float v){
    int i=floor_int((v+nav.bound)/nav.cs);
    return clampi(i,0,nav.dim-1);
}
/* One byte per cell: bits 0-3 the memoised result of the four forward edges E, SE, S, SW, bits 4-7 "known".
 * The backward edges of a cell are the forward edges of its neighbours, so each undirected edge is tested once
 * (can_walk is symmetric: same sample points, same slope rule). */
static int nav_edge(const CpStageWorld *w,int idx,int d){
    const int i=idx%nav.dim,j=idx/nav.dim;
    int from=idx,dir=d;
    if(d>=4){
        const int ni=i+NAV_DX[d],nj=j+NAV_DZ[d];
        if(ni<0||nj<0||ni>=nav.dim||nj>=nav.dim)return 0;
        from=nj*nav.dim+ni;
        dir=d-4;
    }
    else if(i+NAV_DX[d]<0||j+NAV_DZ[d]<0||i+NAV_DX[d]>=nav.dim||j+NAV_DZ[d]>=nav.dim)return 0;
    const int fi=from%nav.dim,fj=from/nav.dim;
    uint8_t m=nav_mask[from];
    if(!(m&(16u<<dir))){
        /* an edge steeper than the player's body can climb is no edge (the walk cost below also prefers flatter routes) */
        float ax,az,bx,bz;nav_node(w,fi,fj,&ax,&az);nav_node(w,fi+NAV_DX[dir],fj+NAV_DZ[dir],&bx,&bz);const int ok=walk_bend(w,ax,az,bx,bz,nav.radius,nav.climb,nav.grip,&bx,&bz)>=0;
        m|=(uint8_t)((16u<<dir)|(ok?1u<<dir:0));
        nav_mask[from]=m;
    }
    return (m>>dir)&1;
}
/* The 8 passability bits of a cell (bit d = may step in direction d). */
static uint16_t nav_cell(const CpStageWorld *w,int idx){
    uint16_t m=0;
    {   /* fast path: interior cell whose 4 forward edges and the 4 neighbours' forward edges are all memoised */
        const int d=nav.dim,i=idx%d;
        if(i>0&&i<d-1&&idx>=d&&idx<d*d-d){
            const uint8_t f=nav_mask[idx],e=nav_mask[idx-1],nw=nav_mask[idx-d-1],n=nav_mask[idx-d],ne=nav_mask[idx-d+1];
            if((f&0xF0)==0xF0&&(e&0x10)&&(nw&0x20)&&(n&0x40)&&(ne&0x80))
                return (uint16_t)((f&15)|((e&1)<<4)|(((nw>>1)&1)<<5)|(((n>>2)&1)<<6)|(((ne>>3)&1)<<7));
        }
    }
    for(int d=0;d<8;d++)if(nav_edge(w,idx,d))m|=(uint16_t)(1u<<d);
    return m;
}
static float nav_ground(const CpStageWorld *w,int i,int j){
    float *g=&nav_gr[j*nav.dim+i];
    if(*g!=*g)*g=cp_stage_ground(w,nav_c(i),nav_c(j));
    return *g;
}
static int nav_hij(int i,int j,int gi,int gj){
    const int dx=i>gi?i-gi:gi-i,dz=j>gj?j-gj:gj-j;
    return 10*(dx>dz?dx:dz)+4*(dx<dz?dx:dz);
}
static int nav_h(int idx,int gi,int gj){
    return nav_hij(idx%nav.dim,idx/nav.dim,gi,gj);
}
static size_t heap_n;
static int heap_push(uint64_t key){
    if(heap_n>=NAV_HEAP)return -1;
    size_t i=heap_n++;
    while(i>0){
        size_t p=(i-1)/2;
        if(nav_heap[p]<=key)break;
        nav_heap[i]=nav_heap[p];
        i=p;
    }
    nav_heap[i]=key;
    return 0;
}
static uint64_t heap_pop(void){
    uint64_t top=nav_heap[0],last=nav_heap[--heap_n];
    size_t i=0;
    for(;;){
        size_t c=2*i+1;
        if(c>=heap_n)break;
        if(c+1<heap_n&&nav_heap[c+1]<nav_heap[c])c++;
        if(nav_heap[c]>=last)break;
        nav_heap[i]=nav_heap[c];
        i=c;
    }
    if(heap_n)nav_heap[i]=last;
    return top;
}
/* A*: costs 10/14, octile heuristic, ties broken by lowest f, then lowest h, then lowest cell index (the packed
 * key orders exactly so). Returns the number of cells of the path start..goal in nav_cells, or -1 (no route
 * within NAV_EXPAND expansions / heap capacity). */
#ifdef NAV_STATS
static int nav_expanded_last;
#endif
static int nav_astar(const CpStageWorld *w,int start,int goal){
    if(++nav.gen==0){
        memset(nav_stamp,0,NAV_CELLS*sizeof *nav_stamp);
        nav.gen=1;
    }
    const int gi=goal%nav.dim,gj=goal/nav.dim;
    heap_n=0;
    nav_stamp[start]=nav.gen;
    nav_g[start]=0;
    nav_dir[start]=255;
    heap_push(((uint64_t)nav_h(start,gi,gj)<<36)|((uint64_t)nav_h(start,gi,gj)<<20)|(uint64_t)start);
    int expanded=0;
    while(heap_n){
        const uint64_t key=heap_pop();
        const int idx=(int)(key&0xFFFFF);
        const int h=nav_h(idx,gi,gj);
        if(nav_stamp[idx]!=nav.gen||(int64_t)(key>>36)!=(int64_t)nav_g[idx]+h)continue;
        if(idx==goal){
#ifdef NAV_STATS
            nav_expanded_last=expanded;
#endif
            int count=0;
            for(int c=goal;c!=start;){
                nav_cells[count++]=c;
                const int d=nav_dir[c];
                c-=NAV_DZ[d]*nav.dim+NAV_DX[d];
            }
            nav_cells[count++]=start;
            for(int a=0,b=count-1;a<b;a++,b--){
                int t=nav_cells[a];
                nav_cells[a]=nav_cells[b];
                nav_cells[b]=t;
            }
            return count;
        }
        if(++expanded>NAV_EXPAND)return -1;
        const uint16_t m=nav_cell(w,idx);
        const int i=idx%nav.dim,j=idx/nav.dim;
        for(int d=0;d<8;d++){
            if(!(m&(1u<<d)))continue;
            const int n=(j+NAV_DZ[d])*nav.dim+i+NAV_DX[d];
            const float rise=nav_ground(w,i+NAV_DX[d],j+NAV_DZ[d])-nav_ground(w,i,j);
            int step=((d&1)?14:10)+(int)(ab(rise)/nav.cs*6*(CP_STEER_GRADE_MAX/nav.grip));   /* a steeper step costs more: 6 per unit of grade */
            {   /* island-realism M3: slow undergrowth costs more, a trail less (a factor of exactly 1 changes nothing) */
                const float sp=cp_stage_ground_speed(w,nav_c(i+NAV_DX[d]),nav_c(j+NAV_DZ[d]));
                if(sp!=1.f)step=(int)((float)step/sp+.5f);
            }
            const int ng=nav_g[idx]+step;
            if(nav_stamp[n]==nav.gen&&ng>=nav_g[n])continue;
            nav_stamp[n]=nav.gen;
            nav_g[n]=ng;
            nav_dir[n]=(uint8_t)d;
            uint64_t hn=(uint64_t)nav_hij(i+NAV_DX[d],j+NAV_DZ[d],gi,gj);
            if(hn>65535)hn=65535;
            if(heap_push((((uint64_t)ng+hn)<<36)|(hn<<20)|(uint64_t)n))return -1;
        }
    }
    return -1;
}
static float point_x(const CpStageWorld *w,int k,int count,float sx,float ex){
    if(k==0)return sx;
    if(k==count+1)return ex;
    float x,z;
    nav_node(w,nav_cells[k-1]%nav.dim,nav_cells[k-1]/nav.dim,&x,&z);
    return x;
}
static float point_z(const CpStageWorld *w,int k,int count,float sz,float ez){
    if(k==0)return sz;
    if(k==count+1)return ez;
    float x,z;
    nav_node(w,nav_cells[k-1]%nav.dim,nav_cells[k-1]/nav.dim,&x,&z);
    return z;
}
/* Plans from (sx,sz) to (tx,tz) for a body of the given radius on the player's nav grid. 0 = the points are in pp[0..*np) and the length in
 * *lenp, CP_STAGE_BLOCK_UNREACHABLE otherwise. The player's plan and a companion's (A108) are this one function. */
static int plan_no_start;   /* plan_core refused because no cell can be walked to from the start itself */
static int plan_core(const CpStageWorld *w,float sx,float sz,float radius,float climb,float grip,float tx,float tz,float pp[][2],int *np,float *lenp){
    if(!nav_ready(w)||!isfinite(tx)||!isfinite(tz))return CP_STAGE_BLOCK_UNREACHABLE;
    float ex=tx,ez=tz;
    int count=0;
    if(!walk_ok(w,sx,sz,tx,tz,radius,climb,grip)){
        /* start cell: the nearest cell centre of the 5x5 block the player can walk to */
        const int ci=nav_index_of(sx),cj=nav_index_of(sz);
        int start=-1,gcell=-1;
        {
            int idxs[25];
            float d2[25];
            int n=0;
            for(int dj=-2;dj<=2;dj++)for(int di=-2;di<=2;di++){
                const int i=ci+di,j=cj+dj;
                if(i<0||j<0||i>=nav.dim||j>=nav.dim)continue;
                const float dx=nav_c(i)-sx,dz=nav_c(j)-sz;
                idxs[n]=j*nav.dim+i;
                d2[n++]=dx*dx+dz*dz;
            }
            for(int pick=0;pick<n&&start<0;pick++){
                int best=-1;
                for(int k=0;k<n;k++)if(idxs[k]>=0&&(best<0||d2[k]<d2[best]||(d2[k]==d2[best]&&idxs[k]<idxs[best])))best=k;
                const int idx=idxs[best];
                idxs[best]=-1;
                {float cx,cz;nav_node(w,idx%nav.dim,idx/nav.dim,&cx,&cz);if(walk_ok(w,sx,sz,cx,cz,radius,climb,grip)&&nav_cell(w,idx))start=idx;}
            }
        }
        if(start<0){plan_no_start=1;return CP_STAGE_BLOCK_UNREACHABLE;}
        /* goal cell: nearest connected cell within 3 cells (~12 m) from which the target itself is walkable,
         * otherwise reject: arrival must refer to the requested destination */
        {
            const int ti=nav_index_of(tx),tj=nav_index_of(tz);
            int idxs[49];
            float d2[49];
            int n=0;
            for(int dj=-3;dj<=3;dj++)for(int di=-3;di<=3;di++){
                const int i=ti+di,j=tj+dj;
                if(i<0||j<0||i>=nav.dim||j>=nav.dim)continue;
                const float dx=nav_c(i)-tx,dz=nav_c(j)-tz;
                if(dx*dx+dz*dz>144.f)continue;
                idxs[n]=j*nav.dim+i;
                d2[n++]=dx*dx+dz*dz;
            }
            for(int pick=0;pick<n&&gcell<0;pick++){
                int best=-1;
                for(int k=0;k<n;k++)if(idxs[k]>=0&&(best<0||d2[k]<d2[best]||(d2[k]==d2[best]&&idxs[k]<idxs[best])))best=k;
                const int idx=idxs[best];
                idxs[best]=-1;
                if(!nav_cell(w,idx))continue;
                {float cx,cz;nav_node(w,idx%nav.dim,idx/nav.dim,&cx,&cz);if(walk_ok(w,cx,cz,tx,tz,radius,climb,grip))gcell=idx;}
            }
        }
        if(gcell<0)return CP_STAGE_BLOCK_UNREACHABLE;
#ifdef NAV_STATS
        { struct timespec a,b; clock_gettime(CLOCK_MONOTONIC,&a); count=nav_astar(w,start,gcell); clock_gettime(CLOCK_MONOTONIC,&b);
          fprintf(stderr,"astar %.2f ms count %d expanded %d\n",(b.tv_sec-a.tv_sec)*1e3+(b.tv_nsec-a.tv_nsec)/1e6,count,nav_expanded_last); }
#else
        count=nav_astar(w,start,gcell);
#endif
        if(count<0)return CP_STAGE_BLOCK_UNREACHABLE;
    }
    /* string pull over the points: player, the cell centres, the end point; every kept segment is checked by
     * cp_stage_can_walk, found by doubling the reach and then bisecting */
    const int m=count+2;
    int anchor=0;
    float length_m=0,px=sx,pz=sz;
    int n=0;
    if(count==0){
        pp[n][0]=ex;
        pp[n++][1]=ez;
        length_m=length(ex-sx,ez-sz);
    }
    else while(anchor<m-1&&n<CP_STAGE_MAX_PATH){
        const float ax=point_x(w,anchor,count,sx,ex),az=point_z(w,anchor,count,sz,ez);
        int lo=anchor+1,hi=-1,t=2;
        while(lo<m-1){
            int j=anchor+t;
            if(j>m-1)j=m-1;
            if(walk_ok(w,ax,az,point_x(w,j,count,sx,ex),point_z(w,j,count,sz,ez),radius,climb,grip)){
                lo=j;
                t*=2;
            }
            else{
                hi=j;
                break;
            }
        }
        while(hi>0&&hi-lo>1){
            const int mid=(lo+hi)/2;
            if(walk_ok(w,ax,az,point_x(w,mid,count,sx,ex),point_z(w,mid,count,sz,ez),radius,climb,grip))lo=mid;
            else hi=mid;
        }
        const float bx=point_x(w,lo,count,sx,ex),bz=point_z(w,lo,count,sz,ez);
        if(lo==anchor+1&&n<CP_STAGE_MAX_PATH-1){
            /* a cell edge the straight walk refuses is one the planner took round a trunk (walk_bend): put the bend in the path */
            float cx,cz;
            if(walk_bend(w,ax,az,bx,bz,radius,climb,grip,&cx,&cz)==1){
                pp[n][0]=cx;pp[n++][1]=cz;
                length_m+=length(cx-px,cz-pz);
                px=cx;pz=cz;
            }
        }
        pp[n][0]=bx;
        pp[n++][1]=bz;
        length_m+=length(bx-px,bz-pz);
        px=bx;
        pz=bz;
        anchor=lo;
    }
    *np=n;
    *lenp=length_m;
    return 0;
}
/* Plans from the player to (tx,tz). 0 = path stored (and an event), CP_STAGE_BLOCK_UNREACHABLE otherwise. */
static int bank_rim(const CpStageWorld *w,float *x,float *z);
static int plan_path(CpStageWorld *w,float tx,float tz){
    float pp[CP_STAGE_MAX_PATH][2],length_m=0;
    int n=0;
    if(!nav_ready(w))return CP_STAGE_BLOCK_UNREACHABLE;   /* builds nav.climb and nav.grip, which the call below reads */
    walk_leave=1;
    const float r=cp_combat_body_radius(&w->player.profile);
    plan_no_start=0;
    int pc=plan_core(w,w->player.x,w->player.z,r,nav.climb,nav.grip,tx,tz,pp,&n,&length_m);
    if(pc&&plan_no_start){
        /* The routes keep a margin from deep water and steep ground, and a player can stand inside it (soak 4: on the pond's bank every click was refused). Then the
         * route starts at the nearest place it can: up the bank when the body rests on one, else 1.5 to 4.5 m away in a straight walk. */
        float sx=w->player.x,sz=w->player.z;
        const int rim=bank_rim(w,&sx,&sz);
        const float bx=sx,bz=sz;
        for(int k=rim?0:1;k<=24&&pc;k++){
            if(k){
                static const float DX[8]={1,.70710678f,0,-.70710678f,-1,-.70710678f,0,.70710678f},DZ[8]={0,.70710678f,1,.70710678f,0,-.70710678f,-1,-.70710678f};
                const float d=1.5f*(float)(1+(k-1)/8);
                sx=bx+DX[(k-1)%8]*d;sz=bz+DZ[(k-1)%8]*d;
                if(!cp_stage_can_walk(w,bx,bz,sx,sz,r))continue;
            }
            plan_no_start=0;n=0;
            pc=plan_core(w,sx,sz,r,nav.climb,nav.grip,tx,tz,pp,&n,&length_m);
            if(pc&&!plan_no_start)break;      /* it starts well and does not arrive: another start will not help */
        }
        if(!pc&&n<CP_STAGE_MAX_PATH){
            memmove(pp[1],pp[0],(size_t)n*sizeof *pp);n++;
            pp[0][0]=sx;pp[0][1]=sz;length_m+=length(sx-w->player.x,sz-w->player.z);
        }
    }
    walk_leave=0;
    if(pc)return CP_STAGE_BLOCK_UNREACHABLE;
    const float ex=tx,ez=tz;
    memset(w->path,0,sizeof w->path);
    memcpy(w->path,pp,(size_t)n*sizeof *pp);
    w->n_path=n;
    w->path_i=0;
    w->path_goal_x=ex;
    w->path_goal_z=ez;
    w->blocked_ticks=0;
    ev_push(w,CP_STAGE_EV_PATH_FOUND,0,0,-1,length_m,ex,ez);
    return 0;
}
/* Placement may need a route around a river. Preserve every observable field;
 * the navigation cache is derived and intentionally stays warm. */
int cp_stage_route_from_nest(CpStageWorld *w,float x,float z){
    float path[CP_STAGE_MAX_PATH][2];memcpy(path,w->path,sizeof path);
    const float px=w->player.x,pz=w->player.z,gx=w->path_goal_x,gz=w->path_goal_z;
    const int n=w->n_path,i=w->path_i,blocked=w->blocked_ticks;
    const uint32_t total=w->ev_total;const CpStageEvent event=w->events[total%CP_STAGE_MAX_EVENTS];
    w->player.x=w->setup.nest_x;w->player.z=w->setup.nest_z;
    int rc=plan_path(w,x,z);
    w->player.x=px;w->player.z=pz;memcpy(w->path,path,sizeof path);
    w->n_path=n;w->path_i=i;w->blocked_ticks=blocked;w->path_goal_x=gx;w->path_goal_z=gz;
    w->events[total%CP_STAGE_MAX_EVENTS]=event;w->ev_total=total;
    return rc==0;
}
int cp_stage_nav_warm(const CpStageWorld *w){
    if(!w||!nav_ready(w))return 0;
    for(int idx=0;idx<nav.dim*nav.dim;idx++){
        nav_cell(w,idx);
        nav_ground(w,idx%nav.dim,idx/nav.dim);
    }
    return nav.dim;
}
int cp_stage_path(const CpStageWorld *w,float *xz,int cap){
    if(!w||!xz||cap<0)return 0;
    int n=0;
    for(int i=w->path_i;i<w->n_path&&n<cap;i++,n++){
        xz[2*n]=w->path[i][0];
        xz[2*n+1]=w->path[i][1];
    }
    return n;
}
static void path_clear(CpStageWorld *w){
    w->n_path=w->path_i=w->blocked_ticks=w->replans=0;
    w->path_goal_x=w->path_goal_z=0;
    memset(w->path,0,sizeof w->path);
}
static int profile_valid(const CpCombatProfile *p){
    for(int k=0;k<8;k++)if(p->extra[k]>5)return 0;
    if(p->carnivore>1)return 0;
    return p->grip_traits<=127&&p->mouth<=5&&p->charge<=5&&p->spit<=5&&p->tail<=5&&p->guard<=5&&p->fire<=5&&isfinite(p->hp)&&p->hp>=1&&p->hp<=100000&&isfinite(p->stamina)&&p->stamina>=1&&p->stamina<=100000&&isfinite(p->speed)&&p->speed>=.5f&&p->speed<=12&&(p->radius_cm==0||(p->radius_cm>=CB_RADIUS_CM_MIN&&p->radius_cm<=CB_RADIUS_CM_MAX));
}
void cp_stage_setup_default(CpStageSetup *s,uint32_t seed){
    memset(s,0,sizeof *s);
    s->seed=seed;
    s->terrain_seed=7;
    s->flat_height=2;
    s->n=1;
    cp_combat_profile_default(&s->player);
    s->wild[0]=(CpStageSpawn){.x=0,.z=18,.home_x=0,.home_z=18,.species=3,.bot=-1,.profile=CP_STAGE_SPECIES[3].profile};
}
static void creature(CpStageCreature *c,float x,float z,int species,const CpCombatProfile *p){
    memset(c,0,sizeof *c);
    c->x=c->home_x=c->goal_x=x;
    c->z=c->home_z=c->goal_z=z;
    c->fz=1;
    c->profile=*p;
    c->hp=p->hp;
    c->stamina=p->stamina;
    c->species=species;
}
/* A243.1: a new grazer walks in. Slot i (a dead member of a herd) becomes a living creature of its authored profile at (x,z); its home stays where the
 * setup put it (the nest), so the herd's own rule (keep within 12 m of the nest) walks it in. Nothing of the old one is kept: no trust, no bond. */
void cp_stage_wild_respawn(CpStageWorld *w,int i,float x,float z){
    if(i<0||i>=w->setup.n)return;
    const CpStageSpawn *c=&w->setup.wild[i];
    creature(&w->wild[i],x,z,c->species,&c->profile);
    w->wild[i].home_x=c->home_x;
    w->wild[i].home_z=c->home_z;
    w->wild[i].fz=-1;
    w->wild[i].legs=c->legs;
    w->wild[i].roam_ticks=10;
    w->wake_until[i]=0;
    cp_stage_social_forget(w,i);
}
int cp_stage_reset(CpStageWorld *w,const CpStageSetup *s){
    if(!w||!s||s->n<0||s->n>CP_STAGE_MAX_WILD||s->n_obstacles<0||s->n_obstacles>CP_STAGE_MAX_OBSTACLES||s->terrain<0||s->terrain>CP_STAGE_FIELD||!profile_valid(&s->player))return -1;
    if(s->terrain==CP_STAGE_FIELD&&!(w->field&&field_ok(w->field)))return -1; /* FIELD needs cp_stage_attach_field() first */
    const float bound=bound_of(s->terrain,w->field);
    const float values[]={
        s->nest_x,s->nest_z,s->flat_height,s->water_x,s->water_z,s->water_radius
    };
    for(unsigned i=0;i<sizeof values/sizeof *values;i++)if(!isfinite(values[i])||ab(values[i])>10000)return -1;
    if(s->water_radius<0||ab(s->nest_x)>bound||ab(s->nest_z)>bound)return -1;
    for(int i=0;i<s->n;i++){
        const CpStageSpawn *c=&s->wild[i];
        if(c->species<0||c->species>=CP_STAGE_SPECIES_DEFINED||c->bot< -1||c->bot>=BOT_KIND_COUNT||!profile_valid(&c->profile)||!isfinite(c->x)||!isfinite(c->z)||!isfinite(c->home_x)||!isfinite(c->home_z)||ab(c->x)>bound||ab(c->z)>bound||ab(c->home_x)>bound||ab(c->home_z)>bound)return -1;
    }
    if(!cp_stage_nest_valid(s))return -1;
    for(int i=0;i<s->n_obstacles;i++){
        const CpStageObstacle *o=&s->obstacles[i];
        if(!isfinite(o->x)||!isfinite(o->z)||!isfinite(o->r)||o->r<0||o->r>1000)return -1;
    }
    if(s->n_family<0||s->n_family>CP_STAGE_RESERVE_FAMILY)return -1;   /* 3 siblings fill the pack; a 4th is kin that waits at the nest for U (A136) */
    if(s->n_family){
        int home=-1;
        for(int k=0;k<s->n_nests;k++)if(s->nests[k].kind==CP_NEST_HOME){if(home>=0)return -1;home=k;}
        if(home<0)return -1;
        if(!s->nests[home].members&&s->n+s->n_family>CP_STAGE_MAX_WILD-CP_STAGE_RESERVE_COUSIN)return -1;
        for(int j=0;j<s->n_family;j++)if(!isfinite(s->family[j].x)||!isfinite(s->family[j].z)||
            hypotf(s->family[j].x-s->nest_x,s->family[j].z-s->nest_z)>11.f||ab(s->family[j].x)>bound||ab(s->family[j].z)>bound)return -1;
        if(s->nests[home].members){int n=0;for(int i=0;i<s->n;i++)n+=(s->nests[home].members>>i)&1u;if(n!=s->n_family)return -1;}
    }
    /* Copy first so resetting from &world.setup is supported. */
    CpStageSetup copy=*s;
    /* The attached field survives reset only in FIELD mode (the caller attaches it first); other modes
     * never read it, and dropping it keeps a world from a previous FIELD run from leaking its pointer. */
    const CpStageField *field=copy.terrain==CP_STAGE_FIELD?w->field:NULL;
    memset(w,0,sizeof *w);
    w->field=field;
    w->motion=CP_STAGE_MOTION;
    w->field_hash=field?field->hash:0;
    w->setup=copy;
    if(copy.n_family)for(int k=0;k<copy.n_nests;k++)if(copy.nests[k].kind==CP_NEST_HOME&&!copy.nests[k].members){
        for(int j=0;j<copy.n_family;j++)w->setup.nests[k].members|=1u<<w->setup.n++;
    }
    cp_stage_social_reset(w);
    cp_stage_pack_reset(w);
    cp_stage_fight_reset(w);
    cp_stage_nest_reset(w);
    cp_stage_song_reset(w);
    w->active=-1;
    cp_rng_seed(&w->spawn_rng,copy.seed^0x53504157u);
    cp_rng_seed(&w->roam_rng,copy.seed^0x524f414du);
    seed_noise(w);
    creature(&w->player,copy.nest_x,copy.nest_z,-1,&copy.player);
    w->player.legs=copy.player_legs;
    w->run_stamina=1000;
    cp_stage_parts_reset(w);
    cp_stage_secrets_reset(w);
    cp_stage_dig_reset(w);
    cp_combat_loadout_starter(&w->loadout,&copy.player);
    for(int i=0;i<copy.n;i++){
        if(cp_stage_family(w,i))continue; /* authored family never consumes spawn RNG, including expanded setup resets */
        const CpStageSpawn *c=&copy.wild[i];
        creature(&w->wild[i],c->x,c->z,c->species,&c->profile);
        w->wild[i].home_x=c->home_x;
        w->wild[i].home_z=c->home_z;
        w->wild[i].fz=-1;
        w->wild[i].legs=c->legs;
        w->wild[i].roam_ticks=10+(int)(cp_rng_u32(&w->spawn_rng)%40);
    }
    cp_stage_family_hatch(w);
    cp_stage_recipes_reset(w);
    cp_stage_grazer_reset(w);
    cp_stage_raid_open(w);
    w->hash=cp_stage_hash(w);
    return 0;
}
/* faceoff-3: how long a species stalks before it attacks (ticks at 10 Hz; starting values, tests/test_faceoff.c): aggressive 10..19, territorial 10..25, timid 25..40 */
static void bot_temper(CpBot *b,int temperament){
    if(temperament==CP_STAGE_AGGRESSIVE){b->patience_lo=10;b->patience_n=CB_FO_BOT_PAT_AGGR_N;}
    else if(temperament==CP_STAGE_TERRITORIAL){b->patience_lo=10;b->patience_n=16;}
    else{b->patience_lo=25;b->patience_n=16;}
}
static void bot_store(CpStageBot *s,const CpBot *b){
    s->rng=b->rng;
    s->kind=b->kind;
    s->spam_move=b->spam_move;
    s->delay=b->delay;
    s->reaction=b->reaction;
    s->ranged_commit=b->ranged_commit;
    s->timer=b->timer;
    s->sidestep_first=b->sidestep_first;s->stalk_t=b->stalk_t;s->stalk_sw=b->stalk_sw;s->stalk_dir=b->stalk_dir;
    s->fo_atk=b->fo_atk;s->side_st=b->side_st;s->side_t=b->side_t;s->patience_lo=b->patience_lo;s->patience_n=b->patience_n;
}
static CpBot bot_load(const CpStageBot *s){
    CpBot b={
        0
    };
    b.rng=s->rng;
    b.filler=CB_MOVE_NONE;
    b.kind=s->kind;
    b.spam_move=s->spam_move;
    b.delay=s->delay;
    b.reaction=s->reaction;
    b.ranged_commit=s->ranged_commit;
    b.timer=s->timer;
    b.sidestep_first=s->sidestep_first;b.stalk_t=s->stalk_t;b.stalk_sw=s->stalk_sw;b.stalk_dir=s->stalk_dir;
    b.fo_atk=s->fo_atk;b.side_st=s->side_st;b.side_t=s->side_t;b.patience_lo=s->patience_lo;b.patience_n=s->patience_n;
    return b;
}
/* ---- A108 pack in the fight ----
 * Index map, in one place: combat 0 = the player, 1 = the wild creature that is `active`, 2.. = companions in the order they joined
 * (pack.cidx[k] holds slot k's combat index while it is CP_PACK_FIGHT). cp_stage_fighter_id() is the only function that turns a combat
 * index into a world id; every other place asks it. Companions join through cp_combat_add at their real position and leave through
 * cp_combat_remove; a world with no pack never reaches any of this (pack.used is 0). */
static int creature_is_dead(const CpStageCreature *e);
/* A164 face-off: every stage fighter fights under it unless a test turns it off (CP_STAGE_FLAG_NO_FACEOFF, the baseline of tests/test_faceoff.c). */
static int faceoff_on(const CpStageWorld *w){return !(w->debug_flags&CP_STAGE_FLAG_NO_FACEOFF);}
int cp_stage_fighter_id(const CpStageWorld *w,int ci){
    if(w->active<0||ci<0||ci>=w->combat.n)return -1;
    if(ci==0)return 0;
    if(ci==1)return w->active+1;
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]==ci)return w->pack.slot[k]+1;
    if(w->fight.used)for(int k=1;k<CP_FIGHT_FOES;k++)if(w->fight.mode[k]==CP_FOE_FIGHTING&&w->fight.fci[k]==ci)return w->fight.foe[k]+1;
    return -1;
}
#define CP_PACK_RETREAT_TICKS 50   /* a wounded or timid companion runs this long from the fight (5 s) */
#define CP_PACK_FOE_RANGE 20.f     /* the wild scores a fighter by threat + (this - gap) * CP_PACK_FOE_NEAR ... */
#define CP_PACK_FOE_NEAR .5f       /* ... hp per metre closer: with no damage dealt yet the nearest one is the target */
static int pack_join_delay(const CpStageWorld *w,int i){
    if(w->debug_flags&CP_STAGE_FLAG_JOIN_NOW)return 0;
    uint32_t h=w->setup.seed*0x9E3779B1u^(uint32_t)(i+1)*0x85EBCA6Bu^(w->tick-(uint32_t)w->combat.tick)*0xC2B2AE35u;
    h^=h>>15;h*=0x2C1B3C6Du;h^=h>>12;h*=0x297A2D39u;h^=h>>15;
    return CP_PACK_JOIN_BASE+(int)(h%CP_PACK_JOIN_SPREAD);
}
#ifndef CP_PACK_PLAYER_BIAS
#define CP_PACK_PLAYER_BIAS 0.f
#endif
#define CP_PACK_THREAT_DECAY .99f  /* per tick: half after 7 s */
static float gait_speed(const CpCombatProfile *p,float fr);
/* A251 / RULE-1: scale outdoor gaits once, including pack and raid movement.
 * The separate A164 fight speed, player and authored speeds stay unchanged. */
static float species_factor(int species){return species==2?.6f:1.f;}
static float wild_gait(const CpStageCreature *e,float fr){
    return gait_speed(&e->profile,fr)*species_factor(e->species);
}
static int pack_in_arena(const CpStageWorld *w,const CpStageCreature *e){
    const float r=cp_combat_body_radius(&e->profile),x=e->x-w->arena_x+20,y=e->z-w->arena_z+20;
    return x>=r+.5f&&x<=40-r-.5f&&y>=r+.5f&&y<=40-r-.5f;
}
static int combat_slot(CpStageWorld *w,const CpCombatSpawn *sp);
/* R6 (review-rules): a fighter comes to the fight with the stamina it has, and its body's own maximum stays the ceiling. The spawn used to give the current
 * stamina as the MAXIMUM (prof.stamina), so whoever came tired could never recover past that level until the fight ended (tests/test_heal.c tired_entry). */
static void enter_tired(CpStageWorld *w,int ci,const CpStageCreature *e){
    CpCombatCreature *c=&w->combat.c[ci];
    c->stamina=clamp(e->stamina,0,c->prof.stamina);
}
static int pack_join(CpStageWorld *w,int k){
    CpStagePack *pk=&w->pack;
    const int i=pk->slot[k];
    CpStageCreature *e=&w->wild[i];
    const CpStageCreature *en=&w->wild[w->active];
    CpCombatSpawn sp={0};
    sp.prof=e->profile;
    sp.calcium=w->recipes.wild_calcium[i];
    if(e->species==2&&!cp_stage_family(w,i)){   /* the same Espinodo kit start() gives the wild one */
        sp.prof.extra[7]=2;sp.prof.carnivore=1;sp.prof.mouth=2;
        sp.has_loadout=1;cp_combat_loadout_default(&sp.loadout,&sp.prof);
        sp.loadout.known|=1u<<CB_SPINE_VOLLEY;sp.loadout.sig_slot=3;sp.loadout.slot[3]=CB_SPINE_VOLLEY;
    }
    sp.prof.speed=(e->species<6)?gait_speed(&e->profile,w->motion.sprint_k)*w->motion.jog_k:e->profile.speed*w->motion.jog_k;   /* A164: as in start() */
    if(cp_stage_family(w,i)){sp.has_loadout=1;sp.loadout=w->loadout;sp.loadout.known=cp_stage_known_moves(w);}
    sp.prof.hp=e->hp;
    sp.x=e->x-w->arena_x+20;
    sp.y=e->z-w->arena_z+20;
    sp.fx=en->x-e->x;
    sp.fy=en->z-e->z;
    sp.team=0;
    const int ci=combat_slot(w,&sp);
    if(ci<0)return -1;
    enter_tired(w,ci,e);
    if(faceoff_on(w))cp_combat_fo_enable(&w->combat,ci,1);
    const int generation=cp_stage_cousin_generation(w,i+1);
    if(generation>0&&w->parts.tiers_on)cp_stage_genome_tiers(w->ancestry.forms[generation-1].form.body,w->combat.c[ci].tiers);
    w->combat.ally_pass=1;
    CpBot b;
    int kind=w->setup.wild[i].bot;
    if(kind<0)kind=CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_TERRITORIAL?BOT_GREEDY:BOT_COUNTER;
    bot_init(&b,kind,w->setup.seed+1+0x9E3779B1u*(uint32_t)(i+2));   /* its own stream: nothing the wild or the world draws changes */
    bot_temper(&b,CP_STAGE_SPECIES[e->species].temperament);
    if(cp_stage_raider_nest(w,(int)(e-w->wild))>=0)b.sidestep_first=1;
    bot_store(&pk->bot[k],&b);
    pk->cidx[k]=ci;
    w->fight.ftgt[k]=1;
    w->pt.friend_rest[k]=0;   /* A232.3: a new fighter starts ready (all zero with pointer off) */
    pk->mode[k]=CP_PACK_FIGHT;
    pk->path_n[k]=pk->path_i[k]=0;
    ev_push(w,CP_STAGE_EV_FRIEND_JOINED,i+1,w->active+1,k,0,e->x,e->z);
    return 0;
}
/* A companion leaves the fight (it keeps the hp the combat gave it) and does `mode` next. */
static void pack_leave(CpStageWorld *w,int k,int reason,int mode,int enemy_id){
    CpStagePack *pk=&w->pack;
    const int i=pk->slot[k];
    CpStageCreature *e=&w->wild[i];
    if(pk->cidx[k]>=0)cp_combat_remove(&w->combat,pk->cidx[k]);
    ev_push(w,CP_STAGE_EV_FRIEND_LEFT,i+1,enemy_id,reason,e->hp,e->x,e->z);
    pk->left_mask|=1<<k;
    w->pt.friend_rest[k]=0;
    pk->cidx[k]=-1;
    pk->mode[k]=mode;
    pk->timer[k]=mode==CP_PACK_RETREAT?CP_PACK_RETREAT_TICKS:0;
    pk->path_n[k]=pk->path_i[k]=0;
    if(mode==CP_PACK_HOME)e->returning=1;
}
/* Who may join: a living companion within R of the player and at least 30 % hp that is not timid, and not on a fight the player started
 * against a bonded creature or against its own species (today's rules for attacking a bonded creature or its kin stay). Timid ones flee. */
/* A265.2: while the player's fight is over a mound they are breaking, one companion goes at each guard that fights (the one nearest to it: the one the guard is on); the others stay on the mound.
 * 1 = slot k keeps biting the mound. */
static int pack_at_mound(const CpStageWorld *w,int k){
    if(cp_stage_nest_in_hand(w)<0)return 0;
    int foes=1,out=0;
    for(int f=1;f<CP_FIGHT_FOES&&w->fight.used;f++)foes+=w->fight.foe[f]>=0&&w->fight.mode[f]==CP_FOE_FIGHTING;
    const CpStageCreature *g=&w->wild[w->active];
    const float d=dist(&w->wild[w->pack.slot[k]],g);
    for(int o=0;o<CP_PACK_MAX;o++){
        if(o==k||w->pack.slot[o]<0)continue;
        if(w->pack.mode[o]==CP_PACK_FIGHT||w->pack.mode[o]==CP_PACK_JOIN)out++;
        else if(w->pack.mode[o]==CP_PACK_FOLLOW&&!(w->pack.left_mask>>o&1)){const float e=dist(&w->wild[w->pack.slot[o]],g);out+=e<d||(e==d&&o<k);}
    }
    return out>=foes;
}
static void pack_recruit(CpStageWorld *w){
    CpStagePack *pk=&w->pack;
    if(!pk->used||w->active<0)return;
    for(int k=0;k<CP_PACK_MAX;k++){
        const int i=pk->slot[k];
        if(i<0||i==w->active||pk->mode[k]!=CP_PACK_FOLLOW||(pk->left_mask>>k&1))continue;   /* one stay per fight: a slot is used once */
        CpStageCreature *e=&w->wild[i];
        if(creature_is_dead(e)||dist(e,&w->player)>CP_PACK_JOIN_R)continue;
        if(pk->exempt_all||(pk->exempt_species>=0&&e->species==pk->exempt_species&&!cp_stage_family(w,i)))continue;
        if(e->hp<CP_PACK_HP_MIN*e->profile.hp)continue;
        if(pack_at_mound(w,k))continue;
        if(CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_TIMID&&!cp_stage_family(w,i)&&cp_stage_grazer_nest(w,i)<0){pk->mode[k]=CP_PACK_RETREAT;pk->timer[k]=CP_PACK_RETREAT_TICKS;continue;}
        if(w->combat.tick>=pack_join_delay(w,i)&&pack_in_arena(w,e)){if(pack_join(w,k)==0)continue;}   /* before the delay it runs in and waits at the edge */
        pk->mode[k]=CP_PACK_JOIN;
    }
}
/* A companion that was outside the arena enters when its body is inside. */
static void pack_arrive(CpStageWorld *w){
    CpStagePack *pk=&w->pack;
    for(int k=0;k<CP_PACK_MAX;k++)
        if(pk->slot[k]>=0&&pk->mode[k]==CP_PACK_JOIN&&w->combat.tick>=pack_join_delay(w,pk->slot[k])&&pack_in_arena(w,&w->wild[pk->slot[k]]))pack_join(w,k);
}
/* --- A232.3 pointer-6: friends in the pointer fight (setup.pointer only; every number a lab starting value in world.h, tests/test_pointer.c) ---------------------------------------------
 * Friends follow the player's kept target (the lock) and otherwise spread over the foes; they bite on a steady clock; a foe goes for the friend that ties it up; a friend under 25 % health
 * breaks off (stays in the combat world as a runner), heals while no foe is near, and returns at 50 %. State: CpStagePointer.friend_rest[pack slot] (bits in world.h). */
static int pt_friend_slot(const CpStageWorld *w,int ci){
    if(!w->pack.used)return -1;
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.slot[k]>=0&&w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]==ci)return k;
    return -1;
}
/* surface gap from combat body `ci` to the nearest living foe (the other team); *near gets its combat index (-1 none) */
static float pt_foe_gap(const CpStageWorld *w,int ci,int *near){
    const CpCombatCreature *me=&w->combat.c[ci];
    float best=1e9f;int bi=-1;
    for(int j=0;j<w->combat.n;j++){
        const CpCombatCreature *c=&w->combat.c[j];
        if(j==ci||!c->alive||c->team==me->team)continue;
        float g=length(c->x-me->x,c->y-me->y)-cp_combat_body_radius(&c->prof)-cp_combat_body_radius(&me->prof);
        if(g<0)g=0;
        if(g<best){best=g;bi=j;}
    }
    if(near)*near=bi;
    return best;
}
/* a resting friend farther than CP_PT_FRIEND_CALM_R from every foe: no foe chooses it */
static int pt_friend_hidden(const CpStageWorld *w,int ci){
    if(!w->setup.pointer||ci<2)return 0;
    const int k=pt_friend_slot(w,ci);
    return k>=0&&(w->pt.friend_rest[k]&CP_PT_FRIEND_REST)&&pt_foe_gap(w,ci,NULL)>CP_PT_FRIEND_CALM_R;
}
/* Item 2, tie up: a foe that would go for the player goes for the friend that is on it within CP_PT_TIE_REACH instead, unless the player is attacking it (it is the kept target). The stored pick
 * (the 25 % hysteresis) is not touched. */
static int pt_tie(const CpStageWorld *w,int foe_ci,int bi){
    if(!w->setup.pointer||bi!=0)return bi;
    if(w->pt.repeat&&foe_ci==1)return bi;
    float best=1e9f;int pick=bi;
    for(int k=0;k<CP_PACK_MAX;k++){
        if(w->pack.slot[k]<0||w->pack.mode[k]!=CP_PACK_FIGHT||(w->pt.friend_rest[k]&CP_PT_FRIEND_REST))continue;
        const int ci=w->pack.cidx[k];
        if(ci<2||!w->combat.c[ci].alive||(w->fight.used?w->fight.ftgt[k]:1)!=foe_ci)continue;
        const CpCombatCreature *f=&w->combat.c[ci],*e=&w->combat.c[foe_ci];
        float g=length(f->x-e->x,f->y-e->y)-cp_combat_body_radius(&f->prof)-cp_combat_body_radius(&e->prof);
        if(g<0)g=0;
        if(g<=CP_PT_TIE_REACH&&g<best){best=g;pick=ci;}
    }
    return pick;
}
/* The wild goes for the fighter with the highest threat (damage dealt to it, decaying) plus nearness; a change of target needs a 25 % better score. */
static int pack_foe(CpStageWorld *w){
    CpStagePack *pk=&w->pack;
    const CpCombatCreature *en=&w->combat.c[1];
    float best=-1,cur=-1;
    int bi=0;
    for(int ci=0;ci<w->combat.n;ci++){
        if(ci==1||!w->combat.c[ci].alive||w->combat.c[ci].team==en->team||(ci>1&&cp_stage_fighter_id(w,ci)<0)||pt_friend_hidden(w,ci))continue;
        const CpCombatCreature *c=&w->combat.c[ci];
        float gap=length(c->x-en->x,c->y-en->y)-cp_combat_body_radius(&c->prof);
        if(gap<0)gap=0;
        const float score=(ci==0?CP_PACK_PLAYER_BIAS:0.f)+pk->threat[ci]+(CP_PACK_FOE_RANGE>gap?(CP_PACK_FOE_RANGE-gap)*CP_PACK_FOE_NEAR:0);
        if(ci==pk->foe)cur=score;
        if(score>best){best=score;bi=ci;}
    }
    if(cur>=0&&best<cur*1.25f+2.f)bi=pk->foe;
    pk->foe=bi;
    return pt_tie(w,1,bi);   /* A232.3: a friend that ties it up draws it off the player */
}
/* ---- CR-1 multi-fighter fight (docs/plans/combat-roles.md 1) ----
 * Roster slot 0 is always `w->active` in combat slot 1, so every old path (observation, rewards, the player's lock, the matrix bots) keeps working;
 * the other foes take combat slots in join order (a dead slot is reused). The player locks the roster's slot 0: a lock switch swaps the two foes'
 * combat slots (cp_combat_swap) and everything that follows the active foe with them. Nothing here runs unless setup.multi is set. */
static void walk(CpStageWorld *w,CpStageCreature *c,float dx,float dz,float speed,float jog);
static void pack_gaits(const CpStageWorld *w,const CpStageCreature *e,float *jog,float *run);
static int combat_slot(CpStageWorld *w,const CpCombatSpawn *sp){
    if(w->fight.used)for(int ci=2;ci<w->combat.n;ci++)if(!w->combat.c[ci].alive){
        int mapped=0;
        for(int k=0;k<CP_PACK_MAX;k++)mapped|=w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]==ci;
        for(int k=1;k<CP_FIGHT_FOES;k++)mapped|=w->fight.mode[k]==CP_FOE_FIGHTING&&w->fight.fci[k]==ci;
        if(!mapped)return cp_combat_reuse(&w->combat,ci,sp);
    }
    return cp_combat_add(&w->combat,sp);
}
static int foe_count(const CpStageWorld *w,int mode){
    int n=0;
    for(int k=0;k<CP_FIGHT_FOES;k++)n+=w->fight.foe[k]>=0&&(mode<0?w->fight.mode[k]!=CP_FOE_FREE:w->fight.mode[k]==mode);
    return n;
}
static int foe_free_slot(const CpStageWorld *w){
    for(int k=1;k<CP_FIGHT_FOES;k++)if(w->fight.foe[k]<0||w->fight.mode[k]==CP_FOE_FREE)return k;
    return -1;
}
/* The same spawn start() and pack_join() build, for a wild creature that joins the foes (team 1). */
static void foe_spawn(const CpStageWorld *w,int i,CpCombatSpawn *sp){
    const CpStageCreature *e=&w->wild[i];
    memset(sp,0,sizeof *sp);
    sp->prof=e->profile;
    sp->calcium=w->recipes.wild_calcium[i];
    if(e->species==2&&!cp_stage_family(w,i)){
        sp->prof.extra[7]=2;sp->prof.carnivore=1;sp->prof.mouth=2;
        sp->has_loadout=1;cp_combat_loadout_default(&sp->loadout,&sp->prof);
        sp->loadout.known|=1u<<CB_SPINE_VOLLEY;sp->loadout.sig_slot=3;sp->loadout.slot[3]=CB_SPINE_VOLLEY;
    }
    sp->prof.speed=(e->species<6)?gait_speed(&e->profile,w->motion.sprint_k)*w->motion.jog_k:e->profile.speed*w->motion.jog_k;
    sp->prof.hp=e->hp;
    sp->x=e->x-w->arena_x+20;
    sp->y=e->z-w->arena_z+20;
    sp->fx=w->player.x-e->x;
    sp->fy=w->player.z-e->z;
    sp->team=1;
}
static void foe_join(CpStageWorld *w,int k){
    CpStageFight *f=&w->fight;
    const int i=f->foe[k];
    CpStageCreature *e=&w->wild[i];
    CpCombatSpawn sp;
    foe_spawn(w,i,&sp);
    const int ci=combat_slot(w,&sp);
    if(ci<0)return;
    enter_tired(w,ci,e);
    if(faceoff_on(w))cp_combat_fo_enable(&w->combat,ci,1);
    const int generation=cp_stage_cousin_generation(w,i+1);
    if(generation>0&&w->parts.tiers_on)cp_stage_genome_tiers(w->ancestry.forms[generation-1].form.body,w->combat.c[ci].tiers);
    CpBot b;
    int kind=w->setup.wild[i].bot;
    if(kind<0)kind=CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_TERRITORIAL?BOT_GREEDY:BOT_COUNTER;
    bot_init(&b,kind,w->setup.seed+1+0x7F4A7C15u*(uint32_t)(i+3));   /* its own stream, seeded by its wild index: nothing the wild or the world draws changes */
    bot_temper(&b,CP_STAGE_SPECIES[e->species].temperament);
    if(cp_stage_raider_nest(w,(int)(e-w->wild))>=0)b.sidestep_first=1;
    bot_store(&f->bot[k],&b);
    f->fci[k]=ci;f->mode[k]=CP_FOE_FIGHTING;f->tgt[k]=0;
    memset(f->threat[k],0,sizeof f->threat[k]);
    f->joined++;
    ev_push(w,CP_STAGE_EV_FOE_JOINED,i+1,w->active+1,cp_stage_group(w,i),f->group&&cp_stage_group(w,i)==f->group?0:1,e->x,e->z);
}
/* Who may join: a living wild creature of a fighting foe's group (or an aggressive one right at the player) within CP_FOE_JOIN_R, not timid, bonded,
 * calmed, hidden, hurt below its line or already gone from this fight. It takes a roster slot and walks in; it enters the combat after the A108 delay once
 * its body is inside the frame. With the roster full it waits in the ring (queue) and steps in when a slot frees. */
static void foe_recruit(CpStageWorld *w){
    CpStageFight *f=&w->fight;
    if(w->active<0)return;
    int any_group=0;
    for(int k=0;k<CP_FIGHT_FOES;k++)if(f->foe[k]>=0&&f->mode[k]!=CP_FOE_FREE){if(cp_stage_group(w,f->foe[k]))any_group=1;}
    for(int i=0;i<w->setup.n&&i<32;i++){
        CpStageCreature *e=&w->wild[i];
        if(cp_stage_foe_slot(w,i)>=0||i==w->active||creature_is_dead(e)||(f->gone>>i&1u))continue;
        const int queued=(int)(f->queue>>i&1u);
        if(cp_stage_pack_slot(w,i)>=0||cp_stage_family(w,i)||e->hp<=0||e->returning||w->social.c[i].bonded||w->social.c[i].calm_ticks>0)continue;
        if((CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_TIMID&&!w->setup.group[i])||cp_stage_creature_hidden(w,i)||cp_stage_song_holds(w,i))continue;   /* a timid species flees the fight, unless the setup put it in the group on purpose */
        if(w->nests.used&&cp_stage_nest_fleeing(w,i))continue;
        const float d=dist(e,&w->player);
        int ingroup=0;
        const int g=cp_stage_group(w,i);
        if(g&&any_group)for(int k=0;k<CP_FIGHT_FOES;k++)if(f->foe[k]>=0&&f->mode[k]!=CP_FOE_FREE&&cp_stage_group(w,f->foe[k])==g)ingroup=1;
        const int own=CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_AGGRESSIVE&&d<CP_FOE_OWN_R;
        if(!ingroup&&!own)continue;
        if(!queued&&d>CP_FOE_JOIN_R)continue;
        const int k=foe_free_slot(w);
        if(k<0||(f->group>=100&&foe_count(w,-1)>=CP_FOE_NEST_CAP)){f->queue|=1u<<i;continue;}   /* the roster is full (a nest defends with 3 at a time): wait in the ring */
        f->queue&=~(1u<<i);
        f->foe[k]=i;f->mode[k]=CP_FOE_JOINING;f->fci[k]=-1;f->tgt[k]=0;
        memset(f->threat[k],0,sizeof f->threat[k]);
    }
    /* walkers that are in time and inside the frame enter the combat */
    for(int k=1;k<CP_FIGHT_FOES;k++){
        if(f->foe[k]<0||f->mode[k]!=CP_FOE_JOINING)continue;
        const int i=f->foe[k];
        const int nk=cp_stage_raider_nest(w,i);
        const int party=nk>=0&&w->nests.nest[nk].raid_kind==CP_RAID_GRAZER&&
            ((uint32_t)w->nests.nest[nk].raider&(1u<<i))&&
            ((uint32_t)w->nests.nest[nk].raider&(1u<<w->active));
        if((party||w->combat.tick>=pack_join_delay(w,i))&&pack_in_arena(w,&w->wild[i]))foe_join(w,k);
    }
}
/* A foe that is not in the combat world yet: a joiner runs at the player; a queued one circles the fight at 12-18 m, facing it. */
static void foe_walk_in(CpStageWorld *w,int i){
    CpStageCreature *e=&w->wild[i];
    float jog,run;pack_gaits(w,e,&jog,&run);
    if(cp_stage_foe_slot(w,i)>=0){walk(w,e,w->player.x-e->x,w->player.z-e->z,run,jog);return;}
    const float dx=e->x-w->player.x,dz=e->z-w->player.z,d=length(dx,dz)>.01f?length(dx,dz):1.f;
    const float ux=dx/d,uz=dz/d,band=(CP_FOE_RING_MIN+CP_FOE_RING_MAX)*.5f;
    float gx=ux*.35f-uz*(((i&1)?1.f:-1.f)),gz=uz*.35f+ux*(((i&1)?1.f:-1.f));   /* drift round the fight, radial correction towards the band */
    gx+=ux*(band-d)*.12f;gz+=uz*(band-d)*.12f;
    const float l=length(gx,gz);
    if(l>.01f)walk(w,e,gx/l,gz/l,jog,jog);
}
/* the wild foe `k`'s pick among the player and the companions: threat dealt + nearness, halved for every other foe already on it (the crowding of the tokens),
 * a switch needs a 25 % better score (pack_foe's rule); with one foe it is pack_foe exactly. */
static int foe_pick(CpStageWorld *w,int k){
    CpStageFight *f=&w->fight;
    const int ci=f->fci[k];
    const CpCombatCreature *en=&w->combat.c[ci];
    float *thr=k==0?w->pack.threat:f->threat[k];
    const int cur_t=k==0?w->pack.foe:f->tgt[k];
    float best=-1,cur=-1;
    int bi=0;
    for(int cj=0;cj<w->combat.n;cj++){
        const CpCombatCreature *c=&w->combat.c[cj];
        if(cj==ci||!c->alive||c->team==en->team||(cj>1&&cp_stage_fighter_id(w,cj)<0)||pt_friend_hidden(w,cj))continue;
        float gap=length(c->x-en->x,c->y-en->y)-cp_combat_body_radius(&c->prof);
        if(gap<0)gap=0;
        float score=(cj==0?CP_PACK_PLAYER_BIAS:0.f)+thr[cj]+(CP_PACK_FOE_RANGE>gap?(CP_PACK_FOE_RANGE-gap)*CP_PACK_FOE_NEAR:0);
        for(int m=0;m<CP_FIGHT_FOES;m++)if(m!=k&&f->foe[m]>=0&&f->mode[m]==CP_FOE_FIGHTING&&(m==0?w->pack.foe:f->tgt[m])==cj)score*=.5f;
        if(cj==cur_t)cur=score;
        if(score>best){best=score;bi=cj;}
    }
    if(cur>=0&&best<cur*1.25f+2.f)bi=cur_t;
    if(k==0)w->pack.foe=bi;else f->tgt[k]=bi;
    return pt_tie(w,ci,bi);
}
/* a companion's target foe (a combat index): the threat it dealt + nearness, halved per other companion on the same foe, 25 % hysteresis */
/* A232.3 item 1: the kept target (the lock, combat slot 1) while the player keeps one; otherwise each friend takes the foe nearest to it that the fewest other friends are on (a foe already
 * taken costs 100 m, so a spread wins unless there are more friends than foes); it keeps its foe unless another is 3 m better. */
static int friend_pick_pt(CpStageWorld *w,int pk){
    CpStageFight *f=&w->fight;
    const int ci=w->pack.cidx[pk];
    if(w->pt.target&&w->combat.c[1].alive){f->ftgt[pk]=1;return 1;}
    const CpCombatCreature *me=&w->combat.c[ci];
    float best=1e9f,cur=1e9f;
    int bi=1;
    for(int m=0;m<CP_FIGHT_FOES;m++){
        if(f->foe[m]<0||f->mode[m]!=CP_FOE_FIGHTING)continue;
        const int cj=f->fci[m];
        const CpCombatCreature *c=&w->combat.c[cj];
        if(!c->alive)continue;
        float score=length(c->x-me->x,c->y-me->y)-cp_combat_body_radius(&c->prof);
        for(int o=0;o<CP_PACK_MAX;o++)if(o!=pk&&w->pack.mode[o]==CP_PACK_FIGHT&&w->pack.cidx[o]>=0&&f->ftgt[o]==cj&&!(w->pt.friend_rest[o]&CP_PT_FRIEND_REST))score+=100.f;
        if(cj==f->ftgt[pk])cur=score;
        if(score<best){best=score;bi=cj;}
    }
    if(cur<1e8f&&cur<=best+3.f)bi=f->ftgt[pk];
    f->ftgt[pk]=bi;
    return bi;
}
static int friend_pick(CpStageWorld *w,int pk){
    if(w->setup.pointer)return friend_pick_pt(w,pk);
    CpStageFight *f=&w->fight;
    const int ci=w->pack.cidx[pk];
    const CpCombatCreature *me=&w->combat.c[ci];
    float best=-1,cur=-1;
    int bi=1;
    for(int m=0;m<CP_FIGHT_FOES;m++){
        if(f->foe[m]<0||f->mode[m]!=CP_FOE_FIGHTING)continue;
        const int cj=f->fci[m];
        const CpCombatCreature *c=&w->combat.c[cj];
        if(!c->alive)continue;
        float gap=length(c->x-me->x,c->y-me->y)-cp_combat_body_radius(&c->prof);
        if(gap<0)gap=0;
        float score=(m==0?w->pack.threat[ci]:f->threat[m][ci])+(CP_PACK_FOE_RANGE>gap?(CP_PACK_FOE_RANGE-gap)*CP_PACK_FOE_NEAR:0);
        for(int o=0;o<CP_PACK_MAX;o++)if(o!=pk&&w->pack.mode[o]==CP_PACK_FIGHT&&f->ftgt[o]==cj)score*=.5f;
        if(cj==f->ftgt[pk])cur=score;
        if(score>best){best=score;bi=cj;}
    }
    if(cur>=0&&best<cur*1.25f+2.f)bi=f->ftgt[pk];
    f->ftgt[pk]=bi;
    return bi;
}
/* Foe slot k becomes the active one (combat slot 1): the lock switch, and the handover when the first foe dies or leaves. */
static void foe_promote(CpStageWorld *w,int k){
    CpStageFight *f=&w->fight;
    if(k<=0||k>=CP_FIGHT_FOES||f->mode[k]!=CP_FOE_FIGHTING||f->fci[k]<0)return;
    const int ck=f->fci[k];
    cp_combat_swap(&w->combat,1,ck);
    CpStageBot tb=w->bot;w->bot=f->bot[k];f->bot[k]=tb;
    float tt[CB_MAX_CREATURES];
    memcpy(tt,w->pack.threat,sizeof tt);memcpy(w->pack.threat,f->threat[k],sizeof tt);memcpy(f->threat[k],tt,sizeof tt);
    int t=w->pack.foe;w->pack.foe=f->tgt[k];f->tgt[k]=t;
    t=f->foe[0];f->foe[0]=f->foe[k];f->foe[k]=t;
    for(int o=0;o<CP_PACK_MAX;o++)f->ftgt[o]=f->ftgt[o]==1?ck:f->ftgt[o]==ck?1:f->ftgt[o];
    w->active=f->foe[0];
}
static void wild_home(CpStageWorld *w,int i){if(w->wild[i].returning!=CP_GAVE_UP)w->wild[i].returning=1;}   /* A277: one that gave up its chase still fights again */
/* The kill bookkeeping finish_by does for the active foe, for a foe that dies while others fight on. */
static void foe_killed(CpStageWorld *w,int i){
    CpStageCreature *e=&w->wild[i];
    const int id=i+1;
    e->dead=1;e->speed=0;
    if(w->ledger.enabled)cp_ledger_deed(&w->ledger,w->tick,CP_DEED_KILLS,1,(int32_t)(e->x*100),(int32_t)(e->z*100),id);
    ev_push(w,CP_STAGE_EV_KILL,0,id,-1,0,e->x,e->z);
    cp_stage_social_on_kill(w,i);
    cp_stage_parts_kill(w,i);
}
/* roster slot k leaves the fight (it is out of the combat world, or never entered); slot 0 hands the lock over first. Returns 0 when it is the last foe. */
static int foe_release(CpStageWorld *w,int k,int reason){
    CpStageFight *f=&w->fight;
    if(k==0){
        int m=-1;
        for(int q=1;q<CP_FIGHT_FOES;q++)if(f->mode[q]==CP_FOE_FIGHTING&&f->fci[q]>=0&&w->combat.c[f->fci[q]].alive){m=q;break;}
        if(m<0)return 0;
        foe_promote(w,m);
        k=m;
    }
    const int i=f->foe[k];
    CpStageCreature *e=&w->wild[i];
    if(f->fci[k]>=0&&reason!=CP_FOE_LEFT_DIED)cp_combat_remove(&w->combat,f->fci[k]);
    if(reason==CP_FOE_LEFT_DIED)foe_killed(w,i);
    else{e->returning=1;e->speed=0;if(reason==CP_FOE_LEFT_ROUT||reason==CP_FOE_LEFT_HP)cp_stage_raid_quit(w,i);}
    ev_push(w,CP_STAGE_EV_FOE_LEFT,i+1,w->active+1,reason,e->hp,e->x,e->z);
    f->gone|=1u<<i;
    const int g=cp_stage_group(w,i);
    if(g&&g==f->group)f->lost++;
    if(i==f->leader)f->leader=-2;   /* the leader is gone */
    f->foe[k]=-1;f->mode[k]=CP_FOE_FREE;f->fci[k]=-1;
    return 1;
}
/* After a combat tick: foes that died or left, the rout, and the lock handover. Returns 1 when the fight must end by a rout (nobody is left, nobody died last). */
static int foe_sweep(CpStageWorld *w){
    CpStageFight *f=&w->fight;
    for(int k=CP_FIGHT_FOES-1;k>=0;k--){
        if(f->foe[k]<0||f->mode[k]!=CP_FOE_FIGHTING)continue;
        if(!w->combat.c[f->fci[k]].alive){
            if(k==0&&foe_count(w,CP_FOE_FIGHTING)<2)continue;   /* the last foe: finish() books its death */
            foe_release(w,k,CP_FOE_LEFT_DIED);
        }
    }
    /* a rout: the group lost half its members or its leader; the foes at or under 60 % hp break, the healthy ones fight on (and so do those still walking in) */
    const int rout_now=f->group&&f->lost>0&&(f->leader==-2||(f->group_n>0&&f->lost*2>=f->group_n));
    if(rout_now&&!f->routed){
        f->routed=1;
        for(int k=1;k<CP_FIGHT_FOES;k++)if(f->foe[k]>=0&&f->mode[k]==CP_FOE_JOINING&&cp_stage_group(w,f->foe[k])==f->group){
            wild_home(w,f->foe[k]);f->gone|=1u<<f->foe[k];f->foe[k]=-1;f->mode[k]=CP_FOE_FREE;
        }
        for(int i=0;i<32;i++)if((f->queue>>i&1u)&&cp_stage_group(w,i)==f->group){f->queue&=~(1u<<i);f->gone|=1u<<i;wild_home(w,i);}
    }
    for(int k=CP_FIGHT_FOES-1;k>=0;k--){
        if(f->foe[k]<0||f->mode[k]!=CP_FOE_FIGHTING)continue;
        const int i=f->foe[k];
        const CpCombatCreature *c=&w->combat.c[f->fci[k]];
        if(!c->alive)continue;
        const CpStageSpecies *sp=&CP_STAGE_SPECIES[w->wild[i].species];
        const float share=c->hp/c->prof.hp;
        const int others=foe_count(w,-1)>1;
        int reason=-1;
        if(f->routed&&cp_stage_group(w,i)==f->group&&share<=CP_FOE_ROUT_HP)reason=CP_FOE_LEFT_ROUT;
        else if(others&&dist(&w->wild[i],&w->player)>CP_PACK_GIVE_UP)reason=CP_FOE_LEFT_FAR;
        else if(others&&sp->temperament==CP_STAGE_TIMID&&share<.5f)reason=CP_FOE_LEFT_HP;
        else if(others&&sp->temperament==CP_STAGE_TERRITORIAL&&share<CP_FOE_TERRITORIAL_HP)reason=CP_FOE_LEFT_HP;
        if(reason<0)continue;
        if(!foe_release(w,k,reason)&&reason==CP_FOE_LEFT_ROUT)return 1;   /* the last foe breaks too: a rout victory */
    }
    return 0;
}
static void start(CpStageWorld *w,int index){
    CpStageCreature *e=&w->wild[index],*p=&w->player;
    if(w->falling||e->slip_air)return; /* an encounter must not freeze a fall */
    const int enemy_bonded=w->social.c[index].bonded;   /* A108: read before on_fight breaks the bond */
    cp_stage_social_on_fight(w,index);
    w->arena_x=(p->x+e->x)/2;
    w->arena_z=(p->z+e->z)/2;
    CpCombatSetup s={
        0
    };
    s.seed=w->setup.seed;
    s.n=2;
    s.flat=1;
    CpStageCreature *c[2]={
        p,e
    };
    for(int i=0;i<2;i++){
        if(i==0){
            s.c[0].has_loadout=1;
            s.c[0].loadout=w->loadout;
            s.c[0].loadout.known=cp_stage_known_moves(w);
        }
        s.c[i].prof=c[i]->profile;
        s.c[i].calcium=i?w->recipes.wild_calcium[index]:w->recipes.calcium;
        s.c[i].mineral=i?0:w->recipes.mineral;
        if(i && c[i]->species==2&&!cp_stage_family(w,index)){
            s.c[i].prof.extra[7]=2;s.c[i].prof.carnivore=1;s.c[i].prof.mouth=2;
            s.c[i].has_loadout=1;cp_combat_loadout_default(&s.c[i].loadout,&s.c[i].prof);
            s.c[i].loadout.known|=1u<<CB_SPINE_VOLLEY;s.c[i].loadout.sig_slot=3;s.c[i].loadout.slot[3]=CB_SPINE_VOLLEY;
        }
        /* A164: a fight is run at the body's run gait (Fr 2.2 x M), for the player and the wild alike (the wild damping wild_k is a roaming matter);
         * star, slug and radial keep their authored speed x M. Only the stage: the arena's profile speed is its own. */
        s.c[i].prof.speed=(i==0||c[i]->species<6)?gait_speed(&c[i]->profile,w->motion.sprint_k)*w->motion.jog_k:c[i]->profile.speed*w->motion.jog_k;
        s.c[i].prof.hp=c[i]->hp;
        s.c[i].x=c[i]->x-w->arena_x+20;
        s.c[i].y=c[i]->z-w->arena_z+20;
        s.c[i].fx=c[1-i]->x-c[i]->x;
        s.c[i].fy=c[1-i]->z-c[i]->z;
        s.c[i].team=(uint8_t)i;
    }
    cp_combat_reset(&w->combat,&s);
    enter_tired(w,0,p);enter_tired(w,1,e);
    cp_combat_ctx_enable(&w->combat,0,p->speed);   /* A72/A74: the player's pressed attacks pick a variant by distance and speed */
    if(faceoff_on(w)){cp_combat_fo_enable(&w->combat,0,1);cp_combat_fo_enable(&w->combat,1,0);}   /* A164: both fighters lock on each other */
    w->combat.c[0].ctx_on=CB_CTX_STAGE;
    if(w->setup.pointer){w->combat.c[0].pt_on=1;w->pt.dash_charges=CP_PT_DASH_CHARGES;w->pt.dash_refill=0;}   /* A232: pointer mode: free movement, the heavy bite and the dash for the player (both charges full) */
    w->combat.c[0].vx=p->fx*p->speed;w->combat.c[0].vy=p->fz*p->speed;
    memcpy(w->combat.c[0].cd,w->recipes.cd,sizeof w->recipes.cd);
    w->combat.c[0].calcium=w->recipes.calcium;w->combat.c[0].mineral=w->recipes.mineral;
    w->combat.c[1].calcium=w->recipes.wild_calcium[index];
    if(w->ancestry.count&&w->parts.tiers_on)cp_stage_genome_tiers(w->ancestry.forms[w->ancestry.count-1].form.body,w->combat.c[0].tiers);
    int generation=cp_stage_cousin_generation(w,index+1);
    if(generation>0&&w->parts.tiers_on)cp_stage_genome_tiers(w->ancestry.forms[generation-1].form.body,w->combat.c[1].tiers);
    path_clear(w);
    CpBot b;
    int kind=w->setup.wild[index].bot;
    if(kind<0)kind=CP_STAGE_SPECIES[e->species].temperament==CP_STAGE_TERRITORIAL?BOT_GREEDY:BOT_COUNTER;
    bot_init(&b,kind,w->setup.seed+1);
    bot_temper(&b,CP_STAGE_SPECIES[e->species].temperament);
    if(cp_stage_raider_nest(w,(int)(e-w->wild))>=0)b.sidestep_first=1;
    bot_store(&w->bot,&b);
    if(w->ledger.enabled&&w->order.verb==CP_STAGE_ATTACK)cp_stage_lineage_award(w,CP_DEED_FIGHTS,1,index+1);
    w->active=index;
    w->started++;
    w->outcome=0;
    if(w->pack.used){
        const int started=w->order.verb==CP_STAGE_ATTACK&&w->order.target==index+1;   /* the player's own attack, not a wild one's */
        w->pack.exempt_all=started&&enemy_bonded;
        w->pack.exempt_species=started?e->species:-1;
        w->pack.foe=0;w->pack.left_mask=0;
        memset(w->pack.threat,0,sizeof w->pack.threat);
        pack_recruit(w);
    }
    if(w->setup.multi){   /* CR-1: the roster; the first foe is slot 0 in combat slot 1 */
        CpStageFight *f;
        cp_stage_fight_reset(w);
        f=&w->fight;
        f->used=1;f->foe[0]=index;f->mode[0]=CP_FOE_FIGHTING;f->fci[0]=1;
        f->leader=index;f->group=cp_stage_group(w,index);
        if(f->group)for(int i=0;i<w->setup.n&&i<32;i++)if(!creature_is_dead(&w->wild[i])&&w->wild[i].hp>0&&cp_stage_group(w,i)==f->group)f->group_n++;
        memset(w->pack.threat,0,sizeof w->pack.threat);w->pack.foe=0;
        w->combat.tok_on=1;
        foe_recruit(w);
    }
}
/* Ground gradient (rise/run) over a 0.5 m stencil, the one the ceiling is measured with. */
static void ground_grad(const CpStageWorld *w,float x,float z,float *gx,float *gz,float h){
    if(w->setup.terrain==CP_STAGE_FIELD&&field_ok(w->field)&&!w->secrets.cave_on){
        /* The finite world positions and field are already validated: avoid four repeated dispatches. */
        *gx=(field_ground(w->field,x+h,z)-field_ground(w->field,x-h,z))/(2*h);
        *gz=(field_ground(w->field,x,z+h)-field_ground(w->field,x,z-h))/(2*h);
    }
    else{
        *gx=(cp_stage_ground(w,x+h,z)-cp_stage_ground(w,x-h,z))/(2*h);
        *gz=(cp_stage_ground(w,x,z+h)-cp_stage_ground(w,x,z-h))/(2*h);
    }
}
/* Each body obeys its own grip ceiling; an already steep spawn may escape downhill. */
static int steep_up(const CpStageWorld *w,const CpStageCreature *c,float x,float z,float nx,float nz){
    float gx,gz;
    ground_grad(w,nx,nz,&gx,&gz,.25f);
    if(length(gx,gz)<=cp_stage_grip_grade(&c->profile,c->legs))return 0;
    ground_grad(w,x,z,&gx,&gz,.25f);   /* already on such ground (spawned, slid onto it): only downhill is allowed, the slide takes it from there */
    return length(gx,gz)<=cp_stage_grip_grade(&c->profile,c->legs)||cp_stage_ground(w,nx,nz)>=cp_stage_ground(w,x,z);
}
/* Speed by body size (A39 / D-26): a body walks at a fixed Froude number, v = sqrt(Fr g h), with h its hip height.
 * The C profile carries no leg length, so h = CP_STAGE_HIP_PER_RADIUS * body radius; the factor is the h / r of the
 * seven zoo bodies, measured on their rigs (hip 0.306 m at r 0.6 ... 2.250 at r 3.99; hero 1.69 at r 3.0), starting value.
 * Walk Fr 0.24 puts the hero (h 1.68 m) at 2.0 m/s, the owner's cruise speed. Run Fr is motion.sprint_k (2.2 since A54, starting value
 * checked by the owner's play: 1.5 felt slow; a gallop with a long flight phase; Alexander & Jayes 1983 put the walk-run change near Fr 0.5).
 * Mass still slows acceleration and turning through steer.c (A29). Plain float maths (sqrtf is exactly rounded), so it is
 * reproducible like the rest of the stage. */
#define CP_STAGE_FLEE_LEASH 40.f   /* m from home: a timid creature stops fleeing beyond it */
#define CP_STAGE_HIP_PER_RADIUS .56f
#define CP_STAGE_FR_WALK .24f   /* default of motion.walk_fr */
#define CP_STAGE_WILD_RUN_FR 1.5f /* wild chase / flee Froude number, fixed (A54): the player's run Fr (motion.sprint_k) went 1.5 -> 2.2, but prey and hunters keep
                                   * their speeds, or a timid creature would flee faster than the player can walk up to it (the befriend task could not finish) */
static float gait_speed(const CpCombatProfile *p,float fr){
    return sqrtf(fr*9.81f*CP_STAGE_HIP_PER_RADIUS*cp_combat_body_radius(p));
}
const CpStageMotion CP_STAGE_MOTION={
    CP_STAGE_GAME_K,2.2f,.6f,7.f*CP_STAGE_GAME_K,7.f*CP_STAGE_GAME_K,.45f,.9f,.6f,4.5f,11.8f*CP_STAGE_GAME_K,.3f,1.2f,7.f,.4f,
    1.4f,.35f,.03f,.25f,3.2f,1.5f,.8f,.55f,1.35f,1.4f,1.1f,8.f,.15f,
    CP_STAGE_FR_WALK
};
/* Run intent is latched until release or exhaustion. A held/repeated request cannot bypass the threshold. */
void cp_stage_set_run(CpStageWorld *w,int on){
    if(!w)return;
    if(!on){if(w->running==CP_GAIT_SPRINT)w->running=CP_GAIT_RUN;}
    else if(w->running!=CP_GAIT_SPRINT&&w->run_stamina>=150&&!w->respawn_ticks&&!w->parts.lost&&w->active<0&&!w->falling)w->running=CP_GAIT_SPRINT;
    w->hash=cp_stage_hash(w);
}
/* Walk (Alt, held): the gait byte becomes WALK unless a sprint is on (sprint wins over walk). Called every tick after set_run, so a released
 * sprint falls back to walk while Alt is still down. */
void cp_stage_set_walk(CpStageWorld *w,int on){
    if(!w)return;
    if(!on){if(w->running==CP_GAIT_WALK)w->running=CP_GAIT_RUN;}
    else if(w->running==CP_GAIT_RUN)w->running=CP_GAIT_WALK;
    w->hash=cp_stage_hash(w);
}
static int32_t ground_mm(const CpStageWorld *w,float x,float z);
float cp_stage_jump_height(const CpStageWorld *w){
    float apex=.8f*CP_STAGE_HIP_PER_RADIUS*cp_combat_body_radius(&w->player.profile);
    if(apex>1.2f)apex=1.2f;
    if(apex<.2f)apex=.2f;
    const float cap=.5f*cp_stage_safe_drop(w);
    if(apex>cap)apex=cap;
    return apex;
}
int cp_stage_jump(CpStageWorld *w){
    if(!w)return -1;
    CpStageCreature *c=&w->player;
    const int v=w->order.verb;
    if(w->falling||w->active>=0||w->respawn_ticks||w->parts.lost||w->outcome||w->jump_cd>0||c->sliding)return CP_STAGE_ERR_BUSY;
    if(v!=CP_STAGE_CONTINUE&&v!=CP_STAGE_WAIT&&v!=CP_STAGE_GO&&v!=CP_STAGE_HEADING&&v!=CP_STAGE_GO_NEST&&v!=CP_STAGE_FLEE)return CP_STAGE_ERR_BUSY;
    if(cp_stage_water_depth(w,c->x,c->z)>.3f)return CP_STAGE_ERR_BUSY;
    const float need=c->profile.stamina*.1f,cost=c->profile.stamina*CP_JUMP_STAMINA_PCT*.01f;
    if(c->stamina<need||c->stamina<cost)return CP_STAGE_ERR_NO_STAMINA;
    c->stamina-=cost;
    const float apex=cp_stage_jump_height(w);
    w->falling=1;w->jumping=1;
    w->fall_y_mm=w->fall_start_mm=ground_mm(w,c->x,c->z);
    w->fall_v_mm_s=(int32_t)lroundf(sqrtf(2*9.81f*apex)*1000);
    w->fall_dx_mm=(int32_t)lroundf(c->fx*c->speed*100);
    w->fall_dz_mm=(int32_t)lroundf(c->fz*c->speed*100);
    w->hash=cp_stage_hash(w);
    return 0;
}
static int32_t ground_mm(const CpStageWorld *w,float x,float z){return (int32_t)lroundf(cp_stage_ground(w,x,z)*1000);}
/* Depth of the water over the ground as it is drawn: cp_stage_water_depth goes by whole cells, and on a bank between a dry cell and a deep one the
 * ground is already metres under the surface (soak 4: a body slid 5 m down inside a "dry" cell). FIELD only; 0 with no wet cell beside the point. */
static float wade_depth(const CpStageWorld *w,float x,float z){
    const CpStageField *f=w->field;
    if(w->setup.terrain!=CP_STAGE_FIELD||!field_ok(f)||!f->water_level)return 0;
    float level=0;int wet=0;
    for(int k=0;k<4;k++){
        const float px=x+(k&1?.5f:-.5f)*f->cell,pz=z+(k&2?.5f:-.5f)*f->cell;
        const int i=clampi(floor_int(clamp((px+f->half)/f->cell,-1,(float)f->n)),0,f->n-1),j=clampi(floor_int(clamp((pz+f->half)/f->cell,-1,(float)f->n)),0,f->n-1);
        const size_t c=(size_t)j*f->n+i;
        if(f->height[c]>0&&f->water_level[c]-f->height[c]>.7f&&(!wet||f->water_level[c]>level)){level=f->water_level[c];wet=1;}
    }
    if(!wet)return 0;
    const float d=level-cp_stage_ground(w,x,z);
    return d>0?d:0;
}
/* Slope-free collision sweep for direct movement and airborne drift. Water, bounds and obstacles still block. */
static int fall_clear(const CpStageWorld *w,float x,float z,float nx,float nz,float r){
    if(ab(nx)>cp_stage_bound(w)||ab(nz)>cp_stage_bound(w))return 0;
    float dx=nx-x,dz=nz-z,d2=dx*dx+dz*dz;
    int steps=(int)(sqrtf(d2)/.25f)+1;
    for(int k=1;k<=steps;k++){
        float t=(float)k/steps,px=x+dx*t,pz=z+dz*t;
        if(w->setup.terrain==CP_STAGE_FIELD?cp_stage_water_depth(w,px,pz)>.7f:cp_stage_ground(w,px,pz)<-.7f)return 0;
    }
    for(int i=0;i<w->setup.n_obstacles;i++){
        const CpStageObstacle *o=&w->setup.obstacles[i];
        float t=d2>0?clamp(((o->x-x)*dx+(o->z-z)*dz)/d2,0,1):0;
        if(length(x+dx*t-o->x,z+dz*t-o->z)<o->r+r)return 0;
    }
    if(trunk_in_way(w,x,z,dx,dz,r,1)>=0)return 0;
    const float deep=wade_depth(w,nx,nz);
    if(deep>.7f&&deep>wade_depth(w,x,z)+.001f)return 0;   /* no deeper; out of it is always open */
    return 1;
}
/* One tick of a fall or a slide. What stops it stops it where it is met: a slide whose whole step does not fit takes half of it, a quarter, and so on down to millimetres (soak 4: a
 * step longer than what was left to the foot of the slope was refused every tick, and the slide never ended). Returns 0 when it cannot move. */
static int fall_move(const CpStageWorld *w,CpStageCreature *c,float dx,float dz,float r){
    for(int k=0;k<8;k++,dx*=.5f,dz*=.5f){
        if(!fall_clear(w,c->x,c->z,c->x+dx,c->z+dz,r))continue;
        c->x+=dx;c->z+=dz;return 1;
    }
    return 0;
}
/* A slide needs somewhere to go. On ground too steep to stand on, whose fall line runs into something that stops the body (deep water, a trunk, a rock, the
 * foot of a groove) within CP_BANK_DROP metres of height, the body is at rest against it: it stands, and may walk off in any direction. Without this the
 * slide never ended there and no input was read again (soak 4: the pond held the player for good). A function of the place alone: a save made in such
 * a spot is free on its first tick. */
#define CP_BANK_DROP 3.f   /* starting value: the pond's bank is 1 to 2 m from the water line to the rim; checked by trap_sweep.gd */
static int bank_hold(const CpStageWorld *w,float x,float z,float r,float limit){
    if(w->setup.terrain!=CP_STAGE_FIELD)return 0;
    const float top=cp_stage_ground(w,x,z);
    float h=top;
    for(int k=0;k<48;k++){
        float gx,gz;ground_grad(w,x,z,&gx,&gz,.25f);
        const float g=length(gx,gz);
        if(g<=limit+.0001f)return 0;             /* it can come to a stop by itself */
        const float nx=x-gx/g*.25f,nz=z-gz/g*.25f;
        if(!fall_clear(w,x,z,nx,nz,r)||!fall_clear(w,x,z,x-gx/g*.01f,z-gz/g*.01f,r))return 1;   /* the short one: water goes by cells, and a long step can cut the corner of one */
        const float nh=cp_stage_ground(w,nx,nz);
        if(nh>=h-.001f)return 1;
        if(top-nh>CP_BANK_DROP)return 0;
        x=nx;z=nz;h=nh;
    }
    return 0;
}
/* Where a route starts for a player at rest on a bank: the rim above, straight up the slope (walk() goes there first). 1 when it moved the point. */
static int bank_rim(const CpStageWorld *w,float *x,float *z){
    CpSteerBody b;cp_steer_creature(&w->motion,&w->player,&b);
    float gx,gz;ground_grad(w,*x,*z,&gx,&gz,.25f);
    if(length(gx,gz)<=b.slide+.0001f||!bank_hold(w,*x,*z,b.r,b.slide))return 0;
    float px=*x,pz=*z;
    for(int k=0;k<48;k++){
        const float g=length(gx,gz);
        if(g<=b.climb){*x=px;*z=pz;return 1;}
        px+=gx/g*.25f;pz+=gz/g*.25f;
        ground_grad(w,px,pz,&gx,&gz,.25f);
    }
    return 0;
}
static void fall_tick(CpStageWorld *w){
    CpStageCreature *c=&w->player;
    float gx,gz;ground_grad(w,c->x,c->z,&gx,&gz,.25f);
    CpSteerBody b;cp_steer_creature(&w->motion,c,&b);
    float limit=w->order.verb==CP_STAGE_HEADING?b.climb:b.slide,g=length(gx,gz);   /* steered by hand: the climb limit (raised by adaptations, steer.c); otherwise the planner's grip */
    c->sliding=g>limit+.0001f&&!bank_hold(w,c->x,c->z,b.r,limit);
    if(c->sliding){
        float v=clamp(.4f+w->motion.slide_k*(g-limit),.4f,5);
        w->fall_dx_mm=(int32_t)lroundf(-gx/g*v*100);
        w->fall_dz_mm=(int32_t)lroundf(-gz/g*v*100);
    }
    float ox=c->x,oz=c->z;
    if(!fall_move(w,c,w->fall_dx_mm*.001f,w->fall_dz_mm*.001f,b.r))w->fall_dx_mm=w->fall_dz_mm=0;
    c->speed=length(c->x-ox,c->z-oz)*10;
    /* Trapezoidal (exact for constant g) at 10 Hz; integer mm and mm/s, g = 9.81 m/s². */
    int32_t prev_y=w->fall_y_mm,prev_v=w->fall_v_mm_s;
    w->fall_v_mm_s-=981;
    w->fall_y_mm+=(prev_v+w->fall_v_mm_s)/20; /* trapezoid: exact for constant g */
    int32_t floor=ground_mm(w,c->x,c->z);
    ground_grad(w,c->x,c->z,&gx,&gz,.25f);
    if(w->fall_y_mm<=floor){
        w->fall_y_mm=floor;
        if(floor>w->fall_start_mm)w->fall_start_mm=floor;
        /* fall_start_mm is the height of the last ground contact (the takeoff, or the last steep slope touched while sliding), so
         * start - floor is the vertical air of this fall since it last touched the ground. */
        if(length(gx,gz)>limit+.0001f&&!bank_hold(w,c->x,c->z,b.r,limit)){
            w->fall_start_mm=floor;
            /* Contact friction bounds slide energy to the measured vertical descent. */
            int32_t contact_v=(prev_y-floor)*10;if(contact_v<0)contact_v=0;
            if(contact_v>5000)contact_v=5000;
            if(w->fall_v_mm_s < -contact_v)w->fall_v_mm_s=-contact_v;
        }   /* touched a slope it cannot hold: a slide, the air count restarts here */
        else{
            int drop=w->fall_start_mm-floor;if(drop<0)drop=0;
            const int32_t air=drop;
            /* D8: damage comes from the vertical impact speed as an equivalent drop v^2/2g (integer mm), so a glide or
             * flare that slows the descent lowers it; a plain free fall gives the geometric drop back. */
            int64_t pv=prev_v<0?-(int64_t)prev_v:0,fy=prev_y>floor?prev_y-floor:0;
            int eq=(int)((pv*pv+2*9810*fy)/(2*9810)); /* speed at the instant of contact, not after the overshoot */
            if(w->fall_v_mm_s>=0)eq=0;
            /* A31: 10 HP per metre beyond the safe drop (0.01 HP per mm), at most CP_FALL_CAP_PERMILLE of max HP unless it was a
             * real free fall: the air between the last ground contact and this landing exceeds CP_FALL_FREE_X times the safe drop.
             * A long slide down a steep slope keeps touching ground, so it is never a free fall. */
            const int32_t safe_mm=(int32_t)lroundf(cp_stage_safe_drop(w)*1000);
            float damage=(float)(eq-safe_mm)*.01f;
            if(damage<0)damage=0;
            if(air<=CP_FALL_FREE_X*safe_mm){float cap=c->profile.hp*(CP_FALL_CAP_PERMILLE*.001f);if(damage>cap)damage=cap;}
            if(w->debug_flags&CP_STAGE_FLAG_GOD)damage=0;
            ev_push(w,CP_STAGE_EV_FELL,0,0,(drop+5)/10,damage,c->x,c->z);
            c->hp=clamp(c->hp-damage,0,c->profile.hp);
            w->falling=0;w->fall_y_mm=w->fall_v_mm_s=w->fall_start_mm=0;
            const float carry=(w->jumping&&damage<=0&&!c->sliding)?length((float)w->fall_dx_mm,(float)w->fall_dz_mm)*.01f:0;
            w->fall_dx_mm=w->fall_dz_mm=0;c->sliding=0;c->speed=carry;   /* a jump keeps its run-up speed so a running jump does not stutter on landing */
            if(w->jumping)w->jump_cd=CP_JUMP_COOLDOWN_TICKS;
            w->jumping=0;
            if(c->hp<=0){
                w->running=CP_GAIT_RUN;w->outcome=CP_STAGE_DEATH;w->order=(CpStageInput){0};path_clear(w);
                cp_stage_parts_death(w);
                ev_push(w,CP_STAGE_EV_DEATH,0,0,-1,0,c->x,c->z);
            }
        }
    }
}
/* Wildlife uses the same integer gravity, contact friction and A31 impact law.
 * Without a retained genome its safe drop is the existing 3 * radius fallback. */
static void wild_fall_tick(CpStageWorld *w,CpStageCreature *c,const CpSteerBody *b){
    float gx,gz;ground_grad(w,c->x,c->z,&gx,&gz,.25f);float g=length(gx,gz);
    c->sliding=g>b->slide+.0001f;
    if(c->sliding){float v=cp_steer_slide(&w->motion,b,g);c->slip_dx=(int32_t)lroundf(-gx/g*v*100);c->slip_dz=(int32_t)lroundf(-gz/g*v*100);}
    float ox=c->x,oz=c->z;
    if(!fall_move(w,c,c->slip_dx*.001f,c->slip_dz*.001f,b->r))c->slip_dx=c->slip_dz=0;
    c->speed=length(c->x-ox,c->z-oz)*10;
    int32_t py=c->slip_y,pv=c->slip_v;c->slip_v-=981;c->slip_y+=(pv+c->slip_v)/20;
    int32_t floor=ground_mm(w,c->x,c->z);ground_grad(w,c->x,c->z,&gx,&gz,.25f);
    if(c->slip_y>floor)return;
    c->slip_y=floor;
    if(length(gx,gz)>b->slide+.0001f&&!bank_hold(w,c->x,c->z,b->r,b->slide)){
        c->slip_start=floor;int32_t cv=py>floor?(py-floor)*10:0;if(cv>5000)cv=5000;if(c->slip_v < -cv)c->slip_v=-cv;return;
    }
    int drop=c->slip_start>floor?c->slip_start-floor:0;
    int64_t v=pv<0?-(int64_t)pv:0,dy=py>floor?py-floor:0;
    int eq=(int)((v*v+19620*dy)/19620),safe=(int)lroundf(3000*b->r);
    float damage=eq>safe?(eq-safe)*.01f:0;
    if(drop<=CP_FALL_FREE_X*safe&&damage>c->profile.hp*.6f)damage=c->profile.hp*.6f;
    int id=(int)(c-w->wild)+1;ev_push(w,CP_STAGE_EV_FELL,id,0,(drop+5)/10,damage,c->x,c->z);
    c->hp=clamp(c->hp-damage,0,c->profile.hp);
    c->slip_air=c->slip_y=c->slip_v=c->slip_start=c->slip_dx=c->slip_dz=c->sliding=0;c->speed=0;
    if(c->hp<=0){c->dead=1;ev_push(w,CP_STAGE_EV_DEATH,id,0,-1,0,c->x,c->z);}
}
/* Stage locomotion (CP_STAGE_VERSION 3). The decisions (yaw acceleration, turn radius from grip and size, braking into
 * corners, pivot, slope speed and slide) live in core/src/steer.c; this moves the body with them. The heading turns with
 * an angular velocity, so a new target never snaps it (docs/godot/LOCOMOTION.md, "Steering"). */
static void walk(CpStageWorld *w,CpStageCreature *c,float dx,float dz,float speed,float jog){
    const CpStageMotion *m=&w->motion;
    const float ox=c->x,oz=c->z,old=c->speed,r=cp_combat_body_radius(&c->profile);
    CpSteerBody body;
    cp_steer_creature(m,c,&body);
    int held=0;   /* at rest against water, a trunk or a rock on ground too steep to stand on: it walks off as on a slope at its limit */
    speed*=cp_stage_ground_speed(w,c->x,c->z);   /* undergrowth slows, a game trail speeds (1 unless the field is tuned; island-realism M3) */
    if(c!=&w->player){
        float gx,gz;ground_grad(w,c->x,c->z,&gx,&gz,.25f);
        if(!c->slip_air&&length(gx,gz)>body.slide+.0001f)held=bank_hold(w,c->x,c->z,r,body.slide);
        if(c->slip_air||(length(gx,gz)>body.slide+.0001f&&!held)){
            if(!c->slip_air){c->slip_air=1;c->slip_y=c->slip_start=ground_mm(w,ox,oz);c->slip_v=c->slip_dx=c->slip_dz=0;}
            wild_fall_tick(w,c,&body);return;
        }
    }

    /* A59: motion and planned segments share the profile grip grade. */

    if(c==&w->player){
        float gx,gz;ground_grad(w,c->x,c->z,&gx,&gz,.25f);
        float limit=w->order.verb==CP_STAGE_HEADING?body.climb:body.slide;
        if(length(gx,gz)>limit+.0001f)held=bank_hold(w,c->x,c->z,r,limit);
        if(length(gx,gz)>limit+.0001f&&!held){
            w->falling=1;w->running=CP_GAIT_RUN;w->fall_y_mm=w->fall_start_mm=ground_mm(w,ox,oz);
            w->fall_v_mm_s=0;w->fall_dx_mm=w->fall_dz_mm=0;
            fall_tick(w);return;
        }
    }
    if(held&&(dx!=0||dz!=0)&&!(c==&w->player&&w->order.verb==CP_STAGE_HEADING)){   /* an order walks up the bank first; its route starts on the rim */
        float gx,gz;ground_grad(w,c->x,c->z,&gx,&gz,.25f);dx=gx;dz=gz;
        if(speed<jog)speed=jog;
    }
    const float grade=cp_stage_ground(w,c->x+c->fx,c->z+c->fz)-cp_stage_ground(w,c->x,c->z);
    CpSteer st={c->fx,c->fz,c->speed,c->omega,c->pivot};
    const int direct=c==&w->player&&w->order.verb==CP_STAGE_HEADING;
    const float limit=body.climb;
    const float sf=cp_steer_slope(m,&body,(direct||held)&&grade>limit?limit:grade);
    const float v=cp_steer_tick(m,&body,&st,dx,dz,speed,jog,sf);
    c->fx=st.fx;
    c->fz=st.fz;
    c->pivot=st.pivot;
    c->omega=st.omega;
    c->grade=grade;
    const float step=v*.1f,nx=c->x+c->fx*step,nz=c->z+c->fz*step;
    if(direct){
        float gx,gz;ground_grad(w,nx,nz,&gx,&gz,.25f);
        float limit=body.climb;
        float h=cp_stage_ground(w,ox,oz),nh=cp_stage_ground(w,nx,nz);
        if(!held&&fall_clear(w,ox,oz,nx,nz,r)&&step>0&&nh<=h&&(length(gx,gz)>limit+.0001f||(h-nh>limit*step+.04f))&&!bank_hold(w,nx,nz,r,limit)){
            w->falling=1;w->running=CP_GAIT_RUN;w->fall_y_mm=w->fall_start_mm=ground_mm(w,ox,oz);w->fall_v_mm_s=0;
            w->fall_dx_mm=(int32_t)lroundf(c->fx*step*1000);w->fall_dz_mm=(int32_t)lroundf(c->fz*step*1000);
            c->x=nx;c->z=nz;c->sliding=length(gx,gz)>limit+.0001f;c->speed=step*10;return;
        }
    }
    if(held&&fall_clear(w,c->x,c->z,nx,nz,r)){
        c->x=nx;
        c->z=nz;
    }
    else if(steep_up(w,c,c->x,c->z,nx,nz)){
        /* the cell ahead is above the ceiling and higher than here: refuse it (the same predicate the slide below uses) */
    }
    else if(cp_stage_can_walk(w,c->x,c->z,nx,nz,r)){
        c->x=nx;
        c->z=nz;
    }
    else {
        const float bx=c->x,bz=c->z;
        if(!steep_up(w,c,c->x,c->z,nx,c->z)&&cp_stage_can_walk(w,c->x,c->z,nx,c->z,r))c->x=nx;
        if(!steep_up(w,c,c->x,c->z,c->x,nz)&&cp_stage_can_walk(w,c->x,c->z,c->x,nz,r))c->z=nz;
        if(c->x==bx&&c->z==bz){
            /* island-realism M3: a round trunk blocks both axis moves when met diagonally; slide round it (the move less its component into the trunk) */
            const int t=trunk_in_way(w,bx,bz,nx-bx,nz-bz,r,1);
            if(t>=0){
                const CpStageTrunk *tk=&w->field->trunks->rec[t];
                const float ux=bx-tk->x,uz=bz-tk->z,ul=length(ux,uz);
                if(ul>1e-4f){
                    const float qx=ux/ul,qz=uz/ul,mx=nx-bx,mz=nz-bz,into=mx*qx+mz*qz;
                    if(into<0){
                        float sx2=bx+mx-qx*into,sz2=bz+mz-qz*into;
                        /* Head-on, the move less its inward part is almost nothing and the body would sit on the trunk for ever: go round it. The side is
                         * a pure function of the heading and the offset (the cross product; exact zero goes left), so it holds while the trunk is ahead
                         * and needs no state in the snapshot. The slide keeps at least half the move's length. */
                        const float ml=length(mx,mz),tx=mx-qx*into,tz=mz-qz*into;
                        if(ml>1e-6f&&length(tx,tz)<.5f*ml){
                            const float side=(mx*qz-mz*qx)>=0?1.f:-1.f,px=qz*side,pz=-qx*side;   /* the tangent on the side the heading already leans to */
                            sx2=bx+px*ml*.5f;sz2=bz+pz*ml*.5f;
                        }
                        if(!steep_up(w,c,bx,bz,sx2,sz2)&&cp_stage_can_walk(w,bx,bz,sx2,sz2,r)){c->x=sx2;c->z=sz2;}
                    }
                }
            }
        }
    }
    /* A54: .01 not .02: a softer start (and the slow creep down to a shore, wanted speed x .4) must still count as pushing against a wall */
    if(c==&w->player&&step>.01f&&length(c->x-ox,c->z-oz)<step*.5f&&!w->blocked_reason){
        w->blocked_reason=block_reason(w,ox,oz,nx,nz,r);
        w->blocked_x=nx;
        w->blocked_z=nz;
    }
    else if(c==&w->player&&speed>.5f&&sf<=0&&!w->blocked_reason){
        /* too steep to climb: report it like a wall so the order replans, and gives up after four tries */
        w->blocked_reason=CP_STAGE_BLOCK_CLIFF;
        w->blocked_x=nx;
        w->blocked_z=nz;
    }
    c->speed=length(c->x-ox,c->z-oz)*10;
    c->acceleration=(c->speed-old)*10;
    c->turn_rate=c->omega;
    /* ground steeper than the body can hold: it slides down the fall line (deterministic; the walk above has already stopped) */
    float gx,gz;
    ground_grad(w,c->x,c->z,&gx,&gz,.5f);
    const float g=length(gx,gz),vs=cp_steer_slide(m,&body,g);
    c->sliding=0;
    if(vs>0&&g>.00001f&&!bank_hold(w,c->x,c->z,r,body.slide)){
        const float sx=c->x-gx/g*vs*.1f,sz=c->z-gz/g*vs*.1f;
        if(cp_stage_can_walk(w,c->x,c->z,sx,sz,r)){
            c->x=sx;
            c->z=sz;
            c->sliding=1;
        }
    }
}
/* the one death predicate: the flag set at fight resolution, or no hp left */
static int creature_is_dead(const CpStageCreature *e){
    return e->dead||e->hp<=0;
}
static int has_threat(const CpStageWorld *w){
    for(int i=0;i<w->setup.n;i++)if(!w->wild[i].dead&&!cp_stage_creature_hidden(w,i)&&dist(&w->player,&w->wild[i])<30)return 1;
    return 0;
}
/* A sibling at the nest can be recalled by a player at the nest, however the two stand inside the nest circle (A136) */
static int family_at_nest(const CpStageWorld *w,int i){
    if(!cp_stage_family(w,i))return 0;
    return length(w->player.x-w->setup.nest_x,w->player.z-w->setup.nest_z)<=CP_STAGE_NEST_RADIUS&&length(w->wild[i].x-w->setup.nest_x,w->wild[i].z-w->setup.nest_z)<=CP_STAGE_NEST_RADIUS;
}
/* CR-1: the lock moves to another foe of the roster. target 0 = the next foe by wild index, else that wild id. */
static int lock_order(CpStageWorld *w,int target){
    if(!w->fight.used||w->active<0)return -2;
    int pick=-1;
    if(target>0){const int k=cp_stage_foe_slot(w,target-1);if(k<0||w->fight.mode[k]!=CP_FOE_FIGHTING)return -2;pick=k;}
    else{
        int best=-1,wrap=-1;
        for(int k=1;k<CP_FIGHT_FOES;k++){
            if(w->fight.foe[k]<0||w->fight.mode[k]!=CP_FOE_FIGHTING||!w->combat.c[w->fight.fci[k]].alive)continue;
            const int i=w->fight.foe[k];
            if(i>w->active&&(best<0||i<w->fight.foe[best]))best=k;
            if(wrap<0||i<w->fight.foe[wrap])wrap=k;
        }
        pick=best>=0?best:wrap;
    }
    if(pick<0)return -2;
    if(pick>0)foe_promote(w,pick);
    return 0;
}
/* soft retarget: the foe, other than the locked one, whose centre is within 30 degrees of the heading and inside the strike band (a surface gap of 3 m) */
static void soft_retarget(CpStageWorld *w,int hx,int hz){
    const float l=length((float)hx,(float)hz);
    if(l<1.f)return;
    const CpCombatCreature *p=&w->combat.c[0];
    int pick=-1;float bc=.866f;   /* cos 30 degrees */
    for(int k=1;k<CP_FIGHT_FOES;k++){
        if(w->fight.foe[k]<0||w->fight.mode[k]!=CP_FOE_FIGHTING)continue;
        const CpCombatCreature *c=&w->combat.c[w->fight.fci[k]];
        if(!c->alive)continue;
        const float dx=c->x-p->x,dz=c->y-p->y,d=length(dx,dz);
        if(d<1e-4f||d-cp_combat_body_radius(&p->prof)-cp_combat_body_radius(&c->prof)>3.f)continue;
        const float cs=(dx*(float)hx+dz*(float)hz)/(d*l);
        if(cs>bc){bc=cs;pick=k;}
    }
    if(pick>0)foe_promote(w,pick);
}
/* A232 pointer mode: what an accepted order does to the kept target. A bite order sets it (the repeat flag is bit 3 of `dir`, the heavy hold level bits 0..2); a move or a wait keeps it
 * (the biting is suspended while a move order stands, see fight()); a flee, or any other order outside a fight, drops it. */
static void pointer_order(CpStageWorld *w,const CpStageInput *a){
    CpStagePointer *p=&w->pt;
    if(a->verb==CP_STAGE_ATTACK&&a->move==CB_BITE){
        p->repeat=(a->dir&8)!=0;
        p->target=p->repeat?a->target:0;
        const int was_charging=(p->heavy&CP_PT_CHARGING)!=0,charging=(a->dir&CP_PT_CHARGING)!=0;   /* pointer-4: dir bit 4 = the player holds for a heavy bite; the auto-bite pauses until the release order (bit 4 clear) */
        int lvl=a->dir&7;
        if(lvl>CB_PT_HEAVY_MAX)lvl=CB_PT_HEAVY_MAX;
        p->heavy=lvl|(charging?CP_PT_CHARGING:0);
        if(was_charging&&!charging)p->bite_cd=0;   /* the release bites at once if the target is in reach */
    }
    else if(w->active>=0&&(a->verb==CP_STAGE_GO||a->verb==CP_STAGE_GO_NEST||a->verb==CP_STAGE_HEADING||a->verb==CP_STAGE_WAIT)){if(a->verb!=CP_STAGE_WAIT)p->heavy&=7;return;}   /* a move order clears the charging flag */
    else if(a->verb==CP_STAGE_FLEE||w->active<0){p->repeat=p->target=p->heavy=p->moving=p->bite_cd=0;}
}
/* A232 verb 25, the dash of the pointer fight: (hx,hz) = the world heading as CP_STAGE_HEADING, dir = the charge level 0..CB_PT_HEAVY_MAX. Instant, like LOCK: the dash starts in the combat world now and
 * the next step moves it; the standing order and the kept target are untouched, so the heading or the auto-bite carries on when it ends. Needs setup.pointer and a running fight
 * (CP_STAGE_ERR_DASH_RESERVED otherwise), a charge (CP_STAGE_ERR_ON_COOLDOWN), no stun or stagger (CP_STAGE_ERR_STAGGERED), no dash running (CP_STAGE_ERR_BUSY);
 * a refusal changes nothing. A bite is cancelled by the dash in any of its phases (AL-23; until then only in its recovery). */
static int dash_order(CpStageWorld *w,const CpStageInput *a){
    if(!w->setup.pointer||w->active<0)return CP_STAGE_ERR_DASH_RESERVED;
    if((a->hx==0&&a->hz==0)||a->dir<0||a->dir>CB_PT_HEAVY_MAX)return -1;
    CpStagePointer *p=&w->pt;
    const CpCombatCreature *c=&w->combat.c[0];
    if(c->stun_t>0||(c->move==CB_MOVE_NONE&&c->phase==CB_PH_RECOVERY))return CP_STAGE_ERR_STAGGERED;
    if(cp_combat_pt_dashing(c))return CP_STAGE_ERR_BUSY;
    if(p->dash_charges<=0)return CP_STAGE_ERR_ON_COOLDOWN;
    const int rc=cp_combat_pt_dash(&w->combat,0,a->hx,a->hz,a->dir);
    if(rc==CB_PT_DASH_HELPLESS)return CP_STAGE_ERR_STAGGERED;
    if(rc==CB_PT_DASH_BUSY)return CP_STAGE_ERR_BUSY;
    if(rc)return rc==CB_PT_DASH_OFF?CP_STAGE_ERR_DASH_RESERVED:-1;
    p->heavy&=7;   /* a dash clears the charging flag */
    if(p->dash_charges==CP_PT_DASH_CHARGES)p->dash_refill=CP_PT_DASH_REFILL;   /* the refill clock runs from the first spent charge; a second dash does not restart it */
    p->dash_charges--;
    p->dash_invuln=CB_PT_DASH_INVULN;
    p->dash_state=1;
    return 0;
}
static void send_home(CpStageWorld *w,int i){
    ev_push(w,CP_STAGE_EV_FRIEND_LEFT,i+1,-1,CP_PACK_LEFT_DISBAND,w->wild[i].hp,w->wild[i].x,w->wild[i].z);
    cp_stage_pack_remove(w,i);w->wild[i].returning=1;
}
static int join_pack(CpStageWorld *w,int i){
    const int slot=cp_stage_pack_add(w,i);
    if(slot<0)return -1;
    w->wild[i].returning=0;
    ev_push(w,CP_STAGE_EV_FRIEND_JOINED,i+1,-1,slot,0,w->wild[i].x,w->wild[i].z);
    return slot;
}
/* A263.3: the first friend of the lineage joins in the tick it is made, without a key; with a full pack the sibling farthest from the player goes home by itself (the lowest index
 * on a tie). Later friends wait for room and U. */
void cp_stage_first_friend(CpStageWorld *w,int i){
    if(cp_stage_pack_count(w)>=CP_PACK_MAX){
        int far=-1;
        for(int k=0;k<w->setup.n&&k<32;k++)if(cp_stage_family(w,k)&&cp_stage_pack_slot(w,k)>=0&&(far<0||dist(&w->player,&w->wild[k])>dist(&w->player,&w->wild[far])))far=k;
        if(far>=0)send_home(w,far);
    }
    join_pack(w,i);
}
static int order_apply(CpStageWorld *w,const CpStageInput *a){
    if(!w||!a||!isfinite(a->x)||!isfinite(a->z)||a->verb<0||a->verb>CP_STAGE_DASH||a->sprint<0||a->sprint>1)return -1;
    if(w->parts.lost)return CP_STAGE_ERR_BUSY;
    if(a->verb==CP_STAGE_CONTINUE)return 0;
    if(a->verb==CP_STAGE_NOTE)return cp_stage_song_input(w,a);   /* instant, like QUEST: it never replaces the order */
    if(a->verb==CP_STAGE_LOCK)return lock_order(w,a->target);
    if(w->falling&&a->verb!=CP_STAGE_HEADING&&a->verb!=CP_STAGE_WAIT)return CP_STAGE_ERR_BUSY;
    if(a->verb==CP_STAGE_DASH)return dash_order(w,a);   /* A232: instant, never replaces the standing order or the kept target */
    {int handled=0;int rc=cp_stage_grazer_order(w,a,&handled);if(handled)return rc;}
    if(a->verb==CP_STAGE_EAT&&a->target>=3000)return cp_stage_stone_eat(w,a->target);
    if(a->verb==CP_STAGE_RECRUIT){
        if(w->active>=0||w->respawn_ticks>0)return CP_STAGE_ERR_IN_FIGHT;
        int i=a->target-1;
        if(i<0||i>=w->setup.n||creature_is_dead(&w->wild[i])||cp_stage_creature_hidden(w,i)||(cp_stage_pack_slot(w,i)<0&&dist(&w->player,&w->wild[i])>15.f&&!family_at_nest(w,i)))return -2;
        int slot=cp_stage_pack_slot(w,i);
        if(!w->social.c[i].bonded){
            /* own species (A136/A174): kin of the nest family joins on U alone, no song and no befriend; the pack must have room first */
            if(!cp_stage_family(w,i))return CP_STAGE_ERR_REFUSES;
            if(cp_stage_pack_count(w)>=CP_PACK_MAX)return CP_STAGE_ERR_PACK_FULL;
            w->social.c[i].bonded=w->social.c[i].ever_bonded=w->social.c[i].met=1;
            w->social.c[i].trust=CP_SOC_BOND_TRUST;
        }
        if(slot>=0){
            send_home(w,i);
        }else if(join_pack(w,i)<0)return CP_STAGE_ERR_PACK_FULL;
        return 0;
    }
    if(a->verb==CP_STAGE_QUEST)return cp_stage_quest_award(w,a->target,a->move);
    if(a->verb==CP_STAGE_DIG){w->parts.inspect_id=w->parts.inspect_ticks=0;return cp_stage_dig_order(w,a);}
    if(a->verb>=CP_STAGE_INSPECT){int src=0;if(cp_stage_secrets_order(w,a,&src))return src;return cp_stage_parts_order(w,a);}
    w->parts.inspect_id=w->parts.inspect_ticks=0;
    if(a->verb==CP_STAGE_LOADOUT){
        if(a->target<1||a->target>CB_LOADOUT_SLOTS)return CP_STAGE_ERR_BAD_SLOT;
        if(a->move!=CB_MOVE_NONE&&(a->move<0||a->move>=CB_MOVE_COUNT||(CP_COMBAT_MOVES[a->move].flags&CB_F_SELF)))return CP_STAGE_ERR_UNKNOWN_MOVE;
        if(w->active>=0)return CP_STAGE_ERR_IN_FIGHT;
        if(length(w->player.x-w->setup.nest_x,w->player.z-w->setup.nest_z)>CP_STAGE_NEST_RADIUS)return CP_STAGE_ERR_NOT_AT_NEST;
        CpCombatLoadout next=w->loadout;
        next.known=cp_stage_known_moves(w);
        if(next.known&(1u<<CB_SPINE_VOLLEY)){
            if(next.sig_slot<0&&next.slot[3]>=0&&CP_COMBAT_MOVES[next.slot[3]].role!=CB_ROLE_SIGNATURE)next.slot[3]=CB_MOVE_NONE;
            next.sig_slot=3;
        }
        const int rc=cp_combat_loadout_set(&next,a->target-1,a->move);
        if(rc)return rc;
        w->loadout=next;
        w->hash=cp_stage_hash(w);
        return 0;
    }
    if(a->verb>=CP_STAGE_BEFRIEND){
        const int rc=cp_stage_social_order_check(w,a);
        if(rc)return rc;
        path_clear(w);
        w->order=*a;
        w->social.used=1;
        return 0;
    }
    if(a->verb==CP_STAGE_GO&&(!isfinite(a->x)||!isfinite(a->z)||ab(a->x)>cp_stage_bound(w)||ab(a->z)>cp_stage_bound(w)))return -1;
    if(a->verb==CP_STAGE_ATTACK&&a->target>=CP_NEST_ID){   /* FL2: a bite on a nest (stage_nest.c): walks to it, bites when in reach */
        int rc=cp_stage_nest_order(w,a);
        if(rc)return rc;
        if(!cp_combat_part_level(&w->player.profile,CP_COMBAT_MOVES[a->move].part))return -3;
        if(cp_combat_loadout_slot_of(&w->loadout,a->move)<0)return CP_STAGE_ERR_NOT_EQUIPPED;
        if(w->recipes.cd[a->move])return CP_STAGE_ERR_ON_COOLDOWN;
        if(w->player.stamina<cp_combat_move_stamina(&w->player.profile,a->move))return CP_STAGE_ERR_NO_STAMINA;
        path_clear(w);
        w->order=*a;
        return 0;
    }
    if((a->verb==CP_STAGE_APPROACH||a->verb==CP_STAGE_ATTACK)&&(a->target<1||a->target>w->setup.n||creature_is_dead(&w->wild[a->target-1])||cp_stage_creature_hidden(w,a->target-1)))return -2;
    if(a->verb==CP_STAGE_ATTACK&&(a->move<0||a->move>=CB_MOVE_COUNT||(CP_COMBAT_MOVES[a->move].flags&CB_F_SELF)||!cp_combat_part_level(&w->player.profile,CP_COMBAT_MOVES[a->move].part)))return -3;
    if(a->verb==CP_STAGE_ATTACK&&CP_COMBAT_MOVES[a->move].meter_cost){
        if(!cp_stage_recipe_ready(w))return CP_STAGE_ERR_NOT_KNOWN;
        if(w->recipes.calcium<CP_COMBAT_MOVES[a->move].meter_cost)return CB_ERR_NO_METER;
    }
    if(a->verb==CP_STAGE_ATTACK&&cp_combat_loadout_slot_of(&w->loadout,a->move)<0)return CP_STAGE_ERR_NOT_EQUIPPED;
    if(a->verb==CP_STAGE_ATTACK&&(w->recipes.cd[a->move]||(w->active>=0&&w->combat.c[0].cd[a->move])))return CP_STAGE_ERR_ON_COOLDOWN;
    if(a->verb==CP_STAGE_DODGE&&(a->dir<0||a->dir>7))return -1;
    if(a->verb==CP_STAGE_HEADING&&a->hx==0&&a->hz==0)return -1;
    CpStageInput lk_;
    if(w->fight.used&&w->active>=0&&(a->verb==CP_STAGE_ATTACK||a->verb==CP_STAGE_APPROACH)){   /* CR-1: an order on another foe of the fight moves the lock there; an attack held towards a foe in the strike band does too (soft retarget) */
        if(a->target!=w->active+1){const int fk=cp_stage_foe_slot(w,a->target-1);if(fk>0&&w->fight.mode[fk]==CP_FOE_FIGHTING)foe_promote(w,fk);}
        else if(a->verb==CP_STAGE_ATTACK&&(a->hx||a->hz))soft_retarget(w,a->hx,a->hz);
        if(a->target==w->active+1||cp_stage_foe_slot(w,a->target-1)>=0){lk_=*a;lk_.target=w->active+1;lk_.hx=lk_.hz=0;a=&lk_;}   /* the lock may have moved: the order follows it */
    }
    if(w->active>=0&&a->verb==CP_STAGE_APPROACH&&a->target!=w->active+1)return CP_STAGE_ERR_IN_FIGHT; /* same as befriend/observe/gift */
    if(w->active>=0&&a->verb==CP_STAGE_ATTACK&&a->target!=w->active+1)return -2;
    if(w->setup.terrain==CP_STAGE_FIELD&&w->active<0&&(a->verb==CP_STAGE_GO||a->verb==CP_STAGE_GO_NEST)){
        /* the same GO again while its path runs keeps the path (clients may repeat the order every frame) */
        if(w->n_path>0&&w->order.verb==a->verb&&(a->verb==CP_STAGE_GO_NEST||(w->order.x==a->x&&w->order.z==a->z)))return 0;
        const float tx=a->verb==CP_STAGE_GO?a->x:w->setup.nest_x,tz=a->verb==CP_STAGE_GO?a->z:w->setup.nest_z;
        if(plan_path(w,tx,tz))return -4;
        w->replans=0;
    }
    else path_clear(w);
    if(w->setup.pointer)pointer_order(w,a);
    w->order=*a;
    return 0;
}
static int reject(CpStageWorld *w,const CpStageInput *a,int rc){
    w->last_error=rc;
    ev_push(w,CP_STAGE_EV_ORDER_REJECTED,0,a?a->target:0,a?a->move:-1,(float)rc,a?a->x:0,a?a->z:0);
    return rc;
}
int cp_stage_order(CpStageWorld *w,const CpStageInput *a){
    const int rc=order_apply(w,a);
    if(!w||!a||a->verb==CP_STAGE_CONTINUE)return rc;
    if(rc<0){
        reject(w,a,rc);
        if(rc==-4){
            w->blocked_reason=CP_STAGE_BLOCK_UNREACHABLE;
            w->blocked_x=a->verb==CP_STAGE_GO?a->x:w->setup.nest_x;
            w->blocked_z=a->verb==CP_STAGE_GO?a->z:w->setup.nest_z;
        }
    }
    else w->last_error=a->verb==CP_STAGE_FLEE&&w->active<0&&!has_threat(w)?-5:0;
    return rc;
}
static void finish_by(CpStageWorld *w,int outcome,int by);
static void finish(CpStageWorld *w,int outcome){finish_by(w,outcome,0);}
/* `by` is who left on a FLED end (0 the player, else the wild creature's id): the event's `by`. A wild creature that leaves is no flight of the player's. */
static void finish_by(CpStageWorld *w,int outcome,int by){
    CpStageCreature *e=&w->wild[w->active];
    if(outcome==CP_STAGE_VICTORY)cp_stage_raid_win(w);
    if(outcome==CP_STAGE_VICTORY||by==w->active+1)cp_stage_raid_quit(w,w->active);   /* it was beaten, or it is the one that ran */
    w->outcome=outcome;
    w->active=-1;
    memset(&w->pt,0,sizeof w->pt);   /* A232: the kept target and every pointer clock end with the fight (all zero unless setup.pointer) */
    w->cooldown_ticks=80;
    w->order=(CpStageInput){
        0
    };
    w->player.speed=e->speed=0;
    path_clear(w);
    const int id=(int)(e-w->wild)+1;
    /* a double KO (both fighters reach 0 hp in the same combat tick) is a death for the player AND a kill: the wild
     * creature is dead too, it must not walk home as a 0 hp "living" creature that is still attackable */
    const int wild_ko=outcome==CP_STAGE_DEATH&&!w->combat.c[1].alive;
    if((outcome==CP_STAGE_VICTORY&&!(w->fight.used&&w->fight.no_kill))||wild_ko){
        e->dead=1;
        if(w->ledger.enabled)cp_ledger_deed(&w->ledger,w->tick,CP_DEED_KILLS,1,(int32_t)(e->x*100),(int32_t)(e->z*100),id);
        ev_push(w,CP_STAGE_EV_KILL,0,id,-1,0,e->x,e->z);
        cp_stage_social_on_kill(w,id-1);
        cp_stage_parts_kill(w,id-1);
    }
    else wild_home(w,id-1);
    if(outcome==CP_STAGE_VICTORY)cp_stage_parts_win(w);
    if(outcome!=CP_STAGE_VICTORY){
        if(outcome==CP_STAGE_DEATH){
            cp_stage_parts_death(w);
            ev_push(w,CP_STAGE_EV_DEATH,id,0,-1,0,w->player.x,w->player.z);
        }
        else {if(w->ledger.enabled&&by==0)cp_stage_lineage_award(w,CP_DEED_FLED,1,id);ev_push(w,CP_STAGE_EV_FLED,by,id,-1,0,w->player.x,w->player.z);}
    }
    if(w->fight.used){   /* CR-1: the foes still walking in, waiting in the ring or fighting go home; the roster is cleared */
        for(int k=1;k<CP_FIGHT_FOES;k++)if(w->fight.foe[k]>=0&&w->fight.mode[k]!=CP_FOE_FREE){wild_home(w,w->fight.foe[k]);w->wild[w->fight.foe[k]].speed=0;}
        for(int i=0;i<32;i++)if(w->fight.queue>>i&1u)wild_home(w,i);
        cp_stage_fight_reset(w);
        w->combat.tok_on=0;
    }
    if(w->pack.used){
        /* A108: the fight is over for everyone. The player's death sends the companions home; otherwise they follow again. */
        CpStagePack *pk=&w->pack;
        for(int k=0;k<CP_PACK_MAX;k++){
            if(pk->slot[k]<0)continue;
            if(pk->mode[k]==CP_PACK_FIGHT)pack_leave(w,k,outcome==CP_STAGE_DEATH?CP_PACK_LEFT_PLAYER_DIED:CP_PACK_LEFT_OVER,outcome==CP_STAGE_DEATH?CP_PACK_HOME:CP_PACK_FOLLOW,id);
            else if(pk->mode[k]==CP_PACK_JOIN||pk->mode[k]==CP_PACK_RETREAT)pk->mode[k]=outcome==CP_STAGE_DEATH?CP_PACK_HOME:CP_PACK_FOLLOW;
            if(pk->mode[k]==CP_PACK_HOME)w->wild[pk->slot[k]].returning=1;
        }
        pk->foe=0;pk->left_mask=0;
        pk->exempt_all=0;pk->exempt_species=-1;
        memset(pk->threat,0,sizeof pk->threat);
    }
}

/* --- A232 pointer-4: escape and hit weight (pointer mode only; every number a lab starting value, tests/test_pointer.c) -------------------------------------------------------------
 * The foe-side clocks live in w->pt (per wild id). Before the combat step the foes' orders are filtered (give-up, reposition) and the open foes are masked for the combat step (their next
 * hit from the player does x2 and is heavy); after it the events and the foes' phases are read (opening, chase counts, reposition draws). */
typedef struct { int wid,ci,pre_move,pre_phase; CpStageBot *bot; } PtFoe;
static int pt_foes(CpStageWorld *w,PtFoe *o){
    int n=0;
    if(w->combat.c[1].alive)o[n++]=(PtFoe){w->active,1,0,0,&w->bot};
    for(int k=1;k<CP_FIGHT_FOES&&w->fight.used;k++){
        if(w->fight.foe[k]<0||w->fight.mode[k]!=CP_FOE_FIGHTING||w->fight.fci[k]<0||!w->combat.c[w->fight.fci[k]].alive)continue;
        o[n++]=(PtFoe){w->fight.foe[k],w->fight.fci[k],0,0,&w->fight.bot[k]};
    }
    return n;
}
static void pt_heading(CpCombatAction *o,int tgt,float ux,float uy,float fwd,float side){
    const float hx=ux*fwd-uy*side,hy=uy*fwd+ux*side,l=sqrtf(hx*hx+hy*hy);
    memset(o,0,sizeof *o);o->target=(int8_t)tgt;
    if(l<1e-6f){o->verb=CB_V_IDLE;return;}
    o->verb=CB_V_MOVE;o->dir=-1;o->heading_x=(int16_t)(hx/l*32767.f);o->heading_y=(int16_t)(hy/l*32767.f);
}
/* The filter of one foe's order. `have` says whether `act` holds an order this tick; returns whether the (possibly replaced) order is to be given. It counts the chase (out of its reach,
 * moving toward the player, idle) and gives up at CP_PT_GIVEUP_AT; while it holds off (give-up, or the reposition after an attack with the player within CP_PT_REPO_FAR) an idle foe holds
 * or circles (a strafe at the gap it has: the face-off movement has no backward step) instead of attacking or closing in. */
/* A277: the raiders that defend a living mound do not follow the player farther than CP_NEST_CHASE_M from it. A raider gives up in the tick that leaves
 * both it and the player beyond the line (one of them was inside before), so it does not turn back and forth on the line, and a fight that begins beyond it (the thief at the player's nest, A263.2; the raider that comes after the mound, A265.4, whose mound is broken) is not touched, nor is a raider on its sortie.
 * No field of its own: `returning` holds CP_GAVE_UP. */
static float mound_far(const CpStageNest *n,const CpStageCreature *e){return length(e->x-n->x,e->z-n->z);}
static uint32_t chase_inside(const CpStageWorld *w){
    uint32_t in=0;
    if(!w->setup.pointer||!w->nests.used)return 0;
    for(int i=0;i<w->setup.n&&i<32;i++){
        const int k=cp_stage_raider_nest(w,i);
        if(k>=0&&w->nests.nest[k].state==CP_NEST_ALIVE&&!creature_is_dead(&w->wild[i])&&
           (mound_far(&w->nests.nest[k],&w->wild[i])<CP_NEST_CHASE_M||mound_far(&w->nests.nest[k],&w->player)<CP_NEST_CHASE_M))in|=1u<<i;
    }
    return in;
}
static void chase_line(CpStageWorld *w,uint32_t inside){
    if(!w->setup.pointer||!w->nests.used)return;
    for(int i=0;i<w->setup.n&&i<32;i++){
        const int k=cp_stage_raider_nest(w,i);
        CpStageCreature *e=&w->wild[i];
        if(k<0||creature_is_dead(e)||w->nests.nest[k].state!=CP_NEST_ALIVE)continue;
        const CpStageNest *n=&w->nests.nest[k];
        if(e->returning==CP_GAVE_UP){
            if(mound_far(n,&w->player)<CP_NEST_CHASE_M&&w->respawn_ticks==0){e->returning=0;w->social.c[i].aggro_ticks=180;}   /* back inside: it comes at the player again, for as long as a herd stays angry (AGGRO_TICKS, stage_social.c) */
            continue;
        }
        if(!(inside>>i&1u)||mound_far(n,e)<CP_NEST_CHASE_M||mound_far(n,&w->player)<CP_NEST_CHASE_M)continue;
        if(((uint32_t)n->raider>>i&1u)||cp_stage_pack_slot(w,i)>=0||w->social.c[i].bonded)continue;
        e->returning=CP_GAVE_UP;
        if(w->active<0||!w->fight.used)continue;
        w->fight.queue&=~(1u<<i);
        const int fk=cp_stage_foe_slot(w,i);
        if(fk<0)continue;
        if(w->fight.mode[fk]==CP_FOE_JOINING){w->fight.foe[fk]=-1;w->fight.mode[fk]=CP_FOE_FREE;w->fight.fci[fk]=-1;}
        else if(w->fight.fci[fk]>=0)cp_combat_pt_stagger(&w->combat,w->fight.fci[fk],0);   /* what it had begun is cancelled */
    }
}
static int pt_foe_order(CpStageWorld *w,int wid,int ci,int tgt,CpCombatAction *act,int have){
    if(w->wild[wid].returning==CP_GAVE_UP){   /* A277: it walks home and does nothing else */
        const CpStageCreature *e=&w->wild[wid];
        const float hx=e->home_x-e->x,hz=e->home_z-e->z,l=length(hx,hz);
        cp_combat_fo_lock(&w->combat,ci,-1);
        *act=(CpCombatAction){0};
        if(l<1.f)return 1;
        act->verb=CB_V_MOVE;act->dir=-1;act->heading_x=(int16_t)(hx/l*32767.f);act->heading_y=(int16_t)(hz/l*32767.f);
        return 1;
    }
    CpStagePointer *p=&w->pt;
    const CpCombatCreature *c=&w->combat.c[ci],*pl=&w->combat.c[0];
    if(tgt!=0||!c->alive||!pl->alive)return have;
    const float dx=pl->x-c->x,dy=pl->y-c->y,d=sqrtf(dx*dx+dy*dy);
    if(d<1e-4f)return have;
    const float ux=dx/d,uy=dy/d,gap=d-cp_combat_body_radius(&c->prof)-cp_combat_body_radius(&pl->prof);
    const int idle=c->phase==CB_PH_IDLE&&!c->stun_t&&!c->fear_t;
    if(idle&&p->giveup_t[wid]<=0){
        const int iv=have?act->verb:c->verb;
        int toward=iv==CB_V_APPROACH||iv==CB_V_ATTACK;
        if(iv==CB_V_MOVE){
            const float hx=(float)(have?act->heading_x:c->heading_x)/32767.f,hy=(float)(have?act->heading_y:c->heading_y)/32767.f;
            toward=(hx*ux+hy*uy)>0.3f;
        }
        if(toward){
            CpCombatPreview pv;
            cp_combat_preview(&w->combat,ci,iv==CB_V_ATTACK&&have?act->move:CB_BITE,0,&pv);
            if(!pv.in_reach&&p->chase_t[wid]<CP_PT_GIVEUP_AT)p->chase_t[wid]++;   /* the give-up itself is decided after the step (pt_post), so a hit of this tick still resets the count first */
        }
    }
    if(!idle)return have;
    const float side=(wid&1)?1.f:-1.f;
    if(p->giveup_t[wid]>0){
        if(gap>CB_FO_CIRCLE_GAP+0.7f){memset(act,0,sizeof *act);act->verb=CB_V_IDLE;act->target=(int8_t)tgt;}
        else pt_heading(act,tgt,ux,uy,0.f,side);   /* the face-off movement drops a backward heading (hold ground) and holds the gap a strafe starts at: it circles where it is */
        return 1;
    }
    if(p->repo_t[wid]>0&&gap<=CP_PT_REPO_FAR){
        pt_heading(act,tgt,ux,uy,0.f,side);   /* it circles instead of closing in (a backward step is not a face-off move) */
        return 1;
    }
    return have;
}
/* the combat-index mask of the foes held open this tick */
static uint32_t pt_open_mask(const CpStageWorld *w,const PtFoe *f,int n){
    uint32_t m=0;
    for(int i=0;i<n;i++)if(w->pt.open_t[f[i].wid]>0)m|=1u<<f[i].ci;
    return m;
}
/* After the combat step: the wedge of a new bite wind-up, the bite that found nobody (the opening), the clocks. `f[i].pre_*` are the foe's move and phase before the step. */
static void pt_post(CpStageWorld *w,const PtFoe *f,int n){
    CpStagePointer *p=&w->pt;
    const CpCombatCreature *pl=&w->combat.c[0];
    uint32_t seen=0;
    for(int i=0;i<n;i++){
        const int wid=f[i].wid,ci=f[i].ci;
        const CpCombatCreature *c=&w->combat.c[ci];
        seen|=1u<<wid;
        int landed=0,got_hit=0;
        for(int k=0;k<w->combat.n_ev;k++){
            const CpCombatEvent *ev=&w->combat.ev[k];
            if(ev->type!=CB_EV_HIT)continue;
            if(ev->a==ci&&ev->b==0)landed=1;
            if(ev->a==ci||ev->b==ci)p->chase_t[wid]=0;   /* a hit it lands or takes restarts the chase count */
            if(ev->a==0&&ev->b==ci)got_hit=1;
        }
        if(p->open_t[wid]>0){if(got_hit)p->open_t[wid]=0;else p->open_t[wid]--;}   /* the next player hit spends the opening; it also runs out */
        if(p->giveup_t[wid]>0)p->giveup_t[wid]--;
        if(p->repo_t[wid]>0)p->repo_t[wid]--;
        if(p->chase_t[wid]>=CP_PT_GIVEUP_AT&&p->giveup_t[wid]<=0&&c->alive){   /* the 40th counted tick: it gives up; the clock reads CP_PT_GIVEUP_TICKS after this tick and the hold starts with the next order */
            p->chase_t[wid]=0;p->giveup_t[wid]=CP_PT_GIVEUP_TICKS;
            ev_push(w,CP_STAGE_EV_GAVE_UP,wid+1,0,-1,(float)CP_PT_GIVEUP_TICKS,w->arena_x+c->x-20,w->arena_z+c->y-20);
        }
        if(landed)p->wedge[wid]=0;
        const int pre_attack=f[i].pre_move!=CB_MOVE_NONE&&!(CP_COMBAT_MOVES[f[i].pre_move].flags&(CB_F_SELF|CB_F_GUARD));
        const int post_attack=c->move!=CB_MOVE_NONE&&!(CP_COMBAT_MOVES[c->move].flags&(CB_F_SELF|CB_F_GUARD));
        if(!c->alive){p->wedge[wid]=0;continue;}
        /* the wedge: the player is in this melee move's reach and arc when its wind-up begins */
        if(post_attack&&f[i].pre_phase==CB_PH_IDLE&&c->phase!=CB_PH_IDLE&&c->verb_target==0){
            CpCombatPreview pv;
            cp_combat_preview(&w->combat,ci,c->move,0,&pv);
            p->wedge[wid]=(uint8_t)(!(CP_COMBAT_MOVES[c->move].flags&CB_F_RANGED)&&pv.in_reach&&pv.in_arc);
        }
        /* the opening: its strike ended and found nobody although the player was in the wedge when it began */
        if(p->wedge[wid]&&pre_attack&&f[i].pre_phase==CB_PH_ACTIVE&&(c->move!=f[i].pre_move||c->phase!=CB_PH_ACTIVE)){
            p->wedge[wid]=0;
            if(pl->alive&&!got_hit){
                p->open_t[wid]=CP_PT_OPEN_TICKS;
                cp_combat_pt_stagger(&w->combat,ci,CP_PT_OPEN_STAGGER);
                ev_push(w,CP_STAGE_EV_OPENED,wid+1,0,-1,(float)CP_PT_OPEN_TICKS,w->arena_x+c->x-20,w->arena_z+c->y-20);
            }
        }
        else if(!post_attack)p->wedge[wid]=0;
        /* item 6: an attack that ended on its own (not cancelled into a stagger) leaves the foe moving between attacks for CP_PT_REPO_LO..+CP_PT_REPO_N-1 ticks, drawn from its bot's stream */
        if(pre_attack&&f[i].pre_phase!=CB_PH_IDLE&&c->move==CB_MOVE_NONE&&c->phase==CB_PH_IDLE&&p->giveup_t[wid]<=0)
            p->repo_t[wid]=(int16_t)(CP_PT_REPO_LO+cp_rng_int(&f[i].bot->rng,CP_PT_REPO_N));
    }
    for(int i=0;i<CP_STAGE_MAX_WILD;i++)if(!(seen>>i&1u)){p->chase_t[i]=p->giveup_t[i]=p->open_t[i]=p->repo_t[i]=0;p->wedge[i]=0;}   /* a foe that is not fighting keeps no clock */
}
/* A232.3 items 3, 4: a friend's order under pointer mode, every tick. It closes in on its target (its run gait is the sprint gait: pack_join) and bites when its CP_PT_FRIEND_BITE_TICKS clock
 * (bits 16..23 of friend_rest) is out; between bites it holds when in reach and closes in otherwise. A resting friend runs from the nearest foe while one is within CP_PT_FRIEND_CALM_R and stands
 * otherwise. */
static void pt_friend_act(CpStageWorld *w,int k,int multi){
    const int ci=w->pack.cidx[k];
    int32_t *fr=&w->pt.friend_rest[k];
    int cd=(*fr>>16)&0xff;
    if(cd>0){cd--;*fr=(int32_t)((*fr&~(0xff<<16))|(cd<<16));}
    CpCombatAction fa={0};
    if(*fr&CP_PT_FRIEND_REST){
        int near=-1;
        const float gap=pt_foe_gap(w,ci,&near);
        fa.target=(int8_t)(near<0?1:near);
        fa.verb=(near>=0&&gap<=CP_PT_FRIEND_CALM_R)?CB_V_FLEE:CB_V_IDLE;
    }
    else{
        const int tc=multi?w->fight.ftgt[k]:1;
        fa.target=(int8_t)tc;
        CpCombatPreview pv;
        cp_combat_preview(&w->combat,ci,CB_BITE,tc,&pv);
        const float sg=pv.gap-cp_combat_body_radius(&w->combat.c[ci].prof);   /* surface gap: the wind-up is 5 ticks, a foe at the edge of the reach is gone by then (it slides 1.2 m from every player bite), so a bite is committed only when the foe is this close */
        if(cp_combat_scout_warns(&w->combat.c[tc]))fa.verb=CB_V_IDLE;   /* A265.1: the pack stands back while the thief warns: the player gets a bite to dodge */
        else if(cd==0&&pv.in_reach&&sg<=CP_PT_FRIEND_COMMIT_M){fa.verb=CB_V_ATTACK;fa.move=CB_BITE;}
        else fa.verb=(pv.in_reach&&cd>0)?CB_V_IDLE:CB_V_APPROACH;
    }
    cp_combat_order(&w->combat,ci,&fa);
}
/* After the combat step, before the entities are synced: the bite clock starts when a bite began (`pre_*` = the friend's move and phase before the step); a friend under CP_PT_FRIEND_BACK_OFF of its
 * max hp starts to rest; a resting one heals CP_PT_FRIEND_HEAL a tick while no foe is within CP_PT_FRIEND_CALM_R and returns at CP_PT_FRIEND_RETURN. */
static void pt_friends_post(CpStageWorld *w,const int *pre_move,const int *pre_phase){
    for(int k=0;k<CP_PACK_MAX;k++){
        if(w->pack.slot[k]<0||w->pack.mode[k]!=CP_PACK_FIGHT||w->pack.cidx[k]<0)continue;
        const int ci=w->pack.cidx[k];
        CpCombatCreature *c=&w->combat.c[ci];
        if(!c->alive)continue;
        int32_t fr=w->pt.friend_rest[k];
        const float max=w->wild[w->pack.slot[k]].profile.hp;
        if(c->move==CB_BITE&&(pre_move[k]!=CB_BITE||pre_phase[k]==CB_PH_IDLE))fr=(int32_t)((fr&~(0xff<<16))|(CP_PT_FRIEND_BITE_TICKS<<16));
        if(fr&CP_PT_FRIEND_REST){
            if((fr&0xffff)<0xffff)fr++;
            if(pt_foe_gap(w,ci,NULL)>CP_PT_FRIEND_CALM_R){c->hp+=CP_PT_FRIEND_HEAL;if(c->hp>max)c->hp=max;}
            if(c->hp>=CP_PT_FRIEND_RETURN*max)fr&=~(CP_PT_FRIEND_REST|0xffff);
        }
        else if(c->hp<CP_PT_FRIEND_BACK_OFF*max)fr=(int32_t)((fr&~0xffff)|CP_PT_FRIEND_REST);
        w->pt.friend_rest[k]=fr;
    }
}
static void fight(CpStageWorld *w){
    CpStageInput *in=&w->order;
    if(w->pack.used){pack_recruit(w);pack_arrive(w);}   /* A108: companions that came into range or into the arena join now */
    if(w->fight.used)foe_recruit(w);   /* CR-1: foes of the same group, aggressive ones close by, the queue */
    CpCombatAction a={
        0
    };
    a.target=1;
    switch(in->verb){
        case CP_STAGE_ATTACK:a.verb=CB_V_ATTACK;
        a.move=(int8_t)in->move;
        a.hold=in->dir==1?1:0;
        break;
        case CP_STAGE_GUARD:a.verb=CB_V_GUARD;
        break;
        case CP_STAGE_DODGE:a.verb=CB_V_DODGE;
        a.dir=(int8_t)in->dir;
        break;
        case CP_STAGE_FLEE:a.verb=CB_V_FLEE;
        break;
        case CP_STAGE_APPROACH:a.verb=CB_V_APPROACH;
        break;
        case CP_STAGE_GO:case CP_STAGE_GO_NEST:case CP_STAGE_HEADING:{
            float dx=in->hx,dz=in->hz;
            if(in->verb!=CP_STAGE_HEADING){
                float x=in->verb==CP_STAGE_GO?in->x:w->setup.nest_x,z=in->verb==CP_STAGE_GO?in->z:w->setup.nest_z;
                dx=x-w->player.x;
                dz=z-w->player.z;
                if(length(dx,dz)<.16f){
                    w->order=(CpStageInput){
                        0
                    };
                    break;
                }
                float scale=ab(dx)>ab(dz)?ab(dx):ab(dz);
                dx=dx/scale*32767;
                dz=dz/scale*32767;
            }
            a.verb=CB_V_MOVE;
            a.dir=-1;
            a.heading_x=(int16_t)dx;
            a.heading_y=(int16_t)dz;
            if(faceoff_on(w))a.hold=in->sprint?1:0;   /* A164: the sprint rides with the heading; S + sprint held 0.5 s is the flee (combat.c) */
            else if(in->sprint&&dist(&w->player,&w->wild[w->active])<15.2f)a.verb=CB_V_FLEE;
            break;
        }
        default:break;
    }
    int pt_bite=0;
    if(w->setup.pointer){   /* A232 pointer mode: the kept target and the auto-bite. The bite order is sent only when the 8-tick clock allows it, so the player closes in and bites by itself while it is in reach */
        CpStagePointer *p=&w->pt;
        if(p->bite_cd>0)p->bite_cd--;
        if(p->dash_charges<CP_PT_DASH_CHARGES){   /* one charge back every CP_PT_DASH_REFILL ticks, counted from the first spent one */
            if(p->dash_refill>0)p->dash_refill--;
            if(p->dash_refill<=0){p->dash_charges++;p->dash_refill=p->dash_charges<CP_PT_DASH_CHARGES?CP_PT_DASH_REFILL:0;}
        }
        if((p->heavy&CP_PT_CHARGING)&&!w->combat.c[1].alive)p->heavy&=7;   /* the target died: the charge is over */
        const int bite_order=in->verb==CP_STAGE_ATTACK&&in->move==CB_BITE;
        p->moving=in->verb==CP_STAGE_GO||in->verb==CP_STAGE_GO_NEST||in->verb==CP_STAGE_HEADING;
        p->target=p->repeat?w->active+1:0;   /* a lock switch moves the kept target with the lock */
        if(bite_order||(p->repeat&&(in->verb==CP_STAGE_CONTINUE||in->verb==CP_STAGE_WAIT))){
            pt_bite=1;
            a=(CpCombatAction){0};
            a.target=1;
            if(p->heavy&CP_PT_CHARGING){   /* holding for a heavy bite: no bite starts, the player still closes in on the kept target */
                CpCombatPreview pv;cp_combat_preview(&w->combat,0,CB_BITE,1,&pv);
                if(!pv.in_reach)a.verb=CB_V_APPROACH;
            }
            else if(p->bite_cd==0){a.verb=CB_V_ATTACK;a.move=CB_BITE;a.hold=(uint8_t)(p->heavy&7);}
            {   /* A265.1: the auto-bite does not walk the player back into the thief's bite: after a dodge it waits where the dash ended until the thief has struck */
                const CpCombatCreature *me=&w->combat.c[0],*t=&w->combat.c[1];
                if(t->move==CB_BITE&&t->phase!=CB_PH_RECOVERY&&t->verb_target==0&&cp_combat_is_scout_profile(&t->prof)&&
                   length(t->x-me->x,t->y-me->y)-cp_combat_body_radius(&t->prof)-cp_combat_body_radius(&me->prof)>CB_PT_REACH_M)a.verb=CB_V_IDLE;
            }
        }
        if(in->verb==CP_STAGE_ATTACK&&in->move!=CB_BITE)a.hold=(uint8_t)((in->dir&7)==1?1:0);   /* a spit or roar keeps its held-key flag under the pointer encoding */
    }
    const int combat_rc=cp_combat_order(&w->combat,0,&a);
    if(combat_rc)w->last_error=combat_rc;
    w->accepted[0]=combat_rc==0;
    w->combat_orders[0]=a;
    CpBot b=bot_load(&w->bot);
    CpCombatAction enemy={
        0
    };
    const int multi=w->fight.used;
    const int foe=cp_stage_raid_spines(w,w->active)?0:multi?(w->pack.used?foe_pick(w,0):0):(w->pack.used?pack_foe(w):0);   /* A265.4: the one that came for the spined player bites nobody else: that is how it learns about them */
      /* A108: whom the wild goes for (always the player without companions) */
    if(multi)for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]>=0)friend_pick(w,k);   /* CR-1: each companion picks its foe */
    if(faceoff_on(w)){   /* A164: the player locks the active wild one, the wild one its foe, a companion the wild one */
        cp_combat_fo_lock(&w->combat,0,1);cp_combat_fo_lock(&w->combat,1,foe);
        for(int k=0;k<CP_PACK_MAX&&w->pack.used;k++)if(w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]>=0)cp_combat_fo_lock(&w->combat,w->pack.cidx[k],multi?w->fight.ftgt[k]:1);
    }
    if(CP_STAGE_SPECIES[w->wild[w->active].species].temperament==CP_STAGE_TIMID&&w->combat.c[1].hp<w->wild[w->active].profile.hp*.5f){
        enemy.verb=CB_V_FLEE;
        enemy.target=(int8_t)foe;
        w->accepted[1]=1;
    }
    else{
        w->accepted[1]=bot_decide(&b,&w->combat,1,foe,&enemy);
        if(w->setup.pointer)w->accepted[1]=pt_foe_order(w,w->active,1,foe,&enemy,w->accepted[1]);   /* A232 pointer-4: give-up and reposition */
    }
    bot_store(&w->bot,&b);
    if(w->accepted[1]){
        w->accepted[1]=cp_combat_order(&w->combat,1,&enemy)==0;
        w->combat_orders[1]=enemy;
    }
    /* CR-1: the other foes, each with its own bot and its own pick among the player and the companions */
    for(int fk=1;fk<CP_FIGHT_FOES&&multi;fk++){
        if(w->fight.foe[fk]<0||w->fight.mode[fk]!=CP_FOE_FIGHTING)continue;
        const int fci=w->fight.fci[fk];
        if(!w->combat.c[fci].alive)continue;
        const int tg=w->pack.used?foe_pick(w,fk):0;
        if(faceoff_on(w))cp_combat_fo_lock(&w->combat,fci,tg);
        CpBot fb=bot_load(&w->fight.bot[fk]);
        CpCombatAction fa={0};
        int hv=bot_decide(&fb,&w->combat,fci,tg,&fa);
        if(w->setup.pointer)hv=pt_foe_order(w,w->fight.foe[fk],fci,tg,&fa,hv);
        if(hv)cp_combat_order(&w->combat,fci,&fa);
        bot_store(&w->fight.bot[fk],&fb);
    }
    /* A108: each companion's own bot decides against the wild creature, from its own RNG stream */
    for(int k=0;k<CP_PACK_MAX&&w->pack.used;k++){
        if(w->pack.mode[k]!=CP_PACK_FIGHT||!w->combat.c[w->pack.cidx[k]].alive)continue;
        if(w->setup.pointer){pt_friend_act(w,k,multi);continue;}   /* A232.3: the pointer friend's brain: a steady bite, no bot */
        if((w->combat.tick+k)&1)continue;   /* a companion decides every other tick (its slot sets the phase): the cost of a 3-companion fight stays under twice a 1v1 tick */
        CpBot fb=bot_load(&w->pack.bot[k]);
        CpCombatAction fa={0};
        if(bot_decide(&fb,&w->combat,w->pack.cidx[k],multi?w->fight.ftgt[k]:1,&fa))cp_combat_order(&w->combat,w->pack.cidx[k],&fa);
        bot_store(&w->pack.bot[k],&fb);
    }
    /* Debug GOD: the player cannot die. A hit cannot be undone once cp_combat_step kills, so the player gets a
     * 1000 hp buffer for the tick and what the tick took is subtracted afterwards (hp floors at 1). */
    const int god=(w->debug_flags&CP_STAGE_FLAG_GOD)!=0;
    const float real_hp=w->combat.c[0].hp;
    if(god)w->combat.c[0].hp=real_hp+1000;
    const int move_before=w->combat.c[0].move,phase_before=w->combat.c[0].phase;
    const int dash_tick=w->setup.pointer&&cp_combat_pt_dashing(&w->combat.c[0]);   /* A232: this tick moves the player along its dash */
    PtFoe ptf[CP_FIGHT_FOES];int ptn=0;uint32_t ptopen=0;
    if(w->setup.pointer){   /* A232 pointer-4: which foes are open, and what each foe was doing before the step */
        ptn=pt_foes(w,ptf);
        for(int i=0;i<ptn;i++){ptf[i].pre_move=w->combat.c[ptf[i].ci].move;ptf[i].pre_phase=w->combat.c[ptf[i].ci].phase;}
        ptopen=pt_open_mask(w,ptf,ptn);
    }
    int fpre_move[CP_PACK_MAX]={0},fpre_phase[CP_PACK_MAX]={0};
    if(w->setup.pointer&&w->pack.used)for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.mode[k]==CP_PACK_FIGHT&&w->pack.cidx[k]>=0){fpre_move[k]=w->combat.c[w->pack.cidx[k]].move;fpre_phase[k]=w->combat.c[w->pack.cidx[k]].phase;}
    cp_combat_step_pt(&w->combat,ptopen);
    if(cp_stage_raid_spines(w,w->active)&&cp_combat_scout_warns(&w->combat.c[1]))w->combat.c[1].kbx=w->combat.c[1].kby=0;   /* A265.4: a bite does not push it out of the one it is giving: it has to meet the spines */
    if(w->setup.pointer)pt_post(w,ptf,ptn);
    if(w->setup.pointer&&w->pack.used)pt_friends_post(w,fpre_move,fpre_phase);   /* A232.3: bite clocks, rest, heal */
    if(w->setup.pointer){w->pt.dash_state=dash_tick;w->pt.dash_invuln=cp_combat_pt_invuln(&w->combat.c[0]);}
    if(w->setup.pointer){const CpCombatCreature *pc=&w->combat.c[0];if(pc->move==CB_BITE&&(move_before!=CB_BITE||phase_before==CB_PH_IDLE)){w->pt.bite_cd=CP_PT_BITE_TICKS;if(pt_bite&&!w->pt.repeat)w->order=(CpStageInput){0};}}   /* a bite began: the next one may begin CP_PT_BITE_TICKS later; a bite order without the repeat flag is spent */
    for(int mv=0;mv<CB_MOVE_COUNT;mv++)w->recipes.cd[mv]=w->combat.c[0].cd[mv]?w->combat.c[0].cd[mv]+1:0;
    if(w->recipes.calcium!=w->combat.c[0].calcium){w->recipes.used=1;w->recipes.calcium=w->combat.c[0].calcium;}
    if(w->recipes.wild_calcium[w->active]!=w->combat.c[1].calcium)w->recipes.used=1;
    w->recipes.wild_calcium[w->active]=w->combat.c[1].calcium;
    for(int k=0;k<w->combat.n_ev;k++){
        const CpCombatEvent *ev=&w->combat.ev[k];
        if(ev->type==CB_EV_HIT&&ev->b==1){
            /* Last direct damage identifies a volley whose bleed later kills. */
            int wound=ev->move==CB_SPINE_VOLLEY;
            if(w->recipes.quill_carcass[w->active]!=wound)w->recipes.used=1;
            w->recipes.quill_carcass[w->active]=(uint8_t)wound;
        }
        if(ev->type==CB_EV_HIT&&ev->move==CB_SPINE_VOLLEY){
            if(ev->a==0&&w->recipes.state!=CP_RECIPE_MASTERED){
                w->recipes.state=CP_RECIPE_MASTERED;w->recipes.used=1;
                ev_push(w,CP_STAGE_EV_RECIPE,0,0,CP_RECIPE_MASTERED,CP_RECIPE_KNOWN,w->player.x,w->player.z);
            }
        }
    }
    {
        const CpCombatCreature *pc=&w->combat.c[0];
        if(pc->move!=CB_MOVE_NONE&&!(CP_COMBAT_MOVES[pc->move].flags&CB_F_SELF)&&(move_before!=pc->move||phase_before==CB_PH_IDLE)){
            ev_push(w,CP_STAGE_EV_MOVE_USED,0,0,pc->move,1,w->player.x,w->player.z);
            if(pc->move==CB_FLAME)cp_stage_dig_flame(w);
        }
    }
    for(int i=0;i<w->combat.n_ev;i++){
        const CpCombatEvent *ev=&w->combat.ev[i];
        if(ev->type==CB_EV_HIT&&ev->a==0&&ev->b==1)cp_stage_parts_usage(w,ev->move,0);
        if(ev->type==CB_EV_HIT){
            const int ia=cp_stage_fighter_id(w,ev->a),ib=cp_stage_fighter_id(w,ev->b);   /* a<2&&b<2 before A108: now every fighter has an id */
            if(ia>=0&&ib>=0)ev_push(w,CP_STAGE_EV_HIT,ia,ib,ev->move,ev->amount,0,0);
            if(ib>0){ /* The drop uses the hit body's position, before stage sync. */
                const int nk=cp_stage_raider_nest(w,ib-1);
                if(nk>=0){
                    CpStageCreature *e=&w->wild[ib-1];const float ox=e->x,oz=e->z;
                    e->x=w->arena_x+w->combat.c[ev->b].x-20;e->z=w->arena_z+w->combat.c[ev->b].y-20;
                    cp_stage_raid_hit(w,ib-1);e->x=ox;e->z=oz;
                }
            }
            if(ev->b==1&&ev->a>1&&w->pack.used)w->pack.threat[ev->a]+=ev->amount;
            if(ev->b==1&&ev->a==0&&w->pack.used)w->pack.threat[0]+=ev->amount;
            if(multi&&ev->b>1)for(int fk=1;fk<CP_FIGHT_FOES;fk++)if(w->fight.mode[fk]==CP_FOE_FIGHTING&&w->fight.fci[fk]==ev->b&&w->combat.c[ev->a].team!=1)w->fight.threat[fk][ev->a]+=ev->amount;
        }
    }
    if(w->pack.used)for(int ci=0;ci<CB_MAX_CREATURES;ci++)w->pack.threat[ci]*=CP_PACK_THREAT_DECAY;
    if(multi)for(int fk=1;fk<CP_FIGHT_FOES;fk++)for(int ci=0;ci<CB_MAX_CREATURES;ci++)w->fight.threat[fk][ci]*=CP_PACK_THREAT_DECAY;
    if(god){
        CpCombatCreature *p=&w->combat.c[0];
        float taken=(real_hp+1000)-p->hp;
        p->hp=real_hp-taken;
        if(p->hp<1)p->hp=1;
        p->stamina=w->player.profile.stamina;
        p->alive=1;
    }
    CpStageCreature *entities[CB_MAX_CREATURES]={
        &w->player,&w->wild[w->active]
    };
    for(int k=0;k<CP_PACK_MAX;k++)if(w->pack.used&&w->pack.mode[k]==CP_PACK_FIGHT)entities[w->pack.cidx[k]]=&w->wild[w->pack.slot[k]];
    for(int k=1;k<CP_FIGHT_FOES&&multi;k++)if(w->fight.mode[k]==CP_FOE_FIGHTING&&w->fight.fci[k]>=0)entities[w->fight.fci[k]]=&w->wild[w->fight.foe[k]];
    for(int i=0;i<w->combat.n;i++){
        CpStageCreature *e=entities[i];
        if(!e)continue;   /* a companion that has left: its combat slot stays used but dead */
        CpCombatCreature *c=&w->combat.c[i];
        float old=e->speed;
        if(w->setup.terrain==CP_STAGE_FIELD&&!cp_stage_can_walk(w,e->x,e->z,w->arena_x+c->x-20,w->arena_z+c->y-20,cp_combat_body_radius(&e->profile))){
            /* PLAN-heights H2: the arena is flat but the island is not. A move that would cross a cliff, the sea
             * or the bound is refused: the fighter keeps its place and the combat creature is put back with it. */
            if(i==0){
                w->blocked_reason=block_reason(w,e->x,e->z,w->arena_x+c->x-20,w->arena_z+c->y-20,cp_combat_body_radius(&e->profile));
                w->blocked_x=w->arena_x+c->x-20;
                w->blocked_z=w->arena_z+c->y-20;
            }
            if(i==0&&dash_tick){   /* A232: a dash that meets the sea, a cliff or the bound stops at the last walkable point of its path (bisected, 8 steps) and ends there */
                const float fx=e->x,fz=e->z,tx=w->arena_x+c->x-20,tz=w->arena_z+c->y-20,r=cp_combat_body_radius(&e->profile);
                float lo=0.f,hi=1.f;
                for(int it=0;it<8;it++){const float mid=(lo+hi)*.5f;if(cp_stage_can_walk(w,fx,fz,fx+(tx-fx)*mid,fz+(tz-fz)*mid,r))lo=mid;else hi=mid;}
                c->x=fx+(tx-fx)*lo-w->arena_x+20;
                c->y=fz+(tz-fz)*lo-w->arena_z+20;
                cp_combat_pt_dash_stop(&w->combat,0);
            }
            else{
                c->x=e->x-w->arena_x+20;
                c->y=e->z-w->arena_z+20;
            }
        }
        else if(w->setup.terrain!=CP_STAGE_FIELD){
            /* the walkable square is a hard limit in a fight too (agentplay saw 195.7 with a bound of 195) */
            const float bound=cp_stage_bound(w),wx=w->arena_x+c->x-20,wz=w->arena_z+c->y-20;
            if(ab(wx)>bound||ab(wz)>bound){
                if(i==0){
                    w->blocked_reason=CP_STAGE_BLOCK_EDGE;
                    w->blocked_x=wx;
                    w->blocked_z=wz;
                }
                c->x=clamp(wx,-bound,bound)-w->arena_x+20;
                c->y=clamp(wz,-bound,bound)-w->arena_z+20;
            }
        }
        e->speed=length(w->arena_x+c->x-20-e->x,w->arena_z+c->y-20-e->z)*10;
        e->acceleration=(e->speed-old)*10;
        e->turn_rate=(e->fz*c->fx-e->fx*c->fy)*10;
        e->x=w->arena_x+c->x-20;
        e->z=w->arena_z+c->y-20;
        e->fx=c->fx;
        e->fz=c->fy;
        e->hp=c->hp;
        e->stamina=c->stamina;
    }
    if(w->pack.used){
        /* A108: a companion dies in the fight (a real death: carcass, slot free), or leaves: hp under 30 %, the player beyond 60 m, the wild one fleeing */
        CpStagePack *pk=&w->pack;
        const int en_id=w->active+1;
        for(int k=0;k<CP_PACK_MAX;k++){
            if(pk->slot[k]<0||pk->mode[k]!=CP_PACK_FIGHT)continue;
            const int i=pk->slot[k];
            CpStageCreature *e=&w->wild[i];
            const CpCombatCreature *cc=&w->combat.c[pk->cidx[k]];
            if(!cc->alive){
                e->hp=0;e->dead=1;e->speed=0;
                ev_push(w,CP_STAGE_EV_FRIEND_LEFT,i+1,en_id,CP_PACK_LEFT_DIED,0,e->x,e->z);
                pk->cidx[k]=-1;
                cp_stage_pack_remove(w,i);
            }
            else if(!w->setup.pointer&&e->hp<CP_PACK_HP_MIN*e->profile.hp)pack_leave(w,k,CP_PACK_LEFT_HP,CP_PACK_RETREAT,en_id);
            else if(dist(e,&w->player)>CP_PACK_GIVE_UP)pack_leave(w,k,CP_PACK_LEFT_FAR,CP_PACK_HOME,en_id);
            else if(CP_STAGE_SPECIES[w->wild[w->active].species].temperament==CP_STAGE_TIMID&&w->combat.c[1].hp<w->wild[w->active].profile.hp*.5f)pack_leave(w,k,CP_PACK_LEFT_FLED,CP_PACK_FOLLOW,en_id);
        }
    }
    const int rout_end=multi?foe_sweep(w):0;   /* CR-1: foes that died or left, the rout, the lock handover */
    if(!w->combat.c[0].alive)finish(w,CP_STAGE_DEATH);
    else if(rout_end){w->fight.no_kill=1;finish(w,CP_STAGE_VICTORY);}   /* the last foes broke: a rout victory, nobody killed */
    else if(!w->combat.c[1].alive)finish(w,CP_STAGE_VICTORY);
    else if(w->combat.c[0].fo_on){
        /* A164: there is no edge to run to. The lock breaks when the surface gap stays beyond CB_FO_LOCK_RANGE for CB_FO_LOST_TICKS; the one that
         * pulled away is recorded in the event. Meanwhile the frame follows the fight (whole metres, so the floats stay exact and replays agree). */
        CpCombatCreature *p=&w->combat.c[0];
        const CpCombatCreature *q=&w->combat.c[1];
        float qx=q->x,qy=q->y;   /* the frame follows the foes' centre; the lock breaks on the nearest foe (one foe: that foe) */
        if(multi){
            float sx_=0,sy_=0,bg=1e9f;int nf=0;
            for(int fk=0;fk<CP_FIGHT_FOES;fk++){
                if(w->fight.foe[fk]<0||w->fight.mode[fk]!=CP_FOE_FIGHTING)continue;
                const CpCombatCreature *c=&w->combat.c[w->fight.fci[fk]];
                if(!c->alive)continue;
                sx_+=c->x;sy_+=c->y;nf++;
                const float g=length(c->x-p->x,c->y-p->y)-cp_combat_body_radius(&c->prof);
                if(g<bg){bg=g;q=c;}
            }
            if(nf>0){qx=sx_/(float)nf;qy=sy_/(float)nf;}
            else q=&w->combat.c[1];
        }
        float ux=q->x-p->x,uy=q->y-p->y;
        const float centre=length(ux,uy),gap=centre-cp_combat_body_radius(&p->prof)-cp_combat_body_radius(&q->prof);
        if(gap>CB_FO_LOCK_RANGE){if(p->lost_t<255)p->lost_t++;}else p->lost_t=0;
        if(p->lost_t>=CB_FO_LOST_TICKS){
            if(centre>1e-6f){ux/=centre;uy/=centre;}
            const float away_p=-(p->vx*ux+p->vy*uy),away_q=q->vx*ux+q->vy*uy;   /* who was moving off faster in the last tick */
            finish_by(w,CP_STAGE_FLED,away_p>=away_q?0:w->active+1);
        }
        else{
            const float mx=(p->x+qx)*.5f,my=(p->y+qy)*.5f;
            float sx=0,sy=0;
            const float follow=w->setup.pointer?2.f:5.f;   /* A232 pointer-4: a foe that holds (gave up) lets the runner open a gap fast; the frame keeps the middle close so the runner never meets the arena wall before the lock breaks */
            if(ab(mx-20)>follow)sx=floorf(mx-20+.5f);
            if(ab(my-20)>follow)sy=floorf(my-20+.5f);
            if(sx!=0||sy!=0){cp_combat_shift(&w->combat,sx,sy);w->arena_x+=sx;w->arena_z+=sy;}
        }
    }
    else{
        const CpCombatCreature *p=&w->combat.c[0];
        float edge=p->x;
        if(p->y<edge)edge=p->y;
        if(40-p->x<edge)edge=40-p->x;
        if(40-p->y<edge)edge=40-p->y;
        if(edge<cp_combat_body_radius(&w->player.profile)+.25f&&dist(entities[0],entities[1])>8)finish(w,CP_STAGE_FLED);
    }
}
/* A72: a pressed bite, pounce, spit or roar on a target within the far band (5 to 20 m) starts the fight at once: the run-in, the lob
 * and the charge are the fight's first moves. Other moves, and wild aggression, keep the 5.5 m of the old walk-in. */
static float engage_range(const CpStageWorld *w){
    const int m=w->order.move;
    return (m==CB_BITE||m==CB_POUNCE||m==CB_SPIT||m==CB_ROAR||m==CB_CHARGE)?CB_BAND_MAX_GAP:5.5f;   /* A174: the charge too (it sprints in from the far band) */
}
/* play-1128 (note 2b9ab0, "im walking over the creature"; note 542efd, "no creatures step in the other creature"): no two living bodies
 * overlap on the field. Each tick, in a fixed order (the player, then wild index 0..n-1, pairs i<j, two passes), a pair closer than
 * CP_STAGE_BODY_K of the sum of the body radii is pushed apart along the line between the centres, and only where the ground lets a body
 * stand. Who yields: the player yields to a wild creature (a shove is what the attack note complained of), a companion or a family
 * member yields to the player, and two wild or two companion bodies share the push. The dead and the hidden are passed through (a carcass is
 * eaten from beside it). In a fight the combat world keeps the bodies apart (combat.c separate(), full radius sum, the player included). */
#define CP_STAGE_BODY_K .9f
static int body_step(CpStageWorld *w,CpStageCreature *c,float tx,float tz){
    CpSteerBody sb;cp_steer_creature(&w->motion,c,&sb);
    if(!walk_ok(w,c->x,c->z,tx,tz,cp_combat_body_radius(&c->profile),sb.climb,cp_stage_grip_grade(&c->profile,c->legs)))return 0;
    c->x=tx;c->z=tz;
    return 1;
}
static void bodies_separate(CpStageWorld *w){
    if(w->active>=0||w->falling)return;
    CpStageCreature *b[CP_STAGE_MAX_WILD+1];
    float r[CP_STAGE_MAX_WILD+1];
    uint8_t friend_[CP_STAGE_MAX_WILD+1];
    int n=0;
    b[0]=&w->player;r[0]=cp_combat_body_radius(&w->player.profile);friend_[0]=0;n=1;
    for(int i=0;i<w->setup.n;i++){
        const CpStageCreature *e=&w->wild[i];
        if(e->dead||e->slip_air||cp_stage_creature_hidden(w,i))continue;
        b[n]=&w->wild[i];r[n]=cp_combat_body_radius(&e->profile);
        friend_[n]=(uint8_t)(cp_stage_family(w,i)||cp_stage_pack_slot(w,i)>=0);
        n++;
    }
    for(int pass=0;pass<2;pass++)for(int i=0;i<n;i++)for(int j=i+1;j<n;j++){
        CpStageCreature *a=b[i],*c=b[j];
        const float min=CP_STAGE_BODY_K*(r[i]+r[j]);
        float dx=c->x-a->x,dz=c->z-a->z;
        if(ab(dx)>=min||ab(dz)>=min)continue;
        const float d2=dx*dx+dz*dz;
        if(d2>=min*min)continue;
        float d=sqrtf(d2),ux,uz;
        if(d<.001f){ux=a->fx;uz=a->fz;d=0;if(length(ux,uz)<.001f){ux=1.f;uz=0;}}   /* on the same spot: a leaves backwards along its own heading */
        else{ux=dx/d;uz=dz/d;}
        const float need=min-d;
        /* share of the push taken by a (the first one of the pair): 1 the player yields to a wild creature, 0 a friend yields to the player */
        float ka;
        if(i==0)ka=friend_[j]?0.f:1.f;
        else ka=.5f;
        const float kc=1.f-ka;
        const float ax=a->x-ux*need*ka,az=a->z-uz*need*ka,cx=c->x+ux*need*kc,cz=c->z+uz*need*kc;
        int moved_a=ka>0?body_step(w,a,ax,az):0,moved_c=kc>0?body_step(w,c,cx,cz):0;
        if(ka>0&&!moved_a&&kc==0){moved_c=body_step(w,c,c->x+ux*need,c->z+uz*need);}   /* the player is wedged: the other one gives way */
        else if(kc>0&&!moved_c&&ka==0){moved_a=body_step(w,a,a->x-ux*need,a->z-uz*need);}
        else if(ka>0&&kc>0){
            if(!moved_a&&moved_c)body_step(w,c,c->x+ux*need*ka,c->z+uz*need*ka);   /* one is pinned: the free one takes the whole push */
            else if(moved_a&&!moved_c)body_step(w,a,a->x-ux*need*kc,a->z-uz*need*kc);
        }
        (void)moved_a;(void)moved_c;
    }
}
/* A257: the giant of the pass (CP_OBSTACLE_GIANT). Everything alive that comes up to it is thrown back towards the nest, CP_GIANT_SHOVE_T ticks of every
 * CP_GIANT_PERIOD_T; in between nobody gets farther than beside it, so nobody slips past. No damage. The clock is the world's tick, so it keeps no state. In a fight
 * it throws nobody, but the player still gets no farther than beside it. Returns 1 thrown, 2 only held, 0 not touched. */
static int giant_shove(CpStageWorld *w,CpStageCreature *c,const CpStageObstacle *o,float ax,float az,int fight){
    const float dx=c->x-o->x,dz=c->z-o->z,ahead=dx*ax+dz*az;
    const float off=length(dx,dz);
    if(off>=CP_GIANT_WALL_M||ahead>=CP_GIANT_REACH_M)return 0;
    const int thrown=!fight&&off<CP_GIANT_GUARD_M&&w->tick%CP_GIANT_PERIOD_T<CP_GIANT_SHOVE_T;
    if(!thrown&&ahead>=CP_GIANT_FRONT_M)return 0;
    float far=CP_GIANT_SHOVE_M;
    if(!thrown&&CP_GIANT_FRONT_M-ahead<far)far=CP_GIANT_FRONT_M-ahead;
    /* towards the nest; where a wall or the giant's own legs are in the way, to the side it stands on, then the other; and shorter when nothing longer fits */
    const float side=dx*-az+dz*ax>=0?1.f:-1.f;
    static const float turn[5][2]={{1,0},{.7071068f,.7071068f},{.7071068f,-.7071068f},{0,1},{0,-1}};
    for(int half=0;half<2;half++)for(int k=0;k<5;k++){
        const float s=(half?.5f:1.f)*far,u=turn[k][0]*s,v=turn[k][1]*s*side;
        if(body_step(w,c,c->x+ax*u-az*v,c->z+az*u+ax*v))return thrown?1:2;
    }
    return 0;
}
static void giant_step(CpStageWorld *w){
    const int fight=w->active>=0;
    for(int g=0;g<w->setup.n_obstacles;g++){
        const CpStageObstacle *o=&w->setup.obstacles[g];
        if(o->type!=CP_OBSTACLE_GIANT)continue;
        float ax=w->setup.nest_x-o->x,az=w->setup.nest_z-o->z;
        const float l=length(ax,az);
        if(l<1.f)continue;
        ax/=l;az/=l;
        for(int i=-1;i<(fight?0:w->setup.n);i++){
            CpStageCreature *c=i<0?&w->player:&w->wild[i];
            if(i<0&&w->falling&&!w->respawn_ticks&&!w->parts.lost){   /* in the air too (soak 4: a sprint and a jump went by it): it swats the jump back the way it came */
                const float dx=c->x-o->x,dz=c->z-o->z;
                const float off=length(dx,dz);
                if(off<CP_GIANT_WALL_M&&dx*ax+dz*az<(off<CP_GIANT_GUARD_M?CP_GIANT_REACH_M:CP_GIANT_FRONT_M)){
                    if(w->fall_dx_mm*ax+w->fall_dz_mm*az<0)ev_push(w,CP_STAGE_EV_GIANT,1,1,0,CP_GIANT_SWAT_M*CP_GIANT_SHOVE_T,c->x,c->z);
                    w->fall_dx_mm=(int32_t)lroundf(ax*CP_GIANT_SWAT_M*1000);w->fall_dz_mm=(int32_t)lroundf(az*CP_GIANT_SWAT_M*1000);
                }
                continue;
            }
            if(i<0?(w->falling||w->respawn_ticks>0||w->parts.lost):(c->dead||c->slip_air||cp_stage_creature_hidden(w,i)))continue;
            const int how=giant_shove(w,c,o,ax,az,fight);
            if(!how)continue;
            if(fight){w->combat.c[0].x=c->x-w->arena_x+20;w->combat.c[0].y=c->z-w->arena_z+20;continue;}
            c->speed=0;
            if(i<0&&w->order.verb==CP_STAGE_GO&&(w->order.x-o->x)*ax+(w->order.z-o->z)*az<CP_GIANT_REACH_M){w->order=(CpStageInput){0};path_clear(w);}   /* a click at it or past it ends there; the click that walks away goes on */
            if(how==1&&w->tick%CP_GIANT_PERIOD_T==0)ev_push(w,CP_STAGE_EV_GIANT,i+1,i+1,0,CP_GIANT_SHOVE_M*CP_GIANT_SHOVE_T,c->x,c->z);
        }
    }
}
/* ---- A108 pack: a companion follows the player ----
 * Same body, steering (walk), walkability (walk_ok) and planner (plan_core on the player's nav grid) as any creature; its own grip and speed:
 * the gaits are the player's law (Froude number by body size, motion.jog_k) without the wild damping, so an equal body keeps pace. */
static void pack_gaits(const CpStageWorld *w,const CpStageCreature *e,float *jog,float *run){
    if(e->species<6){
        *jog=wild_gait(e,w->motion.walk_fr)*w->motion.jog_k;
        *run=wild_gait(e,w->motion.sprint_k)*w->motion.jog_k;
    }
    else{*jog=e->profile.speed*w->motion.jog_k;*run=*jog*1.5f;}   /* star, slug, radial: their authored speed */
}
/* The spot slot k keeps behind the player: back left, back right, straight behind (cos/sin of 35 degrees as literals: no trig in the sim). */
static void pack_spot(const CpStageWorld *w,int k,float *gx,float *gz){
    static const float cs[CP_PACK_MAX][2]={{.82f,.57f},{.82f,-.57f},{1.f,0.f}},rad[CP_PACK_MAX]={6.f,6.f,8.f};
    const float bx=-w->player.fx,bz=-w->player.fz;
    *gx=w->player.x+(bx*cs[k][0]-bz*cs[k][1])*rad[k];
    *gz=w->player.z+(bx*cs[k][1]+bz*cs[k][0])*rad[k];
}
/* Walks companion k (wild index i) toward (tx,tz); round a trunk, a cliff or water by a planned path of at most CP_PACK_PATH waypoints
 * (one companion plans per tick: tick % 3 == slot). Returns 0 while it can move, 1 when it has no way (the caller counts that). */
static int pack_go(CpStageWorld *w,int i,int k,float tx,float tz,float speed,float jog){
    CpStageCreature *e=&w->wild[i];
    CpStagePack *pk=&w->pack;
    CpSteerBody body;
    cp_steer_creature(&w->motion,e,&body);
    const float r=cp_combat_body_radius(&e->profile),grip=cp_stage_grip_grade(&e->profile,e->legs),climb=body.climb;   /* its own climb and grip, as the player's walk uses them */
    float gx=tx,gz=tz;
    int stuck=0;
    if(!walk_ok(w,e->x,e->z,tx,tz,r,climb,grip)){
        if(pk->path_n[k]>0&&length(pk->goal[k][0]-tx,pk->goal[k][1]-tz)>6.f)pk->path_n[k]=pk->path_i[k]=0;   /* the goal moved on */
        if(pk->path_n[k]==0&&(int)(w->tick%CP_PACK_MAX)==k){
            float pp[CP_STAGE_MAX_PATH][2],len=0;
            int n=0;
            if(plan_core(w,e->x,e->z,r,climb,grip,tx,tz,pp,&n,&len)==0&&n>0){
                if(n>CP_PACK_PATH)n=CP_PACK_PATH;
                memcpy(pk->path[k],pp,(size_t)n*sizeof pp[0]);
                pk->path_n[k]=n;pk->path_i[k]=0;pk->goal[k][0]=tx;pk->goal[k][1]=tz;
            }
        }
        if(pk->path_n[k]>0){
            while(pk->path_i[k]<pk->path_n[k]-1){
                const float *wp=pk->path[k][pk->path_i[k]],*nx=pk->path[k][pk->path_i[k]+1];
                if(length(wp[0]-e->x,wp[1]-e->z)<1.5f||walk_ok(w,e->x,e->z,nx[0],nx[1],r,climb,grip))pk->path_i[k]++;
                else break;
            }
            const float *wp=pk->path[k][pk->path_i[k]];
            if(pk->path_i[k]==pk->path_n[k]-1&&length(wp[0]-e->x,wp[1]-e->z)<.8f)pk->path_n[k]=pk->path_i[k]=0;
            else{gx=wp[0];gz=wp[1];}
        }
        else{speed=0;stuck=1;}
    }
    else pk->path_n[k]=pk->path_i[k]=0;
    const float ox=e->x,oz=e->z;
    walk(w,e,gx-e->x,gz-e->z,speed,jog);
    /* a planned line is only a plan (walk_ok keeps margins the walk itself does not need): what counts is whether the body moved */
    if(!stuck&&speed>.3f&&length(e->x-ox,e->z-oz)<.003f)stuck=1;
    return stuck;
}
static void pack_home(CpStageWorld *w,int k){
    CpStagePack *pk=&w->pack;
    pk->mode[k]=CP_PACK_HOME;
    pk->timer[k]=0;
    pk->path_n[k]=pk->path_i[k]=0;
    w->wild[pk->slot[k]].returning=1;
}
/* A266.4: the player hatches again and whoever was in the pack when they died, alive, is with them: from the edge of the picture at the farthest, on their way in. Nobody is sung to again. */
static void pack_return(CpStageWorld *w){
    CpStagePack *pk=&w->pack;
    const float nx=w->setup.nest_x,nz=w->setup.nest_z;
    for(int k=0;k<CP_PACK_MAX;k++){
        const int i=pk->slot[k];
        if(i<0||w->wild[i].dead||w->wild[i].hp<=0)continue;
        CpStageCreature *e=&w->wild[i];
        const float ux=e->x-nx,uz=e->z-nz,d=length(ux,uz);
        if(d>CP_PACK_RETURN_M)for(int j=0;j<36;j++){                       /* the side it was on, else turning away from it */
            const float a=(float)((j+1)/2*(j&1?1:-1))*10.f*.0174532925199433f,c=cosf(a),s=sinf(a);
            const float x=nx+(ux*c-uz*s)/d*CP_PACK_RETURN_M,z=nz+(ux*s+uz*c)/d*CP_PACK_RETURN_M;
            if(cp_stage_water_depth(w,x,z)>.001f||!cp_stage_walkable_from_nest(w,x,z))continue;
            e->x=x;e->z=z;e->speed=0;e->goal_x=x;e->goal_z=z;
            break;
        }
        pk->mode[k]=CP_PACK_FOLLOW;pk->timer[k]=0;pk->path_n[k]=pk->path_i[k]=0;e->returning=0;
    }
}
/* A265.2: a companion helps the player break a mound: it takes a side of it (the three slots stand a quarter turn apart, the player holds the fourth) and bites it on a clock read from the
 * world's tick and its slot. No state of its own. Returns 1 when it was moved here. */
static int pack_mound(CpStageWorld *w,int i,int k){
    const int m=cp_stage_nest_in_hand(w);
    if(m<0)return 0;
    CpStageCreature *e=&w->wild[i];
    const CpStageNest *n=&w->nests.nest[m];
    const float reach=cp_combat_body_radius(&e->profile)+CP_NEST_REACH,d=length(n->x-e->x,n->z-e->z);
    float ux=w->player.x-n->x,uz=w->player.z-n->z;const float l=length(ux,uz);
    if(l<.01f){ux=1;uz=0;}else{ux/=l;uz/=l;}
    const float sx=k==0?-uz:k==1?uz:-ux,sz=k==0?ux:k==1?-ux:-uz;
    const float tx=n->x+sx*reach*.8f,tz=n->z+sz*reach*.8f;
    float jog,run;
    pack_gaits(w,e,&jog,&run);
    const int there=d<=reach;
    if(!there||(w->active<0&&length(tx-e->x,tz-e->z)>1.f)){if(pack_go(w,i,k,tx,tz,there?jog:run,jog)&&!there&&w->pack.timer[k]<30&&++w->pack.timer[k]%10==9)w->pack.path_n[k]=w->pack.path_i[k]=0;}
    else{
        w->pack.path_n[k]=w->pack.path_i[k]=0;w->pack.timer[k]=0;
        walk(w,e,n->x-e->x,n->z-e->z,0,jog);
    }
    if(there&&(w->tick+(uint32_t)(k*CP_NEST_MATE_TICKS/CP_PACK_MAX))%CP_NEST_MATE_TICKS==0)cp_stage_nest_mate_bite(w,i,m);
    return 1;
}
/* Follow, wait or give up. Returns 1 when the companion was moved here, 0 when it runs the ordinary wild loop (it gave up and roams home). */
static int pack_follow(CpStageWorld *w,int i,int k){
    CpStageCreature *e=&w->wild[i];
    CpStagePack *pk=&w->pack;
    const CpStageCreature *p=&w->player;
    const float d=dist(e,p);
    if(pk->mode[k]==CP_PACK_HOME){
        if(d>CP_PACK_RESUME||w->respawn_ticks>0||w->parts.lost)return 0;   /* not while the player is down: it goes home first */
        pk->mode[k]=CP_PACK_FOLLOW;e->returning=0;pk->timer[k]=0;   /* the player is back: it follows again */
    }
    if(d>CP_PACK_GIVE_UP){pack_home(w,k);return 0;}
    if(pack_mound(w,i,k))return 1;
    float jog,run;
    pack_gaits(w,e,&jog,&run);
    const float gap=1.5f*(cp_combat_body_radius(&e->profile)+cp_combat_body_radius(&p->profile));   /* never in the player's way */
    const int moving=e->speed>.05f;
    float tx=e->x,tz=e->z,speed=0;
    if(d>CP_PACK_BAND_MAX||(moving&&d>CP_PACK_BAND_MAX-2.5f)){
        pack_spot(w,k,&tx,&tz);
        speed=d>CP_PACK_CATCHUP?run*CP_STAGE_SPRINT_K:run;   /* A164: the player's own gait is the run now: a companion keeps pace at it and sprints to catch up */
        const float stop=sqrtf(clamp(length(tx-e->x,tz-e->z)-.08f,0,10000)*12);
        if(stop<speed)speed=stop;
    }
    else if(d<gap){
        tx=e->x+(e->x-p->x);tz=e->z+(e->z-p->z);   /* step off the player's line */
        if(tx==e->x&&tz==e->z)tx+=1.f;
        speed=jog;
    }
    else{
        /* standing: keep clear of the other companions */
        for(int j=0;j<CP_PACK_MAX;j++){
            const int o=pk->slot[j];
            if(j==k||o<0||pk->mode[j]==CP_PACK_FIGHT)continue;
            if(dist(e,&w->wild[o])<1.5f*(cp_combat_body_radius(&e->profile)+cp_combat_body_radius(&w->wild[o].profile))){
                tx=e->x+(e->x-w->wild[o].x);tz=e->z+(e->z-w->wild[o].z);
                if(tx==e->x&&tz==e->z)tx+=1.f;   /* exactly on top: the lower slot yields to the right */
                speed=jog;
                break;
            }
        }
    }
    if(speed>0){
        if(pack_go(w,i,k,tx,tz,speed,jog)){
            if(++pk->timer[k]>=150){pack_home(w,k);return 0;}
            if(pk->timer[k]%10==9)pk->path_n[k]=pk->path_i[k]=0;   /* blocked for a second: plan again from here */
        }
        else pk->timer[k]=0;
    }
    else{
        pk->path_n[k]=pk->path_i[k]=0;
        walk(w,e,p->x-e->x,p->z-e->z,0,jog);   /* the body still settles (brake, turn toward the player) */
    }
    return 1;
}
/* One companion's tick outside the wild loop. 1 = handled (the caller skips the ordinary wild AI). */
static int pack_tick(CpStageWorld *w,int i,int k){
    CpStagePack *pk=&w->pack;
    CpStageCreature *e=&w->wild[i];
    switch(pk->mode[k]){
        case CP_PACK_FIGHT:return 1;   /* the fight moves it */
        case CP_PACK_JOIN:{
            if(w->active<0){pk->mode[k]=CP_PACK_FOLLOW;return pack_follow(w,i,k);}
            if(dist(e,&w->player)>CP_PACK_GIVE_UP){pack_home(w,k);return 0;}
            float jog,run;
            pack_gaits(w,e,&jog,&run);
            const CpStageCreature *en=&w->wild[w->active];
            pack_go(w,i,k,en->x,en->z,run,jog);   /* a run at the enemy until its body is inside the arena */
            return 1;
        }
        case CP_PACK_RETREAT:{
            float jog,run;
            pack_gaits(w,e,&jog,&run);
            if(w->active<0||--pk->timer[k]<=0){pk->mode[k]=CP_PACK_FOLLOW;pk->timer[k]=0;return pack_follow(w,i,k);}
            const CpStageCreature *en=&w->wild[w->active];
            float tx=e->x+(e->x-en->x),tz=e->z+(e->z-en->z);
            if(tx==e->x&&tz==e->z)tx+=1.f;
            pack_go(w,i,k,tx,tz,run,jog);
            return 1;
        }
        default:return pack_follow(w,i,k);
    }
}
/* FL2: a survivor of a broken nest runs directly away from the player (turning aside where the ground does not allow it) until
 * cp_stage_nest_step marks it gone. Speed: the sprint Froude number at the body's size (the wild chase speed, 0.6 of it, would need 190 s to run 250 m). */
static void nest_flee(CpStageWorld *w,CpStageCreature *e){
    float dx=e->x-w->player.x,dz=e->z-w->player.z;
    float n=length(dx,dz);
    if(n<.01f){dx=1;dz=0;n=1;}
    dx/=n;dz/=n;
    const float r=cp_combat_body_radius(&e->profile),gg=cp_stage_grip_grade(&e->profile,e->legs);
    static const float C[8]={1.f,.766f,.766f,.174f,.174f,-.5f,-.5f,-1.f},S[8]={0.f,.643f,-.643f,.985f,-.985f,.866f,-.866f,0.f};
    float tx=e->x+dx*6,tz=e->z+dz*6;
    for(int k=0;k<8;k++){
        const float cx=e->x+(dx*C[k]-dz*S[k])*6,cz=e->z+(dx*S[k]+dz*C[k])*6;
        if(walk_ok(w,e->x,e->z,cx,cz,r,gg,gg)){tx=cx;tz=cz;break;}
    }
    const int by_size=e->species<6;
    const float k=w->motion.wild_k*w->motion.jog_k;
    const float jog=by_size?wild_gait(e,w->motion.walk_fr)*k:e->profile.speed;
    const float run=by_size?wild_gait(e,w->motion.sprint_k)*w->motion.jog_k:jog;   /* a sprint at the player's own scale, not the slow wild chase */
    walk(w,e,tx-e->x,tz-e->z,run,jog);
}
static void wild_tick(CpStageWorld *w,int skip,int engage){
    /* Respawn is emitted before AI runs. Keep this clock here so player movement stays independent. */
    for(uint32_t n=0;n<w->ev_total&&n<CP_STAGE_MAX_EVENTS;n++){
        const CpStageEvent *ev=&w->events[(w->ev_total-1-n)%CP_STAGE_MAX_EVENTS];
        if(ev->tick!=w->tick)break;
        if(ev->type==CP_STAGE_EV_RESPAWN)w->grace_until=w->tick+CP_STAGE_GRACE_TICKS;
    }
    for(int i=0;i<w->setup.n;i++){
        CpStageCreature *e=&w->wild[i];
        if(CP_STAGE_SPECIES[e->species].activity==CP_ACT_NOCTURNAL&&!e->dead&&
           (i==w->active||dist(e,&w->player)<=CP_STAGE_WAKE_RADIUS))
            w->wake_until[i]=w->tick+CP_STAGE_WAKE_TICKS;
        if(e->dead&&cp_stage_family(w,i))for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind==CP_NEST_HOME)w->nests.nest[k].members&=~(1u<<i);
        if(e->dead||i==skip)continue;
        if(w->debug_flags&CP_STAGE_FLAG_AI_OFF){
            /* Debug AI_OFF: the wild neither walk, roam (no RNG draw) nor attack; the player can still start a fight. */
            int targeted=(w->order.verb==CP_STAGE_ATTACK&&w->order.target==i+1);
            if(engage&&w->active<0&&!w->cooldown_ticks&&targeted&&dist(&w->player,e)<engage_range(w))start(w,i);   /* the player's own order engages a creature walking home too: it was shoved along instead (play-1128 eef720) */
            continue;
        }
        if(w->fight.used&&w->active>=0){   /* CR-1: a foe in the roster is moved by the combat world; a joiner runs in, a queued one circles the fight */
            const int fk=cp_stage_foe_slot(w,i);
            if(fk>=0){if(w->fight.mode[fk]==CP_FOE_JOINING)foe_walk_in(w,i);continue;}
            if(w->fight.queue>>i&1u){foe_walk_in(w,i);continue;}
        }
        {
            const int pk=cp_stage_pack_slot(w,i);
            if(pk>=0&&pack_tick(w,i,pk)){   /* A108: a companion follows (or fights), it does not roam; the player can still attack it (the bond breaks, today's rule) */
                if(engage&&w->active<0&&!w->cooldown_ticks&&w->order.verb==CP_STAGE_ATTACK&&w->order.target==i+1&&dist(&w->player,e)<engage_range(w))start(w,i);
                continue;
            }
        }
        if(w->nests.used&&cp_stage_nest_fleeing(w,i)){nest_flee(w,e);continue;}   /* FL2: a survivor of a broken nest runs for good */
        if(cp_stage_song_holds(w,i)){   /* a song duel (loop lab and the open world): the creature that is sung to stops, faces you and stays; one outside the ring walks in to it */
            float jog,run;pack_gaits(w,e,&jog,&run);
            const float px=w->player.x,pz=w->player.z;
            const int pull=cp_stage_song_pull(w,i)&&walk_ok(w,e->x,e->z,px,pz,cp_combat_body_radius(&e->profile),cp_stage_grip_grade(&e->profile,e->legs),cp_stage_grip_grade(&e->profile,e->legs));
            walk(w,e,px-e->x,pz-e->z,pull?jog:0,jog);
            continue;
        }
        {float tx,tz;if(cp_stage_raid_motion(w,i,&tx,&tz)){
            float jog,run;pack_gaits(w,e,&jog,&run);
            if(cp_stage_raid_carries(w,i))run*=CP_RAID_CARRY_K;
            if(cp_stage_raid_spines(w,i))run*=CP_SPINES_RUN_K;
            /* Same planner as the pack, with a waypoint in the creature's existing
             * roam goal. Replan only at a waypoint or every 20 ticks [S, raid e2e]. */
            CpSteerBody body;cp_steer_creature(&w->motion,e,&body);
            const float r=cp_combat_body_radius(&e->profile),grip=cp_stage_grip_grade(&e->profile,e->legs);
            float gx=tx,gz=tz;
            if(!walk_ok(w,e->x,e->z,tx,tz,r,body.climb,grip)){
                if(--e->roam_ticks<=0||length(e->goal_x-e->x,e->goal_z-e->z)<1.f){
                    float pp[CP_STAGE_MAX_PATH][2],len=0;int n=0;
                    if(!plan_core(w,e->x,e->z,r,body.climb,grip,tx,tz,pp,&n,&len)&&n){e->goal_x=pp[0][0];e->goal_z=pp[0][1];}
                    else{e->goal_x=e->x;e->goal_z=e->z;}
                    e->roam_ticks=20;
                }
                gx=e->goal_x;gz=e->goal_z;
            }
            walk(w,e,gx-e->x,gz-e->z,run,jog);
            int targeted=w->order.verb==CP_STAGE_ATTACK&&w->order.target==i+1;
            /* A263.2: a scout with the egg does not turn to fight because somebody 20 m behind it means to bite: it has to be caught */
            const float near=cp_stage_raid_carries(w,i)?fminf(engage_range(w),CP_RAID_GRAB_M):engage_range(w);
            if(targeted&&engage&&w->active<0&&!w->cooldown_ticks&&dist(&w->player,e)<near)start(w,i);
            else if(engage&&w->active<0&&!w->cooldown_ticks&&cp_stage_raid_spines(w,i)&&dist(&w->player,e)<CP_SPINES_BITE_M)start(w,i);   /* A265.4: this one comes for the player */
            continue;
        }}
        {float tx,tz;if(cp_stage_grazer_motion(w,i,&tx,&tz)){
            const float dx=tx-e->x,dz=tz-e->z,d=length(dx,dz);
            float jog,run;pack_gaits(w,e,&jog,&run);
            /* FL4 starting return walk 2 m/s: 35 m / 20 s plus turning;
             * checked by test_nest's home-within-400-ticks test. */
            const int scattering=w->nests.nest[cp_stage_grazer_nest(w,i)].scatter_t>0;
            float speed=scattering?run:fmaxf(jog,2.f*species_factor(e->species));
            speed=d>.2f?fminf(speed,sqrtf(fmaxf(0,d-.1f)*12.f)):0;
            walk(w,e,dx,dz,speed,jog); /* settle to idle at the goal, including a waiting leader */
            continue;
        }}
        if(cp_stage_family(w,i)){
            const float dx=e->home_x-e->x,dz=e->home_z-e->z,d=length(dx,dz);
            float jog,run;pack_gaits(w,e,&jog,&run);
            walk(w,e,dx,dz,d>.6f?fminf(fmaxf(jog,2.f*species_factor(e->species)),d/CP_STAGE_DT):0,jog);
            continue;
        }
        if(cp_stage_creature_hidden(w,i))continue;   /* asleep by day (W8): it neither walks nor engages */
        const CpStageSpecies *s=&CP_STAGE_SPECIES[e->species];
        float d=dist(e,&w->player),tx=e->goal_x,tz=e->goal_z;
        if(--e->roam_ticks<=0){
            /* Exactly three draws for every roam decision, even while reacting. */float rx=cp_rng_f(&w->roam_rng)*2-1,rz=cp_rng_f(&w->roam_rng)*2-1;
            uint32_t duration=cp_rng_u32(&w->roam_rng);
            float n=length(rx,rz);
            if(n>1){
                rx/=n;
                rz/=n;
            }
            e->goal_x=e->home_x+rx*s->roam;
            e->goal_z=e->home_z+rz*s->roam;
            e->roam_ticks=40+(int)(duration%61);
            if(w->setup.terrain==CP_STAGE_FIELD&&!walk_ok(w,e->x,e->z,e->goal_x,e->goal_z,cp_combat_body_radius(&e->profile),cp_stage_grip_grade(&e->profile,e->legs),cp_stage_grip_grade(&e->profile,e->legs))){
                /* only reachable roam goals (a cheap straight check): otherwise stay where it is */
                e->goal_x=e->x;
                e->goal_z=e->z;
            }
            tx=e->goal_x;
            tz=e->goal_z;
        }
        /* Loop tuning 1: a timid creature flees only while it is within CP_STAGE_FLEE_LEASH of its home. Without the leash a Zanco ran 394 m with
         * the player trailing at 9 m for 330 s (the sprint lasts 10 s, then the jog cannot close the gap): measured dead stretch 326 s; with it, 35-44 s.
         * Stateless (the home position is already in the snapshot), so no snapshot bump. Starting value, checked by `make godot-loop-score`. */
        const int timid_flee=s->temperament==CP_STAGE_TIMID&&(cp_stage_grazer_nest(w,i)<0?d<s->sight*.5f:((cp_stage_player_runs(w)||w->order.sprint)&&d<10.f))&&length(e->x-e->home_x,e->z-e->home_z)<CP_STAGE_FLEE_LEASH;
        int hostile=cp_stage_social_hostile(w,i);   /* the temperament rule, minus what the social layer pacifies */
        if(e->returning){
            tx=e->home_x;
            tz=e->home_z;
        }
        else if(hostile){
            tx=w->player.x;
            tz=w->player.z;
        }
        else if(cp_stage_social_leaving(w,i)){
            tx=e->x+(e->x-w->player.x);
            tz=e->z+(e->z-w->player.z);
        }
        else if(timid_flee){
            tx=e->x+(e->x-w->player.x);
            tz=e->z+(e->z-w->player.z);
        }
        /* species >= 6 (star, slug, radial) keep their own authored speeds; the daytime and night bodies follow the Froude law */
        const int by_size=e->species<6;
        const float k=w->motion.wild_k*w->motion.jog_k;
        float jog=by_size?wild_gait(e,w->motion.walk_fr)*k:e->profile.speed*w->motion.jog_k,espeed=jog;
        /* chasing or fleeing is a run; roaming, returning home and hunkering are walks */
        if(by_size&&!e->returning&&(hostile||cp_stage_social_leaving(w,i)||timid_flee))espeed=wild_gait(e,CP_STAGE_WILD_RUN_FR)*k;
        /* A star probes slowly on tube feet, and rows at full speed when driven off or provoked. */
        if(e->species==6&&!hostile&&!e->returning&&!cp_stage_social_leaving(w,i))espeed=.3f*w->motion.jog_k;
        if(cp_stage_song_arrived(w,i))espeed=0;   /* a walk-off or a scare ends at its distance and waits there */
        if(length(tx-e->x,tz-e->z)<.4f||(cp_stage_creature_hunkered(w,i)&&!hostile))espeed=0;   /* hunkered: curled up in the noon light */
        if(!walk_ok(w,e->x,e->z,tx,tz,cp_combat_body_radius(&e->profile),cp_stage_grip_grade(&e->profile,e->legs),cp_stage_grip_grade(&e->profile,e->legs)))espeed=0;
        walk(w,e,tx-e->x,tz-e->z,espeed,jog);
        if(e->returning&&length(e->x-e->home_x,e->z-e->home_z)<.6f)e->returning=0;
        int targeted=(w->order.verb==CP_STAGE_ATTACK&&w->order.target==i+1);
        if(engage&&w->active<0&&!w->cooldown_ticks&&(((hostile&&!cp_stage_social_shielded(w,i)&&!e->returning))||targeted)&&dist(&w->player,e)<(targeted?engage_range(w):5.5f))start(w,i);   /* a returning creature does not start fights, but the player's order engages it (play-1128 eef720) */
    }
}
/* A243.2 (starting values in world.h): the player's health returns out of a fight. A fight resets the calm; after CP_HEAL_CALM_TICKS without one, 1 hp every
 * CP_HEAL_PERIOD_TICKS up to CP_HEAL_CAP of the maximum. Not while down (respawn restores hp), not while engaged. */
static void heal_step(CpStageWorld *w){
    if(w->active>=0){w->heal_t=CP_HEAL_CALM_TICKS;return;}
    if(w->respawn_ticks>0||w->parts.lost||w->player.hp<=0)return;
    if(w->heal_t>0){w->heal_t--;return;}
    if(w->heal_t<0){w->heal_t++;return;}
    const float cap=CP_HEAL_CAP*w->player.profile.hp;
    if(w->player.hp<cap){
        w->player.hp=w->player.hp+1.f>cap?cap:w->player.hp+1.f;
        w->heal_t=-(CP_HEAL_PERIOD_TICKS-1);
    }
}
uint64_t cp_stage_step(CpStageWorld *w,const CpStageInput *input){
    if(w->parts.lost)return w->hash=cp_stage_hash(w);
    int32_t lineage_x=(int32_t)(w->player.x*100),lineage_z=(int32_t)(w->player.z*100);
    int run_moved=0;
    int skip=w->active,engage=w->active<0&&w->respawn_ticks==0&&!w->falling;
    const uint32_t chase_in=chase_inside(w);   /* A277 */
    w->accepted[0]=w->accepted[1]=0;
    w->combat.n_ev=0;
    w->blocked_reason=0;
    w->blocked_x=w->blocked_z=0;
    /* last_error is the result of the last command and stays until the next one (a step with no input keeps it) */
    if(input)cp_stage_order(w,input);
    if(w->nests.used)cp_stage_grazer_danger(w);
    int following=0,nest_bite=-1;
    if(w->active>=0){w->running=CP_GAIT_RUN;fight(w);}
    else if(w->respawn_ticks>0){
        if(--w->respawn_ticks==0){
            ev_push(w,CP_STAGE_EV_RESPAWN,0,0,-1,0,w->setup.nest_x,w->setup.nest_z);
            w->player.x=w->setup.nest_x;
            w->player.z=w->setup.nest_z;
            w->player.hp=w->player.profile.hp;
            w->player.stamina=w->player.profile.stamina;
            w->player.speed=0;
            if(w->setup.pointer&&w->pack.used)pack_return(w);
        }
    }
    else if(w->falling){fall_tick(w);}
    else{
        CpStageInput *a=&w->order;
        walk_leave=1;   /* A243.3: reset below, at the end of this branch */
        float dx=0,dz=0,remaining=10000;
        if(a->verb==CP_STAGE_HEADING){
            dx=a->hx/32767.f;
            dz=a->hz/32767.f;
        }
        else if(a->verb==CP_STAGE_GO||a->verb==CP_STAGE_GO_NEST){
            const float gx=a->verb==CP_STAGE_GO?a->x:w->setup.nest_x,gz=a->verb==CP_STAGE_GO?a->z:w->setup.nest_z;
            if(w->n_path>0){
                /* follow the planned waypoints: take the next one when this one is reached, or when the next one is
                 * already in a clear line and this one is near (so corners are cut where the ground allows) */
                const float pr=cp_combat_body_radius(&w->player.profile);
                while(w->path_i<w->n_path-1){
                    const float *wp=w->path[w->path_i],*nx=w->path[w->path_i+1];
                    const float d=length(wp[0]-w->player.x,wp[1]-w->player.z);
                    const float look=w->motion.look_min+w->motion.look_k*w->player.speed;
                    const int passed=(w->player.x-wp[0])*(nx[0]-wp[0])+(w->player.z-wp[1])*(nx[1]-wp[1])>0;
                    if(d<1.5f||((d<(look>8?look:8)||passed)&&walk_ok(w,w->player.x,w->player.z,nx[0],nx[1],pr,player_climb(w),cp_stage_grip_grade(&w->player.profile,w->player.legs))))w->path_i++;
                    else break;
                }
                const float *wp=w->path[w->path_i];
                dx=wp[0]-w->player.x;
                dz=wp[1]-w->player.z;
                remaining=length(dx,dz);
                const float wdx=dx,wdz=dz;
                {
                    /* pure pursuit: steer at the point `look` metres ahead on the path, so corners become arcs */
                    float cx,cz;
                    cp_steer_carrot((const float (*)[2])w->path,w->n_path,w->path_i,w->player.x,w->player.z,w->motion.look_min+w->motion.look_k*w->player.speed,&cx,&cz);
                    if(walk_ok(w,w->player.x,w->player.z,cx,cz,cp_combat_body_radius(&w->player.profile),player_climb(w),cp_stage_grip_grade(&w->player.profile,w->player.legs))){
                        dx=cx-w->player.x;
                        dz=cz-w->player.z;
                    }
                }
                for(int k=w->path_i;k<w->n_path-1;k++)remaining+=length(w->path[k+1][0]-w->path[k][0],w->path[k+1][1]-w->path[k][1]);
                following=1;
                if(w->path_i==w->n_path-1&&length(wdx,wdz)<.16f){
                    dx=dz=0;
                    if(length(w->path_goal_x-wp[0],w->path_goal_z-wp[1])>.5f){
                        /* the stored waypoints ran out before the goal (more than 64 corners): plan the rest */
                        following=0;
                        if(plan_path(w,gx,gz)){
                            ev_push(w,CP_STAGE_EV_PATH_FAILED,0,0,-1,CP_STAGE_BLOCK_UNREACHABLE,gx,gz);
                            w->last_error=-4;
                            w->blocked_reason=CP_STAGE_BLOCK_UNREACHABLE;
                            w->blocked_x=gx;w->blocked_z=gz;
                            w->order=(CpStageInput){
                                0
                            };
                            path_clear(w);
                        }
                    }
                    else{
                        ev_push(w,CP_STAGE_EV_ARRIVED,0,0,-1,0,w->player.x,w->player.z);
                        w->order=(CpStageInput){
                            0
                        };
                        path_clear(w);
                        following=0;
                    }
                }
            }
            else{
                dx=gx-w->player.x;
                dz=gz-w->player.z;
                remaining=length(dx,dz);
                if(remaining<.16f){
                    ev_push(w,CP_STAGE_EV_ARRIVED,0,0,-1,0,w->player.x,w->player.z);
                    w->order=(CpStageInput){
                        0
                    };
                    dx=dz=0;
                }
            }
        }
        else if(a->verb==CP_STAGE_ATTACK&&a->target>=CP_NEST_ID){
            const int nk=cp_stage_nest_of_target(w,a->target);
            if(nk<0||!cp_stage_nest_targetable(w,nk))w->order=(CpStageInput){0};
            else{
                const CpStageNest *nn=&w->nests.nest[nk];
                dx=nn->x-w->player.x;
                dz=nn->z-w->player.z;
                remaining=length(dx,dz)-cp_stage_nest_reach(w);
                if(remaining<=.1f){dx=dz=0;remaining=0;nest_bite=nk;}
            }
        }
        else if(a->verb==CP_STAGE_ATTACK||a->verb==CP_STAGE_APPROACH){
            CpStageCreature *t=&w->wild[a->target-1];
            if(t->dead)w->order=(CpStageInput){
                0
            };
            else{
                dx=t->x-w->player.x;
                dz=t->z-w->player.z;
                remaining=length(dx,dz);
                if(a->verb==CP_STAGE_APPROACH&&remaining<cp_combat_body_radius(&t->profile)+cp_combat_body_radius(&w->player.profile)+CB_APPROACH_GAP){
                    dx=dz=0;
                    w->order=(CpStageInput){
                        0
                    };
                }
            }
        }
        else if(a->verb>=CP_STAGE_BEFRIEND&&a->verb<=CP_STAGE_EAT){
            /* social verbs: walk into range, then stand still while performing (observe never moves) */
            if(a->target>=1&&a->target<=w->setup.n&&(a->verb==CP_STAGE_EAT||!creature_is_dead(&w->wild[a->target-1]))&&a->verb!=CP_STAGE_OBSERVE){
                const CpStageCreature *t=&w->wild[a->target-1];
                dx=t->x-w->player.x;
                dz=t->z-w->player.z;
                remaining=length(dx,dz);
                if(w->social.act_verb||remaining<=cp_stage_social_reach(w,a)){
                    dx=dz=0;
                    remaining=0;
                }
            }
        }
        else if(a->verb==CP_STAGE_FLEE){
            int nearest=-1;
            float d=100000;
            for(int i=0;i<w->setup.n;i++)if(!w->wild[i].dead&&dist(&w->player,&w->wild[i])<d){
                nearest=i;
                d=dist(&w->player,&w->wild[i]);
            }
            if(nearest>=0&&d<30){
                dx=w->player.x-w->wild[nearest].x;
                dz=w->player.z-w->wild[nearest].z;
            }
        }
        int sprint=(a->sprint||a->verb==CP_STAGE_FLEE)&&length(dx,dz)>0&&w->player.stamina>2;
        const float slow=w->motion.jog_k*(1.f-w->recipes.mineral*.003f);
        float jog=gait_speed(&w->player.profile,w->motion.walk_fr)*slow;
        /* A138: the walk-in to a charge is a run (the charge is a gallop at the target, not a stroll). It is paid like running, from the
         * run bar: it starts with the bar at the running threshold (150) and goes on, without a flag, while the body is still above
         * walking speed and the bar lasts; an empty bar walks. The latch is the speed itself, so the snapshot does not change. */
        const float run_v=gait_speed(&w->player.profile,w->motion.sprint_k)*slow;
        const int charge=a->verb==CP_STAGE_ATTACK&&a->move==CB_CHARGE&&w->running!=CP_GAIT_SPRINT&&length(dx,dz)>0&&
            (w->run_stamina>=150||(w->run_stamina>0&&w->player.speed>run_v*1.2f));   /* the latch is the speed itself: above the run gait means sprinting */
        /* CP_STAGE_VERSION 5: run is the default gait, Shift (the sprint latch) is run x CP_STAGE_SPRINT_K, Alt is the walk (the old default).
         * The order's sprint flag and a charge's walk-in are sprints too. */
        float speed=(w->running==CP_GAIT_SPRINT||sprint||charge)?run_v*CP_STAGE_SPRINT_K:(w->running==CP_GAIT_WALK?jog:run_v),stop=sqrtf(clamp(remaining-.08f,0,10000)*12);
        if(following){
            /* a big fast body slows for the bends, ramps and the end of a planned path (cp_steer_path_speed); the stop uses its real brake */
            CpSteerBody pb;cp_steer_creature(&w->motion,&w->player,&pb);
            const float stop2=sqrtf(clamp(remaining-.08f,0,10000)*1.6f*pb.brk);
            if(stop2<stop)stop=stop2;
            speed=cp_steer_path_speed(&pb,(const float (*)[2])w->path,w->n_path,w->path_i,w->player.x,w->player.z,w->player.fx,w->player.fz,w->motion.look_min+w->motion.look_k*w->player.speed,speed,jog);
        }
        if(stop<speed)speed=stop;
        walk(w,&w->player,dx,dz,speed,jog);
        if(nest_bite>=0&&engage){
            const int def=cp_stage_nest_bite(w,nest_bite);
            if(def!=-1){
                w->order=(CpStageInput){0};
                if(def>=0&&!w->cooldown_ticks){start(w,def);if(w->active>=0)skip=w->active;}
            }
        }
        if((w->running==CP_GAIT_SPRINT||charge)&&length(dx,dz)>0&&w->player.speed>.01f){
            run_moved=1;
            w->run_stamina-=10;
            if(w->run_stamina<=0){w->run_stamina=0;w->running=CP_GAIT_RUN;}
        }

        if(following&&w->falling){
            ev_push(w,CP_STAGE_EV_PATH_FAILED,0,0,-1,CP_STAGE_BLOCK_UNREACHABLE,w->order.x,w->order.z);
            w->last_error=-4;w->order=(CpStageInput){0};path_clear(w);following=0;
        }
        if(following){
            if(w->blocked_reason)w->blocked_ticks++;
            else w->blocked_ticks=0;
            if(w->blocked_ticks>=10){
                /* blocked for a second: plan again from where we stand; give up after four tries */
                const float gx=w->order.verb==CP_STAGE_GO?w->order.x:w->setup.nest_x,gz=w->order.verb==CP_STAGE_GO?w->order.z:w->setup.nest_z;
                const int tries=w->replans+1;
                if(tries>4||plan_path(w,gx,gz)){
                    ev_push(w,CP_STAGE_EV_PATH_FAILED,0,0,-1,CP_STAGE_BLOCK_UNREACHABLE,gx,gz);
                    w->blocked_reason=CP_STAGE_BLOCK_UNREACHABLE;
                    w->blocked_x=gx;
                    w->blocked_z=gz;
                    w->last_error=-4;
                    w->order=(CpStageInput){
                        0
                    };
                    path_clear(w);
                }
                else w->replans=tries;
            }
        }
        w->player.stamina=clamp(w->player.stamina+(sprint?-1.4f:1),0,w->player.profile.stamina);
        if(w->cooldown_ticks>0)w->cooldown_ticks--;
        walk_leave=0;
    }
    heal_step(w);
    if(w->jump_cd>0)w->jump_cd--;
    if(!run_moved&&w->run_stamina<1000){w->run_stamina+=5;if(w->run_stamina>1000)w->run_stamina=1000;}
    if(w->falling||w->respawn_ticks||w->parts.lost)engage=0;
    cp_stage_social_step(w);
    cp_stage_parts_step(w);
    cp_stage_recipes_step(w);
    cp_stage_dig_step(w);
    cp_stage_secrets_step(w);
    if(w->nests.used)cp_stage_nest_step(w);
    cp_stage_song_step(w);
    if(w->active>=0)engage=0;
    wild_tick(w,skip,engage);
    bodies_separate(w);
    chase_line(w,chase_in);
    giant_step(w);
    cp_stage_lineage_tick(w,lineage_x,lineage_z);
    if(w->debug_flags&CP_STAGE_FLAG_INF_STAMINA){   /* debug: never tired (run bar, move stamina, the fight's creature); hp is not touched */
        w->player.stamina=w->player.profile.stamina;
        w->run_stamina=1000;
        if(w->active>=0)w->combat.c[0].stamina=w->player.profile.stamina;
    }
    w->tick++;
    w->clock=(w->clock+1)%CP_STAGE_DAY_TICKS;
    return w->hash=cp_stage_hash(w);
}
/* Canonical FNV-1a, explicit LE fields, signed-zero canonicalisation. */
static void u32(uint64_t *h,uint32_t v){
    for(int i=0;i<4;i++){
        *h^=(uint8_t)(v>>(8*i));
        *h*=1099511628211ULL;
    }
}
static void fl(uint64_t *h,float v){
    uint32_t bits=0;
    if(v!=0)memcpy(&bits,&v,4);
    u32(h,bits);
}
static void prof(uint64_t *h,const CpCombatProfile *p){
    u32(h,p->mouth);
    u32(h,p->charge);
    u32(h,p->spit);
    u32(h,p->tail);
    u32(h,p->guard);
    fl(h,p->hp);
    fl(h,p->stamina);
    fl(h,p->speed);
    u32(h,p->radius_cm);
    int extra=p->carnivore;for(int k=0;k<8;k++)extra|=p->extra[k];
    if(extra){u32(h,0x43325052);for(int k=0;k<8;k++)u32(h,p->extra[k]);u32(h,p->carnivore);}
    if(p->fire){u32(h,0x46495245);u32(h,p->fire);}
    if(p->grip_traits||p->grip_legs){u32(h,0x47524950);u32(h,p->grip_traits);u32(h,p->grip_legs);}
}
static void ent(uint64_t *h,const CpStageCreature *c){
    fl(h,c->x);
    fl(h,c->z);
    fl(h,c->fx);
    fl(h,c->fz);
    fl(h,c->hp);
    fl(h,c->stamina);
    fl(h,c->speed);
    fl(h,c->acceleration);
    fl(h,c->turn_rate);
    fl(h,c->home_x);
    fl(h,c->home_z);
    fl(h,c->goal_x);
    fl(h,c->goal_z);
    u32(h,c->species);
    u32(h,c->dead);
    u32(h,c->pivot);
    u32(h,c->returning);
    u32(h,c->roam_ticks);
    prof(h,&c->profile);
    fl(h,c->omega);
    u32(h,c->legs);
    u32(h,c->sliding);
    if(c->slip_air){u32(h,0x534c4950);u32(h,c->slip_air);u32(h,c->slip_y);u32(h,c->slip_v);u32(h,c->slip_start);u32(h,c->slip_dx);u32(h,c->slip_dz);}
}
uint64_t cp_stage_hash(const CpStageWorld *w){
    uint64_t h=14695981039346656037ULL;
    const CpStageSetup *s=&w->setup;
    u32(&h,CP_STAGE_HASH_VERSION);
    if(s->multi){u32(&h,0x4d554c54u);u32(&h,(uint32_t)s->multi);for(int i=0;i<s->n;i++)u32(&h,s->group[i]);}   /* CR-1: only a multi-fighter setup writes these */
    u32(&h,s->seed);
    u32(&h,s->terrain_seed);
    u32(&h,s->terrain);
    u32(&h,s->n);
    u32(&h,s->n_obstacles);
    if(s->n_family){u32(&h,0x46414d37);u32(&h,s->n_family);for(int j=0;j<s->n_family;j++){fl(&h,s->family[j].x);fl(&h,s->family[j].z);}}
    fl(&h,s->nest_x);
    fl(&h,s->nest_z);
    fl(&h,s->flat_height);
    fl(&h,s->water_x);
    fl(&h,s->water_z);
    fl(&h,s->water_radius);
    prof(&h,&s->player);
    for(int i=0;i<s->n;i++){
        const CpStageSpawn *c=&s->wild[i];
        fl(&h,c->x);
        fl(&h,c->z);
        fl(&h,c->home_x);
        fl(&h,c->home_z);
        u32(&h,c->species);
        u32(&h,c->bot);
        prof(&h,&c->profile);
    }
    for(int i=0;i<s->n_obstacles;i++){
        fl(&h,s->obstacles[i].x);
        fl(&h,s->obstacles[i].z);
        fl(&h,s->obstacles[i].r);
        u32(&h,s->obstacles[i].type);
    }
    u32(&h,w->tick);
    u32(&h,w->clock);
    for(int i=0;i<4;i++){
        u32(&h,w->spawn_rng.s[i]);
        u32(&h,w->roam_rng.s[i]);
        u32(&h,w->bot.rng.s[i]);
    }
    ent(&h,&w->player);
    for(int i=0;i<s->n;i++)ent(&h,&w->wild[i]);
    u32(&h,w->order.verb);
    u32(&h,w->order.target);
    u32(&h,w->order.move);
    u32(&h,w->order.dir);
    u32(&h,w->order.sprint);
    u32(&h,(uint16_t)w->order.hx);
    u32(&h,(uint16_t)w->order.hz);
    fl(&h,w->order.x);
    fl(&h,w->order.z);
    u32(&h,w->active);
    u32(&h,w->started);
    u32(&h,w->outcome);
    u32(&h,w->respawn_ticks);
    u32(&h,w->cooldown_ticks);
    if(w->heal_t)u32(&h,(uint32_t)w->heal_t);   /* A243.2 */
    fl(&h,w->arena_x);
    fl(&h,w->arena_z);
    u32(&h,w->bot.kind);
    u32(&h,w->bot.spam_move);
    u32(&h,w->bot.delay);
    u32(&h,w->bot.reaction);
    u32(&h,w->bot.ranged_commit);
    u32(&h,w->bot.timer);
    u32(&h,w->bot.sidestep_first);u32(&h,w->bot.stalk_t);u32(&h,w->bot.stalk_sw);u32(&h,w->bot.stalk_dir);
    u32(&h,w->bot.fo_atk);u32(&h,w->bot.side_st);u32(&h,w->bot.side_t);u32(&h,w->bot.patience_lo);u32(&h,w->bot.patience_n);
    if(w->started){
        uint64_t combat=cp_combat_hash(&w->combat);
        u32(&h,(uint32_t)combat);
        u32(&h,(uint32_t)(combat>>32));
    }
    /* DT0 state is folded in only when it differs from the default, so the committed golden logs and
     * every analytic/flat run keep their hashes. */
    if(memcmp(&w->motion,&CP_STAGE_MOTION,sizeof w->motion)){
        const float *m=(const float *)&w->motion;
        for(unsigned i=0;i<offsetof(CpStageMotion,walk_fr)/sizeof *m;i++)fl(&h,m[i]);
        if(w->motion.walk_fr!=CP_STAGE_MOTION.walk_fr)fl(&h,w->motion.walk_fr);   /* newer than the goldens: folded only when tuned */
    }
    if(w->debug_flags)u32(&h,(uint32_t)w->debug_flags);
    if(!cp_combat_loadout_is_default(&w->loadout,&w->player.profile)){
        for(int i=0;i<CB_LOADOUT_SLOTS;i++)u32(&h,(uint32_t)(uint8_t)w->loadout.slot[i]);
        u32(&h,(uint32_t)(uint8_t)w->loadout.sig_slot);
    }
    if(w->n_path>0){
        u32(&h,(uint32_t)w->n_path);
        u32(&h,(uint32_t)w->path_i);
        u32(&h,(uint32_t)w->blocked_ticks);
        u32(&h,(uint32_t)w->replans);
        fl(&h,w->path_goal_x);
        fl(&h,w->path_goal_z);
        for(int i=0;i<w->n_path;i++){
            fl(&h,w->path[i][0]);
            fl(&h,w->path[i][1]);
        }
    }
    if(w->running||w->run_stamina!=1000||w->falling){
        u32(&h,0x52554e46);u32(&h,w->running);u32(&h,w->run_stamina);u32(&h,w->falling);
        u32(&h,w->fall_y_mm);u32(&h,w->fall_v_mm_s);u32(&h,w->fall_start_mm);
        u32(&h,w->fall_dx_mm);u32(&h,w->fall_dz_mm);
    }
    if(w->jumping||w->jump_cd){u32(&h,0x4a554d50);u32(&h,w->jumping);u32(&h,w->jump_cd);}
    if(w->recipes.used){uint64_t rh=cp_stage_recipes_hash(w);u32(&h,(uint32_t)rh);u32(&h,(uint32_t)(rh>>32));}
    if(w->dig.used){uint64_t dh=cp_stage_dig_hash(w);u32(&h,0x44494731);u32(&h,(uint32_t)dh);u32(&h,(uint32_t)(dh>>32));}
    if(w->secrets.on||w->secrets.cave_on){uint64_t sh=cp_stage_secrets_hash(w);u32(&h,(uint32_t)sh);u32(&h,(uint32_t)(sh>>32));}
    if(w->parts.used){uint64_t ph=cp_stage_parts_hash(w);u32(&h,(uint32_t)ph);u32(&h,(uint32_t)(ph>>32));}
    if(w->social.used){
        const uint64_t sh=cp_stage_social_hash(w);
        u32(&h,(uint32_t)sh);
        u32(&h,(uint32_t)(sh>>32));
    }
    if(s->terrain==CP_STAGE_FIELD){
        u32(&h,(uint32_t)w->field_hash);
        u32(&h,(uint32_t)(w->field_hash>>32));
    }
    if(w->ledger.enabled){uint64_t lh=cp_ledger_hash(&w->ledger);u32(&h,(uint32_t)lh);u32(&h,(uint32_t)(lh>>32));uint64_t ah=cp_stage_ancestry_hash(w);u32(&h,(uint32_t)ah);u32(&h,(uint32_t)(ah>>32));}
    if(w->grace_until){u32(&h,0x47524143u);u32(&h,w->grace_until);}
    for(int i=0;i<s->n;i++)if(w->wake_until[i]){u32(&h,0x57414b45u+(uint32_t)i);u32(&h,w->wake_until[i]);}
    if(w->pack.used){const uint64_t kh=cp_stage_pack_hash(w);u32(&h,(uint32_t)kh);u32(&h,(uint32_t)(kh>>32));}   /* A108: only once a bond entered the pack */
    if(w->nests.used){const uint64_t nh=cp_stage_nest_hash(w);u32(&h,(uint32_t)nh);u32(&h,(uint32_t)(nh>>32));}   /* FL2: only with nests in the setup */
    if(w->song.used){const uint64_t sh=cp_stage_song_hash(w);u32(&h,(uint32_t)sh);u32(&h,(uint32_t)(sh>>32));}   /* loop lab: only once a NOTE input was accepted */
    if(w->fight.used){const uint64_t fh=cp_stage_fight_hash(w);u32(&h,(uint32_t)fh);u32(&h,(uint32_t)(fh>>32));}   /* CR-1: only while a multi-fighter fight runs */
    if(w->setup.pointer){const uint64_t ph=cp_stage_pointer_hash(w);u32(&h,0x504f494eu);u32(&h,(uint32_t)ph);u32(&h,(uint32_t)(ph>>32));}   /* A232: only with the pointer fight on in the setup */
    return h;
}
uint16_t cp_stage_known_moves(const CpStageWorld *w){
    /* learning by observing (A21 section 4, A22): moves of completed observe chains are OR-ed in */
    return (uint16_t)(cp_combat_known_default(&w->player.profile)|(uint16_t)w->social.learned|(cp_stage_recipe_ready(w)?(1u<<CB_SPINE_VOLLEY):0));
}
static int parse_text(const char *text,CpStageInput *out){
    CpStageInput a={
        0
    };
    char extra,move_name[32];
    if(sscanf(text,"inspect #%d %c",&a.target,&extra)==1){a.verb=CP_STAGE_INSPECT;*out=a;return 0;}
    if(text&&strcmp(text,"lock")==0){a.verb=CP_STAGE_LOCK;*out=a;return 0;}   /* CR-1: the next foe of a multi-fighter fight */
    if(sscanf(text,"lock #%d %c",&a.target,&extra)==1){a.verb=CP_STAGE_LOCK;*out=a;return 0;}
    if(text&&strcmp(text,"dig")==0){a.verb=CP_STAGE_DIG;*out=a;return 0;}
    {int lvl=0,hxx=0,hzz=0;if(sscanf(text,"dash %d %d %d %c",&hxx,&hzz,&lvl,&extra)==3||(lvl=0,sscanf(text,"dash %d %d %c",&hxx,&hzz,&extra)==2)){if(hxx<-32767||hxx>32767||hzz<-32767||hzz>32767)return -1;a.verb=CP_STAGE_DASH;a.hx=(int16_t)hxx;a.hz=(int16_t)hzz;a.dir=lvl;*out=a;return 0;}}   /* A232: "dash hx hz [level]" = verb 25, hx hz as the HEADING verb (int16 world direction) */
    const char *buy[]={"buy_part ","buy_level ","buy_tier "};
    for(int k=0;k<3;k++)if(!strncmp(text,buy[k],strlen(buy[k]))){
        if(sscanf(text+strlen(buy[k]),"%31s %c",move_name,&extra)!=1)return -1;
        a.target=cp_stage_part_id(move_name);if(a.target<0)return -1;a.verb=CP_STAGE_BUY_PART+k;*out=a;return 0;
    }
    float deg;
    int rc=0;
    if(!text)return -1;
    if(strcmp(text,"wait")==0)a.verb=CP_STAGE_WAIT;
    else if(strcmp(text,"go_nest")==0)a.verb=CP_STAGE_GO_NEST;
    else if(strcmp(text,"flee")==0)a.verb=CP_STAGE_FLEE;
    else if(sscanf(text,"go %f,%f %c",&a.x,&a.z,&extra)==2||sscanf(text,"go %f %f %c",&a.x,&a.z,&extra)==2)a.verb=CP_STAGE_GO;
    else if(sscanf(text,"approach #%d %c",&a.target,&extra)==1)a.verb=CP_STAGE_APPROACH;
    else if(sscanf(text,"attack #%d %31s %c",&a.target,move_name,&extra)==2||(sscanf(text,"attack #%d %31s hold %c",&a.target,move_name,&extra)==2&&(a.dir=1))){
        a.verb=CP_STAGE_ATTACK;
        a.move=-1;
        for(int i=0;i<CB_MOVE_COUNT;i++)if(strcasecmp(move_name,cp_combat_move_name(i))==0)a.move=i;
        if(a.move<0){
            char *end;
            long value=strtol(move_name,&end,10);
            if(*move_name&&!*end&&value>=0&&value<CB_MOVE_COUNT)a.move=(int)value;
        }
        if(a.move<0){rc=-6;goto done;}
    }
    else if(sscanf(text,"recruit #%d %c",&a.target,&extra)==1){a.verb=CP_STAGE_RECRUIT;}
    else if(sscanf(text,"note %d %d %c",&a.move,&a.dir,&extra)==2){a.verb=CP_STAGE_NOTE;}
    else if(strcmp(text,"song on")==0||strcmp(text,"song off")==0){a.verb=CP_STAGE_NOTE;a.move=-1;a.dir=text[6]=='n'?1:0;}
    else if(sscanf(text,"songhelp %d %c",&a.dir,&extra)==1){a.verb=CP_STAGE_NOTE;a.move=-2;}
    else if(sscanf(text,"loadout %d %31s %c",&a.target,move_name,&extra)==2){
        a.verb=CP_STAGE_LOADOUT;
        a.move=-2;
        if(strcasecmp(move_name,"none")==0||strcasecmp(move_name,"empty")==0||strcmp(move_name,"-1")==0)a.move=CB_MOVE_NONE;
        for(int i=0;i<CB_MOVE_COUNT;i++)if(strcasecmp(move_name,cp_combat_move_name(i))==0)a.move=i;
        if(a.move==-2){
            char *end;
            long value=strtol(move_name,&end,10);
            if(*move_name&&!*end&&value>=0&&value<CB_MOVE_COUNT)a.move=(int)value;
        }
        if(a.move==-2){rc=CP_STAGE_ERR_UNKNOWN_MOVE;goto done;}
    }
    else if(sscanf(text,"heading %f %c",&deg,&extra)==1){
        if(!isfinite(deg)||ab(deg)>1000000){rc=-1;goto done;}
        deg-=(int)(deg/360)*360;
        if(deg<0)deg+=360;
        int quadrant=(int)(deg/90);
        float angle=(deg-quadrant*90)*.01745329252f,t=angle*angle;
        float x=angle*(1+t*(-1.f/6+t*(1.f/120+t*(-1.f/5040+t/362880))));
        float z=1+t*(-.5f+t*(1.f/24+t*(-1.f/720+t/40320)));
        float n=length(x,z);
        x/=n;
        z/=n;
        if(quadrant==1){
            float q=x;
            x=z;
            z=-q;
        }
        else if(quadrant==2){
            x=-x;
            z=-z;
        }
        else if(quadrant==3){
            float q=x;
            x=-z;
            z=q;
        }
        a.verb=CP_STAGE_HEADING;
        a.hx=(int16_t)(x*32767);
        a.hz=(int16_t)(z*32767);
    }
    else{
        int soc_rc=0;
        if(cp_stage_social_parse(text,&a,&soc_rc))rc=soc_rc;
        else rc=-1;
    }
done:
    *out=a;
    return rc;
}
int cp_stage_parse(const char *text,CpStageInput *out){
    return parse_text(text,out);
}
int cp_stage_command(CpStageWorld *w,const char *text){
    CpStageInput a;
    if(!w||!text)return -1;
    const int rc=parse_text(text,&a);
    if(rc)return reject(w,&a,rc);
    if(a.verb==CP_STAGE_FLEE&&w->active<0&&!has_threat(w))return reject(w,&a,-5);
    return cp_stage_order(w,&a);
}
/* JSON formatting is observation only: atan2 is never used by state updates. */
static void append(char *out,size_t cap,size_t *used,int *failed,const char *fmt,...){
    if(*failed)return;
    va_list args;
    va_start(args,fmt);
    int n=vsnprintf(out+*used,cap-*used,fmt,args);
    va_end(args);
    if(n<0||(size_t)n>=cap-*used){
        *failed=1;
        return;
    }
    *used+=(size_t)n;
}
static float bearing(const CpStageCreature *p,float x,float z){
    return atan2f(p->fz*(x-p->x)-p->fx*(z-p->z),p->fx*(x-p->x)+p->fz*(z-p->z))*57.2957795f;
}
const char *cp_stage_order_error(int code){
    switch(code){
        case 0:return "ok";
        case -2:return "invalid or unavailable target";
        case -3:return "invalid or unavailable attack move";
        case -4:return "unreachable";
        case -5:return "no_threat";
        case -6:return "unknown_move";
        case CB_ERR_NO_METER:return "no_meter";
        case CP_STAGE_ERR_ON_COOLDOWN:return "on_cooldown";
        case CP_STAGE_ERR_NOT_EQUIPPED:return "not_equipped";
        case CP_STAGE_ERR_BAD_SLOT:return "invalid slot (1..4, and a signature move only fits the signature slot)";
        case CP_STAGE_ERR_NOT_KNOWN:return "not_known";
        case CP_STAGE_ERR_UNKNOWN_MOVE:return "unknown_move";
        case CP_STAGE_ERR_NOT_AT_NEST:return "not_at_nest";
        case CP_STAGE_ERR_IN_FIGHT:return "in_fight";
        case CP_STAGE_ERR_PACK_FULL:return "pack full (disband a companion first)";
        case CP_STAGE_ERR_REFUSES:return "refuses (hostile, aggressive and not calmed, or in a bad mood)";
        case CP_STAGE_ERR_NO_ITEM:return "no_item";
        case CP_STAGE_ERR_BAD_SKILL:return "unknown_skill_or_item";
        case CP_STAGE_ERR_STAGGERED:return "staggered";
        case CP_STAGE_ERR_NO_STAMINA:return "no_stamina";
        case CP_STAGE_ERR_BUSY:return "busy (cooldown)";
        case CP_STAGE_ERR_DIET:return "cannot_digest (diet)";
        case CP_STAGE_ERR_FULL:return "full";
        case CP_STAGE_ERR_HARD_GROUND:return "hard_ground (only soft soil can be dug)";
        case CP_STAGE_ERR_ALREADY_DUG:return "already_dug";
        case CP_STAGE_ERR_DASH_RESERVED:return "dash_reserved (the dash needs pointer mode and a running fight)";
        default:return "invalid command or value";
    }
}
/* Per tick, in this order: debug ops of the tick, then the order input of the tick, then the step.
 * Log and debug entries carry absolute world ticks (== replay index when starting from a setup). */
uint64_t cp_stage_replay_run(const CpStageSetup *setup,const uint8_t *snapshot,size_t snap_len,const CpStageField *field,
                             const CpStageLogEntry *log,int count,const CpStageDebugEntry *dbg,int dbg_count,
                             const CpStageRunEntry *runs,int run_count,uint32_t ticks,uint64_t *hashes){
    if(run_count<0||(run_count&&!runs))return 0;
    if(count<0||(count&&!log)||dbg_count<0||(dbg_count&&!dbg))return 0;
    CpStageWorld replay;
    memset(&replay,0,sizeof replay);
    uint32_t first=0;
    if(snapshot){
        if(cp_stage_restore(&replay,snapshot,snap_len,field))return 0;
        first=replay.tick;
    }
    else{
        if(!setup)return 0;
        if(field&&cp_stage_attach_field(&replay,field))return 0;
        if(cp_stage_reset(&replay,setup))return 0;
    }
    for(int i=0;i<count;i++)if(log[i].tick<first||log[i].tick-first>=ticks||(i&&log[i].tick<log[i-1].tick))return 0;
    for(int i=0;i<dbg_count;i++)if(dbg[i].tick<first||dbg[i].tick-first>=ticks||(i&&dbg[i].tick<dbg[i-1].tick))return 0;
    for(int i=0;i<run_count;i++)if(runs[i].tick<first||runs[i].tick-first>=ticks||(i&&runs[i].tick<runs[i-1].tick))return 0;
    int cursor=0,dcursor=0,rcursor=0;
    for(uint32_t k=0;k<ticks;k++){
        const uint32_t tick=first+k;
        while(dcursor<dbg_count&&dbg[dcursor].tick==tick)cp_stage_debug(&replay,&dbg[dcursor++].d);
        while(rcursor<run_count&&runs[rcursor].tick==tick){cp_stage_set_run(&replay,runs[rcursor].on&1);cp_stage_set_walk(&replay,(runs[rcursor].on&4)!=0);if(runs[rcursor].on&2)cp_stage_jump(&replay);rcursor++;}
        while(cursor<count&&log[cursor].tick==tick)cp_stage_order(&replay,&log[cursor++].input);
        uint64_t hash=cp_stage_step(&replay,NULL);
        if(hashes)hashes[k]=hash;
    }
    return cp_stage_hash(&replay);
}
uint64_t cp_stage_replay_ex(const CpStageSetup *setup,const uint8_t *snapshot,size_t snap_len,const CpStageField *field,
                            const CpStageLogEntry *log,int count,const CpStageDebugEntry *dbg,int dbg_count,
                            uint32_t ticks,uint64_t *hashes){
    return cp_stage_replay_run(setup,snapshot,snap_len,field,log,count,dbg,dbg_count,NULL,0,ticks,hashes);
}
uint64_t cp_stage_replay(const CpStageSetup *setup,const CpStageLogEntry *log,int count,uint32_t ticks,uint64_t *hashes){
    return cp_stage_replay_ex(setup,NULL,0,NULL,log,count,NULL,0,ticks,hashes);
}
static const char *block_name(int r){
    switch(r){
        case CP_STAGE_BLOCK_CLIFF:return "cliff";
        case CP_STAGE_BLOCK_WATER:return "water";
        case CP_STAGE_BLOCK_EDGE:return "edge";
        case CP_STAGE_BLOCK_CREATURE:return "creature";
        case CP_STAGE_BLOCK_UNREACHABLE:return "unreachable";
        case CP_STAGE_BLOCK_OBSTACLE:return "obstacle";
        default:return "none";
    }
}
static const char *creature_state(const CpStageWorld *w,int i){
    const CpStageCreature *e=&w->wild[i];
    const CpStageSpecies *s=&CP_STAGE_SPECIES[e->species];
    if(creature_is_dead(e))return "carcass";
    if(w->active==i||cp_stage_pack_fighting(w,i)||cp_stage_foe_fighting(w,i))return "fighting";
    if(cp_stage_creature_hunkered(w,i))return "hunkered";
    const float d=dist(&w->player,e);
    if(e->returning)return "roam";
    if(s->temperament!=CP_STAGE_TIMID&&d<s->sight&&!w->cooldown_ticks)return "alert";
    if(s->temperament==CP_STAGE_TIMID&&d<s->sight*.5f)return "alert";
    return "roam";
}
int cp_stage_observe(const CpStageWorld *w,char *out,size_t cap){
    return cp_stage_observe_v(w,out,cap,2);
}
/* A move the player can attack with (part owned, not a self move). */
static int attack_move_ok(const CpStageWorld *w,int i){
    return (!CP_COMBAT_MOVES[i].meter_cost||cp_stage_recipe_ready(w))&&!(CP_COMBAT_MOVES[i].flags&CB_F_SELF)&&cp_combat_part_level(&w->player.profile,CP_COMBAT_MOVES[i].part)>0;
}
/* Usable now: enough stamina, and (in a fight) the fighter is free to start it. */
static int attack_move_usable(const CpStageWorld *w,int i){
    if(w->recipes.calcium<CP_COMBAT_MOVES[i].meter_cost)return 0;
    if(!attack_move_ok(w,i)||cp_combat_loadout_slot_of(&w->loadout,i)<0||(w->recipes.cd[i]||(w->active>=0&&w->combat.c[0].cd[i]))||w->player.stamina<cp_combat_move_stamina(&w->player.profile,i))return 0;
    if(w->active>=0){
        const CpCombatCreature *c=&w->combat.c[0];
        return cp_combat_move_available(c,i)&&c->move==CB_MOVE_NONE&&c->phase!=CB_PH_RECOVERY&&c->stun_t<=0;
    }
    return 1;
}
/* Centre-to-target-surface gap against the move's reach (the combat rule). */
static int attack_move_reaches(const CpStageWorld *w,int i,const CpStageCreature *t){
    return dist(&w->player,t)-cp_combat_body_radius(&t->profile)<=CP_COMBAT_MOVES[i].reach;
}
static int creature_attackable(const CpStageWorld *w,int k){
    const CpStageCreature *t=&w->wild[k];
    if(creature_is_dead(t)||(w->active>=0&&w->active!=k))return 0;
    for(int i=0;i<CB_MOVE_COUNT;i++)if(attack_move_ok(w,i)&&attack_move_reaches(w,i,t))return 1;
    return 0;
}
int cp_stage_observe_v(const CpStageWorld *w,char *out,size_t cap,int version){
    if(!out||!cap||(version!=1&&version!=2))return -1;
    size_t used=0;
    int failed=0,comma=0;
#define ADD(...) append(out,cap,&used,&failed,__VA_ARGS__)
    ADD("{\"schema\":\"world-%d\",\"tick\":%u,\"clock\":{\"tick\":%u,\"day_ticks\":%d},",version,w->tick,w->clock,CP_STAGE_DAY_TICKS);
    if(version==2){char r[4096];if(cp_stage_recipes_json(w,r,sizeof r)<0)return -1;ADD("\"recipes\":%s,",r);}
    if(version==2){char parts[16384];if(cp_stage_parts_json(w,parts,sizeof parts)<0)return -1;ADD("\"parts\":%s,",parts);}
    if(version==2){char sec[8192];if(cp_stage_secrets_json(w,sec,sizeof sec)<0)return -1;ADD("\"secrets\":%s,",sec);}
    if(version==2){char dg[2048];if(cp_stage_dig_observe(w,dg,sizeof dg)<0)return -1;ADD("\"dig\":%s,",dg);}
    if(version==2&&w->nests.used){char nj[2048];if(cp_stage_nest_json(w,nj,sizeof nj)<0)return -1;ADD("\"nests\":%s,",nj);}   /* FL2: absent without nests */
    if(version==2&&w->song.used){char sj[1536];if(cp_stage_song_json(w,sj,sizeof sj)<0)return -1;ADD("\"song\":%s,",sj);}   /* loop lab: absent until a NOTE input was accepted */
    if(version==2&&w->pack.used){char pk[1024];if(cp_stage_pack_json(w,pk,sizeof pk)<0)return -1;ADD("\"pack\":%s,",pk);}   /* A108: absent until a bond entered the pack */
    if(version==2)ADD("\"world\":{\"bound\":%.6f,\"units\":\"metres; x and z are the ground plane; heading 0 = +z and 90 = +x (clockwise seen from above with +z up); bearing is relative to your facing, positive = clockwise (to your right), 0 = dead ahead, +-180 = behind\",\"nest\":{\"x\":%.6f,\"z\":%.6f},\"tick_hz\":10},",cp_stage_bound(w),w->setup.nest_x,w->setup.nest_z);
    if(version==2){int scores[4],prev=w->ancestry.count>1?w->ancestry.forms[w->ancestry.count-2].type:15;char code[8];int type=cp_type_score(w->ledger.current,prev,scores);cp_type_code(type,code);
        ADD("\"lineage\":{\"format\":\"cpore.lineage/1\",\"enabled\":%s,\"generation\":%u,\"trait_mask\":%u,\"entries\":%u,\"deeds_aggregated\":%u,\"type_code\":\"%s\",\"scores\":[%d,%d,%d,%d]},",w->ledger.enabled?"true":"false",w->ledger.generation,w->ledger.traits,w->ledger.count,w->ledger.dropped,code,scores[0],scores[1],scores[2],scores[3]);}

    ADD("\"own\":{\"id\":0,\"x\":%.6f,\"z\":%.6f,\"hp\":%.6f,\"stamina\":%.6f,\"hp_max\":%.6f,\"stamina_max\":%.6f,\"speed\":%.6f,\"facing\":[%.6f,%.6f]},\"last_error\":\"%s\",",w->player.x,w->player.z,w->player.hp,w->player.stamina,w->player.profile.hp,w->player.profile.stamina,w->player.speed,w->player.fx,w->player.fz,cp_stage_order_error(w->last_error));
    if(version==2)ADD("\"player\":{\"running\":%s,\"gait\":\"%s\",\"stamina\":%d,\"falling\":%s,\"y\":%.3f,\"vertical_velocity\":%.3f},",w->running==CP_GAIT_SPRINT?"true":"false",w->running==CP_GAIT_SPRINT?"sprint":(w->running==CP_GAIT_WALK?"walk":"run"),w->run_stamina,w->falling?"true":"false",w->falling?w->fall_y_mm*.001f:cp_stage_ground(w,w->player.x,w->player.z),w->fall_v_mm_s*.001f);
    if(version==2){
        if(w->blocked_reason)ADD("\"blocked\":{\"reason\":\"%s\",\"x\":%.6f,\"z\":%.6f},",block_name(w->blocked_reason),w->blocked_x,w->blocked_z);
        else ADD("\"blocked\":null,");
        uint32_t first=w->ev_acked;
        if(w->ev_total-first>CP_STAGE_MAX_EVENTS)first=w->ev_total-CP_STAGE_MAX_EVENTS;
        ADD("\"events_dropped\":%u,\"events\":[",first-w->ev_acked);
        for(uint32_t k=first;k<w->ev_total;k++){
            const CpStageEvent *e=&w->events[k%CP_STAGE_MAX_EVENTS];
            const char *sep=k>first?",":"";
            switch(e->type){
                case CP_STAGE_EV_FELL:ADD("%s{\"tick\":%u,\"type\":\"fell\",\"drop_cm\":%d,\"damage\":%.3f}",sep,e->tick,e->move,e->value);break;
                case CP_STAGE_EV_HIT:ADD("%s{\"tick\":%u,\"type\":\"hit\",\"by\":%d,\"target\":%d,\"move\":\"%s\",\"damage\":%.3f}",sep,e->tick,e->by,e->target,e->move>=0&&e->move<CB_MOVE_COUNT?cp_combat_move_name(e->move):"none",e->value);break;
                case CP_STAGE_EV_RAID:ADD("%s{\"tick\":%u,\"type\":\"raid\",\"by\":%d,\"target\":%d,\"move\":%d}",sep,e->tick,e->by,e->target,e->move);break;
                case CP_STAGE_EV_KILL:ADD("%s{\"tick\":%u,\"type\":\"kill\",\"target\":%d}",sep,e->tick,e->target);break;
                case CP_STAGE_EV_DEATH:ADD("%s{\"tick\":%u,\"type\":\"death\",\"by\":%d}",sep,e->tick,e->by);break;
                case CP_STAGE_EV_RESPAWN:ADD("%s{\"tick\":%u,\"type\":\"respawn\",\"x\":%.3f,\"z\":%.3f}",sep,e->tick,e->x,e->z);break;
                case CP_STAGE_EV_ORDER_REJECTED:ADD("%s{\"tick\":%u,\"type\":\"order_rejected\",\"error\":\"%s\"}",sep,e->tick,cp_stage_order_error((int)e->value));break;
                case CP_STAGE_EV_PATH_FOUND:ADD("%s{\"tick\":%u,\"type\":\"path_found\",\"length\":%.1f,\"x\":%.3f,\"z\":%.3f}",sep,e->tick,e->value,e->x,e->z);break;
                case CP_STAGE_EV_ARRIVED:ADD("%s{\"tick\":%u,\"type\":\"arrived\",\"x\":%.3f,\"z\":%.3f}",sep,e->tick,e->x,e->z);break;
                case CP_STAGE_EV_BEAT:ADD("%s{\"tick\":%u,\"type\":\"beat\",\"by\":%d,\"target\":%d,\"move\":%d,\"value\":%.3f}",sep,e->tick,e->by,e->target,e->move,e->value);break;
                case CP_STAGE_EV_NEST:ADD("%s{\"tick\":%u,\"type\":\"nest\",\"by\":%d,\"target\":%d,\"move\":%d,\"value\":%.3f}",sep,e->tick,e->by,e->target,e->move,e->value);break;
                case CP_STAGE_EV_FOE_JOINED:ADD("%s{\"tick\":%u,\"type\":\"foe_joined\",\"by\":%d,\"target\":%d,\"group\":%d,\"own\":%d}",sep,e->tick,e->by,e->target,e->move,(int)e->value);break;
                case CP_STAGE_EV_FOE_LEFT:ADD("%s{\"tick\":%u,\"type\":\"foe_left\",\"by\":%d,\"target\":%d,\"reason\":%d,\"hp\":%.3f}",sep,e->tick,e->by,e->target,e->move,e->value);break;
                case CP_STAGE_EV_FRIEND_JOINED:ADD("%s{\"tick\":%u,\"type\":\"friend_joined\",\"by\":%d,\"target\":%d,\"slot\":%d}",sep,e->tick,e->by,e->target,e->move);break;
                case CP_STAGE_EV_FRIEND_LEFT:ADD("%s{\"tick\":%u,\"type\":\"friend_left\",\"by\":%d,\"target\":%d,\"reason\":%d,\"hp\":%.3f}",sep,e->tick,e->by,e->target,e->move,e->value);break;
                case CP_STAGE_EV_FLED:ADD("%s{\"tick\":%u,\"type\":\"fled\",\"by\":%d,\"target\":%d}",sep,e->tick,e->by,e->target);break;
                case CP_STAGE_EV_OPENED:ADD("%s{\"tick\":%u,\"type\":\"opened\",\"by\":%d,\"target\":%d,\"ticks\":%d,\"x\":%.3f,\"z\":%.3f}",sep,e->tick,e->by,e->target,(int)e->value,e->x,e->z);break;
                case CP_STAGE_EV_GAVE_UP:ADD("%s{\"tick\":%u,\"type\":\"gave_up\",\"by\":%d,\"target\":%d,\"ticks\":%d,\"x\":%.3f,\"z\":%.3f}",sep,e->tick,e->by,e->target,(int)e->value,e->x,e->z);break;
                case CP_STAGE_EV_PATH_FAILED:ADD("%s{\"tick\":%u,\"type\":\"path_failed\",\"x\":%.3f,\"z\":%.3f,\"reason\":\"%s\"}",sep,e->tick,e->x,e->z,block_name((int)e->value));break;
                default:{
                    char eb[640];
                    if(cp_stage_social_event_json(e,eb,sizeof eb))ADD("%s%s",sep,eb);
                    else ADD("%s{\"tick\":%u,\"type\":\"unknown\"}",sep,e->tick);
                    break;
                }
            }
        }
        ADD("],");
    }
    if(version==2&&w->active>=0&&w->combat.c[0].fo_on){
        /* A164: the face-off of every fighter: whom it faces (a world id, -1 none), the spacing band (0 grapple, 1 strike, 2 circle, 3 run-in; -1 without a lock) and
         * what the last tick's movement was (0 free, 1 hold, 2 circle, 3 flee) */
        ADD("\"face_off\":[");
        int n_fo=0;
        for(int ci=0;ci<w->combat.n;ci++){
            const CpCombatCreature *c=&w->combat.c[ci];
            if(!c->alive||!c->fo_on)continue;
            ADD("%s{\"id\":%d,\"lock\":%d,\"band\":%d,\"mode\":%d}",n_fo++?",":"",cp_stage_fighter_id(w,ci),c->lock>=0?cp_stage_fighter_id(w,c->lock):-1,cp_combat_fo_band(&w->combat,ci),(int)c->fo_mode);
        }
        ADD("],");
    }
    if(version==2&&w->fight.used){char fb[1024];if(cp_stage_fight_json(w,fb,sizeof fb)>0)ADD("\"fight\":%s,",fb);}   /* CR-1: the roster and the ring */
    ADD("\"nearby\":[");
    for(int i=0;i<w->setup.n;i++){
        const CpStageCreature *e=&w->wild[i];
        float d=dist(&w->player,e);
        if(d>40||cp_stage_creature_hidden(w,i))continue;   /* an asleep nocturnal creature cannot be perceived */
        if(version==2){
            const char *state=creature_state(w,i);
            ADD("%s{\"id\":%d,\"type\":\"%s\",\"species\":\"%s\",\"distance\":%.6f,\"bearing\":%.6f,\"hp\":%.6f,\"hp_max\":%.6f,\"state\":\"%s\",\"in_fight\":%s,\"attackable\":%s}",comma?",":"",i+1,creature_is_dead(e)?"carcass":"creature",CP_STAGE_SPECIES[e->species].name,d,bearing(&w->player,e->x,e->z),e->hp,e->profile.hp,state,(w->active==i||cp_stage_pack_fighting(w,i)||cp_stage_foe_fighting(w,i))?"true":"false",creature_attackable(w,i)?"true":"false");
            {
                const int generation=cp_stage_cousin_generation(w,i+1);
                if(cp_stage_family(w,i)){used--;ADD(",\"family\":true,\"lineage_species_id\":%d,\"counts_progress\":false}",4+(int)w->ancestry.count);}
                if(generation){
                    used--;
                    ADD(",\"cousin_generation\":%d,\"lineage_species_id\":%d,\"counts_progress\":false}",generation,4+generation);
                }
            }
            if(creature_is_dead(e)){
                char sb[256];
                if(cp_stage_social_carcass_json(w,i,sb,sizeof sb)>0){
                    used--;
                    ADD("%s}",sb);
                }
            }
            else{
                char sb[1024];
                if(cp_stage_social_creature_json(w,i,sb,sizeof sb)>0){
                    /* splice the social fields in before the closing brace */
                    used--;
                    ADD("%s}",sb);
                }
            }
        }
        else ADD("%s{\"id\":%d,\"type\":\"%s\",\"species\":\"%s\",\"distance\":%.6f,\"bearing\":%.6f}",comma?",":"",i+1,creature_is_dead(e)?"carcass":"creature",CP_STAGE_SPECIES[e->species].name,d,bearing(&w->player,e->x,e->z));
        comma=1;
    }
    float d=length(w->setup.nest_x-w->player.x,w->setup.nest_z-w->player.z);
    if(d<=40){
        ADD("%s{\"id\":1000,\"type\":\"nest\",\"distance\":%.6f,\"bearing\":%.6f}",comma?",":"",d,bearing(&w->player,w->setup.nest_x,w->setup.nest_z));
        comma=1;
    }
    for(int i=0;i<w->setup.n_obstacles;i++){
        const CpStageObstacle *o=&w->setup.obstacles[i];
        d=length(o->x-w->player.x,o->z-w->player.z);
        if(d<=40){
            ADD("%s{\"id\":%d,\"type\":\"%s\",\"distance\":%.6f,\"bearing\":%.6f}",comma?",":"",2000+i,o->type?"rock":"tree",d,bearing(&w->player,o->x,o->z));
            comma=1;
        }
    }
    ADD("],\"legal_verbs\":[\"go\",\"heading\"");
    if(version==1||w->active>=0||has_threat(w))ADD(",\"flee\"");   /* world-2 lists flee only when there is something to flee from */
    ADD(",\"go_nest\",\"wait\"");
    int target=0,attacks=0;
    for(int i=0;i<w->setup.n;i++)if(!w->wild[i].dead&&!cp_stage_creature_hidden(w,i)&&(w->active<0||w->active==i))target=1;
    for(int i=0;i<CB_MOVE_COUNT;i++)if(attack_move_ok(w,i)&&cp_combat_loadout_slot_of(&w->loadout,i)>=0)attacks++;
    if(target)ADD(",\"approach\"");
    if(target&&attacks)ADD(",\"attack\"");
    if(version==2){
        if(w->active<0&&!w->falling&&!w->respawn_ticks&&cp_stage_soft_soil(w,w->player.x,w->player.z)&&w->player.stamina>=CP_DIG_STAMINA)ADD(",\"dig\"");
        if(cp_stage_social_legal(w,CP_STAGE_BEFRIEND))ADD(",\"befriend\"");
        if(cp_stage_social_legal(w,CP_STAGE_OBSERVE))ADD(",\"observe\"");
        if(cp_stage_social_legal(w,CP_STAGE_INTIMIDATE))ADD(",\"intimidate\"");
        if(cp_stage_social_legal(w,CP_STAGE_EAT))ADD(",\"eat\"");
        if(cp_stage_social_legal(w,CP_STAGE_GIFT))ADD(",\"gift\"");
    }
    if(version==2&&!w->parts.lost){
        if(cp_stage_can_edit(w))ADD(",\"buy_part\",\"buy_level\",\"buy_tier\",\"edit\"");
        for(int i=0;i<w->parts.n_nodes;i++){float dx=w->player.x-w->parts.nodes[i].x,dz=w->player.z-w->parts.nodes[i].z;
            if(!w->parts.nodes[i].inspected&&w->active<0&&!w->respawn_ticks&&dx*dx+dz*dz<=6.25f){ADD(",\"inspect\"");break;}}
        if(w->secrets.on&&w->active<0&&!w->respawn_ticks)for(int k=0;k<CP_STAGE_SHARDS;k++){float dx=w->player.x-w->secrets.shard[k][0],dz=w->player.z-w->secrets.shard[k][1];
            if(!(w->secrets.found_mask&(1<<k))&&dx*dx+dz*dz<=6.25f){ADD(",\"inspect\"");break;}}
    }
    if(version==2&&cp_stage_at_nest(w))ADD(",\"loadout\"");   /* only at the nest, never in a fight */
    ADD("]");
    if(version==2){
        /* A21: the kit. Slots are keys 1..4; guard and dodge are always available and never in a slot. */
        const int edit=w->active<0&&length(w->player.x-w->setup.nest_x,w->player.z-w->setup.nest_z)<=CP_STAGE_NEST_RADIUS;
        ADD(",\"loadout\":{\"slots\":[");
        for(int k=0;k<CB_LOADOUT_SLOTS;k++){
            const int mv=w->loadout.slot[k];
            if(mv>=0&&mv<CB_MOVE_COUNT)ADD("%s\"%s\"",k?",":"",cp_combat_move_name(mv));
            else ADD("%snull",k?",":"");
        }
        ADD("],\"signature_slot\":");
        if(w->loadout.sig_slot>=0)ADD("%d",w->loadout.sig_slot+1);else ADD("null");
        ADD(",\"can_edit\":%s,\"nest_radius_m\":%.1f},\"known_moves\":[",edit?"true":"false",(double)CP_STAGE_NEST_RADIUS);
        const uint16_t known=cp_stage_known_moves(w);
        int kc=0;
        for(int i=0;i<CB_MOVE_COUNT;i++)if(known&(1u<<i)){
            ADD("%s\"%s\"",kc?",":"",cp_combat_move_name(i));
            kc++;
        }
        ADD("]");
        {
            char *sb=malloc(16384);
            if(sb&&cp_stage_social_json(w,sb,16384)>0)ADD(",\"social\":%s",sb);
            free(sb);
        }
    }
    ADD(",\"attack_moves\":[");
    comma=0;
    int tgt=-1;
    float best=1e30f;
    for(int i=0;i<w->setup.n;i++)if(!w->wild[i].dead&&(w->active<0||w->active==i)&&dist(&w->player,&w->wild[i])<best){
        tgt=i;
        best=dist(&w->player,&w->wild[i]);
    }
    for(int i=0;i<CB_MOVE_COUNT;i++)if(attack_move_ok(w,i)){
        const CpCombatMove *m=&CP_COMBAT_MOVES[i];
        if(version==2){
            const int slot=cp_combat_loadout_slot_of(&w->loadout,i),left=w->active>=0?w->combat.c[0].cd[i]:w->recipes.cd[i];
            ADD("%s{\"index\":%d,\"id\":%d,\"name\":\"%s\",\"role\":\"%s\",\"stamina_cost\":%.3f,\"range_m\":%.3f,\"windup_ticks\":%d,\"active_ticks\":%d,\"recover_ticks\":%d,\"cooldown_ticks\":%d,\"cooldown_left\":%d,\"equipped\":%s,\"slot\":",comma?",":"",i,i,m->name,cp_combat_role_name(m->role),cp_combat_move_stamina(&w->player.profile,i),m->reach,m->windup,m->active,m->recovery,m->cooldown,left,slot>=0?"true":"false");
            if(slot>=0)ADD("%d",slot+1);else ADD("null");
            ADD(",\"usable\":%s,\"target_in_range\":%s}",attack_move_usable(w,i)?"true":"false",tgt<0?"null":attack_move_reaches(w,i,&w->wild[tgt])?"true":"false");
        }
        else ADD("%s{\"index\":%d,\"id\":%d,\"name\":\"%s\",\"stamina_cost\":%.3f,\"range_m\":%.3f,\"windup_ticks\":%d,\"active_ticks\":%d,\"recover_ticks\":%d,\"usable\":%s,\"target_in_range\":%s}",comma?",":"",i,i,m->name,cp_combat_move_stamina(&w->player.profile,i),m->reach,m->windup,m->active,m->recovery,attack_move_usable(w,i)?"true":"false",tgt<0?"null":attack_move_reaches(w,i,&w->wild[tgt])?"true":"false");
        comma=1;
    }
    ADD("],\"summary\":\"Explore the valley; creature ids are stable.\"}");
#undef ADD
    return failed?-1:(int)used;
}

/* ---- debug ops (PLAN-devtools step 4) -----------------------------------------------------------
 * Everything the dev tools change in the simulation goes through here (and the per-tick log), so a
 * session with teleports, spawns and tuning replays bit for bit. Rejected ops change nothing. */
#define MOTION_PARAM(field,lo,hi) {#field,"movement",offsetof(CpStageMotion,field),lo,hi}
const CpStageParam CP_STAGE_PARAMS[]={
    MOTION_PARAM(jog_k,.3f,5.f),MOTION_PARAM(sprint_k,1.f,4.f),MOTION_PARAM(wild_k,.1f,3.f),
    MOTION_PARAM(accel,2.f,60.f),MOTION_PARAM(brake,2.f,60.f),MOTION_PARAM(ease,.05f,1.f),
    MOTION_PARAM(turn_k,.2f,3.f),MOTION_PARAM(turn_min,.5f,10.f),MOTION_PARAM(turn_max,.5f,10.f),
    MOTION_PARAM(grip,3.f,50.f),MOTION_PARAM(pivot_k,.05f,1.f),MOTION_PARAM(pivot_mul,.5f,8.f),
    MOTION_PARAM(pivot_max,2.f,20.f),MOTION_PARAM(turn_slow,0.f,1.f),
    MOTION_PARAM(ang_k,.1f,5.f),MOTION_PARAM(grip_mass,0.f,2.f),MOTION_PARAM(acc_mass,0.f,2.f),
    MOTION_PARAM(creep,0.f,1.f),MOTION_PARAM(pivot_r,0.f,5.f),MOTION_PARAM(look_min,.2f,10.f),
    MOTION_PARAM(look_k,0.f,3.f),MOTION_PARAM(climb_base,.1f,2.f),MOTION_PARAM(climb_legs,0.f,3.f),MOTION_PARAM(stall_mul,1.f,3.f),
    MOTION_PARAM(slide_mul,1.f,3.f),MOTION_PARAM(slide_k,0.f,30.f),MOTION_PARAM(down_gain,0.f,1.f),MOTION_PARAM(walk_fr,.1f,1.5f)
};
const int CP_STAGE_PARAM_COUNT=(int)(sizeof CP_STAGE_PARAMS/sizeof *CP_STAGE_PARAMS);
static int spot_ok(const CpStageWorld *w,float x,float z,float radius){
    if(!isfinite(x)||!isfinite(z)||ab(x)>cp_stage_bound(w)||ab(z)>cp_stage_bound(w))return 0;
    if(w->setup.terrain==CP_STAGE_FIELD?cp_stage_water_depth(w,x,z)>.7f:cp_stage_ground(w,x,z)<-.7f)return 0;
    for(int i=0;i<w->setup.n_obstacles;i++){
        const CpStageObstacle *o=&w->setup.obstacles[i];
        if(length(x-o->x,z-o->z)<o->r+radius)return 0;
    }
    if(cp_stage_trunk_hit(w,x,z,radius))return 0;
    return 1;
}
const char *cp_stage_debug_error(int code){
    switch(code){
        case 0:return "ok";
        case -2:return "not during a fight";
        case -3:return "the world is full (24 creatures)";
        case -4:return "that spot is outside the island, in deep water or inside an obstacle";
        default:return "invalid debug op or value";
    }
}
int cp_stage_debug(CpStageWorld *w,const CpStageDebug *d){
    if(!w||!d)return -1;
    int rc=0;
    switch(d->op){
        case CP_STAGE_DBG_TELEPORT:{
            if(d->id<0||d->id>w->setup.n||!isfinite(d->x)||!isfinite(d->z))return -1;
            CpStageCreature *c=d->id?&w->wild[d->id-1]:&w->player;
            if(w->active>=0&&(d->id==0||d->id==w->active+1||cp_stage_pack_fighting(w,d->id-1)))return -2;
            if(!spot_ok(w,d->x,d->z,cp_combat_body_radius(&c->profile)))return -4;
            c->x=d->x;
            c->z=d->z;
            c->speed=c->acceleration=c->turn_rate=0;
            if(!d->id){w->jumping=0;w->falling=0;w->fall_y_mm=w->fall_start_mm=w->fall_v_mm_s=0;w->fall_dx_mm=w->fall_dz_mm=0;c->sliding=0;}
            if(d->id)c->goal_x=d->x,c->goal_z=d->z;
            break;
        }
        case CP_STAGE_DBG_SPAWN:{
            if(d->a<0||d->a>=CP_STAGE_SPECIES_DEFINED||!isfinite(d->x)||!isfinite(d->z))return -1;
            if(w->setup.n>=CP_STAGE_MAX_WILD)return -3;
            const CpStageSpecies *sp=&CP_STAGE_SPECIES[d->a];
            if(!spot_ok(w,d->x,d->z,cp_combat_body_radius(&sp->profile)))return -4;
            const int n=w->setup.n;
            w->setup.wild[n]=(CpStageSpawn){.x=d->x,.z=d->z,.home_x=d->x,.home_z=d->z,.species=d->a,.bot=-1,.profile=sp->profile};
            creature(&w->wild[n],d->x,d->z,d->a,&sp->profile);
            w->wild[n].fz=-1;
            w->wild[n].roam_ticks=40; /* no RNG draw: the other streams stay untouched */
            w->setup.n=n+1;
            break;
        }
        case CP_STAGE_DBG_KILL:
            if(d->id<1||d->id>w->setup.n)return -1;
            if(w->active==d->id-1||cp_stage_pack_fighting(w,d->id-1))return -2;
            w->wild[d->id-1].dead=1;
            cp_stage_pack_remove(w,d->id-1);
            if(cp_stage_family(w,d->id-1))for(int k=0;k<w->nests.n;k++)if(w->nests.nest[k].kind==CP_NEST_HOME)w->nests.nest[k].members&=~(1u<<(d->id-1));
            break;
        case CP_STAGE_DBG_HEAL:{
            if(d->id<0||d->id>w->setup.n||!isfinite(d->x)||!isfinite(d->z)||d->x==0)return -1;
            CpStageCreature *c=d->id?&w->wild[d->id-1]:&w->player;
            if(d->id&&c->dead)return -1;
            const float hp=d->x<0?c->profile.hp:d->x>c->profile.hp?c->profile.hp:d->x;
            const float st=d->z<0?c->profile.stamina:d->z>c->profile.stamina?c->profile.stamina:d->z;
            c->hp=hp;
            c->stamina=st;
            if(w->active>=0&&(d->id==0||d->id==w->active+1)){
                CpCombatCreature *cc=&w->combat.c[d->id?1:0];
                cc->hp=hp;
                cc->stamina=st;
            }
            else if(d->id&&cp_stage_pack_fighting(w,d->id-1)){
                CpCombatCreature *cc=&w->combat.c[w->pack.cidx[cp_stage_pack_slot(w,d->id-1)]];
                cc->hp=hp;
                cc->stamina=st;
            }
            break;
        }
        case CP_STAGE_DBG_CLOCK:
            if(d->a<0||d->a>=CP_STAGE_DAY_TICKS)return -1;
            w->clock=(uint32_t)d->a;
            break;
        case CP_STAGE_DBG_FLAGS:
            if(d->a<0||(d->a&~(CP_STAGE_FLAG_GOD|CP_STAGE_FLAG_AI_OFF|CP_STAGE_FLAG_INF_STAMINA|CP_STAGE_FLAG_JOIN_NOW|CP_STAGE_FLAG_NO_FACEOFF|CP_STAGE_FLAG_SONG_CALM)))return -1;
            w->debug_flags=d->a;
            break;
        case CP_STAGE_DBG_PARAM:{
            if(d->a<0||d->a>=CP_STAGE_PARAM_COUNT||!isfinite(d->v))return -1;
            const CpStageParam *p=&CP_STAGE_PARAMS[d->a];
            *(float *)((char *)&w->motion+p->offset)=clamp(d->v,p->min,p->max);
            break;
        }
        case CP_STAGE_DBG_GRANT:{
            if(d->a<-1||d->a>=CP_STAGE_PART_COUNT)return -1;
            for(int p=d->a<0?0:d->a,end=d->a<0?CP_STAGE_PART_COUNT:d->a+1;p<end;p++){
                w->parts.discovered|=1ULL<<p;
                if(d->v==1.f)continue;               /* found, not paid: what the first quest and a kill give */
                w->parts.owned|=1ULL<<p;
                if(w->parts.level[p]<1)w->parts.level[p]=1;
            }
            w->parts.used=1;
            break;
        }
        case CP_STAGE_DBG_BARE:
            if(w->active>=0)return -2;
            w->player.profile.grip_traits&=(uint16_t)~CB_TRAIT_THORNS;
            w->setup.player.grip_traits&=(uint16_t)~CB_TRAIT_THORNS;
            break;
        default:return -1;
    }
    w->hash=cp_stage_hash(w);
    return rc;
}
/* ---- snapshot / restore (PLAN-devtools step 3) ------------------------------------------------
 * Raw copy of the POD world (no pointers, no heap) up to `field`, so a restored world is bit-identical,
 * RNG streams and derived outputs included. Guarded by a layout fingerprint instead of assumed portable. */
#define SNAP_HEADER 48u
#define SNAP_PAYLOAD (offsetof(CpStageWorld,field))
static void lay(uint64_t *h,size_t v){
    for(int i=0;i<8;i++){
        *h^=(uint8_t)((uint64_t)v>>(8*i));
        *h*=1099511628211ULL;
    }
}
#define LAY(T,m) do{lay(&h,offsetof(T,m));lay(&h,sizeof(((T*)0)->m));}while(0)
uint64_t cp_stage_layout(void){
    uint64_t h=14695981039346656037ULL;
    lay(&h,sizeof(CpStageWorld));lay(&h,sizeof(CpStageSetup));lay(&h,sizeof(CpStageCreature));
    lay(&h,sizeof(CpCombatWorld));lay(&h,sizeof(CpCombatCreature));lay(&h,sizeof(CpStageBot));
    lay(&h,sizeof(CpStageMotion));lay(&h,sizeof(CpStageInput));lay(&h,sizeof(CpStageSpawn));
    lay(&h,sizeof(CpStageObstacle));lay(&h,sizeof(CpCombatProfile));lay(&h,sizeof(CpRng));
    lay(&h,sizeof(CpCombatHill));lay(&h,sizeof(CpCombatEvent));lay(&h,sizeof(CpCombatAction));
    LAY(CpStageWorld,setup);LAY(CpStageWorld,spawn_rng);LAY(CpStageWorld,roam_rng);LAY(CpStageWorld,noise);
    LAY(CpStageWorld,tick);LAY(CpStageWorld,clock);LAY(CpStageWorld,player);LAY(CpStageWorld,wild);
    LAY(CpStageWorld,order);LAY(CpStageWorld,active);LAY(CpStageWorld,started);LAY(CpStageWorld,outcome);
    LAY(CpStageWorld,respawn_ticks);LAY(CpStageWorld,cooldown_ticks);LAY(CpStageWorld,arena_x);
    LAY(CpStageWorld,arena_z);LAY(CpStageWorld,combat);LAY(CpStageWorld,bot);LAY(CpStageWorld,combat_orders);
    LAY(CpStageWorld,accepted);LAY(CpStageWorld,last_error);LAY(CpStageWorld,hash);LAY(CpStageWorld,motion);
    LAY(CpStageWorld,debug_flags);LAY(CpStageWorld,edit_anywhere);LAY(CpStageWorld,field_hash);LAY(CpStageWorld,path);LAY(CpStageWorld,n_path);LAY(CpStageWorld,path_i);
    LAY(CpStageWorld,blocked_ticks);LAY(CpStageWorld,replans);LAY(CpStageWorld,path_goal_x);LAY(CpStageWorld,path_goal_z);
    LAY(CpStageWorld,blocked_reason);LAY(CpStageWorld,blocked_x);LAY(CpStageWorld,blocked_z);LAY(CpStageWorld,ev_total);
    LAY(CpStageWorld,running);LAY(CpStageWorld,run_stamina);LAY(CpStageWorld,falling);LAY(CpStageWorld,fall_y_mm);LAY(CpStageWorld,fall_v_mm_s);LAY(CpStageWorld,fall_start_mm);LAY(CpStageWorld,fall_dx_mm);LAY(CpStageWorld,fall_dz_mm);LAY(CpStageWorld,jumping);LAY(CpStageWorld,jump_cd);
    LAY(CpStageWorld,ev_acked);LAY(CpStageWorld,events);LAY(CpStageWorld,loadout);LAY(CpStageWorld,social);LAY(CpStageWorld,ledger);LAY(CpStageWorld,ancestry);LAY(CpStageWorld,parts);LAY(CpStageWorld,recipes);LAY(CpStageWorld,secrets);LAY(CpStageWorld,dig);LAY(CpStageWorld,grace_until);LAY(CpStageWorld,wake_until);LAY(CpStageWorld,pack);LAY(CpStageWorld,nests);lay(&h,sizeof(CpStageNest));lay(&h,sizeof(CpStageNestSpawn));LAY(CpStageWorld,field);lay(&h,sizeof(CpStagePack));lay(&h,sizeof(CpStageSecrets));lay(&h,sizeof(CpStageCave));lay(&h,sizeof(CpStageSocial));lay(&h,sizeof(CpStageSocialCreature));lay(&h,sizeof(CpStageEvent));
    LAY(CpStageSetup,seed);LAY(CpStageSetup,terrain_seed);LAY(CpStageSetup,terrain);LAY(CpStageSetup,n);
    LAY(CpStageSetup,n_obstacles);LAY(CpStageSetup,nest_x);LAY(CpStageSetup,nest_z);LAY(CpStageSetup,flat_height);
    LAY(CpStageSetup,water_x);LAY(CpStageSetup,water_z);LAY(CpStageSetup,water_radius);LAY(CpStageSetup,player);LAY(CpStageSetup,player_legs);
    LAY(CpStageSetup,wild);LAY(CpStageSetup,obstacles);LAY(CpStageSetup,secrets);LAY(CpStageSetup,start_clock);LAY(CpStageSetup,cave);LAY(CpStageSetup,n_nests);LAY(CpStageSetup,nests);LAY(CpStageSetup,n_family);LAY(CpStageSetup,family);LAY(CpStageSetup,multi);LAY(CpStageSetup,group);LAY(CpStageSetup,pointer);LAY(CpStageWorld,fight);LAY(CpStageWorld,pt);lay(&h,sizeof(CpStagePointer));LAY(CpStagePointer,repeat);LAY(CpStagePointer,bite_cd);LAY(CpStagePointer,dash_charges);LAY(CpStagePointer,chase_t);LAY(CpStagePointer,wedge);LAY(CpStagePointer,friend_rest);LAY(CpCombatCreature,pt_on);LAY(CpCombatCreature,pt_lvl);LAY(CpCombatCreature,pt_mlvl);LAY(CpStageSetup,group);LAY(CpStageWorld,fight);lay(&h,sizeof(CpStageFight));
    LAY(CpStageCreature,x);LAY(CpStageCreature,z);LAY(CpStageCreature,fx);LAY(CpStageCreature,fz);
    LAY(CpStageCreature,hp);LAY(CpStageCreature,stamina);LAY(CpStageCreature,speed);LAY(CpStageCreature,acceleration);
    LAY(CpStageCreature,turn_rate);LAY(CpStageCreature,home_x);LAY(CpStageCreature,home_z);LAY(CpStageCreature,goal_x);
    LAY(CpStageCreature,goal_z);LAY(CpStageCreature,species);LAY(CpStageCreature,dead);LAY(CpStageCreature,pivot);
    LAY(CpStageCreature,returning);LAY(CpStageCreature,roam_ticks);LAY(CpStageCreature,profile);LAY(CpStageCreature,omega);LAY(CpStageCreature,legs);LAY(CpStageCreature,sliding);
    LAY(CpCombatWorld,rng);LAY(CpCombatWorld,seed);LAY(CpCombatWorld,tick);LAY(CpCombatWorld,n);LAY(CpCombatWorld,hill);
    LAY(CpCombatWorld,n_hills);LAY(CpCombatWorld,c);LAY(CpCombatWorld,ev);LAY(CpCombatWorld,n_ev);LAY(CpCombatWorld,hash);LAY(CpCombatWorld,tok_on);LAY(CpCombatWorld,tok_last);
    LAY(CpStageCreature,slip_air);LAY(CpStageCreature,slip_y);LAY(CpStageCreature,slip_v);LAY(CpStageCreature,slip_start);LAY(CpStageCreature,slip_dx);LAY(CpStageCreature,slip_dz);
    LAY(CpCombatProfile,grip_traits);LAY(CpCombatProfile,grip_legs);
    LAY(CpCombatCreature,alive);LAY(CpCombatCreature,medium);LAY(CpCombatCreature,team);LAY(CpCombatCreature,prof);
    LAY(CpCombatCreature,x);LAY(CpCombatCreature,y);LAY(CpCombatCreature,fx);LAY(CpCombatCreature,fy);
    LAY(CpCombatCreature,hp);LAY(CpCombatCreature,stamina);LAY(CpCombatCreature,move);LAY(CpCombatCreature,phase);
    LAY(CpCombatCreature,ptick);LAY(CpCombatCreature,plen);LAY(CpCombatCreature,hit_mask);LAY(CpCombatCreature,dash_x);
    LAY(CpCombatCreature,dash_y);LAY(CpCombatCreature,stun_t);LAY(CpCombatCreature,bleed_t);LAY(CpCombatCreature,slow_t);
    LAY(CpCombatCreature,since_spend);LAY(CpCombatCreature,bleed_src);LAY(CpCombatCreature,burn_t);LAY(CpCombatCreature,burn_src);LAY(CpCombatCreature,verb);
    LAY(CpCombatCreature,verb_move);LAY(CpCombatCreature,verb_started);LAY(CpCombatCreature,verb_target);
    LAY(CpCombatCreature,verb_dir);LAY(CpCombatCreature,verb_ticks);LAY(CpCombatCreature,heading_x);
    LAY(CpCombatCreature,heading_y);LAY(CpCombatCreature,dmg_dealt);LAY(CpCombatCreature,dmg_taken);
    LAY(CpCombatCreature,stamina_spent);LAY(CpCombatCreature,hits);LAY(CpCombatCreature,hits_taken);
    LAY(CpCombatCreature,blocked);LAY(CpCombatCreature,dodged);LAY(CpCombatCreature,interrupted);
    LAY(CpCombatCreature,kills);LAY(CpCombatCreature,died_tick);LAY(CpCombatCreature,ctx_on);LAY(CpCombatCreature,vctx);LAY(CpCombatCreature,mctx);LAY(CpCombatCreature,over_t);LAY(CpCombatCreature,mspd);LAY(CpCombatCreature,kbx);LAY(CpCombatCreature,spd);LAY(CpCombatWorld,proj);lay(&h,sizeof(CpCombatProj));LAY(CpCombatCreature,lo);LAY(CpCombatCreature,cd);
    LAY(CpCombatLoadout,slot);LAY(CpCombatLoadout,sig_slot);LAY(CpCombatLoadout,pad);LAY(CpCombatLoadout,known);
    LAY(CpStageBot,rng);LAY(CpStageBot,kind);LAY(CpStageBot,spam_move);LAY(CpStageBot,delay);
    LAY(CpStageBot,reaction);LAY(CpStageBot,ranged_commit);LAY(CpStageBot,timer);
    LAY(CpStageBot,sidestep_first);LAY(CpStageBot,stalk_t);LAY(CpStageBot,stalk_sw);LAY(CpStageBot,stalk_dir);LAY(CpStageBot,fo_atk);LAY(CpStageBot,side_st);LAY(CpStageBot,side_t);LAY(CpStageBot,patience_lo);LAY(CpStageBot,patience_n);
    LAY(CpStageMotion,jog_k);LAY(CpStageMotion,sprint_k);LAY(CpStageMotion,wild_k);LAY(CpStageMotion,accel);
    LAY(CpStageMotion,brake);LAY(CpStageMotion,ease);LAY(CpStageMotion,turn_k);LAY(CpStageMotion,turn_min);
    LAY(CpStageMotion,turn_max);LAY(CpStageMotion,grip);LAY(CpStageMotion,pivot_k);LAY(CpStageMotion,pivot_mul);
    LAY(CpStageMotion,pivot_max);LAY(CpStageMotion,turn_slow);LAY(CpStageMotion,walk_fr);
    return h;
}
size_t cp_stage_world_size(void){
    return sizeof(CpStageWorld);
}
size_t cp_stage_snapshot_size(void){
    return SNAP_HEADER+SNAP_PAYLOAD;
}
static void put32(uint8_t *p,uint32_t v){
    for(int i=0;i<4;i++)p[i]=(uint8_t)(v>>(8*i));
}
static void put64(uint8_t *p,uint64_t v){
    for(int i=0;i<8;i++)p[i]=(uint8_t)(v>>(8*i));
}
static uint32_t get32(const uint8_t *p){
    return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;
}
static uint64_t get64(const uint8_t *p){
    return (uint64_t)get32(p)|(uint64_t)get32(p+4)<<32;
}
int cp_stage_snapshot(const CpStageWorld *w,uint8_t *out,size_t cap){
    if(!w||!out||cap<SNAP_HEADER+SNAP_PAYLOAD)return CP_STAGE_SNAP_ERR_SIZE;
    memcpy(out,"CPSTAGE",8);
    put32(out+8,CP_STAGE_SNAPSHOT_VERSION);
    put32(out+12,CP_STAGE_VERSION);
    put64(out+16,cp_stage_layout());
    put32(out+24,(uint32_t)SNAP_PAYLOAD);
    put32(out+28,0);
    put64(out+32,w->field_hash);
    put64(out+40,cp_stage_hash(w));
    memcpy(out+SNAP_HEADER,w,SNAP_PAYLOAD);
    return (int)(SNAP_HEADER+SNAP_PAYLOAD);
}
int cp_stage_restore(CpStageWorld *w,const uint8_t *in,size_t len,const CpStageField *field){
    if(!w||!in||len<SNAP_HEADER||memcmp(in,"CPSTAGE",8))return CP_STAGE_SNAP_ERR_MAGIC;
    if(get32(in+8)!=CP_STAGE_SNAPSHOT_VERSION)return CP_STAGE_SNAP_ERR_FORMAT;
    if(get32(in+12)!=CP_STAGE_VERSION)return CP_STAGE_SNAP_ERR_ENGINE;
    if(get64(in+16)!=cp_stage_layout())return CP_STAGE_SNAP_ERR_LAYOUT;
    if(get32(in+24)!=SNAP_PAYLOAD||get32(in+28)!=0||len!=SNAP_HEADER+SNAP_PAYLOAD)return CP_STAGE_SNAP_ERR_SIZE;
    const uint64_t field_hash=get64(in+32);
    if(field_hash&&(!field||field->hash!=field_hash))return CP_STAGE_SNAP_ERR_FIELD;
    CpStageWorld temp;
    memset(&temp,0,sizeof temp);
    memcpy(&temp,in+SNAP_HEADER,SNAP_PAYLOAD);
    temp.field=field_hash?field:NULL;
    if(temp.field_hash!=field_hash||cp_stage_hash(&temp)!=get64(in+40))return CP_STAGE_SNAP_ERR_HASH;
    temp.hash=get64(in+40);
    *w=temp;
    return CP_STAGE_SNAP_OK;
}
const char *cp_stage_snapshot_error(int code){
    switch(code){
        case CP_STAGE_SNAP_OK:return "ok";
        case CP_STAGE_SNAP_ERR_MAGIC:return "not a world snapshot (wrong magic)";
        case CP_STAGE_SNAP_ERR_FORMAT:return "snapshot format is newer or older than this build reads";
        case CP_STAGE_SNAP_ERR_ENGINE:return "snapshot was made by another engine version (CP_STAGE_VERSION); rebuild it from the scenario recipe";
        case CP_STAGE_SNAP_ERR_LAYOUT:return "snapshot memory layout differs from this build (different struct layout); rebuild it from the scenario recipe";
        case CP_STAGE_SNAP_ERR_SIZE:return "snapshot has the wrong size or a buffer is too small";
        case CP_STAGE_SNAP_ERR_FIELD:return "snapshot needs the island field it was made on (field missing or its hash differs)";
        case CP_STAGE_SNAP_ERR_HASH:return "snapshot is corrupt (state hash mismatch)";
        default:return "unknown snapshot error";
    }
}
int cp_stage_giant_add(CpStageWorld *w,float x,float z,float r){
    if(!w||!isfinite(x)||!isfinite(z)||!isfinite(r)||r<=0||ab(x)>1000||ab(z)>1000)return -1;
    for(int i=0;i<w->setup.n_obstacles;i++)if(w->setup.obstacles[i].type==CP_OBSTACLE_GIANT)return 0;
    if(w->setup.n_obstacles>=CP_STAGE_MAX_OBSTACLES)return -2;
    if(w->active>=0)for(int i=-1;i<w->setup.n;i++){        /* a fight keeps its own places: nobody in it is moved */
        const CpStageCreature *c=i<0?&w->player:&w->wild[i];
        if(length(c->x-x,c->z-z)<r+cp_combat_body_radius(&c->profile)+.1f)return -3;
    }
    float ax=w->setup.nest_x-x,az=w->setup.nest_z-z;
    const float l=length(ax,az);
    if(l<1.f)return -1;
    ax/=l;az/=l;
    w->setup.obstacles[w->setup.n_obstacles++]=(CpStageObstacle){x,z,r,CP_OBSTACLE_GIANT};
    for(int i=-1;i<w->setup.n;i++){
        CpStageCreature *c=i<0?&w->player:&w->wild[i];
        if(length(c->x-x,c->z-z)>=r+cp_combat_body_radius(&c->profile)+.1f)continue;
        c->x=x+ax*CP_GIANT_REACH_M;c->z=z+az*CP_GIANT_REACH_M;c->speed=0;
    }
    path_clear(w);
    w->hash=cp_stage_hash(w);
    return 1;
}
int cp_stage_attach_field(CpStageWorld *w,const CpStageField *f){
    if(!w||(f&&!field_ok(f)))return -1;
    if(w->field!=f)path_clear(w);
    w->field=f;
    return 0;
}
