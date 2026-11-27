shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled, ambient_light_disabled;
#include "fr_common.gdshaderinc"
#include "ts_carpet.gdshaderinc"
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
uniform bool card_mode = false;           // fine grass: alpha blades on crossed cards (UV across, up)
uniform float card_blades = 9.0;
uniform vec3 head_color : source_color = vec3(0.36, 0.29, 0.13);   // seed heads (UV2.x = 1)
uniform float backlight = 0.35;
varying float v_head;
varying float v_h;
varying vec3 v_tint;
varying float v_tm;
varying vec3 v_wp;
varying float v_near;
uniform float ts_exposure = 1.0;
uniform float shadow_amount = 1.0;
uniform float band1 = 0.42;
uniform float band2 = 0.74;
uniform float band_soft = 0.10;
uniform vec3 shade_ratio = vec3(0.46, 0.58, 0.92);
varying vec3 c_lit;
varying vec3 c_mid;
varying vec3 c_shade;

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
	v_near = 1.0 - smoothstep(1.5, 12.0, d);
	VERTEX.y *= 1.0 + 0.25 * v_near;
	VERTEX.xz *= 1.0 + 0.35 * v_near * hh;
	VERTEX *= s;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_h = hh;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_tm = UV2.y;
	v_head = use_vertex_color ? 0.0 : UV2.x;
}

void fragment() {
	if (card_mode) {
		// thin blades: each of `card_blades` columns holds one blade with its own height, lean and taper (alpha-scissor, no texture)
		float gx = UV.x * card_blades;
		float id = floor(gx);
		float hb = 0.55 + 0.45 * fr_hash12(vec2(id, 3.0));
		float lean = (fr_hash12(vec2(id, 9.0)) - 0.5) * 0.5;
		float u = fract(gx) - 0.5 - lean * UV.y * UV.y;
		float w = (0.03 + 0.17 * (1.0 - UV.y / hb)) * 0.6;
		if (UV.y > hb || abs(u) > w) {
			discard;
		}
	}
	vec3 ground = ts_carpet(v_wp.xz);
	vec3 col = ground;
	if (use_vertex_color) {
		col = vec3(UV.x, UV.y, UV2.x);
		col = mix(col, col * v_tint, v_tm);
		col *= mix(0.55, 1.0, v_h);
	} else {
		// root = the ground's own colour; the tip lifts to a brighter, yellower green (sun-bleached); heads keep their colour
		vec3 tip = ground * vec3(1.28, 1.14, 0.78) + vec3(0.02, 0.03, 0.0);
		col = mix(ground * 0.96, tip, smoothstep(0.25, 1.0, v_h));
		col = mix(col, head_color * v_tint, v_head * smoothstep(0.55, 0.8, v_h));
	}
	c_lit = col;
	c_mid = col * mix(vec3(1.0), shade_ratio, 0.42);
	c_shade = col * shade_ratio;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	// stable soft lighting on both sides: shade like the ground, not per blade
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.75));
}

#include "ts_lighting.gdshaderinc"
