/* Artillery A0: launch and flight maths (docs/plans/artillery.md 3.3 and 4; brief docs/briefs/launch-a0.md).
 * 1. pinned vectors (re-pinned once from the C; the plan's own value and the lab's are listed beside each)
 * 2. each vector against the lab model within 0.5 %
 * 3. properties: baby cannot lift, interior best arm, heavier rock slower, bracing never hurts, wider stance never worse
 * 4. fuzz 1e6 over the whole clamp range against a long double reference (wraparound would show as garbage; run it under -fsanitize=undefined too)
 * 5. flight against a long double copy of the lab's 1 ms integrator on 20 random cases, and the integrator at 60 m/s
 * The last line prints a hash of every output; make launch-test requires the same hash from every compiler and -O level. */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <math.h>
#include "cpore/launch.h"

static int fails = 0;
#define CHECK(c, ...) do { if (!(c)) { fails++; printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

static uint64_t H = 1469598103934665603ULL;
static void hash(int64_t v) { for (int i = 0; i < 8; i++) { H ^= (uint64_t)(v >> (8 * i)) & 255; H *= 1099511628211ULL; } }
static uint64_t rs = 88172645463325252ULL;
static uint64_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs; }
static int32_t rr(int32_t lo, int32_t hi) { return lo + (int32_t)(rnd() % (uint64_t)(hi - lo + 1)); }

typedef struct { CpLaunchIn in; int32_t mA, lift, vE, vJ, v, tw, tr, state;
                 int32_t plan_v, lab_v; } LV;
/* in: M g, b, h, L mm, m_thr g, rock g, nA, brace. plan_v / lab_v: release speed in the plan table and in artillery_phys.js (mm/s). */
static const LV LVS[10] = {
 {{39000,300,750,750,3900,500,1,200},       974,160,18450,17640,17640,47,269,0, 17640,17641},
 {{39000,300,750,750,3900,1000,1,200},      974,241,14558,15939,14558,70,295,0, 14563,14558},
 {{80000,400,1100,1000,16000,2000,1,400},  3520,156,19053,23632,19053,74,421,0, 19054,19053},
 {{140000,440,1450,1300,28000,2000,1,400}, 7510,147,21157,31049,21157,77,393,0, 21158,21158},
 {{140000,440,1450,1300,56000,2000,1,400},10870, 95,26776,32942,26776,99,786,0, 26777,26777},
 {{260000,620,1900,1600,52000,5000,2,350},16764, 92,18804,40678,18804,87,308,0, 18806,18804},
 {{8000,180,400,250,500,2000,1,0},           80,1457,4214,0,0,0,0,0, 0,0},
 {{150000,500,1400,3600,25000,2000,1,0},  23491,1064,13531,0,0,0,0,0, 0,0},
 {{45000,150,1300,1300,9000,2000,1,0},     2414, 372,15200,22859,15200,532,1530,2, 15201,15200},
 {{48000,300,800,600,4800,1000,1,200},     1022, 148,16055,14313,14313,46,293,0, 14313,14305},
};

typedef struct { int32_t v, el, h, m; int32_t steps, x, apex, spd; int32_t lab_x; } FV;
/* land x, apex and speed: pinned; lab_x is the lab's 1 ms integrator (exact radius), mm */
static const FV FVS[8] = {
 {17640,40,900,500, 189,30418,7246,17091, 30414},
 {14560,40,900,1000, 159,21589,5287,14657, 21581},
 {23900,30,1800,2000, 204,50420,8865,22982, 50410},
 {22300,40,2200,5000, 243,50146,12426,22186, 50134},
 {15000,40,1200,1000, 166,23121,5850,15250, 23114},
 {10000,45,1000,500, 126,10883,3519,10794, 10877},
 {44100,7,900,80, 97,47216,2267,35379, 47229},
 {6100,45,500,50, 79,4169,1439,6803, 4166},
};

