/* cpore - tests for the senses maths (docs/plans/senses.md step S0, brief docs/briefs/senses-s0.md).
 *   (a) the integer algorithms against tools/senses/ref.py vectors, bit for bit (T1)
 *   (b) the plan's numbers recomputed with libm in the test (the library itself has none)
 *   (c) monotonic properties: farther, quieter, darker, more cover, wetter: never easier to notice
 *   (d) 1e6 fuzz calls with extreme arguments: bounds hold, and with -fsanitize=undefined nothing overflows
 *   (e) a hash of everything, printed as "hash senses=...": the Makefile requires it equal on gcc -O0/-O2/-m32
 * usage: senses_test [fuzz_count]   (default 1000000) */
#include "cpore/senses.h"
#include <stdio.h>
#include <stdlib.h>
#include <math.h>

#include "fixtures/senses_vectors.inc"

static int fails = 0, checks = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { fails++; if (fails < 40) { printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } } } while (0)
#define NV(a) ((int)(sizeof(a) / sizeof((a)[0])))

static uint64_t H = 1469598103934665603ull;
static void mix(int64_t v) { int i; for (i = 0; i < 8; i++) { H ^= (uint64_t)((v >> (8 * i)) & 255); H *= 1099511628211ull; } }

static uint64_t rs = 88172645463325252ull;
static uint64_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs; }
/* edge-heavy random int32 */
static int32_t rnd32(void)
{
    static const int32_t edge[] = { 0, 1, -1, 2, 1023, 1024, 1025, 255, 256, 999999, 1000000, 1000001, 2147483647, -2147483647 - 1, 2147483646, -2147483647, 65536, -65536, 1 << 30, -(1 << 30) };
    uint64_t r = rnd();
    switch (r & 3) {
    case 0: return edge[(r >> 8) % NV(edge)];
    case 1: return (int32_t)(r >> 16);
    case 2: return (int32_t)((r >> 16) % 2000001) - 1000000;
    default: return (int32_t)((r >> 16) % 5000);
    }
}

static void vectors(void)
{
    int i;
    for (i = 0; i < NV(V_GAIN); i++) { int32_t g = cp_sense_noise_gain_q10(V_GAIN[i][0]); CHECK(g == V_GAIN[i][1], "gain %d: %d vs %d", V_GAIN[i][0], g, V_GAIN[i][1]); mix(g); }
    for (i = 0; i < NV(V_LIGHT); i++) { int32_t g = cp_sense_light_q10((CpEyeKind)V_LIGHT[i][0], V_LIGHT[i][1]); CHECK(g == V_LIGHT[i][2], "light %d %d: %d vs %d", V_LIGHT[i][0], V_LIGHT[i][1], g, V_LIGHT[i][2]); mix(g); }
    for (i = 0; i < NV(V_COVER); i++) { int32_t g = cp_sense_cover_q10(V_COVER[i][0]); CHECK(g == V_COVER[i][1], "cover %d: %d vs %d", V_COVER[i][0], g, V_COVER[i][1]); mix(g); }
    for (i = 0; i < NV(V_HEAT); i++) { int32_t g = cp_sense_heat_range_mm(V_HEAT[i][0], V_HEAT[i][1], V_HEAT[i][2], V_HEAT[i][3]); CHECK(g == V_HEAT[i][4], "heat %d %d %d %d: %d vs %d", V_HEAT[i][0], V_HEAT[i][1], V_HEAT[i][2], V_HEAT[i][3], g, V_HEAT[i][4]); mix(g); }
    for (i = 0; i < NV(V_WET); i++) { int32_t g = cp_sense_wet_q10(V_WET[i][0]); CHECK(g == V_WET[i][1], "wet %d: %d vs %d", V_WET[i][0], g, V_WET[i][1]); mix(g); }
    for (i = 0; i < NV(V_TREMOR); i++) { int32_t g = cp_sense_tremor_range_mm((CpGround)V_TREMOR[i][0], V_TREMOR[i][1]); CHECK(g == V_TREMOR[i][2], "tremor %d %d: %d vs %d", V_TREMOR[i][0], V_TREMOR[i][1], g, V_TREMOR[i][2]); mix(g); }
    for (i = 0; i < NV(V_DIR); i++) { int32_t g = cp_sense_dir_error_mrad(V_DIR[i][0], V_DIR[i][1], V_DIR[i][2]); CHECK(g == V_DIR[i][3], "dir %d %d %d: %d vs %d", V_DIR[i][0], V_DIR[i][1], V_DIR[i][2], g, V_DIR[i][3]); mix(g); }
    for (i = 0; i < NV(V_RANGE); i++) { int32_t g = cp_sense_range_mm(V_RANGE[i][0], V_RANGE[i][1], V_RANGE[i][2], V_RANGE[i][3], V_RANGE[i][4]); CHECK(g == V_RANGE[i][5], "range %d: %d vs %d", i, g, V_RANGE[i][5]); mix(g); }
    for (i = 0; i < NV(V_EV); i++) { int32_t g = cp_sense_evidence_step(V_EV[i][0], V_EV[i][1], V_EV[i][2], V_EV[i][3], V_EV[i][4]); CHECK(g == V_EV[i][5], "ev %d: %d vs %d", i, g, V_EV[i][5]); mix(g); }
    for (i = 0; i < NV(V_LEAD); i++) { int32_t g = cp_sense_lead_ms(V_LEAD[i][0], V_LEAD[i][1], V_LEAD[i][2]); CHECK(g == V_LEAD[i][3], "lead %d: %d vs %d", i, g, V_LEAD[i][3]); mix(g); }
    printf("vectors: %d rows\n", NV(V_GAIN) + NV(V_LIGHT) + NV(V_COVER) + NV(V_HEAT) + NV(V_WET) + NV(V_TREMOR) + NV(V_DIR) + NV(V_RANGE) + NV(V_EV) + NV(V_LEAD));
}

