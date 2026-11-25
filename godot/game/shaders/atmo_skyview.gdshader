shader_type canvas_item;
render_mode blend_disabled;
// Sky-view LUT (Hillaire 2020 5.3): one texel per view direction around the camera, unit sun illuminance, no sun disc.
//   x = UV.x is the azimuth away from the sun, phi = x * pi (the sky is mirror symmetric about the sun's vertical plane);
//   y = UV.y is v = sqrt(l / M) with l the elevation above the tangent ray (the horizon) and M = pi/2 - horizon dip. v = 0 is the horizon,
//   so the texels crowd around it. Rays below the horizon are clamped to it (the sea and the far plane cover them).
// Radiance (not display) values in an RGBA16F target; the sky shader applies the sun tint, sky_ev and the tone map.
#include "res://game/shaders/atmo.gdshaderinc"
uniform float cam_km = 0.01;     // observer height above the ground, km
uniform float sun_el = 0.1;      // true sun elevation, rad
uniform vec3 sun_E = vec3(1.0);  // sun illuminance tint (the sun warmth knob); 1 = neutral
const int STEPS = 32;

void fragment() {
	float r0 = atmo_rg + cam_km;
	float el_h = atmo_horizon_el(cam_km);
	float M = PI * 0.5 - el_h;
	float v = UV.y;
	float el = el_h + M * v * v;
	float phi = UV.x * PI;
	vec3 dir = vec3(cos(el) * cos(phi), sin(el), cos(el) * sin(phi));
	vec3 sunl = vec3(cos(sun_el), sin(sun_el), 0.0);
	float cos_t = dot(dir, sunl);
	float pr = 3.0 * (1.0 + cos_t * cos_t) / (16.0 * PI);
	float g = atmo_mie_g;
	float pm = 3.0 / (8.0 * PI) * (1.0 - g * g) * (1.0 + cos_t * cos_t) / ((2.0 + g * g) * pow(max(1.0 + g * g - 2.0 * g * cos_t, 1e-4), 1.5));
	vec3 p0 = vec3(0.0, r0, 0.0);
	float b = r0 * dir.y;
	float tmax = -b + sqrt(max(b * b - (r0 * r0 - atmo_rt * atmo_rt), 0.0));
	vec3 L = vec3(0.0);
	vec3 thr = vec3(1.0);
	float t_prev = 0.0;
	for (int s = 0; s < STEPS; s++) {
		float f = float(s + 1) / float(STEPS);
		float t_next = tmax * f * f;        // quadratic spacing: fine near the camera where the air is thick
		float dt = t_next - t_prev;
		float tm = 0.5 * (t_next + t_prev);
		t_prev = t_next;
		vec3 pos = p0 + dir * tm;
		float r = length(pos);
		float h = max(r - atmo_rg, 0.0);
		float dR = exp(-h / atmo_ray_h);
		float dM = exp(-h / atmo_mie_h);
		float dO = max(0.0, 1.0 - abs(h - atmo_oz_c) / atmo_oz_w);
		vec3 sR = atmo_ray * dR;
		float sM = atmo_mie_s * dM;
		vec3 ext = sR + vec3(sM + atmo_mie_a * dM) + atmo_oz * dO;
		vec3 step_t = exp(-ext * dt);
		float mu_s = dot(pos / r, sunl);
		float shadow = (mu_s < 0.0 && r * r * (mu_s * mu_s - 1.0) + atmo_rg * atmo_rg >= 0.0) ? 0.0 : 1.0;   // the planet blocks the sun
		vec3 S = atmo_T(r, mu_s) * shadow * (sR * pr + vec3(sM * pm)) + atmo_Ms(r, mu_s) * (sR + vec3(sM));
		L += thr * (S - S * step_t) / max(ext, vec3(1e-9));
		thr *= step_t;
	}
	COLOR = vec4(L * sun_E, 1.0);
}
