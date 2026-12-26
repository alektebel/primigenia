// Ground PBR layers for the engine-lit terrain (I1-2, docs/plans/i1-forward-plus.md 2.3). Functions plus the two layer arrays; no Terrain3D names.
// Techniques of the forest round 2 lab (godot/labs/forest_real, fr_terrain.gd:6-17 and 67-72): per-layer uv scale (>= 410 px/m), hex detiling (rotation 0.15,
// three taps near, one beyond gp_detile_dist), a second 4x larger scale far away, height blend (sharpness 0.55), macro colour variation by slope.
// All numbers are starting values; the owner's RTX run judges them (docs/briefs/i1-2-ground.md).
//
// Layers (Texture2DArray layer = atlas row * 4 + column, tools/bake_ground_textures.py):
//   0 grass, 1 forest_floor, 2 rock, 3 moss, 4 mud, 5 pebbles, 6 litter, 7 dry_soil
// gp_ah: sRGB albedo, A = height. gp_nr: DirectX tangent normal (RGB), A = roughness.
#include "res://game/shaders/screen_colour.gdshaderinc"
uniform sampler2DArray gp_ah : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray gp_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float gp_blend_sharpness : hint_range(0.0, 1.0) = 0.55;
uniform float gp_detile_rotation = 0.15;      // turns, +- around each hex cell's own angle
uniform float gp_detile_dist = 40.0;          // 3 taps nearer than this, 1 beyond (the cost lever)
uniform float gp_dual_dist = 30.0;            // the 4x scale fades in from here
uniform vec3 gp_macro1 = vec3(0.86, 0.9, 0.8);
uniform vec3 gp_macro2 = vec3(1.1, 1.05, 0.95);
uniform float gp_macro_slope = 0.8;
uniform float gp_normal_strength = 1.0;

// uv scale per layer = 1 / metres per repeat; 2048 px per repeat, so px/m = 2048 * scale (410 .. 512).
const float GP_UV[8] = float[8](0.2, 0.2, 0.2, 0.2, 0.22, 0.25, 0.2, 0.2);
const float GP_NDEPTH[8] = float[8](1.0, 1.2, 1.6, 1.2, 1.0, 1.4, 1.4, 1.2);   // normal depth per layer, fr_terrain.gd:6-17
// The lab tinted its ground with a colour map (fr_data.gd color_image) the game does not have; the photo "grass" layer is khaki (mean 151, 132, 89), so each layer
// gets a starting tint instead (grass towards a living green, moss a touch greener). Tuned by the owner on the RTX.
const vec3 GP_TINT[8] = vec3[8](vec3(0.62, 1.0, 0.5), vec3(1.0), vec3(1.0), vec3(0.95, 1.1, 0.85), vec3(1.0), vec3(1.0), vec3(1.0), vec3(1.0));
const float GP_GRASS_LUM = 0.21;               // mean linear luminance of layer 0 with its tint: (151, 132, 89) decoded x GP_TINT[0]
const int GP_MAX_LAYERS = 5;                   // per pixel: the two strongest groups x two layers each + rock

