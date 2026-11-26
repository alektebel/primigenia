// Water look: depth colour (Beer-Lambert), refraction, flow along the stream (two-phase flow map, Vlachos 2010 "Water Flow in Portal 2"),
// foam (banks, rocks, drops), Fresnel reflection with a short screen-space trace and sky fallback, caustic light on the shallow bed.
// Plain include, no Terrain3D names. The caller owns the textures (so the game can feed its own maps):
//   level_tex  R = water surface height (0 = no water)     bed_tex  R = terrain height      flow_tex  RG = flow dir x,z (0..1 -> -1..1), B = speed / 2.5
//   rockfoam_tex R = 0..1 foam ring round rocks            ripple_tex = tangent-space normal noise (tiling)    foam_tex R = foam noise (tiling)
// Needs `fr_ground_detail.gdshaderinc` for the caustics. Every number is a starting value (brief WL-F2).

struct FRWater {
	vec3 albedo;
	vec3 emission;
	float alpha;
	float roughness;
	float specular;
	vec3 normal_world;
	float foam;
};

// per-channel absorption (1/m): red strongest in clear water (Pope & Fry 1997), plus turbidity
const vec3 FR_SIGMA = vec3(0.45, 0.07, 0.04);

vec3 fr_flow_normal(sampler2D ripple_tex, vec2 wxz, vec2 dir, float spd, float t) {
	// two phases offset by half a cycle, blended by a triangle weight so the reset is invisible
	float cycle = 0.9;
	float ph0 = fract(t / cycle);
	float ph1 = fract(t / cycle + 0.5);
	float w0 = 1.0 - abs(1.0 - 2.0 * ph0);
	float w1 = 1.0 - abs(1.0 - 2.0 * ph1);
	float adv = max(spd, 0.12);                       // slow water still wobbles a little
	vec2 o0 = dir * adv * ph0 * cycle;
	vec2 o1 = dir * adv * ph1 * cycle;
	vec2 g = vec2(0.0);
	for (int s = 0; s < 2; s++) {
		float sc = s == 0 ? 0.28 : 1.1;               // 3.5 m and 0.9 m periods
		float amp = s == 0 ? 0.7 : 0.45;
		vec2 a = texture(ripple_tex, (wxz - o0) * sc).xy * 2.0 - 1.0;
		vec2 b = texture(ripple_tex, (wxz - o1) * sc + 0.37).xy * 2.0 - 1.0;
		g += (a * w0 + b * w1) / max(w0 + w1, 0.001) * amp;
	}
	// ripple strength and frequency follow the speed: glassy in the pond, busy in the riffles
	float k = mix(0.25, 1.0, smoothstep(0.05, 1.4, spd));
	return normalize(vec3(-g.x * k * 0.9, 1.0, -g.y * k * 0.9));
}

float fr_foam_noise(sampler2D foam_tex, vec2 wxz, vec2 dir, float spd, float t) {
	float a = texture(foam_tex, (wxz - dir * (0.35 + spd * 0.5) * t) * 0.55).r;
	float b = texture(foam_tex, (wxz - dir * (0.2 + spd * 0.35) * t) * 1.9 + 0.5).r;
	return a * 0.6 + b * 0.4;
}

