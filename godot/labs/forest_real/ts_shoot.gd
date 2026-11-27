extends SceneTree
## Software-GL evidence. args: absolute output directory, optional preset ids.
func _initialize() -> void:
	_run()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("TS stills require a real software-GL display; headless dummy renderer cannot capture images")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = load("res://ts_play.tscn").instantiate()
	root.add_child(scene)
	var ids: Array = range(1,11)
	if args.size() > 1:
		ids = []
		for i in range(1,args.size()): ids.append(int(args[i]))
	var rows: Array = []
	# Freeze shader wind/cloud time equally across A/B/C.
	Engine.time_scale = 0.0
	for id in ids:
		RenderingServer.render_loop_enabled = false
		scene.goto_preset(id)
		# Force a fresh desired-chunk pass before checking settled.
		scene.veg._update_streams()
		var count := 0
		while not scene.veg.is_settled() or count < 30:
			await process_frame
			scene.veg._update_streams()
			count += 1
			if count > 10000:
				push_error("TS settle timeout"); quit(1); return
		RenderingServer.render_loop_enabled = true
		for style in 3:
			scene.set_style(style)
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			var stats := FROverlay.sample(root)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var path := "%s/%s_preset%02d.jpg" % [out,["A","B","C"][style],id]
			img.save_jpg(path,0.92)
			stats["style"] = ["A","B","C"][style]
			stats["preset"] = id
			stats["camera"] = str(scene.cam.position)
			stats["settled"] = scene.veg.is_settled()
			stats["renderer"] = RenderingServer.get_current_rendering_method()
			stats["resolution"] = str(root.size)
			rows.append(stats)
			print("TS_SHOT ",JSON.stringify(stats))
			var f := FileAccess.open(out+"/metrics.json",FileAccess.WRITE)
			f.store_string(JSON.stringify(rows,"\t"))
	quit()
