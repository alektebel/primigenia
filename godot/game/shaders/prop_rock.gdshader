shader_type spatial;
render_mode cull_disabled;
// Boulders, scree and outcrops: the terrain's CC0 rock photos (textures/CREDITS.md) on three planes, with the photo's own relief, moss where rain lies and earth
// at the foot, so a rock belongs to the ground it stands on (valley-look: they were flat brown facets).
#include "res://game/shaders/screen_colour.gdshaderinc"
uniform sampler2DArray atlas : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.0;
global uniform vec3 ambient_color;   // the world's night fill (day_night.gd), 0 by day
const float RELIEF = 1.6;            // STARTING VALUES, judged on the stills
const vec3 MOSS = vec3(0.23, 0.33, 0.13);
const vec3 EARTH = vec3(0.27, 0.24, 0.16);
varying vec3 p;
varying vec3 n;
varying float foot;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p = wp / 1.7;
	n = MODEL_NORMAL_MATRIX * NORMAL;
	foot = wp.y - MODEL_MATRIX[3].y;
}
vec3 rock(vec3 q, vec3 w) {
	return texture(atlas, vec3(q.zy, layer)).rgb * w.x + texture(atlas, vec3(q.xz, layer)).rgb * w.y + texture(atlas, vec3(q.xy, layer)).rgb * w.z;
}
void fragment() {
	vec3 gn = normalize(n);
	vec3 w = pow(abs(gn), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	vec3 a = rock(p, w);
	vec3 big = rock(p * 0.23 + 0.31, w);
	const vec3 L = vec3(0.3, 0.59, 0.11);
	float h = dot(a, L);
	float hb = dot(big, L);
	// relief from the photo's brightness (screen-space slope, Mikkelsen 2010)
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 vn = normalize(NORMAL);
	vec3 r1 = cross(dy, vn);
	vec3 r2 = cross(vn, dx);
	float det = dot(dx, r1);
	float bump = RELIEF * 0.05 * (1.0 - smoothstep(12.0, 45.0, length(VERTEX)));
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * bump;
	NORMAL = normalize(max(abs(det), 1e-7) * vn - grad);
	vec3 c = a * 0.66 * mix(0.72, 1.28, smoothstep(0.25, 0.6, hb));
	float up = smoothstep(0.55, 1.15, gn.y + (hb - 0.4) * 2.0);
	c = mix(c, MOSS * (0.55 + 1.1 * h), up * 0.5);
	c = mix(c, EARTH * (0.5 + 1.1 * h), (1.0 - smoothstep(0.02, 0.35, foot + (hb - 0.4) * 0.5)) * 0.7);
	ALBEDO = from_screen(c);
	EMISSION = from_screen(c * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 38.0);   // as flora.gdshader's night fill, stronger: rock was a black hole in the moonlit meadow
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
