/* Artillery A0: the launch and flight maths (docs/plans/artillery.md sections 3 and 4; brief docs/briefs/launch-a0.md).
 * Pure integer functions: int64 intermediates, no libm, no floats, no state. Nothing in the sim calls them yet.
 * Units: grams, millimetres, mm/s, permille. Constants come from the lab model (artillery_phys.js `C`); the lab marks most as starting values. */
#ifndef CPORE_LAUNCH_H
#define CPORE_LAUNCH_H
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Body and rock, as stored in the profile (plan 3.1). cp_launch_calc clamps every field to the range in the comment (the plan's own
 * clamps, widened only where the plan has none), so no input can overflow int64. */
typedef struct {
    int32_t body_g;      /* M, body mass, 1000..2000000 */
    int32_t stance_mm;   /* b, half stance width, 100..1200 */
    int32_t height_mm;   /* h, release height, 0..6000 */
    int32_t limb_mm;     /* L, limb length, 200..4000 */
    int32_t muscle_g;    /* m_thr, throw muscle, 0..body_g/2 (the plan share clamp is 0.04..0.20 x 1.15; the lab ape takes 0.40) */
    int32_t rock_g;      /* m, rock mass, 1..20000 */
    int32_t arms;        /* nA, 1 or 2 */
    int32_t brace_pm;    /* brace, 0..900 permille */
} CpLaunchIn;

enum { CP_TIP_STEADY = 0, CP_TIP_STUMBLES = 1, CP_TIP_FALLS = 2 };

typedef struct {
    int32_t limb_mass_g;   /* mA */
    int32_t lift_pm;       /* static torque / shoulder torque, permille, saturated at 100000; over 1000 = cannot lift */
    int32_t v_energy;      /* mm/s */
    int32_t v_joint;       /* mm/s */
    int32_t v;             /* release speed, mm/s; 0 if it cannot lift; at most 65535 so it fits uint16 */
    int32_t tip_wind_pm;   /* wind-up tip, permille (0 if it cannot lift) */
    int32_t tip_rel_pm;    /* release tip, permille (0 if it cannot lift) */
    int32_t tip_pm;        /* the larger of the two */
    int32_t tip_state;     /* CP_TIP_* from tip_pm: under 800 steady, under 1000 stumbles, else falls */
    int32_t can_lift;      /* 1 or 0 */
} CpLaunchOut;

void cp_launch_calc(const CpLaunchIn *in, CpLaunchOut *out);

/* ---- helpers, exposed for the tests ---- */
uint32_t cp_isqrt64(uint64_t n);      /* floor(sqrt(n)), binary search */
uint32_t cp_icbrt64(uint64_t n);      /* floor(cbrt(n)), binary search; n < 2^63 */
int32_t  cp_launch_sin_q14(int deg);  /* sin of a whole degree 0..90 (clamped), 16384 = 1 */
int32_t  cp_launch_cos_q14(int deg);

/* Rock geometry (plan 4, Flight): rock density 2300 kg/m3. */
int32_t  cp_launch_radius_mm(int32_t rock_g);   /* floor(cbrt(3 m / (4 pi rho))), at least 1 */
int32_t  cp_launch_drag_k(int32_t rock_g);      /* k x 1e-6 per metre: 0.6 Cd pi r^2 / m with Cd 0.5, 20815.8 / cbrt(m in g); integer cube root, radius not rounded; 1 g gives 20816 */

/* ---- flight: 8 sub-steps per 100 ms tick, 12.5 ms each ---- */
#define CP_LAUNCH_SUBSTEP_HZ 80
#define CP_LAUNCH_G_MMS2 9810

/* Position is x*64+f in 1/64 mm (f in 0..63) so the 12.5 ms steps do not drift; velocity is mm/s times 64. */
typedef struct {
    int32_t x, y, z;       /* mm */
    int16_t fx, fy, fz;    /* 1/64 mm, 0..63 */
    int32_t vx, vy, vz;    /* mm/s * 64 */
} CpLaunchBody;

/* Release: speed v mm/s, elevation in whole degrees 0..90, heading as a Q15 vector (32768 = 1; hx, hz need not be exactly unit). */
void cp_launch_start(CpLaunchBody *b, int32_t x, int32_t y, int32_t z, int32_t v_mms, int elev_deg, int32_t hx_q15, int32_t hz_q15);
/* One sub-step: gravity and quadratic drag (k from cp_launch_drag_k), velocity update then trapezoid position. */
void cp_launch_step(CpLaunchBody *b, int32_t k_e6);
int32_t cp_launch_speed_mms(const CpLaunchBody *b);

typedef struct {
    int32_t landed;        /* 1 if it came down to y <= 0 within the step cap */
    int32_t land_x, land_z;/* mm, linearly interpolated inside the last sub-step */
    int32_t apex_y;        /* mm, highest sub-step position */
    int32_t speed;         /* mm/s at the end of the landing sub-step */
    int32_t steps;         /* sub-steps taken */
} CpLaunchFlight;

/* Flat ground at y = 0, from (0, h, 0), heading Q15 (hx, hz). Stops at CP_LAUNCH_MAX_STEPS (30 s, like the lab). */
#define CP_LAUNCH_MAX_STEPS 2400
void cp_launch_fly(int32_t v_mms, int elev_deg, int32_t h_mm, int32_t rock_g, int32_t hx_q15, int32_t hz_q15, CpLaunchFlight *out);

#ifdef __cplusplus
}
#endif
#endif
