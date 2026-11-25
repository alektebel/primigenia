/* Every river ends (A125, island-realism F/L gates). Read-only test: it generates the shipped Star massif (the blob compiled into
 * libcpore) and follows every river of the river map downstream.
 *   test_rivers                run the analyser on synthetic maps: one good river and the negative cases (blocked, loop, pit, ...)
 *                              must be told apart. Always gating (make river-test, part of make test).
 *   test_rivers --island [N]   the real island, seeds 1, 7, 42 at n = N (default 1536, the size the game ships). Gating only if it passes
 *                              (make river-island; see docs/evidence/rivers/README for the failure list). --seeds a,b,c overrides the seeds.
 *   --dump DIR                 with --island: write per-seed height/river/level rasters (PGM/PPM) for the evidence pictures.
 *
 * How rivers exist (docs/evidence/rivers/README): the frozen island has no authored river (every channel feature has river 0). The
 * rivers are computed: flow_accum -> carve_rivers -> river_water in core/src/terrain.c. CpTerrain.river holds class + D8 receiver per
 * cell; the water level (ws->scratch) is bed + 0.35 / 0.6 / 1.2 m. The player sees godot/game/island/rivers.gd ribbons built from that
 * map (chains of river cells, follow the receiver, drop chains < 3 cells), and the sim sees water where level - height > 0.5 m or height <= 0.
 *
 * The rule checked, per river cell, following its receiver bits:
 *   the next cell is a river cell (continue), or the river ends in: the sea (height <= 0), a mouth (0 < height <= MOUTH_H, within
 *   MOUTH_NEAR cells of the sea), or a lake (standing water, level - height > 0.5 m, a connected body of >= LAKE_MIN_CELLS cells).
 *   Anything else is a failure: OFFMAP (flows off the map), LOOP (cycle), UPHILL (bed or water rises more than the tolerance),
 *   BLOCKED (ends against higher ground), PIT (ends in a dry local minimum), GAP (ends on dry land that goes on downhill),
 *   NOWATER (river cell whose water level is not bed + the class depth).
 * Drawn water: the ribbon chains of rivers.gd are rebuilt here; every river cell must be drawn except stubs of < 3 cells that join a drawn
 * channel, and every drawn chain must end at the sea, a lake or on another drawn chain. */
#include "cpore/island.h"
#include "cpore/climate.h"
#include <assert.h>
#include <inttypes.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---- tolerances, each with its reason ---- */
/* Bed uphill step. The routing level (flow_accum) is height + jitter (<= 4% of a cell, 1.2 m at n 1536... see terrain.c route_jitter) so
 * D8 can step to a neighbour whose bed is up to that jitter higher on flat floors; the trail-ford pass raises beds under corridors. */
#define UP_TOL_FRAC 0.04f            /* of a cell: route_jitter's own amplitude, the most the router can mistake */
#define MOUTH_H 0.5f                 /* terrain.c river_water: a cell at or under 0.5 m is not river; this is the coast */
#define MOUTH_NEAR 6                 /* cells (14 m at n 1536) between a mouth cell and open sea: the flat beach apron under 0.5 m */
#define LAKE_MIN_CELLS 9             /* a puddle of a few cells is a pit with water in it, not a lake */
#define POND_DEPTH 0.5f             /* world.h / stage_world.c: standing water deeper than this */

typedef struct { int n; float cell; const float *h, *level, *flow; const uint8_t *river; } RMap;

enum { R_OFFMAP, R_LOOP, R_UPHILL, R_BLOCKED, R_PIT, R_GAP, R_NOWATER, R_UNDRAWN, R_CHAIN_END, R_KINDS };
static const char *const R_NAME[R_KINDS] = { "OFFMAP", "LOOP", "UPHILL", "BLOCKED", "PIT", "GAP", "NOWATER", "UNDRAWN", "CHAIN_END" };
enum { E_SEA, E_MOUTH, E_LAKE, E_RIVER, E_KINDS };