static int near_rel(double a, double b, double tol) { return fabs(a - b) <= tol * fabs(b); }

static void plan_numbers(void)
{
    int i, l;
    uint32_t x;
    /* integer sqrt */
    for (i = 0; i < 20000; i++) { uint64_t v = rnd(); uint64_t sh = rnd() & 63; uint64_t r = cp_sense_isqrt64(v >>= sh); CHECK(r * r <= v && (r + 1) * (r + 1) > v, "isqrt %llu", (unsigned long long)v); mix((int64_t)r); }
    x = cp_sense_isqrt64(~0ull); CHECK(x == 4294967295u, "isqrt max %u", x);
    /* sound: 10 dB is 3.16x, 6.02 dB is a doubling, table against pow */
    for (i = -400; i <= 400; i++) {
        double t = pow(10.0, i / 200.0) * 1024.0; int32_t g = cp_sense_noise_gain_q10(i);
        CHECK(fabs((double)g - t) <= 1.0 + 0.002 * t, "gain %d: %d vs %.2f", i, g, t);
    }
    CHECK(cp_sense_noise_gain_q10(0) == 1024, "0 dB");
    CHECK(near_rel(cp_sense_noise_gain_q10(100), 3.162 * 1024, 0.003), "10 dB is 3.16: %d", cp_sense_noise_gain_q10(100));
    CHECK(near_rel(cp_sense_noise_gain_q10(60), 2.0 * 1024, 0.01), "6 dB is about 2");
    /* ranges by level (section 4): hearing 15..35 m, sight 40..70 m, lead times of 4.2 */
    for (l = 1; l <= 5; l++) { CHECK(cp_sense_base_range_mm(CP_SENSE_HEAR, l) == 15000 + 5000 * (l - 1), "hear L%d", l); CHECK(cp_sense_base_range_mm(CP_SENSE_SIGHT, l) == 40000 + 7500 * (l - 1), "sight L%d", l); }
    {
        int32_t v = 2870; /* sqrt(1.5 * 9.81 * 0.56 * 1 m), stage_world.c:1054 */
        CHECK(near_rel(cp_sense_lead_ms(40000, 28000, v), 4180, 0.01), "Garfio L1 %d", cp_sense_lead_ms(40000, 28000, v));
        CHECK(near_rel(cp_sense_lead_ms(55000, 28000, v), 9410, 0.01), "Garfio L3 %d", cp_sense_lead_ms(55000, 28000, v));
        CHECK(near_rel(cp_sense_lead_ms(cp_sense_base_range_mm(CP_SENSE_HEAR, 1), 8000, v), 2440, 0.01), "ambush hear L1");
        CHECK(near_rel(cp_sense_lead_ms(cp_sense_base_range_mm(CP_SENSE_HEAR, 3), 8000, v), 5920, 0.01), "ambush hear L3");
        CHECK(near_rel(cp_sense_lead_ms(cp_sense_base_range_mm(CP_SENSE_HEAR, 5), 8000, v), 9410, 0.01), "ambush hear L5");
        CHECK(cp_sense_lead_ms(cp_sense_base_range_mm(CP_SENSE_HEAR, 1), 8000, v) >= 2000, "T2 L1 at least 2 s");
        CHECK(cp_sense_lead_ms(cp_sense_base_range_mm(CP_SENSE_HEAR, 3), 8000, v) >= 5000, "T2 L3 at least 5 s");
    }
    /* heat (section 3.3): the plan's table, built from the exact T^4 law with libm here, C is linear: tolerance 5 % (T6) */
    {
        static const struct { double dT, A, plan05, plan005; } rows[] = { { 10, .005, .5, 1.7 }, { 3, .3, 2.3, 7 }, { 8, .3, 3.7, 12 }, { 6, 5, 13, 41 } };
        const double sg = 5.670374419e-8, Tb = 293.15;
        for (i = 0; i < 4; i++) {
            double M = .95 * sg * (pow(Tb + rows[i].dT, 4) - pow(Tb, 4));
            double e1 = sqrt(M * rows[i].A / (M_PI * 0.31)), e5 = sqrt(M * rows[i].A / (M_PI * 0.031));
            double c1 = cp_sense_heat_range_mm((int32_t)(rows[i].dT * 1000), (int32_t)(rows[i].A * 1e4), 1, 1024) / 1000.0;
            double c5 = cp_sense_heat_range_mm((int32_t)(rows[i].dT * 1000), (int32_t)(rows[i].A * 1e4), 5, 1024) / 1000.0;
            CHECK(near_rel(c1, e1, 0.05), "heat L1 row %d: C %.3f exact %.3f", i, c1, e1);
            CHECK(near_rel(c5, e5, 0.05), "heat L5 row %d: C %.3f exact %.3f", i, c5, e5);
            CHECK(near_rel(e1, rows[i].plan05, 0.10) && near_rel(e5, rows[i].plan005, 0.10), "plan row %d: %.3f %.3f vs %.1f %.1f", i, e1, e5, rows[i].plan05, rows[i].plan005);
        }
        CHECK(cp_sense_heat_range_mm(8000, 3000, 1, 1024) >= 3500 && cp_sense_heat_range_mm(8000, 3000, 5, 1024) <= 12000, "4-12 m for a bare player");
        /* level thresholds fall by 10^(-1/4) */
        for (l = 1; l < 5; l++) {
            double a = cp_sense_heat_range_mm(8000, 3000, l, 1024), b = cp_sense_heat_range_mm(8000, 3000, l + 1, 1024);
            CHECK(near_rel(b / a, pow(10.0, 0.125), 0.003), "level step %d: %f", l, b / a);
        }
    }
    /* water: 0.1 mm passes exp(-638/cm * 0.01 cm) = 0.17 %, range goes with its square root (4.1 %), wet range factor at most 5 % (T6) */
    {
        double pass = exp(-638.0 * 0.01);
        CHECK(near_rel(pass, 0.0017, 0.02), "0.17 %% of the heat passes 0.1 mm: %f", pass);
        CHECK(cp_sense_wet_q10(1024) <= 0.05 * 1024 && cp_sense_wet_q10(1024) >= sqrt(pass) * 1024 * 0.95, "soaked factor %d", cp_sense_wet_q10(1024));
        CHECK(cp_sense_wet_q10(0) == 1024, "dry");
        CHECK(cp_sense_heat_range_mm(8000, 3000, 5, cp_sense_wet_q10(1024)) <= 0.05 * cp_sense_heat_range_mm(8000, 3000, 5, 1024), "wet target 5 %% or less");
    }
    /* tremor: ranges by ground, timing gap, direction error (T6: rock error at least 2x dune) */
    CHECK(cp_sense_tremor_range_mm(CP_GROUND_DUNE, 1) == 12000 && cp_sense_tremor_range_mm(CP_GROUND_DUNE, 5) == 30000, "dune 12-30 m");
    CHECK(cp_sense_tremor_range_mm(CP_GROUND_SOIL, 1) == 25000 && cp_sense_tremor_range_mm(CP_GROUND_SOIL, 5) == 50000, "soil 25-50 m");
    CHECK(cp_sense_tremor_range_mm(CP_GROUND_ROCK, 1) == 40000 && cp_sense_tremor_range_mm(CP_GROUND_ROCK, 5) == 80000, "rock 40-80 m");
    CHECK(cp_sense_tremor_delay_us(1000, cp_sense_ground_speed_mps(CP_GROUND_DUNE)) == 20000, "20 ms in dune");
    CHECK(cp_sense_tremor_delay_us(1000, cp_sense_ground_speed_mps(CP_GROUND_ROCK)) == 666, "0.67 ms on rock (plan says about 1 ms)");
    {
        int32_t ed = cp_sense_dir_error_mrad(1000, 1000, cp_sense_ground_speed_mps(CP_GROUND_DUNE)), er = cp_sense_dir_error_mrad(1000, 1000, cp_sense_ground_speed_mps(CP_GROUND_ROCK));
        CHECK(er >= 2 * ed && ed > 0, "rock direction error %d at least twice dune %d", er, ed);
    }
    CHECK(cp_sense_ground_coupling_q10(CP_GROUND_ROCK) == 307 && cp_sense_ground_coupling_q10(CP_GROUND_DUNE) == 1024, "rock coupling 0.3");
    /* evidence thresholds */
    CHECK(cp_sense_level_of(0) == 0 && cp_sense_level_of(340) == 0 && cp_sense_level_of(341) == 1 && cp_sense_level_of(681) == 1 && cp_sense_level_of(682) == 2 && cp_sense_level_of(1022) == 2 && cp_sense_level_of(1023) == 3, "evidence levels");
    CHECK(cp_sense_evidence_add(600, 600) == 1023 && cp_sense_evidence_add(100, 200) == 300, "evidence adds, capped");
    /* light: night halves plain sight, dark eyes restore it, dark eyes are dazzled by day, UV night 0.3 */
    CHECK(cp_sense_light_q10(CP_EYE_PLAIN, 0) == 512 && cp_sense_light_q10(CP_EYE_PLAIN, 1024) == 1024, "plain");
    CHECK(cp_sense_light_q10(CP_EYE_DARK, 0) == 2 * cp_sense_light_q10(CP_EYE_PLAIN, 0), "dark eyes x2 at night");
    CHECK(cp_sense_light_q10(CP_EYE_DARK, 1024) == 717, "dark eyes x0.7 by day");
    CHECK(near_rel(cp_sense_light_q10(CP_EYE_UV, 0), 0.6 * 512, 0.01), "UV x0.6 of plain at night");
    /* range of a cover-free daylight eye is its base */
    CHECK(cp_sense_range_mm(40000, 1024, 1024, 1024, 1024) == 40000, "identity");
    CHECK(cp_sense_cover_q10(0) == 1024 && cp_sense_cover_q10(255) == 128, "cover 1.0 .. 0.125");
    CHECK(cp_sense_within(3000, 4000, 5000) && !cp_sense_within(3000, 4001, 5000), "within is squared and exact");
    printf("plan numbers: ok\n");
}

