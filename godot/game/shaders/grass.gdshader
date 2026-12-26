shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
#define WORLD_LIT
// World-anchored wind grass (hero GRASS_V9): each blade has a fixed world position found by
// wrapping its stored offset into the torus of side 2R around `center`.
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/world_light.gdshaderinc"

uniform vec2 nest_center = vec2(-10000.0);
uniform vec2 nest_clear = vec2(2.4, 3.2);   // no blade up to x, whole blades from y (island.gd: it follows the size of the nest)
uniform vec4 bare_at[6];        // nest_markers.gd: xy the middle of a home (or of the egg on the ground), z no blade up to here, w whole blades from here
uniform int bare_n = 0;
uniform vec4 trail = vec4(0.0);  // nest_markers.gd raid_trail: from xy to zw, the way the scout comes: trodden grass, so its body shows (all 0 = none)
const float TRAIL_LOW = 0.18;    // STARTING VALUE: share of the height that is left on it
uniform vec3 center = vec3(0.0);
uniform float wide = 1.0;       // grass.gd LIGHT_WIDE
uniform vec4 clear_at = vec4(0.0, 0.0, 0.0, 1.0);   // a cinematic's clearing: x, z, radius (0 = none), share of its height the grass keeps inside
uniform sampler2D relief_tex : filter_linear, repeat_disable;   // A: baked sun visibility (PLAN-rock step 9)
uniform float rock_shadows = 0.0;                               // 0 off (the default), 1 on
// Island climate (island-realism M4): veg.B is the grass density (0 in desert and under closed canopy). use_veg 0 = a seed island: every blade stays.
uniform sampler2D veg_tex : filter_linear, repeat_disable;
uniform float use_veg = 0.0;

// Standing water (alpha-art A4): one texel per cell, the level of the lake quad over it (water.gd lake_level_tex), far below the ground where there is none.
uniform sampler2D pond_tex : filter_nearest, repeat_disable;
uniform float use_pond = 0.0;

// valley-look: heights and the lying-down by creatures, the numbers of grass.gd (test_grass.gd compares).
const float H_LO = 0.20;
const float H_HI = 0.42;
const float BY_CREATURE = 0.34;
uniform vec4 tread[12];       // creatures near the player (island.gd): xy the middle, z the radius of the trodden ring, 0 = unused
varying vec3 v_n;        // world normal of the blade for the light: the ground's, tipped the way the blade leans (one normal for both faces)
varying vec3 v_base;     // x, ground y, z of the blade root
varying float v_h;       // 0 root .. 1 tip
varying float v_clump;
varying float v_light;
varying float v_sh;
varying vec3 wp;

