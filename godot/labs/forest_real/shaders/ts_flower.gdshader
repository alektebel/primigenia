// fr_plant with a 4 % keep mask and 70 % size: sparse small flowers for style B.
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
uniform bool card_mode = false;           // fine grass: alpha blades on crossed cards (UV across, up)
uniform float card_blades = 9.0;
uniform vec3 head_color : source_color = vec3(0.36, 0.29, 0.13);   // seed heads (UV2.x = 1)
uniform float backlight = 0.35;
varying float v_head;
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
	float keep = step(fr_hash12(floor(wpos.xz * 2.0) + 3.7), 0.04);
	VERTEX *= s * keep * 0.7;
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
	vec3 col;
	if (use_vertex_color) {
		col = vec3(UV.x, UV.y, UV2.x);
		col = mix(col, col * v_tint, v_tm);
		col *= mix(0.55, 1.0, v_h);
	} else {
		col = mix(base_color, tip_color, v_h * v_h * 0.6 + v_h * 0.4) * v_tint;
		col = mix(col, head_color * v_tint, v_head * smoothstep(0.55, 0.8, v_h));
		col *= mix(0.4, 1.0, smoothstep(0.0, 0.3, v_h));   // dark at the root (plan 6: fake contact shadow, 0.4 -> 1 over the lower 30 %)
	}
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.25;
	BACKLIGHT = col * backlight;
	// stable soft lighting on both sides: shade like the ground, not per blade
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.75));
}
