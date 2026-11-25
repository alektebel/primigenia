extends SceneTree
# H2 cost probe (software GL: CPU time of llvmpipe, a RELATIVE number only; the real GPU cost is the owner's to measure, recipe in
# docs/evidence/sky/h2/README.md). Sky-only scene at 640x360, camera looking at the horizon and up, interleaved rounds:
#   painted | real, no updates (the steady state: the sky-view is only re-rendered when the sun moved) | real, updating EVERY frame (worst case).
#   LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 --path godot --script res://game/tests/sky_cost.gd -- [out.json]
const Atmo := preload("res://game/island/atmosphere.gd")
const SkyShader := preload("res://game/shaders/sky.gdshader")
const FRAMES := 20
const ROUNDS := 4

func _init() -> void:
	_run.call_deferred()

func frames_ms(n: int, per_frame: Callable) -> float:
	var ts := []
	for i in n:
		per_frame.call()
		var t0 := Time.get_ticks_usec()
		await process_frame
		await RenderingServer.frame_post_draw
		ts.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	ts.sort()
	return ts[ts.size() / 2]

func _run() -> void:
	root.size = Vector2i(640, 360)
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = SkyShader
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	cam.position = Vector3(0, 2.5, 0)
	cam.rotation_degrees = Vector3(20.0, 0, 0)
	cam.current = true
	var a := Atmo.new()
	a.env = env
	a.camera = cam
	root.add_child(a)
	a.set_mode("real")
	a._sun_dir = Atmo.true_sun(12.5)
	a.update_now(38.0, 0.0025)
	for i in 10:
		await process_frame
	var res := {"painted": [], "real_still": [], "real_every_frame": []}
	for r in ROUNDS:
		a.mode = "painted"
		a._apply_weight(true)
		res.painted.append(await frames_ms(FRAMES, func(): pass))
		a.mode = "real"
		a._apply_weight(true)
		a.set_process(false)
		res.real_still.append(await frames_ms(FRAMES, func(): pass))
		var el := [38.0]
		res.real_every_frame.append(await frames_ms(FRAMES, func():
			el[0] += 0.05
			a.update_now(el[0], 0.0025)))
		a.set_process(true)
	var med := func(arr: Array) -> float:
		var s := arr.duplicate()
		s.sort()
		return s[s.size() / 2]
	var out := {}
	for k in res:
		out[k] = {"median_ms": med.call(res[k]), "rounds": res[k]}
		print("%s median %.2f ms/frame  rounds %s" % [k, out[k].median_ms, res[k]])
	print("real_still / painted = %.3f ; real_every_frame / painted = %.3f ; sky-view pass alone ~ %.2f ms" % [out.real_still.median_ms / out.painted.median_ms, out.real_every_frame.median_ms / out.painted.median_ms, out.real_every_frame.median_ms - out.real_still.median_ms])
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	quit(0)