static void properties(void)
{
    int i, j, k, bad = 0;
    int32_t prev;
    /* sweeps */
    prev = -1; for (i = -400; i <= 400; i++) { int32_t g = cp_sense_noise_gain_q10(i); CHECK(g >= prev, "louder never shorter: %d", i); prev = g; }
    for (k = 0; k < CP_EYE_KINDS; k++) {
        prev = -1; for (i = 0; i <= 1024; i++) { int32_t g = cp_sense_light_q10((CpEyeKind)k, i); if (k == CP_EYE_DARK) { CHECK(prev < 0 || g <= prev, "dark eyes: more light is never easier (dazzle)"); } else { CHECK(g >= prev, "darker never easier, eye %d at %d", k, i); } prev = g; }
    }
    prev = 1 << 30; for (i = 0; i <= 255; i++) { int32_t g = cp_sense_cover_q10(i); CHECK(g <= prev && g > 0, "more cover never easier: %d", i); prev = g; }
    prev = 1 << 30; for (i = 0; i <= 1024; i++) { int32_t g = cp_sense_wet_q10(i); CHECK(g <= prev && g > 0, "wetter never easier: %d", i); prev = g; }
    for (k = 1; k <= 5; k++) {
        int32_t p1 = -1, p2 = -1, p3 = -1;
        for (i = 0; i <= 100000; i += 250) { int32_t g = cp_sense_heat_range_mm(i, 3000, k, 1024); CHECK(g >= p1, "warmer, farther"); p1 = g; }
        for (i = 0; i <= 100000; i += 250) { int32_t g = cp_sense_heat_range_mm(8000, i, k, 1024); CHECK(g >= p2, "bigger, farther"); p2 = g; }
        for (i = 0; i <= 1024; i += 8) { int32_t g = cp_sense_heat_range_mm(8000, 3000, k, cp_sense_wet_q10(i)); CHECK(p3 < 0 || g <= p3, "wetter, nearer"); p3 = g; }
    }
    for (k = 0; k < CP_GROUND_KINDS; k++) { prev = -1; for (i = 1; i <= 5; i++) { int32_t g = cp_sense_tremor_range_mm((CpGround)k, i); CHECK(g > prev, "level raises range"); prev = g; } }
    /* distance: evidence from one step is never larger when the target is farther */
    for (i = 0; i < 2000; i++) {
        int32_t ev = (int32_t)(rnd() % 1024), r = (int32_t)(rnd() % 100000), rate = (int32_t)(rnd() % 300), fall = (int32_t)(rnd() % 5);
        int32_t d1 = (int32_t)(rnd() % 120000), d2 = d1 + (int32_t)(rnd() % 50000);
        CHECK(cp_sense_evidence_step(ev, d2, r, rate, fall) <= cp_sense_evidence_step(ev, d1, r, rate, fall), "farther is never easier");
        CHECK(cp_sense_evidence_step(ev, d1, r, rate, fall) <= cp_sense_evidence_step(ev, d1, r + (int32_t)(rnd() % 5000), rate, fall), "longer range is never harder");
    }
    /* the composite: sample worse-vs-better pairs of the whole chain, 200000 each dimension */
    for (j = 0; j < 200000; j++) {
        int eye = (int)(rnd() % 3); int lvl = 1 + (int)(rnd() % 5);
        int32_t db = (int32_t)(rnd() % 300) - 100, dl = (int32_t)(rnd() % 1025), cv = (int32_t)(rnd() % 256);
        int32_t dist = (int32_t)(rnd() % 90000), rate = 1 + (int32_t)(rnd() % 100), ev0 = (int32_t)(rnd() % 900);
        int32_t base = cp_sense_base_range_mm(CP_SENSE_HEAR, lvl);
        int32_t r0 = cp_sense_range_mm(cp_sense_scale(base, cp_sense_noise_gain_q10(db)), cp_sense_light_q10((CpEyeKind)eye, dl), 1024, 1024, cp_sense_cover_q10(cv));
        int32_t e0 = cp_sense_evidence_step(ev0, dist, r0, rate, 1);
        int32_t db2 = db - (int32_t)(rnd() % 100), cv2 = cv + (int32_t)(rnd() % 100), dist2 = dist + (int32_t)(rnd() % 30000);
        int32_t r_q = cp_sense_range_mm(cp_sense_scale(base, cp_sense_noise_gain_q10(db2)), cp_sense_light_q10((CpEyeKind)eye, dl), 1024, 1024, cp_sense_cover_q10(cv));
        int32_t r_c = cp_sense_range_mm(cp_sense_scale(base, cp_sense_noise_gain_q10(db)), cp_sense_light_q10((CpEyeKind)eye, dl), 1024, 1024, cp_sense_cover_q10(cv2));
        int32_t dl2 = dl - (int32_t)(rnd() % (dl + 1));
        int32_t r_d = cp_sense_range_mm(cp_sense_scale(base, cp_sense_noise_gain_q10(db)), cp_sense_light_q10((CpEyeKind)eye, dl2), 1024, 1024, cp_sense_cover_q10(cv));
        if (e0 < cp_sense_evidence_step(ev0, dist2, r0, rate, 1)) { bad++; CHECK(0, "farther easier"); }
        if (e0 < cp_sense_evidence_step(ev0, dist, r_q, rate, 1)) { bad++; CHECK(0, "quieter easier"); }
        if (e0 < cp_sense_evidence_step(ev0, dist, r_c, rate, 1)) { bad++; CHECK(0, "more cover easier"); }
        if (eye != CP_EYE_DARK && e0 < cp_sense_evidence_step(ev0, dist, r_d, rate, 1)) { bad++; CHECK(0, "darker easier"); }
        if (eye == CP_EYE_DARK && dl2 < dl && r_d < r0) CHECK(0, "dark eyes lose range when darker (should gain)");
        mix(e0); mix(r_q);
    }
    CHECK(bad == 0, "composite monotonic");
    printf("properties: ok\n");
}

