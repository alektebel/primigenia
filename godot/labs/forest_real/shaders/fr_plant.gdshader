shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
// Grass tufts and flowers (MultiMesh). Flower colour comes in UV (r,g) and UV2 (b, tint mask), not COLOR (see fr_meshes.gd). Per-instance: INSTANCE_CUSTOM.rgb = tint, .a = random phase.
// Shrinks to the ground between fade_start and fade_end (distance fade), grows in between appear_start and appear_end (next LOD ring).
uniform vec3 base_color : source_color = vec3(0.10, 0.17, 0.03);
uniform vec3 tip_color : source_color = vec3(0.50, 0.54, 0.15);
uniform float plant_height = 0.6;
uniform float wind_strength = 0.16;
uniform float fade_start = 40.0;
uniform float fade_end = 55.0;
uniform float appear_start = 0.0;
uniform float appear_end = 0.0;
uniform bool use_vertex_color = false;   // flowers: COLOR.rgb colour, COLOR.a = how much the instance tint applies
uniform float translucency = 0.35;
uniform float roughness_val = 0.6;
varying float v_h;
varying vec3 v_tint;
varying float v_tm;

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float s = 1.0 - smoothstep(fade_start, fade_end, d);
	if (appear_end > appear_start) {
		s *= smoothstep(appear_start, appear_end, d);
	}
	float hh = clamp(VERTEX.y / plant_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.a * 6.2831;
	float w = fr_wind(wpos + vec3(ph, 0.0, ph), TIME);
	VERTEX.xz += wind_dir * w * wind_strength * hh * hh * plant_height;
	VERTEX.y -= abs(w) * wind_strength * 0.25 * hh * hh * plant_height;
	VERTEX *= s;
	v_h = hh;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_tm = UV2.y;
}

void fragment() {
	vec3 col;
	if (use_vertex_color) {
		col = vec3(UV.x, UV.y, UV2.x);
		col = mix(col, col * v_tint, v_tm);
		col *= mix(0.55, 1.0, v_h);
	} else {
		col = mix(base_color, tip_color, v_h * v_h * 0.6 + v_h * 0.4) * v_tint;
		col *= mix(0.5, 1.0, smoothstep(0.0, 0.5, v_h));   // contact shadow at the base (no SSAO needed at this scale)
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.25;
	BACKLIGHT = col * translucency;
	// stable soft lighting on both sides: shade like the ground, not per blade
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.75));
}
