shader_type spatial;
#ifdef RENDERER_COMPATIBILITY
render_mode ambient_light_disabled, specular_disabled, cull_back;
#else
render_mode cull_back;
#endif
#define WORLD_LIT
#include "fl_look.gdshaderinc"
// Ground of the lab. The rule map (R canopy, G moisture, B stream bed / rock, A meadow) picks the layer; beyond `mass.x` metres the
// canopy turns into a painted mass of crowns (cellular crowns 7 m and 3 m, hue jitter, sparse red/brown, dome shading), so a forest
// seen from the air reads as one textured mass even where there are no tree instances.
uniform sampler2D rule_map : filter_linear, repeat_disable;
uniform float map_half = 800.0;
uniform vec2 mass = vec2(250.0, 420.0);      // distance where the painted crowns start to show / are complete
uniform float mass_strength = 1.0;
uniform float layers = 1.0;                  // 1 rule-based layers (litter, moss, wet), 0 today's flat floor
uniform vec3 meadow_a : source_color = vec3(0.30, 0.34, 0.05);
uniform vec3 meadow_b : source_color = vec3(0.42, 0.40, 0.07);
uniform vec3 litter_col : source_color = vec3(0.12, 0.085, 0.05);
uniform vec3 moss_col : source_color = vec3(0.07, 0.15, 0.04);
uniform float tint_red = 0.1;                // share of red / brown crowns in the painted mass
uniform float crown_broad = 1.0;             // 1 broadleaf palette, 0 conifer palette
uniform vec3 night_rim = vec3(-1.0, 60.0, 1.0);   // x altitude (m) above which the low sun still lights the ground (-1 off), y soft band, z strength
varying vec3 wp;
varying vec3 nrm;

void vertex() {
	wp = VERTEX;
	nrm = NORMAL;
}

// Painted crowns: returns linear colour. p in metres.
vec3 crown_mass(vec2 p, float dist, vec3 n) {
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	float contrast = 1.0 - 0.55 * smoothstep(600.0, 2400.0, dist);
	for (int s = 0; s < 2; s++) {
		float cs = s == 0 ? 7.5 : 3.4;
		vec2 q = p / cs + float(s) * 11.7;
		vec2 i = floor(q);
		vec2 f = fract(q);
		float md = 9.0;
		vec2 mid = vec2(0.0);
		vec2 mr = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 g = vec2(float(x), float(y));
				vec2 o = vec2(hash21(i + g), hash21(i + g + 17.3));
				vec2 r = g + o * 0.8 + 0.1 - f;
				float dd = dot(r, r);
				if (dd < md) {
					md = dd;
					mid = i + g;
					mr = r;
				}
			}
		}
		float cd = sqrt(md);
		float h1 = hash21(mid + 3.1);
		float h2 = hash21(mid + 9.7);
		float drift = vnoise(p * 0.012 + 4.0);
		vec3 leaf_lo = crown_broad > 0.5 ? vec3(0.030, 0.085, 0.024) : vec3(0.018, 0.058, 0.030);
		vec3 leaf_hi = crown_broad > 0.5 ? vec3(0.125, 0.245, 0.060) : vec3(0.050, 0.135, 0.055);
		vec3 c = mix(leaf_lo, leaf_hi, clamp(h1 * 0.7 + drift * 0.5, 0.0, 1.0));
		c = mix(c, vec3(0.19, 0.20, 0.045), smoothstep(0.65, 1.0, drift) * 0.7);            // yellow-green stands
		vec3 red = mix(vec3(0.20, 0.050, 0.030), vec3(0.17, 0.10, 0.04), h1);                 // red / brown crowns
		c = mix(c, red, step(1.0 - tint_red, h2) * 0.9);
		float dome = 1.0 - smoothstep(0.0, 0.66, cd);
		float side = dot(normalize(mr + 1e-4), normalize(fl_sun_dir.xz + 1e-4)) * -0.5 + 0.5;
		float shade = mix(0.38, 1.18, dome * 0.8 + side * 0.25 * dome);
		c *= mix(1.0, shade, contrast);
		float w = s == 0 ? 1.0 : 0.55;
		acc += c * w;
		wsum += w;
	}
	return acc / wsum;
}

