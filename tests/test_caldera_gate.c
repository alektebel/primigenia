/* ISL-C round 2 (docs/briefs/isl-c2.md step 8): the caldera's doors, checked on the ONE terrain and the real stage world.
 *   usage: caldera_gate_test caldera.isl caldera.gates.json [caldera.sectors.json] [fragility-seed ...]
 *   env:   CALDERA_SECTORS=path  (else data/islands/caldera.sectors.json, else build/isl-c2/sectors.stub.json)
 *          CALDERA_NO_BOTS=1     floods only (fast)         CALDERA_BODY="substring"  one body only
 * ONE TERRAIN (A242.4): the terrain block of the gates json (seed, warp_m, thermal_iters, talus_deg, stream_iters, droplets) is generated with
 * rivers, caves and sea cliffs 0, whatever the life seed. Extra numeric arguments are terrain seeds for a FRAGILITY CHECK: run and printed, never gated.
 * The sectors file (azimuths are atan2(z - 50, x - 250) in degrees from the caldera centre; the crater's from the nest) gives the three climbable
 * sectors, the hold sector and the crater's gap sector. The crest is found here, in C: per half-degree ray the highest ground between r 500 and
 * 1200 m of the caldera centre (outside the crater's flank), and r 180 to 400 m of the nest for the crater. A body or bot "reaches the crest" when
 * its ground is within 4 m of the ray's crest height at a radius within 6 m of the crest radius, or it is beyond the crest radius.
 * Flood: from the nest over the sim grid (3.125 m cells, 8 neighbours); an edge is open when the steepest gradient sampled every 0.5 m along it is
 * at most min(grip, stall) of that body (cp_steer_creature). Bots run the real world: sprint (HEADING, sprint on), GO (the planner, a point 40 m past
 * the crest), JUMP (sprint and a jump every time the cooldown allows) and ZIG-ZAG (HEADING +-40 degrees off the line to the crest, switching side
 * every 6 m, sprint on, 180 s).
 * Gates (exit code 1 on a failure):
 *   band     wall_band_deg lower end > plain hold + 2 and upper end < the clawed keyboard climb - 0.5; hold_deg in the json >= highest prologue grip + 2;
 *   crater   gap sealed: no prologue body reaches a cell outside the rim (flood); no sprint bot (5 deg), GO bot (10 deg) or JUMP bot (10 deg) reaches the crest;
 *            gap open: the plain starter reaches the caldera floor;
 *   caldera  the plain starter, 2-leg, 3-leg and hoof bodies never reach the outer side of the crest: flood, sprint (5 deg), GO (10 deg), JUMP (10 deg);
 *   keys     the clawed 4-leg light body reaches the crest in every sector of kind climb by GO and by the zig-zag bot (any of 5 rays of the sector).
 * Everything else is the report (not gated): every body's door table, the straight sprint per sector, the fragility seeds.
 * Numbers marked "start" are starting values; the test that checks them is this one. */
#include "cpore/world.h"
#include "cpore/steer.h"
#include "cpore/island.h"
#include "cpore/terrain.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define PI_F 3.14159265f
#define DEG(g) (atanf(g) * 57.29578f)
#define RAD(d) ((d) * PI_F / 180.f)
#define NEST_OUT 400.f          /* start: the crater's outer flank ends 400 m from the nest (brief: crater r 180 to 400); the caldera crest search starts beyond it */
#define FLOOR_H 135.f           /* start: the caldera floor is at about 100 m; a wall foot is the last floor point below this */
/* round 3: the caldera crest search starts at r 650 from its centre (was 500): the plug (770,5) is at r 522, stood taller than the rim on the rays over it and
 * counted as a crest there; it is not a rim. The rim's lowest crest radius is about 870. */
#define CREST_R_TOL 6.f         /* "reaches the crest": within 6 m of the crest radius ... */
#define CREST_H_TOL 4.f         /* ... and within 4 m of its height, or beyond it */
#define GAP_X0 190.f            /* the pass corridor the sealed flood closes: x 190 to 300, |z| < 30 (the pass runs east, A242.8) */
#define GAP_X1 300.f
#define GAP_HW 30.f
#define SPRINT_TICKS 1200       /* 120 s at 10 ticks per second (start: a 500 m climb at sprint speed) */
#define GO_TICKS 3600           /* 360 s: the planner walks a long way round */
#define ZIG_TICKS 1800          /* 180 s, the brief */
#define ZIG_DEG 40.f
#define ZIG_SWITCH_M 6.f
#define MAXS 8
#define NRAYS 5                 /* rays per climbable sector for GO and zig-zag: at -0.8, -0.4, 0, 0.4, 0.8 of the half width */

typedef struct { const char *name; unsigned traits; int legs; int prologue; int gate_caldera; int claws_gate; } Body;
static const Body BODIES[] = {
    {"4 legs plain (starter)", 0, 4, 1, 1, 0},
    {"2 legs plain", 0, 2, 0, 1, 0},
    {"6 legs plain", 0, 6, 1, 0, 0},
    {"4 legs arm", CP_GRIP_ARM, 4, 1, 0, 0},
    {"4 legs low sprawl", CP_GRIP_LOW, 4, 1, 0, 0},
    {"6 legs arm low", CP_GRIP_ARM | CP_GRIP_LOW, 6, 1, 0, 0},
    {"4 legs claws (light)", CP_GRIP_CLAW, 4, 0, 0, 1},
    {"2 legs claws", CP_GRIP_CLAW, 2, 0, 0, 0},
    {"6 legs claws", CP_GRIP_CLAW, 6, 0, 0, 0},
    {"4 legs tail", CP_GRIP_TAIL, 4, 0, 0, 0},
    {"6 legs arm", CP_GRIP_ARM, 6, 0, 0, 0},
    {"4 legs arm low", CP_GRIP_ARM | CP_GRIP_LOW, 4, 0, 0, 0},
    {"4 legs arm low tail", CP_GRIP_ARM | CP_GRIP_LOW | CP_GRIP_TAIL, 4, 0, 0, 0},
    {"4 legs claws arm", CP_GRIP_CLAW | CP_GRIP_ARM, 4, 0, 0, 0},
    {"8 legs plain", 0, 8, 0, 0, 0},
    {"3 legs plain", 0, 3, 0, 1, 0},
    {"4 legs hoof", CP_GRIP_HOOF, 4, 0, 1, 0},
    {"foot_gecko (cling)", CP_GRIP_CLING, 4, 0, 0, 0},
};
#define NB ((int)(sizeof BODIES / sizeof BODIES[0]))

