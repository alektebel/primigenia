// The painted meadow colour, a function of world xz only: ground and blade roots both call it, so they are one surface.
// Display colours (sRGB), converted to linear. Starting values for WL-T1 from the reel's grass (sun #A6DE5E, grass #73BE62).
float ts_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ts_vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ts_h(i), ts_h(i + vec2(1.0, 0.0)), f.x), mix(ts_h(i + vec2(0.0, 1.0)), ts_h(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 ts_lin(vec3 c) { return pow(c, vec3(2.2)); }
// 0 dark band .. 1 sun patch: broad drifting bands (long in the wind direction) plus smaller patches
float ts_band(vec2 p) {
	vec2 q = vec2(dot(p, vec2(0.92, 0.38)), dot(p, vec2(-0.38, 0.92)));
	return clamp(ts_vn(q * vec2(0.018, 0.05)) * 0.55 + ts_vn(q * vec2(0.06, 0.11) + 7.0) * 0.30 + ts_vn(p * 0.35 + 3.0) * 0.15, 0.0, 1.0);
}
vec3 ts_carpet(vec2 p) {
	float t = smoothstep(0.25, 0.75, ts_band(p));
	return mix(ts_lin(vec3(0.30, 0.66, 0.27)), ts_lin(vec3(0.60, 0.90, 0.32)), t);
}
// Painted blade strokes near the camera: pointed lighter tips and darker undersides, clustered into soft tufts (ground only).
// Each stroke is a lens pointed at one end, long in the wind direction; two layers at different scales.
float ts_blade(vec2 q, vec2 scale, float seed) {
	vec2 g = q * scale;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h1 = ts_h(id + seed), h2 = ts_h(id * 1.7 + seed + 4.0);
	f.x += (h1 - 0.5) * 0.5;
	float along = f.y + 0.5 - h2 * 0.2;           // 0 base .. 1 tip
	float width = 0.17 * pow(clamp(1.0 - along, 0.0, 1.0), 0.8) * smoothstep(0.0, 0.12, along);
	return step(abs(f.x), width) * step(0.0, along) * step(along, 1.0) * step(0.25, h1);
}
vec3 ts_strokes(vec3 col, vec2 p, float dist) {
	vec2 q = vec2(dot(p, vec2(0.92, 0.38)), dot(p, vec2(-0.38, 0.92)));
	float near = 1.0 - smoothstep(8.0, 55.0, dist);
	float tuft = smoothstep(0.35, 0.70, ts_vn(p * 0.9 + 11.0));
	float a = ts_blade(q, vec2(7.0, 2.4), 1.0) * (0.5 + 0.5 * tuft);
	float b = ts_blade(q + vec2(0.07, 0.2), vec2(11.0, 3.6), 5.0) * tuft;
	float dark = ts_blade(q + vec2(0.31, 0.11), vec2(5.0, 1.8), 9.0) * 0.6;
	col = mix(col, col * vec3(0.58, 0.72, 0.62), dark * near * 0.55);
	col = mix(col, col * vec3(1.32, 1.16, 0.74), clamp(a + b, 0.0, 1.0) * near * 0.85);
	// broad cloud-shadow-like patches, 30 to 70 m
	float patch_ = ts_vn(p * 0.022 + 20.0) * 0.6 + ts_vn(p * 0.05 + 2.0) * 0.4;
	return col * mix(0.80, 1.18, smoothstep(0.3, 0.7, patch_));
}