static void calc(int32_t M, int32_t b, int32_t h, int32_t L, int32_t mt, int32_t m, int32_t nA, int32_t br, CpLaunchOut *o) {
    CpLaunchIn in = { M, b, h, L, mt, m, nA, br }; cp_launch_calc(&in, o);
}
static void hout(const CpLaunchOut *o) {
    hash(o->limb_mass_g); hash(o->lift_pm); hash(o->v_energy); hash(o->v_joint); hash(o->v);
    hash(o->tip_wind_pm); hash(o->tip_rel_pm); hash(o->tip_pm); hash(o->tip_state); hash(o->can_lift);
}

/* ---- long double reference of the same formulas (no integer rounding) ---- */
typedef struct { long double mA, lift, vE, vJ, v, tw, tr; int can; } Ref;
static Ref ref(const CpLaunchIn *in0, long double v_override_mms) {
    CpLaunchIn c = *in0; /* the same clamps as the C */
    if (c.body_g < 1000) c.body_g = 1000;
    if (c.body_g > 2000000) c.body_g = 2000000;
    if (c.stance_mm < 100) c.stance_mm = 100;
    if (c.stance_mm > 1200) c.stance_mm = 1200;
    if (c.height_mm < 0) c.height_mm = 0;
    if (c.height_mm > 6000) c.height_mm = 6000;
    if (c.limb_mm < 200) c.limb_mm = 200;
    if (c.limb_mm > 4000) c.limb_mm = 4000;
    if (c.muscle_g < 0) c.muscle_g = 0;
    if (c.muscle_g > c.body_g / 2) c.muscle_g = c.body_g / 2;
    if (c.rock_g < 1) c.rock_g = 1;
    if (c.rock_g > 20000) c.rock_g = 20000;
    if (c.arms < 1) c.arms = 1;
    if (c.arms > 2) c.arms = 2;
    if (c.brace_pm < 0) c.brace_pm = 0;
    if (c.brace_pm > 900) c.brace_pm = 900;
    long double M = c.body_g / 1000.0L, L = c.limb_mm / 1000.0L, mt = c.muscle_g / 1000.0L, m = c.rock_g / 1000.0L, b = c.stance_mm / 1000.0L, h = c.height_mm / 1000.0L, br = c.brace_pm / 1000.0L;
    Ref r; long double sz = cbrtl(M / 70), mA = 0.02L * M * powl(L, 1.5L) + 0.12L * mt;
    long double tau = c.arms * 1.5e5L * (0.3L * mt / (1060 * 0.12L)) * 0.04L * sz;
    long double st = m * 9.81L * L + mA * 9.81L * L / 2;
    r.mA = mA * 1000; r.lift = tau > 0 ? st / tau * 1000 : 1e5L; r.can = tau > 0 && st <= tau;
    long double me = m + mA / 3;
    r.vE = sqrtl(2 * 0.6L * 60 * mt / me) * 1000;
    r.vJ = r.can ? 28 * (1 - st / tau) * L * 1000 : 0;
    r.v = r.can ? (r.vE < r.vJ ? r.vE : r.vJ) : 0;
    if (r.v > 65535) r.v = 65535;
    long double v = (v_override_mms >= 0 ? v_override_mms : r.v) / 1000.0L, arc = 0.6L * sz + 2.8L * L, a = v * v / (2 * arc);
    r.tw = ((m + mA / 2) * L * 0.9L / (M + m)) / (b * (1 + br)) * 1000;
    r.tr = me * a * h / (M * 9.81L * b * (1 + br)) * 1000;
    return r;
}
static int near(long double got, long double want, long double rel, long double abs) { long double d = fabsl(got - want); return d <= abs + rel * fabsl(want); }

