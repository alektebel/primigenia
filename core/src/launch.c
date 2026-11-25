/* Artillery A0: launch and flight maths. See launch.h. Integer only; divides truncate except lift and the two tips, which round to nearest.
 * Overflow budget (clamped inputs): the largest intermediates are about 1.4e17 (torque) and 4.3e17 (drag product, k at most 30000) and 6e16 (release tip), under 9.2e18. */
#include "cpore/launch.h"

static int64_t clampi(int64_t v, int64_t lo, int64_t hi) { return v < lo ? lo : (v > hi ? hi : v); }

uint32_t cp_isqrt64(uint64_t n) {
    uint64_t lo = 0, hi = 4294967295u;
    while (lo < hi) { uint64_t mid = lo + (hi - lo + 1) / 2; if (mid * mid <= n) lo = mid; else hi = mid - 1; }
    return (uint32_t)lo;
}
uint32_t cp_icbrt64(uint64_t n) {
    uint64_t lo = 0, hi = 2097151u;   /* 2^21 cubed is 2^63 */
    while (lo < hi) { uint64_t mid = lo + (hi - lo + 1) / 2; if (mid * mid * mid <= n) lo = mid; else hi = mid - 1; }
    return (uint32_t)lo;
}

static const int16_t SIN_Q14[91] = {
    0,286,572,857,1143,1428,1713,1997,2280,2563,2845,3126,3406,3686,3964,4240,4516,4790,5063,5334,5604,5872,6138,6402,6664,6924,7182,7438,7692,7943,8192,8438,8682,8923,9162,9397,9630,9860,10087,10311,10531,10749,10963,11174,11381,11585,11786,11982,12176,12365,12551,12733,12911,13085,13255,13421,13583,13741,13894,14044,14189,14330,14466,14598,14726,14849,14968,15082,15191,15296,15396,15491,15582,15668,15749,15826,15897,15964,16026,16083,16135,16182,16225,16262,16294,16322,16344,16362,16374,16382,16384
};
int32_t cp_launch_sin_q14(int deg) { return SIN_Q14[clampi(deg, 0, 90)]; }
int32_t cp_launch_cos_q14(int deg) { return SIN_Q14[90 - clampi(deg, 0, 90)]; }

