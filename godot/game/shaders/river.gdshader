shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, blend_mix, depth_draw_opaque, cull_disabled;
#define WORLD_LIT
// River ribbons (rivers.gd): flowing water along the channel, rapids and white water where the bed drops (waterfalls),
// soft edges, the same aerial haze as the sea. COLOR.r class/3, COLOR.g bed drop per metre, COLOR.b drainage 0..1.
#include "res://game/shaders/look.gdshaderinc"
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/world_light.gdshaderinc"
#include "res://game/shaders/tree_ground.gdshaderinc"   // tg_shift: the terrain mesh drawn at this distance (coarser than the fine ground beyond 78 m)
#ifdef LIT_TIER
#include "res://game/shaders/water_look.gdshaderinc"
#endif

varying vec3 wp;
varying vec2 st;
varying vec3 cls;
varying float head;   // COLOR.a: 0 at the very head of a channel, 1 after HEAD_FADE metres (rivers.gd)

float rnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// Drape (look-1128): every vertex follows the ground it flows over, with a low swell in the channel's middle, so the water runs down the
	// terrain like a stream instead of showing as flat quads that step down it (the C water level sits under the smoother visual ground there).
	float ground_sim = ground_tri(VERTEX.xz);
	vec3 cam_v = (MODEL_MATRIX * vec4(VERTEX.x, ground_sim, VERTEX.z, 1.0)).xyz - CAMERA_POSITION_WORLD;
	float ground_here = tg_drawn(VERTEX.xz, length(cam_v), ground_sim);   // the terrain that is drawn: the visual field through its LOD, not the sim cells
	float swell = 1.0 - UV.y * UV.y;
	VERTEX.y = ground_here + 0.05 + swell * (0.05 + 0.3 * COLOR.b);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	st = UV;
	cls = COLOR.rgb;
	head = COLOR.a;
}

void fragment() {
	float drop = cls.y;
	float rapid = smoothstep(0.10, 0.35, drop);
	float fall = smoothstep(0.55, 1.2, drop);
	float speed = 0.5 + 1.6 * clamp(drop * 3.0, 0.0, 1.0) + 0.5 * cls.z;
	vec2 q = vec2(st.x * 1.5 - TIME * speed, st.y * (1.5 + 3.0 * cls.z));
	float ripple = rnoise(q * 3.0) * 0.6 + rnoise(q * 7.0 + 3.1) * 0.4;
	vec3 n = normalize(vec3((rnoise(q * 4.0) - 0.5) * 0.35, 1.0, (rnoise(q * 4.0 + 9.0) - 0.5) * 0.35));
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	// Depth over the real bed: shallow water is pale and clear, the main channel deeper blue.
	float bed = wp.y - tg_drawn(wp.xz, distance(wp, CAMERA_POSITION_WORLD), ground_tri(wp.xz));
	float shallow = 1.0 - smoothstep(0.0, 0.5 + 0.5 * cls.x, bed);
	vec3 c = mix(vec3(0.07, 0.30, 0.50), vec3(0.30, 0.64, 0.68), shallow * 0.8 + 0.2 * ripple);
	float fr = pow(1.0 - max(dot(V, n), 0.0), 4.0);
#ifndef LIT_TIER   // the engine's specular and sky reflection do the sheen and the sun glint
	c = mix(c, vec3(0.78, 0.9, 0.97), fr * 0.5);
	c += vec3(1.0, 0.95, 0.8) * pow(max(dot(n, normalize(V + sun_dir)), 0.0), 120.0) * 0.8 * sun_vis;
#endif
	float foam = max(rapid * smoothstep(0.45, 0.8, ripple), fall * 0.9);
	foam = max(foam, smoothstep(0.78, 1.0, abs(st.y)) * 0.35);
	c = mix(c, vec3(0.95, 0.98, 1.0), clamp(foam, 0.0, 1.0));
	float edge = 1.0 - smoothstep(0.62, 1.0, abs(st.y));
	float alpha = clamp(edge * 0.92, 0.0, 1.0);
	if (bed < -0.4) {
		discard;
	}
	alpha *= 1.0 - smoothstep(0.5 + 0.4 * cls.x, 1.1 + 0.4 * cls.x, bed);   // never a floating edge
	alpha *= head;
#ifdef LIT_TIER
	// look-1128 (I1-4): depth colour over the refracted bed, banks, foam and ripples that run downstream (water_look.gdshaderinc, the lab's water).
	// The channel is deepest in the middle and shoals to the banks, which carry the foam rim; the ribbon fades only in its last 12 %.
	vec2 dpx = dFdx(wp.xz);
	vec2 dpy = dFdy(wp.xz);
	float det = dpx.x * dpy.y - dpx.y * dpy.x;
	vec2 flow_dir = vec2(1.0, 0.0);
	if (abs(det) > 1e-9) {
		flow_dir = normalize(vec2(dFdx(st.x) * dpy.y - dFdy(st.x) * dpx.y, dpx.x * dFdy(st.x) - dpy.x * dFdx(st.x)) / det + vec2(1e-5));
	}
	float prof = 1.0 - st.y * st.y;
	float depth_eff = min(bed + 0.05, 0.03 + prof * (0.12 + 0.55 * cls.z + 0.12 * cls.x));
	float spd = speed * 0.6;
	vec3 wn = wl_normal(wp.xz, flow_dir, spd, TIME);
	float drop_foam = max(rapid * smoothstep(0.45, 0.8, ripple), fall * 0.9);
	WLWater w = water_look(depth_eff, wp, wn, V, SCREEN_UV, flow_dir, spd, drop_foam, TIME);
	ALBEDO = w.albedo;
	EMISSION = w.emission;
	ROUGHNESS = w.roughness;
	SPECULAR = 0.5 * (1.0 - w.foam * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	alpha = w.alpha * (1.0 - smoothstep(0.88, 1.0, abs(st.y))) * (1.0 - smoothstep(0.5 + 0.4 * cls.x, 1.1 + 0.4 * cls.x, bed)) * head;
#else
	vec3 disp = aerial(srgb_encode(tm(c)), wp, CAMERA_POSITION_WORLD);
	ALBEDO = display_out(disp);
#endif
	ALPHA = alpha;
}
