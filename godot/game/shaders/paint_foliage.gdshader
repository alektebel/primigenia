shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// PW-1 painted trees, style C "natural painted" (DESIGN A189): foliage and bark in one shader, selected by UV2.y
// (bark 1, leaf card 0, solid clump -1, far quad -2). Ported from the approved lab (lab/tree-style-approved,
// godot/labs/forest_real/shaders/ts_foliage.gdshader + ts_lighting.gdshaderinc, `natural` branch) with the numbers unchanged.
// Game additions: the see-through focus_keep() and the night fill (byte for byte from flora.gdshader), wind with the grass's gust
// front, and a light level so dusk and night dim the flat bands (the lab's light was normalised: always full day).
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool pine = false;
uniform float ts_exposure = 1.0;
uniform float shadow_amount = 0.0;
uniform float band1 = 0.44;
uniform float band2 = 0.82;
uniform float band_soft = 0.025;
uniform float rim_dark = 0.40;
uniform float ts_sat = 1.2;
uniform float leaf_bias = -2.0;   // sharper mip for the alpha cards, so a pine's fans keep their coverage at 100-250 m instead of fading to a core (Mid vs Far match)
// The lab's sun was cooler and lower than the game's noon sun, so its trunks read darker and greyer; measured on the lab's and the game's
// 0.8 m stills (trunk mean (130,113,92) against (167,146,94)). The bark takes this tone; foliage is untouched.
const vec3 BARK_TONE = vec3(0.78, 0.78, 1.0);
uniform vec3 far_tone = vec3(1.0);   // per archetype: the far quads take the Mid crowns' mean colour (paint_tree.gd FAR_TONE)
uniform float lod_in_start = 0.0;
uniform float lod_in_end = 0.0;
uniform float lod_out_start = 100000.0;
uniform float lod_out_end = 100001.0;
uniform vec2 wind_dir = vec2(0.9, 0.35);
uniform float wind_speed = 1.0;
global uniform vec3 fog_color;   // the hour's haze colour (day_night.gd)
global uniform vec3 sky_horizon;
global uniform vec3 ambient_color;   // the world's night fill (day_night.gd), 0 by day
#include "res://game/shaders/tree_ground.gdshaderinc"
global uniform vec4 foliage_focus;   // xyz the player's chest, w 1 when a player is in the world (island.gd)
// Midday sun energy: look.gd CREATURE_SUN_ENERGY (a test compares; LIGHT_COLOR / PI is colour times energy, measured on 4.7.2). The light level is that over this, so the
// bands are the lab's at noon and darker by dusk and night, as the sun's energy falls (day_night.gd).
const float SUN_REF = 4.4;
// Midday sun colour: look.gd CREATURE_SUN_COLOR (a test compares). The lab's light was neutral, so the light's hue is taken relative to it:
// noon is the approved look exactly, dusk goes warmer and the moon bluer.
const vec3 SUN_NOON = vec3(1.0, 0.812, 0.604);
// See-through foliage: the constants of flora.gdshader.
const float FOCUS_RADIUS = 2.2;
const float LEAF_FLOOR = 0.25;
const float WOOD_FLOOR = 0.7;
varying float dist;
varying float kind;
varying float jitter;
varying vec3 c_lit;
varying vec3 c_mid;
varying vec3 c_shade;

vec3 srgb(vec3 c) { return pow(c, vec3(2.2)); }
float fr_ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
// two travelling sine waves modulated by a slow gust field, -1..1 (the lab's fr_wind)
float fr_wind(vec3 wpos, float t) {
	float w = sin(t * 1.7 * wind_speed + wpos.x * 0.35 + wpos.z * 0.22) * 0.6 + sin(t * 2.9 * wind_speed + wpos.x * 0.8 + wpos.z * 0.7) * 0.4;
	float gust = 0.5 + 0.5 * sin(t * 0.45 * wind_speed + dot(wpos.xz, wind_dir) * 0.045);
	return w * (0.45 + 0.55 * gust);
}
// The grass's gust front, the same expression as meadowWave() in land.gdshaderinc (a test compares), so one wave crosses grass and crowns.
float paint_gust(vec2 p, float t) {
	return smoothstep(0.45, 0.98, sin(dot(p, vec2(0.8, 0.6)) * 0.085 - t * 1.1));
}