void fragment() {
	vec2 uv = (wp.xz + vec2(map_half)) / (2.0 * map_half);
	vec4 rm = texture(rule_map, clamp(uv, vec2(0.001), vec2(0.999)));
	float dist = distance(wp, CAMERA_POSITION_WORLD);
	float canopy = rm.r;
	float moist = rm.g;
	float bed = rm.b;
	float meadow = rm.a;
	// Out of the map the forest follows altitude only.
	float outside = smoothstep(map_half * 0.97, map_half, max(abs(wp.x), abs(wp.z)));
	float treeline = 1.0 - smoothstep(420.0, 560.0, wp.y);
	canopy = mix(canopy, treeline * 0.95, outside);
	float slope = 1.0 - nrm.y;
	// meadow grass colour
	float n1 = vnoise(wp.xz * 0.045);
	float n2 = vnoise(wp.xz * 0.2 + 8.0);
	float n3 = vnoise(wp.xz * 0.9 + 3.0);
	vec3 grass = mix(meadow_a, meadow_b, clamp(n1 * 0.9 + n2 * 0.4, 0.0, 1.0)) * (0.8 + 0.3 * n3);
	// forest floor: needle / leaf litter, moss where wet, bare patches
	vec3 floor_c = litter_col * (0.7 + 0.6 * n2) * (0.8 + 0.4 * n3);
	if (layers > 0.5) {
		floor_c = mix(floor_c, moss_col * (0.8 + 0.5 * n2), smoothstep(0.35, 0.8, moist) * 0.85);
		floor_c = mix(floor_c, vec3(0.20, 0.15, 0.09) * (0.8 + 0.4 * n3), smoothstep(0.62, 0.9, n1) * 0.4 * (1.0 - moist));   // bare soil
	} else {
		floor_c = mix(vec3(0.07, 0.13, 0.04), floor_c, 0.4) * (0.8 + 0.4 * n2);   // today: grass-like floor everywhere
	}
	vec3 rock = mix(vec3(0.10, 0.095, 0.085), vec3(0.20, 0.17, 0.13), n2) * (0.8 + 0.4 * n3);
	vec3 alpine = mix(vec3(0.12, 0.13, 0.07), rock, smoothstep(0.1, 0.3, slope));
	vec3 col = mix(floor_c, grass, clamp(meadow, 0.0, 1.0) * (1.0 - canopy));
	col = mix(col, rock, clamp(bed, 0.0, 1.0) * 0.85);
	col = mix(col, alpine, (1.0 - treeline) * smoothstep(0.0, 1.0, wp.y / 600.0) * (1.0 - canopy * 0.5));
	// the painted crown mass: distance gated, strong on the hills
	float m = smoothstep(mass.x, mass.y, dist) * canopy * mass_strength;
	if (m > 0.001) {
		col = mix(col, crown_mass(wp.xz, dist, nrm), clamp(m, 0.0, 1.0));
	}
	vec3 base_col = col;
	// sun
	float ndl = clamp(dot(normalize(nrm), fl_sun_dir), 0.0, 1.0);
	float ramp = 0.52 + 0.48 * smoothstep(0.05, 0.7, ndl);
	col *= ramp * mix(vec3(0.9, 0.95, 1.1), vec3(1.1, 1.03, 0.9), ndl);
	if (night_rim.x > 0.0) {
		// the sun is below the valley's horizon but still lights the highest summit: a warm rim on the slopes that face it
		float rl = smoothstep(night_rim.x, night_rim.x + night_rim.y, wp.y) * pow(clamp(dot(normalize(nrm), fl_sun_dir) * 0.6 + 0.5, 0.0, 1.0), 2.0);
		col += vec3(0.9, 0.55, 0.38) * rl * night_rim.z / max(fl_sun_color, vec3(0.05));
	}
	ALBEDO = FL_OUT(col, base_col);
	ROUGHNESS = 0.95;
}
