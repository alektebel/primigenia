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
uniform vec3 atmo_sun = vec3(0.0, 1.0, 0.0);   // the LAND sun direction (the terrain light: art arc with the 5 degree floor): the disc is drawn here
uniform float atmo_sun_mu = 1.0;     // sin(true sun elevation): the sun colour (transmittance) and the disc fade use the true elevation, not the floored one
uniform float atmo_sat = 1.0;        // display saturation after the tone map (artistic; 1 = as tone mapped)
uniform float atmo_cam_km = 0.01;    // the camera height the LUT was rendered for
uniform vec3 atmo_E = vec3(1.0);     // sun tint (warmth knob)
uniform float atmo_sun_rad = 0.02;   // angular radius of the disc, rad (1.15 deg: ARTISTIC, 4.3x the real 0.267 deg; the painted disc is ~2.5 deg; round 1 had 0.6 deg and vanished)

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
	edge *= smoothstep(-0.035, 0.0087, atmo_sun_mu);   // the disc sets with the TRUE sun (-2 .. +0.5 deg) while the land light holds at 5 deg
	if (edge > 0.0 && asin(clamp(atmo_sun.y, -1.0, 1.0)) > el_h) {
		float mu = sqrt(max(1.0 - pow(ang / atmo_sun_rad, 2.0), 0.0));
		float limb = (1.0 - 0.6 * (1.0 - mu)) / (1.0 - 0.6 / 3.0);
		L += atmo_E * atmo_T(r0, atmo_sun_mu) * limb * edge / (PI * atmo_sun_rad * atmo_sun_rad);
	}
	vec3 t = tm(L * atmo_ev);
	float lum = dot(t, vec3(0.2126, 0.7152, 0.0722));
	return srgb_encode(max(vec3(lum) + atmo_sat * (t - lum), vec3(0.0)));
}

// Clouds over the real sky (A111): the lit side takes the sun colour that reaches the cloud layer (the same transmittance LUT as the sky),
// relative to the noon sun at the same height, so noon is the painted white and a low sun turns them gold or pink from the LUT's own
// numbers; the shaded side is the sky's zenith colour lifted toward the lit side. Display space like the painted colours.
vec3 real_cloud_lit(vec3 painted_lit) {
	float r_c = atmo_rg + CLOUD_ALT * 0.001;
	vec3 tc = atmo_E * atmo_T(r_c, max(atmo_sun_mu, 0.0));
	vec3 tn = atmo_T(r_c, 0.62);   // sin(38 deg): the day's highest sun
	vec3 rel = clamp(tc / max(tn, vec3(1e-4)), 0.0, 1.0);
	float dim = mix(0.85, 1.0, smoothstep(0.0, 0.34, atmo_sun_mu));   // the lit side dims with the sun's height (sin 20 deg = 0.34)
	return min(vec3(1.0, 0.99, 0.97) * rel * dim * 1.25, vec3(1.0));
}
vec3 real_cloud_shade(vec3 lit) {
	return mix(real_sky_display(vec3(0.0, 1.0, 0.0)) * 0.8 + 0.2, lit * 0.5 + 0.2, 0.35);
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
		vec3 cl_lit = cloud_lit_color();
		vec3 cl_shade = cloud_shade_color();
		if (atmo_w > 0.0) {
			vec3 rl = real_cloud_lit(cl_lit);
			cl_lit = mix(cl_lit, rl, atmo_w);
			cl_shade = mix(cl_shade, real_cloud_shade(rl), atmo_w);
		}
		float horizon_fade = smoothstep(0.01, 0.16, n.y);
		float t = (CLOUD_ALT - POSITION.y) / n.y;
		if (t > 0.0) {
			vec2 xz = POSITION.xz + n.xz * t;
			float cov = cloud_cov(xz, true);
			float cov2 = cloud_cov(xz + sun_dir.xz / max(sun_dir.y, 0.1) * 160.0, false);   // thickness toward the sun
			float lit = clamp(0.62 + (cov2 - cov) * 1.8 + (1.0 - cov) * 0.25, 0.0, 1.0);
			vec3 cc = mix(cl_shade, cl_lit, lit);
			cc += sky_glow * pow(s, 5.0) * 0.35 * (1.0 - cov * 0.5);   // silver lining toward the sun
			float a = cov * horizon_fade;
			cc *= mix(vec3(0.10, 0.14, 0.24), vec3(1.0), sun_vis);   // moonlit clouds
			c = mix(c, min(cc, vec3(1.0)), a * 0.94);
		}
		float t2 = (CIRRUS_ALT - POSITION.y) / n.y;
		if (t2 > 0.0) {
			vec2 xz2 = (POSITION.xz + n.xz * t2 - CLOUD_WIND * 2.0 * cloud_time) / vec2(5200.0, 1500.0);
			float ci = smoothstep(0.55, 0.9, cl_noise(xz2) * 0.6 + cl_noise(xz2 * 2.7 + 4.0) * 0.4) * mix(0.15, 0.6, clamp(cloud_cover, 0.0, 1.0));
			c = mix(c, cl_lit * mix(vec3(0.10, 0.14, 0.24), vec3(1.0), sun_vis), ci * horizon_fade * 0.5);
		}
	}
	COLOR = display_out(min(c, vec3(1.0)));
}