/* the lab's fly(): semi-implicit Euler at 1 ms, exact radius; returns landing x in mm */
static long double lab_fly(long double v, int deg, long double h, long double mass_kg) {
    const long double PI = 3.14159265358979323846L, rho = 2300, g = 9.81L;
    long double r = cbrtl(3 * mass_kg / (4 * PI * rho)), k = 1.2L * 0.5L * PI * r * r / (2 * mass_kg), dt = 0.001L;
    long double ang = deg * PI / 180, x = 0, y = h, vx = v * cosl(ang), vy = v * sinl(ang);
    for (int i = 0; i < 30000; i++) {
        long double sp = hypotl(vx, vy), px = x, py = y;
        vx += -k * sp * vx * dt; vy += (-g - k * sp * vy) * dt; x += vx * dt; y += vy * dt;
        if (y <= 0 && vy < 0) return (px + (x - px) * (py / (py - y))) * 1000;
    }
    return -1;
}

static void vectors(void) {
    for (int i = 0; i < 10; i++) {
        const LV *e = &LVS[i]; CpLaunchOut o; cp_launch_calc(&e->in, &o);
        CHECK(o.limb_mass_g == e->mA && o.lift_pm == e->lift && o.v_energy == e->vE && o.v_joint == e->vJ && o.v == e->v &&
              o.tip_wind_pm == e->tw && o.tip_rel_pm == e->tr && o.tip_state == e->state && o.can_lift == (e->v > 0),
              "L%d got mA %d lift %d vE %d vJ %d v %d tip %d/%d st %d", i + 1, o.limb_mass_g, o.lift_pm, o.v_energy, o.v_joint, o.v, o.tip_wind_pm, o.tip_rel_pm, o.tip_state);
        CHECK(near(o.v, e->lab_v, 0.005L, 1), "L%d v %d vs lab %d", i + 1, o.v, e->lab_v);
        CHECK(near(o.v, e->plan_v, 0.005L, 1), "L%d v %d vs plan %d", i + 1, o.v, e->plan_v);
        Ref r = ref(&e->in, o.v);
        if (o.can_lift) CHECK(near(o.tip_rel_pm, r.tr, 0.005L, 1) && near(o.tip_wind_pm, r.tw, 0.005L, 1), "L%d tip %d/%d vs ref %.1Lf/%.1Lf", i + 1, o.tip_wind_pm, o.tip_rel_pm, r.tw, r.tr);
        hout(&o);
    }
    /* L9 falls, L8 and L7 cannot lift */
    CpLaunchOut o; cp_launch_calc(&LVS[8].in, &o); CHECK(o.tip_state == CP_TIP_FALLS, "L9 must fall");
    for (int i = 0; i < 8; i++) {
        const FV *e = &FVS[i]; CpLaunchFlight f; cp_launch_fly(e->v, e->el, e->h, e->m, 32768, 0, &f);
        CHECK(f.landed && f.steps == e->steps && f.land_x == e->x && f.apex_y == e->apex && f.speed == e->spd && f.land_z == 0,
              "F%d got steps %d x %d apex %d spd %d z %d", i + 1, f.steps, f.land_x, f.apex_y, f.speed, f.land_z);
        CHECK(near(f.land_x, e->lab_x, 0.005L, 0), "F%d x %d vs lab %d", i + 1, f.land_x, e->lab_x);
        long double lf = lab_fly(e->v / 1000.0L, e->el, e->h / 1000.0L, e->m / 1000.0L);
        CHECK(near(lf, e->lab_x, 0.0005L, 2), "F%d long double lab copy %.0Lf vs js %d", i + 1, lf, e->lab_x);
        hash(f.steps); hash(f.land_x); hash(f.land_z); hash(f.apex_y); hash(f.speed);
    }
}

