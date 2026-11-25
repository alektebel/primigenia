extends SceneTree
## Cost of the leg meshes (docs/briefs/body-parts-2.md): triangles of all leg and foot meshes, triangles of the whole creature and the
## mean build time (load_genome), per genome, at one F10 `joints` level.
##   godot --headless --path godot --script res://creature/tools/leg_cost.gd -- <level> <genome.json>...
func _initialize() -> void:
	_run()

func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var m: Mesh = (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for ch in n.get_children():
		t += _tris(ch)
	return t

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	CreatureJoints.set_level_name(a[0])
	var sum_leg := 0
	var sum_all := 0
	var sum_ms := 0.0
	for gi in range(1, a.size()):
		var txt := FileAccess.get_file_as_string(a[gi])
		var ms := 0.0
		var leg_t := 0
		var all_t := 0
		for k in 8:
			var c := Creature.new()
			root.add_child(c)
			var t0 := Time.get_ticks_usec()
			c.load_genome(txt)
			if k > 0:   # the first build warms the caches
				ms += (Time.get_ticks_usec() - t0) / 1000.0
			if k == 0:
				leg_t = 0
				for l in c.legs:
					leg_t += _tris(l.upper) + _tris(l.lower) + _tris(l.foot)
				all_t = _tris(c)
			c.queue_free()
			await process_frame
		ms /= 7.0
		print("%-14s legs %6d tris, creature %7d tris, build %.1f ms" % [a[gi].get_file().get_basename(), leg_t, all_t, ms])
		sum_leg += leg_t
		sum_all += all_t
		sum_ms += ms
	print("TOTAL %s: legs %d tris, creature %d tris, build %.1f ms" % [a[0], sum_leg, sum_all, sum_ms])
	quit()