typedef struct {
    long cells, sources, ends[E_KINDS];
    long fail[R_KINDS], first[R_KINDS];  /* first failing cell of each kind, -1 none */
    float max_up_bed, max_up_level;
    long longest, drawn_chains, drawn_cells, stub_cells, stub_chains;
    long streams_dry;                    /* stream class cells (drawn, but under the 0.5 m pond depth: dry for the sim) */
} RRep;

#define DIRX(d) (((const int[8]){ 1, 1, 0, -1, -1, -1, 0, 1 })[d])
#define DIRY(d) (((const int[8]){ 0, 1, 1, 1, 0, -1, -1, -1 })[d])
static const float WD[4] = { 0.f, 0.35f, 0.6f, 1.2f };

static int cls(const RMap *m, long k) { return m->river[k] & 3; }
/* Receiver cell of river cell k, -1 = no receiver bits, -2 = off the map. */
static long recv_of(const RMap *m, long k)
{
    int d = (m->river[k] >> 2) - 1, x, y;
    if (d < 0 || d > 7) return -1;
    x = (int)(k % m->n) + DIRX(d); y = (int)(k / m->n) + DIRY(d);
    if (x < 0 || y < 0 || x >= m->n || y >= m->n) return -2;
    return (long)y * m->n + x;
}
static FILE *g_flog;     /* --dump: every failing cell, one line "KIND cell" */
static void note(RRep *r, int kind, long k)
{
    if (!r->fail[kind]) r->first[kind] = k;
    r->fail[kind]++;
    if (g_flog) fprintf(g_flog, "%s %ld\n", R_NAME[kind], k);
}

/* Lake test: the cell is standing water and its connected standing water (8-neighbours) is at least LAKE_MIN_CELLS big.
 * `mark` is scratch (n*n ints, zeroed by the caller; stamp per call). */
static int ponded(const RMap *m, long k) { return m->h[k] > 0.f && m->level[k] - m->h[k] > POND_DEPTH && cls(m, k) == 0; }
static int lake_big(const RMap *m, long k, int *mark, int stamp, long *queue)
{
    long qn = 0, qh = 0;
    if (!ponded(m, k)) return 0;
    queue[qn++] = k; mark[k] = stamp;
    while (qh < qn && qn < LAKE_MIN_CELLS) {
        long c = queue[qh++]; int x = (int)(c % m->n), y = (int)(c / m->n);
        for (int d = 0; d < 8; d++) {
            int xx = x + DIRX(d), yy = y + DIRY(d); long j;
            if (xx < 0 || yy < 0 || xx >= m->n || yy >= m->n) continue;
            j = (long)yy * m->n + xx;
            if (mark[j] == stamp || !ponded(m, j)) continue;
            mark[j] = stamp; queue[qn++] = j;
        }
    }
    return qn >= LAKE_MIN_CELLS;
}
static int near_sea(const RMap *m, long k)
{
    int x = (int)(k % m->n), y = (int)(k / m->n);
    for (int dy = -MOUTH_NEAR; dy <= MOUTH_NEAR; dy++) for (int dx = -MOUTH_NEAR; dx <= MOUTH_NEAR; dx++) {
        int xx = x + dx, yy = y + dy;
        if (xx >= 0 && yy >= 0 && xx < m->n && yy < m->n && m->h[(long)yy * m->n + xx] <= 0.f) return 1;
    }
    return 0;
}
static int local_min(const RMap *m, long k)
{
    int x = (int)(k % m->n), y = (int)(k / m->n);
    for (int d = 0; d < 8; d++) {
        int xx = x + DIRX(d), yy = y + DIRY(d);
        if (xx < 0 || yy < 0 || xx >= m->n || yy >= m->n) return 0;     /* the map edge is not a basin */
        if (m->h[(long)yy * m->n + xx] < m->h[k]) return 0;
    }
    return 1;
}

