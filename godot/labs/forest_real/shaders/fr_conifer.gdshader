shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "fr_common.gdshaderinc"
// Procedural fir: needle fronds drawn as an alpha-scissor pattern (central rib + slanted needles), trunk in the same mesh (UV2.y > 0.5).
// UV = frond coords (u across, v base to tip), UV2.x = inner shade. INSTANCE_CUSTOM.rgb tint, .a phase.
uniform float tree_height = 12.0;
uniform float sway = 0.03;
uniform vec3 needle_dark : source_color = vec3(0.04, 0.11, 0.045);
uniform vec3 needle_light : source_color = vec3(0.17, 0.31, 0.085);
uniform vec3 bark_color : source_color = vec3(0.13, 0.09, 0.06);
uniform float needle_spacing = 24.0;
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
	VERTEX.y += sin(TIME * 2.3 + ph + VERTEX.x * 7.0) * 0.004 * hh;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_bark = UV2.y;
	float circ = 6.2831853 * 0.024 * sc;
	float nrep = max(1.0, floor(circ / 1.6 + 0.5));
	v_buv = vec2(atan(VERTEX.z, VERTEX.x) / 6.2831853 * nrep, VERTEX.y * sc / 1.6);
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_hh = hh;
	v_ao = UV2.x;
}

float needles(vec2 uv) {
	float u = (uv.x - 0.5) * 2.0;
	float au = abs(u);
	float rib = smoothstep(0.07, 0.03, au);
	float s = fract(uv.y * needle_spacing - au * 3.4);
	float strand = smoothstep(0.0, 0.2, s) * smoothstep(0.7, 0.35, s);
	float reach = smoothstep(1.05, 0.5, au + uv.y * 0.3);
	return max(rib, strand * reach);
}

void fragment() {
	if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(v_d)) {
		discard;
	}
	if (v_bark > 0.5) {
		vec3 bc = bark_color * (0.7 + 0.6 * fr_hash12(floor(UV * vec2(30.0, 5.0))));
		float rg = 0.95;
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
		// moss on the wet side, low on the trunk; dark at the root (contact)
		float ms = smoothstep(0.15, 0.7, dot(normalize(v_wn.xz + vec2(0.0001)), moss_dir)) * (1.0 - smoothstep(0.1, 0.45, v_hh)) * 0.55;
		bc = mix(bc, vec3(0.10, 0.18, 0.05), ms);
		ALBEDO = bc * mix(0.45, 1.0, smoothstep(0.0, 0.12, v_hh));
		ROUGHNESS = rg;
	} else {
		if (needles(UV) < 0.5) {
			discard;
		}
		vec3 c = mix(needle_dark, needle_light, UV.y * 0.8 + fr_hash12(floor(UV * vec2(3.0, needle_spacing))) * 0.25) * v_tint;
		ALBEDO = c * (0.4 + 0.8 * v_ao) * mix(0.55, 1.0, smoothstep(0.0, 0.15, v_hh));
		ROUGHNESS = 0.8;
		BACKLIGHT = c * 0.4;
	}
}
