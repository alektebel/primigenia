shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform vec4 leaf_margin : source_color = vec4(0.44, 0.24, 0.34, 1.0);
// UV2.x selects scraped soil (-4), down (-3), hairy leaf (-2), bark (-1), solid tissue (0), a blade (1), or a compound spray.
global uniform vec3 ambient_color;   // the world's night fill (day_night.gd), 0 by day
#include "res://game/shaders/tree_ground.gdshaderinc"
global uniform vec4 foliage_focus;   // xyz the player's chest, w 1 when a player is in the world (island.gd)
// See-through foliage: a screen-door dither (interleaved gradient noise, no alpha sort, shadows untouched) on whatever lies between
// the camera and the player, inside a soft cone around the line of sight. Leaves thin to LEAF_FLOOR of their coverage, wood to WOOD_FLOOR.
const float FOCUS_RADIUS = 2.2;   // m at the player's depth where the cone is fully open
const float LEAF_FLOOR = 0.25;
const float WOOD_FLOOR = 0.7;
varying float pigment_shift;
varying vec3 wood_tangent;

void vertex() {
	VERTEX.y += tg_offset(MODEL_MATRIX, CAMERA_POSITION_WORLD);   // base on the drawn terrain LOD (tree_ground.gdshaderinc)
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.27, 0.19));
	pigment_shift = sin(phase * 1.73);
	wood_tangent = mat3(MODELVIEW_MATRIX) * cross(vec3(0.0, 1.0, 0.0), NORMAL);
	VERTEX.x += 1.6 * UV2.y * (0.012 * sin(TIME * 1.7 + phase) + 0.005 * sin(3.7 * TIME + phase + VERTEX.y * 5.0));
}

// Share of the fragment that stays drawn (1 = untouched).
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

float edge_coverage(float distance_inside) {
	float pixel = max(fwidth(distance_inside), 0.002);
	return smoothstep(-pixel, pixel, distance_inside);
}