static const float *g_flow;
static int cmp_flow(const void *a, const void *b)
{
    long x = *(const long *)a, y = *(const long *)b;
    if (g_flow[x] != g_flow[y]) return g_flow[x] > g_flow[y] ? -1 : 1;      /* descending drainage, as rivers.gd */
    return x < y ? -1 : x > y;
}

static void analyse(const RMap *m, RRep *r)
{
    long nn = (long)m->n * m->n;
    float up_tol = UP_TOL_FRAC * m->cell;
    uint8_t *state = calloc((size_t)nn, 1), *has_up = calloc((size_t)nn, 1), *drawn = calloc((size_t)nn, 1), *seen = calloc((size_t)nn, 1);
    int *mark = calloc((size_t)nn, sizeof(int)); long *queue = malloc(sizeof(long) * (size_t)(LAKE_MIN_CELLS + 16)), *src = malloc(sizeof(long) * (size_t)nn), *chain = malloc(sizeof(long) * (size_t)nn);
    long ns = 0; int stamp = 0;
    assert(state && has_up && drawn && seen && mark && queue && src && chain);

    memset(r, 0, sizeof *r);
    for (int i = 0; i < R_KINDS; i++) r->first[i] = -1;
    /* per cell: water level, step to the receiver, how it ends */
    for (long k = 0; k < nn; k++) {
        long nx; int c = cls(m, k);
        if (!c) continue;
        r->cells++;
        if (c == 1) r->streams_dry++;
        if (fabsf(m->level[k] - m->h[k] - WD[c]) > 2e-3f) note(r, R_NOWATER, k);
        nx = recv_of(m, k);
        if (nx == -2) { note(r, R_OFFMAP, k); continue; }
        if (nx == -1) { note(r, R_GAP, k); continue; }          /* river cell with no receiver at all */
        if (cls(m, nx)) {
            float up = m->h[nx] - m->h[k], upl = m->level[nx] - m->level[k];
            has_up[nx] = 1;
            if (up > r->max_up_bed) r->max_up_bed = up;
            if (upl > r->max_up_level) r->max_up_level = upl;
            if (up > up_tol) note(r, R_UPHILL, k);
            continue;
        }
        /* the river ends here: where? */
        if (m->h[nx] <= 0.f) r->ends[E_SEA]++;
        else if (m->h[nx] <= MOUTH_H && near_sea(m, nx)) r->ends[E_MOUTH]++;
        else if (lake_big(m, nx, mark, ++stamp, queue)) r->ends[E_LAKE]++;
        else if (m->h[nx] > m->h[k] + up_tol) note(r, R_BLOCKED, k);
        else if (local_min(m, nx) || ponded(m, nx)) note(r, R_PIT, k);
        else note(r, R_GAP, k);
    }
    /* cycles: walk from every river cell along the receivers; state 1 = on this walk, 2 = known to end */
    for (long s = 0; s < nn; s++) {
        long k = s;
        if (!cls(m, s) || state[s]) continue;
        while (k >= 0 && cls(m, k) && state[k] == 0) { state[k] = 1; k = recv_of(m, k); }
        if (k >= 0 && cls(m, k) && state[k] == 1) note(r, R_LOOP, k);
        for (long q = s; q >= 0 && cls(m, q) && state[q] == 1; q = recv_of(m, q)) state[q] = 2;
    }
    /* drawn chains (godot/game/island/rivers.gd chains()): sources = river cells nothing flows into, by descending drainage; a chain
     * follows the receivers until the first cell an earlier chain used; chains of < 3 cells are not drawn. */
    g_flow = m->flow;
    for (long k = 0; k < nn; k++) if (cls(m, k) && !has_up[k]) src[ns++] = k;
    r->sources = ns;
    qsort(src, (size_t)ns, sizeof(long), cmp_flow);
    for (long si = 0; si < ns; si++) {
        long k = src[si], len = 0;
        while (k >= 0 && cls(m, k)) { chain[len++] = k; if (seen[k]) break; seen[k] = 1; k = recv_of(m, k); if (len > nn) break; }
        if (len > r->longest) r->longest = len;
        if (len >= 3) {
            long last = chain[len - 1], nx = recv_of(m, last);
            r->drawn_chains++;
            for (long q = 0; q < len; q++) { if (!drawn[chain[q]]) r->drawn_cells++; drawn[chain[q]] = 1; }
            /* where the ribbon stops: on an earlier chain's cell (the last cell was already seen), or at the river's end */
            if (!(nx >= 0 && cls(m, nx))) { /* a real end: already classified above */ }
        } else { r->stub_chains++; r->stub_cells += len; }
    }
    /* stub cells that are not drawn at all: a stub of 1-2 cells ending on a drawn channel is visibly joined only if its last cell
     * touches the channel, which it does by construction (next cell is a drawn river cell). Anything else is a hole. */
    for (long k = 0; k < nn; k++) if (cls(m, k) && !drawn[k]) {
        long nx = recv_of(m, k);
        int ok = nx >= 0 && cls(m, nx) && drawn[nx];
        if (!ok) { long q = k; int hops = 0; while (q >= 0 && cls(m, q) && !drawn[q] && hops++ < 2) q = recv_of(m, q);
                   ok = q >= 0 && cls(m, q) && drawn[q]; }
        if (!ok) note(r, R_UNDRAWN, k);
    }
    /* each drawn chain must end at a sea/lake/mouth/other drawn chain: the ribbon stops at its last river cell; its receiver
     * is either drawn river or one of the allowed ends (already checked per cell). A chain whose last cell's receiver is a river cell
     * that is not drawn is a visible hole. */
    for (long k = 0; k < nn; k++) if (drawn[k]) {
        long nx = recv_of(m, k);
        if (nx >= 0 && cls(m, nx) && !drawn[nx]) note(r, R_CHAIN_END, k);
    }
    for (long k = 0; k < nn; k++) if (cls(m, k) && recv_of(m, k) >= 0 && cls(m, recv_of(m, k))) r->ends[E_RIVER]++;
    free(state); free(has_up); free(drawn); free(seen); free(mark); free(queue); free(src); free(chain);
}

