shader_type spatial;
#ifdef RENDERER_COMPATIBILITY
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
#else
render_mode cull_disabled, world_vertex_coords;
#endif
#define WORLD_LIT
#include "fl_look.gdshaderinc"
// Trees, shrubs, logs, rocks, roots. COLOR (mesh) = tint rgb + baked light a; INSTANCE_CUSTOM.rgb = leaf colour (kind 0) or tint (kind 1).
// LOD cross-fade: vis = smoothstep(in0, in1, d) * (1 - smoothstep(out0, out1, d)) on the camera distance of the instance origin,
// drawn as a screen-door dither (no popping, no alpha sorting). The incoming mesh keeps dither >= 1 - in, the outgoing one dither < out:
// the two are exactly complementary, so a fade is never a hole or a double.
uniform int kind = 0;                        // 0 foliage tree / shrub (bark = dark vertex colour), 1 plain albedo (rock, log, roots)
uniform vec4 lod = vec4(-1.0, -0.5, 100000.0, 100001.0);   // in0, in1, out0, out1
uniform float moss = 0.0;
uniform float sway = 1.0;
varying float v_in;
varying float v_out;
varying vec3 wp;
varying vec3 v_n;
varying float v_ao;
varying vec3 v_col;
varying float v_y;
varying vec3 v_inst;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	v_in = smoothstep(lod.x, lod.y, d);
	v_out = 1.0 - smoothstep(lod.z, lod.w, d);
	float hgt = length(MODEL_MATRIX[1].xyz);
	float rel = max(VERTEX.y - origin.y, 0.0) / max(hgt, 0.01);
	float ph = origin.x * 0.31 + origin.z * 0.17;
	float gust = sin(origin.x * 0.05 + origin.z * 0.04 + fl_time * 0.9) * 0.5 + 0.5;
	float sw = (sin(fl_time * 1.3 + ph) * 0.5 + gust * 0.6) * sway;
	vec3 p = VERTEX;
	p.x += sw * rel * rel * hgt * 0.018;
	p.z += sw * rel * rel * hgt * 0.008;
	VERTEX = p;
	wp = p;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_ao = COLOR.a;
	v_col = COLOR.rgb;
	v_y = rel;
	v_inst = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float dth = dither(FRAGCOORD.xy);
	if (dth < 1.0 - v_in || dth >= v_out) {
		discard;
	}
	float wood = step(v_col.b, 0.26);
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 albedo;
	if (kind == 0) {
		albedo = mix(v_col * v_inst, v_col, wood);
	} else {
		albedo = v_col * v_inst;
		if (moss > 0.0) {
			float m = smoothstep(0.25, 0.7, n.y + (vnoise(wp.xz * 4.0 + wp.y) - 0.5) * 0.5) * moss;
			albedo = mix(albedo, vec3(0.06, 0.14, 0.03) * (0.7 + 0.6 * vnoise(wp.xz * 9.0)), m);
		}
	}
	float ndl = clamp(dot(n, fl_sun_dir) * 0.5 + 0.5, 0.0, 1.0);
	float ramp = 0.30 + 0.85 * ndl * ndl;
	float ao = mix(0.35, 1.0, v_ao);
	vec3 lit = albedo * ramp * ao * mix(vec3(0.9, 0.95, 1.1), vec3(1.12, 1.03, 0.88), ndl);
	if (kind == 0 && wood < 0.5) {
		// leaf speckle
		lit *= 0.82 + 0.34 * vnoise(wp.xz * 2.2 + wp.y * 1.7);
	}
	ALBEDO = FL_OUT(lit, albedo * mix(0.55, 1.0, v_ao));
	ROUGHNESS = 0.85;
	BACKLIGHT = albedo * 0.2 * (1.0 - wood);
}
