/* Forest real lab terrain generator (A168).
 *
 * 1 km x 1 km heightfield, 1025 x 1025 samples at 1 m spacing, shaped by particle hydraulic erosion.
 * Method: particle ("droplet") erosion with inertia, sediment capacity, deposition and evaporation, after
 *   - Hans Theobald Beyer, "Implementation of a method for hydraulic erosion" (2015), and Sebastian Lague's write-up of it;
 *   - Nick McDonald, SimpleHydrology (github.com/weigert/SimpleHydrology, MIT) and SoilMachine: the per-cell discharge
 *     ("flow tracking") map that every droplet adds to, used here as the moisture / stream-strength field.
 * Base shape: domain-warped ridged fbm with a meadow clearing and a stream valley carved in before erosion.
 *
 * build:  cc -O2 -o terrain_gen terrain_gen.c -lm
 * run:    terrain_gen <out dir> [seed] [droplets]
 * writes: height.r32 (float32 LE, metres), control.u32 (Terrain3D control map: base<<27 | overlay<<22 | blend<<14),
 *         color.rgba8 (macro tint, A = roughness mod 128), flow.r8 (moisture 0..255), stream.txt (path: x z bed_y half_width),
 *         hill.ppm (preview), meta.txt.
 * Texture ids: 0 grass, 1 forest floor, 2 rock, 3 moss, 4 mud, 5 river pebbles.
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define N 1025
#define HALF 512.0f
static float H[N * N], FLOW[N * N], MOIST[N * N], DIST[N * N];
static uint32_t CTRL[N * N];
static uint8_t COL[N * N * 4];

static uint32_t rng_state = 1;
static uint32_t rnd(void) { rng_state ^= rng_state << 13; rng_state ^= rng_state >> 17; rng_state ^= rng_state << 5; return rng_state; }
static float frand(void) { return (rnd() & 0xFFFFFF) / 16777216.0f; }

static uint32_t hash2(int x, int y, uint32_t seed) {
	uint32_t h = (uint32_t)x * 374761393u + (uint32_t)y * 668265263u + seed * 2246822519u;
	h = (h ^ (h >> 13)) * 1274126177u;
	return h ^ (h >> 16);
}
static float smooth(float t) { return t * t * t * (t * (t * 6 - 15) + 10); }
static float sstep(float a, float b, float x) { float t = (x - a) / (b - a); t = t < 0 ? 0 : t > 1 ? 1 : t; return t * t * (3 - 2 * t); }
static float lerpf(float a, float b, float t) { return a + (b - a) * t; }
static float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }

static uint32_t SEED = 1126;
/* gradient noise, range about -1..1 */
static float gnoise(float x, float y) {
	int xi = (int)floorf(x), yi = (int)floorf(y);
	float xf = x - xi, yf = y - yi, v[4];
	for (int k = 0; k < 4; k++) {
		int dx = k & 1, dy = k >> 1;
		uint32_t h = hash2(xi + dx, yi + dy, SEED);
		float a = (h & 0xFFFF) / 65536.0f * 6.2831853f;
		v[k] = cosf(a) * (xf - dx) + sinf(a) * (yf - dy);
	}
	float u = smooth(xf), w = smooth(yf);
	return lerpf(lerpf(v[0], v[1], u), lerpf(v[2], v[3], u), w) * 1.4f;
}
static float fbm(float x, float y, int oct, float lac, float gain) {
	float a = 1, s = 0, n = 0;
	for (int i = 0; i < oct; i++) { s += a * gnoise(x, y); n += a; x *= lac; y *= lac; a *= gain; x += 17.3f; y += 9.1f; }
	return s / n;
}
static float ridged(float x, float y, int oct) {
	float a = 1, s = 0, n = 0, w = 1;
	for (int i = 0; i < oct; i++) {
		float r = 1.0f - fabsf(gnoise(x, y)); r *= r; r *= w;
		w = clampf(r * 1.6f, 0.0f, 1.0f);
		s += r * a; n += a; x *= 2.07f; y *= 2.07f; a *= 0.5f; x += 31.7f; y += 3.3f;
	}
	return s / n;
}

