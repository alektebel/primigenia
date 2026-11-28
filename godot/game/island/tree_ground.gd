class_name TreeGround
extends RefCounted
## look-1128 (owner note 1c70b6, "the others were floating"): the base of a tree against the terrain that is DRAWN.
## The terrain is a geomipmapped mesh (terrain_chunks.gd): beyond 78 m a chunk is drawn from a coarser lattice (2, 4, 8 .. visual cells, with a
## geomorph into the next one), and on a convex rise that surface lies below the fine ground a trunk was placed on, so the tree hangs in the air
## (measured on the Star massif: 10 % of the trees float more than 2.6 m at 600 m, up to 13 m on ridges; valley ring up to 3.5 m).
## The trees' vertex stage (shaders/tree_ground.gdshaderinc) carries each instance onto the drawn surface. This file is its CPU mirror
## (same lattice, same triangle diagonal, same thresholds) and binds the uniforms. Placement only: no tree changes shape or colour.
const THRESHOLDS := [130.0, 280.0, 600.0, 1200.0, 2400.0, 3800.0]   # terrain_chunks.gd
const NEAR := 78.0       # 0.6 x the first threshold: inside it the terrain is the fine mesh and nothing moves

## Sets the uniforms of tree_ground.gdshaderinc on a tree material. `data` is a TerrainData; without a visual heightfield the shift stays off.
static func bind(m: ShaderMaterial, data) -> void:
	if m == null or data == null or data.vn == 0 or data.vheight_tex == null:
		return
	m.set_shader_parameter("tg_vheight", data.vheight_tex)
	m.set_shader_parameter("tg_n", data.vn)
	m.set_shader_parameter("tg_cell", data.vcell)
	m.set_shader_parameter("tg_half", data.half)
	m.set_shader_parameter("tg_hmin", data.vh_min)
	m.set_shader_parameter("tg_hrange", data.vh_range)

## Height of the terrain mesh at (x, z) when drawn at lattice step `step` (visual cells): `visual_ground` for 1.
static func lattice(data, x: float, z: float, step: int) -> float:
	if data.vn == 0 or step <= 1:
		return data.visual_ground(x, z)
	var u: float = (x + data.half) / data.vcell - 0.5
	var v: float = (z + data.half) / data.vcell - 0.5
	var s := float(step)
	var i := clampi(int(floor(u / s)) * step, 0, data.vn - 1)
	var j := clampi(int(floor(v / s)) * step, 0, data.vn - 1)
	var fu := clampf((u - float(i)) / s, 0.0, 1.0)
	var fv := clampf((v - float(j)) / s, 0.0, 1.0)
	var i1 := mini(i + step, data.vn - 1)
	var j1 := mini(j + step, data.vn - 1)
	var h00: float = data._vh(i, j)
	var h10: float = data._vh(i1, j)
	var h01: float = data._vh(i, j1)
	var h11: float = data._vh(i1, j1)
	if fu >= fv:
		return h00 + fu * (h10 - h00) + fv * (h11 - h10)
	return h00 + fv * (h01 - h00) + fu * (h11 - h01)

## The terrain height drawn at (x, z) for a viewer `d` metres away: the LOD's lattice, morphing into the next from 0.6 T to 0.9 T.
static func drawn_ground(data, x: float, z: float, d: float) -> float:
	var lod := 0
	while lod < THRESHOLDS.size() and d >= THRESHOLDS[lod]:
		lod += 1
	var step := 1 << lod
	var cur := lattice(data, x, z, step)
	if lod < THRESHOLDS.size():
		var t := smoothstep(0.6 * THRESHOLDS[lod], 0.9 * THRESHOLDS[lod], d)
		if t > 0.0:
			cur = lerpf(cur, lattice(data, x, z, step * 2), t)
	return cur

## What the vertex stage adds to a tree at (x, z) seen from `d` metres: drawn terrain minus the fine ground it was placed on.
static func shift(data, x: float, z: float, d: float) -> float:
	if data.vn == 0 or d < NEAR:
		return 0.0
	return drawn_ground(data, x, z, d) - data.visual_ground(x, z)
