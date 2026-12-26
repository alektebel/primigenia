shader_type spatial;
// The one egg (egg.gd): shell and speckles in the colours of the species that laid it.
#include "res://game/shaders/screen_colour.gdshaderinc"
#include "res://game/shaders/nest_night.gdshaderinc"
global uniform vec3 ambient_color;
uniform vec3 shell : source_color = vec3(0.90, 0.84, 0.70);
uniform vec3 speck : source_color = vec3(0.36, 0.25, 0.15);
varying vec3 op;

void vertex() {
	op = VERTEX;       // unit egg: 1 tall
}

vec3 hash3(vec3 p) {
	return fract(sin(vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
}

// blots with their own size and strength; most cells hold a small one, a few a big one
float blots(vec3 p, float fill) {
	vec3 c = floor(p);
	float s = 0.0;
	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 o = c + vec3(float(i), float(j), float(k));
				vec3 h = hash3(o);
				float r = fill * (0.12 + 0.42 * h.x * h.x * h.x);
				float d = length((o + 0.2 + 0.6 * h.zxy - p) * vec3(1.0, 0.8, 1.0));
				s = max(s, (1.0 - smoothstep(r * 0.7, r, d)) * (0.55 + 0.45 * h.y));
			}
		}
	}
	return s;
}

void fragment() {
	float crown = smoothstep(-0.2, 0.42, op.y);                  // the blunt end is up and holds most of the pattern, as in birds' eggs
	float s = max(blots(op * 7.0, 0.65 + 0.75 * crown), 0.75 * blots(op * 17.0 + 3.1, 0.75));
	vec3 c = mix(shell, shell * vec3(0.90, 0.82, 0.72), crown * 0.7);
	c = mix(c, speck, s * 0.88);
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	c = OUTPUT_IS_SRGB ? c : pow(c, vec3(1.0 / 2.2));   // source_color uniforms are already linear in Forward+: back to the screen colour the fill was tuned on
	EMISSION = c * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0 + night_lift(c);
	EMISSION = from_screen(EMISSION);
}
