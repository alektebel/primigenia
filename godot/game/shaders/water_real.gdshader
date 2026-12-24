shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, blend_mix, depth_draw_opaque, cull_disabled;
#define WORLD_LIT
#define WATER_LEVEL 2
// #define WATER_FLOW
// Realistic water (docs/briefs/water-look.md). game/island/water_look.gd builds the variants from this one file:
//   WATER_LEVEL 2 = B: still pond. Absorption and scattering along the real view path (screen depth), Schlick Fresnel, refraction of the
//                      bed, two scrolling detail normal layers, thin contact foam, sun glint.
//   WATER_LEVEL 3 = C: B + wind (gust patches, capillary layer), caustics on whatever is under the surface (bed, legs), ripple rings from
//                      up to 8 sources (ripple_src), a short screen-space reflection of the banks.
//   WATER_LEVEL 4 = D: C; with WATER_FLOW (river ribbons laid out like rivers.gd: UV.x metres along / 4, UV.y -1..1 across,
//                      COLOR.r class / 3, COLOR.g bed drop per metre, COLOR.b drainage) the normals and foam are advected along the flow.
// Two light paths, as every world shader here (world_light.gd): LIT_TIER (Forward+, the owner's RTX: the engine lights the water body,
// reflects the sky and draws the sun glint) and WORLD_LIT / unshaded (Compatibility: self-lit, display-space colour like water.gdshader).
// Renderer differences handled below: the depth texture's NDC range, and what the screen texture holds (Forward+: linear HDR;
// Compatibility: the tone-mapped display colour).
// A shadow on water darkens only the light scattered in the water body and the glint, not the sky's reflection or the bed (which is
// already shadowed on screen): the self-lit path gets a light shadow tint instead of the ground's (world_light.gdshaderinc).
#define WORLD_SHADOW_TINT vec3(0.80, 0.83, 0.88)
#include "res://game/shaders/look.gdshaderinc"
#include "res://game/shaders/terrain_maps.gdshaderinc"
#include "res://game/shaders/world_light.gdshaderinc"
#include "res://game/shaders/pond_edge.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D wave_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // water_look.gd: RGB normal (x, z, y), A low-frequency height
uniform sampler2D caustic_tex : filter_linear_mipmap, repeat_enable;            // water_look.gd: refracted-light density, mean 0.5

// Optics. STARTING VALUES, judged by the owner in the A/B scene. Absorption: pure water (Pope & Fry 1997: ~0.35 / 0.06 / 0.01 per m at
// 650 / 550 / 450 nm) plus dissolved organic matter that absorbs blue (a pond, not the open sea), so the deeps go green-brown, not blue.
uniform vec3 absorb = vec3(0.42, 0.10, 0.16);
uniform float turbidity = 0.32;                 // scattering coefficient, 1/m, the same for every channel (silt, plankton)
uniform float body_gain = 0.06;                 // reflectance of deep water (natural waters: about 0.02-0.05): dark, so the bed reads through
uniform float wave_amp = 0.10;                  // slope of the calm detail layers
uniform float refraction = 0.035;               // screen-space offset per metre of water (capped)
uniform float wind = 0.0;                       // 0 calm .. 1 breezy (level 3+)
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform vec4 ripple_src[8];                     // x, z, amplitude, age (< 0 continuous rings, >= 0 seconds since a splash)
uniform int ripple_n = 0;
uniform float flow_speed = 1.0;                 // level 4 ribbons: multiplier on the speed from COLOR.g / COLOR.b
uniform bool has_ground = true;
uniform int debug_mode = 0;                     // tests: 1 = transmission only (no absorption, no reflection): must match the scene without water                 // height_tex is set (game, A/B scene): the lake quads are cut where the ground is above them

varying vec3 wp;
varying float shore;   // lake quads: 1 inside, 0 on the outer corners of the dilation ring (sea and plain meshes: 1)
varying vec2 st;
varying vec3 rcol;
varying float tail;   // ribbons: COLOR.a, 1 falling to 0 where the stream runs out inside a pond

void vertex() {
#ifdef WATER_FLOW
	// Drape as river.gdshader: where the terrain falls away sideways the strip follows it.
	if (has_ground) {
		VERTEX.y = min(VERTEX.y, ground_tri((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz) + 0.2);
	}
#endif
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.r;
	st = UV;
	rcol = COLOR.rgb;
	tail = COLOR.a;
}

// View-space position of the scene behind a screen point.
vec3 view_at(vec2 uv, mat4 inv_proj) {
	float z = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, z) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, z);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

