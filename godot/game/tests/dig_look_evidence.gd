extends SceneTree
## Dig look evidence (docs/briefs/dig-look.md). Software GL only:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://game/tests/dig_look_evidence.gd -- <out dir> [marks|bodies]
## marks: the dig marks on 0/25/45 degree slopes, old script (top row) and new (bottom row). bodies: one sheet per version, a row per body
## (hero 4 legs, hexapod 6 legs, mite 2 legs: mouth), side view, seven frames across the dig (the last one after C ends it).

const DigAnim := preload("res://actions/dig_anim.gd")
const TW := 320
const TH := 200

class FakeStage extends Node:
	signal ticked(state)
	var cur := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/dig-look"
	var what: String = args[1] if args.size() > 1 else "all"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	if what in ["all", "marks"]:
		await _marks(out)
	if what in ["all", "bodies"]:
		for ver in DigAnim.VERSIONS:
			await _bodies(out, ver)
	quit(0)

func _shot() -> Image:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im

# --- the marks ---------------------------------------------------------------------------------------------------------

func _slope_mesh(m: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := func(x: float, z: float) -> float: return m * x
	for xi in range(-8, 8):
		for zi in range(-4, 4):
			var x0 := float(xi)
			var z0 := float(zi)
			for v in [Vector3(x0, g.call(x0, z0), z0), Vector3(x0, g.call(x0, z0 + 1), z0 + 1), Vector3(x0 + 1, g.call(x0 + 1, z0), z0), Vector3(x0 + 1, g.call(x0 + 1, z0), z0), Vector3(x0, g.call(x0, z0 + 1), z0 + 1), Vector3(x0 + 1, g.call(x0 + 1, z0 + 1), z0 + 1)]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _marks(out: String) -> void:
	var mw := 480
	var mh := 300
	var sheet := Image.create(mw * 3, mh * 2, false, Image.FORMAT_RGB8)
	var degs := [0.0, 25.0, 45.0]
	var scripts := ["res://game/stage/_dig_old.gd", "res://game/stage/dig_site.gd"]
	for row in 2:
		if not ResourceLoader.exists(scripts[row]):
			continue
		for col in 3:
			var scene := Node3D.new()
			root.add_child(scene)
			var m := tan(deg_to_rad(degs[col]))
			var ground := func(x: float, z: float) -> float: return m * x
			var env := WorldEnvironment.new()
			var e := Environment.new()
			e.background_mode = Environment.BG_COLOR
			e.background_color = Color("9db8d8")
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.55, 0.58, 0.62)
			env.environment = e
			scene.add_child(env)
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = Vector3(-50, 35, 0)
			scene.add_child(sun)
			var mi := MeshInstance3D.new()
			mi.mesh = _slope_mesh(m)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("5a6b3a")
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = mat
			scene.add_child(mi)
			var site: Node3D = load(scripts[row]).new()
			scene.add_child(site)
			var st := FakeStage.new()
			st.cur = {"dig": {"beds": [{"id": 1, "x": -2.5, "z": 0.0, "r": 1.8, "kind": 1, "dug": false}], "holes": [{"x": 2.2, "z": 0.0, "kind": 0}]}}
			site.setup(st, ground)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 8.0
			scene.add_child(cam)
			var aim := Vector3(0.0, ground.call(0.0, 0.0), 0.0)
			cam.position = aim + Vector3(0.0, 5.0, 12.0)
			cam.look_at(aim)
			cam.current = true
			await process_frame
			await process_frame
			var img := await _shot()
			img.resize(mw, mh, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(0, 0, mw, mh), Vector2i(col * mw, row * mh))
			scene.queue_free()
			await process_frame
	sheet.save_jpg(out.path_join("marks.jpg"), 0.85)

# --- the bodies ----------------------------------------------------------------------------------------------------------

func _bodies(out: String, ver: String) -> void:
	DigAnim.version = ver
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Course = load("res://devtools/zoo/zoo_course.gd")
	var bodies := ["startB", "startB", "startB", "hero", "hexapod", "mite"]
	var ramps := [-1, 1, 2, -1, -1, -1]
	var cols := 7
	var times := [0.1, 0.4, 0.7, 1.0, 1.3, 1.6, 2.4]
	var sheet := Image.create(TW * cols, TH * bodies.size(), false, Image.FORMAT_RGB8)
	for row in bodies.size():
		var z = Zoo.new()
		z.morph_ids = [bodies[row]]
		z.course_name = "figure8"
		root.add_child(z)
		await process_frame
		await process_frame
		z.set_process(false)
		z.hud.get_parent().visible = false
		var r = z.runners[0]
		r.steps = [Course.wait(1000000)]
		r.si = 0
		if ramps[row] >= 0:
			r.sw.debug_now({"op": 1, "id": 0, "x": Course.ramp_x(ramps[row]), "z": Course.RAMP_Z0 + Course.ramp_len(ramps[row]) * 0.5})
			r.sw.queue_order({"verb": 3, "hx": 0, "hz": 32767})
			z.step_ticks(30)
		r.sw.queue_order({"verb": 1})
		z.step_ticks(40)
		var ground: Callable = r.ground
		var site := preload("res://game/stage/dig_site.gd").new()
		z.add_child(site)
		var st := FakeStage.new()
		st.cur = {"dig": {"beds": [], "holes": []}}
		site.setup(st, ground)
		var cam := Camera3D.new()
		cam.fov = 40.0
		cam.near = 0.2
		cam.far = 500.0
		z.add_child(cam)
		cam.current = true
		var h: float = r.host.height()
		var dt := 1.0 / 30.0
		var frame := 0
		var next := 0
		for f in int(2.8 / dt):
			var tsec := f * dt
			var on := tsec < 2.0 and tsec >= 0.0
			var s: Dictionary = r.sw.sample(0)
			var me := {"x": s.pos.x, "z": s.pos.z, "fx": sin(s.yaw), "fz": cos(s.yaw)}
			r.host.update(dt, s, {"dig": {"on": on, "t": f, "ticks": 24}})
			st.ticked.emit({"dig": {"digging": 1 if on else 0, "beds": [], "holes": []}, "entities": [me]})
			var left := Vector3(cos(s.yaw), 0.0, -sin(s.yaw))
			var tgt: Vector3 = r.host.global_position + Vector3(0, h * 0.45, 0)
			cam.position = tgt + left * (h * 1.8 + 0.9) + Vector3(0, 0.15, 0)
			cam.look_at(tgt)
			if next < times.size() and tsec >= times[next]:
				await process_frame
				site._process(dt)
				var img := await _shot()
				img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
				sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i(next * TW, row * TH))
				next += 1
			else:
				await process_frame
		z.queue_free()
		await process_frame
	sheet.save_jpg(out.path_join("bodies_%s.jpg" % ver.left(1)), 0.85)
