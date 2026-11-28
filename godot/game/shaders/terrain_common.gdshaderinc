// Shared part of the terrain shaders: vertex stage, uniforms, helpers and material weights. Included by terrain_body (self-lit tiers: low/medium/high)
// and by terrain_lit (engine-lit tier). The including shader sets shader_type, render_mode and ROCK_TIER.
// GPU-displaced geomipmapped terrain: flat grid chunks, heights from height_tex.
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/rock_mapping.gdshaderinc"
#include "res://game/shaders/rock.gdshaderinc"
#include "res://game/shaders/world_light.gdshaderinc"

uniform vec3 lod_color = vec3(0.0);
uniform float lod_debug : hint_range(0.0, 1.0) = 0.0;
// 0 off, 1 = 4 m grid through the active mapping (R, G sawtooth of u, v; B checker), 2 = mapping weights,
// 3 = strata (R cap rock, G bedding faces, B bedding phase), 4 = rock light with the detail normal (unclamped), 5 = legacy planar xz grid (the old mapping, for the stretch test),
// 12 = erosion maps (R flow, G deposition, B talus apron), 13 = exposure, 6 = masks (R rock, G snow, B steeper than 55 degrees), 7 = the same with the pre-blend snow, 10 / 11 = material weights after / before the height blend, 8 = ramp bands of the rock light (flicker test), 9 = relief channels.
uniform int rock_debug = 0;
// FL1: a single grey-box look switch, including the terrain needle.
uniform bool greybox = false;

#include "res://game/shaders/terrain_vertex.gdshaderinc"
uniform float fbm_gain = 1.0;   // tuning: scale of the eroded-fBm normal

// ---- Visual erosion (terrain v5) ----
// Erosion maps: R flow/wetness (gully water), G droplet deposition (sediment fans), B talus apron (scree), A exposure (> 0.5 convex).
const float EROSION_FADE_NEAR = 500.0;   // the maps are 1.8 m texels: their effect fades out between these distances
const float EROSION_FADE_FAR = 1500.0;
// Eroded fBm (derivative-damped fractal noise, I. Quilez): fine rock relief for the normal only, near the camera.
const float FBM_AMP = 0.4;              // metres of height of the first octave
const float FBM_WAVELENGTH = 2.4;
const float FBM_NEAR = 22.0;
const float FBM_FAR = 85.0;

vec4 erosion_maps(vec2 xz, float dist) {
	float f = 1.0 - smoothstep(EROSION_FADE_NEAR, EROSION_FADE_FAR, dist);
	vec4 e = texture(vmaps_tex, (xz + MAP_HALF) / (VIS_CELL * float(VIS_N)));
	return vec4(e.rgb * f, mix(0.5, e.a, f));
}

vec3 fbm_noised(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = rockHash(i);
	float b = rockHash(i + vec2(1.0, 0.0));
	float c = rockHash(i + vec2(0.0, 1.0));
	float d = rockHash(i + vec2(1.0, 1.0));
	return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y, du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}

// Gradient (per metre) of the eroded fBm over a plane: each octave's slope is damped by the slope already accumulated, so gullies
// keep smooth floors and ridges stay sharp.
vec2 fbm_eroded_grad(vec2 p) {
	vec2 d = vec2(0.0);
	vec2 g = vec2(0.0);
	float a = FBM_AMP;
	float fr = 1.0 / FBM_WAVELENGTH;
	p *= fr;
	for (int o = 0; o < 3; o++) {
		vec3 n = fbm_noised(p);
		d += (n.yz - vec2(0.0));
		g += a * fr * (n.yz - 0.0) / (1.0 + dot(d, d));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.0 + vec2(3.7, 1.3);
		a *= 0.5;
		fr *= 2.0;
	}
	return g;
}