// What the screen texture holds -> linear scene colour for the absorption maths.
vec3 screen_lin(vec3 s) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return srgb_decode(s);
#else
	return s;
#endif
}

// Slope (dh/dx, dh/dz) of one wave_tex layer.
vec2 wave_slope(vec2 uv) {
	vec3 t = texture(wave_tex, uv).rgb;
	vec3 n = vec3(t.r * 2.0 - 1.0, max(t.b, 0.2), t.g * 2.0 - 1.0);
	return -n.xz / n.y;
}

// Ripple rings. Continuous sources (a wading creature): rings of 0.7 m wavelength moving out at the deep-water phase speed
// sqrt(g / k) (k = 9 /m -> about 1 m/s, omega 9.4 /s). Splashes: one ring travelling at about the group speed, fading in ~3 s.
vec2 ripple_slope(vec2 q) {
	vec2 s = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= ripple_n) {
			break;
		}
		vec4 r = ripple_src[i];
		vec2 d2 = q - r.xy;
		float d = length(d2) + 1e-4;
		float g;
		if (r.w < 0.0) {
			float env = exp(-d * 0.85) * smoothstep(0.05, 0.4, d);
			g = -sin(d * 9.0 - TIME * 9.4) * env * r.z * 0.16;
		} else {
			float rad = 0.2 + r.w * 0.55;
			float x = d - rad;
			float env = exp(-x * x * 7.0) * exp(-r.w * 0.8) / (1.0 + rad);
			g = -sin(x * 13.0) * env * r.z * 0.45;
		}
		s += g * d2 / d;
	}
	return s;
}

vec3 sky_display(vec3 r) {
	float y = max(r.y, 0.0);
	vec3 c = mix(horizon_color(r), sky_mid, smoothstep(0.03, 0.3, y));
	return mix(c, sky_zenith, smoothstep(0.3, 0.95, y));
}

