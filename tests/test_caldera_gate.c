/* ISL-C step 9 (docs/briefs/isl-c.md): the caldera's two doors, checked on the real terrain and the real stage world.
 *   usage: caldera_gate_test caldera.isl caldera.gates.json [seed ...]      (default seeds 1 7 42; n 1024, the game's pipeline)
 * For each body (every row of the brief's grip table plus every grip the prologue can reach, caldera.gates.json) and each seed:
 *   - a flood from the nest over the sim grid (3.125 m cells, 8 neighbours). An edge is open when the steepest gradient sampled along it
 *     every 0.5 m (the sim's own 0.25 m stencil, as test_first_loop_valley.gd edge_ok) is at most min(grip, stall) of that body, from
 *     cp_steer_creature: the most it can still walk up. The `climb` grade (what it plans and walks at) is reported next to it.
 *     Run twice: with the gap sealed (a wall across the pass corridor) and open.
 *   - a straight sprint bot every 5 degrees, 60 s, in the real world (CP_STAGE_HEADING, sprint on): from the nest outward for the crater,
 *     from the caldera floor's foot outward for the caldera wall. It reports the highest ground it reaches.
 * Gates (exit code 1 on failure):
 *   crater   sealed gap: no body reachable in the prologue reaches a cell outside the crater (r > CRATER_OUT); open gap: the plain starter reaches the caldera floor;
 *   caldera  the plain starter and the 2-leg plain body never reach the upland (ground >= UPLAND_H); the falls slot is reported, not gated;
 *   claws    the clawed 4-leg light body crosses onto the upland by each of the three lines and by no other sector.
 * Everything else goes in the escape table (not gated). Derived numbers (line_max_deg, crater_hold_deg) come from C, never typed.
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
#define CRATER_OUT 270.f        /* start: the crest is 207 to 266 m from the nest; the outer flank and the apron beyond are "outside" */
#define UPLAND_H 295.f          /* start: the caldera's upland top is 310 m, its wall foot about 100 m */
#define CAL_X 250.f             /* the caldera's centre (caldera_params.json caldera.centre) */
#define CAL_Z 50.f
#define GAP_X0 190.f            /* the pass corridor the sealed flood closes: x 190 to 300, |z| < 30 (the pass runs east, A242.8) */
#define GAP_X1 300.f
#define GAP_HW 30.f
#define BOT_TICKS 600           /* 60 s at 10 ticks per second */
#define BOT_STEP 5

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
    {"3 legs plain", 0, 3, 0, 0, 0},
    {"4 legs hoof", CP_GRIP_HOOF, 4, 0, 0, 0},
    {"foot_gecko (cling)", CP_GRIP_CLING, 4, 0, 0, 0},
};
#define NB ((int)(sizeof BODIES / sizeof BODIES[0]))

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