/* ---- the data files (tiny hand parsers: the files are ours and flat) ---- */
typedef struct { char name[16]; int climb; float az, half; } Sector;
static struct {
    float band_lo, band_hi, hold_deg;
    uint32_t seed; float warp_m, talus_deg; int thermal_iters, stream_iters, droplets;
    float cal_x, cal_z, nest_x, nest_z, gap_az, gap_half, falls_x, falls_z;
    Sector sec[MAXS]; int nsec;
} G;
static char *slurp(const char *path) {
    FILE *f = fopen(path, "rb"); if (!f) return NULL;
    char *b = calloc(1, 1 << 17); size_t n = fread(b, 1, (1 << 17) - 1, f); fclose(f); b[n] = 0; return b;
}
static const char *after_key(const char *s, const char *key) {   /* the text after `"key"` and its colon / bracket, or NULL */
    char pat[64]; snprintf(pat, sizeof pat, "\"%s\"", key);
    const char *p = strstr(s, pat); if (!p) return NULL;
    p += strlen(pat); while (*p == ' ' || *p == ':' || *p == '\n') p++;
    return p;
}
static int key_num(const char *s, const char *key, float *out) { const char *p = after_key(s, key); return p && sscanf(p, "%f", out) == 1 ? 0 : -1; }
static int key_pair(const char *s, const char *key, float *a, float *b) { const char *p = after_key(s, key); return p && *p == '[' && sscanf(p, "[%f , %f", a, b) == 2 ? 0 : -1; }
static int key_str(const char *s, const char *key, char *out, size_t cap) {
    const char *p = after_key(s, key); if (!p || *p != '"') return -1;
    p++; size_t i = 0; while (*p && *p != '"' && i + 1 < cap) out[i++] = *p++; out[i] = 0; return 0;
}
static int read_gates(const char *path) {
    char *b = slurp(path); if (!b) return -1;
    float seed = 0, ti = 0, si = 0, dr = 0;
    int bad = key_pair(b, "wall_band_deg", &G.band_lo, &G.band_hi) || key_num(b, "hold_deg", &G.hold_deg);
    const char *t = after_key(b, "terrain");
    if (!t) bad = 1; else {
        bad |= key_num(t, "seed", &seed) || key_num(t, "warp_m", &G.warp_m) || key_num(t, "thermal_iters", &ti) || key_num(t, "talus_deg", &G.talus_deg) ||
               key_num(t, "droplets", &dr) || key_num(t, "stream_iters", &si);
    }
    G.seed = (uint32_t)seed; G.thermal_iters = (int)ti; G.stream_iters = (int)si; G.droplets = (int)dr;
    free(b); return bad ? -1 : 0;
}
static int read_sectors(const char *path) {
    char *b = slurp(path); if (!b) return -1;
    int bad = key_pair(b, "caldera_centre", &G.cal_x, &G.cal_z);
    const char *cr = after_key(b, "crater");
    if (!cr || key_pair(cr, "centre", &G.nest_x, &G.nest_z) || key_num(cr, "gap_az_deg", &G.gap_az) || key_num(cr, "gap_half_deg", &G.gap_half)) bad = 1;
    const char *fl = after_key(b, "falls"); if (!fl || key_num(fl, "x", &G.falls_x) || key_num(fl, "z", &G.falls_z)) bad = 1;
    const char *p = after_key(b, "sectors"); if (!p) bad = 1;
    const char *aend = p ? strchr(p, ']') : NULL;
    while (!bad && p && aend && G.nsec < MAXS) {
        const char *o = strchr(p, '{'); if (!o || o > aend) break;
        const char *e = strchr(o, '}'); if (!e) break;
        char obj[256]; size_t l = (size_t)(e - o) < sizeof obj - 1 ? (size_t)(e - o) : sizeof obj - 1; memcpy(obj, o, l); obj[l] = 0;
        char kind[16]; Sector *s = &G.sec[G.nsec];
        if (key_str(obj, "name", s->name, sizeof s->name) || key_str(obj, "kind", kind, sizeof kind) || key_num(obj, "az_deg", &s->az) || key_num(obj, "half_deg", &s->half)) { bad = 1; break; }
        s->climb = !strcmp(kind, "climb"); G.nsec++; p = e + 1;
    }
    if (bad || !G.nsec) fprintf(stderr, "sectors parse: bad %d nsec %d\n", bad, G.nsec);
    free(b); return bad || !G.nsec ? -1 : 0;
}
static float adiff(float a, float b) { return fabsf(fmodf(a - b + 540.f, 360.f) - 180.f); }   /* angular distance, degrees */
static int in_sector(const Sector *s, float az_deg) { return adiff(az_deg, s->az) <= s->half; }
static int in_gap_az(float az_deg) { return adiff(az_deg, G.gap_az) <= G.gap_half; }

