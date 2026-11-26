shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
#include "fr_ground_detail.gdshaderinc"
// Ground props: logs, stumps, half-buried mossy rocks, twigs, pebbles, pinecones, fungi (MultiMesh).
// INSTANCE_CUSTOM.rgb = tint, .a = height of the ground under the instance (for the contact darkening and the moss line).
// Moss grows on the up-facing side (world normal y), contact darkening 0.5 -> 1 over the lowest 25 cm above the ground (Godot 4.7 has no contact shadows).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = true;
uniform bool use_arm = true;
uniform vec3 flat_color : source_color = vec3(0.3, 0.26, 0.2);
uniform float roughness_val = 0.85;
uniform float moss_amount = 0.4;
uniform vec3 moss_color : source_color = vec3(0.10, 0.19, 0.05);
uniform float contact_span = 0.25;
uniform float fade_start = 60.0;
uniform float fade_end = 80.0;
varying vec3 v_tint;
varying vec3 v_wn;
varying float v_above;
varying float v_d;
varying vec3 v_wp;
varying float v_stem;

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	v_d = length(wpos - CAMERA_POSITION_WORLD);
	v_tint = INSTANCE_CUSTOM.rgb;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wp = wp;
	v_above = wp.y - INSTANCE_CUSTOM.a;
	v_stem = UV2.x;
}

void fragment() {
	if (fr_ign(FRAGCOORD.xy) >= 1.0 - smoothstep(fade_start, fade_end, v_d)) {
		discard;
	}
	vec3 col = use_tex ? texture(albedo_tex, UV).rgb : flat_color * (0.85 + 0.3 * fr_hash12(floor(v_wp.xz * 40.0)));
	float rough = roughness_val;
	float ao = 1.0;
	if (use_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		if (use_arm) {
			vec3 arm = texture(arm_tex, UV).rgb;
			ao = arm.r;
			rough = arm.g;
		}
	}
	col *= mix(v_tint, vec3(1.0), v_stem);
	col = mix(col, vec3(0.72, 0.68, 0.58), v_stem * (use_tex ? 0.0 : 1.0));
	// moss on the up-facing side, broken up by noise; none under 8 cm from the ground (it is mud there)
	float n = fr_hash12(floor(v_wp.xz * 9.0 + v_wp.y * 7.0)) * 0.5 + fr_hash12(floor(v_wp.xz * 31.0)) * 0.5;
	float moss = smoothstep(0.55, 0.85, v_wn.y + (n - 0.5) * 0.35) * moss_amount * smoothstep(0.04, 0.2, v_above);
	col = mix(col, moss_color * (0.7 + 0.6 * n), moss);
	rough = mix(rough, 0.95, moss);
	col *= fr_contact(clamp(v_above / max(contact_span, 0.01), 0.0, 1.0), 1.0);   // 0.5 at the ground
	ALBEDO = col;
	AO = ao;
	ROUGHNESS = rough;
	BACKLIGHT = col * 0.15;
}