// Tilt to add to the macro normal (triplanar on the face normal gn, faded with distance); zero beyond FBM_FAR.
vec3 fbm_tilt(vec3 wpos, vec3 gn, float dist) {
	float f = 1.0 - smoothstep(FBM_NEAR, FBM_FAR, dist);
	if (f <= 0.0) {
		return vec3(0.0);
	}
	vec3 w = pow(abs(gn), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 t = vec3(0.0);
	if (w.y > 0.02) {
		vec2 g = fbm_eroded_grad(wpos.xz);
		t += w.y * vec3(-g.x, 0.0, -g.y);
	}
	if (w.x > 0.02) {
		vec2 g = fbm_eroded_grad(wpos.zy + vec2(17.3, 5.1));
		t += w.x * vec3(0.0, -g.y, -g.x);
	}
	if (w.z > 0.02) {
		vec2 g = fbm_eroded_grad(wpos.xy + vec2(41.7, 23.9));
		t += w.z * vec3(-g.x, -g.y, 0.0);
	}
	return t * f;
}

// Material weights of the fragment: the generator's bilinear cell weights, the height blend and the snow gate when a rock
// sample is taken (any rock, scree, volcanic or snow weight, or a steep meadow face). `rt` / `st` are valid when it returns true
// (`st` only where the scree weight is present).
bool terrain_weights(vec3 gn, float steep, float wet, float grass, float dist, MapCtx mc, vec2 xz, bool blend, vec4 em, float fan, out float w[6], out RockTex rt, out ScreeTex st) {
	// Soften the classification borders (3.5 m cell edges): the lookup is warped by a few metres of low-frequency noise.
	vec2 warp = vec2(landNoise(xz * 0.17), landNoise(xz * 0.17 + 31.7)) - 0.5;
	material_weights(xz + warp * 5.0, w);
	// Scree aprons from the thermal pass: rock below cliffs on stable slopes turns to scree.
	float apron = smoothstep(0.3, 0.7, em.b) * smoothstep(0.55, 0.7, gn.y);
	w[2] += w[1] * apron;
	w[1] -= w[1] * apron;
	// Loose scree rests at about 30 degrees (SCREE_TOE_SLOPE) and stays there up to about 38 (normal.y 0.79). On 38 to 50 degree faces
	// it breaks into patches of rock and scree (the transition is shifted by low-frequency noise, and two fifths of the scree always
	// stays); only above about 50 degrees (normal.y 0.64) is it all rock. Note e1a940: a 41 degree face was one flat brown carpet.
	// No new texture taps: rock is sampled wherever scree is, and scree_sample is skipped when the weight is gone.
	float scree_patch = landNoise(xz * 0.31 + 11.7) - 0.5;
	float steep_scree = (1.0 - smoothstep(0.62, 0.79, gn.y + scree_patch * 0.12)) * 0.6 + 0.4 * (1.0 - smoothstep(0.60, 0.66, gn.y));
	w[1] += w[2] * steep_scree;
	w[2] -= w[2] * steep_scree;
	float turf_slope = smoothstep(0.74, 0.94, gn.y);
	rt = RockTex(0.0, 0.5, 0.5, 1.0, vec3(0.0), R0, VOLCANIC_R0);
	st = ScreeTex(0.5, 1.0, vec3(0.0), SCREE);
	if (w[1] + w[2] + w[3] + w[5] + w[0] * (1.0 - turf_slope) <= 0.001) {
		return false;
	}
	rt = rock_sample(mc, dist, wet, steep, w[1] + w[5] + w[0] * (1.0 - turf_slope), w[3]);
	if (w[2] > 0.001) {
		st = scree_sample(mc, rt, dist, fan);
	}
#if ROCK_TIER >= 2
	rt.tilt += fbm_gain * fbm_tilt(wp, gn, dist) * (w[1] + w[2] + w[3] + w[0] * (1.0 - turf_slope));
#endif
	rock_blend(w, rt.plate, st.height, grass, normalize(gn + rt.tilt), gn, wp, dist, blend);
	return true;
}

// rock_debug > 0: the diagnostic colours (raw, read them under a linear tone map). Shared by the self-lit and the engine-lit fragments.
vec3 terrain_debug_color(vec2 xz, vec3 gn, vec3 cam) {
	vec3 dbg = vec3(0.0);
	if (rock_debug == 1) {
		dbg = map_checker(map_ctx(wp, gn), 4.0);
	} else if (rock_debug == 2) {
		dbg = map_weights(gn);
	} else if (rock_debug == 3) {
		// Strata: R cap rock, G bedding visibility (faces the mask leaves bare are 0), B fract(bedding phase).
		RockTex rt3 = rock_sample(map_ctx(wp, gn), distance(wp, cam), 0.0, 0.0, 1.0, 0.0);
		dbg = vec3(rock_cap(wp), rock_bed_faces(wp), fract(rock_bed_phase(wp, rt3, 1.0)));
	} else if (rock_debug == 4) {
		RockTex rt4 = rock_sample(map_ctx(wp, gn), distance(wp, cam), 0.0, 0.0, 1.0, 0.0);
		dbg = vec3(dot(normalize(gn + rt4.tilt), sun_dir) * 0.5 + 0.5);
	} else if (rock_debug == 12) {
		dbg = erosion_maps(xz, 0.0).rgb;   // R flow, G deposition, B talus apron
	} else if (rock_debug == 13) {
		dbg = vec3(erosion_maps(xz, 0.0).a);   // exposure (> 0.5 convex)
	} else if (rock_debug == 9) {
		dbg = texture(relief_tex, (xz + MAP_HALF) / (MAP_CELL * float(MAP_N))).rgb;   // R fine, G broad curvature, B sediment
	} else if (rock_debug == 8) {
		// Ramp bands of the rock light (the toon steps), for the flicker test: R above 0.17, G above 0.55, B lit mask.
		RockTex rt8 = rock_sample(map_ctx(wp, gn), distance(wp, cam), 0.0, 0.0, 1.0, 0.0);
		float l8 = max(dot(normalize(gn + rt8.tilt), sun_dir), 0.0);
		dbg = vec3(step(0.17, l8), step(0.55, l8), step(0.35, l8));
	} else if (rock_debug == 6) {
		// Masks for the evidence metrics: R rock cell (the generator's, unblended), G snow actually drawn, B face steeper than
		// 55 degrees.
		float w6[6];
		material_weights(xz, w6);
		float r6 = step(0.5, w6[1]);
		float wt[6];
		RockTex rtd;
		ScreeTex std_;
		float steep6 = 1.0 - smoothstep(0.48, 0.76, gn.y);
		terrain_weights(gn, steep6, 0.0, surface_bilinear(xz).g, distance(wp, cam), map_ctx(wp, gn), xz, true, vec4(0.0, 0.0, 0.0, 0.5), 0.0, wt, rtd, std_);
		dbg = vec3(r6, step(0.5, wt[5]), step(gn.y, 0.5736));
	} else if (rock_debug == 7) {
		// Same masks with the pre-step-7 snow (the cell weight, no gate), for the before/after comparison.
		float w7[6];
		material_weights(xz, w7);
		dbg = vec3(step(0.5, w7[1]), step(0.5, w7[5]), step(gn.y, 0.5736));
	} else if (rock_debug == 10 || rock_debug == 11) {
		// Material weights after (10) and before (11) the height blend: R rock (with steep meadow), G scree, B meadow.
		float wb[6];
		RockTex rtb;
		ScreeTex stb;
		float steepb = 1.0 - smoothstep(0.48, 0.76, gn.y);
		terrain_weights(gn, steepb, 0.0, surface_bilinear(xz).g, distance(wp, cam), map_ctx(wp, gn), xz, rock_debug == 10, vec4(0.0, 0.0, 0.0, 0.5), 0.0, wb, rtb, stb);
		float ts = smoothstep(0.74, 0.94, gn.y);
		dbg = vec3(wb[1] + wb[0] * (1.0 - ts), wb[2], wb[0] * ts);
	} else if (rock_debug == 9) {
		dbg = texture(relief_tex, (xz + MAP_HALF) / (MAP_CELL * float(MAP_N))).rgb;   // R fine, G broad curvature, B sediment
	} else if (rock_debug == 8) {
		// Ramp bands of the rock light (the toon steps), for the flicker test: R above 0.17, G above 0.55, B lit mask.
		RockTex rt8 = rock_sample(map_ctx(wp, gn), distance(wp, cam), 0.0, 0.0, 1.0, 0.0);
		float l8 = max(dot(normalize(gn + rt8.tilt), sun_dir), 0.0);
		dbg = vec3(step(0.17, l8), step(0.55, l8), step(0.35, l8));
	} else if (rock_debug == 6) {
		// Masks for the evidence metrics: R rock cell, G snow, B face steeper than 55 degrees.
		float w6[6];
		material_weights(xz, w6);
		dbg = vec3(step(0.5, w6[1]), step(0.5, w6[5]), step(gn.y, 0.5736));
	} else {
		vec2 g = xz / 4.0;
		dbg = vec3(fract(g.x), fract(g.y), mod(floor(g.x) + floor(g.y), 2.0));
	}
	return dbg;
}