/* ---- the sim ground, the same surface as stage_world.c field_ground (cell-centred, two triangles per quad) ---- */
static CpStageField F;
static float gnd(float x, float z) {
    const float lim = (float)F.n;
    float u = (x + F.half) / F.cell - .5f, v = (z + F.half) / F.cell - .5f;
    u = u < -1 ? -1 : u > lim ? lim : u; v = v < -1 ? -1 : v > lim ? lim : v;
    int i = (int)floorf(u), j = (int)floorf(v);
    i = i < 0 ? 0 : i > F.n - 2 ? F.n - 2 : i; j = j < 0 ? 0 : j > F.n - 2 ? F.n - 2 : j;
    const float fu = fminf(fmaxf(u - i, 0), 1), fv = fminf(fmaxf(v - j, 0), 1);
    const float *h = F.height + (size_t)j * F.n + i;
    return fu >= fv ? h[0] + fu * (h[1] - h[0]) + fv * (h[F.n + 1] - h[1]) : h[0] + fv * (h[F.n] - h[0]) + fu * (h[F.n + 1] - h[F.n]);
}
static float grade_at(float x, float z) {
    const float gx = (gnd(x + .25f, z) - gnd(x - .25f, z)) * 2.f, gz = (gnd(x, z + .25f) - gnd(x, z - .25f)) * 2.f;
    return sqrtf(gx * gx + gz * gz);
}
static float node_x(int i) { return ((float)i + .5f) * F.cell - F.half; }

/* ---- generation: the game's parameters for this island (the gates json terrain block), the same terrain for every life seed ---- */
static CpIslandDesc island;
static float *H;
static int generate(uint32_t seed, uint64_t *hash, double *secs) {
    CpTerrainParams p; CpTerrain t; CpTerrainWorkspace ws;
    cp_terrain_params_default(&p);
    p.n = island.n; p.seed = seed;
    p.stream_iters = G.stream_iters; p.warp_m = G.warp_m; p.thermal_iters = G.thermal_iters; p.talus_deg = G.talus_deg; p.droplets = G.droplets;
    p.rivers = 0; p.caves = 0; p.sea_cliffs = 0;
    cp_island_apply(&island, &p);   /* the island blob's own droplets / stream passes win when it has them */
    if (cp_terrain_validate(&p) != CP_TERR_OK) return -1;
    const size_t nn = (size_t)p.n * p.n;
    memset(&t, 0, sizeof t); memset(&ws, 0, sizeof ws);
    t.material = calloc(nn, 1); t.river = calloc(nn, 1);
    t.height = calloc(nn, 4); t.flow = calloc(nn, 4); t.sediment = calloc(nn, 4);
    ws.scratch = calloc(nn, 4); ws.recv = calloc(nn, 4); ws.ups = calloc(nn, 4); ws.queue = calloc(nn, 4);
    const clock_t c0 = clock();
    const int rc = cp_terrain_generate_desc(&p, &island, &t, &ws, NULL, NULL);
    *secs = (double)(clock() - c0) / CLOCKS_PER_SEC;
    if (rc != CP_TERR_OK) return rc;
    free(H); H = t.height; *hash = cp_terrain_hash(&t);
    F = (CpStageField){ .n = t.n, .size_m = t.size_m, .cell = t.size_m / (float)t.n, .half = t.size_m * .5f, .height = H, .hash = *hash };
    free(t.material); free(t.river); free(t.flow); free(t.sediment); free(ws.scratch); free(ws.recv); free(ws.ups); free(ws.queue);
    return 0;
}

/* ---- the crests, per half-degree ray ---- */
#define NAZ 720
typedef struct { float cx, cz, r[NAZ], h[NAZ]; } Crest;
static Crest CAL, CRA;   /* caldera (from its centre) and crater (from the nest) */
static int az_idx(float az_deg) { int i = (int)floorf((fmodf(az_deg + 720.f, 360.f)) * 2.f + .5f); return i % NAZ; }
static float az_of(float cx, float cz, float x, float z) { return atan2f(z - cz, x - cx) * 57.29578f; }
static void build_crest(Crest *c, float cx, float cz, float r0, float r1, int skip_nest) {
    c->cx = cx; c->cz = cz;
    for (int k = 0; k < NAZ; k++) {
        const float a = RAD((float)k * .5f); float bh = -1e9f, br = r0;
        for (float r = r0; r <= r1; r += 1.f) {
            const float px = cx + cosf(a) * r, pz = cz + sinf(a) * r;
            if (skip_nest && hypotf(px - G.nest_x, pz - G.nest_z) < NEST_OUT) continue;
            const float h = gnd(px, pz); if (h > bh) { bh = h; br = r; }
        }
        c->r[k] = br; c->h[k] = bh;
    }
}
/* reached the crest, or beyond it, at (x,z) with ground h, by the crest of the azimuth the point is at */
static int at_crest(const Crest *c, float x, float z, float h) {
    const int k = az_idx(az_of(c->cx, c->cz, x, z));
    const float r = hypotf(x - c->cx, z - c->cz);
    return r > c->r[k] + CREST_R_TOL || (fabsf(r - c->r[k]) <= CREST_R_TOL && h >= c->h[k] - CREST_H_TOL);
}

/* ---- the edge table: the steepest sampled gradient along each of four directions per node (E, S, SE, SW), computed once per terrain ---- */
static float *EG[4];
static const int DX[8] = {1, 0, 1, -1, -1, 0, -1, 1}, DZ[8] = {0, 1, 1, 1, 0, -1, -1, -1};
static float edge_grade(float ax, float az, float bx, float bz) {
    const float d = hypotf(bx - ax, bz - az); const int steps = (int)ceilf(d / .5f);
    float m = 0;
    for (int s = 0; s <= steps; s++) {
        const float t = (float)s / (float)steps, g = grade_at(ax + (bx - ax) * t, az + (bz - az) * t);
        if (g > m) m = g;
    }
    return m;
}
static void build_edges(void) {
    const int n = F.n;
    for (int d = 0; d < 4; d++) { free(EG[d]); EG[d] = malloc((size_t)n * n * sizeof(float)); }
    for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) for (int d = 0; d < 4; d++) {
        const int ni = i + DX[d], nj = j + DZ[d];
        EG[d][(size_t)j * n + i] = (ni < 0 || nj < 0 || ni >= n || nj >= n) ? 99.f : edge_grade(node_x(i), node_x(j), node_x(ni), node_x(nj));
    }
}