vec2 gp_hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float gp_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = gp_hash22(i).x;
	float b = gp_hash22(i + vec2(1.0, 0.0)).x;
	float c = gp_hash22(i + vec2(0.0, 1.0)).x;
	float d = gp_hash22(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// One filtered sample of a layer: albedo, height, the tangent normal's xy rotated back by `rot` (the uv was rotated by it), roughness.
struct GpTap {
	vec3 alb;
	float h;
	vec2 t;
	float rough;
};

GpTap gp_fetch(float layer, vec2 uv, vec2 dx, vec2 dy, mat2 rot) {
	vec4 a = textureGrad(gp_ah, vec3(uv, layer), dx, dy);
	a.rgb = texture_linear(a.rgb);   // undecoded in Compatibility: every software picture showed this ground 2 to 5 times brighter than the owner's screen
	vec4 n = textureGrad(gp_nr, vec3(uv, layer), dx, dy);
	GpTap s;
	s.alb = a.rgb;
	s.h = a.a;
	// DirectX normal map, uv = (world x, world z): +red follows +x and +green follows +z, so no flip. The uv was rotated by rot: rotate xy back (v * rot = transpose(rot) * v).
	s.t = (n.xy * 2.0 - 1.0) * rot;
	s.rough = n.a;
	return s;
}

// Hex detiling (Mikkelsen, "Practical real-time hex-tiling"): three taps from a triangle grid, each with its own random rotation and offset.
GpTap gp_hex(float layer, vec2 uv, vec2 dx, vec2 dy) {
	vec2 st = uv * 3.46410162;
	vec2 skew = vec2(st.x - 0.57735027 * st.y, 1.15470054 * st.y);
	vec2 base = floor(skew);
	vec3 tmp = vec3(fract(skew), 0.0);
	tmp.z = 1.0 - tmp.x - tmp.y;
	vec3 w;
	vec2 v1;
	vec2 v2;
	vec2 v3;
	if (tmp.z > 0.0) {
		w = vec3(tmp.z, tmp.y, tmp.x);
		v1 = base;
		v2 = base + vec2(0.0, 1.0);
		v3 = base + vec2(1.0, 0.0);
	} else {
		w = vec3(-tmp.z, 1.0 - tmp.y, 1.0 - tmp.x);
		v1 = base + vec2(1.0, 1.0);
		v2 = base + vec2(1.0, 0.0);
		v3 = base + vec2(0.0, 1.0);
	}
	w = pow(w, vec3(7.0));
	w /= w.x + w.y + w.z;
	GpTap acc;
	acc.alb = vec3(0.0);
	acc.h = 0.0;
	acc.t = vec2(0.0);
	acc.rough = 0.0;
	for (int k = 0; k < 3; k++) {
		vec2 v = k == 0 ? v1 : (k == 1 ? v2 : v3);
		float wk = k == 0 ? w.x : (k == 1 ? w.y : w.z);
		vec2 r = gp_hash22(v + layer * 7.31);
		float ang = (r.x - 0.5) * 6.28318530718 * gp_detile_rotation * 2.0;
		float c = cos(ang);
		float s = sin(ang);
		mat2 rot = mat2(vec2(c, s), vec2(-s, c));
		GpTap t = gp_fetch(layer, rot * uv + r * 13.7, rot * dx, rot * dy, rot);
		acc.alb += wk * t.alb;
		acc.h += wk * t.h;
		acc.t += wk * t.t;
		acc.rough += wk * t.rough;
	}
	return acc;
}

// One layer at world position wxz. dwx / dwy are dFdx / dFdy of wxz taken by the caller in uniform control flow (gp_shade does).
GpTap gp_sample(float layer, vec2 wxz, vec2 dwx, vec2 dwy, float dist) {
	int li = int(layer + 0.5);
	float sc = GP_UV[li];
	vec2 uv = wxz * sc;
	vec2 dx = dwx * sc;
	vec2 dy = dwy * sc;
	GpTap s;
	if (dist < gp_detile_dist) {
		s = gp_hex(layer, uv, dx, dy);
	} else {
		s = gp_fetch(layer, uv, dx, dy, mat2(vec2(1.0, 0.0), vec2(0.0, 1.0)));
	}
	s.t *= GP_NDEPTH[li] * gp_normal_strength;
	s.alb *= GP_TINT[li];
	if (dist > gp_dual_dist) {
		// Dual scale: the same layer at a quarter of the frequency, offset so the two repeat patterns never line up.
		vec4 a2 = textureGrad(gp_ah, vec3(uv * 0.25 + vec2(0.37, 0.61), layer), dx * 0.25, dy * 0.25);
		a2.rgb = texture_linear(a2.rgb);
		float k = smoothstep(gp_dual_dist, gp_dual_dist * 2.5, dist) * 0.55;
		s.alb = mix(s.alb, a2.rgb * GP_TINT[li], k);
	}
	return s;
}

// Height blend (the lab's blend_sharpness): a layer survives where weight x height is within a fraction of the best one, so a pebble stays
// proud of the mud between and moss fills the cracks of the rock instead of a plain cross-fade. In: weights (sum 1) and heights.
void gp_blend(float w[GP_MAX_LAYERS], float h[GP_MAX_LAYERS], out float b[GP_MAX_LAYERS]) {
	// effective strength = weight scaled by height (0.4 .. 1.6), so a low weight can never win just because its height map is bright
	float keep = mix(0.8, 0.35, gp_blend_sharpness);   // a layer survives where it is within this fraction of the best
	float eff[GP_MAX_LAYERS];
	float ma = 0.0;
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		eff[k] = w[k] * (0.4 + 1.2 * h[k]);
		ma = max(ma, eff[k]);
	}
	float sum = 0.0;
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		b[k] = max(eff[k] - ma * keep, 0.0);
		sum += b[k];
	}
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		b[k] /= max(sum, 0.0001);
	}
}

