extends RefCounted
## Stands a plant or a rock on the drawn ground, whatever its mesh and the slope (owner notes dfd5ec and fa00b5, "bushes floating"). Read by island_props.gd and
## paint_forest.gd; every placed thing is checked by game/tests/props_ground_test.gd, with these tolerances.
const BASE := 0.08            # share of the mesh height that counts as its base
const HANG := 0.30            # m the farthest base point (the downhill side) may stand over the ground: the crown tolerance test_paint_forest.gd has had since 2026-12-19
const SHOW := 0.5             # at least this share of a thing stands over the ground at its middle, or it is not placed (STARTING VALUE)
const POINTS := 12

## The ground's up over a disc of radius `r`: a wide, low plant lies along its slope.
static func up_at(d, x: float, z: float, r: float) -> Vector3:
	return Vector3(d.visual_ground(x - r, z) - d.visual_ground(x + r, z), 2.0 * r, d.visual_ground(x, z - r) - d.visual_ground(x, z + r)).normalized()

## The base of a mesh: of the vertices in its lowest BASE, the lowest one and the outermost in each of POINTS directions.
static func base_of(mesh: ArrayMesh) -> PackedVector3Array:
	var box := mesh.get_aabb()
	var low := PackedVector3Array()
	for k in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			if v.y <= box.position.y + BASE * box.size.y:
				low.append(v)
	var out := PackedVector3Array()
	var least := low[0]
	for v in low:
		if v.y < least.y:
			least = v
	out.append(least)
	for q in POINTS:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, q * TAU / POINTS)
		var best := low[0]
		for v in low:
			if v.dot(dir) > best.dot(dir):
				best = v
		out.append(best)
	return out

## Heights of the base points over the drawn ground: x the nearest, y the farthest.
static func gaps(d, at: Transform3D, base: PackedVector3Array) -> Vector2:
	var out := Vector2(INF, -INF)
	for v in base:
		var w := at * v
		var g: float = w.y - d.visual_ground(w.x, w.z)
		out = Vector2(minf(out.x, g), maxf(out.y, g))
	return out

## Share of the thing that stands over the ground at its middle.
static func shown(d, at: Transform3D, mesh: ArrayMesh) -> float:
	var box := mesh.get_aabb()
	var c := box.get_center()
	var top := at * Vector3(c.x, box.end.y, c.z)
	return (top.y - d.visual_ground(top.x, top.z)) / maxf((at.basis * Vector3(0, box.size.y, 0)).length(), 0.01)