static void properties(void) {
    CpLaunchOut o;
    /* baby cannot lift; the plan's other cannot-lift cases */
    calc(8000, 180, 400, 250, 500, 2000, 1, 0, &o); CHECK(!o.can_lift && o.v == 0 && o.tip_pm == 0, "baby lifted");
    calc(150000, 500, 1400, 3600, 25000, 2000, 1, 0, &o); CHECK(!o.can_lift && o.v == 0, "3.6 m arm lifted");
    calc(48000, 300, 800, 600, 0, 1000, 1, 0, &o); CHECK(!o.can_lift && o.v == 0, "no muscle lifted");
    /* a baby up to 10 kg with a 25 cm arm, 6 % throw muscle and a 2 kg rock cannot lift */
    for (int M = 1000; M <= 10000; M += 500) { calc(M, 180, 400, 250, M / 16, 2000, 1, 0, &o); CHECK(!o.can_lift, "baby M=%d lifted", M); }
    /* interior optimum arm length: M 150 kg, m_thr 25 kg, 2 kg rock, best range over 40 deg at release height 1400 + 0.3 L */
    int bestL = 0, bestR = -1, r_lo = 0, r_hi = 0;
    for (int L = 200; L <= 4000; L += 50) {
        calc(150000, 500, 1400, L, 25000, 2000, 1, 0, &o);
        int R = 0;
        if (o.can_lift && o.tip_state == CP_TIP_STEADY) { CpLaunchFlight f; cp_launch_fly(o.v, 40, 1400 + 3 * L / 10, 2000, 32768, 0, &f); R = f.land_x; }
        if (L == 200) r_lo = R;
        if (L == 4000) r_hi = R;
        if (R > bestR) { bestR = R; bestL = L; }
    }
    CHECK(bestL > 200 && bestL < 4000 && bestR > r_lo && bestR > r_hi, "best arm %d mm range %d (ends %d, %d)", bestL, bestR, r_lo, r_hi);
    printf("best arm length %d mm, range %d m (lab: 900 mm, 46.5 m)\n", bestL, bestR / 1000);
    hash(bestL); hash(bestR);
    /* heavier rock slower; bracing never hurts; wider stance never worse; more muscle never slower: random bodies */
    int bad_rock = 0, bad_brace = 0, bad_stance = 0, bad_muscle = 0, n = 0;
    for (int i = 0; i < 200000; i++) {
        /* C leaves the order of the rr() calls inside an initialiser or an argument list unspecified (gcc and clang differ): draw them one statement at a time. */
        CpLaunchIn a = { 0 };
        a.body_g = rr(8000, 400000); a.stance_mm = rr(100, 1200); a.height_mm = rr(200, 3000); a.limb_mm = rr(300, 3000);
        a.rock_g = rr(100, 5000); a.arms = rr(1, 2); a.brace_pm = rr(0, 500);
        a.muscle_g = a.body_g / 100 * rr(4, 25);
        CpLaunchIn c = a; CpLaunchOut p, q;
        cp_launch_calc(&a, &p); n++;
        c.rock_g = a.rock_g + rr(1, 2000); cp_launch_calc(&c, &q);
        if (q.v > p.v) bad_rock++;
        c = a; c.brace_pm = a.brace_pm + rr(1, 400); cp_launch_calc(&c, &q);
        if (q.tip_pm > p.tip_pm || q.tip_wind_pm > p.tip_wind_pm || q.tip_rel_pm > p.tip_rel_pm || q.v != p.v) bad_brace++;
        c = a; c.stance_mm = a.stance_mm + rr(1, 300); cp_launch_calc(&c, &q);
        if (q.tip_pm > p.tip_pm || q.v != p.v) bad_stance++;
        c = a; c.muscle_g = a.muscle_g + a.body_g / 100; cp_launch_calc(&c, &q);
        if (q.v < p.v && p.can_lift) bad_muscle++;   /* limb mass grows with muscle, but energy and lift both gain more */
    }
    CHECK(bad_rock == 0, "heavier rock was faster in %d of %d", bad_rock, n);
    CHECK(bad_brace == 0, "bracing hurt in %d of %d", bad_brace, n);
    CHECK(bad_stance == 0, "wider stance hurt in %d of %d", bad_stance, n);
    CHECK(bad_muscle == 0, "more muscle slower in %d of %d", bad_muscle, n);
    /* energy used never exceeds the stored energy 0.6 x 60 J/kg x m_thr: 0.5 (m + mA/3) v^2 <= 36 m_thr (+ rounding) */
    for (int i = 0; i < 100000; i++) {
        CpLaunchIn a = { 0 };
        a.body_g = rr(8000, 400000); a.stance_mm = 300; a.height_mm = 1000; a.limb_mm = rr(300, 3000); a.rock_g = rr(100, 5000); a.arms = 1; a.brace_pm = 0;
        a.muscle_g = a.body_g / 100 * rr(4, 25);
        cp_launch_calc(&a, &o);
        long double v = o.v / 1000.0L, used = 0.5L * (a.rock_g / 1000.0L + o.limb_mass_g / 3000.0L) * v * v, stored = 36.0L * a.muscle_g / 1000.0L;
        CHECK(used <= stored * 1.001L + 0.01L, "energy used %.2Lf J > stored %.2Lf J", used, stored);
    }
    /* sizes: the helper functions */
    CHECK(cp_isqrt64(0) == 0 && cp_isqrt64(15) == 3 && cp_isqrt64(16) == 4 && cp_isqrt64(UINT64_MAX) == 4294967295u, "isqrt");
    CHECK(cp_icbrt64(0) == 0 && cp_icbrt64(26) == 2 && cp_icbrt64(27) == 3 && cp_icbrt64((uint64_t)INT64_MAX) == 2097151u, "icbrt");
    for (int deg = 0; deg <= 90; deg++) {
        long double s = sinl(deg * 3.14159265358979323846L / 180) * 16384;
        CHECK(fabsl(cp_launch_sin_q14(deg) - s) <= 0.5L + 1e-6L, "sin table %d", deg);
        CHECK(cp_launch_cos_q14(deg) == cp_launch_sin_q14(90 - deg), "cos table %d", deg);
    }
    CHECK(cp_launch_sin_q14(-5) == 0 && cp_launch_sin_q14(200) == 16384, "sin clamp");
}