void vertex() {
	dist = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	VERTEX.y += tg_offset(MODEL_MATRIX, CAMERA_POSITION_WORLD);   // base on the drawn terrain LOD (tree_ground.gdshaderinc)
	kind = UV2.y;
	jitter = INSTANCE_CUSTOM.a;
	float gust = paint_gust(MODEL_MATRIX[3].xz, TIME);
	// 1. trunk sway: bend grows with height squared (the lab's), a little more in the gust front
	VERTEX.xz += wind_dir * fr_wind(MODEL_MATRIX[3].xyz, TIME) * 0.003 * VERTEX.y * VERTEX.y * (1.0 + 0.8 * gust);
	if (UV2.x > 0.0) {
		// 2. clump bob: each clump moves as a unit by its own phase (UV2.x), about 0.4 Hz
		float bob = sin(TIME * 2.5 * wind_speed + UV2.x * 25.0 + dot(MODEL_MATRIX[3].xz, vec2(0.3, 0.2)));
		VERTEX.y += bob * 0.004 * (1.0 + 1.5 * gust);
		VERTEX.xz += wind_dir * bob * 0.002 * (1.0 + 1.5 * gust);
		// 3. card flutter, only within 30 m of the camera
		if (kind > -0.5 && kind < 0.5) {
			VERTEX += NORMAL * sin(TIME * 10.7 * wind_speed + UV2.x * 40.0 + VERTEX.x * 60.0) * 0.0008 * (1.0 - smoothstep(20.0, 30.0, dist));
		}
	}
}