// view-space position of the depth-buffer surface at uv (gl_compat: depth is -1..1 NDC in Compatibility)
vec3 fr_view_from_depth(sampler2D depth_tex, vec2 uv, mat4 inv_proj, bool gl_compat) {
	float d = textureLod(depth_tex, uv, 0.0).x;
	vec3 ndc = vec3(uv * 2.0 - 1.0, gl_compat ? d * 2.0 - 1.0 : d);
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

// Short view-space ray march along the reflected ray against the depth buffer. xyz = colour, w = hit weight (0 = use the sky).
vec4 fr_ssr(sampler2D screen_tex, sampler2D depth_tex, vec3 view_pos, vec3 view_normal, mat4 proj, mat4 inv_proj, bool gl_compat, float dither) {
	vec3 r = reflect(normalize(view_pos), view_normal);
	if (r.z > 0.0) { return vec4(0.0); }              // reflects towards the camera: nothing on screen to hit
	float step_len = 0.35;
	vec3 p = view_pos + r * step_len * dither;
	for (int i = 0; i < 28; i++) {
		p += r * step_len;
		step_len *= 1.18;
		vec4 c = proj * vec4(p, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { return vec4(0.0); }
		vec3 sv = fr_view_from_depth(depth_tex, uv, inv_proj, gl_compat);
		float diff = sv.z - p.z;                         // > 0: the ray is behind the surface
		if (diff > 0.0 && diff < step_len * 1.5 + 0.3) {
			vec2 e = min(uv, 1.0 - uv);
			float edge = smoothstep(0.0, 0.1, min(e.x, e.y));
			vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
			return vec4(col, edge * clamp(1.0 + r.z * 2.0, 0.0, 1.0));
		}
	}
	return vec4(0.0);
}

FRWater fr_water_surface(
		vec3 wpos, vec3 view_pos, vec3 view_dir_world, mat4 view_m, mat4 proj, mat4 inv_proj, vec2 screen_uv, vec2 frag_xy, float t,
		sampler2D level_tex, sampler2D bed_tex, sampler2D flow_tex, sampler2D rockfoam_tex, sampler2D ripple_tex, sampler2D foam_tex,
		sampler2D screen_tex, sampler2D depth_tex, bool gl_compat, bool use_ssr,
		vec2 map_origin, float map_size, vec3 deep_scatter, float turbidity, float sun_up) {
	FRWater o;
	vec2 muv = (wpos.xz - map_origin) / map_size;
	float level = texture(level_tex, muv).r;
	float bed = texture(bed_tex, muv).r;
	float depth = level - bed;
	vec3 fl = texture(flow_tex, muv).rgb;
	vec2 dir = normalize(fl.xy * 2.0 - 1.0 + vec2(0.0001));
	float spd = fl.z * 2.5;
	o.alpha = 1.0;
	o.normal_world = vec3(0.0, 1.0, 0.0);
	o.foam = 0.0;
	if (depth <= 0.004) { o.alpha = 0.0; o.albedo = vec3(0.0); o.emission = vec3(0.0); o.roughness = 1.0; o.specular = 0.0; return o; }
	vec3 n = fr_flow_normal(ripple_tex, wpos.xz, dir, spd, t);
	// shallow edges are flatter (less wave over a bed that is almost dry)
	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, smoothstep(0.0, 0.25, depth)));
	o.normal_world = n;
	vec3 vn = normalize((view_m * vec4(n, 0.0)).xyz);

	// refraction: offset the screen sample by the normal x min(depth, 0.5); fall back when the offset lands on something in front of the water
	vec2 ruv = screen_uv + n.xz * 0.045 * min(depth, 0.5);
	vec3 sv = fr_view_from_depth(depth_tex, ruv, inv_proj, gl_compat);
	if (sv.z > view_pos.z + 0.02) { ruv = screen_uv; }
	vec3 bg = textureLod(screen_tex, ruv, 0.0).rgb;

	// Beer-Lambert along the refracted path
	float cosv = max(abs(view_dir_world.y), 0.25);
	float path = depth / cosv;
	vec3 sigma = FR_SIGMA + vec3(turbidity);
	vec3 T = exp(-sigma * path);
	// caustics lighten the lit bed seen through the water
	float caus = fr_bed_caustics(wpos.xz, depth, t, sun_up);
	vec3 transmitted = bg * T * (1.0 + caus * 2.2);
	float scatter_k = 1.0 - (T.r + T.g + T.b) / 3.0;

	// foam: banks (depth < 0.08), rocks (baked ring), drops (bed slope along the flow, with a trail downstream)
	float bank_w = mix(0.07, 0.15, smoothstep(0.1, 0.8, spd));          // still water (pond) gets a thinner rim than a riffle
	float f_bank = 1.0 - smoothstep(0.02, bank_w, depth + (fr_foam_noise(foam_tex, wpos.xz * 1.7, dir, spd, t) - 0.5) * 0.08);   // brief: depth < 0.08 m, noisy edge
	float f_rock = texture(rockfoam_tex, muv).r;
	float slope = 0.0;
	for (int k = 0; k < 4; k++) {
		vec2 q = muv - dir * (float(k) * 1.6) / map_size;
		float b1 = texture(bed_tex, q + dir / map_size).r;
		float b0 = texture(bed_tex, q - dir / map_size).r;
		slope = max(slope, (b0 - b1) * 0.5 * (1.0 - float(k) * 0.22));
	}
	float f_drop = smoothstep(0.08, 0.2, slope);
	float fm = max(max(f_bank, f_rock), f_drop);
	float fn = fr_foam_noise(foam_tex, wpos.xz, dir, spd, t);
	float thr = mix(0.72, 0.38, fm);
	float foam = smoothstep(thr, thr + 0.14, fn) * smoothstep(0.0, 0.35, fm);
	foam = clamp(foam, 0.0, 1.0) * 0.9;
	o.foam = foam;

	// reflection: short screen-space trace, sky fallback is the engine's specular (reflected_light_source = sky)
	float F = 0.02 + 0.98 * pow(1.0 - clamp(dot(vn, normalize(-view_pos)), 0.0, 1.0), 5.0);
	vec4 ssr = vec4(0.0);
	if (use_ssr) {
		float dither = fract(52.9829189 * fract(dot(frag_xy, vec2(0.06711056, 0.00583715))));
		ssr = fr_ssr(screen_tex, depth_tex, view_pos, vn, proj, inv_proj, gl_compat, dither);
	}
	o.albedo = deep_scatter * scatter_k * (1.0 - F);
	o.albedo = mix(o.albedo, vec3(0.9, 0.93, 0.95), foam);
	o.emission = (transmitted * (1.0 - F) + ssr.rgb * F * ssr.w) * (1.0 - foam);
	o.roughness = mix(0.03, 0.6, foam);
	o.specular = mix(0.25, 0.0, ssr.w * 0.8) * (1.0 - foam * 0.7);
	// shallow rim fades out into the bed so the waterline is soft
	o.alpha = smoothstep(0.004, 0.05, depth);
	return o;
}
