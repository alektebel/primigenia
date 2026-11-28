// Terrain vertex stage, shared byte for byte by terrain_body (self-lit tiers) and terrain_lit (engine-lit tier): the geomorph and the skirts.
// GPU-displaced geomipmapped terrain: flat grid chunks, heights from vheight_tex.
#include "res://game/shaders/terrain_maps.gdshaderinc"

varying vec3 wp;

// Geomorph (terrain_chunks.gd): this LOD's grid step in visual cells and the distance T at which the chunk drops to the next LOD
// (0 for the coarsest). Vertices slide onto the coarser lattice between 0.6 T and 0.9 T, so a switch (at 0.9 T down, 1.1 T up)
// happens between identical surfaces and does not pop.
uniform int lod_step = 1;
uniform float morph_range = 0.0;

void vertex() {
	// UV2.x = 1 marks skirt vertices; UV2.y carries the skirt depth in metres.
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 ij = clamp(ivec2(round((xz + MAP_HALF) / VIS_CELL - 0.5)), ivec2(0), ivec2(VIS_N - 1));
	float hv = vis_h(ij);
	if (morph_range > 0.0) {
		float d = distance(vec3(xz.x, hv, xz.y), CAMERA_POSITION_WORLD);
		float t = smoothstep(0.6 * morph_range, 0.9 * morph_range, d);
		if (t > 0.0) {
			hv = mix(hv, vground_coarse(xz, lod_step * 2), t);
		}
	}
	VERTEX.y = hv - UV2.x * UV2.y;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
