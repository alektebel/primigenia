/* cpore - senses, pure integer maths (see cpore/senses.h). No libm, no float. */
#include "cpore/senses.h"

static int32_t clamp32(int64_t v, int32_t lo, int32_t hi) { return v < lo ? lo : (v > hi ? hi : (int32_t)v); }

uint32_t cp_sense_isqrt64(uint64_t v)
{
    uint64_t r = 0, bit = (uint64_t)1 << 62;
    while (bit > v) bit >>= 2;
    while (bit) {
        if (v >= r + bit) { v -= r + bit; r = (r >> 1) + bit; }
        else r >>= 1;
        bit >>= 2;
    }
    return (uint32_t)r;
}

int32_t cp_sense_scale(int32_t v, int32_t q10)
{
    int64_t r;
    if (v < 0) v = 0;
    q10 = clamp32(q10, 0, CP_SENSE_FACTOR_MAX_Q10);
    r = ((int64_t)v * q10) >> 10;
    return r > CP_SENSE_RANGE_MAX_MM ? CP_SENSE_RANGE_MAX_MM : (int32_t)r;
}

int32_t cp_sense_level_range_mm(int32_t lo_mm, int32_t hi_mm, int level)
{
    int64_t r;
    level = level < 1 ? 1 : (level > 5 ? 5 : level);
    r = (int64_t)lo_mm + ((int64_t)hi_mm - lo_mm) * (level - 1) / 4;
    return clamp32(r, 0, CP_SENSE_RANGE_MAX_MM);
}

int32_t cp_sense_base_range_mm(CpSenseKind kind, int level)
{
    switch (kind) {
    case CP_SENSE_HEAR: return cp_sense_level_range_mm(15000, 35000, level);
    case CP_SENSE_SIGHT: return cp_sense_level_range_mm(40000, 70000, level);
    default: return 0;
    }
}

int32_t cp_sense_range_mm(int32_t base_mm, int32_t light_q10, int32_t ground_q10, int32_t weather_q10, int32_t cover_q10)
{
    int32_t r = cp_sense_scale(base_mm, light_q10);
    r = cp_sense_scale(r, ground_q10);
    r = cp_sense_scale(r, weather_q10);
    return cp_sense_scale(r, cover_q10);
}

int cp_sense_within(int32_t dx_mm, int32_t dy_mm, int32_t range_mm)
{
    int64_t dx = clamp32(dx_mm, -(1 << 30), 1 << 30), dy = clamp32(dy_mm, -(1 << 30), 1 << 30);
    int64_t r = range_mm < 0 ? 0 : range_mm;
    return dx * dx + dy * dy <= r * r;
}

/* 10^(k/20) in Q16, k = 0..20 (tools/senses/ref.py) */
static const int32_t GAIN16[21] = {
    65536, 73533, 82505, 92572, 103868, 116541, 130762, 146717, 164619, 184706, 207243,
    232531, 260904, 292739, 328458, 368536, 413504, 463959, 520571, 584090, 655360
};

int32_t cp_sense_noise_gain_q10(int32_t db_tenths)
{
    int32_t t = clamp32(db_tenths, -400, 400), n, r, k, f, p = 1, i;
    int64_t g;
    n = t >= 0 ? t / 200 : -((-t + 199) / 200);
    r = t - 200 * n;          /* 0..199 */
    k = r / 10; f = r % 10;
    g = GAIN16[k] + ((int64_t)(GAIN16[k + 1] - GAIN16[k]) * f) / 10;
    for (i = 0; i < (n < 0 ? -n : n); i++) p *= 10;
    return n >= 0 ? (int32_t)(g * p / 64) : (int32_t)(g / (64 * (int64_t)p));
}

int32_t cp_sense_light_q10(CpEyeKind eye, int32_t daylight_q10)
{
    static const int32_t night[CP_EYE_KINDS] = { 512, 1024, 307 };
    static const int32_t day[CP_EYE_KINDS] = { 1024, 717, 1024 };
    int32_t d = clamp32(daylight_q10, 0, CP_SENSE_Q);
    if (eye < 0 || eye >= CP_EYE_KINDS) eye = CP_EYE_PLAIN;
    return night[eye] + (int32_t)(((int64_t)day[eye] - night[eye]) * d / CP_SENSE_Q);
}

int32_t cp_sense_cover_q10(int32_t cover)
{
    cover = clamp32(cover, 0, 255);
    return CP_SENSE_Q - (cover * 896) / 255;
}

static const int32_t HEAT_THR_UW[5] = { 310000, 174326, 98031, 55127, 31000 }; /* uW/m2 */

