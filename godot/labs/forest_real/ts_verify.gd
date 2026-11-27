extends SceneTree
## Headless structural gates only. This cannot certify shader compilation or appearance.
var failures := 0
var checks := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	_run()

func _run() -> void:
	var scene: Node = load("res://ts_play.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var veg: TSVeg = scene.veg
	check(veg != null,"style vegetation exists")
	for old in veg.replacements:
		var mesh: Mesh = veg.replacements[old]
		var at: int = old.surface_get_array_index_len(0)/3
		var bt: int = mesh.surface_get_array_index_len(0)/3
		print("TS_BUDGET A=",at," B=",bt)
		check(bt <= at,"B per-mesh triangle budget %d > %d" % [bt,at])
		check(mesh.get_surface_count() == old.get_surface_count(),"surface count unchanged")
		var arrays := mesh.surface_get_arrays(0)
		for n in arrays[Mesh.ARRAY_NORMAL]:
			check(n.is_finite() and absf(n.length()-1) < 0.01,"unit finite soft normal")
	for pine in [true,false]:
		for detail in 3:
			var a := TSMeshes.tree(215,detail,pine).surface_get_arrays(0)
			var b := TSMeshes.tree(215,detail,pine).surface_get_arrays(0)
			check(a[Mesh.ARRAY_VERTEX] == b[Mesh.ARRAY_VERTEX],"seeded mesh byte repeat")
	var baseline := FRVeg.new()
	baseline.data = scene.data
	baseline.cam = scene.cam
	# Use identical noise, lone firs, and source-height metadata as build().
	baseline._n_dens = veg._n_dens
	baseline._lone_firs = veg._lone_firs
	baseline._tree_meshes = veg._tree_meshes
	var trees := 0
	var geometry_a := 0
	var geometry_b := 0
	var species_counts := [0,0,0,0,0]
	for z in 16:
		for x in 16:
			var a := baseline._gen_tree_chunk(x,z)
			var b := veg._gen_tree_chunk(x,z)
			trees += b["count"]
			for k in 5:
				var count: int = b["bufs"][k].size()/16
				species_counts[k] += count
				var ts: Dictionary = veg._tree_meshes["conifer" if k<3 else "broadleaf"]
				var variant := k if k<3 else k-3
				for old in [ts["hi"][variant],ts["mid"][variant],ts["far"]]:
					geometry_a += count * old.surface_get_array_index_len(0)/3
					geometry_b += count * veg.replacements[old].surface_get_array_index_len(0)/3
			check(a["bufs"] == b["bufs"],"A/B/C instance buffers identical")
	print("TS_LAYOUT tree instances=",trees," chunks=256")
	print("TS_GEOMETRY all_lods_A=",geometry_a," all_lods_B=",geometry_b," species_counts=",species_counts)
	baseline.free()
	# Settle all live streaming jobs before teardown, including a camera move.
	for id in [1,2,3,4,5,6,7,8,9,10]:
		scene.goto_preset(id)
		print("TS_PRESET ",id," ",JSON.stringify(scene.PRESETS[id]))
		check(scene.cam.position.is_finite(),"finite preset camera")
		check(absf(scene.cam.position.y-scene.data.h(scene.cam.position.x,scene.cam.position.z)-scene.PRESETS[id]["eye"]) < 0.001,"preset eye height")
		scene.veg._update_streams()
		var waited := 0
		while not veg.is_settled() or waited < 4:
			await process_frame
			waited += 1
			if waited > 20000: check(false,"stream timeout"); break
		for style in 3:
			var ev := InputEventKey.new()
			ev.keycode = KEY_T
			ev.pressed = true
			scene._unhandled_input(ev)
			check(veg.style == scene.tree_style,"T style state")
			for ring in scene._far_original:
				check(ring.material_override == (scene._far_original[ring] if veg.style == 0 else scene._far_painted),"far-ring style restored")
			for holder in veg.get_children():
				var nodes: Array = [holder]
				nodes.append_array(holder.get_children())
				for mi in nodes:
					if mi.has_meta("ts_original"):
						var old: Mesh = mi.get_meta("ts_original")
						check(mi.multimesh.mesh == (old if veg.style == 0 else veg.replacements[old]),"live style mesh swap")
		var grass := InputEventKey.new()
		grass.keycode = KEY_G
		grass.pressed = true
		scene._unhandled_input(grass)
		check(veg.grass_b,"G painted grass enabled")
		scene._unhandled_input(grass)
		check(not veg.grass_b,"G original grass restored")
	print("TS_VERIFY checks=",checks," failures=",failures)
	quit(1 if failures else 0)
