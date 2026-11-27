/* Steering for the stage creatures. See core/include/cpore/steer.h and docs/godot/LOCOMOTION.md. */
#include "cpore/steer.h"
#include <math.h>
#define DT .1f
#define RUN_BURST_ACC 1.7f
#define RUN_BURST_EASE 1.2f
static float clampf_(float x,float a,float b){
    return x<a?a:x>b?b:x;
}
static float abf_(float x){
    return x<0?-x:x;
}
static float minf_(float a,float b){
    return a<b?a:b;
}
static float maxf_(float a,float b){
    return a>b?a:b;
}
/* atan on [0,1], Abramowitz & Stegun 4.4.49 (error < 1e-5) */
static float atan01(float x){
    const float x2=x*x;
    return x*(.9998660f+x2*(-.3302995f+x2*(.1801410f+x2*(-.0851330f+x2*.0208351f))));
}
float cp_steer_atan2(float y,float x){
    const float ax=abf_(x),ay=abf_(y);
    float a;
    if(ax==0&&ay==0)return 0;
    if(ay<=ax)a=atan01(ay/ax);
    else a=1.57079633f-atan01(ax/ay);
    if(x<0)a=3.14159265f-a;
    return y<0?-a:a;
}
void cp_steer_body(const CpStageMotion *m,float r,int legs,CpSteerBody *b){
    if(legs<1)legs=4;
    if(legs>8)legs=8;
    const float big=maxf_(r-.6f,0);
    const float grip_legs=clampf_(.7f+.1f*(float)legs,.8f,1.5f);
    b->r=r;
    b->turn0=clampf_(m->turn_k*sqrtf(9.81f/r),m->turn_min,m->turn_max);
    b->alpha=m->ang_k*9.81f/r;
    b->a_lat=m->grip*grip_legs/(1+m->grip_mass*big);
    b->pivot_rate=clampf_(m->pivot_mul*b->turn0,3,m->pivot_max);
    b->acc=m->accel/(1+m->acc_mass*big);
    b->brk=m->brake/(1+m->acc_mass*big);
    b->climb=(m->climb_base+m->climb_legs*((float)legs-2)/6)/(1+.06f*big);
    b->stall=b->climb*m->stall_mul;
    b->slide=b->stall*m->slide_mul;
    b->can_pivot=r<=m->pivot_r;
}
float cp_steer_slope(const CpStageMotion *m,const CpSteerBody *b,float grade){
    if(grade>=0){
        const float t=1-grade/b->stall;
        return t<=0?0:sqrtf(t);
    }
    const float d=-grade;
    if(d<=.2f)return 1+m->down_gain*d/.2f;
    return maxf_(1+m->down_gain-(d-.2f)*(1+m->down_gain)*1.25f,.4f);
}
float cp_steer_slide(const CpStageMotion *m,const CpSteerBody *b,float g){
    return g>b->slide+.0001f?minf_(m->slide_k*(g-b->slide)+.4f,5):0;
}
float cp_steer_tick(const CpStageMotion *m,const CpSteerBody *b,CpSteer *s,float dx,float dz,float wanted,float jog,float slope){
    const float n=sqrtf(dx*dx+dz*dz),old=s->speed;
    float dot=1,cross=0,err=0;
    const int has=n>.00001f;
    if(has){
        dx/=n;
        dz/=n;
        dot=s->fx*dx+s->fz*dz;
        cross=s->fz*dx-s->fx*dz;
        err=cp_steer_atan2(cross,dot);
    }
    const float pivot_v=m->pivot_k*jog;
    if(has&&!s->pivot&&b->can_pivot&&dot<-.5f&&old<=pivot_v)s->pivot=1;
    if(s->pivot&&(dot>.5f||!has))s->pivot=0;
    /* the speed the creature wants: the order's, less for a sharp turn (it brakes into the corner), nothing while pivoting */
    float wt=wanted*clampf_(n,0,1);
    if(s->pivot)wt=0;
    else if(has){
        float f=dot>=0?(1-m->turn_slow)+m->turn_slow*dot:(1-m->turn_slow)*clampf_(1+2*dot,0,1);
        if(!b->can_pivot)f=maxf_(f,m->creep);       /* a big body keeps rolling through a U-turn */
        wt*=f;
    }
    wt*=slope;
    /* A54: a run (wanted well above the jog) bursts: the acceleration cap and the ease are raised so a creature reaches its gallop speed in
     * about half a second from a walk or a standstill (starting values; measured in docs/evidence/loco/creature-feedback/gallop.md). */
    const int burst=has&&wanted>1.25f*jog&&wt>old;
    float dv=(wt-old)*(burst?minf_(1.f,m->ease*RUN_BURST_EASE):m->ease);
    dv=clampf_(dv,-b->brk*DT,b->acc*(burst?RUN_BURST_ACC:1.f)*DT);
    float v=old+dv;
    if(v<.015f&&wt<.015f)v=0;
    /* yaw: angular acceleration towards a yaw rate that brakes in time for the remaining angle */
    float rate=b->turn0;
    if(s->pivot)rate=b->pivot_rate;
    else if(v>.001f&&b->a_lat/v<rate)rate=b->a_lat/v;
    const float alpha=s->pivot?b->alpha*2:b->alpha;
    float wd=0;
    if(has){
        const float ae=abf_(err);
        wd=minf_(rate,sqrtf(1.7f*alpha*ae));
        wd=minf_(wd,ae/DT);
        if(err<0)wd=-wd;
    }
    s->omega+=clampf_(wd-s->omega,-alpha*DT,alpha*DT);
    if(s->omega>b->pivot_rate)s->omega=b->pivot_rate;
    if(s->omega<-b->pivot_rate)s->omega=-b->pivot_rate;
    float th=s->omega*DT;
    if(has&&abf_(th)>abf_(err)){
        th=err;
        s->omega=err/DT;
    }
    if(th!=0){
        const float t2=th*th,co=1-t2/2+t2*t2/24-t2*t2*t2/720,si=th-th*t2/6+th*t2*t2/120-th*t2*t2*t2/5040;
        const float fx=s->fx*co+s->fz*si;
        s->fz=s->fz*co-s->fx*si;
        s->fx=fx;
        const float k=sqrtf(s->fx*s->fx+s->fz*s->fz);
        s->fx/=k;
        s->fz/=k;
    }
    s->speed=v;
    return v;
}
void cp_steer_carrot(const float (*path)[2],int n,int first,float px,float pz,float look,float *ox,float *oz){
    float ax=px,az=pz;
    for(int i=first;i<n;i++){
        const float bx=path[i][0],bz=path[i][1],len=sqrtf((bx-ax)*(bx-ax)+(bz-az)*(bz-az));
        if(len>=look&&len>.00001f){
            *ox=ax+(bx-ax)*(look/len);
            *oz=az+(bz-az)*(look/len);
            return;
        }
        look-=len;
        ax=bx;
        az=bz;
    }
    *ox=ax;
    *oz=az;
}