int32_t cp_sense_heat_range_mm(int32_t dT_mK, int32_t area_cm2, int level, int32_t wet_q10)
{
    uint64_t num, r2;
    level = level < 1 ? 1 : (level > 5 ? 5 : level);
    if (dT_mK <= 0 || area_cm2 <= 0) return 0;
    if (dT_mK > 100000) dT_mK = 100000;
    if (area_cm2 > 1000000) area_cm2 = 1000000;
    num = 172750ull * (uint64_t)dT_mK * (uint64_t)area_cm2; /* <= 1.8e16 */
    r2 = num / (uint64_t)HEAT_THR_UW[level - 1];
    return cp_sense_scale(clamp32(cp_sense_isqrt64(r2), 0, CP_SENSE_RANGE_MAX_MM), wet_q10);
}

int32_t cp_sense_wet_q10(int32_t wetness_q10)
{
    int32_t w = clamp32(wetness_q10, 0, CP_SENSE_Q);
    return CP_SENSE_Q - (w * (CP_SENSE_Q - 42)) / CP_SENSE_Q;
}

int32_t cp_sense_tremor_range_mm(CpGround g, int level)
{
    static const int32_t lo[CP_GROUND_KINDS] = { 12000, 25000, 40000 }, hi[CP_GROUND_KINDS] = { 30000, 50000, 80000 };
    if (g < 0 || g >= CP_GROUND_KINDS) g = CP_GROUND_DUNE;
    return cp_sense_level_range_mm(lo[g], hi[g], level);
}

int32_t cp_sense_ground_speed_mps(CpGround g)
{
    static const int32_t v[CP_GROUND_KINDS] = { 50, 250, 1500 };
    return v[(g < 0 || g >= CP_GROUND_KINDS) ? 0 : g];
}

int32_t cp_sense_ground_coupling_q10(CpGround g)
{
    static const int32_t c[CP_GROUND_KINDS] = { 1024, 1024, 307 };
    return c[(g < 0 || g >= CP_GROUND_KINDS) ? 0 : g];
}

int32_t cp_sense_tremor_delay_us(int32_t spacing_mm, int32_t speed_mps)
{
    if (spacing_mm < 0) spacing_mm = 0;
    if (speed_mps < 1) speed_mps = 1;
    return clamp32((int64_t)spacing_mm * 1000 / speed_mps, 0, INT32_MAX);
}

int32_t cp_sense_dir_error_mrad(int32_t jitter_us, int32_t spacing_mm, int32_t speed_mps)
{
    int64_t e;
    if (jitter_us < 0) jitter_us = 0;
    if (speed_mps < 0) speed_mps = 0;
    if (spacing_mm < 1) return 1571;
    /* jitter (us) x speed (m/s) = micrometres of path; / spacing (mm) = mrad */
    e = (int64_t)jitter_us * speed_mps / spacing_mm;
    return e > 1571 ? 1571 : (int32_t)e;
}

int32_t cp_sense_evidence_step(int32_t ev, int32_t dist_mm, int32_t range_mm, int32_t rate, int32_t fall)
{
    int64_t v = clamp32(ev, 0, CP_SENSE_EVIDENCE_MAX);
    if (rate < 0) rate = 0;
    if (fall < 0) fall = 0;
    if (range_mm > 0 && dist_mm >= 0 && dist_mm < range_mm)
        v += ((int64_t)rate * (range_mm - dist_mm) + range_mm / 2) / range_mm;
    v -= fall;
    return clamp32(v, 0, CP_SENSE_EVIDENCE_MAX);
}

int cp_sense_level_of(int32_t ev)
{
    return ev >= CP_SENSE_EVIDENCE_L3 ? 3 : (ev >= CP_SENSE_EVIDENCE_L2 ? 2 : (ev >= CP_SENSE_EVIDENCE_L1 ? 1 : 0));
}

int32_t cp_sense_evidence_add(int32_t a, int32_t b)
{
    return clamp32((int64_t)clamp32(a, 0, CP_SENSE_EVIDENCE_MAX) + clamp32(b, 0, CP_SENSE_EVIDENCE_MAX), 0, CP_SENSE_EVIDENCE_MAX);
}

int32_t cp_sense_lead_ms(int32_t detect_mm, int32_t attack_mm, int32_t speed_mmps)
{
    int64_t d = (int64_t)detect_mm - attack_mm;
    if (d <= 0 || speed_mmps <= 0) return 0;
    return clamp32(d * 1000 / speed_mmps, 0, INT32_MAX);
}