static int failures(const RRep *r) { int f = 0; for (int i = 0; i < R_KINDS; i++) f += r->fail[i] != 0; return f; }
static void print_rep(const char *tag, const RRep *r, float cell, int n)
{
    float half = cell * n * .5f;
    printf("%s: river cells %ld, sources %ld, ends: sea %ld mouth %ld lake %ld, joins %ld, streams(dry for sim) %ld, drawn chains %ld (%ld cells), stubs %ld (%ld cells), longest chain %ld\n",
           tag, r->cells, r->sources, r->ends[E_SEA], r->ends[E_MOUTH], r->ends[E_LAKE], r->ends[E_RIVER], r->streams_dry,
           r->drawn_chains, r->drawn_cells, r->stub_chains, r->stub_cells, r->longest);
    printf("%s: max uphill bed step %.4f m (tolerance %.4f), max uphill water step %.4f m\n", tag, r->max_up_bed, UP_TOL_FRAC * cell, r->max_up_level);
    for (int i = 0; i < R_KINDS; i++) if (r->fail[i]) {
        long k = r->first[i];
        printf("%s: FAIL %s x%ld, first at cell %ld = (%.1f, %.1f) m\n", tag, R_NAME[i], r->fail[i], k, ((float)(k % n) + .5f) * cell - half, ((float)(k / n) + .5f) * cell - half);
    }
    if (!failures(r)) printf("%s: every river ends\n", tag);
}