/* Path speed (CP_STAGE_VERSION 5, faceoff-1 follow-up): at game speed (M 2.16) a big body covers more ground per second than its turn radius
 * (v^2 / a_lat) allows on a narrow ramp or past a corner, so the speed an order asks for on a planned path is capped by what the body can
 * still steer. Starting values, tested by tests/test_routes.c and tests/test_steer.c.
 *  1. Pure pursuit: the body is `err` off the carrot `look` metres ahead, and closing that takes curvature 2 sin(err)/look, so v <= sqrt(a_lat look / (2 sin err)).
 *  1b. Misaligned (more than about 30 degrees off the carrot): at most the walking speed `jog`.
 *  2. Corners: the waypoint ahead where the path bends by theta is taken at v_c = sqrt(a_lat R) with R = 1.5 r + 1.5 m (less for a sharper bend), and the
 *     speed before it falls as sqrt(v_c^2 + 2 * 0.8 brk d) (brk is the body's real brake, so it is in time).
 * The result is never below `floor` (a small body is not slowed below what it can already do). */
float cp_steer_path_speed(const CpSteerBody *b,const float (*path)[2],int n,int first,float px,float pz,float fx,float fz,float look,float speed,float jog){
    float cap=speed;
    if(n<=0||first>=n)return cap;
    const float lat=b->a_lat>.1f?b->a_lat:.1f;
    /* 1: the carrot is `look` ahead along the path; its bearing against the heading sets the curvature */
    {
        float cx,cz;
        cp_steer_carrot(path,n,first,px,pz,look,&cx,&cz);
        float dx=cx-px,dz=cz-pz;const float dn=sqrtf(dx*dx+dz*dz);
        if(dn>.5f){
            dx/=dn;dz/=dn;
            const float dot=fx*dx+fz*dz,cross=fx*dz-fz*dx;
            const float sn=dot<0?1.f:abf_(cross);
            if(sn>.02f){const float v=sqrtf(lat*look/(2*sn));if(v<cap)cap=v;}
            /* a body that is not yet pointing along the path turns at its walking speed (the speed the route certification already walked it at):
             * full speed returns as the heading closes to within about 30 degrees */
            if(jog<cap){float t=(dot-.85f)/.15f;t=t<0?0:(t>1?1:t);const float v=jog+(cap-jog)*t;if(v<cap)cap=v;}
        }
    }
    /* 2: corners ahead */
    {
        float ax=px,az=pz,d=0;
        for(int i=first;i<n-1&&d<80;i++){
            const float ux=path[i][0]-ax,uz=path[i][1]-az,ul=sqrtf(ux*ux+uz*uz);
            const float vx=path[i+1][0]-path[i][0],vz=path[i+1][1]-path[i][1],vl=sqrtf(vx*vx+vz*vz);
            d+=ul;
            if(ul>.001f&&vl>.001f){
                const float c=(ux*vx+uz*vz)/(ul*vl);   /* cos of the bend */
                if(c<.97f){
                    float k=.5f*(1+c);k=k<.1f?.1f:k;   /* 1 at a slight bend, 0.1 at a U-turn */
                    const float vc=sqrtf(lat*(1.5f*b->r+1.5f)*k);
                    const float v=sqrtf(vc*vc+2*.8f*b->brk*d);
                    if(v<cap)cap=v;
                }
            }
            ax=path[i][0];az=path[i][1];
        }
    }
    return cap;
}

