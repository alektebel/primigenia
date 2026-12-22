shader_type spatial;
// Rocks and reeds of the water A/B scene. kind 0 rock (wet and darker below the waterline), 1 reed (tapered blade, sways with the wind;
// COLOR.r = 0 at the root .. 1 at the tip, CUSTOM via INSTANCE_CUSTOM.x = phase).
uniform int kind = 0;
uniform float water_level = 0.0;
uniform float wind = 0.0;
uniform vec3 tint = vec3(0.24, 0.22, 0.19);

varying vec3 wp;
varying float tipv;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	tipv = COLOR.r;
	if (kind == 1) {
		float ph = INSTANCE_CUSTOM.x * 6.28318;
		float bend = tipv * tipv * (0.04 + 0.22 * wind) * (0.6 + 0.4 * sin(TIME * (1.3 + wind * 1.7) + ph));
		vec3 wdir = (inverse(MODEL_MATRIX) * vec4(0.8, 0.0, 0.6, 0.0)).xyz;
		VERTEX += normalize(wdir) * bend;
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (kind == 1) {
		vec3 base = mix(vec3(0.05, 0.08, 0.025), vec3(0.13, 0.18, 0.05), tipv);
		base = mix(base, vec3(0.22, 0.17, 0.08), smoothstep(0.75, 1.0, tipv) * 0.6);   // dry brown tips
		ALBEDO = base * (wp.y < water_level ? 0.6 : 1.0);
		ROUGHNESS = 0.7;
		BACKLIGHT = vec3(0.25, 0.3, 0.1);
	} else {
		float n = hash3(floor(wp * 9.0)) * 0.15 + hash3(floor(wp * 3.0)) * 0.15;
		vec3 c = tint * (0.85 + n);
		float above = wp.y - water_level;
		float wet = 1.0 - smoothstep(0.02, 0.1, above);
		c = mix(c, c * vec3(0.55, 0.6, 0.5) + vec3(0.0, 0.01, 0.0), smoothstep(0.05, -0.2, above) * 0.6);   // algae film under water
		ALBEDO = c * mix(1.0, 0.6, wet);
		ROUGHNESS = mix(0.85, 0.3, wet);
	}
}
