shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
// Procedural fir: needle fronds drawn as an alpha-scissor pattern (central rib + slanted needles), trunk in the same mesh (UV2.y > 0.5).
// UV = frond coords (u across, v base to tip), UV2.x = inner shade. INSTANCE_CUSTOM.rgb tint, .a phase.
uniform float tree_height = 12.0;
uniform float sway = 0.03;
uniform vec3 needle_dark : source_color = vec3(0.04, 0.11, 0.045);
uniform vec3 needle_light : source_color = vec3(0.17, 0.31, 0.085);
uniform vec3 bark_color : source_color = vec3(0.13, 0.09, 0.06);
uniform float needle_spacing = 24.0;
varying vec3 v_tint;
varying float v_d;
varying float v_bark;
varying float v_ao;

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	v_d = length(wpos - CAMERA_POSITION_WORLD);
	float sc = length(MODEL_MATRIX[1].xyz);
	float hh = clamp(VERTEX.y * sc / tree_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.a * 6.2831;
	float w = fr_wind(wpos + vec3(ph), TIME * 0.7);
	VERTEX.xz += wind_dir * w * sway * hh * hh * tree_height / sc;
	VERTEX.y += sin(TIME * 2.3 + ph + VERTEX.x * 7.0) * 0.004 * hh;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_bark = UV2.y;
	v_ao = UV2.x;
}

float needles(vec2 uv) {
	float u = (uv.x - 0.5) * 2.0;
	float au = abs(u);
	float rib = smoothstep(0.07, 0.03, au);
	float s = fract(uv.y * needle_spacing - au * 3.4);
	float strand = smoothstep(0.0, 0.2, s) * smoothstep(0.7, 0.35, s);
	float reach = smoothstep(1.05, 0.5, au + uv.y * 0.3);
	return max(rib, strand * reach);
}

void fragment() {
	if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(v_d)) {
		discard;
	}
	if (v_bark > 0.5) {
		ALBEDO = bark_color * (0.7 + 0.6 * fr_hash12(floor(UV * vec2(30.0, 5.0))));
		ROUGHNESS = 0.95;
	} else {
		if (needles(UV) < 0.5) {
			discard;
		}
		vec3 c = mix(needle_dark, needle_light, UV.y * 0.8 + fr_hash12(floor(UV * vec2(3.0, needle_spacing))) * 0.25) * v_tint;
		ALBEDO = c * (0.4 + 0.8 * v_ao);
		ROUGHNESS = 0.8;
		BACKLIGHT = c * 0.4;
	}
}