/* A59 starting values; validation and rationale: docs/evidence/sim/slope-grip.md.
 * Adhesion establishes a 75-degree floor; all bonuses are presence-only. */
#ifndef CP_GRIP_BASE_DEG
#define CP_GRIP_BASE_DEG 51.6f   /* the pre-A59 global grade ceiling: plain bodies keep the island passable (docs/evidence/sim/slope-grip.md) */
#endif
float cp_stage_grip_deg(const CpCombatProfile *p,int legs){
    unsigned t=p->grip_traits;
    if(p->grip_legs)legs=p->grip_legs;
    float d=CP_GRIP_BASE_DEG;
    if(t&CP_GRIP_CLAW)d+=10;
    if(t&CP_GRIP_ARM)d+=8;
    if(t&CP_GRIP_CLING)d+=20;
    if(legs>=6)d+=8;
    if(t&CP_GRIP_LOW)d+=5;
    if(t&CP_GRIP_TAIL)d+=5;
    if(cp_combat_body_radius(p)>3)d-=5;   /* heavy: bigger than the 3 m hero-size body the island tests walk */
    /* Hooves: no penalty until a substrate map lets them slip on rock only (a global -5 broke island travel for the hoofed starters). */
    if(t&CP_GRIP_CLING){if(d<75)d=75;if(d>80)d=80;}
    else if(d>70)d=70;
    return d;
}
float cp_stage_grip_grade(const CpCombatProfile *p,int legs){
    float d=cp_stage_grip_deg(p,legs);
    /* Fixed polynomial sin/cos, no platform trig. Preserve the old exact grade at 51.6 degrees. */
    if(d==51.6f)return CP_STEER_GRADE_MAX;
    float x=d*.017453292519943295f,x2=x*x;
    float si=x*(1+x2*(-1.f/6+x2*(1.f/120+x2*(-1.f/5040+x2/362880))));
    float co=1+x2*(-1.f/2+x2*(1.f/24+x2*(-1.f/720+x2*(1.f/40320-x2/3628800))));
    return si/co;
}
void cp_steer_creature(const CpStageMotion *m,const CpStageCreature *c,CpSteerBody *b){
    cp_steer_body(m,cp_combat_body_radius(&c->profile),c->legs,b);
    /* The leg-derived slide limit (capped at the old 1.26 ceiling) is kept, and adaptations above the plain 51.6 add to it; a penalty
     * (heavy body) lowers it. A plain 4-leg body is exactly the pre-A59 ceiling, a 2-leg body still slides earlier than that. */
    const float g=cp_stage_grip_grade(&c->profile,c->legs);
    float leg=b->slide<CP_STEER_GRADE_MAX?b->slide:CP_STEER_GRADE_MAX;
    if(g>CP_STEER_GRADE_MAX)leg+=g-CP_STEER_GRADE_MAX;
    b->slide=leg<g?leg:g;
    /* Adaptations above the plain 51.6 raise the standing/climb limits by the same margin (suckers hold their whole grip); never past grip. */
    const float bonus=g>CP_STEER_GRADE_MAX?g-CP_STEER_GRADE_MAX:0;
    b->climb+=bonus;b->stall+=bonus;
    if(c->profile.grip_traits&CP_GRIP_CLING){b->climb=g;if(b->stall<g)b->stall=g;}
    if(b->climb>g)b->climb=g;   /* the old use sites capped climb at 1.26 themselves; now the cap is the body's own grip. Stall is left as on main. */
}
