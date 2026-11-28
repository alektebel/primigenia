extends SceneTree
## PW-1 popping check on a dolly (software GL): max per-frame luminance change through the LOD fades (60-70 m and 240-260 m, 1 m steps)
## (mean luminance of the tree's own pixels) minus the same dolly with one LOD and no fade (so perspective is not counted), and the Mid vs Far mean colour at 250 m (CIE76 delta E).
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/paint_tree_pop.gd -- <out.json>
const BG := Color(1.0, 0.0, 1.0)
var cam: Camera3D
var nodes: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _lab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var x := (0.4124 * l.r + 0.3576 * l.g + 0.1805 * l.b) / 0.95047
	var y := 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b
	var z := (0.0193 * l.r + 0.1192 * l.g + 0.9505 * l.b) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	return Vector3(116.0 * f.call(y) - 16.0, 500.0 * (f.call(x) - f.call(y)), 200.0 * (f.call(y) - f.call(z)))

func _grab(dist: float) -> Dictionary:
	cam.position = Vector3(0, 6.0 + dist * 0.0, dist)
	cam.look_at(Vector3(0, 6.0, 0))
	return {}

func _measure() -> Dictionary:
	var img := root.get_texture().get_image()
	var sum := 0.0
	var n := 0
	var rgb := Vector3.ZERO
	var x0 := 99999
	var x1 := -1
	var w := img.get_width()
	var h := img.get_height()
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			solid[y * w + x] = 0 if absf(c.r - BG.r) + absf(c.g - BG.g) + absf(c.b - BG.b) < 0.08 else 1
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if solid[y * w + x] == 0:
				continue
			x0 = mini(x0, x)
			x1 = maxi(x1, x)
			# interior pixels only: an edge pixel is blended with the magenta background
			if solid[y * w + x - 1] == 0 or solid[y * w + x + 1] == 0 or solid[(y - 1) * w + x] == 0 or solid[(y + 1) * w + x] == 0:
				continue
			var c := img.get_pixel(x, y)
			sum += _lum(c)
			rgb += Vector3(c.r, c.g, c.b)
			n += 1
	return {"w": x1 - x0, "sum": sum / maxf(n, 1), "n": n, "rgb": rgb / maxf(n, 1)}

func _show(which: Array) -> void:
	for nd in nodes:
		nd.visible = nd in which

func _run() -> void:
	var out := "/tmp/paint_pop.json"
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.812, 0.604); sun.light_energy = 4.4
	sun.rotation_degrees = Vector3(-38, 35, 0)
	root.add_child(sun)
	cam = Camera3D.new(); cam.fov = 40; cam.far = 2000; root.add_child(cam)
	var report := {}
	var kit := {}
	for arch in ["P1", "B1"]:
		var h := 18.0 if arch == "P1" else 9.0
		for n in nodes:
			n.queue_free()
		nodes.clear()
		var hi_f := _node(PaintTree.mesh(arch, 0, PaintTree.HI, 2, kit), h)
		var mid_f := _node(PaintTree.mesh(arch, 0, PaintTree.MID, 2, kit), h)
		var far_f := _node(PaintTree.mesh(arch, 0, PaintTree.FAR, 2, kit), h)
		var hi_x := _node(PaintTree._make(arch, 0, 2, Vector2.ZERO, Vector2(1e5, 1e5 + 1)), h)    # no fade
		var mid_x := _node(PaintTree._make(arch, 0, 1, Vector2.ZERO, Vector2(1e5, 1e5 + 1)), h)
		var far_x := _node(PaintTree._make(arch, 0, 0, Vector2.ZERO, Vector2(1e5, 1e5 + 1)), h)
		for i in 3:
			await process_frame
		var worst := {}
		for pair in [["hi_mid", 56.0, 74.0, [hi_f, mid_f], hi_x, mid_x], ["mid_far", 236.0, 264.0, [mid_f, far_f], mid_x, far_x]]:
			var prev_c := -1.0
			var prev_r := -1.0
			var maxd := 0.0
			for d in range(int(pair[1]), int(pair[2]) + 1):
				_grab(float(d))
				_show(pair[3])
				await process_frame; await process_frame
				var lc: float = _measure().sum
				var ref_node: Node3D = pair[4] if d < (65 if pair[0] == "hi_mid" else 250) else pair[5]
				_show([ref_node])
				await process_frame; await process_frame
				var lr: float = _measure().sum
				if prev_c >= 0.0:
					# the composite's step minus the single-mesh step: the LOD change alone
					maxd = maxf(maxd, absf((lc - prev_c) - (lr - prev_r)))
				prev_c = lc
				prev_r = lr
			worst[pair[0]] = maxd
		# Mid vs Far mean colour at 250 m, each drawn alone with no fade
		_grab(250.0)
		_show([mid_x])
		await process_frame; await process_frame
		var mm := _measure()
		var cm: Vector3 = mm.rgb
		_show([far_x])
		await process_frame; await process_frame
		var fm := _measure()
		var cf: Vector3 = fm.rgb
		root.get_texture().get_image().save_jpg(out.get_basename() + "_%s_far250.jpg" % arch, 0.9)
		_show([mid_x])
		await process_frame; await process_frame
		root.get_texture().get_image().save_jpg(out.get_basename() + "_%s_mid250.jpg" % arch, 0.9)
		var de := (_lab(Color(cm.x, cm.y, cm.z)) - _lab(Color(cf.x, cf.y, cf.z))).length()
		print("POPRGB ", arch, " mid ", cm, " far ", cf, " widths px mid/far ", mm.w, "/", fm.w, " pixels ", mm.n, "/", fm.n)
		report[arch] = {"max_lum_step_hi_mid": worst.hi_mid, "max_lum_step_mid_far": worst.mid_far, "mid_vs_far_delta_e_250m": de}
		print("POP ", arch, " ", report[arch])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	quit()

func _node(mesh: Mesh, h: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = Vector3(h, h, h)
	root.add_child(mi)
	nodes.append(mi)
	mi.visible = false
	return mi
