extends SceneTree
## Still shots of the lab presets. usage: godot --path . --script res://fr_shoot.gd -- <out dir> [preset ids e.g. 1 2 3 4] [frames]
## Env FR_TIER / FR_VEG as in fl_play. Writes <out>/<preset>.jpg. Run with xvfb (see run.sh).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "out"
	var ids: Array = []
	var frames := 12
	for i in range(1, args.size()):
		if args[i].begins_with("f="):
			frames = int(args[i].substr(2))
		else:
			ids.append(int(args[i]))
	if ids.is_empty():
		ids = [1, 2, 3, 4, 5, 6, 7, 8]
	DirAccess.make_dir_recursive_absolute(out)
	var scn: Node = load("res://fl_play.tscn").instantiate()
	root.add_child(scn)
	_run(scn, out, ids, frames)

func _run(scn: Node, out: String, ids: Array, frames: int) -> void:
	for _i in 10:
		await process_frame
	for id in ids:
		scn.goto_preset(id)
		var waited := 0
		while waited < frames or (scn.veg != null and not scn.veg.is_settled() and waited < 900):
			await process_frame
			waited += 1
		for _i in 4:
			await process_frame
		# frame time over 8 frames (software GL: layout runs only, the RTX number is the owner's)
		var t0 := Time.get_ticks_usec()
		for _i in 8:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 8000.0
		var st := FROverlay.sample(root)
		var img := root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/preset%d.jpg" % [out, id], 0.9)
		var pr: Dictionary = scn.PRESETS[id]
		print("PRESET %d xz=(%.1f, %.1f) eye=%.1f yaw=%.1f pitch=%.1f" % [id, pr["xz"].x, pr["xz"].y, pr["eye"], pr["yaw"], pr["pitch"]])
		print("STATS preset=%d frame_ms=%.0f cpu_ms=%.1f gpu_ms=%.1f draw_calls=%d objects=%d prims=%d tex_mb=%.0f vid_mb=%.0f instances=%s" % [id, ms, st["cpu_ms"], st["gpu_ms"], st["draw_calls"], st["objects"], st["prims"], st["tex_mb"], st["vid_mb"], scn.veg.stats if scn.veg else "-"])
		print(FRTerrain.texel_density())
		print("shot ", id, " ", scn.PRESETS[id]["name"], " waited frames, stats ", scn.veg.stats if scn.veg else "-")
	quit()
