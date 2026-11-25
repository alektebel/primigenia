// Hillaire 2020 sky: the shared model constants and the LUT lookups (docs/plans/island-realism.md part V, step H2).
// Units: kilometres and 1/km. The uniforms are set by game/island/atmosphere.gd from CporeAtmosphere.params_canon() (never edit the defaults here).
// The transmittance and multiple-scattering LUTs are FORMAT_RGBAF images built on the CPU (godot/extension/atmosphere.cpp).
uniform sampler2D atmo_trans : filter_linear, repeat_disable;
uniform sampler2D atmo_ms : filter_linear, repeat_disable;
uniform float atmo_rg = 6614.0;
uniform float atmo_rt = 6714.0;
uniform vec3 atmo_ray = vec3(9.2832e-3, 21.6928e-3, 52.96e-3);
uniform float atmo_ray_h = 7.6;
uniform float atmo_mie_s = 5.994e-3;
uniform float atmo_mie_a = 6.6e-3;
uniform float atmo_mie_h = 1.2;
uniform float atmo_mie_g = 0.8;
uniform vec3 atmo_oz = vec3(0.65e-3, 1.881e-3, 0.085e-3);
uniform float atmo_oz_c = 25.0;
uniform float atmo_oz_w = 15.0;

// Transmittance from radius r (km from the planet centre) along cos(zenith) mu to the top of the atmosphere (Bruneton and Neyret 2008, 4).
vec3 atmo_T(float r, float mu) {
	float H = sqrt(atmo_rt * atmo_rt - atmo_rg * atmo_rg);
	float rho = sqrt(max(r * r - atmo_rg * atmo_rg, 0.0));
	float disc = r * r * (mu * mu - 1.0) + atmo_rt * atmo_rt;
	float d = -r * mu + sqrt(max(disc, 0.0));
	float dmin = atmo_rt - r;
	float dmax = rho + H;
	float xmu = clamp((d - dmin) / max(dmax - dmin, 1e-4), 0.0, 1.0);
	float xr = clamp(rho / H, 0.0, 1.0);
	return texture(atmo_trans, vec2((xmu * 255.0 + 0.5) / 256.0, (xr * 63.0 + 0.5) / 64.0)).rgb;
}

// Psi_ms for unit sun illuminance (without the sigma_s factor of eq. 11); u = 0.5 + 0.5 cos(sun zenith), v = height fraction.
vec3 atmo_Ms(float r, float mu_s) {
	float u = clamp(0.5 + 0.5 * mu_s, 0.0, 1.0);
	float v = clamp((r - atmo_rg) / (atmo_rt - atmo_rg), 0.0, 1.0);
	return texture(atmo_ms, vec2((u * 31.0 + 0.5) / 32.0, (v * 31.0 + 0.5) / 32.0)).rgb;
}

// Horizon dip of an observer at height cam_km: the elevation (rad, <= 0) of the tangent ray.
float atmo_horizon_el(float cam_km) {
	return -acos(clamp(atmo_rg / (atmo_rg + cam_km), 0.0, 1.0));
}