// Macro colour variation, fr_terrain.gd:67-72: a large-scale multiplier between two tints, weaker on slopes.
vec3 gp_macro(vec2 wxz, float ny) {
	float n = gp_vnoise(wxz * 0.0125) * 0.65 + gp_vnoise(wxz * 0.0043 + 17.0) * 0.35;
	vec3 m = mix(gp_macro1, gp_macro2, smoothstep(0.25, 0.75, n));
	return mix(vec3(1.0), m, clamp(ny * gp_macro_slope * 1.25, 0.0, 1.0));
}

// The per-pixel material: the GP_MAX_LAYERS strongest of the 8 layer weights, sampled, height-blended, with macro variation.
// lw: layer weights (need not sum to 1). dwx / dwy: dFdx / dFdy of wxz, taken by the caller in uniform control flow (the layer count differs per pixel).
// Out: linear albedo, the world-space tilt to add to the macro normal (xz), roughness, blended height 0..1.
void gp_shade(vec2 wxz, vec2 dwx, vec2 dwy, float dist, float ny, float lw[8], out vec3 albedo, out vec2 tilt, out float rough, out float height) {
	int sel_i[GP_MAX_LAYERS];
	float sel_w[GP_MAX_LAYERS];
	float rest[8];
	for (int i = 0; i < 8; i++) {
		rest[i] = lw[i];
	}
	float total = 0.0;
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		int best = 0;
		float bw = -1.0;
		for (int i = 0; i < 8; i++) {
			if (rest[i] > bw) {
				bw = rest[i];
				best = i;
			}
		}
		if (bw < 0.03) {
			bw = 0.0;
		}
		sel_i[k] = best;
		sel_w[k] = bw;
		rest[best] = -1.0;
		total += bw;
	}
	float w[GP_MAX_LAYERS];
	float hs[GP_MAX_LAYERS];
	vec3 alb[GP_MAX_LAYERS];
	vec3 tr[GP_MAX_LAYERS];   // tilt xy, roughness
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		w[k] = sel_w[k] / max(total, 0.0001);
		hs[k] = 0.0;
		alb[k] = vec3(0.0);
		tr[k] = vec3(0.0, 0.0, 1.0);
		if (w[k] > 0.0) {
			GpTap s = gp_sample(float(sel_i[k]), wxz, dwx, dwy, dist);
			alb[k] = s.alb;
			hs[k] = s.h;
			tr[k] = vec3(s.t, s.rough);
		}
	}
	float b[GP_MAX_LAYERS];
	gp_blend(w, hs, b);
	albedo = vec3(0.0);
	tilt = vec2(0.0);
	rough = 0.0;
	height = 0.0;
	for (int k = 0; k < GP_MAX_LAYERS; k++) {
		albedo += b[k] * alb[k];
		tilt += b[k] * tr[k].xy;
		rough += b[k] * tr[k].z;
		height += b[k] * hs[k];
	}
	albedo *= gp_macro(wxz, ny);
}