// Share of the fragment that stays drawn (1 = untouched). From flora.gdshader, unchanged.
float focus_keep(vec3 cam, vec3 frag_world, float floor_k) {
	if (foliage_focus.w < 0.5) {
		return 1.0;
	}
	vec3 to_p = foliage_focus.xyz - cam;
	float dp = max(length(to_p), 0.5);
	vec3 axis = to_p / dp;
	vec3 to_f = frag_world - cam;
	float along = dot(to_f, axis);
	float lateral = length(to_f - axis * along) / max(along, 0.05);   // tangent of the angle off the line of sight
	float r0 = FOCUS_RADIUS / dp;
	float open = 1.0 - smoothstep(r0, r0 * 2.4, lateral);
	float in_front = 1.0 - smoothstep(dp - 2.5, dp - 0.4, along);   // leaves beside or behind the creature are left alone
	return 1.0 - open * in_front * (1.0 - floor_k);
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	// dithered LOD cross-fade: the outgoing mesh keeps ign < vis, the incoming one ign >= 1 - vis, so the two never both draw or both miss
	float v_out = 1.0 - smoothstep(lod_out_start, lod_out_end, dist);
	if (fr_ign(FRAGCOORD.xy) >= v_out) { discard; }
	if (lod_in_end > lod_in_start && fr_ign(FRAGCOORD.xy) < 1.0 - smoothstep(lod_in_start, lod_in_end, dist)) { discard; }
	bool card = (kind < -1.5 || (kind > -0.5 && kind < 0.5));
	if (card && texture(leaf_tex, UV, leaf_bias).a < (pine ? 0.38 : 0.5)) { discard; }
	bool bark = kind > 0.5 || (kind < -1.5 && texture(leaf_tex, UV).r < 0.5);
	vec3 mid; vec3 lit; vec3 shade;
	if (bark) {
		mid = texture(bark_tex, UV).rgb * BARK_TONE;
		lit = mid * vec3(1.45, 1.15, 0.85);
		shade = mid * vec3(0.55, 0.5, 0.62);
	} else if (pine) {
		mid = srgb(vec3(0.10, 0.22, 0.14)); lit = srgb(vec3(0.30, 0.40, 0.18)); shade = srgb(vec3(0.04, 0.11, 0.09));
	} else {
		mid = mix(srgb(vec3(0.16, 0.30, 0.12)), srgb(vec3(0.26, 0.38, 0.12)), jitter); lit = mid * 1.6; shade = srgb(vec3(0.05, 0.14, 0.08));
	}
	if (!bark) {
		// slightly darker band just inside the outline (soft crown normal turns away from the eye)
		vec3 n = normalize(NORMAL);
		float fres = 1.0 - abs(dot(n, normalize(VIEW)));
		float rim = smoothstep(0.50, 0.92, fres) * rim_dark;
		mid *= 1.0 - rim; lit *= 1.0 - rim; shade *= 1.0 - rim * 0.7;
	}
	float haze = (1.0 - exp(-dist * 0.0008)) * 0.7;
	// far haze follows the hour: halfway between the fog and the horizon colour, toned down so a dark far crown goes green-grey, not cyan
	vec3 hz = mix(fog_color, sky_horizon, 0.5) * 0.6;
	hz = mix(vec3(dot(hz, vec3(0.3, 0.59, 0.11))) * vec3(0.92, 1.0, 0.9), hz, 0.55);   // part grey, a touch green: far crowns read green-grey
	hz = mix(vec3(0.29, 0.54, 0.62), hz, smoothstep(150.0, 400.0, dist));   // style C's own haze colour up to 150 m: the hour's tint only takes over far away
	float lum = dot(mid, vec3(0.3, 0.59, 0.11));
	if (!bark) { mid = mix(vec3(lum), mid, ts_sat); lit = mix(vec3(dot(lit, vec3(0.3, 0.59, 0.11))), lit, ts_sat); shade = mix(vec3(dot(shade, vec3(0.3, 0.59, 0.11))), shade, ts_sat); }
	c_mid = mix(mid, hz, haze);
	c_lit = mix(lit, hz, haze);
	c_shade = mix(shade, hz * 0.8, haze);
	if (kind < -1.5 && !bark) { c_mid *= far_tone; c_lit *= far_tone; c_shade *= far_tone; }   // after the haze, which dominates dark crowns at range
	// see-through foliage near the player: a screen-door dither on what lies between the camera and the creature
	float keep = focus_keep(CAMERA_POSITION_WORLD, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, bark ? WOOD_FLOOR : LEAF_FLOOR);
	if (keep < 0.999) {
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));   // interleaved gradient noise
		if (dither > keep) { discard; }
	}
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	EMISSION = c_mid * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0;   // night fill for trees and shrubs (the creature stage keeps its own lights)
}

// Painted three-value light: flat shade / mid / lit colours chosen in fragment(), banded here.
// ALBEDO is 1 and ambient is off (Godot multiplies DIFFUSE_LIGHT by ALBEDO), so the colour is only what light() returns.
void light() {
	float x = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	x *= mix(1.0, smoothstep(0.30, 0.70, ATTENUATION), shadow_amount);
	float s1 = smoothstep(band1 - band_soft, band1 + band_soft, x);
	float s2 = smoothstep(band2 - band_soft, band2 + band_soft, x);
	vec3 c = mix(mix(c_shade, c_mid, s1), c_lit, s2);
	vec3 lc = LIGHT_COLOR / PI;
	float level = clamp(max(lc.r, max(lc.g, lc.b)) / SUN_REF, 0.0, 1.0);
	vec3 hue = (lc / max(max(lc.r, max(lc.g, lc.b)), 0.001)) / (SUN_NOON / max(SUN_NOON.r, max(SUN_NOON.g, SUN_NOON.b)));
	DIFFUSE_LIGHT += c * hue * ts_exposure * level;
}