void fragment() {
	vec2 q = wp.xz;
	float t = TIME;
	vec3 Vw = normalize(CAMERA_POSITION_WORLD - wp);
	float cam_d = distance(wp, CAMERA_POSITION_WORLD);
	float calm = smoothstep(90.0, 420.0, cam_d);   // far water: flat (no moire), as water.gdshader
	vec2 wd = normalize(wind_dir + vec2(1e-5, 0.0));
	float hdepth = has_ground && abs(q.x) < MAP_HALF && abs(q.y) < MAP_HALF ? wp.y - ground_tri(q) : 60.0;
	if (hdepth < -0.06) {
		discard;   // a lake quad corner over land: never draw water above the ground
	}

	// ---- surface slope
	vec2 slope;
	float gust = 0.0;
	float foam_streak = 0.0;
#ifdef WATER_FLOW
	// Two-phase flow (Vlachos 2010): two copies of the normal layer slide along the ribbon half a cycle apart and cross-fade, so the
	// texture moves with the water without stretching forever. The flow frame comes from the UV derivatives (world direction of +UV.x).
	float drop = rcol.g;
	float speed = (0.45 + 1.6 * clamp(drop * 3.0, 0.0, 1.0) + 0.4 * rcol.b) * flow_speed;
	vec2 dux = vec2(dFdx(st.x), dFdy(st.x));
	mat2 J = mat2(vec2(dFdx(q.x), dFdy(q.x)), vec2(dFdx(q.y), dFdy(q.y)));
	vec2 fdir = normalize(inverse(J) * dux + vec2(1e-6, 0.0));
	vec2 fperp = vec2(-fdir.y, fdir.x);
	vec2 fuv = vec2(st.x * 4.0, st.y * 1.6) / 1.6;
	float ph0 = fract(t * 0.3);
	float ph1 = fract(t * 0.3 + 0.5);
	float wph = abs(ph0 * 2.0 - 1.0);
	vec2 sa = wave_slope(fuv - vec2(ph0 * speed * 2.0, 0.0));
	vec2 sb = wave_slope(fuv + vec2(0.37, 0.21) - vec2(ph1 * speed * 2.0, 0.0));
	vec2 sl = mix(sa, sb, wph) * (0.16 + 0.22 * clamp(drop * 4.0, 0.0, 1.0));
	slope = fdir * sl.x + fperp * sl.y;
	// foam streaks: the low-frequency layer stretched 4x along the flow, advected the same way; strong where the bed drops and at the banks
	float fa = texture(wave_tex, vec2(fuv.x * 0.25, fuv.y * 1.2) - vec2(ph0 * speed * 0.5, 0.0)).a;
	float fb = texture(wave_tex, vec2(fuv.x * 0.25, fuv.y * 1.2) + vec2(0.5, 0.3) - vec2(ph1 * speed * 0.5, 0.0)).a;
	foam_streak = smoothstep(0.55, 0.85, mix(fa, fb, wph)) * (0.25 + 0.75 * smoothstep(0.08, 0.4, drop)) + smoothstep(0.8, 1.0, abs(st.y)) * 0.16;
#else
	slope = wave_slope(q / 3.1 + wd * t * 0.021) * 0.6;
	slope += wave_slope(mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * q / 1.37 - wd.yx * t * 0.033);
	slope *= wave_amp;
#if WATER_LEVEL >= 3
	// Wind: gust patches (cat's paws) drift downwind; inside them a fast capillary layer roughens the surface.
	gust = smoothstep(0.38, 0.78, texture(wave_tex, q / 38.0 - wd * t * 0.045).a) * wind;
	slope += wave_slope(q / 0.47 - wd * t * 0.42) * (0.03 + 0.22 * gust) * (0.3 + 0.7 * wind);
	slope *= 1.0 + 1.5 * wind;
#endif
#endif
#if WATER_LEVEL >= 3
	slope += ripple_slope(q);
#endif
	slope *= 1.0 - calm;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	// Sun glitter: a fine capillary layer that only the glint and the engine's specular see (not the refraction or the ripples above), so the
	// sun's reflection breaks into sparkles instead of one wide patch. Fades with distance (aliasing) and is stronger in gusts.
	vec2 spark = vec2(0.0);
#if WATER_LEVEL >= 3
	{
		float sk = (1.0 - smoothstep(25.0, 140.0, cam_d)) * (0.55 + 0.45 * gust) * (1.0 - calm);
		spark = (wave_slope(q / 0.21 - wd * t * 0.31) + 0.7 * wave_slope(mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * q / 0.13 + wd.yx * t * 0.23)) * 0.30 * sk;
	}
#endif
	vec3 ng = normalize(vec3(slope.x + spark.x, 1.0, slope.y + spark.y));
	float ndv = max(dot(n, Vw), 0.0);
	float F = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);   // Schlick, n = 1.33

	// ---- what is under the surface: path length through the water from the depth texture, refracted
	float frag_len = length(VERTEX);
	vec3 vs = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float path0 = max(length(vs) - frag_len, 0.0);
	vec3 nv = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec2 ruv = SCREEN_UV + (VIEW_MATRIX * vec4(n.x, 0.0, n.z, 0.0)).xy * refraction * clamp(path0, 0.0, 1.5) / (1.0 + cam_d * 0.04);
	ruv = clamp(ruv, vec2(0.001), vec2(0.999));
	if (debug_mode == 1) {
		ruv = SCREEN_UV;
	}
	vec3 vr = view_at(ruv, INV_PROJECTION_MATRIX);
	if (length(vr) < frag_len) {   // the refracted sample is something in front of the water (a leg above the surface): use the straight one
		ruv = SCREEN_UV;
		vr = vs;
	}
	float path = max(length(vr) - frag_len, 0.0);
#ifdef WATER_FLOW
	// A shallow stream seen from afar is nearly transparent and takes the ground's colour (it vanished in the first A/B): from 20 m on it
	// behaves as a deeper, slightly turbid channel (more absorption and body colour) and reflects the sky at least a quarter, so it keeps
	// reading as water at a glance without going back to a flat pale blue (the ripple texture, foam streaks and bank foam stay).
	float far_stream = smoothstep(20.0, 160.0, cam_d);
	path = max(path, 2.2 * far_stream);
	F = max(F, 0.28 * far_stream);
#else
	// Clear water a few tens of cm deep over pale ground read as wet sand (the valley's west marsh): real marsh and pond water carries
	// dissolved colour, so any real water column counts as at least 0.6 m of optical path (full from 25 cm of depth).
	path += 0.6 * smoothstep(0.03, 0.25, path);
	// From ~10 m on a marsh half a metre deep still read as sand (alpha-art A4): as the streams above, far shallow water counts as deeper and
	// reflects at least a quarter of the sky. Full at 45 m; starting values.
	float far_pond = smoothstep(10.0, 45.0, cam_d) * smoothstep(0.02, 0.2, hdepth);
	path = max(path, 2.0 * far_pond);
	F = max(F, 0.25 * far_pond);
