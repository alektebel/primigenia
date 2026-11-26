// Ground detail helpers, plain GLSL-style functions with no Terrain3D names: the game's terrain and water shaders can include this file unchanged.
// All numbers are starting values (docs/briefs/forest-real-2.md); the RTX run judges them.

// Caustics: tileable bright-line pattern (after Dave Hoskins' "tileable water caustic", public domain trig loop).
// p in metres / period, so the pattern repeats every `period` metres; returns ~0..1 (thin bright network).
float fr_caustics(vec2 wxz, float period, float t) {
	vec2 p = mod(wxz / period * 6.28318530718, 6.28318530718) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

// Caustic light on a bed: sun-lit, only where the water is shallow (fades from 0.1 m to 1.5 m), two scales so it never reads as one tile.
float fr_bed_caustics(vec2 wxz, float depth, float t, float sun_up) {
	float k = (1.0 - smoothstep(0.4, 1.5, depth)) * smoothstep(0.0, 0.12, depth);
	float c = fr_caustics(wxz, 2.7, t * 0.6) * 0.65 + fr_caustics(wxz + vec2(11.0, 3.0), 1.3, t * 0.9) * 0.45;
	return c * k * sun_up;
}

// Wet band at a waterline: out to `reach` metres from the water edge and `above` metres over it, noisy edge.
// height_over = terrain height - water level; slope = tan of the ground slope. Returns wetness 0..1.
float fr_wet(float height_over, float slope, float edge_noise, float above, float reach) {
	float band = above + reach * clamp(slope, 0.1, 1.2);
	return 1.0 - smoothstep(0.0, band, height_over + (edge_noise - 0.5) * 0.12);
}
// Wet ground: albedo x 0.6 and roughness - 0.35 at full wetness
vec3 fr_wet_albedo(vec3 albedo, float wet) { return albedo * mix(1.0, 0.6, wet); }
float fr_wet_roughness(float rough, float wet) { return clamp(rough - 0.35 * wet, 0.04, 1.0); }

// Contact darkening at the base of anything standing on the ground: 0.5 at the ground, 1 above `span` (fraction of height).
float fr_contact(float h01, float span) { return mix(0.5, 1.0, smoothstep(0.0, span, h01)); }
