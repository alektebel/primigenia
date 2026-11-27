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
	return mix(ts_lin(vec3(0.36, 0.70, 0.26)), ts_lin(vec3(0.74, 0.96, 0.34)), t);
}
// Brush streaks near the camera: soft lighter/darker strokes long in the wind direction (ground only; blades give the rest).
float ts_streak(vec2 p, float dist) {
	vec2 q = vec2(dot(p, vec2(0.92, 0.38)), dot(p, vec2(-0.38, 0.92)));
	float s = ts_vn(q * vec2(0.9, 3.2)) * 0.6 + ts_vn(q * vec2(2.4, 8.0) + 5.0) * 0.4;
	return 1.0 + (s - 0.5) * 0.34 * (1.0 - smoothstep(6.0, 45.0, dist));
}