/* ---- launch (plan 3.2) ---- */
void cp_launch_calc(const CpLaunchIn *in, CpLaunchOut *o) {
    int64_t M = clampi(in->body_g, 1000, 2000000);
    int64_t b = clampi(in->stance_mm, 100, 1200);
    int64_t h = clampi(in->height_mm, 0, 6000);
    int64_t L = clampi(in->limb_mm, 200, 4000);
    int64_t mt = clampi(in->muscle_g, 0, M / 2);
    int64_t m = clampi(in->rock_g, 1, 20000);
    int64_t nA = clampi(in->arms, 1, 2);
    int64_t br = clampi(in->brace_pm, 0, 900);

    /* limb mass mA = 0.02 M L^1.5 + 0.12 m_thr; L^1.5 in micro-units (m^1.5) is isqrt(L^3 * 1000) with L in mm, one division at the end */
    int64_t l15 = cp_isqrt64((uint64_t)(L * L * L * 1000));
    int64_t mA = (M * l15 + 6000000 * mt) / 50000;   /* in mg: tiny bodies need the resolution */
    /* size factor sz = cbrt(M / 70 kg), in 1e-5 */
    int64_t sz5 = cp_icbrt64((uint64_t)(M * 14285714286LL));
    /* shoulder torque in micro N m: nA * 1.5e5 * (0.3 m_thr / (1060 * 0.12)) * 0.04 * sz = 14.15 nA m_thr[kg] sz N m = nA m_thr[g] sz5 * 2250 / 159 / 100000 mN m */
    int64_t tau = nA * mt * sz5 * 2250000 / (159 * 100000);
    /* static torque (m g L + mA g L / 2) in micro N m */
    int64_t stat = (2000 * m + mA) * L * 981 / 200000;
    int64_t lift = tau > 0 ? (stat * 1000 + tau / 2) / tau : 100000;   /* rounded to nearest, as the plan prints it */
    if (lift > 100000) lift = 100000;
    int can = (tau > 0 && stat <= tau);
    o->limb_mass_g = (int32_t)(mA / 1000); o->lift_pm = (int32_t)lift; o->can_lift = can;
    o->v_energy = o->v_joint = o->v = 0;
    o->tip_wind_pm = o->tip_rel_pm = o->tip_pm = 0; o->tip_state = CP_TIP_STEADY;
    /* speed by energy: sqrt(2 * 0.6 * 60 J/kg * m_thr / (m + mA/3)), in mm/s; 3m + mA is 3 x the effective mass, in mg */
    int64_t m3 = 3000 * m + mA;
    int64_t ve = cp_isqrt64((uint64_t)(216000000000LL * mt / m3));
    /* speed by joint: 28 rad/s * (1 - lift) * L, lift in permille as printed */
    int64_t vj = can ? 28 * L * (1000 - lift) / 1000 : 0;
    o->v_energy = (int32_t)(ve > 2000000 ? 2000000 : ve);
    o->v_joint = (int32_t)vj;
    if (!can) return;
    int64_t v = ve < vj ? ve : vj;
    if (v > 65535) v = 65535;   /* stored as uint16 mm/s */
    o->v = (int32_t)v;
    /* tip, wind-up: ((m + mA/2) L 0.9 / (M + m)) / (b (1 + brace)), in permille */
    int64_t xcom_um = ((2000 * m + mA) * L * 9) / (20 * (M + m));   /* x_com in micrometres: rounding it to mm first loses 6 % */
    int64_t twd = b * (1000 + br);
    int64_t tw = (xcom_um * 1000 + twd / 2) / twd;
    /* tip, release: (m + mA/3) v^2 / (2 arc) * h / (M g b (1 + brace)), arc = 0.6 sz + 2.8 L (in 1e-2 mm below) */
    int64_t arc100 = 6 * sz5 / 10 + 280 * L;
    int64_t a1k = 50000 * v * v / arc100;            /* mm/s2 x 1000 */
    int64_t t1 = (m3 * a1k + 3 * M * 500) / (3 * M * 1000);   /* m3 is in mg, which is the x1000 of the permille */
    int64_t trd = (int64_t)CP_LAUNCH_G_MMS2 * b * (1000 + br);
    int64_t tr = (t1 * h * 1000 + trd / 2) / trd;
    o->tip_wind_pm = (int32_t)(tw > 1000000 ? 1000000 : tw);
    o->tip_rel_pm = (int32_t)(tr > 1000000 ? 1000000 : tr);
    int64_t tip = tw > tr ? tw : tr;
    if (tip > 1000000) tip = 1000000;
    o->tip_pm = (int32_t)tip;
    o->tip_state = tip >= 1000 ? CP_TIP_FALLS : (tip >= 800 ? CP_TIP_STUMBLES : CP_TIP_STEADY);
}

/* ---- rock and flight (plan 4) ---- */
int32_t cp_launch_radius_mm(int32_t rock_g) {
    int64_t m = clampi(rock_g, 1, 20000);
    /* r^3 = 3 m / (4 pi 2300): in mm^3 and grams that is 103.81 m */
    int64_t r = cp_icbrt64((uint64_t)(m * 10381 / 100));
    return (int32_t)(r < 1 ? 1 : r);
}
int32_t cp_launch_drag_k(int32_t rock_g) {
    int64_t m = clampi(rock_g, 1, 20000);
    /* k = 0.6 Cd pi r^2 / m with Cd 0.5 and r^3 = 3 m / (4 pi 2300) is 20815.8187 / cbrt(m in g), x 1e-6 per metre.
     * The radius is not rounded: rounding it to mm put range up to 7 % off the lab. c = cbrt(m) * 1e4. */
    int64_t c = cp_icbrt64((uint64_t)(m * 1000000000000LL));
    return (int32_t)((208158187 + c / 2) / c);
}