static void fuzz(void) {
    int bad = 0; long double worst_v = 0;
    for (int i = 0; i < 1000000; i++) {
        CpLaunchIn a;
        /* full clamp range, plus values outside it that the function must clamp */
        int wide = (i % 10) == 0;
        a.body_g = wide ? rr(-100, 2100000) : (rr(0, 1) ? rr(1000, 400000) : rr(1000, 2000000));
        a.stance_mm = wide ? rr(-100, 1500) : rr(100, 1200);
        a.height_mm = wide ? rr(-100, 7000) : rr(0, 6000);
        a.limb_mm = wide ? rr(-100, 5000) : rr(200, 4000);
        a.muscle_g = wide ? rr(-100, 1200000) : (int32_t)((int64_t)a.body_g * rr(0, 50) / 100);
        a.rock_g = wide ? rr(-10, 30000) : (rr(0, 1) ? rr(1, 2000) : rr(1, 20000));
        a.arms = rr(0, 3); a.brace_pm = wide ? rr(-50, 1000) : rr(0, 900);
        CpLaunchOut o; cp_launch_calc(&a, &o); hout(&o);
        Ref r = ref(&a, -1);
        int ok = o.limb_mass_g >= 0 && o.lift_pm >= 0 && o.v >= 0 && o.v <= 65535 && o.v_energy >= 0 && o.v_joint >= 0 && o.tip_wind_pm >= 0 && o.tip_rel_pm >= 0 && o.tip_pm >= 0 &&
                 o.tip_pm == (o.tip_wind_pm > o.tip_rel_pm ? o.tip_wind_pm : o.tip_rel_pm) && o.can_lift == (o.v > 0 || (o.can_lift && o.v == 0)) && (o.can_lift || o.v == 0);
        /* the reference is continuous, the integers truncate: allow 0.5 % plus a couple of units, and one permille step of lift */
        ok = ok && near(o.limb_mass_g, r.mA, 0.002L, 2) && near(o.v_energy, r.vE > 2000000 ? 2000000 : r.vE, 0.002L, 2);
        if (ok && o.can_lift && !r.can) { ok = near(o.lift_pm, 1000, 0.003L, 2); }   /* a borderline lift may round either way */
        else if (ok && !o.can_lift && r.can) { ok = near(o.lift_pm, 1000, 0.003L, 2); }
        else if (ok && o.can_lift) {
            /* v is limited by lift rounding to the nearest permille: 28 L / 1000 mm/s per permille */
            long double L = a.limb_mm < 200 ? 200 : (a.limb_mm > 4000 ? 4000 : a.limb_mm);
            long double slack = 0.005L * r.v + 28.0L * L * (0.6L + 0.0005L * r.lift) / 1000 + 4;   /* v is steep in lift near 1000 */
            ok = fabsl(o.v - r.v) <= slack;
            if (r.v > 0) { long double d = fabsl(o.v - r.v) / (r.v + 1); if (d > worst_v) worst_v = d; }
            if (ok) { Ref q = ref(&a, o.v); ok = near(o.tip_rel_pm, q.tr, 0.005L, 2) && near(o.tip_wind_pm, q.tw, 0.002L, 2); }
        }
        if (!ok && bad++ < 5) printf("fuzz %d: in %d %d %d %d %d %d %d %d out mA %d lift %d v %d tip %d/%d ref v %.1Lf lift %.1Lf tip %.1Lf/%.1Lf\n", i, a.body_g, a.stance_mm, a.height_mm, a.limb_mm, a.muscle_g, a.rock_g, a.arms, a.brace_pm,
            o.limb_mass_g, o.lift_pm, o.v, o.tip_wind_pm, o.tip_rel_pm, r.v, r.lift, r.tw, r.tr);
    }
    CHECK(bad == 0, "launch fuzz: %d of 1e6 cases off", bad);
    printf("launch fuzz 1e6 done, worst relative v difference to the unrounded reference (largest where v is near 0 and lift near 1) %.4Lf\n", worst_v);
}