/* ---- layout: meadow ellipse and stream path (world metres) ---- */
#define MEADOW_CX 20.0f
#define MEADOW_CZ 70.0f
#define MEADOW_RX 190.0f
#define MEADOW_RZ 130.0f
#define PATH_N 9
static const float PX[PATH_N] = { 300, 250, 160, 70, 30, -20, -90, -200, -330 };
static const float PZ[PATH_N] = { -520, -360, -200, -60, 40, 140, 250, 380, 520 };
#define SP 4096
static float SPX[SP], SPZ[SP], SPB[SP], SPB2[SP], SPT[SP];
static int SPN;
static int g_final;   /* 0: bed profile as in round 1 (erosion sees the same terrain), 1: with the cascade drops (after erosion) */
static int g_qi;      /* index of the nearest path sample of the last stream_query */
/* water-look round 2: the pond (~30 x 18 m, 1.5 m deep) on the stream in the meadow, cascade drops, water maps */
#define WATER_DEPTH 0.30f   /* water level above the bed height of the path */
#define POND_A 16.0f
#define POND_B 9.0f
#define POND_DEPTH 1.5f
static int POND_I = -1;
static float POND_CX, POND_CZ, POND_TX, POND_TZ, POND_L;

static float meadow_d(float x, float z) {
	float dx = (x - MEADOW_CX) / MEADOW_RX, dz = (z - MEADOW_CZ) / MEADOW_RZ;
	/* warp the outline so it is not a perfect ellipse */
	float wob = 0.16f * gnoise(x * 0.011f + 5, z * 0.011f - 3) + 0.07f * gnoise(x * 0.03f, z * 0.03f);
	return sqrtf(dx * dx + dz * dz) + wob;
}

static void build_path(void) {
	/* Catmull-Rom through the control points, plus a meander that fades in downstream */
	SPN = 0;
	for (int s = 0; s < PATH_N - 1; s++) {
		int i0 = s > 0 ? s - 1 : 0, i1 = s, i2 = s + 1, i3 = s + 2 < PATH_N ? s + 2 : PATH_N - 1;
		for (int k = 0; k < 400 && SPN < SP; k++) {
			float t = k / 400.0f, t2 = t * t, t3 = t2 * t;
			float x = 0.5f * ((2 * PX[i1]) + (-PX[i0] + PX[i2]) * t + (2 * PX[i0] - 5 * PX[i1] + 4 * PX[i2] - PX[i3]) * t2 + (-PX[i0] + 3 * PX[i1] - 3 * PX[i2] + PX[i3]) * t3);
			float z = 0.5f * ((2 * PZ[i1]) + (-PZ[i0] + PZ[i2]) * t + (2 * PZ[i0] - 5 * PZ[i1] + 4 * PZ[i2] - PZ[i3]) * t2 + (-PZ[i0] + 3 * PZ[i1] - 3 * PZ[i2] + PZ[i3]) * t3);
			SPX[SPN] = x; SPZ[SPN] = z; SPN++;
		}
	}
	/* meander: offset perpendicular to the path */
	static float ox[SP], oz[SP];
	memcpy(ox, SPX, sizeof(ox)); memcpy(oz, SPZ, sizeof(oz));
	float acc = 0;
	for (int i = 0; i < SPN; i++) {
		int a = i > 8 ? i - 8 : 0, b = i + 8 < SPN ? i + 8 : SPN - 1;
		float tx = ox[b] - ox[a], tz = oz[b] - oz[a], l = sqrtf(tx * tx + tz * tz) + 1e-6f;
		tx /= l; tz /= l;
		acc += 1.0f;
		float m = 16.0f * sinf(acc * 0.0105f) + 6.0f * sinf(acc * 0.027f + 1.3f);
		SPX[i] = ox[i] - tz * m; SPZ[i] = oz[i] + tx * m;
		SPT[i] = acc;
	}
}

/* distance to the stream polyline and the bed height at the nearest point */
static float stream_query(float x, float z, float *bed) {
	float best = 1e9f; int bi = 0;
	for (int i = 0; i < SPN; i += 2) {
		float dx = SPX[i] - x, dz = SPZ[i] - z, d = dx * dx + dz * dz;
		if (d < best) { best = d; bi = i; }
	}
	if (bed) *bed = g_final ? SPB2[bi] : SPB[bi];
	g_qi = bi;
	return sqrtf(best);
}