static void fuzz(long n)
{
    long i; uint64_t acc = 0;
    for (i = 0; i < n; i++) {
        int32_t a = rnd32(), b = rnd32(), c = rnd32(), d = rnd32(), e = rnd32();
        int32_t r; int64_t m = (int64_t)(rnd() % 16);
        switch (i % 16) {
        case 0: r = cp_sense_scale(a, b); CHECK(r >= 0 && r <= CP_SENSE_RANGE_MAX_MM, "scale"); break;
        case 1: r = cp_sense_level_range_mm(a, b, c); CHECK(r >= 0 && r <= CP_SENSE_RANGE_MAX_MM, "level range"); break;
        case 2: r = cp_sense_range_mm(a, b, c, d, e); CHECK(r >= 0 && r <= CP_SENSE_RANGE_MAX_MM, "range"); break;
        case 3: r = cp_sense_within(a, b, c); CHECK(r == 0 || r == 1, "within"); break;
        case 4: r = cp_sense_noise_gain_q10(a); CHECK(r >= 10 && r <= 102400, "gain %d -> %d", a, r); break;
        case 5: r = cp_sense_light_q10((CpEyeKind)((uint32_t)b % 5), a); CHECK(r >= 0 && r <= 1024, "light"); break;
        case 6: r = cp_sense_cover_q10(a); CHECK(r >= 128 && r <= 1024, "cover"); break;
        case 7: r = cp_sense_heat_range_mm(a, b, c, d); CHECK(r >= 0 && r <= CP_SENSE_RANGE_MAX_MM, "heat"); break;
        case 8: r = cp_sense_wet_q10(a); CHECK(r >= 42 && r <= 1024, "wet"); break;
        case 9: r = cp_sense_tremor_range_mm((CpGround)((uint32_t)b % 5), a); CHECK(r > 0 && r <= 80000, "tremor"); break;
        case 10: r = cp_sense_dir_error_mrad(a, b, c); CHECK(r >= 0 && r <= 1571, "dir"); break;
        case 11: r = cp_sense_evidence_step(a, b, c, d, e); CHECK(r >= 0 && r <= 1023, "ev"); break;
        case 12: r = cp_sense_lead_ms(a, b, c); CHECK(r >= 0, "lead"); break;
        case 13: r = cp_sense_tremor_delay_us(a, b); CHECK(r >= 0, "delay"); break;
        case 14: r = cp_sense_evidence_add(a, b); CHECK(r >= 0 && r <= 1023, "add"); break;
        default: r = (int32_t)cp_sense_isqrt64(((uint64_t)(uint32_t)a << 32) ^ (uint64_t)(uint32_t)b); break;
        }
        (void)m; (void)acc;
        mix(r);
    }
    printf("fuzz: %ld calls\n", n);
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 1000000;
    vectors();
    plan_numbers();
    properties();
    fuzz(n);
    printf("hash senses=%016llx\n", (unsigned long long)H);
    printf("%d checks, %d failures\n", checks, fails);
    return fails ? 1 : 0;
}
