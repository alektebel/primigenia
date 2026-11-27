shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
// Painted flowers (painted-2, docs/plans/painted-world.md 4.1): 4-petal cards on a stem, in drifts. One MultiMesh, torus-wrapped like the grass:
// instances fill the torus square evenly (1.5 per m2) and only those inside the drift mask (pm_flower_mask, about 12 % of the meadow) are drawn;
// the same mask paints the speckle in paint_ground.gdshaderinc beyond `flower_r`. Off in keep-outs, on dirt and on rock like the grass.
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/paint_ground.gdshaderinc"

uniform vec2 nest_center = vec2(-10000.0);
uniform vec3 center = vec3(0.0);
uniform float flower_r = 45.0;       // visible to this distance (25 on the light tier); the torus half side
uniform sampler2D veg_tex : filter_linear, repeat_disable;
uniform float use_veg = 0.0;
uniform float force_all = 0.0;       // agents: CPORE_FLOWER_DEBUG=1 draws every instance, 2 draws the drifts only; both at five times the size, to see them in a still

const vec3 FLOWER_WHITE = vec3(0.8077, 0.8458, 0.9461);    // #F4F1E4 / PAINT_SUN
const vec3 FLOWER_YELLOW = vec3(0.8929, 0.6197, 0.0606);   // #FFD23F / PAINT_SUN
const vec3 FLOWER_VIOLET = vec3(0.2968, 0.1905, 0.8374);   // #9C7BD8 / PAINT_SUN

varying vec3 v_gn;
varying vec3 v_col;
varying float v_wave;

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float R = flower_r;
	vec2 base = cu.xy + floor((center.xz - cu.xy) / (2.0 * R) + 0.5) * 2.0 * R;
	float d = distance(base, center.xz);
	float fade = 1.0 - smoothstep(R * 0.8, R, d);
	float ground = vground_tri(base) - 0.02;
	vec3 gn = terrain_normal(base, distance(vec3(base.x, ground, base.y), CAMERA_POSITION_WORLD));
	vec4 sb = surface_bilinear(base);
	float mask = sb.g * smoothstep(2.4, 3.2, length((base - nest_center) * vec2(1.0, 1.22)));
	float vg = mix(1.0, texture(veg_tex, (base + MAP_HALF) / (MAP_CELL * float(MAP_N))).b, use_veg);
	float turf = smoothstep(0.72, 0.9, gn.y);
	float drift = max(step(0.5, pm_flower_mask(base)) * step(0.15, mask) * step(0.5, turf) * step(cu.z, vg), step(0.5, force_all) * step(force_all, 1.5) + step(2.5, force_all));
	float hs = mix(0.42, 0.62, COLOR.r) * drift * fade;   // the heads stand above the tufts (0.25-0.45 m, x 1.5 on tall drifts)
	hs *= step(0.01, hs);
	float wave = meadowWave(base, PM_TIME);
	float gust = sin(base.x * 0.12 + base.y * 0.09 + PM_TIME * 1.6);
	vec3 p = VERTEX;                                      // stem 0..1 in y, head at y = 1, petals in metres around it
	float bend = (0.05 + 0.03 * gust + 0.27 * wave) * p.y * p.y * hs;
	float ang = cu.z * 97.0;
	float cs = cos(ang);
	float sn = sin(ang);
	vec2 rp = vec2(p.x * cs - p.z * sn, p.x * sn + p.z * cs) * mix(0.4, 1.0, fade) * (0.85 + 0.3 * COLOR.r) * (1.0 + 4.0 * step(0.5, force_all));
	vec3 w = vec3(base.x + rp.x + bend * 0.85, ground + p.y * hs, base.y + rp.y + bend * 0.5);
	VERTEX = w;
	NORMAL = gn;   // the engine's shadow normal bias follows the interpolated vertex normal: the ground's, so tufts are lifted off the terrain's own shadow (no acne)
	v_gn = gn;
	v_wave = wave;
	vec3 petal = cu.w < 0.5 ? FLOWER_WHITE : (cu.w < 1.5 ? FLOWER_YELLOW : FLOWER_VIOLET);
	v_col = mix(PM_TIP, petal, UV2.x);                    // UV2.x: 0 stem, 1 petal
	if (force_all > 2.5) {
		v_col = vec3(step(0.5, pm_flower_mask(base)), step(0.15, mask), step(0.5, turf));   // debug 3: which gates pass (red drift, green grass mask, blue flat)
	}
}

void fragment() {
	ALBEDO = godot_albedo(v_col);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_gn, 0.0)).xyz);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float s = 0.10 * mix(2.0, 1.0, sun_vis);
		DIFFUSE_LIGHT += paint_light_bias(NORMAL, LIGHT, VIEW, ATTENUATION, 0.0, s, 0.30, 0.22 * v_wave) * LIGHT_COLOR / PI + ambient_color;
	} else {
		DIFFUSE_LIGHT += paint_other(NORMAL, LIGHT, ATTENUATION) * LIGHT_COLOR / PI;
	}
}