static void flights(void) {
    /* the lab integrator (exact radius, 1 ms) against the integer flight: the 20 cases of the plan's T3, then 3000 more over rocks 0.03-5 kg.
     * The limit is the plan's 0.5 % of range and is not loosened: any miss fails the test. */
    long double worst = 0; int worst_i = 0, over = 0;
    for (int i = 0; i < 3020; i++) {
        int32_t v, el, h, m;
        if (i < 20) { v = rr(5000, 35000); el = rr(15, 60); h = rr(500, 2500); m = rr(300, 5000); }
        else { v = rr(3000, 60000); el = rr(5, 80); h = rr(300, 3000); m = rr(30, 5000); if (i % 3 == 0) m = rr(30, 300); }
        CpLaunchFlight f; cp_launch_fly(v, el, h, m, 32768, 0, &f);
        long double lf = lab_fly(v / 1000.0L, el, h / 1000.0L, m / 1000.0L), d = fabsl(f.land_x - lf) / lf;
        CHECK(f.landed, "no landing case %d", i);
        if (d > worst) { worst = d; worst_i = i; }
        if (d >= 0.005L) { over++; if (over <= 5) printf("OVER 0.5%%: case %d v %d el %d h %d m %d got %d lab %.0Lf (%.3Lf %%)\n", i, v, el, h, m, f.land_x, lf, d * 100); }
        CHECK(d < 0.005L, "flight %d: v %d el %d h %d m %d got %d lab %.0Lf", i, v, el, h, m, f.land_x, lf);
        hash(f.land_x); hash(f.steps);
    }
    printf("flight vs lab, 3020 random cases (rocks 0.03-5 kg), worst %.3Lf %% (case %d), %d over 0.5 %%\n", worst * 100, worst_i, over);
    /* drag k over the whole rock range: positive, never rises with mass, within the step clamp */
    int kbad = 0, kprev = 1 << 30;
    for (int m = 1; m <= 20000; m++) { int k = cp_launch_drag_k(m); if (k <= 0 || k > 30000 || k > kprev) kbad++; kprev = k; hash(k); }
    CHECK(kbad == 0, "drag k not monotone or out of range at %d masses", kbad);
    /* the integrator never diverges at 60 m/s, for every rock and elevation: it lands, energy never rises, speed stays below start */
    int bad = 0;
    for (int m = 20; m <= 20000; m = m * 3 / 2 + 1)
        for (int el = 0; el <= 90; el += 5) {
            CpLaunchFlight f; cp_launch_fly(60000, el, 1500, m, 32768, 0, &f);
            if (!f.landed || f.speed > 60000 + 50 || f.land_x < 0 || f.land_x > 400000) { bad++; printf("diverged: m %d el %d landed %d x %d spd %d\n", m, el, f.landed, f.land_x, f.speed); }
            hash(f.land_x); hash(f.steps); hash(f.speed);
        }
    CHECK(bad == 0, "%d flights misbehaved at 60 m/s", bad);
    /* step by step: speed never increases while falling with drag on a horizontal shot, position is monotone in x */
    CpLaunchBody b; cp_launch_start(&b, 0, 2000, 0, 60000, 0, 32768, 0); int32_t k = cp_launch_drag_k(100), px = 0;
    for (int i = 0; i < 100; i++) { cp_launch_step(&b, k); if (b.x < px) bad++; px = b.x; }
    CHECK(bad == 0, "x not monotone");
    /* heading: a 45 degree heading in the horizontal plane splits the range evenly */
    CpLaunchFlight f; cp_launch_fly(20000, 40, 1000, 1000, 23170, 23170, &f);
    CHECK(f.landed && abs(f.land_x - f.land_z) <= 2, "heading split %d %d", f.land_x, f.land_z);
    CpLaunchFlight g; cp_launch_fly(20000, 40, 1000, 1000, 32768, 0, &g);
    CHECK(abs((int)(sqrt((double)f.land_x * f.land_x + (double)f.land_z * f.land_z)) - g.land_x) <= 12, "heading length %d %d vs %d", f.land_x, f.land_z, g.land_x);
    /* negative heading components: the landing mirrors */
    CpLaunchFlight n; cp_launch_fly(20000, 40, 1000, 1000, -32768, 0, &n);
    CHECK(n.land_x == -g.land_x || abs(n.land_x + g.land_x) <= 1, "mirror %d %d", n.land_x, g.land_x);
    hash(f.land_x); hash(f.land_z); hash(n.land_x);
    /* flight fuzz: 100000 random shots, all terminate, nothing negative or absurd */
    int fbad = 0;
    for (int i = 0; i < 100000; i++) {
        CpLaunchFlight q; int32_t hx = rr(-32768, 32768), hz = rr(-32768, 32768);
        int32_t fm = rr(-5, 25000), fh = rr(0, 6000), fe = rr(-10, 100), fv = rr(0, 65535);   /* the order gcc evaluated the old argument list in, which keeps the canonical hash */
        cp_launch_fly(fv, fe, fh, fm, hx, hz, &q);
        if (q.steps < 1 || q.steps > CP_LAUNCH_MAX_STEPS || q.apex_y < 0) fbad++;
        hash(q.land_x); hash(q.land_z); hash(q.steps);
    }
    CHECK(fbad == 0, "flight fuzz: %d bad", fbad);
}

int main(void) {
    vectors(); properties(); fuzz(); flights();
    printf("launch hash %016llx\n", (unsigned long long)H);
    if (fails) { printf("test_launch: %d FAILED\n", fails); return 1; }
    printf("test_launch: all passed\n");
    return 0;
}