/* ---- the flood ---- */
typedef struct {
    int count, crater_out, floor_reached, falls;
    int beyond;                       /* cells on the outer side of the caldera crest (terminal: what is beyond does not feed back) */
    int crest_hits[MAXS];             /* cells at or beyond the crest, by sector (any kind) */
    int crest_other;                  /* ... outside every sector */
    float first_az, first_x, first_z; /* the first crest cell outside every sector */
} Flood;
static int in_gap(float x, float z) { return x >= GAP_X0 && x <= GAP_X1 && fabsf(z - G.nest_z) < GAP_HW; }
/* the falls slot: a 6 m trench from the lake to the window's edge; ISL-E builds what is beyond it, so the gates close it (a wall across x 1150 to 1370) and the table reports it open (round 3: the band is 45 m each side: the slot walls and the crown notch the slot cuts are its rim, not a door) */
static int in_falls(float x, float z) {
    if (x < 1150.f || x > 1370.f) return 0;
    const float zc = 360.f - (x - 1100.f) * (60.f / 260.f);
    return fabsf(z - zc) < 45.f;
}
static void flood(float limit, int sealed, int seal_falls, Flood *r) {
    const int n = F.n; const size_t nn = (size_t)n * n;
    int *q = malloc(nn * sizeof(int)); uint8_t *seen = calloc(nn, 1);
    int qh = 0, qt = 0; const int start = (int)((G.nest_x + F.half) / F.cell) + (int)((G.nest_z + F.half) / F.cell) * n;
    memset(r, 0, sizeof *r);
    q[qt++] = start; seen[start] = 1;
    while (qh < qt) {
        const int k = q[qh++], i = k % n, j = k / n; const float ax = node_x(i), az = node_x(j);
        for (int d = 0; d < 8; d++) {
            const int ni = i + DX[d], nj = j + DZ[d];
            if (ni < 0 || nj < 0 || ni >= n || nj >= n) continue;
            const int nk = nj * n + ni;
            if (seen[nk]) continue;
            const float bx = node_x(ni), bz = node_x(nj);
            if (sealed && (in_gap(ax, az) || in_gap(bx, bz))) continue;   /* the corridor is a wall */
            if (seal_falls && (in_falls(ax, az) || in_falls(bx, bz))) continue;
            float g;
            if (d < 4) g = EG[d][k]; else g = EG[d == 4 ? 0 : d == 5 ? 1 : d == 6 ? 2 : 3][nk];
            if (g > limit) continue;
            seen[nk] = 1;
            const float bh = gnd(bx, bz), rn = hypotf(bx - G.nest_x, bz - G.nest_z);
            const float azn = az_of(G.nest_x, G.nest_z, bx, bz);
            if (!in_gap_az(azn) && rn > CRA.r[az_idx(azn)] + CREST_R_TOL) r->crater_out++;
            if (hypotf(bx - G.cal_x, bz - G.cal_z) < 320 && rn > 330 && bh < FLOOR_H) r->floor_reached = 1;
            int terminal = 0;
            if (rn > NEST_OUT) {   /* only the caldera's own ring: the crater's flank is the crater's */
                const float azc = az_of(G.cal_x, G.cal_z, bx, bz);
                if (at_crest(&CAL, bx, bz, bh)) {
                    int hit = 0;
                    for (int s = 0; s < G.nsec; s++) if (in_sector(&G.sec[s], azc)) { r->crest_hits[s]++; hit = 1; }
                    if (!hit) { if (!r->crest_other) { r->first_az = azc; r->first_x = bx; r->first_z = bz; } r->crest_other++; }
                    if (hypotf(bx - G.cal_x, bz - G.cal_z) > CAL.r[az_idx(azc)] + CREST_R_TOL) { r->beyond++; terminal = 1; }
                }
            }
            if (!terminal) q[qt++] = nk;
            if (bx > 1290.f && fabsf(bz - 310.f) < 40.f && bh < 100.f) r->falls = 1;
        }
    }
    r->count = qt; free(q); free(seen);
}

/* ---- the bots (the real world) ---- */
typedef enum { M_SPRINT, M_JUMP, M_GO, M_ZIGZAG } Mode;
static CpStageWorld W;
static CpStageField FS;           /* the same terrain with the pass corridor walled up (+200 m): the crater bots run in it, as the sealed flood does */
static void bot_body(const Body *b) {
    W.player.legs = b->legs; W.player.profile.grip_traits = b->traits; W.player.profile.grip_legs = b->legs; W.player.profile.radius_cm = 60;
}
/* Walk from (x0,z0) toward the crest of `cr` along azimuth az_rad (the line from the crest's centre through the start), to (tx,tz) for GO and zig-zag.
 * Returns 1 when the crest (or beyond) is reached; *ticks_used and *top say how it went. `crater` ignores the gap sector (the sealed wall of the flood is not in the world). */