/* ---- synthetic maps: a 24 x 24 map, cell 10 m, ground falling to the east into a sea at x >= 20 ---- */
#define SN 24
typedef struct { float h[SN * SN], lv[SN * SN], fl[SN * SN]; uint8_t rv[SN * SN]; } Syn;
static void syn_base(Syn *s)
{
    memset(s, 0, sizeof *s);
    for (int y = 0; y < SN; y++) for (int x = 0; x < SN; x++) {
        int k = y * SN + x;
        s->h[k] = x >= 20 ? -2.f : 30.f - 1.4f * (float)x;       /* 30 m at the west, 2.2 m at x 19, sea beyond */
        s->lv[k] = s->h[k];
    }
}
static void syn_river(Syn *s, int y, int x0, int x1, int c)   /* flows east along row y, cells x0..x1 */
{
    for (int x = x0; x <= x1; x++) {
        int k = y * SN + x;
        s->rv[k] = (uint8_t)(c | (1 << 2));                  /* direction 0 (east) + 1 */
        s->lv[k] = s->h[k] + WD[c];
        s->fl[k] = 1.f / (float)(1 + x1 - x);
    }
}
static void syn_run(Syn *s, RRep *r) { RMap m = { SN, 10.f, s->h, s->lv, s->fl, s->rv }; analyse(&m, r); }
static void expect(const char *what, const RRep *r, int kind)
{
    int ok = kind < 0 ? failures(r) == 0 : r->fail[kind] > 0;
    printf("synthetic %-34s %s%s%s\n", what, ok ? "ok" : "WRONG", kind >= 0 ? ", flagged " : ", clean", kind >= 0 ? R_NAME[kind] : "");
    if (!ok) { print_rep(what, r, 10.f, SN); exit(1); }
}
static int synthetic(void)
{
    Syn s; RRep r;
    syn_base(&s); syn_river(&s, 12, 2, 19, 2); syn_run(&s, &r);
    expect("river to the sea", &r, -1);
    assert(r.ends[E_SEA] + r.ends[E_MOUTH] == 1 && r.drawn_chains == 1);
    /* a tributary joins: two rivers, one trunk */
    syn_base(&s); syn_river(&s, 12, 2, 19, 2);
    for (int y = 16; y >= 13; y--) { int k = y * SN + 4; s.rv[k] = 1 | (7 << 2); s.h[k] = s.h[12 * SN + 4] + (float)(y - 12) * .5f; s.lv[k] = s.h[k] + .35f; s.fl[k] = .01f; }
    syn_run(&s, &r);
    expect("tributary joins a river", &r, -1);
    /* lake end: a 4 x 4 pond (level 1.2 m above the bed) at x 8..11 */
    syn_base(&s); syn_river(&s, 12, 2, 6, 2);
    for (int y = 10; y < 14; y++) for (int x = 7; x < 11; x++) { s.h[y * SN + x] = 15.f; s.lv[y * SN + x] = 16.2f; }
    syn_run(&s, &r);
    expect("river into a lake", &r, -1);
    assert(r.ends[E_LAKE] == 1);
    /* negatives */
    syn_base(&s); syn_river(&s, 12, 2, 7, 2);
    for (int y = 9; y < 16; y++) s.h[y * SN + 8] = 30.f, s.lv[y * SN + 8] = 30.f;           /* a wall across the way: dam */
    syn_run(&s, &r); expect("blocked river (dam)", &r, R_BLOCKED);
    syn_base(&s); syn_river(&s, 12, 2, 19, 2); s.h[12 * SN + 9] += 3.f; s.lv[12 * SN + 9] += 3.f;
    syn_run(&s, &r); expect("uphill step inside a river", &r, R_UPHILL);
    syn_base(&s); syn_river(&s, 12, 2, 6, 2);                                                  /* a loop: a 2x2 ring of cells */
    s.rv[10 * SN + 10] = 2 | (1 << 2); s.rv[10 * SN + 11] = 2 | (3 << 2); s.rv[11 * SN + 11] = 2 | (5 << 2); s.rv[11 * SN + 10] = 2 | (7 << 2);
    for (int y = 10; y < 12; y++) for (int x = 10; x < 12; x++) { s.h[y * SN + x] = 12.f; s.lv[y * SN + x] = 12.6f; s.fl[y * SN + x] = .5f; }
    syn_run(&s, &r); expect("loop (cycle of receivers)", &r, R_LOOP);
    syn_base(&s); syn_river(&s, 12, 2, 7, 2);                                                  /* a dry pit one cell past the end */
    s.h[12 * SN + 8] = s.h[12 * SN + 7] - .5f; s.lv[12 * SN + 8] = s.h[12 * SN + 8];
    for (int d = 0; d < 8; d++) { int xx = 8 + DIRX(d), yy = 12 + DIRY(d); if (xx != 7 || yy != 12) s.h[yy * SN + xx] = s.h[12 * SN + 8] + 1.f, s.lv[yy * SN + xx] = s.h[yy * SN + xx]; }
    syn_run(&s, &r); expect("pit (river ends in a dry basin)", &r, R_PIT);
    syn_base(&s); syn_river(&s, 12, 2, 7, 2);                                                  /* ends on open dry downhill ground */
    syn_run(&s, &r); expect("gap (river stops on dry slope)", &r, R_GAP);
    syn_base(&s); syn_river(&s, 12, 2, 7, 2); s.rv[12 * SN + 7] = 2 | (5 << 2);                /* flows north to row 0 and off the map */
    for (int y = 11; y >= 0; y--) { s.rv[y * SN + 7] = 2 | (7 << 2); s.h[y * SN + 7] = s.h[12 * SN + 7] - .1f * (float)(12 - y); s.lv[y * SN + 7] = s.h[y * SN + 7] + .6f; }
    syn_run(&s, &r); expect("off the map", &r, R_OFFMAP);
    syn_base(&s); syn_river(&s, 12, 2, 6, 2);                                                  /* a puddle of 4 cells is not a lake */
    for (int y = 12; y < 14; y++) for (int x = 7; x < 9; x++) { s.h[y * SN + x] = 20.f; s.lv[y * SN + x] = 21.f; }
    syn_run(&s, &r); expect("river into a 4-cell puddle", &r, R_PIT);
    syn_base(&s); syn_river(&s, 12, 2, 19, 2); s.lv[12 * SN + 10] -= 0.3f;                    /* water level that is not bed + depth */
    syn_run(&s, &r); expect("water level off its class", &r, R_NOWATER);
    syn_base(&s); syn_river(&s, 12, 2, 19, 2); syn_river(&s, 12, 6, 7, 2); s.rv[12 * SN + 6] = 0; s.rv[12 * SN + 7] = 0; s.lv[12 * SN + 6] = s.h[12 * SN + 6]; s.lv[12 * SN + 7] = s.h[12 * SN + 7];   /* hole in the middle */
    syn_run(&s, &r); expect("gap in the middle of a river", &r, R_GAP);
    return 0;
}

