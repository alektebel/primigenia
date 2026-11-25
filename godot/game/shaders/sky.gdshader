shader_type sky;
// Hero sky dome (palette C): written in display space, so it goes through display_out().
#include "res://game/shaders/look.gdshaderinc"
const vec3 SKY_HZ = vec3(0.95, 0.84, 0.70);
const vec3 SKY_MID = vec3(0.52, 0.70, 0.93);
const vec3 SKY_TOP = vec3(0.13, 0.39, 0.84);
const vec3 SKY_GLOW = vec3(1.0, 0.62, 0.3);
// H2, the real sky: the sky-view LUT (atmo_skyview, rendered by game/island/atmosphere.gd) replaces the painted gradient, glow and sun
// disc while atmo_w > 0 (0 = painted, the default; 1 = real). Clouds and the night layers are drawn the same way on both.
#include "res://game/shaders/atmo.gdshaderinc"
uniform sampler2D atmo_skyview : filter_linear, repeat_disable;
uniform float atmo_w = 0.0;          // 0..1: weight of the real sky (the island fades it out as the sun sets: night stays painted)
uniform float atmo_ev = 1.0;         // sky_ev: exposure applied to the radiance (sun illuminance 1) before tm()
uniform vec3 atmo_sun = vec3(0.0, 1.0, 0.0);   // true sun direction (the art arc without the 5 degree floor)
uniform float atmo_cam_km = 0.01;    // the camera height the LUT was rendered for
uniform vec3 atmo_E = vec3(1.0);     // sun tint (warmth knob)
uniform float atmo_sun_rad = 0.0105; // angular radius of the disc, rad (0.6 deg, a stylised 2x the real 0.267 deg)

vec3 real_sky_display(vec3 n) {
	float el_h = atmo_horizon_el(atmo_cam_km);
	float M = PI * 0.5 - el_h;
	float l = max(asin(clamp(n.y, -1.0, 1.0)) - el_h, 0.0);
	vec2 nh = normalize(n.xz + vec2(1e-6, 0.0));
	vec2 sh = normalize(atmo_sun.xz + vec2(1e-6, 0.0));
	float phi = acos(clamp(dot(nh, sh), -1.0, 1.0));
	vec3 L = texture(atmo_skyview, vec2(phi / PI, sqrt(l / M))).rgb;
	// Sun disc, composited after the LUT (paper 5.3) with limb darkening; E = 1 so L_disc = T / (pi rho^2) for the whole disc.
	float r0 = atmo_rg + atmo_cam_km;
	float ang = acos(clamp(dot(n, atmo_sun), -1.0, 1.0));
	float edge = 1.0 - smoothstep(0.85, 1.0, ang / atmo_sun_rad);
	if (edge > 0.0 && asin(clamp(atmo_sun.y, -1.0, 1.0)) > el_h) {
		float mu = sqrt(max(1.0 - pow(ang / atmo_sun_rad, 2.0), 0.0));
		float limb = (1.0 - 0.6 * (1.0 - mu)) / (1.0 - 0.6 / 3.0);
		L += atmo_E * atmo_T(r0, atmo_sun.y) * limb * edge / (PI * atmo_sun_rad * atmo_sun_rad);
	}
	return srgb_encode(tm(L * atmo_ev));
}
void sky() {
	vec3 n = EYEDIR;
	float h = max(n.y, 0.0);
	vec3 c = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.28, h));
	c = mix(c, sky_zenith, smoothstep(0.2, 0.95, h));
	// Below the horizon the sea (cut by the far plane) has faded into the horizon colour: same glow, no gradient.
	vec3 nd = n.y < 0.0 ? normalize(vec3(n.x, 0.0, n.z) + vec3(1e-6, 0.0, 0.0)) : n;
	float s = max(dot(nd, sun_dir), 0.0);
	c += (sky_glow * pow(s, 7.0) * 0.55 + vec3(1.0, 0.97, 0.9) * smoothstep(0.9988, 0.9995, s) * 3.0 * sun_vis) * (1.0 - atmo_w);
	if (atmo_w > 0.0) {
		c = mix(c, real_sky_display(n), atmo_w);
	}
	// Clouds (not in the reflection cube pass: nothing there reads them). Intersect the view ray with the layer from the camera, so the
	// clouds hold still in the world, move with the wind and show perspective.
	if (!AT_CUBEMAP_PASS && n.y > 0.01) {
		float horizon_fade = smoothstep(0.01, 0.16, n.y);
		float t = (CLOUD_ALT - POSITION.y) / n.y;
		if (t > 0.0) {
			vec2 xz = POSITION.xz + n.xz * t;
			float cov = cloud_cov(xz, true);
			float cov2 = cloud_cov(xz + sun_dir.xz / max(sun_dir.y, 0.1) * 160.0, false);   // thickness toward the sun
			float lit = clamp(0.62 + (cov2 - cov) * 1.8 + (1.0 - cov) * 0.25, 0.0, 1.0);
			vec3 cc = mix(cloud_shade_color(), cloud_lit_color(), lit);
			cc += sky_glow * pow(s, 5.0) * 0.35 * (1.0 - cov * 0.5);   // silver lining toward the sun
			float a = cov * horizon_fade;
			cc *= mix(vec3(0.10, 0.14, 0.24), vec3(1.0), sun_vis);   // moonlit clouds
			c = mix(c, min(cc, vec3(1.0)), a * 0.94);
		}
		float t2 = (CIRRUS_ALT - POSITION.y) / n.y;
		if (t2 > 0.0) {
			vec2 xz2 = (POSITION.xz + n.xz * t2 - CLOUD_WIND * 2.0 * cloud_time) / vec2(5200.0, 1500.0);
			float ci = smoothstep(0.55, 0.9, cl_noise(xz2) * 0.6 + cl_noise(xz2 * 2.7 + 4.0) * 0.4) * mix(0.15, 0.6, clamp(cloud_cover, 0.0, 1.0));
			c = mix(c, cloud_lit_color() * mix(vec3(0.10, 0.14, 0.24), vec3(1.0), sun_vis), ci * horizon_fade * 0.5);
		}
	}
	COLOR = display_out(min(c, vec3(1.0)));
}
