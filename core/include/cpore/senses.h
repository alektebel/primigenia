/* cpore - senses, pure maths (docs/plans/senses.md section 6 and 10, step S0).
 *
 * Integer only: mm, ms, Q10 factors (1024 = 1.0), no libm, no float, no state, no RNG.
 * Nothing in the stage calls these yet (no snapshot, event id, part id or behaviour change).
 * Reference and vectors: tools/senses/ref.py (plain Python), tests/test_senses.c.
 * Every table value is [S] (a starting value, checked by the plan's tests) unless a source is named.
 * Underwater eyes are not here (replaced by sonar, A133). Radio is out (A134). Line of sight is S3. */
#ifndef CPORE_SENSES_H
#define CPORE_SENSES_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define CP_SENSE_Q 1024                 /* Q10 one */
#define CP_SENSE_RANGE_MAX_MM 1000000   /* a range is capped at 1 km */
#define CP_SENSE_FACTOR_MAX_Q10 (16 * CP_SENSE_Q) /* a factor is clamped to [0, 16.0] */
#define CP_SENSE_EVIDENCE_MAX 1023      /* plan section 6: 1023 of 1023 */
#define CP_SENSE_EVIDENCE_L1 341
#define CP_SENSE_EVIDENCE_L2 682
#define CP_SENSE_EVIDENCE_L3 1023

typedef enum { CP_SENSE_HEAR, CP_SENSE_SIGHT, CP_SENSE_HEAT, CP_SENSE_TREMOR, CP_SENSE_KINDS } CpSenseKind;
typedef enum { CP_EYE_PLAIN, CP_EYE_DARK, CP_EYE_UV, CP_EYE_KINDS } CpEyeKind;
typedef enum { CP_GROUND_DUNE, CP_GROUND_SOIL, CP_GROUND_ROCK, CP_GROUND_KINDS } CpGround;

/* integer square root, floor */
uint32_t cp_sense_isqrt64(uint64_t v);

/* v * q / 1024, floor, q clamped to [0, CP_SENSE_FACTOR_MAX_Q10], result capped at CP_SENSE_RANGE_MAX_MM */
int32_t cp_sense_scale(int32_t v, int32_t q10);

/* level clamped to 1..5; linear from lo (level 1) to hi (level 5), plan section 4 */
int32_t cp_sense_level_range_mm(int32_t lo_mm, int32_t hi_mm, int level);

/* base range of hearing (15-35 m) and sight (40-70 m, daylight) by level */
int32_t cp_sense_base_range_mm(CpSenseKind kind, int level);

/* range = base x light x ground x weather x cover, each a Q10 factor; a factor of 0 gives 0.
 * Monotonic: never grows when any factor falls. */
int32_t cp_sense_range_mm(int32_t base_mm, int32_t light_q10, int32_t ground_q10, int32_t weather_q10, int32_t cover_q10);

/* squared compare, no sqrt: 1 when the distance (dx, dy in mm) is <= range_mm */
int cp_sense_within(int32_t dx_mm, int32_t dy_mm, int32_t range_mm);

/* sound: factor on the distance a noise is heard at, 10^(dB/20) as Q10, db in tenths of dB, clamped to +-40 dB.
 * 6.02 dB is one doubling of distance (spherical spreading); 10 dB is 3.16. */
int32_t cp_sense_noise_gain_q10(int32_t db_tenths);

/* light: factor on sight range for an eye kind at daylight 0..1024 (0 night, 1024 noon), linear between.
 * Plain: 1.0 by day, 0.5 at night. Dark: 0.7 by day (dazzle), 1.0 at night. UV: 1.0 by day, 0.3 at night (0.5 x 0.6). */
int32_t cp_sense_light_q10(CpEyeKind eye, int32_t daylight_q10);

/* cover 0..255 (island undergrowth) to a sight factor: 1.0 down to 0.125 */
int32_t cp_sense_cover_q10(int32_t cover);

/* heat pit: range for a warm body. dT_mK = surface above background (millikelvin), area_cm2 = projected area,
 * level 1..5 sets the threshold 0.31 W/m2 (level 1) falling by 10^(-1/4) per level to 0.031 (level 5).
 * Lambertian point source, linear in dT near 293 K, emissivity 0.95: r^2 = 1.7275 dT A / thr. wet_q10 is the wet factor on the range. */
int32_t cp_sense_heat_range_mm(int32_t dT_mK, int32_t area_cm2, int level, int32_t wet_q10);

/* factor on heat range for a wet body, wetness 0..1024: dry 1.0, soaked 42/1024 (0.041 = sqrt of 0.17 % passed by 0.1 mm of water) */
int32_t cp_sense_wet_q10(int32_t wetness_q10);

/* tremor by ground (dune, soil, rock) and level: range 12-30, 25-50, 40-80 m */
int32_t cp_sense_tremor_range_mm(CpGround g, int level);
/* surface wave speed in m/s (50, 250, 1500: assumed [U]) and coupling of a soft foot as Q10 (1.0, 1.0, 0.3) */
int32_t cp_sense_ground_speed_mps(CpGround g);
int32_t cp_sense_ground_coupling_q10(CpGround g);
/* arrival gap in microseconds between two feet spacing_mm apart */
int32_t cp_sense_tremor_delay_us(int32_t spacing_mm, int32_t speed_mps);
/* direction error in milliradians for a nerve timing jitter in microseconds: jitter x speed / spacing, capped at 1571 (pi/2) */
int32_t cp_sense_dir_error_mrad(int32_t jitter_us, int32_t spacing_mm, int32_t speed_mps);

/* evidence 0..1023 per pair per channel. One tick: + rate x (range - dist) / range when within range, - fall always. */
int32_t cp_sense_evidence_step(int32_t ev, int32_t dist_mm, int32_t range_mm, int32_t rate, int32_t fall);
/* 0 none, 1 hint, 2 located, 3 identified */
int cp_sense_level_of(int32_t ev);
/* two senses agreeing: evidence adds, capped */
int32_t cp_sense_evidence_add(int32_t a, int32_t b);

/* warning lead in ms: (detect - attack start) / speed, never negative */
int32_t cp_sense_lead_ms(int32_t detect_mm, int32_t attack_mm, int32_t speed_mmps);

#ifdef __cplusplus
}
#endif
#endif