/* ---- the island ---- */
typedef struct { CpTerrain t; CpTerrainWorkspace w; float *mem, *work; uint8_t *riv, *clim, *bio, *veg; } Fx;
static Fx make(int n)
{
    Fx f; size_t nn = (size_t)n * (size_t)n;
    memset(&f, 0, sizeof f);
    f.mem = calloc(nn * 8, sizeof(float)); assert(f.mem);
    f.t.height = f.mem; f.t.flow = f.mem + nn; f.t.sediment = f.mem + 2 * nn;
    f.w.scratch = f.mem + 3 * nn;
    f.w.recv = (int32_t *)(f.mem + 4 * nn); f.w.ups = (int32_t *)(f.mem + 5 * nn); f.w.queue = (int32_t *)(f.mem + 6 * nn);
    f.t.material = (uint8_t *)(f.mem + 7 * nn);
    f.riv = calloc(nn, 1); assert(f.riv); f.t.river = f.riv;
    f.clim = calloc((size_t)CP_TERRAIN_CLIMATE_N * CP_TERRAIN_CLIMATE_N * 4, 1);
    f.bio = calloc(nn, 1); f.veg = calloc(nn * 4, 1);
    f.work = calloc(cp_terrain_climate_work_floats(), sizeof(float));
    assert(f.clim && f.bio && f.veg && f.work);
    f.t.climate = f.clim; f.t.biome = f.bio; f.t.veg = f.veg; f.w.climate_work = f.work;
    return f;
}
static void drop(Fx *f) { free(f->mem); free(f->riv); free(f->clim); free(f->bio); free(f->veg); free(f->work); }

