shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, blend_mix, depth_draw_opaque, cull_disabled;
#define WORLD_LIT
// Sea and lakes: hero water (valle-primigenio.html) with depth from the exact ground.
#include "res://game/shaders/look.gdshaderinc"
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/world_light.gdshaderinc"
#include "res://game/shaders/tree_ground.gdshaderinc"
#ifdef LIT_TIER
#define WL_DEEP_DEFAULT vec3(0.04, 0.20, 0.30)   // the water column of lakes and sea (the lab's pond is greener: 0.03, 0.10, 0.085)
#include "res://game/shaders/water_look.gdshaderinc"
#endif

varying vec3 wp;
varying float shore;   // lake quads: 1 inside, 0 on the outer corners of the dilation ring (sea: 1)

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.r;
}

void fragment() {
	vec2 q = wp.xz;
	bool inside = abs(q.x) < MAP_HALF && abs(q.y) < MAP_HALF;
	float depth = inside ? wp.y - tg_drawn(q, distance(wp, CAMERA_POSITION_WORLD), ground_tri(q)) : 60.0;   // over the terrain that is drawn (visual field)
	vec3 c = mix(vec3(0.36, 0.8, 0.76), vec3(0.07, 0.32, 0.56), smoothstep(0.0, 7.0, depth));
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float t = TIME;
	vec3 n = normalize(vec3(sin(q.x * 0.6 + t * 1.3) * 0.07 + sin(q.y * 1.7 - t) * 0.04, 1.0,
			cos(q.y * 0.5 + t * 1.1) * 0.07 + sin(q.x * 1.3 + t * 0.7) * 0.04));
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), smoothstep(120.0, 450.0, distance(wp, CAMERA_POSITION_WORLD))));   // calm far water: no moire
	float fr = pow(1.0 - max(dot(V, n), 0.0), 4.0);
#ifndef LIT_TIER   // the engine's specular and sky reflection do the sheen and the sun glint
	c = mix(c, vec3(0.8, 0.91, 0.97), fr * 0.5);
	c += vec3(1.0, 0.95, 0.8) * pow(max(dot(n, normalize(V + sun_dir)), 0.0), 160.0) * 0.45 * sun_vis;
#endif
	float foam = 1.0 - smoothstep(0.0, 0.22, depth + sin(t * 1.4 + q.x * 0.8 + q.y * 0.6) * 0.06);
	c = mix(c, vec3(1.0), foam * 0.6);
	c = min(c, vec3(0.9));   // HDR clamp: no clipped white at the spring
	float alpha = max(mix(0.6, 0.96, smoothstep(0.0, 3.0, depth)), foam);
	if (distance(wp, CAMERA_POSITION_WORLD) > 600.0) {
		alpha = 1.0;
	}
	if (depth < -0.06) {
		discard;   // water surface below the ground: never draw it over land
	}
	// The foam line fades out into the shore instead of ending in the straight edge of a lake quad: with the old -0.3 m
	// margin a flat quad over a gently sloping bank showed as a pale slab with square edges (INTEGRATION-QA bug 5).
	// A lake quad is a flat plane at its routing level; where the ground falls away steeply under it (a pond cell on a cascade) the plane hangs in
	// the air as a slab with a straight edge. Water deeper than 1 m over ground steeper than about 24 degrees fades out (look-1128, note cfdaf0).
	float slab = 1.0;
	if (wp.y > 0.5 && depth > 1.0 && inside) {
		float dd = distance(wp, CAMERA_POSITION_WORLD);
		float gx = tg_drawn(q + vec2(2.0, 0.0), dd, 0.0) - tg_drawn(q - vec2(2.0, 0.0), dd, 0.0);
		float gz = tg_drawn(q + vec2(0.0, 2.0), dd, 0.0) - tg_drawn(q - vec2(0.0, 2.0), dd, 0.0);
		slab = 1.0 - smoothstep(0.35, 0.5, length(vec2(gx, gz)) * 0.25) * smoothstep(1.0, 2.0, depth);
	}
	alpha *= smoothstep(-0.06, 0.04, depth) * smoothstep(0.0, 0.6, shore) * slab;
	// Far sea fades into the sky's horizon colour: the plane is cut at the camera far plane (12 km) and the
	// sky below the horizon is that colour, so no hard line shows in the far view.
	vec3 ray = wp - CAMERA_POSITION_WORLD;
	float far_t = smoothstep(5000.0, 11500.0, length(ray));
#ifdef LIT_TIER
	// Engine-lit: linear colour, the environment's depth fog does the haze; the far sea still fades into the horizon colour.
	// look-1128 (I1-4): depth colour over the refracted bed, ripples, banks and a soft rim (water_look.gdshaderinc). The sea is deep, so it is the
	// water column's own colour; a shallow lake or the rim of the sea shows the bed through it.
	vec3 wn = wl_normal(q, vec2(1.0, 0.0), 0.0, t);
	wn = normalize(mix(wn, vec3(0.0, 1.0, 0.0), smoothstep(120.0, 450.0, distance(wp, CAMERA_POSITION_WORLD))));
	// A lake's bed lies at its water level (the true depth is 0 to a few cm over the whole pond): the column of the true depth is clear glass, so the lake
	// read as the bare bed (and as a white foam film in the light tier). Inside the quad (shore 1) the column is taken as 1.2 m deep; the waterline
	// still fades out with the true depth (the alpha below) and with the ring of the quad (shore).
	float vdepth = max(depth, 1.2 * smoothstep(0.5, 1.0, shore));
	WLWater w = water_look(vdepth, wp, wn, V, SCREEN_UV, vec2(1.0, 0.0), 0.0, 0.0, t);
	vec3 horizon = srgb_decode(horizon_color(normalize(ray)));
	// Body colour and soft banks (look-1128, note n1): a lake over 5 cm of water takes on the water column's colour (the bed alone read as a dark
	// flat plate), and the waterline fades in over 30 cm instead of 5 cm, so a flat quad over gently sloping ground has no hard edge.
	float body = smoothstep(0.05, 1.2, vdepth) * 0.75 * (1.0 - w.foam);
	w.albedo = mix(w.albedo, wl_deep * 0.9, body);
	w.emission *= 1.0 - body;
	w.alpha = max(w.alpha * smoothstep(-0.06, 0.06, depth), w.foam * smoothstep(-0.06, 0.0, depth));
	w.alpha = mix(w.alpha, 0.95, body * smoothstep(-0.03, 0.08, depth));
	ALBEDO = mix(w.albedo, horizon, far_t);
	EMISSION = w.emission * (1.0 - far_t);
	ROUGHNESS = mix(w.roughness, 0.4, far_t);
	SPECULAR = 0.5 * (1.0 - w.foam * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	alpha = mix(w.alpha, 1.0, far_t) * smoothstep(-0.06, 0.04, depth) * smoothstep(0.0, 0.6, shore) * slab;
#else
	vec3 disp = aerial(srgb_encode(tm(c)), wp, CAMERA_POSITION_WORLD);
	disp = mix(disp, horizon_color(normalize(ray)), far_t);
	ALBEDO = display_out(disp);
#endif
	ALPHA = alpha;
}