// How far the worn ground round the nest reaches at a bearing: no circle (nest_art.gd edge).
float nest_edge(vec2 d) {
	float a = atan(d.y, d.x + 1e-5);
	return 1.0 + 0.17 * sin(2.0 * a + 0.7) + 0.12 * sin(5.0 * a + 2.1) + 0.07 * sin(9.0 * a);
}

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float R = cu.w;           // half side of the blade's tile (grass.gd RINGS)
	vec2 o = cu.xy;
	vec2 base = o + floor((center.xz - o) / (2.0 * R) + 0.5) * 2.0 * R;
	float d = distance(base, center.xz);
	// Each blade has its own reach (0.72..1 of the tile) and shrinks into the ground over the last bit of it: the meadow thins out, nothing pops.
	float reach_m = R * mix(0.72, 0.98, fract(cu.z * 7.31));
	float fade = 1.0 - smoothstep(reach_m * 0.86, reach_m, d);
	float clump = COLOR.r;
	float rolling = 0.8 + 0.35 * tone(base);
	float mask = surface_bilinear(base).g * smoothstep(nest_clear.x, nest_clear.y, length((base - nest_center) * vec2(1.0, 1.1)) / nest_edge(base - nest_center));
	for (int i = 0; i < bare_n; i++) {
		mask *= smoothstep(bare_at[i].z, bare_at[i].w, distance(base, bare_at[i].xy));
	}
	if (trail != vec4(0.0)) {
		vec2 tv = trail.zw - trail.xy;
		float tk = clamp(dot(base - trail.xy, tv) / dot(tv, tv), 0.0, 1.0);
		mask *= mix(TRAIL_LOW, 1.0, smoothstep(0.7, 1.6, distance(base, trail.xy + tv * tk) + 0.35 * sin(base.x * 1.7 + base.y * 1.1)));
	}
	mask *= mix(clear_at.w, 1.0, smoothstep(clear_at.z * 0.45, clear_at.z + 0.001, length(base - clear_at.xy)));
	float vg = mix(1.0, texture(veg_tex, (base + MAP_HALF) / (MAP_CELL * float(MAP_N))).b, use_veg);
	float keep = step(cu.z * 0.85, vg);          // density: a blade stays when its own random number is under the grass map
	float hg = mix(H_LO, H_HI, clump * 0.7 + 0.3 * fract(cu.z * 3.7)) * rolling * mask * fade * keep * mix(0.6, 1.0, vg);
	float ground = vground_tri(base) - 0.025;
	if (use_pond > 0.5) {
		float pl = texelFetch(pond_tex, clamp(ivec2(floor((base + MAP_HALF) / MAP_CELL)), ivec2(0), ivec2(MAP_N - 1)), 0).r;
		hg *= smoothstep(-0.02, 0.12, ground - pl - 0.05 * cu.z);   // no blade stands in the water; the first ones on the bank are short
	}
	vec3 gn = ground_normal(base);
	float light = max(dot(gn, sun_dir), 0.0);
	float vis = mix(1.0, texture(relief_tex, (base + MAP_HALF) / (MAP_CELL * float(MAP_N))).a, rock_shadows);
	light *= vis;
	float sh = vis;
	vec2 push = vec2(0.0);
	float lie = 1.0;
	if (d < 24.0) {
		sh = occluder_shadow(vec3(base.x, ground, base.y));
		for (int i = 0; i < 12; i++) {
			vec4 oc = occ[i];
			if (oc.w <= 0.0) {
				continue;
			}
			vec2 dv = base - oc.xz;
			float dd = length(dv);
			float reach = oc.w * 1.3;
			if (dd < reach) {
				push += dv / max(dd, 0.001) * (1.0 - dd / reach);
			}
		}
		for (int i = 0; i < 12; i++) {
			if (tread[i].z > 0.0) {   // trodden round every creature, so the small ones are seen
				lie = min(lie, mix(BY_CREATURE, 1.0, smoothstep(tread[i].z, tread[i].z + 1.4, distance(base, tread[i].xy))));
			}
		}
	}
	hg *= lie;
	float wave = meadowWave(base, TIME);
	float gust = sin(base.x * 0.12 + base.y * 0.09 + TIME * 1.6);
	vec3 p = VERTEX;
	float bend = (0.1 + 0.15 * gust + 0.3 * wave) * p.y * p.y * hg;
	float ang = cu.z * 44.0;
	// Thin blades at the player's feet, wider ones far away: fewer blades there cover the same ground.
	float wd = 0.05 * wide * (0.7 + cu.z * 0.6) * (1.0 + 0.075 * d) * smoothstep(0.0, 0.35, fade) * step(0.008, hg);
	float la = clump * 19.0 + cu.z * 2.4;       // a tuft leans about one way
	vec2 lean = vec2(cos(la), sin(la)) * (0.15 + 0.35 * fract(cu.z * 5.3));
	vec3 w = vec3(base.x + p.x * cos(ang) * wd + bend * 0.85, ground + p.y * hg, base.y + p.x * sin(ang) * wd + bend * 0.5);
	w.xz += lean * hg * p.y * p.y;
	w.xz += push * p.y * hg * 0.9;
	v_n = normalize(gn + vec3(lean.x, 0.0, lean.y) * 0.5 * p.y);
	NORMAL = v_n;
	VERTEX = w;
	wp = w;
	v_base = vec3(base.x, ground, base.y);
	v_h = p.y;
	v_clump = clump;
	v_light = light;
	v_sh = sh;
}

void fragment() {
	vec2 xz = v_base.xz;
	float wave = meadowWave(xz, TIME);
#ifdef LIT_TIER
	// Engine-lit (I1): the palette, tone patches and blade shading stay; light, shadow and ambient come from the engine. A mid light value
	// keeps the toon palette's own tint (LIT/SHADE, landRamp) without baking the sun into the colour.
	vec3 c = meadowColor(tone(xz), 1.0, 0.45, wave, xz) * mix(TUFT0, TUFT1, v_clump) * mix(BLADE_LO, BLADE_HI, smoothstep(0.0, 1.0, v_h));
	float back = pow(max(dot(normalize(wp - CAMERA_POSITION_WORLD), sun_dir), 0.0), 4.0);
	ALBEDO = lit_albedo(c);
	EMISSION = lit_fill(c);
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;                // as the turf: the sky's cube map would whiten the blades
	NORMAL = normalize((VIEW_MATRIX * vec4(v_n, 0.0)).xyz);   // the engine turns the normal of a back face over: a blade is lit the same from both sides
	BACKLIGHT = vec3(0.14, 0.2, 0.035) * v_h * v_h * (0.5 + back);   // blades are thin: the sun shows through them
#else
	vec3 c = meadowColor(tone(xz), 1.0, v_light, wave, xz) * mix(TUFT0, TUFT1, v_clump) * mix(BLADE_LO, BLADE_HI, smoothstep(0.0, 1.0, v_h)) * mix(SH_K, 1.0, v_sh);
	c *= mix(S_TINT, vec3(1.0), v_sh);
	float back = pow(max(dot(normalize(wp - CAMERA_POSITION_WORLD), sun_dir), 0.0), 4.0);
	c += vec3(0.14, 0.2, 0.035) * v_h * v_h * back * v_sh;
	ALBEDO = scene_out(c, wp, CAMERA_POSITION_WORLD);
#endif
}