#endif
	vec3 bed_w = (INV_VIEW_MATRIX * vec4(vr, 1.0)).xyz;
	float bed_depth = max(wp.y - bed_w.y, 0.0);
	vec3 bed = screen_lin(textureLod(screen_tex, ruv, 0.0).rgb);

	// caustics on the bed and on anything standing in the water
#if WATER_LEVEL >= 3
	{
		vec2 cq = bed_w.xz + sun_dir.xz / max(sun_dir.y, 0.25) * bed_depth;   // the pattern is cast along the light
		float c1 = texture(caustic_tex, cq / 2.2 + wd * t * 0.035).r;
		float c2 = texture(caustic_tex, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * cq / 1.65 - wd.yx * t * 0.027).r;
		float caus = min(c1, c2) * 2.0;   // the minimum of two drifting layers keeps the thin bright lines
		float k = sun_vis * smoothstep(0.02, 0.25, bed_depth) * exp(-bed_depth * 0.45) * max(sun_dir.y, 0.0) * (1.0 - calm);
		bed *= 1.0 + k * (caus * 2.2 - 0.75);
	}
#endif

	// absorption and in-scattering along the path (Beer-Lambert; single scattering with the same extinction)
	vec3 ext = absorb + vec3(turbidity);
	vec3 T = exp(-ext * path);
	vec3 body_albedo = body_gain * vec3(turbidity) / ext;   // greener where blue and red are absorbed
#ifdef WATER_FLOW
	body_albedo *= 1.0 + 2.5 * far_stream;
#endif
	float contact = 1.0 - smoothstep(0.0, 0.05, max(wp.y - (INV_VIEW_MATRIX * vec4(vs, 1.0)).y, 0.0) + (texture(wave_tex, q / 0.9 + t * 0.03).a - 0.5) * 0.05);

	// ---- reflection of the banks (level 3+): a short screen-space march along the reflected ray
	vec3 ssr = vec3(0.0);
	float ssr_w = 0.0;
#if WATER_LEVEL >= 3
	{
		vec3 rv = reflect(normalize(VERTEX), normalize(nv));
		{
			vec3 p = VERTEX;
			float stp = 0.2 + cam_d * 0.025;
			for (int i = 0; i < 12; i++) {
				vec3 p0 = p;
				p += rv * stp;
				vec4 cp = PROJECTION_MATRIX * vec4(p, 1.0);
				vec2 uv = cp.xy / cp.w * 0.5 + 0.5;
				if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 || p.z > -0.05) {
					break;
				}
				vec3 sp = view_at(uv, INV_PROJECTION_MATRIX);
				float behind = sp.z - p.z;   // > 0: the ray went behind the visible surface
				if (behind > 0.0 && behind < stp * 1.6 + 0.3) {
					// three bisection steps between the last point in front and this one
					vec3 a = p0;
					vec3 b = p;
					for (int k = 0; k < 3; k++) {
						vec3 m = (a + b) * 0.5;
						vec4 cm = PROJECTION_MATRIX * vec4(m, 1.0);
						vec2 um = cm.xy / cm.w * 0.5 + 0.5;
						if (view_at(um, INV_PROJECTION_MATRIX).z - m.z > 0.0) {
							b = m;
							uv = um;
						} else {
							a = m;
						}
					}
					// Confidence: fades towards the screen edge (wide band, so the sky takes over smoothly where there is no screen data),
					// with a hit that is thick (the ray barely went behind the surface) and with the steps spent.
					vec2 e = smoothstep(vec2(0.0), vec2(0.18), uv) * smoothstep(vec2(0.0), vec2(0.18), 1.0 - uv);
					float thick = 1.0 - smoothstep(0.35, 1.0, behind / (stp * 1.6 + 0.3));
					ssr = screen_lin(textureLod(screen_tex, uv, 0.0).rgb);
					ssr_w = e.x * e.y * thick * (1.0 - smoothstep(5.0, 11.0, float(i))) * (1.0 - calm);
					break;
				}
				stp *= 1.45;
			}
		}
	}
#endif

	// still water has almost no edge foam: a faint broken line (more with wind, level 3+)
#ifdef WATER_FLOW
	float contact_k = 0.7;   // running water foams where it meets a rock or a bank
#else
	float contact_k = 0.12 + 0.3 * gust;
#endif
	float foam = clamp(contact * contact_k * smoothstep(0.35, 0.65, texture(wave_tex, q / 1.3).a) + foam_streak, 0.0, 1.0);
	if (debug_mode == 1) {
		T = vec3(1.0);
		F = 0.0;
		foam = 0.0;
		ssr_w = 0.0;
	}