static float height_base(float x, float z) {
	/* domain warp */
	float wx = x + 90.0f * fbm(x * 0.004f + 11, z * 0.004f + 7, 3, 2.0f, 0.5f);
	float wz = z + 90.0f * fbm(x * 0.004f - 5, z * 0.004f + 19, 3, 2.0f, 0.5f);
	float md = meadow_d(x, z);
	float mount = sstep(0.95f, 2.1f, md);                 /* 0 in the clearing, 1 in the hills */
	float far = sstep(1.8f, 4.0f, md);
	float ridge = ridged(wx * 0.0045f, wz * 0.0045f, 5);        /* ~220 m features */
	float rolling = fbm(wx * 0.011f, wz * 0.011f, 5, 2.0f, 0.5f);
	float h = 14.0f + 5.5f * fbm(x * 0.02f, z * 0.02f, 4, 2.0f, 0.5f);          /* gently rolling meadow */
	float hills = 12.0f * (rolling + 0.4f) + 46.0f * ridge;
	h = lerpf(h, 14.0f + hills, mount);
	h += 16.0f * far * (ridge + 0.2f);
	/* a long soft rise towards the north-east and west so the aerial view has a skyline */
	h += 18.0f * sstep(-100, -520, z) * 0 + 26.0f * sstep(-150.0f, -512.0f, z) + 10.0f * sstep(250.0f, 512.0f, fabsf(x));
	return h;
}

/* ---- erosion ---- */
#define INERTIA 0.05f
#define CAPACITY 5.0f
#define MIN_SLOPE 0.01f
#define DEPOSIT 0.25f
#define ERODE 0.07f
#define MAX_STEP 0.12f /* max metres removed per droplet step: keeps gullies from digging runaway pits on 1 m cells */
#define EVAP 0.012f
#define GRAV 4.0f
#define MAX_LIFE 110
#define BRUSH 4
#define MARGIN 12 /* droplets stop at the border and nothing erodes there (it would dig a runaway pit) */
static float brush_w[(2 * BRUSH + 1) * (2 * BRUSH + 1)];
static int brush_dx[(2 * BRUSH + 1) * (2 * BRUSH + 1)], brush_dy[(2 * BRUSH + 1) * (2 * BRUSH + 1)];
static int brush_n;

static void init_brush(void) {
	float sum = 0; brush_n = 0;
	for (int dy = -BRUSH; dy <= BRUSH; dy++)
		for (int dx = -BRUSH; dx <= BRUSH; dx++) {
			float d = sqrtf((float)(dx * dx + dy * dy));
			if (d <= BRUSH) { brush_dx[brush_n] = dx; brush_dy[brush_n] = dy; brush_w[brush_n] = BRUSH - d; sum += BRUSH - d; brush_n++; }
		}
	for (int i = 0; i < brush_n; i++) brush_w[i] /= sum;
}

static void height_grad(float px, float py, float *h, float *gx, float *gy) {
	int x = (int)px, y = (int)py;
	float u = px - x, v = py - y;
	float h00 = H[y * N + x], h10 = H[y * N + x + 1], h01 = H[(y + 1) * N + x], h11 = H[(y + 1) * N + x + 1];
	*gx = (h10 - h00) * (1 - v) + (h11 - h01) * v;
	*gy = (h01 - h00) * (1 - u) + (h11 - h10) * u;
	*h = h00 * (1 - u) * (1 - v) + h10 * u * (1 - v) + h01 * (1 - u) * v + h11 * u * v;
}

static void erode_droplet(void) {
	float px = MARGIN + frand() * (N - 2 * MARGIN - 1), py = MARGIN + frand() * (N - 2 * MARGIN - 1);
	float dx = 0, dy = 0, speed = 1, water = 1, sediment = 0;
	for (int life = 0; life < MAX_LIFE; life++) {
		int ix = (int)px, iy = (int)py;
		float u = px - ix, v = py - iy;
		float h, gx, gy;
		height_grad(px, py, &h, &gx, &gy);
		dx = dx * INERTIA - gx * (1 - INERTIA);
		dy = dy * INERTIA - gy * (1 - INERTIA);
		float len = sqrtf(dx * dx + dy * dy);
		if (len < 1e-5f) { float a = frand() * 6.2831853f; dx = cosf(a); dy = sinf(a); len = 1; }
		dx /= len; dy /= len;
		float npx = px + dx, npy = py + dy;
		if (npx < MARGIN || npx >= N - MARGIN || npy < MARGIN || npy >= N - MARGIN) break;
		float nh, ngx, ngy;
		height_grad(npx, npy, &nh, &ngx, &ngy);
		float dh = nh - h;
		/* SimpleHydrology style discharge: every cell visited accumulates the droplet's water */
		FLOW[iy * N + ix] += water;
		float cap = fmaxf(-dh, MIN_SLOPE) * speed * water * CAPACITY;
		if (sediment > cap || dh > 0) {
			float amt = (dh > 0) ? fminf(dh, sediment) : (sediment - cap) * DEPOSIT;
			sediment -= amt;
			H[iy * N + ix] += amt * (1 - u) * (1 - v);
			H[iy * N + ix + 1] += amt * u * (1 - v);
			H[(iy + 1) * N + ix] += amt * (1 - u) * v;
			H[(iy + 1) * N + ix + 1] += amt * u * v;
		} else {
			float edge = fminf(fminf(px, N - 1 - px), fminf(py, N - 1 - py));
			float fade = sstep(MARGIN, MARGIN + 60.0f, edge); /* drainage to the border would dig a pit: fade erosion out near it */
			float amt = fminf(fminf((cap - sediment) * ERODE, -dh), MAX_STEP) * fade;
			for (int i = 0; i < brush_n; i++) {
				int cx = ix + brush_dx[i], cy = iy + brush_dy[i];
				if (cx < 0 || cy < 0 || cx >= N || cy >= N) continue;
				float w = amt * brush_w[i];
				/* soil does not erode below a hard cap per step, keeps ridges crisp */
				H[cy * N + cx] -= w;
			}
			sediment += amt;
		}
		speed = sqrtf(fmaxf(speed * speed + (-dh) * GRAV, 0.0f));
		water *= (1 - EVAP);
		px = npx; py = npy;
	}
}

