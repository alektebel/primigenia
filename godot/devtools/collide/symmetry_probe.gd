extends SceneTree
## Part symmetry probe (owner 2026-12-22): builds creatures at rest and compares the real meshes across the body's midplane (x = 0).
##   godot --headless --audio-driver Dummy --path godot --script res://devtools/collide/symmetry_probe.gd -- <job.json>  {out, bodies: [data ids]}
## A pair (the two sides of one part or leg) must be each other's mirror image; a midline part must be its own. Run by tools/eval/eval_symmetry.py.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var out := []
	for id in job.bodies:
		var c := Creature.new()
		root.add_child(c)
		var r: Dictionary = c.load_genome(JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id)))
		if not r.ok:
			out.append({"body": id, "error": str(r.get("error", ""))})
			continue
		c.pose_legs_rest()
		var rows := []
		if c.plan_kind != "radial":
			var groups := {}    # key -> {type, index, +1: verts, -1: verts}
			for e in c.parts:
				var g: Dictionary = groups.get_or_add("p%d" % e.index, {"type": e.type, "index": e.index, 1: PackedVector3Array(), -1: PackedVector3Array(), "sides": {}})
				_verts(c, e.node, g, int(e.side))
			for l in c.legs:
				var g: Dictionary = groups.get_or_add("l%d" % l.part_index, {"type": l.type, "index": l.part_index, 1: PackedVector3Array(), -1: PackedVector3Array(), "sides": {}})
				for n in [l.upper, l.lower, l.foot]:
					_verts(c, n, g, l.side)
			for k in groups:
				rows.append(_judge(groups[k]))
		out.append({"body": id, "plan": c.plan_kind, "rows": rows})
		c.queue_free()
		await process_frame
	var f := FileAccess.open(str(job.out), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()

func _verts(c: Node3D, node: Node, g: Dictionary, side: int) -> void:
	g.sides[side] = true
	var list: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		list.append(node)
	var inv := c.global_transform.affine_inverse()
	var acc: PackedVector3Array = g[side]
	for mi: MeshInstance3D in list:
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v in (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				acc.append(xf * v)
	g[side] = acc

## Largest distance from the mirrored points of `a` to the nearest point of `b` (grid search, cell = `cell`; capped at 4 cells).
func _miss(a: PackedVector3Array, b: PackedVector3Array, cell: float) -> Array:
	var grid := {}
	for p in b:
		grid.get_or_add(Vector3i((p / cell).floor()), []).append(p)
	var worst := 0.0
	var over := 0
	var n := 0
	var step := maxi(1, a.size() / 2500)
	for i in range(0, a.size(), step):
		var q := Vector3(-a[i].x, a[i].y, a[i].z)
		var k := Vector3i((q / cell).floor())
		var best := 4.0 * cell
		for ring in range(1, 5):
			for dx in range(-ring, ring + 1):
				for dy in range(-ring, ring + 1):
					for dz in range(-ring, ring + 1):
						if ring > 1 and maxi(absi(dx), maxi(absi(dy), absi(dz))) != ring:
							continue
						for p: Vector3 in grid.get(k + Vector3i(dx, dy, dz), []):
							best = minf(best, q.distance_to(p))
			if best <= ring * cell:
				break
		worst = maxf(worst, best)
		n += 1
		if best > cell:
			over += 1
	return [worst, float(over) / maxi(n, 1)]

func _judge(g: Dictionary) -> Dictionary:
	var a: PackedVector3Array = g[1]
	var b: PackedVector3Array = g[-1]
	var all := a.duplicate()
	all.append_array(b)
	if all.is_empty():
		return {"type": g.type, "index": g.index, "kind": "empty", "miss": 0.0, "share": 0.0, "tol": 0.0, "extent": 0.0}
	var box := AABB(all[0], Vector3.ZERO)
	var mean_x := 0.0
	for p in (a if not a.is_empty() else b):
		box = box.expand(p)
		mean_x += p.x
	var extent: float = box.size.length()
	mean_x /= maxf((a if not a.is_empty() else b).size(), 1)
	var kind := "pair" if g.sides.size() == 2 else "midline"
	var tol := maxf(0.006, 0.03 * extent)
	var m1: Array
	var m2: Array
	if kind == "pair":
		m1 = _miss(a, b, tol)
		m2 = _miss(b, a, tol)
	else:
		var one := a if not a.is_empty() else b
		m1 = _miss(one, one, tol)
		m2 = m1
	return {"type": g.type, "index": g.index, "kind": kind, "miss": maxf(m1[0], m2[0]), "share": maxf(m1[1], m2[1]), "tol": tol, "extent": extent, "mean_x": mean_x}
