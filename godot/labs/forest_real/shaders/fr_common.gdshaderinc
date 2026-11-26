// Shared helpers: dithered distance LOD cross-fade (per instance, no popping) and wind.
uniform float lod_in_start = 0.0;
uniform float lod_in_end = 0.0;
uniform float lod_out_start = 100000.0;
uniform float lod_out_end = 100001.0;
uniform vec2 wind_dir = vec2(0.9, 0.35);
uniform float wind_speed = 1.0;

float fr_ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
float fr_lod_vis(float d) {
	float vin = (lod_in_end > lod_in_start) ? smoothstep(lod_in_start, lod_in_end, d) : 1.0;
	return vin * (1.0 - smoothstep(lod_out_start, lod_out_end, d));
}
float fr_hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
// two travelling sine waves modulated by a slow gust field, -1..1
float fr_wind(vec3 wpos, float t) {
	float w = sin(t * 1.7 * wind_speed + wpos.x * 0.35 + wpos.z * 0.22) * 0.6 + sin(t * 2.9 * wind_speed + wpos.x * 0.8 + wpos.z * 0.7) * 0.4;
	float gust = 0.5 + 0.5 * sin(t * 0.45 * wind_speed + dot(wpos.xz, wind_dir) * 0.045);
	return w * (0.45 + 0.55 * gust);
}
