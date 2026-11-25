extends SceneTree
## Slope clips (docs/briefs/slope-posture-2.md items 8 and 9): zoo bodies side by side on ONE plane of <deg> degrees (the C world and the visual ground are the
## same plane, so C grips or slides each body by its own limit), each driven by real C orders. Writes <out>/f_%04d.jpg; ffmpeg makes the clip.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
##     --script res://devtools/zoo/slope_clip.gd -- <bodies a,b,c> <deg> <mode up|down|diag|zig|stay> <secs> <out dir> [every 2] [pose goat] [slip A|B|off] [run 0|1] [w h]
## Prints every second: body, C state (speed, grade, sliding), position. The plane rises towards +x between x = -30 and 30.
var Zoo
var Course
const DT := 1.0 / 30.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	Zoo = load("res://devtools/zoo/zoo.gd")
	Course = load("res://devtools/zoo/zoo_course.gd")
	var a := OS.get_cmdline_user_args()
	var ids: PackedStringArray = a[0].split(",")
	var deg := float(a[1])
	var mode: String = a[2]
	var secs := float(a[3])
	var out: String = a[4]
	var every := int(a[5]) if a.size() > 5 else 2
	if a.size() > 6 and a[6] != "":
		load("res://locomotion/loco_controller.gd").slope_pose = StringName(a[6])
	if a.size() > 7 and a[7] != "":
		load("res://locomotion/loco_slip.gd").mode = StringName(a[7])
	var sprint := 1 if (a.size() > 8 and a[8] == "1") else 0
	var w := int(a[9]) if a.size() > 10 else 640
	var h := int(a[10]) if a.size() > 10 else 360
	DirAccess.make_dir_recursive_absolute(out)
	Course.plane_deg = deg
	var z = Zoo.new()
	z.auto_build = false
	var mids: Array = []
	for i in ids:
		mids.append(i)
	z.morph_ids = mids
	z.course_name = "figure8"
	root.add_child(z)
	z.build()
	Course.plane_deg = 0.0
	z.set_process(false)
	if z.hud != null:
		z.hud.get_parent().visible = false
	for n in z.get_children():
		if n is Label3D:
			n.visible = false
	var tn := tan(deg_to_rad(deg))
	var n_b := ids.size()
	var x0 := -24.0 if mode != "down" else 24.0
	if mode == "diag" or mode == "zig":
		x0 = -24.0
	for i in n_b:
		var r: Dictionary = z.runners[i]
		r.sw.set_process(false)
		r.steps = [Course.wait(1000000)]
		r.si = 0
		var xs: PackedStringArray = OS.get_environment("CLIP_X").split(",", false)      # optional start x per body
		r.sw.debug_now({"op": 1, "id": 0, "x": float(xs[i]) if i < xs.size() else x0, "z": -60.0 + 2.6 * float(i)})
		r.sw.queue_order({"verb": 1})
	z.step_ticks(20)
	var cam := Camera3D.new()
	cam.near = 0.1
	cam.far = 400.0
	cam.fov = 40.0
	root.add_child(cam)
	root.size = Vector2i(w, h)
	var frames := int(secs / DT)
	var shot := 0
	var cl := Vector3.ZERO
	for f in frames:
		var t := float(f) * DT
		if f == 15 and mode != "stay":
			for i in n_b:
				_order(z.runners[i], mode, 0.0, sprint)
		elif f > 15 and mode == "zig" and f % 60 == 15:
			for i in n_b:
				_order(z.runners[i], mode, t, sprint)
		var c := Vector3.ZERO
		for i in n_b:
			var r: Dictionary = z.runners[i]
			r.sw.advance(DT)
			var s: Dictionary = r.sw.sample(0)
			r.host.update(DT, s, {})
			c += s.pos
			if f % 30 == 0:
				var e: Dictionary = r.sw.cur.entities[0]
				print("t=%.0f %-12s v %.2f grade %.2f sliding %s pos (%.1f %.1f)" % [t, ids[i], float(e.speed), float(e.grade), str(e.get("sliding", false)), float(e.x), float(e.z)])
		c /= float(n_b)
		cl = cl.lerp(c, 0.2) if f > 0 else c
		if f % every == 0:
			var up := Vector3(-tn, 1.0, 0.0).normalized()           # the face's normal (rises towards +x)
			var sc := clampf(float(z.runners[0].host.height()) / 0.7, 1.0, 6.0)      # frame big bodies from farther
			cam.global_position = cl + (Vector3(-1.5, 0.0, 5.0) + up * 1.0) * sc
			cam.look_at(cl + up * 0.45 * sc)
			cam.make_current()
			await process_frame
			root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [out, shot], 0.8)
			shot += 1
	print("frames ", shot)
	quit(0)

func _order(r: Dictionary, mode: String, t: float, sprint: int) -> void:
	var hx := 32767
	var hz := 0
	match mode:
		"down":
			hx = -32767
		"diag":
			hx = 23170
			hz = 23170
		"zig":
			hx = 23170
			hz = 23170 if int(t / 2.0) % 2 == 0 else -23170
	r.sw.queue_order({"verb": 3, "hx": hx, "hz": hz, "sprint": sprint})