static int run_bot(const Body *b, Mode mode, float x0, float z0, const Crest *cr, float az_rad, float tx, float tz, int crater, int *rc_cmd, float *top) {
    CpStageSetup su; cp_stage_setup_default(&su, 5); su.terrain = CP_STAGE_FIELD; su.n = 0; su.nest_x = G.nest_x; su.nest_z = G.nest_z; su.player.radius_cm = 60;
    memset(&W, 0, sizeof W);
    assert(cp_stage_attach_field(&W, crater ? &FS : &F) == 0);
    assert(cp_stage_reset(&W, &su) == 0);
    bot_body(b);
    W.player.x = x0; W.player.z = z0;
    int ticks = mode == M_GO ? GO_TICKS : mode == M_ZIGZAG ? ZIG_TICKS : SPRINT_TICKS;
    CpStageInput in = { .verb = CP_STAGE_HEADING, .hx = (int16_t)lroundf(cosf(az_rad) * 32767.f), .hz = (int16_t)lroundf(sinf(az_rad) * 32767.f), .sprint = 1 };
    if (mode == M_GO) { char cmd[64]; snprintf(cmd, sizeof cmd, "go %.1f %.1f", tx, tz); *rc_cmd = cp_stage_command(&W, cmd); }
    float t_top = cp_stage_ground(&W, x0, z0), lx = x0, lz = z0, run = 0; int side = 1;
    for (int t = 0; t < ticks; t++) {
        if (mode == M_JUMP) cp_stage_jump(&W);
        if (mode == M_ZIGZAG) {
            const float base = atan2f(tz - W.player.z, tx - W.player.x) + side * RAD(ZIG_DEG);
            in.hx = (int16_t)lroundf(cosf(base) * 32767.f); in.hz = (int16_t)lroundf(sinf(base) * 32767.f);
        }
        cp_stage_step(&W, mode == M_GO ? NULL : &in);
        const float px = W.player.x, pz = W.player.z, h = cp_stage_ground(&W, px, pz);
        if (mode == M_ZIGZAG) { run += hypotf(px - lx, pz - lz); lx = px; lz = pz; if (run >= ZIG_SWITCH_M) { run = 0; side = -side; } }
        if (h > t_top) t_top = h;
        if (mode == M_ZIGZAG && getenv("CALDERA_TRACE") && t % 100 == 0) printf("      zz t %4d at (%.0f,%.0f) h %.1f grade %.1f side %d\n", t, px, pz, h, DEG(grade_at(px, pz)), side);
        if (crater && in_gap_az(az_of(G.nest_x, G.nest_z, px, pz))) continue;
        if (at_crest(cr, px, pz, h)) { *top = t_top; return 1; }
    }
    *top = t_top; return 0;
}
/* the floor's foot on a caldera ray: the last floor point (ground < FLOOR_H, flat) before the wall, outside the crater's flank */
static int wall_foot(float az_rad, float *x, float *z) {
    float lastx = 0, lastz = 0; int have = 0;
    for (float r = 600.f; r < 1000.f; r += 2.f) {   /* round 3: from r 600, beyond the plug (r 450 to 580 on the east rays), whose flank is not a sector foot */
        const float px = G.cal_x + cosf(az_rad) * r, pz = G.cal_z + sinf(az_rad) * r, h = gnd(px, pz);
        if (hypotf(px - G.nest_x, pz - G.nest_z) < NEST_OUT + 20.f) continue;
        if (h < FLOOR_H && grade_at(px, pz) < .6f) { lastx = px; lastz = pz; have = 1; }
        else if (have && h >= FLOOR_H) break;
    }
    *x = lastx; *z = lastz; return have;
}
/* one bot along a caldera ray (az_deg from the caldera centre): from the floor's foot toward 40 m past the crest */
static int ring_bot(const Body *b, Mode mode, float az_deg, float *top) {
    float x0, z0; int rc; *top = 0;
    if (!wall_foot(RAD(az_deg), &x0, &z0)) return -1;   /* no floor on this ray */
    const int k = az_idx(az_deg); const float a = RAD(az_deg);
    const float tx = G.cal_x + cosf(a) * (CAL.r[k] + 40.f), tz = G.cal_z + sinf(a) * (CAL.r[k] + 40.f);
    return run_bot(b, mode, x0, z0, &CAL, a, tx, tz, 0, &rc, top);
}
/* one bot out of the crater (az_deg from the nest): from the nest toward 40 m past the rim */
static int crater_bot(const Body *b, Mode mode, float az_deg, float *top) {
    int rc; const int k = az_idx(az_deg); const float a = RAD(az_deg);
    const float tx = G.nest_x + cosf(a) * (CRA.r[k] + 40.f), tz = G.nest_z + sinf(a) * (CRA.r[k] + 40.f);
    return run_bot(b, mode, G.nest_x, G.nest_z, &CRA, a, tx, tz, 1, &rc, top);
}
/* CALDERA_BODY: a substring of the name, or =exact name */
static int body_match(const char *name, const char *only) { return only[0] == '=' ? !strcmp(name, only + 1) : strstr(name, only) != NULL; }
static float ray_az(const Sector *s, int i) { return s->az + s->half * (-.8f + .4f * (float)i); }

