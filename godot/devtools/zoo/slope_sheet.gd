extends SceneTree
## Frames of one zoo body walking or running on a zoo ramp / side slope or flat, from a side camera that looks along the contour (the slope in profile).
## LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 640x400 --path godot --script res://devtools/zoo/slope_sheet.gd -- <body> <ramp -1..4> <up|down|across> <walk|run> <out prefix> [first_frame] [step] [n]
## Writes <prefix>_1.jpg .. <prefix>_n.jpg (software GL only). Same orders and field as slope_probe.gd.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var Zoo = load("res://devtools/zoo/zoo.gd")
	if OS.get_environment("SLOPE_BASELINE") == "1":     # the knee as it was before the slope-leg brief
		load("res://creature/creature_leg_chain.gd").knee_guard = false
	var Course = load("res://devtools/zoo/zoo_course.gd")
	var a := OS.get_cmdline_user_args()
	var body: String = a[0]
	var ramp := int(a[1])
	var dir: String = a[2]
	var sprint: bool = a[3] == "run"
	var prefix: String = a[4]
	var f0 := int(a[5]) if a.size() > 5 else 40
	var stepf := int(a[6]) if a.size() > 6 else 5
	var count := int(a[7]) if a.size() > 7 else 6
	root.size = Vector2i(640, 400)
	Course.plane_deg = Course.RAMP_DEG[ramp] if dir == "across" and ramp >= 0 else 0.0
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [body]
	z.course_name = "figure8"
	root.add_child(z)
	z.build()
	Course.plane_deg = 0.0
	z.set_process(false)
	z.hud.get_parent().visible = false
	for n in z.get_children():
		if n is Label3D:
			n.visible = false
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	r.steps = [Course.wait(1000000)]
	r.si = 0
	var len: float = Course.ramp_len(ramp) if ramp >= 0 else 0.0
	var sx: float = Course.ramp_x(ramp) if ramp >= 0 else 0.0
	var sz: float = Course.RAMP_Z0 - 3.0
	var hz := 32767
	if dir == "down":
		sz = Course.RAMP_Z0 + len - 1.0
		hz = -32767
	if dir == "across" or ramp < 0:
		sx = 0.0
		sz = -60.0
	r.sw.debug_now({"op": 1, "id": 0, "x": sx, "z": sz})
	r.sw.queue_order({"verb": 1})
	z.step_ticks(20)
	r.sw.queue_order({"verb": 3, "hx": 0, "hz": hz, "sprint": 1 if sprint else 0})
	var host = r.host
	var drv = host.driver
	var cam: Camera3D = z.camera
	cam.fov = 38.0
	cam.make_current()
	var n := 0
	var f := 0
	while n < count:
		r.sw.advance(1.0 / 30.0)
		var s: Dictionary = r.sw.sample(0)
		host.update(1.0 / 30.0, s, {})
		f += 1
		var p: Vector3 = s.pos
		var hh: float = float(host.height())
		var tgt: Vector3 = p + Vector3(0, 0.45 * hh, 0)
		var side := Vector3(-1, 0, 0) if dir != "across" else Vector3(0, 0, 1) if ramp < 0 else Vector3(1, 0, 0)
		if dir == "across":
			side = Vector3(-1, 0, 0)            # looking from the downhill side (the plane rises towards +x)
		cam.global_position = tgt + side * 3.2 * maxf(hh, 0.8) + Vector3(0, 0.25 * hh, 0)
		cam.look_at(tgt)
		if f >= f0 and (f - f0) % stepf == 0:
			await process_frame
			n += 1
			root.get_texture().get_image().save_jpg("%s_%d.jpg" % [prefix, n], 0.85)
	quit(0)
