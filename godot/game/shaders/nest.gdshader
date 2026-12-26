shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Every nest (nest_art.gd): one surface, one draw. UV2.x selects the stuff: bone or spine (-6), packed earth (-5), scraped soil (-4), down (-3), a woven strand (0), a leaf (1).
// Unlike flora.gdshader there is NO see-through dither here: a nest is low and open, and a dither over it drew a veil on the creature standing in it.
// Colours are linear, with the shade of the depths of the weave already in them (nest_art.gd darkens what lies deep).
#include "res://game/shaders/screen_colour.gdshaderinc"
#include "res://game/shaders/nest_night.gdshaderinc"
global uniform vec3 ambient_color;   // the world's night fill (day_night.gd), 0 by day
uniform sampler2DArray atlas : filter_linear_mipmap, repeat_enable;   // terrain photo set, CC0 (textures/CREDITS.md)
uniform float damage = 0.0;          // 0 whole .. 1 about to fall: cracks in the packed earth
varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	if (UV2.x > -0.5) {              // only standing stems have UV2.y > 0
		float phase = dot(MODEL_MATRIX[3].xz, vec2(0.27, 0.19)) + VERTEX.x * 0.6;
		VERTEX.x += 1.6 * UV2.y * (0.012 * sin(TIME * 1.7 + phase) + 0.005 * sin(3.7 * TIME + phase + VERTEX.y * 5.0));
	}
}

float edge_coverage(float inside) {
	float pixel = max(fwidth(inside), 0.002);
	return smoothstep(-pixel, pixel, inside);
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// distance to the nearest border between cells: the lines dried mud breaks along
float crack_line(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	float a = 8.0;
	float b = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			float d = length(o + hash2(c + o) * 0.85 - f);
			b = d < a ? a : min(b, d);
			a = min(a, d);
		}
	}
	return b - a;
}

void fragment() {
	float style = UV2.x;
	float u = abs(UV.x * 2.0 - 1.0);
	float v = UV.y;
	vec3 pigment = COLOR.rgb;
	float coverage = 1.0;
	float rough = 0.92;
	if (style < -5.5) {                 // bone, spine: long faint grain, a little sheen
		float grain = sin(UV.x * 31.0 + 2.0 * sin(v * 9.0)) * (1.0 - smoothstep(0.5, 2.5, fwidth(UV.x * 31.0)));
		pigment *= 0.95 + 0.07 * grain;
		rough = 0.55;
	} else if (style < -4.5) {          // packed earth: the photo of a stony soil gives the grain, the vertex gives the colour
		vec3 w = pow(abs(normalize(on)), vec3(4.0));
		w /= max(w.x + w.y + w.z, 0.001);
		vec3 q = op / 1.5;
		vec3 a = texture(atlas, vec3(q.zy, 5.0)).rgb * w.x + texture(atlas, vec3(q.xz, 5.0)).rgb * w.y + texture(atlas, vec3(q.xy, 5.0)).rgb * w.z;
		a = a * a;
		float lum = dot(a, vec3(0.3, 0.6, 0.1));
		pigment *= clamp(0.35 + lum * 3.6, 0.35, 1.9) * mix(vec3(1.0), a / max(lum, 0.01), 0.12);
		if (damage > 0.0) {
			vec2 m = vec2(atan(op.z, op.x) * 1.9, op.y * 1.15 + length(op.xz) * 0.75);
			m += 0.12 * sin(m.yx * 7.0);
			float open = 1.0 - smoothstep(0.012, 0.03 + 0.07 * damage, crack_line(m * 1.7));
			pigment *= 1.0 - open * smoothstep(0.0, 0.25, damage) * 0.88 * UV2.y;
		}
	} else if (style < -3.5) {
		vec2 bed = UV;
		float scratch = length(bed) * 47.0 + 1.5 * sin(bed.y * 9.0) + sin(bed.x * 12.0);
		pigment *= 1.0 - 0.22 * smoothstep(0.5, 0.96, cos(scratch)) * (1.0 - smoothstep(0.6, 2.8, fwidth(scratch)));
	} else if (style < -2.5) {
		float vane = sin(3.14159 * v);
		float barb = v * 58.0 - u * 5.0;
		float separated = (0.5 + 0.5 * cos(barb)) * (1.0 - smoothstep(0.6, 2.8, fwidth(barb)));
		coverage = edge_coverage(vane * (0.94 - 0.24 * separated) - u);
		pigment *= 0.84 + 0.16 * separated + 0.14 * (1.0 - smoothstep(0.02, 0.09, u));
	} else if (style > 0.5) {
		coverage = edge_coverage(0.09 + 0.91 * sin(pow(v, 0.78) * 3.14159) - u);
		pigment *= 0.86 + 0.2 * v;
		rough = 0.8;
	} else {
		pigment *= 0.93 + 0.09 * sin(v * 37.0 + UV.x * 5.0) * (1.0 - smoothstep(0.5, 2.5, fwidth(v * 37.0)));   // nodes and stains along a straw
	}
	ALPHA = coverage;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
	ALBEDO = pow(pigment, vec3(0.64));
	ROUGHNESS = rough;
	SPECULAR = style < -5.5 ? 0.35 : 0.1;
	EMISSION = ALBEDO * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0 + night_lift(ALBEDO);   // the night fill of flora.gdshader
	BACKLIGHT = style > 0.5 ? ALBEDO * 0.22 : vec3(0.0);
	ALBEDO = from_screen(ALBEDO);
	EMISSION = from_screen(EMISSION);
}