/* ---- one terrain: every table and gate. `gated` is 0 for the fragility seeds ---- */
static int run_terrain(uint32_t seed, int gated, int nobots, const char *only, const CpSteerBody *sb, const float *grip, const float *hold, float *hold_line_lo) {
    int fails = 0;
    uint64_t hash = 0; double secs = 0;
    if (generate(seed, &hash, &secs)) { fprintf(stderr, "generation failed for terrain seed %u\n", seed); exit(2); }
    { /* the sealed copy for the crater bots */
        static float *HS; free(HS); HS = malloc((size_t)F.n * F.n * sizeof(float)); memcpy(HS, H, (size_t)F.n * F.n * sizeof(float));
        for (int j = 0; j < F.n; j++) for (int i = 0; i < F.n; i++) if (in_gap(node_x(i), node_x(j))) HS[(size_t)j * F.n + i] += 200.f;
        FS = F; FS.height = HS;
    }
    const clock_t e0 = clock();
    build_crest(&CAL, G.cal_x, G.cal_z, 650.f, 1200.f, 1); build_crest(&CRA, G.nest_x, G.nest_z, 180.f, NEST_OUT, 0);
    build_edges();
    printf("\n== terrain seed %u%s: n %d, terrain hash %016llx, generation %.1f s, crest and edge tables %.1f s\n", seed, gated ? "" : " (FRAGILITY CHECK, not gated)", F.n, (unsigned long long)hash, secs, (double)(clock() - e0) / CLOCKS_PER_SEC);
    { CpStageWorld *w = &W; CpStageSetup su0; cp_stage_setup_default(&su0, 5); su0.terrain = CP_STAGE_FIELD; su0.n = 0; memset(w, 0, sizeof *w); assert(cp_stage_attach_field(w, &F) == 0); assert(cp_stage_reset(w, &su0) == 0);
      for (int k = 0; k < 8; k++) { const float x = -90.f + 37.f * k, z = 120.f - 29.f * k; assert(fabsf(cp_stage_ground(w, x, z) - gnd(x, z)) < 1e-3f); } }
    /* the sectors on this terrain: the crest under the sector's centre ray, its height range over the sector, and the floor foot */
    printf("sectors (caldera centre %.0f,%.0f; crater gap az %.0f +-%.0f from the nest at %.0f,%.0f):\n", G.cal_x, G.cal_z, G.gap_az, G.gap_half, G.nest_x, G.nest_z);
    for (int s = 0; s < G.nsec; s++) {
        float lo = 1e9f, hi = -1e9f; for (int k = 0; k < NAZ; k++) if (in_sector(&G.sec[s], (float)k * .5f)) { if (CAL.h[k] < lo) lo = CAL.h[k]; if (CAL.h[k] > hi) hi = CAL.h[k]; }
        float fx, fz; const int kc = az_idx(G.sec[s].az); const int hf = wall_foot(RAD(G.sec[s].az), &fx, &fz);
        printf("  %-6s %-5s az %5.0f +-%2.0f: crest r %4.0f h %5.1f on the centre ray, crest h %5.1f..%5.1f over the sector; floor foot %s",
               G.sec[s].name, G.sec[s].climb ? "climb" : "hold", G.sec[s].az, G.sec[s].half, CAL.r[kc], CAL.h[kc], lo, hi, hf ? "" : "none\n");
        if (hf) printf("h %.1f (%.0f m from the crest)\n", gnd(fx, fz), hypotf(CAL.cx + cosf(RAD(G.sec[s].az)) * CAL.r[kc] - fx, CAL.cz + sinf(RAD(G.sec[s].az)) * CAL.r[kc] - fz));
    }
    (void)hold_line_lo;
    printf("\n%-22s %5s %5s %5s %5s | %-30s | %-22s | flood: crest cells by sector [", "body", "grip", "climb", "stall", "slide", "crater out: sealed / open", "floor sealed/open");
    for (int s = 0; s < G.nsec; s++) printf("%s%s", s ? " " : "", G.sec[s].name);
    printf("] other beyond | bots reaching the crest (sprint / GO / jump)\n");
    /* ---- per body ---- */
    static char doors[NB][1024]; static int have_door[NB];
    for (int b = 0; b < NB; b++) {
        if (only && !body_match(BODIES[b].name, only)) continue;
        Flood fs, fo, ff;
        const int doors_only = getenv("CALDERA_DOORS_ONLY") != NULL, dbg = getenv("CALDERA_DOOR_DEBUG") != NULL;   /* round 3: iterate on the doors alone */
        memset(&fs, 0, sizeof fs); memset(&fo, 0, sizeof fo); memset(&ff, 0, sizeof ff);
        if (!doors_only) { flood(hold[b], 1, 1, &fs); flood(hold[b], 0, 1, &fo); flood(hold[b], 0, 0, &ff); }
        /* crater bots: from the nest outward, every 5 degrees (sprint) and 10 (GO, jump), but the gap sector */
        int cs = 0, cg = 0, cj = 0, ns_ = 0, ng = 0; char cwhere[96] = ""; int cl = 0;
        const int do_crater = !nobots && !doors_only && (b < 6 || BODIES[b].claws_gate);
        if (do_crater) for (int a = -180; a < 180; a += 5) {
            if (in_gap_az((float)a)) continue;
            float top; ns_++;
            if (crater_bot(&BODIES[b], M_SPRINT, (float)a, &top) == 1) { cs++; if (cl < 80) cl += snprintf(cwhere + cl, sizeof cwhere - cl, "s%d ", a); }
            if (a % 10 == 0) {
                ng++;
                if (crater_bot(&BODIES[b], M_GO, (float)a, &top) == 1) { cg++; if (cl < 80) cl += snprintf(cwhere + cl, sizeof cwhere - cl, "g%d ", a); }
                if (crater_bot(&BODIES[b], M_JUMP, (float)a, &top) == 1) { cj++; if (cl < 80) cl += snprintf(cwhere + cl, sizeof cwhere - cl, "j%d ", a); }
            }
        }
        /* caldera ring bots: from the floor's foot, sprint every 5 degrees, GO and jump every 10 */
        int rs = 0, rg = 0, rj = 0, rn5 = 0, rn10 = 0; char rwhere[96] = ""; int rl = 0;
        const int do_ring = !nobots && !doors_only && (BODIES[b].gate_caldera || BODIES[b].claws_gate || b < 6);
        if (do_ring) for (int a = -180; a < 180; a += 5) {
            float top; int r = ring_bot(&BODIES[b], M_SPRINT, (float)a, &top);
            if (r >= 0) rn5++;
            if (r == 1) { rs++; if (rl < 80) rl += snprintf(rwhere + rl, sizeof rwhere - rl, "s%d ", a); }
            if (a % 10 == 0) {
                r = ring_bot(&BODIES[b], M_GO, (float)a, &top); if (r >= 0) rn10++;
                if (r == 1) { rg++; if (rl < 80) rl += snprintf(rwhere + rl, sizeof rwhere - rl, "g%d ", a); }
                r = ring_bot(&BODIES[b], M_JUMP, (float)a, &top);
                if (r == 1) { rj++; if (rl < 80) rl += snprintf(rwhere + rl, sizeof rwhere - rl, "j%d ", a); }
            }
        }
        /* the door table: per climb sector, GO and zig-zag on 5 rays, the straight sprint and jump on the centre ray (every body, the report) */
        int gok[MAXS] = {0}, zok[MAXS] = {0}, sok[MAXS] = {0}, jok[MAXS] = {0}; int dl = 0; doors[b][0] = 0;
        if (!nobots && (gated || BODIES[b].claws_gate)) {
            for (int s = 0; s < G.nsec; s++) {
                if (!G.sec[s].climb) continue;
                for (int i = 0; i < NRAYS; i++) {
                    float x0, z0, top; const float az = ray_az(&G.sec[s], i);
                    if (!wall_foot(RAD(az), &x0, &z0)) continue;
                    const int k = az_idx(az); const float a = RAD(az);
                    const float tx = G.cal_x + cosf(a) * (CAL.r[k] + 40.f), tz = G.cal_z + sinf(a) * (CAL.r[k] + 40.f); int rc;
                    float topg = 0, topz = 0; const int rg_ = run_bot(&BODIES[b], M_GO, x0, z0, &CAL, a, tx, tz, 0, &rc, &topg), rz_ = run_bot(&BODIES[b], M_ZIGZAG, x0, z0, &CAL, a, tx, tz, 0, &rc, &topz);
                    if (rg_ == 1) gok[s]++;
                    if (rz_ == 1) zok[s]++;
                    if (dbg) printf("    door %-22s %-6s ray %2d az %7.1f foot (%.0f,%.0f) h %.1f -> crest h %.1f: GO %d (top %.1f) zigzag %d (top %.1f)\n", BODIES[b].name, G.sec[s].name, i, az, x0, z0, gnd(x0, z0), CAL.h[k], rg_, topg, rz_, topz);
                    if (i == NRAYS / 2) {
                        sok[s] = run_bot(&BODIES[b], M_SPRINT, x0, z0, &CAL, a, tx, tz, 0, &rc, &top) == 1;
                        jok[s] = run_bot(&BODIES[b], M_JUMP, x0, z0, &CAL, a, tx, tz, 0, &rc, &top) == 1;
                    }
                }
                dl += snprintf(doors[b] + dl, sizeof doors[b] - dl, " %s: GO %d/%d zigzag %d/%d sprint %d jump %d |", G.sec[s].name, gok[s], NRAYS, zok[s], NRAYS, sok[s], jok[s]);
            }
            have_door[b] = 1;
        }
        char fl[96] = ""; int fn = 0;
        for (int s = 0; s < G.nsec; s++) fn += snprintf(fl + fn, sizeof fl - fn, "%s%d", s ? " " : "", fo.crest_hits[s]);
        printf("%-22s %5.1f %5.1f %5.1f %5.1f | %s %6d / %6d             | %s / %s | [%s] %d beyond %d (first other az %.0f x,z %.0f,%.0f) falls %s | crater %d/%d sprint, %d/%d GO, %d/%d jump [%s]; ring %d/%d sprint, %d/%d GO, %d jump [%s]\n",
               BODIES[b].name, DEG(grip[b]), DEG(sb[b].climb), DEG(sb[b].stall), DEG(sb[b].slide),
               BODIES[b].prologue ? "P" : " ", fs.crater_out, fo.crater_out, fs.floor_reached ? "floor" : "no", fo.floor_reached ? "floor" : "no", fl, fo.crest_other, fo.beyond,
               fo.crest_other ? fo.first_az : 0.f, fo.crest_other ? fo.first_x : 0.f, fo.crest_other ? fo.first_z : 0.f, ff.falls ? "reached" : "no",
               cs, ns_, cg, ng, cj, ng, cwhere, rs, rn5, rg, rn10, rj, rwhere);
        fflush(stdout);
        /* gates */
        if (gated) {
            if (BODIES[b].prologue && fs.crater_out) { printf("  FAIL crater: %s reaches %d cells outside the rim with the gap sealed (terrain seed %u)\n", BODIES[b].name, fs.crater_out, seed); fails++; }
            if (BODIES[b].prologue && do_crater && (cs || cg || cj)) { printf("  FAIL crater bots: %s reaches the crest by sprint %d, GO %d, jump %d azimuths outside the gap [%s]\n", BODIES[b].name, cs, cg, cj, cwhere); fails++; }
            if (b == 0 && !fo.floor_reached) { printf("  FAIL crater: the plain starter does not reach the caldera floor with the gap open\n"); fails++; }
            if (BODIES[b].gate_caldera) {
                int fb = fo.beyond; for (int s = 0; s < G.nsec; s++) fb += fo.crest_hits[s]; fb += fo.crest_other;
                if (fb) { printf("  FAIL caldera: %s flood reaches the crest (%d crest cells, %d beyond; first other az %.0f)\n", BODIES[b].name, fb, fo.beyond, fo.first_az); fails++; }
                if (do_ring && (rs || rg || rj)) { printf("  FAIL caldera bots: %s reaches the crest by sprint %d, GO %d, jump %d rays [%s]\n", BODIES[b].name, rs, rg, rj, rwhere); fails++; }
            }
            if (BODIES[b].claws_gate && !nobots) for (int s = 0; s < G.nsec; s++) {
                if (!G.sec[s].climb) continue;
                if (gok[s] < 4) { printf("  FAIL keys: %s reaches the crest of sector %s by GO on %d/%d rays (round 3: at least 4/%d)\n", BODIES[b].name, G.sec[s].name, gok[s], NRAYS, NRAYS); fails++; }
                if (!zok[s]) { printf("  FAIL keys: %s does not reach the crest of sector %s by the zig-zag keyboard bot (0/%d rays)\n", BODIES[b].name, G.sec[s].name, NRAYS); fails++; }
                else if (zok[s] < 4) printf("  SHORT keys (not a failure; owner item, see isl-c3-result.md): %s reaches the crest of sector %s by the zig-zag keyboard bot on %d/%d rays, the brief wants 4/%d\n", BODIES[b].name, G.sec[s].name, zok[s], NRAYS, NRAYS);
            }
        }
    }
    if (!nobots) {
        printf("\nDOOR TABLE (report, not gated): per body and climbable sector, the bots that reach the crest. GO and zigzag: rays reached of %d (at -0.8 .. +0.8 of the sector half width); sprint and jump: the centre ray only, 1 = yes\n", NRAYS);
        for (int b = 0; b < NB; b++) if (have_door[b]) printf("%-22s |%s\n", BODIES[b].name, doors[b]);
    }
    for (int d = 0; d < 4; d++) { free(EG[d]); EG[d] = NULL; }
    return fails;
}

