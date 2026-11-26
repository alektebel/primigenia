shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
// Procedural broadleaf canopy clumps: ragged alpha-scissor "leaf" pattern, per-tree hue (INSTANCE_CUSTOM.rgb), trunk in the same mesh
// (UV2.y > 0.5 = bark). UV2.x = ambient occlusion inside the crown.
uniform float tree_height = 12.0;
uniform float sway = 0.03;
uniform float leaf_scale = 26.0;
uniform float hole = 0.10;
uniform vec3 bark_color : source_color = vec3(0.17, 0.12, 0.08);
uniform bool far_lod = false;
varying vec3 v_tint;
varying float v_d;
varying float v_bark;
varying float v_ao;
varying vec2 v_buv;
varying vec3 v_wn;
varying float v_hh;
// scanned bark (Poly Haven, CC0): albedo RGB + height A, DirectX normal RGB + roughness A (the packing used for Terrain3D); cylinder-mapped, one repeat per 1.6 m
uniform sampler2D bark_ah : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_bark_tex = true;
uniform vec2 moss_dir = vec2(0.6, 0.8);   // moss grows on this side of the trunk (wet side)

void vertex() {
	vec3 wpos = MODEL_MATRIX[3].xyz;
	v_d = length(wpos - CAMERA_POSITION_WORLD);
	float sc = length(MODEL_MATRIX[1].xyz);
	float hh = clamp(VERTEX.y * sc / tree_height, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.a * 6.2831;
	float w = fr_wind(wpos + vec3(ph), TIME * 0.7);
	VERTEX.xz += wind_dir * w * sway * hh * hh * tree_height / sc;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_bark = UV2.y;
	float circ = 6.2831853 * 0.024 * sc;
	float nrep = max(1.0, floor(circ / 1.6 + 0.5));
	v_buv = vec2(atan(VERTEX.z, VERTEX.x) / 6.2831853 * nrep, VERTEX.y * sc / 1.6);
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_hh = hh;
	v_ao = UV2.x;
}

float leaf(vec2 uv) {
	vec2 g = uv * leaf_scale;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = fr_hash12(id);
	float a = r * 6.2831;
	vec2 q = vec2(cos(a) * f.x + sin(a) * f.y, -sin(a) * f.x + cos(a) * f.y) * vec2(1.0, 2.0);
	return smoothstep(0.85, 0.3, length(q) * 0.8 + (fr_hash12(id + 7.0) - 0.5) * 0.3);
}

void fragment() {
	if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(v_d)) {
		discard;
	}
	if (v_bark > 0.5) {
		vec3 bc = bark_color * (0.7 + 0.6 * fr_hash12(floor(UV * vec2(40.0, 6.0))));
		float rg = 0.9;
		if (use_bark_tex) {
			bc = texture(bark_ah, v_buv).rgb * 0.9;
			vec4 nr = texture(bark_nr, v_buv);
			// the trunk meshes carry no tangents: build the frame from the radial normal (u runs round the trunk, v up it)
			vec3 nm = nr.rgb * 2.0 - 1.0;
			nm.y = -nm.y;                                  // DirectX -> OpenGL
			vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			vec3 tt = normalize(cross(NORMAL, up_v) + vec3(0.00001));
			vec3 bb = cross(tt, NORMAL);
			NORMAL = normalize(tt * nm.x + bb * nm.y + NORMAL * nm.z);
			rg = nr.a;
		}
		float ms = smoothstep(0.15, 0.7, dot(normalize(v_wn.xz + vec2(0.0001)), moss_dir)) * (1.0 - smoothstep(0.1, 0.45, v_hh)) * 0.5;
		bc = mix(bc, vec3(0.10, 0.18, 0.05), ms);
		ALBEDO = bc * mix(0.45, 1.0, smoothstep(0.0, 0.12, v_hh));
		ROUGHNESS = rg;
	} else {
		float lp = far_lod ? 1.0 : leaf(UV);
		float cutoff = hole;
		if (lp < cutoff) {
			discard;
		}
		float variation = 0.75 + 0.5 * fr_hash12(floor(UV * leaf_scale));
		vec3 c = v_tint * variation * (0.35 + 0.75 * v_ao);
		ALBEDO = c;
		ROUGHNESS = 0.7;
		BACKLIGHT = c * 0.45;
	}
}
