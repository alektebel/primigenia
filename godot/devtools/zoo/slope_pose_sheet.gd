extends SceneTree
## Slope poses (docs/briefs/slope-posture.md): one zoo body stands on, or walks up / across / down, a plane of 25-46 degrees under each F10 "climb" pose
## (today, goat, lizard, bear). Measures the brief's rules and, with images on, writes one profile and one game-camera frame per case.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1920x1080 --path godot \
##     --script res://devtools/zoo/slope_pose_sheet.gd -- <body> <poses today,goat,..> <degs 25,35,46> <dirs up,across,down> <modes stand,step> <out dir> <images 0|1> [tune goat.drop=0.3,bear.pitch=0.6]
## Measures print as one line per case and go to <out dir>/measure.txt; images are <out dir>/<body>_<deg>_<dir>_<mode>_<pose>_<prof|game>.jpg (profile 640x400, game 480x360 crops, quality 0.8).
## The ground is the zoo's plane (zoo_course.plane_deg: rises towards +x between x = -30 and 30), the same sloping plane for every pose.
var Probe     # loaded at run time: slope_probe.gd preloads zoo.gd, which names the Game autoload, registered only after a --script file is compiled
var Ctl
const DT := 1.0 / 30.0

func _initialize() -> void:
	_run.call_deferred()

static func _grad(ground: Callable, x: float, z: float) -> Vector2:
	var e := 0.15
	return Vector2((float(ground.call(x + e, z)) - float(ground.call(x - e, z))) / (2.0 * e), (float(ground.call(x, z + e)) - float(ground.call(x, z - e))) / (2.0 * e))

func _run() -> void:
	await process_frame
	Probe = load("res://devtools/zoo/slope_probe.gd")
	Ctl = load("res://locomotion/loco_controller.gd")
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Course = load("res://devtools/zoo/zoo_course.gd")
	var a := OS.get_cmdline_user_args()
	var body: String = a[0]
	var poses: PackedStringArray = a[1].split(",")
	var degs: PackedStringArray = a[2].split(",")
	var dirs: PackedStringArray = a[3].split(",")
	var modes: PackedStringArray = a[4].split(",")
	var out: String = a[5]
	var images := a.size() > 6 and a[6] == "1"
	if a.size() > 7 and a[7] != "":
		for kv in a[7].split(","):
			var p2 := kv.split("=")
			var pk := p2[0].split(".")
			var d: Dictionary = Ctl.SLOPE_POSES[StringName(pk[0])]
			d[pk[1]] = float(p2[1])
	DirAccess.make_dir_recursive_absolute(out)
	var lines := PackedStringArray()
	lines.append("body deg dir mode pose | stance hip-ankle/L p5-p95 (abs min max), swing max | clear cm belly tail snout, foot knee under | body pitch slope (deg) / roll slope | head gaze pitch | foot tilt max deg | mean speed")
	for dg in degs:
		var deg := float(dg)
		for dir in dirs:
			for mode in modes:
				for pose in poses:
					Ctl.slope_pose = StringName(pose)
					var res: Dictionary = await _case(Zoo, Course, body, deg, dir, mode, pose, images, out)
					lines.append(res.line)
					print(res.line)
	var fo := FileAccess.open(out + "/measure_%s.txt" % body, FileAccess.WRITE)
	fo.store_string("\n".join(lines) + "\n")
	fo.close()
	quit(0)

