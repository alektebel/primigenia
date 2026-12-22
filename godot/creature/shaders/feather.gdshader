shader_type spatial;
// Feathers of our wings (wing_looks.gd). Opaque, two-sided, matte. Vertex colour: r = toward the second skin colour,
// g = toward the belly colour, b = brightness. UV.x -1..1 across the vane (the shaft at 0), UV.y 0..1 to the tip.
render_mode cull_disabled;

uniform vec3 cA : source_color = vec3(0.533);
uniform vec3 cB : source_color = vec3(0.267);
uniform vec3 cC : source_color = vec3(0.8);
uniform float uWet = 0.3;
global uniform float moon_k;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 sk = mix(cA, cB, COLOR.r);
	sk = mix(sk, cC, COLOR.g);
	sk *= COLOR.b;
	float shaft = 1.0 - smoothstep(0.02, 0.09, abs(UV.x));
	// barbs: fine slanted stripes off the shaft, faded out where they would shimmer
	float k = UV.y * 46.0 - abs(UV.x) * 7.0;
	float barb = 0.5 + 0.5 * sin(k * 6.2831);
	float fade = 1.0 - smoothstep(0.15, 0.5, fwidth(k));
	sk *= 1.0 - 0.12 * barb * fade;
	sk = mix(sk, sk * 1.5 + vec3(0.03), shaft * 0.55);
	sk *= 1.0 - 0.3 * smoothstep(0.62, 1.0, abs(UV.x));   // each blade's edge, so the rows read
	sk = mix(sk, cC, 0.34 * smoothstep(0.84, 0.95, UV.y) * (1.0 - smoothstep(0.55, 0.75, COLOR.r)));   // a pale tip on the body feathers, not on the dark flight feathers
	ALBEDO = sk;
	ROUGHNESS = mix(0.86, 0.55, uWet);
	SPECULAR = 0.12;
	METALLIC = 0.0;
	EMISSION = sk * (0.05 + 0.2 * moon_k);
}
