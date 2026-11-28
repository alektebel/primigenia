// Water look of the high (engine-lit) tier: depth colour (Beer-Lambert over the refracted bed), flowing ripple normals, Fresnel, bank and rapid
// foam, a soft rim. look-1128, brief I1-4 step 3: ported from the forest round-2 lab water the owner liked (lab/forest-real-2, labs/forest_real/
// shaders/fr_water.gdshaderinc: FR_SIGMA, the two-phase flow, the bank rim thickness, scatter colour, Fresnel; no screen-space reflection, the
// engine's sky specular does the sheen). The caller supplies the depth and the flow, so the same function serves the sea, the lakes and the river
// ribbons. The light tier never includes this file: it keeps its own unlit colouring.
uniform sampler2D wl_screen : hint_screen_texture, filter_linear_mipmap;
#ifndef WL_DEEP_DEFAULT
#define WL_DEEP_DEFAULT vec3(0.03, 0.10, 0.085)                   // lab deep_scatter
#endif
uniform vec3 wl_deep : source_color = WL_DEEP_DEFAULT;            // the colour of the water column itself
uniform float wl_turbidity = 0.10;                                // lab turbidity
const vec3 WL_SIGMA = vec3(0.45, 0.07, 0.04);                     // absorption per metre, red strongest (Pope and Fry 1997); lab FR_SIGMA

struct WLWater {
	vec3 albedo;
	vec3 emission;
	float alpha;
	float roughness;
	float foam;
};

float wl_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wl_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wl_hash(i), wl_hash(i + vec2(1.0, 0.0)), f.x), mix(wl_hash(i + vec2(0.0, 1.0)), wl_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Ripple normal: two layers advected along `dir` (two phases half a cycle apart so the reset is invisible, Vlachos 2010), calm in a pond
// (spd ~ 0), busy in a riffle.
vec3 wl_normal(vec2 wxz, vec2 dir, float spd, float t) {
	float cycle = 0.9;
	float ph0 = fract(t / cycle);
	float ph1 = fract(t / cycle + 0.5);
	float w0 = 1.0 - abs(1.0 - 2.0 * ph0);
	float w1 = 1.0 - abs(1.0 - 2.0 * ph1);
	float adv = max(spd, 0.12);
	vec2 o0 = dir * adv * ph0 * cycle;
	vec2 o1 = dir * adv * ph1 * cycle;
	vec2 g = vec2(0.0);
	for (int s = 0; s < 2; s++) {
		float sc = s == 0 ? 0.28 : 1.1;
		float amp = s == 0 ? 0.7 : 0.45;
		vec2 a = vec2(wl_noise((wxz - o0) * sc * 3.1), wl_noise((wxz - o0) * sc * 3.1 + 17.3)) * 2.0 - 1.0;
		vec2 b = vec2(wl_noise((wxz - o1) * sc * 3.1 + 5.7), wl_noise((wxz - o1) * sc * 3.1 + 23.9)) * 2.0 - 1.0;
		g += (a * w0 + b * w1) / max(w0 + w1, 0.001) * amp;
	}
	float k = mix(0.25, 1.0, smoothstep(0.05, 1.4, spd));
	return normalize(vec3(-g.x * k * 0.35, 1.0, -g.y * k * 0.35));
}

float wl_foam_noise(vec2 wxz, vec2 dir, float spd, float t) {
	float a = wl_noise((wxz - dir * (0.35 + spd * 0.5) * t) * 1.2);
	float b = wl_noise((wxz - dir * (0.2 + spd * 0.35) * t) * 4.0 + 0.5);
	return a * 0.6 + b * 0.4;
}

// depth: water column over the bed (m); n: world-space surface normal from wl_normal; to_cam: unit vector from the surface to the camera;
// drop_foam 0..1: white water from a bed drop (rapids, falls); spd: flow speed (m/s) for the bank rim thickness.
WLWater water_look(float depth, vec3 wpos, vec3 n, vec3 to_cam, vec2 screen_uv, vec2 dir, float spd, float drop_foam, float t) {
	WLWater o;
	o.foam = 0.0;
	if (depth <= 0.004) {
		o.albedo = vec3(0.0);
		o.emission = vec3(0.0);
		o.alpha = 0.0;
		o.roughness = 1.0;
		return o;
	}
	// a shallow rim is flatter (a bed that is almost dry has no waves)
	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, smoothstep(0.0, 0.25, depth)));
	// refraction: the screen sample is offset by the normal x min(depth, 0.5)
	vec2 ruv = clamp(screen_uv + n.xz * 0.045 * min(depth, 0.5), vec2(0.001), vec2(0.999));
	vec3 bg = textureLod(wl_screen, ruv, 0.0).rgb;
	float cosv = max(abs(to_cam.y), 0.25);
	float path = depth / cosv;
	vec3 T = exp(-(WL_SIGMA + vec3(wl_turbidity)) * path);
	float scatter_k = 1.0 - (T.r + T.g + T.b) / 3.0;
	// foam: the bank (a rim thinner in still water than in a riffle, with a noisy edge) and the drops
	float bank_w = mix(0.07, 0.15, smoothstep(0.1, 0.8, spd));
	float fn = wl_foam_noise(wpos.xz, dir, spd, t);
	float f_bank = 1.0 - smoothstep(0.02, bank_w, depth + (wl_foam_noise(wpos.xz * 1.7, dir, spd, t) - 0.5) * 0.08);
	float fm = max(f_bank, drop_foam);
	float thr = mix(0.72, 0.38, fm);
	float foam = clamp(smoothstep(thr, thr + 0.14, fn) * smoothstep(0.0, 0.35, fm), 0.0, 1.0) * 0.9;
	o.foam = foam;
	float F = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, to_cam), 0.0, 1.0), 5.0);
	o.albedo = mix(wl_deep * scatter_k * (1.0 - F), vec3(0.9, 0.93, 0.95), foam);
	o.emission = bg * T * (1.0 - F) * (1.0 - foam);
	o.roughness = mix(0.03, 0.6, foam);
	o.alpha = smoothstep(0.004, 0.05, depth);   // the waterline is soft: the rim fades into the bed
	return o;
}