/* ---- generation, with the game's parameters for this island (terrain_cache.gd game_params "caldera") ---- */
static CpIslandDesc island;
static float *H;
static int generate(uint32_t seed, uint64_t *hash, double *secs) {
    CpTerrainParams p; CpTerrain t; CpTerrainWorkspace ws;
    cp_terrain_params_default(&p);
    p.n = island.n; p.seed = seed;
    p.stream_iters = 0; p.warp_m = 0; p.rivers = 0; p.caves = 0; p.sea_cliffs = 0;
    cp_island_apply(&island, &p);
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

/* ---- the edge table: the steepest sampled gradient along each of four directions per node (E, S, SE, SW), computed once per seed ---- */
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
    const int dirs[4] = {0, 1, 2, 3};
    for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) for (int d = 0; d < 4; d++) {
        const int ni = i + DX[dirs[d]], nj = j + DZ[dirs[d]];
        EG[d][(size_t)j * n + i] = (ni < 0 || nj < 0 || ni >= n || nj >= n) ? 99.f : edge_grade(node_x(i), node_x(j), node_x(ni), node_x(nj));
    }
}
/* ---- the flood ---- */
typedef struct {
    uint8_t *seen;
    int count;
    float max_h, max_r_nest;
    int crater_out, upland, floor_reached;
    int line_hits[3];              /* crossings onto the upland by line sector */
    int other_hits;                /* crossings onto the upland elsewhere */
    float other_az, other_x, other_z;                /* where the first other crossing was (degrees from the caldera centre) */
    int falls;                     /* reached the falls slot's outer end */
} Flood;
static float LINE_AZ[3] = {-92.f, -8.f, 96.f};
static float LINE_R[3] = {700.f, 890.f, 780.f};   /* about where each line tops out, from the caldera centre (data/islands/caldera.lines.json) */
static int LINES_N;
static int in_gap(float x, float z) { return x >= GAP_X0 && x <= GAP_X1 && fabsf(z) < GAP_HW; }
/* the falls slot: a 6 m trench from the lake to the window's edge; ISL-E builds what is beyond it, so the gates close it (a wall across x 1150 to 1360) and the table reports it open */
static int in_falls(float x, float z) {
    if (x < 1150.f || x > 1370.f) return 0;
    const float zc = 360.f - (x - 1100.f) * (60.f / 260.f);
    return fabsf(z - zc) < 25.f;
}
static void flood(float limit, int sealed, int seal_falls, Flood *r) {
    const int n = F.n; const size_t nn = (size_t)n * n;
    int *q = malloc(nn * sizeof(int)); uint8_t *seen = calloc(nn, 1);
    int qh = 0, qt = 0; const int start = (int)((0 + F.half) / F.cell) * n + (int)((0 + F.half) / F.cell);
    memset(r, 0, sizeof *r); r->seen = seen;
    q[qt++] = start; seen[start] = 1;
    while (qh < qt) {
        const int k = q[qh++], i = k % n, j = k / n; const float ax = node_x(i), az = node_x(j), ah = gnd(ax, az);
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
            const float bh = gnd(bx, bz);
            if (bh < UPLAND_H) q[qt++] = nk;   /* the upland is terminal, as FL6a's exterior: what is reached on it does not feed back */
            if (hypotf(bx, bz) > CRATER_OUT) r->crater_out++;
            if (hypotf(bx - CAL_X, bz - CAL_Z) < 320 && hypotf(bx, bz) > 330 && bh < 135.f) r->floor_reached = 1;
            if (bh >= UPLAND_H && ah < UPLAND_H) {   /* a crossing onto the upland */
                float az_deg = atan2f(bz - CAL_Z, bx - CAL_X) * 57.29578f; int hit = -1;
                for (int l = 0; l < LINES_N; l++) { float dd = fabsf(fmodf(az_deg - LINE_AZ[l] + 540.f, 360.f) - 180.f); if (dd <= 10.f) hit = l; }
                if (hit >= 0) r->line_hits[hit]++; else { if (!r->other_hits) { r->other_az = az_deg; r->other_x = bx; r->other_z = bz; } r->other_hits++; }
            }
            if (bh >= UPLAND_H) r->upland++;
            if (bx > 1290.f && fabsf(bz - 310.f) < 40.f && bh < 100.f) r->falls = 1;
            if (bh > r->max_h) r->max_h = bh;
            if (hypotf(bx, bz) > r->max_r_nest) r->max_r_nest = hypotf(bx, bz);
        }
    }
    r->count = qt; free(q);
}