void cp_launch_start(CpLaunchBody *b, int32_t x, int32_t y, int32_t z, int32_t v, int elev, int32_t hx, int32_t hz) {
    int64_t vv = clampi(v, 0, 200000);
    int64_t vh = (vv * cp_launch_cos_q14(elev) + 8192) >> 14;
    int64_t vy = (vv * cp_launch_sin_q14(elev) + 8192) >> 14;
    b->x = x; b->y = y; b->z = z; b->fx = b->fy = b->fz = 0;
    b->vx = (int32_t)(((vh * hx + 16384) >> 15) * 64);
    b->vz = (int32_t)(((vh * hz + 16384) >> 15) * 64);
    b->vy = (int32_t)(vy * 64);
}
int32_t cp_launch_speed_mms(const CpLaunchBody *b) {
    int64_t s = (int64_t)b->vx * b->vx + (int64_t)b->vy * b->vy + (int64_t)b->vz * b->vz;
    return (int32_t)(cp_isqrt64((uint64_t)s) / 64);
}
static int64_t rdiv(int64_t n, int64_t d) { return (n >= 0 ? n + d / 2 : n - d / 2) / d; }
static void adv(int32_t *p, int16_t *f, int32_t vo, int32_t vn) {
    /* 1/64 mm per 12.5 ms: v64 / 80 per step; trapezoid = mean of old and new velocity */
    int64_t q = (int64_t)*p * 64 + *f + rdiv((int64_t)vo + vn, 160);
    int64_t fl = q >= 0 ? q / 64 : -((-q + 63) / 64);
    *p = (int32_t)fl; *f = (int16_t)(q - fl * 64);
}
void cp_launch_step(CpLaunchBody *b, int32_t k) {
    int64_t kk = clampi(k, 0, 30000);
    int64_t s = (int64_t)b->vx * b->vx + (int64_t)b->vy * b->vy + (int64_t)b->vz * b->vz;
    int64_t sp = cp_isqrt64((uint64_t)s);                 /* speed * 64 */
    /* dv = k[1/m] * speed[m/s] * v * dt; in the x64 scale that is k_e6 * speed64 * v64 / (1e6 * 64000 * 80) */
    const int64_t D = 5120000000000LL;
    int32_t nx = b->vx - (int32_t)(kk * sp * b->vx / D);
    int32_t nz = b->vz - (int32_t)(kk * sp * b->vz / D);
    int32_t ny = b->vy - (int32_t)(kk * sp * b->vy / D) - (int32_t)((int64_t)CP_LAUNCH_G_MMS2 * 64 / CP_LAUNCH_SUBSTEP_HZ);
    adv(&b->x, &b->fx, b->vx, nx); adv(&b->y, &b->fy, b->vy, ny); adv(&b->z, &b->fz, b->vz, nz);
    b->vx = nx; b->vy = ny; b->vz = nz;
}

void cp_launch_fly(int32_t v, int elev, int32_t h, int32_t rock_g, int32_t hx, int32_t hz, CpLaunchFlight *o) {
    CpLaunchBody b;
    int32_t k = cp_launch_drag_k(rock_g);
    o->landed = 0; o->land_x = o->land_z = 0; o->apex_y = h; o->speed = 0; o->steps = 0;
    cp_launch_start(&b, 0, h, 0, v, elev, hx, hz);
    for (int i = 0; i < CP_LAUNCH_MAX_STEPS; i++) {
        int64_t px = (int64_t)b.x * 64 + b.fx, py = (int64_t)b.y * 64 + b.fy, pz = (int64_t)b.z * 64 + b.fz;
        cp_launch_step(&b, k);
        o->steps = i + 1;
        int64_t qx = (int64_t)b.x * 64 + b.fx, qy = (int64_t)b.y * 64 + b.fy, qz = (int64_t)b.z * 64 + b.fz;
        if (b.y > o->apex_y) o->apex_y = b.y;
        if (qy <= 0 && b.vy < 0) {
            int64_t den = py - qy;   /* > 0 */
            o->land_x = (int32_t)rdiv((px * den + (qx - px) * py), den * 64);
            o->land_z = (int32_t)rdiv((pz * den + (qz - pz) * py), den * 64);
            o->speed = cp_launch_speed_mms(&b);
            o->landed = 1;
            return;
        }
    }
}
