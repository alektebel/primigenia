// Look of the approved hero (palette C "Current+", G63) ported to Godot's pipeline.
// The hero (three.js r128) tone-maps with ACESFilmic, sRGB-encodes, and only then applies the
// aerial haze in display space. Godot tone-maps after the shader, so every world material writes
//   ALBEDO = scene_out(lin, world_pos, camera_pos)
// which pre-inverts Godot's (calibrated) ACES: Godot then reproduces the hero's display colour.
// All constants mirror game/island/look.gd (a test compares them).

#include "res://game/shaders/clouds.gdshaderinc"

// The values below are the midday defaults (a test compares them with look.gd). The live ones are the shader globals that
// game/island/day_night.gd drives from the day cycle (sun_dir, sun_color, sky_*, ambient_color, fog_color, sun_vis).
global uniform vec3 sun_dir;      // towards the sun (the moon at night), normalised
global uniform vec3 sun_color;    // multiplier on the world's linear scene colour: tint and brightness of the light (1,1,1 at midday)
global uniform float sun_vis;     // 1 sun disc and glow, 0 night
global uniform vec3 sky_zenith;
global uniform vec3 sky_mid;
global uniform vec3 sky_horizon;
global uniform vec3 sky_glow;
global uniform vec3 ambient_color; // linear light added to everything (the moonlit fill), 0 at midday
global uniform vec3 fog_color;     // the cool haze of the aerial perspective
const vec3 SUN_DIR = vec3(-0.6259115, 0.2826697, -0.7268649);
const vec3 AIR_COOL = vec3(0.34, 0.58, 0.88);
const vec3 AIR_WARM = vec3(0.96, 0.74, 0.46);
const float AIR_DENSITY = 0.00052;
const float AIR_START = 140.0;
const float AIR_FALLOFF = 240.0;

const mat3 ACES_IN = mat3(vec3(0.59719, 0.076, 0.0284), vec3(0.35458, 0.90834, 0.13383), vec3(0.04823, 0.01566, 0.83777));
const mat3 ACES_OUT = mat3(vec3(1.60475, -0.10208, -0.00327), vec3(-0.53108, 1.10813, -0.07276), vec3(-0.07367, -0.00605, 1.07602));
const mat3 ACES_IN_INV = mat3(vec3(1.764740972, -0.147027852, -0.036336830), vec3(-0.675777678, 1.160251512, -0.162436437), vec3(-0.088963294, -0.013223660, 1.198773267));
const mat3 ACES_OUT_INV = mat3(vec3(0.643038249, 0.059268690, 0.005961901), vec3(0.311186752, 0.931436487, 0.063929016), vec3(0.045775457, 0.009294916, 0.930118384));

vec3 aces_rrt(vec3 v) {
	return (v * (v + 0.0245786) - 0.000090537) / (v * (0.983729 * v + 0.432951) + 0.238081);
}

// three.js r128 ACESFilmicToneMapping at exposure 1.
vec3 tm(vec3 c) {
	return clamp(ACES_OUT * aces_rrt(ACES_IN * (c / 0.6)), 0.0, 1.0);
}

// Exact inverse of tm() on [0, .985] per channel.
vec3 tm_inv(vec3 t) {
	vec3 y = ACES_OUT_INV * clamp(t, 0.0, 0.985);
	y = clamp(y, vec3(0.0), vec3(0.99));
	// Solve y = (x(x+A) - B) / (x(Cx+D) + E) for x >= 0.
	vec3 p = 0.0245786 - 0.432951 * y;
	vec3 q = 1.0 - 0.983729 * y;
	vec3 x = (-p + sqrt(p * p + 4.0 * q * (0.000090537 + 0.238081 * y))) / (2.0 * q);
	return ACES_IN_INV * x * 0.6;
}

vec3 srgb_encode(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(0.41666666)) - 0.055, step(0.0031308, c));
}