func _case(Zoo, Course, body: String, deg: float, dir: String, mode: String, pose: String, images: bool, out: String) -> Dictionary:
	# the C world keeps a climbable plane (it slides on anything over ~31 degrees: the playtest face is a visual 46); the rig, the sample's height and
	# the terrain mesh use the real plane of `deg`, as the island's visual ground does
	Course.plane_deg = minf(deg, 28.0)
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [body]
	z.course_name = "figure8"
	root.add_child(z)
	z.build()
	Course.plane_deg = deg
	var entry: Dictionary = Course.field_entry(1)
	Course.plane_deg = 0.0
	for n in z.get_children():
		if n is MeshInstance3D and n.mesh is ArrayMesh:
			n.mesh = z._terrain_mesh(entry)
			break
	var tn := tan(deg_to_rad(deg))
	var vis := func(x: float, zz: float) -> float: return Course.BASE_H + 30.0 * tn + tn * clampf(x, -30.0, 30.0)
	z.runners[0].sw.ground_fn = vis
	z.runners[0].ground = vis
	z.runners[0].host.driver._ground = vis
	z.runners[0].host.driver.controller.ground = vis
	z.set_process(false)
	if z.hud != null:
		z.hud.get_parent().visible = false
	for n in z.get_children():
		if n is Label3D:
			n.visible = false
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	r.steps = [Course.wait(1000000)]
	r.si = 0
	var sx := 0.0
	var sz := -60.0
	var hx := 0
	var hz := 0
	match dir:
		"up":
			sx = -14.0
			hx = 32767
		"down":
			sx = 14.0
			hx = -32767
		_:
			sx = 0.0
			sz = -66.0
			hz = 32767
	r.sw.debug_now({"op": 1, "id": 0, "x": sx, "z": sz})
	r.sw.queue_order({"verb": 1})
	z.step_ticks(20)
	r.sw.queue_order({"verb": 3, "hx": hx, "hz": hz, "sprint": 0})
	var host = r.host
	var drv = host.driver
	var ground: Callable = r.ground
	var acc: Dictionary = Probe.new_acc(body, dir, false, 0.0, drv)
	acc["min_speed"] = -1.0
	var legs: Array = acc._legs
	var bn = drv.body
	var sk: Skeleton3D = bn.skeleton
	var ratios: Array = []
	var leg_r := {}
	var stance_min := 9.0
	var stance_max := 0.0
	var swing_max := 0.0
	var head_gaze := -999.0
	var tilt_max := 0.0
	var body_pitch := 0.0
	var slope_pitch := 0.0
	var body_roll := 0.0
	var slope_roll := 0.0
	var speed_sum := 0.0
	var nfr := 0
	var best_f := -1
	var best_score := 1e9
	var total := 150 if mode == "step" else 100
	var win0 := 60 if mode == "step" else 70
	var cam := Camera3D.new()
	cam.near = 0.1
	cam.far = 500.0
	root.add_child(cam)
	var hh: float = float(host.height())
	var shot := false
	for f in total:
		if mode == "stand" and f == 25:
			r.sw.queue_order({"verb": 1})
		r.sw.advance(DT)
		var s: Dictionary = r.sw.sample(0)
		host.update(DT, s, {})
		var pos: Vector3 = s.pos
		var T: Transform3D = bn.global_transform
		var ctl = drv.controller
		var pz: Dictionary = ctl.pose if ctl != null else {}
		var fh := Vector3(T.basis.z.x, 0.0, T.basis.z.z).normalized()
		var gr := _grad(ground, pos.x, pos.z)
		if f >= win0:
			nfr += 1
			speed_sum += float(s.speed)
			Probe.frame(acc, drv, ground, s, f * DT)
			for j in legs.size():
				var l = legs[j]
				var hip: Vector3 = T * l.hip
				var ankle: Vector3 = T * l.ankle
				var ratio: float = (ankle - hip).length() / (l.upper_length + l.lower_length)
				var contact: bool = bool(pz.get("contact", [true])[j]) if pz.has("contact") else true
				if contact:
					var lr: Vector2 = leg_r.get(j, Vector2(9.0, 0.0))
					leg_r[j] = Vector2(minf(lr.x, ratio), maxf(lr.y, ratio))
				if contact:
					ratios.append(ratio)
					stance_min = minf(stance_min, ratio)
					stance_max = maxf(stance_max, ratio)
					var fn: Vector3 = (l.foot.global_transform.basis.y).normalized()
					var gn := Vector3(-gr.x, 1.0, -gr.y).normalized()
					tilt_max = maxf(tilt_max, rad_to_deg(fn.angle_to(gn)))
				else:
					swing_max = maxf(swing_max, ratio)
			var hb: int = bn.head_bone
			var tip: int = bn.spine_bones[bn.spine_bones.size() - 1]
			var hv: Vector3 = sk.global_transform * sk.get_bone_global_pose(tip).origin - sk.global_transform * sk.get_bone_global_pose(hb).origin
			head_gaze = maxf(head_gaze, rad_to_deg(atan2(hv.y, Vector2(hv.x, hv.z).length())))
			body_pitch = rad_to_deg(atan2(T.basis.z.y, Vector2(T.basis.z.x, T.basis.z.z).length()))
			slope_pitch = rad_to_deg(atan(gr.dot(Vector2(fh.x, fh.z))))
			body_roll = rad_to_deg(asin(clampf(T.basis.x.y, -1.0, 1.0)))
			slope_roll = rad_to_deg(atan(gr.dot(Vector2(fh.z, -fh.x))))
			# the frame to show: a front leg mid-swing for a step, the last frame for a stand
			var score := 1e9
			if mode == "step":
				var su: Array = pz.get("swing_u", [])
				for j in su.size():
					if float(su[j]) > 0.0 and legs[j].front:
						score = minf(score, absf(float(su[j]) - 0.5))
			else:
				score = float(total - f)
			if score < best_score:
				best_score = score
				best_f = f
		if images and not shot and f >= win0 and ((mode == "stand" and f == total - 1) or (mode == "step" and best_score < 0.08 and f == best_f) or (mode == "step" and f == total - 1)):
			shot = true
			await _shoot(cam, pos, fh, hh, dir, "%s/%s_%d_%s_%s_%s" % [out, body, int(deg), dir, mode, pose])
	cam.queue_free()
	if OS.get_environment("POSE_DEBUG") == "1":
		var e: Dictionary = r.sw.cur.entities[0]
		print("  C state: ", z.stats(0).state, " pos ", Vector2(e.x, e.z), " heading ", Vector2(e.fx, e.fz), " grade ", e.grade, " speed ", e.speed)
	Probe.finish(acc)
	var rl := body_roll
	if OS.get_environment("POSE_DEBUG") == "1":
		for j in leg_r:
			print("    leg %d front %s stance ratio %.2f..%.2f" % [j, str(legs[j].front), leg_r[j].x, leg_r[j].y])
	ratios.sort()
	var p5: float = ratios[int(0.05 * ratios.size())] if not ratios.is_empty() else 0.0
	var p95: float = ratios[int(0.95 * (ratios.size() - 1))] if not ratios.is_empty() else 0.0
	var line := "%-8s %2d %-6s %-5s %-6s | p5-p95 %.2f %.2f (abs %.2f %.2f) swing %.2f | %5.1f %5.1f %5.1f, %5.1f %5.1f %5.1f | %5.1f %5.1f / %5.1f %5.1f | %5.1f | %4.1f | %.2f" % [body, int(deg), dir, mode, pose,
		p5, p95, stance_min, stance_max, swing_max, -acc.belly_deep, -acc.tail_deep, -acc.snout_deep, -acc.foot_deep, -acc.knee_deep, -acc.ankle_deep,
		body_pitch, slope_pitch, rl, slope_roll, head_gaze, tilt_max, speed_sum / maxf(float(nfr), 1.0)]
	root.remove_child(z)
	z.free()
	return {"line": line}