void fragment() {
	float style = UV2.x;
	float u = abs(UV.x * 2.0 - 1.0);
	float v = UV.y;
	vec3 pigment = COLOR.rgb;
	float coverage = 1.0;
	if (style < -3.5) {
		vec2 bed = UV * vec2(1.0, 1.22);
		float radius = length(bed);
		float scratch = radius * 67.0 + 1.5 * sin(bed.y * 9.0) + sin(bed.x * 12.0);
		float grooves = smoothstep(0.56, 0.96, cos(scratch)) * (1.0 - smoothstep(0.6, 2.8, fwidth(scratch)));
		pigment *= 1.0 - 0.26 * grooves * smoothstep(0.15, 0.50, radius) * (1.0 - smoothstep(0.76, 0.94, radius));
	} else if (style < -2.5) {
		float vane = sin(3.14159 * v);
		float barb = v * 58.0 - u * 5.0;
		float separated = (0.5 + 0.5 * cos(barb)) * (1.0 - smoothstep(0.6, 2.8, fwidth(barb)));
		coverage = edge_coverage(vane * (0.94 - 0.24 * separated) - u);
		pigment *= 0.84 + 0.16 * separated + 0.14 * (1.0 - smoothstep(0.02, 0.09, u));
	} else if (style < -1.5) {
		float phase = UV.x * 113.0 + 3.0 * sin(v * 16.0 + UV.x * 9.0) + v * 21.0;
		float pile = 0.5 + 0.5 * cos(phase) * (1.0 - smoothstep(0.5, 2.8, fwidth(phase)));
		float rim = smoothstep(0.79, 0.97, u);
		pigment = mix(pigment, leaf_margin.rgb, rim);
		float grazing = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.0);
		pigment = mix(pigment, vec3(0.62, 0.68, 0.63), (0.08 + 0.13 * pile + 0.24 * grazing) * (1.0 - 0.68 * rim));
	} else if (style < -0.5) {
		// Periodic around the shaft so the UV seam has continuous furrows.
		float around = UV.x * 6.2831853;
		float drift = 0.75 * sin(v * 29.0 + 3.0 * around) + 0.35 * sin(7.0 * around - 48.0 * v);
		float phase = around * 17.0 + drift;
		float resolved = 1.0 - smoothstep(0.7, 3.14, fwidth(phase));
		float fissure = smoothstep(0.35, 0.99, cos(phase)) * resolved;
		float lichen = smoothstep(0.6, 1.5, sin(4.0 * around + v * 19.0) + 0.64 * sin(9.0 * around - v * 43.0));
		pigment = mix(pigment * (1.08 - 0.43 * fissure), vec3(0.20, 0.22, 0.15), 0.40 * lichen);
		NORMAL = normalize(NORMAL + wood_tangent / max(length(wood_tangent), 0.001) * (0.19 * sin(phase) * resolved));
	} else if (style > 1.5) {
		bool fern = style > 31.0;
		float count = fern ? 9.0 : style;
		float across = u / max(sqrt(max(0.0, 1.0 - v)), 0.01);
		float axis = fract(v * (fern ? 9.0 : 4.0) - across * 0.6) - 0.5;
		float along = fract(across * count - abs(axis) * 0.9) * 2.0 - 1.0;
		vec2 leaf = vec2(along, abs(axis) * (fern ? 2.5 : 2.15) - 0.32);
		float leaflet = max(0.77 - dot(leaf, leaf), 0.03 - abs(axis));
		coverage = edge_coverage(max(0.018 - u, min(1.0 - across, leaflet)));
		// Detail fade by distance: where the leaflet pattern is below ~11 px it shows as fine stripes or shimmers (hatching, alpha-to-coverage dither),
		// so the crown turns into its solid envelope, a little darker for the gaps it hides (forest floor noise, world-light round 2).
		// The fade used to start at fwidth 0.2 (a 5 px leaflet period): the 1 px slits between leaflets were still drawn on big close
		// leaves and showed as fine stripes (note 70bc78). Now a slit is only drawn when the period is over ~11 px (full detail from 33 px), so it is never thinner than ~1.5 px.
		float resolved_leaf = 1.0 - smoothstep(0.03, 0.09, fwidth(across * count));
		coverage = mix(edge_coverage(max(0.018 - u, 1.0 - across)), coverage, resolved_leaf);
		pigment *= mix(0.86, 1.0, resolved_leaf);
		pigment = mix(vec3(dot(pigment, vec3(0.2126, 0.7152, 0.0722))), pigment, 0.82);   // calmer crown chroma, hue kept
		pigment *= vec3(1.0 + 0.09 * pigment_shift, 1.0, 1.0 - 0.07 * pigment_shift) * (0.92 + 0.14 * v);
		// A crown carries a continuous lighting normal through both faces.
		if (!fern && !FRONT_FACING) { NORMAL = -NORMAL; }
	} else if (style > 0.5) {
		coverage = edge_coverage(0.09 + 0.91 * sin(pow(v, 0.78) * 3.14159) - u);
	}
	float keep = focus_keep(CAMERA_POSITION_WORLD, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, style < -0.5 && style > -1.5 ? WOOD_FLOOR : LEAF_FLOOR);
	if (keep < 0.999) {
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));   // interleaved gradient noise
		coverage *= step(dither, keep);
	}
	ALPHA = coverage;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
	ALBEDO = OUTPUT_IS_SRGB ? pow(pigment, vec3(0.64)) : pigment;
	ROUGHNESS = style > 0.5 ? 0.85 : 0.96;
	SPECULAR = 0.12;
	EMISSION = ALBEDO * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0;   // night fill for trees and shrubs (the creature stage keeps its own lights)
	BACKLIGHT = style > 0.5 ? ALBEDO * 0.22 : vec3(0.0);
}