vec3 srgb_decode(vec3 c) {
	c = clamp(c, 0.0, 1.0);
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Height-aware aerial perspective, verbatim from tools/hero/build_hero.py AERIAL (display space).
vec3 aerial(vec3 c, vec3 wp, vec3 cam) {
	vec3 ray = wp - cam;
	float d = length(ray);
	vec3 dir = ray / max(d, 0.001);
	vec3 heights = max(vec3(cam.y, mix(cam.y, wp.y, 0.5), wp.y), vec3(0.0));
	vec3 rho = exp(-heights / AIR_FALLOFF);
	float path = max(d - AIR_START, 0.0);
	float optical = path * (1.0 - exp(-path / 240.0)) * AIR_DENSITY * dot(rho, vec3(0.1667, 0.6666, 0.1667));
	float sunward = pow(max(dot(dir, sun_dir), 0.0), 3.0);
	vec3 haze = mix(fog_color, AIR_WARM * min(sun_color, vec3(1.0)), sunward * sun_vis);
	c = mix(c, haze, 1.0 - exp(-optical));
	float fog = ground_fog(wp, cam);
	if (fog > 0.0) {
		vec3 fog_col = mix(vec3(0.93, 0.86, 0.84), vec3(0.86, 0.90, 0.96), smoothstep(0.0, 0.6, sky_tod)) * mix(1.0, 0.95, smoothstep(0.6, 1.0, sky_tod));
		c = mix(c, fog_col * mix(vec3(0.10, 0.14, 0.24), vec3(1.0), sun_vis), fog * 0.9);
	}
	return c;
}

// Horizon colour of the sky dome (same numbers as SKY_HZ / SKY_GLOW in sky.gdshader, a test compares them), in
// display space, for a world direction. The sky shows it below the horizon and the far sea fades into it,
// so there is no seam where the sea plane is cut by the far plane.
const vec3 HORIZON_HZ = vec3(0.95, 0.84, 0.70);
const vec3 HORIZON_GLOW = vec3(1.0, 0.62, 0.3);
vec3 horizon_color(vec3 dir) {
	vec3 n0 = normalize(vec3(dir.x, 0.0, dir.z) + vec3(1e-6, 0.0, 0.0));
	float s = max(dot(n0, sun_dir), 0.0);
	return min(sky_horizon + sky_glow * pow(s, 7.0) * 0.55, vec3(1.0));
}

// The Compatibility renderer converts what a shader writes to ALBEDO/COLOR with its own
// srgb_to_linear polynomial (as if it were an sRGB colour) before it tone-maps. Find the value
// that this polynomial maps back to the linear colour we want the tone mapper to see.
vec3 godot_albedo(vec3 lin) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Forward+ / Mobile write ALBEDO as a linear colour: nothing to undo (I1-1 step 1).
	return lin;
#else
	// Start from the unclamped sRGB curve (lin may exceed 1 for bright HDR values).
	vec3 c = 1.055 * pow(max(lin, vec3(0.0)), vec3(0.41666666)) - 0.055;
	c = max(c, vec3(0.0));
	for (int i = 0; i < 4; i++) {
		vec3 f = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878) - lin;
		vec3 d = c * (c * 0.915918033 + 1.364342222) + 0.012522878;
		c = max(c - f / max(d, 0.01), vec3(0.0));
	}
	return c;
#endif
}

global uniform float moon_k;         // 0 by day, 1 at night: the share the clock has taken from the sun (day_night.gd)
// The world by night against its old self: it was as bright as midday, so no creature stood out. Under 40 % of midday (test_night_light.gd); ground over 0.10 on the
// screen and the creature 1.25 times the ground (valley_look_shots.gd check=1).
const float LIT_NIGHT_FILL = 0.44;

// valley-look: one light for both paths. In Forward+ the engine lights the world (LIT_TIER) with the same sun, ambient and tone map as the self-lit path uses for
// creatures and painted trees (look.gd CREATURE_*). The self-lit ground takes that light as about 1; the engine gives flat ground at 12:30
// 4.4 x (1, .81, .60) x sin 38 + 1.5 x (.62, .75, .92) = (3.6, 3.3, 3.0), against the palette's own ramp 1.08 x LIT = (1.19, 1.11, 0.97): a ratio of 0.33 in all three.
const float LIT_K = 0.33;
vec3 lit_albedo(vec3 lin) {
	return godot_albedo(min(lin * LIT_K, vec3(0.95)));
}
// Night and dusk: the self-lit world keeps a grey readable fill (sun_color, ambient_color of the night palette) that no moon of the engine gives. The engine-lit
// one adds the same fill as EMISSION, by the share the clock has taken from the sun (moon_k: 0 by day, 1 at night), so both show the same grey night.
vec3 lit_fill(vec3 lin) {
	vec3 c = mix(vec3(dot(lin, vec3(0.2126, 0.7152, 0.0722))), lin, mix(0.3, 1.0, sun_vis));
	return godot_albedo((c * sun_color + ambient_color) * moon_k * LIT_NIGHT_FILL);
}

// Linear scene colour -> value to write to ALBEDO so the screen shows the hero's display colour.
vec3 scene_out(vec3 lin, vec3 wp, vec3 cam) {
	// Moonlight is nearly colourless: the night world keeps a third of its chroma (sun_vis 0 at night, 1 by day).
	// Dawn and dusk (warm low sun: sun_color red over blue) calm the world's chroma, hue kept: the warm key made the grass over-saturated.
	float warm_key = smoothstep(0.1, 0.5, sun_color.r - sun_color.b);
	lin = mix(vec3(dot(lin, vec3(0.2126, 0.7152, 0.0722))), lin, mix(0.3, 1.0, sun_vis) * mix(1.0, 0.8, warm_key));
	return godot_albedo(tm_inv(srgb_decode(aerial(srgb_encode(tm((lin * sun_color + ambient_color) * mix(1.0, LIT_NIGHT_FILL, moon_k))), wp, cam))));
}

// A colour already in display space (sky dome, hero ShaderMaterials) -> ALBEDO/COLOR.
vec3 display_out(vec3 disp) {
	return godot_albedo(tm_inv(srgb_decode(disp)));
}