#ifdef WATER_FLOW
	float alpha = smoothstep(-0.06, 0.04, hdepth) * smoothstep(0.0, 0.6, shore) * tail;
#else
	float alpha = smoothstep(-0.06, 0.04, hdepth) * smoothstep(0.0, 0.6, shore);
	if (has_ground && wp.y > 0.5) {
		alpha *= edge_cover(q, wp.y, hdepth) * edge_shore(q, shore);   // lakes: a soft wandering edge instead of the ground's straight triangles (alpha-art A4)
	}
#endif
	vec3 ray = wp - CAMERA_POSITION_WORLD;
	float far_t = smoothstep(5000.0, 11500.0, length(ray));

#ifdef LIT_TIER
	// Engine-lit: the water body is a diffuse layer lit by the sun (with its shadows) and the sky; the engine adds the Fresnel sky
	// reflection and the sun glint (SPECULAR 0.5 = F0 0.04 of water, ROUGHNESS low); what is seen through comes in as EMISSION.
	vec3 through = bed * T * (1.0 - F);
	vec3 alb = body_albedo * (1.0 - T) * (1.0 - F);
	alb = mix(alb, vec3(0.82), foam);
	through = mix(through + ssr * F * ssr_w, vec3(0.0), foam);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility with CPORE_LIT=1 (layout checks, never the look): the screen texture holds tone-mapped display colour that the engine
	// would tone-map again (the bed goes black), so the blend shows the bed instead: no refraction or caustics on this path.
	float tl = dot(T, vec3(0.2126, 0.7152, 0.0722)) * (1.0 - F) * (1.0 - foam);
	alpha *= 1.0 - tl;
	alb /= max(1.0 - tl, 0.05);
	through = vec3(0.0);
#endif
	ALBEDO = lit_albedo(mix(alb, srgb_decode(horizon_color(normalize(ray))), far_t));
	EMISSION = through * (1.0 - far_t) + lit_fill(mix(alb, srgb_decode(horizon_color(normalize(ray))), far_t));
	SPECULAR = debug_mode == 1 ? 0.0 : 0.5 * (1.0 - ssr_w * 0.85) * (1.0 - foam);
	ROUGHNESS = mix(mix(0.03, 0.09, gust), 0.6, foam);
	ROUGHNESS = mix(ROUGHNESS, 0.4, far_t);
	NORMAL = normalize((VIEW_MATRIX * vec4(ng, 0.0)).xyz);
#else
	// Self-lit (Compatibility, the low tier): everything in display-linear, then one display_out like the other world shaders.
	vec3 light = sun_color * mix(0.2, 1.0, sun_vis) + ambient_color;
	vec3 body = body_albedo * light * 0.6;   // the ground of albedo ~0.13 shows about 0.07 display-linear here
	vec3 under = bed * T + body * (1.0 - T);
	vec3 sky = srgb_decode(sky_display(reflect(-Vw, n)));
	vec3 refl = mix(sky, ssr, ssr_w);
	vec3 c = mix(under, refl, F);
	// Glitter: a tight lobe on the sparkle normals (a Blinn-Phong with the energy normalised, (N + 2) / 8 pi, then scaled down: the sun's
	// disc is not a point), dim at night (the moon is about 1/400000 of the sun: kept as a faint glitter) and 0 where the sun is behind.
	vec3 Hh = normalize(Vw + sun_dir);
#if WATER_LEVEL >= 3
	float glint = min(pow(max(dot(ng, Hh), 0.0), 4500.0) * 3.2, 3.0);
#else
	float glint = pow(max(dot(n, Hh), 0.0), 1400.0) * 2.0;
#endif
	float sun_lum = dot(sun_color, vec3(0.2126, 0.7152, 0.0722));
	c += vec3(1.0, 0.95, 0.85) * glint * mix(0.04, 1.0, sun_vis) * min(sun_lum, 1.0) * (1.0 - ssr_w) * (1.0 - calm) * smoothstep(0.0, 0.15, sun_dir.y) * (debug_mode == 1 ? 0.0 : 1.0);
	c = mix(c, tm(vec3(0.82) * light * 1.3), foam);
	if (debug_mode == 2) {
		c = vec3(ssr_w, F, 0.0);
	}
	vec3 disp = srgb_encode(min(c, vec3(0.95)));
	disp = mix(disp, aerial(disp, wp, CAMERA_POSITION_WORLD), 1.0 - exp(-cam_d / 300.0));
	disp = mix(disp, horizon_color(normalize(ray)), far_t);
	ALBEDO = display_out(disp);
#endif
	ALPHA = alpha;
}
