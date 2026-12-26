extends "res://game/tests/soak_render.gd"
# What each view sends to the GPU, counted without drawing (headless, so a busy machine changes nothing): for every visible GeometryInstance3D whose box is in the camera's
# frustum and range, its surfaces (draw calls) and triangles, by group. No shadow passes. docs/briefs/alpha-shell-result.md compares it with a drawn frame.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/view_counts.gd -- quality=low giant [groups] [json=<file>]
var tris := {}
var all := {}

func _measure(_n := 1) -> Dictionary:
	return {"draws": 0, "prims": 0, "objects": 0, "ms": 0.0}

func _tri(mesh: Mesh) -> int:
	if not tris.has(mesh):
		var n := 0
		for s in mesh.get_surface_count():
			var k: int = mesh.surface_get_array_index_len(s) if mesh is ArrayMesh else 0
			if k == 0:
				k = mesh.surface_get_array_len(s) if mesh is ArrayMesh else (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			n += k / 3
		tris[mesh] = n
	return tris[mesh]

func _count() -> Dictionary:
	var cam: Camera3D = island.camera
	cam.make_current()
	var size := Vector2(1280, 720)
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var tx := ty * size.x / size.y
	var planes := [Vector3(0, 0, -1), Vector3(1, 0, -tx).normalized(), Vector3(-1, 0, -tx).normalized(), Vector3(0, 1, -ty).normalized(), Vector3(0, -1, -ty).normalized()]
	var out := {}
	for g in island.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var many := 1
		if g is MeshInstance3D:
			mesh = g.mesh
		elif g is MultiMeshInstance3D and g.multimesh != null:
			mesh = g.multimesh.mesh
			many = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		if mesh == null or many == 0:
			continue
		var box: AABB = g.custom_aabb if g.custom_aabb.has_volume() else (g.multimesh.get_aabb() if g is MultiMeshInstance3D else mesh.get_aabb())
		var world: AABB = g.global_transform * box
		var dist: float = world.get_center().distance_to(cam.global_position)      # as the engine: range is measured to the middle of the box
		if (g.visibility_range_end > 0.0 and dist > g.visibility_range_end + g.visibility_range_end_margin) or dist < g.visibility_range_begin - g.visibility_range_begin_margin:
			continue
		var seen := true
		for p: Vector3 in planes:
			var best := -INF
			for i in 8:
				best = maxf(best, p.dot(inv * world.get_endpoint(i)))
			if best < 0.0:
				seen = false
				break
		if not seen:
			continue
		var n: Node = g
		while n.get_parent() != island:
			n = n.get_parent()
		var key := str(n.name).rstrip("0123456789@")
		if n.get_script() != null:
			key = n.get_script().resource_path.get_file().get_basename()
		if key == "island_props":
			key += " " + str(g.name).rstrip("0123456789@_")
		if not out.has(key):
			out[key] = [0, 0, 0]
		out[key][0] += mesh.get_surface_count()
		out[key][1] += _tri(mesh) * many
		out[key][2] += many
	return out

func _memory() -> void:
	pass

func _shot(name: String) -> void:
	var c := _count()
	var sum := [0, 0]
	for k in c:
		sum[0] += c[k][0]
		sum[1] += c[k][1]
	all[name] = {"sum": sum, "groups": c}
	print("COUNT %s draws=%d tris=%d" % [name, sum[0], sum[1]])
	if "groups" in OS.get_cmdline_user_args():
		var keys := c.keys()
		keys.sort_custom(func(a, b): return c[a][1] > c[b][1])
		for k in keys.slice(0, 14):
			print("   %-44s draws=%-5d tris=%-8d instances=%d" % [k, c[k][0], c[k][1], c[k][2]])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("json="):
			FileAccess.open(a.trim_prefix("json="), FileAccess.WRITE).store_string(JSON.stringify(all))
