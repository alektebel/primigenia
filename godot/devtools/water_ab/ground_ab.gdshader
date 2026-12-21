shader_type spatial;
// Ground of the water A/B scene (devtools/water_ab): meadow, dirt on slopes, mud and a wet band at the shore, silt and pebbles on the
// bed. Engine-lit in both renderers (like the creatures). Not a game shader: the game's terrain keeps its own.
uniform float water_level = 0.0;
uniform float wind = 0.0;

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.03 + 7.1) * 0.25 + vnoise(p * 4.1 + 3.3) * 0.125 + vnoise(p * 8.3 + 1.7) * 0.0625;
}

// Pebbles: cells with a round stone in some of them.
float pebbles(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	vec2 o = vec2(hash(i), hash(i + 17.0)) - 0.5;
	float r = 0.18 + 0.2 * hash(i + 5.0);
	return (hash(i + 3.0) > 0.45 ? 1.0 : 0.0) * (1.0 - smoothstep(r * 0.75, r, length(f - o * 0.4)));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 q = wp.xz;
	float slope = 1.0 - wn.y;
	float n1 = fbm(q * 0.35);
	float n2 = mix(fbm(q * 2.7), 0.5, smoothstep(0.25, 0.8, fwidth(q.x * 2.7) + fwidth(q.y * 2.7)));   // fades out before it aliases
	vec3 meadow = mix(vec3(0.08, 0.14, 0.04), vec3(0.15, 0.20, 0.07), n1) * mix(0.8, 1.15, n2);
	vec3 dirt = mix(vec3(0.22, 0.17, 0.11), vec3(0.30, 0.23, 0.15), n2);
	vec3 mud = mix(vec3(0.12, 0.095, 0.07), vec3(0.17, 0.14, 0.10), n2);
	vec3 silt = mix(vec3(0.34, 0.30, 0.22), vec3(0.26, 0.23, 0.17), n1);   // sandy silt: a pond bed that reads through clear water
	float above = wp.y - water_level;
	vec3 c = mix(meadow, dirt, smoothstep(0.12, 0.3, slope + (n2 - 0.5) * 0.15));
	// the bank: bare mud within ~0.35 m above the water, darker and glossier (wet) within the lapping band
	c = mix(mud, c, smoothstep(0.12, 0.38 + n1 * 0.2, above));
	float lap = 0.05 + 0.025 * sin(TIME * 1.1 + q.x * 0.7) + 0.015 * sin(TIME * 0.7 - q.y * 0.9);
	float wet = 1.0 - smoothstep(lap, lap + 0.12, above);
	// the bed: silt with pebbles in the shallows
	float peb = pebbles(q * 7.0) * smoothstep(-0.9, -0.05, above) * (1.0 - smoothstep(0.3, 0.9, fwidth(q.x * 7.0)));
	vec3 bed = mix(silt, vec3(0.30, 0.28, 0.25) * mix(0.7, 1.2, hash(floor(q * 7.0))), peb);
	c = mix(c, bed, 1.0 - smoothstep(-0.12, 0.02, above));
	c *= mix(1.0, above > 0.0 ? 0.55 : 0.75, wet);   // wet soil darkens; under water the bed is already wet sand
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.35, wet * step(0.0, above));
	SPECULAR = 0.4;
}