static void blur(float *a, int r, int passes) {
	static float t[N * N];
	for (int p = 0; p < passes; p++) {
		for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			float s = 0; int c = 0;
			for (int k = -r; k <= r; k++) { int xx = x + k; if (xx >= 0 && xx < N) { s += a[y * N + xx]; c++; } }
			t[y * N + x] = s / c;
		}
		for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			float s = 0; int c = 0;
			for (int k = -r; k <= r; k++) { int yy = y + k; if (yy >= 0 && yy < N) { s += t[yy * N + x]; c++; } }
			a[y * N + x] = s / c;
		}
	}
}

static float slope_deg(int x, int y) {
	int xa = x > 0 ? x - 1 : x, xb = x < N - 1 ? x + 1 : x, ya = y > 0 ? y - 1 : y, yb = y < N - 1 ? y + 1 : y;
	float gx = (H[y * N + xb] - H[y * N + xa]) / (xb - xa), gy = (H[yb * N + x] - H[ya * N + x]) / (yb - ya);
	return atanf(sqrtf(gx * gx + gy * gy)) * 57.29578f;
}

/* elliptical radius of the pond with an irregular shore: <1 inside */
static float pond_q(float x, float z) {
	if (POND_I < 0) return 9.0f;
	float dx = x - POND_CX, dz = z - POND_CZ;
	float u = dx * POND_TX + dz * POND_TZ, v = -dx * POND_TZ + dz * POND_TX;
	float q = sqrtf((u / POND_A) * (u / POND_A) + (v / POND_B) * (v / POND_B));
	return q * (1.0f + 0.22f * gnoise(x * 0.11f + 70, z * 0.11f) + 0.08f * gnoise(x * 0.31f, z * 0.31f + 9));
}

