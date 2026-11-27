shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
// Painted grass (painted-2, docs/plans/painted-world.md 4.1): tufts of five blades that start in the ground's own colour and shade with the ground's normal,
// so the field reads as one soft surface. World-anchored like grass.gdshader: each tuft has a fixed world position found by wrapping its stored offset
// into the torus of side 2R around `center`. Visual only. Used when RenderTier.painted(); the self-lit and the plain engine-lit grass keep grass.gdshader.
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/paint_ground.gdshaderinc"

uniform vec2 nest_center = vec2(-10000.0);
uniform vec3 center = vec3(0.0);
uniform sampler2D relief_tex : filter_linear, repeat_disable;   // kept bound by grass.gd; the painted look uses the real shadow map
uniform float rock_shadows = 0.0;
// Island climate: veg.R canopy, veg.B grass density. use_veg 0 = a seed island: every tuft stays.
uniform sampler2D veg_tex : filter_linear, repeat_disable;
uniform float use_veg = 0.0;
uniform float near_r = 32.0;          // near ring radius (torus half side)
uniform float far_r = 90.0;
uniform float near_fade_a = 26.0;     // the near ring shrinks into the ground between these, the far ring grows in between them
uniform float far_fade_a = 75.0;      // the far ring shrinks into the ground between far_fade_a and far_r

varying vec3 v_root;
varying float v_h;
varying vec3 v_gn;
varying vec3 v_root_col;
varying vec3 v_tip_col;
varying float v_wave;
varying vec3 wp;

void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float far = cu.w;
	float R = far > 0.5 ? far_r : near_r;
	vec2 o = cu.xy;
	vec2 base = o + floor((center.xz - o) / (2.0 * R) + 0.5) * 2.0 * R;
	float d = distance(base, center.xz);
	float fade = far > 0.5 ? smoothstep(near_fade_a, near_r, d) * (1.0 - smoothstep(far_fade_a, far_r, d)) : 1.0 - smoothstep(near_fade_a, near_r, d);
	float rnd = COLOR.r;
	float ground = vground_tri(base) - 0.02;
	vec3 gn = terrain_normal(base, distance(vec3(base.x, ground, base.y), CAMERA_POSITION_WORLD));
	vec4 sb = surface_bilinear(base);                                            // G grass mask, A wetness
	float mask = sb.g * smoothstep(2.4, 3.2, length((base - nest_center) * vec2(1.0, 1.22)));
	vec4 vg4 = texture(veg_tex, (base + MAP_HALF) / (MAP_CELL * float(MAP_N)));
	float vg = mix(1.0, vg4.b, use_veg);
	float turf = smoothstep(0.72, 0.9, gn.y);                                      // dirt and steep ground: short and sparse, none on rock (mask)
	float keep = step(cu.z * 0.85, vg * mix(0.35, 1.0, turf));
	// Height drifts: x 1.5 along forest edges (climate maps: canopy near 0.35) and on wet ground.
	float edge = use_veg * (1.0 - smoothstep(0.0, 0.3, abs(vg4.r - 0.35)));
	float tall = 1.0 + 0.5 * max(smoothstep(0.25, 0.6, sb.a), edge);
	float rolling = 0.85 + 0.15 * sin(base.x * 0.033 + sin(base.y * 0.027)) + 0.15 * (tone(base) - 0.5);
	float hg = mix(0.25, 0.45, rnd) * (far > 0.5 ? 0.5 : 1.0) * rolling * tall * mix(0.6, 1.0, turf) * mask * fade * keep * mix(0.7, 1.0, vg);
	hg *= step(0.008, hg);
	vec2 push = vec2(0.0);
	if (far < 0.5) {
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
	}
	float wave = meadowWave(base, PM_TIME);
	float gust = sin(base.x * 0.12 + base.y * 0.09 + PM_TIME * 1.6);
	vec3 p = VERTEX;
	float hrel = p.y;                                        // 0 root .. 1 tip of the tallest blade
	float bend = (0.05 + 0.03 * gust + 0.27 * wave) * hrel * hrel * hg;   // tip tangent about 35 degrees at the gust front
	float ang = cu.z * 44.0;
	float cs = cos(ang);
	float sn = sin(ang);
	float ws = (far > 0.5 ? 1.6 : 1.0) * (0.85 + 0.3 * cu.z) * mix(0.35, 1.0, fade);
	vec2 lp = p.xz * ws;
	vec2 rp = vec2(lp.x * cs - lp.y * sn, lp.x * sn + lp.y * cs);
	vec2 face = vec2(UV.x * cs - UV.y * sn, UV.x * sn + UV.y * cs);
	float lean = pow(UV2.x, 1.5) * p.y * hg * 0.466;          // each blade's tip curves 25 degrees away from its root, along its own facing
	vec3 w = vec3(base.x + rp.x + face.x * lean + bend * 0.85, ground + p.y * hg, base.y + rp.y + face.y * lean + bend * 0.5);
	w.xz += push * p.y * hg * 0.9;
	VERTEX = w;
	NORMAL = gn;   // the engine's shadow normal bias follows the interpolated vertex normal: the ground's, so tufts are lifted off the terrain's own shadow (no acne)
	wp = w;
	v_root = vec3(base.x, ground, base.y);
	v_h = UV2.x;
	v_gn = gn;
	float sun_patch;
	vec3 root = paint_meadow_k(base, PM_TIME, sun_patch);
	v_root_col = root;                       // real shadows come from the engine's shadow map; the old baked relief visibility is not used
	// Tips: the sun-patch tone or the plain one; far tufts take the root colour so the ring's edge meets the ground without a seam.
	float tip_k = 1.0 - 0.8 * smoothstep(near_r, far_r, d);
	v_tip_col = mix(root, mix(PM_TIP, PM_TIP_SUN, sun_patch), tip_k);
	v_wave = wave * (1.0 - smoothstep(near_r, far_r, d));
}

void fragment() {
	float h = clamp(v_h, 0.0, 1.0);   // the interpolated height can dip below 0 at the root: pow() of it is NaN (black dots)
	vec3 c = mix(v_root_col, v_tip_col, pow(h, 1.5));
	c *= mix(0.92, 1.0, smoothstep(0.0, 0.2, h));            // the lowest fifth is 8 % darker (contact)
	ALBEDO = godot_albedo(c);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_gn, 0.0)).xyz);   // the field shades as one soft surface
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float s = 0.10 * mix(2.0, 1.0, sun_vis);
		// Grass row: the ground's wrap and softness, rim 0.30 toward the sun, half a band of brightness as the gust front passes.
		DIFFUSE_LIGHT += paint_light_bias(NORMAL, LIGHT, VIEW, ATTENUATION, 0.0, s, 0.30, 0.22 * v_wave) * LIGHT_COLOR / PI + ambient_color;
	} else {
		DIFFUSE_LIGHT += paint_other(NORMAL, LIGHT, ATTENUATION) * LIGHT_COLOR / PI;
	}
}
