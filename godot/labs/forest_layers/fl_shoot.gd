extends SceneTree
## Stills, timings and camera moves of the forest layers lab (software GL only).
##   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy \
##     --rendering-driver opengl3 --resolution 1280x720 --path godot/labs/forest_layers --script res://fl_shoot.gd -- <look> <layers|today> <out dir> [shot ids, comma separated]
## looks: meadow, air, night
const Scene := preload("res://fl_scene.gd")
const Looks := preload("res://fl_looks.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var look := a[0] if a.size() > 0 else "meadow"
	var mode := a[1] if a.size() > 1 else "layers"
	var out := a[2] if a.size() > 2 else "user://shots"
	var only: PackedStringArray = a[3].split(",") if a.size() > 3 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(out)
	var spec: Dictionary = Looks.spec(look, mode == "layers")
	var sc := Scene.new()
	sc.build(root, spec.cfg)
	Looks.apply(sc, spec)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = spec.get("fov", 72.0)
	cam.near = 0.08
	cam.far = 30000.0
	var report := {"look": look, "mode": mode, "stats": sc.stats, "shots": {}}
	print("build ms: rule %d terrain %d place %d" % [sc.stats.t_rulemap_ms, sc.stats.t_terrain_ms, sc.stats.t_place_ms])
	for shot in spec.shots:
		if only.size() > 0 and not (shot.id in only):
			continue
		_place(cam, sc, shot)
		for i in 3:
			await process_frame
		var ms := []
		for i in 3:
			var t0 := Time.get_ticks_usec()
			await process_frame
			ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		var img: Image = root.get_texture().get_image()
		img.save_jpg("%s/%s_%s_%s.jpg" % [out, look, mode, shot.id], 0.92)
		ms.sort()
		report.shots[shot.id] = {
			"frame_ms_median": ms[1],
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"objects": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		}
		print(shot.id, " ", report.shots[shot.id])
	var f := FileAccess.open("%s/%s_%s_report.json" % [out, look, mode], FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	quit()

static func _place(cam: Camera3D, sc, shot: Dictionary) -> void:
	var p: Vector3 = shot.pos
	if shot.get("eye", -1.0) >= 0.0:
		p.y = sc.world.height(p.x, p.z) + float(shot.eye)
	cam.global_position = p
	cam.look_at(shot.target, Vector3.UP)
	RenderingServer.global_shader_parameter_set("fl_time", float(shot.get("t", 3.0)))