static void dump(const char *dir, int seed, const RMap *m, const RRep *r)
{
    char path[512]; FILE *o; int n = m->n; long nn = (long)n * n;
    snprintf(path, sizeof path, "%s/rivers-seed%d.raw", dir, seed);
    o = fopen(path, "wb"); assert(o);
    fwrite(m->h, 4, (size_t)nn, o); fwrite(m->level, 4, (size_t)nn, o); fwrite(m->river, 1, (size_t)nn, o);
    fclose(o);
    snprintf(path, sizeof path, "%s/rivers-seed%d-fail.txt", dir, seed);
    o = fopen(path, "w"); assert(o);
    fprintf(o, "n %d cell %.6f\n", n, m->cell);
    for (int i = 0; i < R_KINDS; i++) fprintf(o, "%s %ld %ld\n", R_NAME[i], r->fail[i], r->first[i]);
    fclose(o);
}

static int island(int n, const int *seeds, int ns, const char *dumpdir)
{
    int bad = 0;
    size_t len = 0; const uint8_t *blob = cp_island_star_massif(&len);
    static CpIslandDesc D;
    assert(blob && cp_island_parse(blob, len, &D) == CP_TERR_OK);
    for (int s = 0; s < ns; s++) {
        Fx f = make(n); CpTerrainParams p; RRep r; char tag[48];
        cp_terrain_params_default(&p); p.seed = (uint32_t)seeds[s]; p.n = n;
        assert(cp_terrain_generate_desc(&p, &D, &f.t, &f.w, NULL, NULL) == CP_TERR_OK);
        {   RMap m = { n, p.size_m / (float)n, f.t.height, f.w.scratch, f.t.flow, f.t.river };
            if (dumpdir) { char fp[512]; snprintf(fp, sizeof fp, "%s/rivers-seed%d-cells.txt", dumpdir, seeds[s]); g_flog = fopen(fp, "w"); assert(g_flog); }
            analyse(&m, &r);
            if (g_flog) { fclose(g_flog); g_flog = NULL; }
            snprintf(tag, sizeof tag, "island-star seed %d n=%d", seeds[s], n);
            print_rep(tag, &r, m.cell, n);
            assert(r.cells > 0);
            if (dumpdir) dump(dumpdir, seeds[s], &m, &r);
        }
        bad |= failures(&r) != 0;
        drop(&f);
    }
    return bad;
}

int main(int argc, char **argv)
{
    int run_island = 0, n = 1536, seeds[8] = { 1, 7, 42 }, ns = 3; const char *dumpdir = NULL;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--island")) { run_island = 1; if (i + 1 < argc && argv[i + 1][0] != '-') n = atoi(argv[++i]); }
        else if (!strcmp(argv[i], "--dump") && i + 1 < argc) dumpdir = argv[++i];
        else if (!strcmp(argv[i], "--seeds") && i + 1 < argc) {
            char *s = argv[++i]; ns = 0;
            for (char *t = strtok(s, ","); t && ns < 8; t = strtok(NULL, ",")) seeds[ns++] = atoi(t);
        } else { fprintf(stderr, "usage: test_rivers [--island [N]] [--seeds a,b,c] [--dump DIR]\n"); return 2; }
    }
    if (!run_island) { synthetic(); printf("rivers: analyser tells the good river from the %d bad ones\n", 9); return 0; }
    return island(n, seeds, ns, dumpdir);
}