int main(int argc, char **argv) {
	if (argc < 2) { fprintf(stderr, "usage: %s <out dir> [seed] [droplets]\n", argv[0]); return 1; }
	const char *out = argv[1];
	SEED = argc > 2 ? (uint32_t)atoi(argv[2]) : 1126;
	long drops = argc > 3 ? atol(argv[3]) : 2200000;
	rng_state = SEED * 2654435761u | 1;
	build_path();
	/* bed height along the path: follows the base terrain minus a bank depth, never rises downstream (water must flow),
	   then smoothed. A linear ramp floated 6 m above the meadow in the first version. */
	{
		static float raw[SP], sm[SP];
		float run = 1e9f;
		for (int i = 0; i < SPN; i++) {
			float x = SPX[i], z = SPZ[i];
			float md = meadow_d(x, z);
			float depth = lerpf(1.6f, 5.0f, sstep(0.7f, 2.0f, md));
			float b = height_base(x, z) - depth;
			run = fminf(run - 0.0025f, b);
			raw[i] = run;
		}
		for (int i = 0; i < SPN; i++) {
			float acc = 0; int c = 0;
			for (int k = -40; k <= 40; k++) { int j = i + k; if (j >= 0 && j < SPN) { acc += raw[j]; c++; } }
			sm[i] = acc / c;
		}
		float run2 = 1e9f;
		for (int i = 0; i < SPN; i++) { run2 = fminf(run2 - 0.002f, sm[i]); SPB[i] = run2; }
		/* cascade drops: three 0.45 m steps over ~3 m in the hills (the water look needs foam at drops); applied after erosion only */
		{
			const int dropi[3] = { 900, 1650, 2250 };
			float cum = 0.0f;
			for (int i = 0; i < SPN; i++) {
				for (int k = 0; k < 3; k++) {
					float t = clampf((i - dropi[k]) / 7.0f, 0.0f, 1.0f);
					cum += 0.0f; (void)t;
				}
				float dsum = 0.0f;
				for (int k = 0; k < 3; k++) dsum += 0.45f * sstep(0.0f, 1.0f, clampf((i - dropi[k]) / 7.0f, 0.0f, 1.0f));
				SPB2[i] = SPB[i] - dsum;
			}
			(void)cum;
		}
		/* pond site: the first path sample in the clearing with z >= 95 */
		for (int i = 0; i < SPN && POND_I < 0; i++) if (SPZ[i] >= 95.0f && meadow_d(SPX[i], SPZ[i]) < 0.6f) POND_I = i;
		if (POND_I >= 0) {
			int a = POND_I > 6 ? POND_I - 6 : 0, b = POND_I + 6 < SPN ? POND_I + 6 : SPN - 1;
			float tx = SPX[b] - SPX[a], tz = SPZ[b] - SPZ[a], l = sqrtf(tx * tx + tz * tz) + 1e-6f;
			POND_TX = tx / l; POND_TZ = tz / l;
			POND_CX = SPX[POND_I]; POND_CZ = SPZ[POND_I];
			POND_L = SPB2[POND_I] + WATER_DEPTH;
			fprintf(stderr, "pond at %.1f %.1f level %.3f\n", POND_CX, POND_CZ, POND_L);
		}
	}
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float wx = x - HALF, wz = y - HALF;
		float h = height_base(wx, wz);
		float bed; float d = stream_query(wx, wz, &bed);
		/* stream valley: V profile around the bed, wide in the hills, shallow in the meadow */
		float md = meadow_d(wx, wz);
		float bank = lerpf(0.045f, 0.012f, 1.0f - sstep(0.4f, 1.2f, md)); /* slope of the valley wall */
		float valley = bed + 0.6f + d * d * bank * 0.5f + d * 0.05f;
		float wgt = 1.0f - sstep(14.0f, 85.0f, d);
		if (valley < h) h = lerpf(h, valley, wgt);
		else h = lerpf(h, fminf(h, valley + 2.0f), wgt * 0.5f);
		H[y * N + x] = h;
	}
	init_brush();
	for (long i = 0; i < drops; i++) {
		erode_droplet();
		if ((i % 400000) == 0) fprintf(stderr, "droplets %ld/%ld\n", i, drops);
	}
	/* settle: very light smoothing so single-cell spikes from deposition vanish */
	{
		static float t[N * N];
		for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++) {
			float s = H[y * N + x] * 4 + H[y * N + x - 1] + H[y * N + x + 1] + H[(y - 1) * N + x] + H[(y + 1) * N + x];
			t[y * N + x] = s / 8.0f;
		}
		for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++) H[y * N + x] = lerpf(H[y * N + x], t[y * N + x], 0.6f);
	}
	g_final = 1;
	/* hard channel carve: the stream bed the water follows, so the water always sits in a trough (round 2: 0.25 m deeper in the middle) */
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float wx = x - HALF, wz = y - HALF, bed;
		float d = stream_query(wx, wz, &bed);
		DIST[y * N + x] = d;
		float md = meadow_d(wx, wz);
		float chw = lerpf(2.2f, 3.6f, 1.0f - sstep(0.4f, 1.3f, md)); /* channel half width */
		if (d < chw + 5.0f) {
			float prof = bed - 0.25f + sstep(0.0f, chw, d) * 0.8f; /* bed lower in the middle */
			float w = 1.0f - sstep(chw * 0.6f, chw + 5.0f, d);
			H[y * N + x] = lerpf(H[y * N + x], fminf(H[y * N + x], prof + (d > chw ? (d - chw) * 0.35f : 0)), w);
		}
	}
	/* pond: bowl 1.5 m deep with an irregular shore, banks rising ~25 degrees until they meet the ground */
	if (POND_I >= 0) for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float wx = x - HALF, wz = y - HALF;
		float q = pond_q(wx, wz);
		if (q > 2.2f) continue;
		float target;
		if (q < 1.0f) target = POND_L - POND_DEPTH * (1.0f - q * q);
		else target = POND_L + 0.12f + (q - 1.0f) * POND_B * 0.45f;
		float w = 1.0f - sstep(1.5f, 2.2f, q);
		float h0 = H[y * N + x];
		H[y * N + x] = lerpf(h0, fminf(h0, target), w);
	}
	/* water maps: level of the surface (0 = none) in a band around the path and in the pond; flow direction and speed */
	static float WL[N * N];
	static uint8_t WF[N * N * 3];
	memset(WL, 0, sizeof WL);
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float wx = x - HALF, wz = y - HALF, bed;
		float d = stream_query(wx, wz, &bed);
		int bi = g_qi;
		float md = meadow_d(wx, wz);
		float chw = lerpf(2.2f, 3.6f, 1.0f - sstep(0.4f, 1.3f, md));
		float lv = bed + WATER_DEPTH;
		float q = pond_q(wx, wz);
		float inband = d < chw + 3.0f ? 1.0f : 0.0f;
		float pw = POND_I >= 0 ? 1.0f - sstep(1.0f, 1.35f, q) : 0.0f;
		if (inband < 0.5f && pw < 0.01f) continue;
		if (pw > 0.0f) lv = lerpf(lv, POND_L, pw);
		WL[y * N + x] = lv;
		int a = bi > 6 ? bi - 6 : 0, b = bi + 6 < SPN ? bi + 6 : SPN - 1;
		float tx = SPX[b] - SPX[a], tz = SPZ[b] - SPZ[a], l = sqrtf(tx * tx + tz * tz) + 1e-6f;
		tx /= l; tz /= l;
		float slope = (SPB2[a] - SPB2[b]) / l;
		float spd = clampf(0.35f + 14.0f * slope, 0.25f, 2.2f);
		spd *= 1.0f - 0.55f * clampf(d / (chw + 1.0f), 0, 1) * clampf(d / (chw + 1.0f), 0, 1);   /* fastest mid-channel */
		if (pw > 0.0f) {
			float v = pond_q(wx, wz);
			float off = fabsf(-(wx - POND_CX) * POND_TZ + (wz - POND_CZ) * POND_TX);
			float jet = expf(-(off * off) / 18.0f);
			spd = lerpf(spd, 0.06f + 0.45f * jet, pw);
			(void)v;
		}
		WF[(y * N + x) * 3 + 0] = (uint8_t)clampf((tx * 0.5f + 0.5f) * 255.0f, 0, 255);
		WF[(y * N + x) * 3 + 1] = (uint8_t)clampf((tz * 0.5f + 0.5f) * 255.0f, 0, 255);
		WF[(y * N + x) * 3 + 2] = (uint8_t)clampf(spd / 2.5f * 255.0f, 0, 255);
	}
	/* moisture from discharge: log scale, blurred; plus proximity to the stream */
	{
		float mx = 0;
		for (int i = 0; i < N * N; i++) { FLOW[i] = logf(1.0f + FLOW[i]); if (FLOW[i] > mx) mx = FLOW[i]; }
		memcpy(MOIST, FLOW, sizeof(MOIST));
		blur(MOIST, 2, 2);
		float m2 = 0; for (int i = 0; i < N * N; i++) if (MOIST[i] > m2) m2 = MOIST[i];
		for (int i = 0; i < N * N; i++) MOIST[i] = clampf(MOIST[i] / (0.7f * m2), 0, 1);
	}
	/* control, colour */
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		int i = y * N + x;
		float wx = x - HALF, wz = y - HALF;
		float s = slope_deg(x, y);
		float md = meadow_d(wx, wz);
		float meadow = 1.0f - sstep(0.80f, 1.02f, md);
		float d = DIST[i];
		float nz = gnoise(wx * 0.08f, wz * 0.08f) * 0.5f + 0.5f;
		float nz2 = gnoise(wx * 0.021f + 40, wz * 0.021f) * 0.5f + 0.5f;
		float m = clampf(MOIST[i] + clampf(1.0f - d / 40.0f, 0, 1) * 0.6f, 0, 1);
		int base = (meadow + (nz - 0.5f) * 0.3f > 0.5f) ? 0 : 1;
		int ov = base; float bl = 0;
		float rockw = sstep(37.0f + 5.0f * (nz - 0.5f), 50.0f, s) + sstep(70.0f, 130.0f, H[i]) * sstep(26.0f, 36.0f, s);
		rockw = clampf(rockw, 0, 1);
		float mossw = (base == 1) ? sstep(0.35f, 0.8f, m) * (0.5f + 0.5f * nz2) * (1.0f - sstep(24.0f, 34.0f, s)) : 0;
		float mudw = sstep(14.0f, 3.5f, d) * (1.0f - rockw);  /* wet bank */
		float lit = sstep(0.40f, 0.62f, gnoise(wx * 0.045f + 80, wz * 0.045f) * 0.5f + 0.5f + (gnoise(wx * 0.2f, wz * 0.2f) - 0.0f) * 0.08f);
		float dry = sstep(0.55f, 0.78f, gnoise(wx * 0.03f + 200, wz * 0.03f) * 0.5f + 0.5f) * sstep(3.0f, 9.0f, s) * (1.0f - MOIST[i]);
		/* wet band: out to 0.6 m from the waterline and 0.15 m above it, with a noisy edge (round 2) */
		float wet = 0.0f;
		if (WL[i] > 0.0f || d < 12.0f || pond_q(wx, wz) < 2.2f) {
			float bedq; float dq = stream_query(wx, wz, &bedq);
			float lvl = bedq + WATER_DEPTH;
			if (POND_I >= 0) { float qq = pond_q(wx, wz); lvl = lerpf(lvl, POND_L, 1.0f - sstep(1.0f, 1.8f, qq)); }
			(void)dq;
			float gx = (H[y * N + (x < N - 1 ? x + 1 : x)] - H[y * N + (x > 0 ? x - 1 : x)]) * 0.5f, gz = (H[(y < N - 1 ? y + 1 : y) * N + x] - H[(y > 0 ? y - 1 : y) * N + x]) * 0.5f;
			float g = clampf(sqrtf(gx * gx + gz * gz), 0.1f, 1.2f);
			float band = 0.15f + 0.6f * g;
			float dh = H[i] - lvl + (gnoise(wx * 0.9f, wz * 0.9f) * 0.5f + 0.5f - 0.5f) * 0.12f;
			wet = 1.0f - sstep(0.0f, band, dh);
		}
		float peb = sstep(4.2f, 2.0f, d);
		if (wet > 0.35f) { base = 5; ov = 4; bl = clampf(0.25f + 0.5f * (1.0f - wet) + 0.35f * (nz - 0.5f), 0.0f, 0.8f); }
		else if (peb > 0.05f) { base = 5; ov = 4; bl = clampf(1.0f - peb, 0, 1) * 0.0f + (d > 3.0f ? (d - 3.0f) / 1.2f : 0); }
		else if (rockw > 0.08f) { ov = 2; bl = rockw; }
		else if (mudw > 0.1f) { ov = 4; bl = mudw * 0.9f; }
		else if (mossw > 0.1f) { ov = 3; bl = mossw * 0.85f; }
		/* round 2: twig / needle litter (texture 6) patches in the forest, dry soil (7) on drier, sloping meadow */
		else if (base == 1 && (1.0f - meadow) > 0.5f && lit > 0.2f) { ov = 6; bl = clampf(lit * 0.95f, 0, 1); }
		else if (base == 0 && meadow > 0.5f && dry > 0.25f) { ov = 7; bl = clampf(dry * 0.85f, 0, 1); }
		else if (base == 0 && meadow < 0.9f) { ov = 1; bl = (1.0f - meadow) * 0.9f; }
		else if (base == 1 && meadow > 0.1f) { ov = 0; bl = meadow * 0.6f; }
		if (bl > 1) bl = 1;
		CTRL[i] = ((uint32_t)base << 27) | ((uint32_t)ov << 22) | ((uint32_t)(bl * 255.0f) << 14);
		/* macro tint: meadow golden-green patches, forest darker and cooler */
		float tr = lerpf(0.80f, 0.92f, meadow), tg = lerpf(0.84f, 1.12f, meadow), tb = lerpf(0.78f, 0.55f, meadow);
		float patch = nz2 * 0.35f + 0.82f;
		tr *= patch; tg *= patch; tb *= patch * 0.98f;
		if (base == 5 || ov == 4) { tr = tg = tb = 0.85f; }
		if (ov == 2 && bl > 0.5f) { tr = tg = tb = 0.95f; }
		COL[i * 4 + 0] = (uint8_t)clampf(tr * 128.0f, 0, 255);
		COL[i * 4 + 1] = (uint8_t)clampf(tg * 128.0f, 0, 255);
		COL[i * 4 + 2] = (uint8_t)clampf(tb * 128.0f, 0, 255);
		if (wet > 0.0f) { COL[i * 4 + 0] = (uint8_t)(COL[i * 4 + 0] * (1.0f - 0.4f * wet)); COL[i * 4 + 1] = (uint8_t)(COL[i * 4 + 1] * (1.0f - 0.4f * wet)); COL[i * 4 + 2] = (uint8_t)(COL[i * 4 + 2] * (1.0f - 0.4f * wet)); }
		COL[i * 4 + 3] = (uint8_t)(128.0f - 45.0f * wet);   /* roughness mod: -0.35 at full wetness */
	}
	char p[1024];
	FILE *f;
	snprintf(p, sizeof p, "%s/height.r32", out); f = fopen(p, "wb"); fwrite(H, 4, N * N, f); fclose(f);
	snprintf(p, sizeof p, "%s/control.u32", out); f = fopen(p, "wb"); fwrite(CTRL, 4, N * N, f); fclose(f);
	snprintf(p, sizeof p, "%s/color.rgba8", out); f = fopen(p, "wb"); fwrite(COL, 1, N * N * 4, f); fclose(f);
	{
		static uint8_t fl[N * N];
		for (int i = 0; i < N * N; i++) fl[i] = (uint8_t)(MOIST[i] * 255.0f);
		snprintf(p, sizeof p, "%s/flow.r8", out); f = fopen(p, "wb"); fwrite(fl, 1, N * N, f); fclose(f);
	}
	snprintf(p, sizeof p, "%s/water_level.r32", out); f = fopen(p, "wb"); fwrite(WL, 4, N * N, f); fclose(f);
	snprintf(p, sizeof p, "%s/water_flow.rgb8", out); f = fopen(p, "wb"); fwrite(WF, 1, N * N * 3, f); fclose(f);
	snprintf(p, sizeof p, "%s/stream.txt", out); f = fopen(p, "w");
	for (int i = 0; i < SPN; i += 6) {
		float wx = SPX[i], wz = SPZ[i];
		int ix = (int)clampf(wx + HALF, 0, N - 1), iy = (int)clampf(wz + HALF, 0, N - 1);
		float md = meadow_d(wx, wz);
		fprintf(f, "%.2f %.2f %.3f %.2f\n", wx, wz, SPB2[i] + WATER_DEPTH, lerpf(2.2f, 3.6f, 1.0f - sstep(0.4f, 1.3f, md)) * 0.95f);
		(void)ix; (void)iy;
	}
	fclose(f);
	float mn = 1e9, mxh = -1e9;
	for (int i = 0; i < N * N; i++) { if (H[i] < mn) mn = H[i]; if (H[i] > mxh) mxh = H[i]; }
	snprintf(p, sizeof p, "%s/meta.txt", out); f = fopen(p, "w");
	if (POND_I >= 0) fprintf(f, "pond %.2f %.2f %.3f %.3f %.3f\n", POND_CX, POND_CZ, POND_L, POND_TX, POND_TZ);
	fprintf(f, "seed %u\ndroplets %ld\nsize %d\nmin_h %.3f\nmax_h %.3f\nmeadow_cx %.1f\nmeadow_cz %.1f\nmeadow_rx %.1f\nmeadow_rz %.1f\n", SEED, drops, N, mn, mxh, MEADOW_CX, MEADOW_CZ, MEADOW_RX, MEADOW_RZ);
	fclose(f);
	/* hillshade preview */
	snprintf(p, sizeof p, "%s/hill.ppm", out); f = fopen(p, "wb"); fprintf(f, "P6\n%d %d\n255\n", N, N);
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		int xa = x > 0 ? x - 1 : x, xb = x < N - 1 ? x + 1 : x, ya = y > 0 ? y - 1 : y, yb = y < N - 1 ? y + 1 : y;
		float gx = (H[y * N + xb] - H[y * N + xa]) * 0.5f, gy = (H[yb * N + x] - H[ya * N + x]) * 0.5f;
		float sh = clampf(0.5f + (-gx * 0.7f - gy * 0.7f) * 0.3f, 0, 1);
		float hh = clampf((H[y * N + x] - mn) / (mxh - mn), 0, 1);
		uint8_t px[3] = { (uint8_t)(sh * 200 * (0.6f + 0.4f * hh)), (uint8_t)(sh * 210), (uint8_t)(sh * 170 + (DIST[y * N + x] < 4 ? 80 : 0)) };
		fwrite(px, 1, 3, f);
	}
	fclose(f);
	printf("height %.1f .. %.1f m\n", mn, mxh);
	return 0;
}
