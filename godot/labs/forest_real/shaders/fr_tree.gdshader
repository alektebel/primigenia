shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
// Textured tree parts (Poly Haven needles/bark) and flat-coloured far LODs. INSTANCE_CUSTOM.rgb = tint, .a = phase.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = true;
uniform vec3 flat_color : source_color = vec3(0.06, 0.13, 0.05);
uniform float tree_height = 12.0;     // metres in world (after instance scale), for the sway
uniform float sway = 0.035;
uniform float flutter = 0.0;          // fine motion of foliage
uniform float translucency = 0.25;
varying vec3 v_tint;
varying float v_d;

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	v_d = length(wpos - CAMERA_POSITION_WORLD);
	float sc = length(MODEL_MATRIX[1].xyz);
	float hh = clamp(VERTEX.y * sc / tree_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.a * 6.2831;
	float w = fr_wind(wpos + vec3(ph), TIME * 0.7);
	// in model space the instance is rotated; wind is applied in world through the model basis inverse approximated by uniform yaw: fine for sway
	VERTEX.xz += wind_dir * w * sway * hh * hh * tree_height / sc;
	VERTEX.xz += flutter * vec2(sin(TIME * 3.1 + VERTEX.y * 5.0 + ph), cos(TIME * 2.7 + VERTEX.x * 4.0 + ph)) * hh / sc;
	v_tint = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(v_d)) {
		discard;
	}
	vec3 col = use_tex ? texture(albedo_tex, UV).rgb : flat_color;
	ALBEDO = col * v_tint;
	if (use_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		vec3 arm = texture(arm_tex, UV).rgb;
		AO = arm.r;
		ROUGHNESS = arm.g;
	} else {
		ROUGHNESS = 0.85;
	}
	BACKLIGHT = ALBEDO * translucency;
}
