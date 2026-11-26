// Look chain of the game (game/shaders/look.gdshaderinc: three r128 ACES, scene_out / godot_albedo), ported with lab globals so the lab
// renders through the same tone-map round trip as the island. Differences are marked LAB: a stronger, height-aware haze (the game's
// aerial() starts at 140 m and reaches 18 % at 600 m; the aerial references want a blue ridge), set per look by fl_haze.
// Two paths. Compatibility (software GL, F10 low tier): the island's baked look, lit colour tone-mapped through lab_out, only the shadow map from the engine.
// Forward+ (the RTX tier, A161): the shaders output plain albedo and the engine does the light: sun + shadows, SDFGI, SSAO, volumetric fog,
// aerial haze, glow and the AgX tonemap of the Environment (fl_scene.gd). FL_OUT(lit, base) picks the path.
global uniform vec3 fl_sun_dir;
global uniform vec3 fl_sun_color;
global uniform float fl_sun_vis;
global uniform vec3 fl_amb;
global uniform vec3 fl_fog;          // display-space haze colour
global uniform vec4 fl_haze;         // x density 1/m, y start m, z height scale m (denser below), w unused
global uniform float fl_time;

const mat3 ACES_IN = mat3(vec3(0.59719, 0.076, 0.0284), vec3(0.35458, 0.90834, 0.13383), vec3(0.04823, 0.01566, 0.83777));
const mat3 ACES_OUT = mat3(vec3(1.60475, -0.10208, -0.00327), vec3(-0.53108, 1.10813, -0.07276), vec3(-0.07367, -0.00605, 1.07602));
const mat3 ACES_IN_INV = mat3(vec3(1.764740972, -0.147027852, -0.036336830), vec3(-0.675777678, 1.160251512, -0.162436437), vec3(-0.088963294, -0.013223660, 1.198773267));
const mat3 ACES_OUT_INV = mat3(vec3(0.643038249, 0.059268690, 0.005961901), vec3(0.311186752, 0.931436487, 0.063929016), vec3(0.045775457, 0.009294916, 0.930118384));

vec3 aces_rrt(vec3 v) {
	return (v * (v + 0.0245786) - 0.000090537) / (v * (0.983729 * v + 0.432951) + 0.238081);
}
vec3 tm(vec3 c) {
	return clamp(ACES_OUT * aces_rrt(ACES_IN * (c / 0.6)), 0.0, 1.0);
}
vec3 tm_inv(vec3 t) {
	vec3 y = ACES_OUT_INV * clamp(t, 0.0, 0.985);
	y = clamp(y, vec3(0.0), vec3(0.99));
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
vec3 godot_albedo(vec3 lin) {
	vec3 c = 1.055 * pow(max(lin, vec3(0.0)), vec3(0.41666666)) - 0.055;
	c = max(c, vec3(0.0));
	for (int i = 0; i < 4; i++) {
		vec3 f = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878) - lin;
		vec3 d = c * (c * 0.915918033 + 1.364342222) + 0.012522878;
		c = max(c - f / max(d, 0.01), vec3(0.0));
	}
	return c;
}
// LAB haze: exponential in distance, thicker low (valley air), tinted fl_fog, warmed toward the sun.
float lab_haze(vec3 wp, vec3 cam) {
	float d = distance(wp, cam);
	float hm = max(0.5 * (wp.y + cam.y), 0.0);
	float dens = fl_haze.x * mix(0.35, 1.0, exp(-hm / max(fl_haze.z, 1.0)));
	return 1.0 - exp(-max(d - fl_haze.y, 0.0) * dens);
}
// Linear scene colour (already multiplied by the light) -> ALBEDO/COLOR so the screen shows the look's display colour.
vec3 lab_out(vec3 lin, vec3 wp, vec3 cam) {
	vec3 disp = srgb_encode(tm(lin * fl_sun_color + fl_amb));
	vec3 dir = normalize(wp - cam);
	float sunward = pow(max(dot(dir, fl_sun_dir), 0.0), 4.0) * fl_sun_vis;
	vec3 fog = mix(fl_fog, vec3(1.0, 0.78, 0.55), sunward * 0.45);
	disp = mix(disp, fog, lab_haze(wp, cam));
	return godot_albedo(tm_inv(srgb_decode(disp)));
}
vec3 display_out(vec3 disp) {
	return godot_albedo(tm_inv(srgb_decode(disp)));
}
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Screen-door dither threshold 0..1 (interleaved gradient noise): LOD cross-fades use it so they never pop.
float dither(vec2 frag) {
	return fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
}
#ifdef RENDERER_COMPATIBILITY
#define FL_OUT(lit, base) lab_out((lit), wp, CAMERA_POSITION_WORLD)
#else
#define FL_OUT(lit, base) (base)
#endif
// Shadow part of the world's light, as in the game's world_light.gdshaderinc: the shadow map only darkens (tinted), the toon light is baked.
#if defined(WORLD_LIT) && defined(RENDERER_COMPATIBILITY)
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += mix(mix(vec3(0.78, 0.82, 0.94), vec3(0.34, 0.38, 0.52), fl_sun_vis), vec3(1.0), ATTENUATION);
	}
}
#endif