/* ---- the sprint bots (real world) ---- */
static CpStageWorld W;
static void bot_body(const Body *b) {
    W.player.legs = b->legs; W.player.profile.grip_traits = b->traits; W.player.profile.grip_legs = b->legs; W.player.profile.radius_cm = 60;
}
static float run_bot(const Body *b, float x0, float z0, float az_rad, float *max_r_nest) {
    CpStageSetup su; cp_stage_setup_default(&su, 5); su.terrain = CP_STAGE_FIELD; su.n = 0; su.nest_x = 0; su.nest_z = 0; su.player.radius_cm = 60;
    memset(&W, 0, sizeof W);
    assert(cp_stage_attach_field(&W, &F) == 0);
    assert(cp_stage_reset(&W, &su) == 0);
    bot_body(b);
    W.player.x = x0; W.player.z = z0;
    CpStageInput in = { .verb = CP_STAGE_HEADING, .hx = (int16_t)lroundf(cosf(az_rad) * 32767.f), .hz = (int16_t)lroundf(sinf(az_rad) * 32767.f), .sprint = 1 };
    float top = cp_stage_ground(&W, x0, z0), rmax = hypotf(x0, z0);
    for (int t = 0; t < BOT_TICKS; t++) {
        cp_stage_step(&W, &in);
        const float h = cp_stage_ground(&W, W.player.x, W.player.z), r = hypotf(W.player.x, W.player.z);
        if (h > top) top = h;
        if (r > rmax) rmax = r;
    }
    *max_r_nest = rmax;
    return top;
}
/* a GO order (the planner walks at the body's `climb` and refuses ground it cannot hold) from the wall foot to a point past the line's crest */
static float run_go(const Body *b, float x0, float z0, float tx, float tz, int *rc_out) {
    CpStageSetup su; cp_stage_setup_default(&su, 5); su.terrain = CP_STAGE_FIELD; su.n = 0; su.nest_x = 0; su.nest_z = 0; su.player.radius_cm = 60;
    memset(&W, 0, sizeof W);
    assert(cp_stage_attach_field(&W, &F) == 0);
    assert(cp_stage_reset(&W, &su) == 0);
    bot_body(b);
    W.player.x = x0; W.player.z = z0;
    char cmd[64]; snprintf(cmd, sizeof cmd, "go %.1f %.1f", tx, tz);
    *rc_out = cp_stage_command(&W, cmd);
    float top = cp_stage_ground(&W, x0, z0);
    for (int t = 0; t < BOT_TICKS * 2; t++) { cp_stage_step(&W, NULL); const float h = cp_stage_ground(&W, W.player.x, W.player.z); if (h > top) top = h; }
    return top;
}
/* the caldera wall's foot on the ray from the centre: the last point of the floor (ground < 135 m, no more than 1 m below the start's) before the wall */
static int wall_foot(float az_rad, float *x, float *z) {
    float r = 60.f, lastx = 0, lastz = 0; int have = 0;
    for (; r < 1000.f; r += 2.f) {
        const float px = CAL_X + cosf(az_rad) * r, pz = CAL_Z + sinf(az_rad) * r, h = gnd(px, pz);
        if (hypotf(px, pz) < CRATER_OUT + 20.f) continue;          /* inside the crater's outer flank */
        if (h < 135.f && grade_at(px, pz) < .6f) { lastx = px; lastz = pz; have = 1; }
        else if (have && h >= 135.f) break;
    }
    *x = lastx; *z = lastz; return have;
}

/* ---- gates.json (two numbers read with sscanf; the rest of the file is for people and the other tools) ---- */
static int read_band(const char *path, float *lo, float *hi) {
    FILE *f = fopen(path, "rb"); if (!f) return -1;
    static char buf[1 << 16]; size_t n = fread(buf, 1, sizeof buf - 1, f); fclose(f); buf[n] = 0;
    const char *p = strstr(buf, "\"wall_band_deg\""); if (!p) return -1;
    p = strchr(p, '['); if (!p) return -1;
    return sscanf(p, "[%f , %f", lo, hi) == 2 ? 0 : -1;
}

