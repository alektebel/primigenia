shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx, shadows_disabled;
// Stream and pond surface (bank to bank mesh from the water map). All the look lives in fr_water.gdshaderinc.
#include "fr_ground_detail.gdshaderinc"
#include "fr_water.gdshaderinc"

uniform sampler2D level_tex : filter_linear, repeat_disable;
uniform sampler2D bed_tex : filter_linear, repeat_disable;
uniform sampler2D flow_tex : filter_linear, repeat_disable;
uniform sampler2D rockfoam_tex : filter_linear, repeat_disable;
uniform sampler2D ripple_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec2 map_origin = vec2(-512.5, -512.5);
uniform float map_size = 1025.0;
uniform vec3 deep_scatter : source_color = vec3(0.03, 0.10, 0.085);
uniform float turbidity = 0.10;
uniform bool gl_compat = false;
uniform bool use_ssr = true;
uniform float sun_up = 1.0;
varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 vdir_w = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	FRWater w = fr_water_surface(v_wpos, VERTEX, vdir_w, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, SCREEN_UV, FRAGCOORD.xy, TIME,
			level_tex, bed_tex, flow_tex, rockfoam_tex, ripple_tex, foam_tex, screen_tex, depth_tex, gl_compat, use_ssr,
			map_origin, map_size, deep_scatter, turbidity, sun_up);
	if (w.alpha <= 0.0) { discard; }
	ALBEDO = w.albedo;
	EMISSION = w.emission;
	ALPHA = w.alpha;
	ROUGHNESS = w.roughness;
	SPECULAR = w.specular;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(w.normal_world, 0.0)).xyz);
}
