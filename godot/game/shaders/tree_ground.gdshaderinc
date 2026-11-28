// look-1128 (owner note 1c70b6, "the others were floating"): a tree base follows the terrain MESH, not the fine ground it was placed on.
// Beyond 78 m the terrain is drawn from coarser lattices (terrain_chunks.gd THRESHOLDS 130 / 280 / 600 / 1200 / 2400 / 3800 m, geomorph between
// 0.6 T and 0.9 T, terrain_vertex.gdshaderinc), and on a convex rise that coarse surface lies below the fine ground the trunk stands on: the tree
// hangs in the air. `tg_shift` is how far the mesh at this distance is from the fine surface; the tree's vertex stage adds it to every vertex,
// so the base stays where the instance put it relative to the ground that is drawn (placement only: no tree changes shape).
// The CPU mirror is tree_ground.gd (`shift`), which the test reads. tg_n = 0 leaves it off (islands without a visual heightfield).
uniform sampler2D tg_vheight : filter_nearest;
uniform int tg_n = 0;
uniform float tg_cell = 1.0;
uniform float tg_half = 0.0;
uniform float tg_hmin = 0.0;
uniform float tg_hrange = 0.0;

float tg_h(ivec2 ij) {
	return tg_hmin + tg_hrange * texelFetch(tg_vheight, clamp(ij, ivec2(0), ivec2(tg_n - 1)), 0).r;
}

float tg_lattice(vec2 xz, int step) {
	vec2 uv = (xz + tg_half) / tg_cell - 0.5;
	float fs = float(step);
	ivec2 i0 = clamp(ivec2(floor(uv / fs)) * step, ivec2(0), ivec2(tg_n - 1));
	vec2 f = clamp((uv - vec2(i0)) / fs, 0.0, 1.0);
	ivec2 i1 = min(i0 + ivec2(step), ivec2(tg_n - 1));
	float h00 = tg_h(i0);
	float h10 = tg_h(ivec2(i1.x, i0.y));
	float h01 = tg_h(ivec2(i0.x, i1.y));
	float h11 = tg_h(i1);
	return f.x >= f.y ? h00 + f.x * (h10 - h00) + f.y * (h11 - h10) : h00 + f.y * (h01 - h00) + f.x * (h11 - h01);
}

float tg_shift(vec2 xz, float d) {
	if (tg_n == 0 || d < 78.0) {
		return 0.0;
	}
	int lod = d < 130.0 ? 0 : (d < 280.0 ? 1 : (d < 600.0 ? 2 : (d < 1200.0 ? 3 : (d < 2400.0 ? 4 : (d < 3800.0 ? 5 : 6)))));
	float t_end = lod == 0 ? 130.0 : (lod == 1 ? 280.0 : (lod == 2 ? 600.0 : (lod == 3 ? 1200.0 : (lod == 4 ? 2400.0 : 3800.0))));
	float t = lod < 6 ? smoothstep(0.6 * t_end, 0.9 * t_end, d) : 0.0;
	int step = 1 << lod;
	float cur = tg_lattice(xz, step);
	if (t > 0.0) {
		cur = mix(cur, tg_lattice(xz, step * 2), t);
	}
	return cur - tg_lattice(xz, 1);
}

// Vertex-stage helper: the model-space y offset that carries the instance onto the drawn terrain (the instance's y scale divides it out).
float tg_offset(mat4 model, vec3 cam) {
	float sy = max(length(model[1].xyz), 1e-4);
	return tg_shift(model[3].xz, length(model[3].xyz - cam)) / sy;
}

// The terrain surface that is DRAWN at xz for a viewer d metres away (the visual heightfield through the LOD lattice); callers fall back to the
// simulation's ground_tri when the uniforms are not bound. Water uses it so it lies on what is seen, not on the coarser simulation cells.
float tg_drawn(vec2 xz, float d, float fallback) {
	if (tg_n == 0) {
		return fallback;
	}
	return tg_lattice(xz, 1) + tg_shift(xz, d);
}