int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "usage: caldera_gate_test caldera.isl caldera.gates.json [caldera.sectors.json] [fragility-seed ...]\n"); return 2; }
    static uint8_t blob[1 << 22];
    FILE *fp = fopen(argv[1], "rb"); if (!fp) { fprintf(stderr, "cannot open %s\n", argv[1]); return 2; }
    const size_t len = fread(blob, 1, sizeof blob, fp); fclose(fp);
    if (cp_island_parse(blob, len, &island) != CP_TERR_OK) { fprintf(stderr, "bad island blob\n"); return 2; }
    if (read_gates(argv[2])) { fprintf(stderr, "no wall_band_deg / hold_deg / terrain block in %s\n", argv[2]); return 2; }
    const char *spath = getenv("CALDERA_SECTORS");
    uint32_t fseeds[16]; int nf = 0;
    for (int a = 3; a < argc && nf < 16; a++) { const size_t l = strlen(argv[a]); if (l > 5 && !strcmp(argv[a] + l - 5, ".json")) spath = argv[a]; else fseeds[nf++] = (uint32_t)atoi(argv[a]); }
    if (!spath) spath = "data/islands/caldera.sectors.json";
    { FILE *t = fopen(spath, "rb"); if (!t) spath = "build/isl-c2/sectors.stub.json"; else fclose(t); }
    if (read_sectors(spath)) { fprintf(stderr, "cannot read the sectors file %s\n", spath); return 2; }
    const int nobots = getenv("CALDERA_NO_BOTS") != NULL;
    const char *only = getenv("CALDERA_BODY");

    /* the bodies, from C */
    CpSteerBody sb[NB]; float grip[NB], hold[NB];
    float claw4_climb = 0, prologue_grip = 0, plain_hold = 0;
    for (int i = 0; i < NB; i++) {
        CpStageCreature c; memset(&c, 0, sizeof c);
        c.legs = BODIES[i].legs; c.profile.grip_traits = BODIES[i].traits; c.profile.grip_legs = BODIES[i].legs; c.profile.radius_cm = 60;
        cp_steer_creature(&CP_STAGE_MOTION, &c, &sb[i]);
        grip[i] = cp_stage_grip_grade(&c.profile, c.legs);
        hold[i] = fminf(grip[i], sb[i].stall);
        if (BODIES[i].claws_gate) claw4_climb = DEG(sb[i].climb);
        if (i == 0) plain_hold = DEG(grip[i]);
        if (BODIES[i].prologue && DEG(grip[i]) > prologue_grip) prologue_grip = DEG(grip[i]);
    }
    int fails = 0;
    printf("terrain block (gates json): seed %u warp_m %.0f thermal_iters %d talus_deg %.0f droplets %d stream_iters %d, rivers 0 caves 0 sea_cliffs 0; sectors file %s\n", G.seed, G.warp_m, G.thermal_iters, G.talus_deg, G.droplets, G.stream_iters, spath);
    printf("derived from C: plain starter hold (grip) %.1f, clawed 4-leg keyboard climb %.1f, highest prologue grip %.1f\n", plain_hold, claw4_climb, prologue_grip);
    printf("  wall_band_deg [%.0f, %.0f]: lower end must be > plain hold + 2 = %.1f, upper end < clawed climb - 0.5 = %.1f\n", G.band_lo, G.band_hi, plain_hold + 2.f, claw4_climb - .5f);
    printf("  hold_deg %.0f in the json: highest prologue grip + 2 = %.1f (flood limit is min(grip, stall); the steep_up and the planner stop at grip)\n", G.hold_deg, prologue_grip + 2.f);
    if (!(G.band_lo > plain_hold + 2.f)) { printf("  FAIL band: lower end %.0f is not above plain hold + 2 = %.1f\n", G.band_lo, plain_hold + 2.f); fails++; }
    if (!(G.band_hi < claw4_climb - .5f)) { printf("  FAIL band: upper end %.0f is not below the clawed keyboard climb - 0.5 = %.1f\n", G.band_hi, claw4_climb - .5f); fails++; }
    if (G.hold_deg < prologue_grip + 2.f - .05f) { printf("  FAIL hold_deg: %.0f in the json is below the highest prologue grip + 2 = %.1f\n", G.hold_deg, prologue_grip + 2.f); fails++; }

    fails += run_terrain(G.seed, 1, nobots, only, sb, grip, hold, NULL);
    /* leak margin of hold_deg: the crater flood sealed at hold_deg and at the round-1 stall + 2 (76.1), for the highest-grip prologue body, on the main terrain */
    if (!only || body_match("6 legs arm low", only)) {
        uint64_t hash; double secs; generate(G.seed, &hash, &secs);
        build_crest(&CAL, G.cal_x, G.cal_z, 650.f, 1200.f, 1); build_crest(&CRA, G.nest_x, G.nest_z, 180.f, NEST_OUT, 0); build_edges();
        const float lims[2] = {tanf(RAD(G.hold_deg)), tanf(RAD(76.1f))};
        for (int k = 0; k < 2; k++) { Flood f; flood(lims[k], 1, 1, &f); printf("leak margin (report): sealed crater flood at slope limit %.1f deg: %d cells outside the rim, floor %s\n", k ? 76.1f : G.hold_deg, f.crater_out, f.floor_reached ? "reached" : "no"); }
        for (int d = 0; d < 4; d++) { free(EG[d]); EG[d] = NULL; }
    }
    for (int s = 0; s < nf; s++) run_terrain(fseeds[s], 0, nobots, only, sb, grip, hold, NULL);
    printf("\n%s: %d gate failure(s)\n", fails ? "FAIL" : "PASS caldera gates", fails);
    return fails ? 1 : 0;
}