func _shoot(cam: Camera3D, pos: Vector3, fh: Vector3, hh: float, dir: String, prefix: String) -> void:
	var tgt: Vector3 = pos + Vector3(0, 0.45 * hh, 0)
	# profile: horizontal, perpendicular to the heading; across looks from the downhill side (the plane rises towards +x)
	var side := Vector3(fh.z, 0.0, -fh.x)
	if dir == "across":
		side = fh        # from in front of the creature, along the contour: the lean into the face shows in cross-section
	elif side.z < 0.0:
		side = -side
	cam.fov = 38.0
	cam.global_position = tgt + side * 9.0 * maxf(hh, 0.8) + Vector3(0, 0.15 * hh, 0)
	cam.look_at(tgt)
	cam.make_current()
	await process_frame
	await process_frame
	_save(root.get_texture().get_image(), prefix + "_prof.jpg", 640, 400)
	# game camera: behind the heading, 33.8 degrees down, fov 48, distance 8 m (the note's is 18.5 m: the creature is 60 px there)
	cam.fov = 48.0
	var pitch := deg_to_rad(33.8)
	cam.global_position = tgt - fh * 8.0 * cos(pitch) + Vector3(0, 8.0 * sin(pitch), 0)
	cam.look_at(tgt)
	await process_frame
	await process_frame
	_save(root.get_texture().get_image(), prefix + "_game.jpg", 480, 360)

func _save(img: Image, path: String, w: int, h: int) -> void:
	var cx := img.get_width() / 2
	var cy := img.get_height() / 2
	var rect := Rect2i(cx - w / 2, cy - h / 2, w, h)
	img.get_region(rect).save_jpg(path, 0.8)