int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "usage: caldera_gate_test caldera.isl caldera.gates.json [seed ...]\n"); return 2; }
    static uint8_t blob[1 << 22];
    FILE *fp = fopen(argv[1], "rb"); if (!fp) { fprintf(stderr, "cannot open %s\n", argv[1]); return 2; }
    const size_t len = fread(blob, 1, sizeof blob, fp); fclose(fp);
    if (cp_island_parse(blob, len, &island) != CP_TERR_OK) { fprintf(stderr, "bad island blob\n"); return 2; }
    float band_lo = 0, band_hi = 0; if (read_band(argv[2], &band_lo, &band_hi)) { fprintf(stderr, "no wall_band_deg in %s\n", argv[2]); return 2; }
    uint32_t seeds[16]; int ns = 0; for (int a = 3; a < argc && ns < 16; a++) seeds[ns++] = (uint32_t)atoi(argv[a]);
    if (!ns) { seeds[0] = 1; seeds[1] = 7; seeds[2] = 42; ns = 3; }
    LINES_N = 3;
    const int nobots = getenv("CALDERA_NO_BOTS") != NULL;   /* floods only (fast); the gate run does both */

    /* the bodies, from C */
    CpSteerBody sb[NB]; float grip[NB], hold[NB];
    float claw4_climb = 0, prologue_stall = 0;
    for (int i = 0; i < NB; i++) {
        CpStageCreature c; memset(&c, 0, sizeof c);
        c.legs = BODIES[i].legs; c.profile.grip_traits = BODIES[i].traits; c.profile.grip_legs = BODIES[i].legs; c.profile.radius_cm = 60;
        cp_steer_creature(&CP_STAGE_MOTION, &c, &sb[i]);
        grip[i] = cp_stage_grip_grade(&c.profile, c.legs);
        hold[i] = fminf(grip[i], sb[i].stall);
        if (BODIES[i].claws_gate) claw4_climb = DEG(sb[i].climb);
        if (BODIES[i].prologue && DEG(sb[i].stall) > prologue_stall) prologue_stall = DEG(sb[i].stall);
    }
    const float line_max_deg = fminf(band_hi, claw4_climb - .5f), crater_hold_deg = prologue_stall + 2.f;
    printf("derived from C: line_max_deg %.1f (min(band %.0f..%.0f upper, clawed 4-leg climb %.1f - 0.5)); crater_hold_deg %.1f (highest prologue stall %.1f + 2)\n",
           line_max_deg, band_lo, band_hi, claw4_climb, crater_hold_deg, prologue_stall);

    int fails = 0;
    for (int s = 0; s < ns; s++) {
        uint64_t hash = 0; double secs = 0;
        if (generate(seeds[s], &hash, &secs)) { fprintf(stderr, "generation failed for seed %u\n", seeds[s]); return 2; }
        const clock_t e0 = clock(); build_edges();
        printf("\n== seed %u: n %d, terrain hash %016llx, generation %.1f s, edge table %.1f s\n", seeds[s], F.n, (unsigned long long)hash, secs, (double)(clock() - e0) / CLOCKS_PER_SEC);
        { CpStageWorld *w = &W; CpStageSetup su0; cp_stage_setup_default(&su0, 5); su0.terrain = CP_STAGE_FIELD; su0.n = 0; memset(w, 0, sizeof *w); assert(cp_stage_attach_field(w, &F) == 0); assert(cp_stage_reset(w, &su0) == 0);
          for (int k = 0; k < 8; k++) { const float x = -90.f + 37.f * k, z = 120.f - 29.f * k; assert(fabsf(cp_stage_ground(w, x, z) - gnd(x, z)) < 1e-3f); } }
        printf("%-24s %5s %5s %5s %5s | %-26s | %-34s | bots (az step %d, 60 s sprint)\n", "body", "grip", "climb", "stall", "slide", "crater: sealed / open", "caldera exits (open gap)", BOT_STEP);
        const char *only = getenv("CALDERA_BODY");   /* a substring of a body's name: run only that body (fast iteration) */
        for (int b = 0; b < NB; b++) {
            if (only && !strstr(BODIES[b].name, only)) continue;
            Flood fs, fo, ff;
            flood(hold[b], 1, 1, &fs); flood(hold[b], 0, 1, &fo); flood(hold[b], 0, 0, &ff);
            /* the crater bots: from the nest outward, every 5 degrees but the pass sector (+-10 degrees of east) */
            float cmax = 0; int cbad = 0;
            if (!nobots && (b < 6 || BODIES[b].claws_gate)) for (int a = 0; a < 360; a += BOT_STEP) {
                if (a <= 10 || a >= 350) continue;
                float rm; const float top = run_bot(&BODIES[b], 0, 0, a * PI_F / 180.f, &rm);
                if (top > cmax) cmax = top;
                if (rm > CRATER_OUT) cbad++;
            }
            /* the caldera bots: from the wall foot outward every 5 degrees; the upland count */
            float wmax = 0; int wup = 0, wn = 0; char where[96] = ""; int wl = 0;
            if (!nobots && (BODIES[b].gate_caldera || BODIES[b].claws_gate || b < 6)) for (int a = 0; a < 360; a += BOT_STEP) {
                float x0, z0, rm;
                if (!wall_foot(a * PI_F / 180.f, &x0, &z0)) continue;
                wn++;
                const float top = run_bot(&BODIES[b], x0, z0, a * PI_F / 180.f, &rm);
                if (top > wmax) wmax = top;
                if (top >= UPLAND_H) { wup++; if (wl < 80) wl += snprintf(where + wl, sizeof where - wl, "%d ", a); }
            }
            /* the lines' own azimuths: a 5 degree step misses a 10 m wide route 700 m out, so every body that has bots also runs along each line */
            float lbot[3] = {0, 0, 0}, lgo[3] = {0, 0, 0}; int lrc[3] = {0, 0, 0};
            if (!nobots && (BODIES[b].gate_caldera || BODIES[b].claws_gate || b < 6)) for (int l = 0; l < LINES_N; l++) {
                float x0, z0, rm; const float az = LINE_AZ[l] * PI_F / 180.f;
                if (wall_foot(az, &x0, &z0)) { lbot[l] = run_bot(&BODIES[b], x0, z0, az, &rm); lgo[l] = run_go(&BODIES[b], x0, z0, CAL_X + cosf(az) * (LINE_R[l] + 40.f), CAL_Z + sinf(az) * (LINE_R[l] + 40.f), &lrc[l]); }
            }
            printf("%-24s %5.1f %5.1f %5.1f %5.1f | %s out %5d / %s out %5d   | upland %d (lines %d %d %d, other %d%s%.0f,%.0f) falls %s floor %s | crater bots max %.0f m, %d out; caldera bots %d/%d upland, max %.0f m [%s]; line sprint %.0f %.0f %.0f m, line GO %.0f %.0f %.0f m (rc %d %d %d)\n",
                   BODIES[b].name, DEG(grip[b]), DEG(sb[b].climb), DEG(sb[b].stall), DEG(sb[b].slide),
                   BODIES[b].prologue ? "P" : " ", fs.crater_out, " ", fo.crater_out,
                   fo.upland, fo.line_hits[0], fo.line_hits[1], fo.line_hits[2], fo.other_hits, fo.other_hits ? " first at x,z " : "", fo.other_hits ? fo.other_x : 0.f, fo.other_hits ? fo.other_z : 0.f,
                   ff.falls ? "reached" : "no", fo.floor_reached ? "reached" : "no", cmax, cbad, wup, wn, wmax, where, lbot[0], lbot[1], lbot[2], lgo[0], lgo[1], lgo[2], lrc[0], lrc[1], lrc[2]);
            /* gates */
            if (BODIES[b].prologue && fs.crater_out) { printf("  FAIL crater: %s reaches %d cells outside with the gap sealed (seed %u)\n", BODIES[b].name, fs.crater_out, seeds[s]); fails++; }
            if (BODIES[b].prologue && cbad) { printf("  FAIL crater bots: %s gets out of the crater at %d azimuths outside the pass (seed %u)\n", BODIES[b].name, cbad, seeds[s]); fails++; }
            if (b == 0 && !fo.floor_reached) { printf("  FAIL crater: the plain starter does not reach the caldera floor with the gap open (seed %u)\n", seeds[s]); fails++; }
            if (BODIES[b].gate_caldera && (fo.upland || wup)) { printf("  FAIL caldera: %s reaches the upland (flood %d cells, bots %d) (seed %u)\n", BODIES[b].name, fo.upland, wup, seeds[s]); fails++; }
            if (BODIES[b].claws_gate) {
                for (int l = 0; l < 3; l++) if (!fo.line_hits[l]) { printf("  FAIL claws: %s does not cross onto the upland by line %d (seed %u)\n", BODIES[b].name, l, seeds[s]); fails++; }
                if (fo.other_hits) { printf("  FAIL claws: %s crosses onto the upland elsewhere (%d cells, first at az %.0f, x %.0f z %.0f) (seed %u)\n", BODIES[b].name, fo.other_hits, fo.other_az, fo.other_x, fo.other_z, seeds[s]); fails++; }
            }
            free(fs.seen); free(fo.seen); free(ff.seen);
        }
    }
    printf("\n%s: %d gate failure(s)\n", fails ? "FAIL" : "PASS caldera gates", fails);
    return fails ? 1 : 0;
}
