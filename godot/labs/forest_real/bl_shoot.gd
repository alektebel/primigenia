extends SceneTree
## Same measurement procedure as fr_shoot.gd, 1080p via --resolution.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var ids: Array = []
	for i in range(1, args.size()):
		ids.append(int(args[i]))
	if ids.is_empty():
		ids = [1, 2, 3, 4, 5, 6]
	var scene: Node = load("res://bl_play.tscn").instantiate()
	root.add_child(scene)
	_run(scene, out, ids)

func _run(scene: Node, out: String, ids: Array) -> void:
	var results := []
	for _i in 6:
		await process_frame
	for id in ids:
		scene.goto_preset(id)
		for _i in 4:
			await process_frame
		var waited := 0
		while scene.veg and not scene.veg.is_settled() and waited < 160:
			await process_frame
			waited += 1
		for _i in 12:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for _i in 8:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 8000.0
		var stats := FROverlay.sample(root)
		stats["preset"] = id
		stats["frame_ms"] = ms
		stats["scatter"] = scene.veg.stats.duplicate() if scene.veg else {}
		stats["settled"] = scene.veg.is_settled() if scene.veg else true
		results.append(stats)
		root.get_texture().get_image().save_jpg("%s/preset%d.jpg" % [out, id], .94)
		print("BL_STATS ", JSON.stringify(stats))
	var file := FileAccess.open(out + "/stats.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "\t"))
	quit()
