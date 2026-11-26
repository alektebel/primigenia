extends SceneTree
## 10 s camera move, 24 frames: mean absolute difference between consecutive frames. A LOD pop would show as a spike over the median.
##   ... --script res://fl_move.gd -- <meadow|air> <layers|today> <out dir>
const Scene := preload("res://fl_scene.gd")
const Looks := preload("res://fl_looks.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var look := a[0]
	var mode := a[1]
	var out := a[2]
	DirAccess.make_dir_recursive_absolute(out)
	var spec: Dictionary = Looks.spec(look, mode == "layers")
	var sc := Scene.new()
	sc.build(root, spec.cfg)
	Looks.apply(sc, spec)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = spec.fov
	cam.far = 30000.0
	var p0: Vector3
	var vel: Vector3
	if look == "meadow":
		p0 = Vector3(-26, 0, 0)
		vel = Vector3(5.0, 0, 0.0)      # a run through the meadow, 5 m/s, 50 m in 10 s, toward the forest wall
	else:
		p0 = Vector3(-30, 0, 380)
		vel = Vector3(0, 0, -45.0)     # a flight at 45 m/s, 450 m in 10 s
	var N := 24
	var prev: Image = null
	var diffs := []
	for f in N:
		var t := 10.0 * float(f) / float(N - 1)
		var p := p0 + vel * t
		p.y = sc.world.height(p.x, p.z) + (0.8 if look == "meadow" else 180.0)
		cam.global_position = p
		cam.look_at(p + (vel.normalized() * 30.0) + Vector3(0, -0.04 * 30.0 if look == "meadow" else -9.0, 0), Vector3.UP)
		RenderingServer.global_shader_parameter_set("fl_time", t)
		for i in 2:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.resize(240, 135, Image.INTERPOLATE_BILINEAR)
		if f % 6 == 0:
			root.get_texture().get_image().save_jpg("%s/move_%s_%s_%02d.jpg" % [out, look, mode, f], 0.9)
		if prev != null:
			var d := 0.0
			var pa := prev.get_data()
			var pb := img.get_data()
			for k in range(0, pa.size(), 3):
				d += absf(float(pa[k]) - float(pb[k]))
			diffs.append(d / float(pa.size() / 3) / 255.0)
		prev = img
	var sorted := diffs.duplicate()
	sorted.sort()
	var med: float = sorted[sorted.size() / 2]
	var mx: float = sorted[-1]
	var rep := {"look": look, "mode": mode, "diffs": diffs, "median": med, "max": mx, "max_over_median": mx / maxf(med, 1e-6)}
	var fh := FileAccess.open("%s/move_%s_%s.json" % [out, look, mode], FileAccess.WRITE)
	fh.store_string(JSON.stringify(rep, "  "))
	fh.close()
	print(rep.median, " ", rep.max, " ", rep.max_over_median)
	quit()
