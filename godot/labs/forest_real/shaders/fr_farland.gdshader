shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Terrain beyond the 1 km square, seen from the air: vertex colour (forest / rock by slope and altitude) times a procedural canopy pattern
// (tree-crown sized blobs with hue jitter and the odd red/brown crown) that fades out with distance so it never moires.
varying vec3 v_wpos;
varying vec3 v_col;
float h12(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR.rgb;
}
void fragment() {
	float d = length(v_wpos - CAMERA_POSITION_WORLD);
	float k = 1.0 - smoothstep(500.0, 3500.0, d);
	vec2 p = v_wpos.xz;
	float crown = vn(p * 0.16) * 0.6 + vn(p * 0.45) * 0.4;
	vec2 cell = floor(p * 0.09);
	float r = h12(cell);
	vec3 hue = vec3(1.0);
	if (r < 0.06) { hue = vec3(2.2, 0.9, 0.5); }
	else if (r < 0.2) { hue = vec3(1.35, 1.2, 0.6); }
	else { hue = vec3(0.85 + r * 0.3, 1.0, 0.8 + r * 0.2); }
	float shade = mix(1.0, 0.25 + 1.5 * crown, k);
	vec3 col = v_col * mix(vec3(1.0), hue, k * step(v_col.r * 1.3, v_col.g)) * shade;
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
