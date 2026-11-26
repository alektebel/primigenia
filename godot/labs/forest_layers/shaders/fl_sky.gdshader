shader_type sky;
// Lab sky: painted gradient (display colours) + two cloud layers, optional stars and a rim glow, written in display space like the island sky.
#include "fl_look.gdshaderinc"
uniform vec3 zenith = vec3(0.13, 0.39, 0.84);
uniform vec3 mid = vec3(0.52, 0.70, 0.93);
uniform vec3 horizon = vec3(0.95, 0.84, 0.70);
uniform vec3 glow = vec3(1.0, 0.62, 0.3);
uniform float glow_k = 0.5;
uniform float cover = 0.6;
uniform vec3 cloud_lit = vec3(1.0, 0.99, 0.96);
uniform vec3 cloud_shade = vec3(0.30, 0.32, 0.50);
uniform float cloud_alt = 1800.0;
uniform float cloud_streak = 0.0;          // 0 round cumulus .. 1 wind-drawn streaks (the meadow reference)
uniform float stars = 0.0;
uniform float cloud_time = 0.0;

float chash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float cnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(chash(i), chash(i + vec2(1, 0)), f.x), mix(chash(i + vec2(0, 1)), chash(i + vec2(1, 1)), f.x), f.y);
}
float cfbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * cnoise(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 7.1;
		a *= 0.5;
	}
	return v;
}
float cov(vec2 xz) {
	vec2 q = (xz + vec2(40.0, 25.0) * cloud_time) / mix(1300.0, 1000.0, cloud_streak);
	q.y *= mix(1.0, 3.2, cloud_streak);           // streaks: stretch the noise along the wind
	q += 0.18 * vec2(cnoise(q * 0.7 + 11.0) - 0.5, cnoise(q * 0.7 + 23.0) - 0.5);
	float d = cfbm(q);
	float th = mix(0.72, 0.35, clamp(cover, 0.0, 1.0));
	return smoothstep(th, th + 0.2, d);
}
void sky() {
	vec3 n = EYEDIR;
	float h = max(n.y, 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.28, h));
	c = mix(c, zenith, smoothstep(0.2, 0.95, h));
	vec3 nd = n.y < 0.0 ? normalize(vec3(n.x, 0.0, n.z) + vec3(1e-6, 0.0, 0.0)) : n;
	float s = max(dot(nd, fl_sun_dir), 0.0);
	c += glow * pow(s, 7.0) * glow_k;
	c += vec3(1.0, 0.97, 0.9) * smoothstep(0.9988, 0.9995, max(dot(n, fl_sun_dir), 0.0)) * 3.0 * fl_sun_vis;
	if (stars > 0.0 && n.y > 0.0) {
		vec2 sp = n.xz / (n.y + 0.4) * 90.0;
		float st = step(0.9965, chash(floor(sp))) * smoothstep(0.1, 0.4, n.y);
		c += vec3(0.8, 0.9, 1.0) * st * stars;
	}
	if (!AT_CUBEMAP_PASS && n.y > 0.01 && cover > 0.01) {
		float t = (cloud_alt - POSITION.y) / n.y;
		vec2 xz = POSITION.xz + n.xz * t;
		float cv = cov(xz);
		float cv2 = cov(xz + fl_sun_dir.xz / max(fl_sun_dir.y, 0.15) * 160.0);
		float lit = clamp(0.55 + (cv2 - cv) * 1.9 + (1.0 - cv) * 0.3, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		cc += glow * pow(s, 5.0) * 0.3 * (1.0 - cv * 0.5);
		float a = cv * smoothstep(0.01, 0.16, n.y);
		c = mix(c, min(cc, vec3(1.0)), a * 0.95);
	}
#ifdef RENDERER_COMPATIBILITY
	COLOR = display_out(min(c, vec3(1.0)));
#else
	COLOR = srgb_decode(min(c, vec3(1.0)));   // Forward+: linear radiance, the Environment tonemaps
#endif
}
