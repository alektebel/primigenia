extends SceneTree
# B1 (docs/briefs/body-first-b1.md): contact sheets of a creature stopping, to compare the strengths at a glance. Software GL only.
# Per body: one JPG, rows off / subtle / clear / bold, 8 columns at the same offsets after the brake begins (deterministic: the world is stepped by hand,
# 3 rendered frames per C tick like the scorecard). The camera is fixed to the C root (side view), so the body's lag shows against the red marker, which
# stands on the C root. args: <out dir> [morph,morph]
# LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --path godot --script ../docs/research/b1_stop_sheet.gd -- <out dir> hero,giant

const TW := 360
const TH := 200
const COLS := 8
const EVERY := 4          # frames (of 1/30 s) between columns
const BACK := 2           # first column is this many C ticks before the brake begins
const VARIANTS := ["off", "subtle", "clear", "bold"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/b1-sheets"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var morphs: Array = Array(args[1].split(",")) if args.size() > 1 else ["hero", "giant"]
	root.size = Vector2i(1280, 720)
	for m in morphs:
		var t_brake := _brake_tick(str(m))
		var sheet := Image.create(TW * COLS, TH * VARIANTS.size(), false, Image.FORMAT_RGB8)
		for vi in VARIANTS.size():
			await _row(str(m), str(VARIANTS[vi]), t_brake, sheet, vi)
		sheet.save_jpg(out_dir.path_join("%s_compare.jpg" % m), 0.88)
		print("sheet %s brake tick %d" % [m, t_brake])
	quit(0)

func _brake_tick(m: String) -> int:
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var z = Zoo.new()
	z.with_visuals = false
	z.auto_build = false
	z.morph_ids = [m]
	z.course_name = "startstop"
	z.run_speed = 1.8
	root.add_child(z)
	z.build()
	var peak := 0.0
	var found := 200
	for t in 200:
		z.step_ticks(1)
		var sp: float = z.stats(0).speed
		peak = maxf(peak, sp)
		if peak > 1.5 and sp < 0.9 * peak:
			found = t + 1
			break
	root.remove_child(z)
	z.free()
	return found

func _row(m: String, v: String, t_brake: int, sheet: Image, row: int) -> void:
	load("res://locomotion/loco_gait.gd").body_first = v
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var z = Zoo.new()
	z.auto_build = false
	z.morph_ids = [m]
	z.course_name = "startstop"
	z.run_speed = 1.8
	root.add_child(z)
	z.build()
	z.set_process(false)
	var r: Dictionary = z.runners[0]
	r.sw.set_process(false)
	z.hud.visible = false
	(r.label as Label3D).visible = false
	var host = r.host
	var ctl = host.driver.controller
	var body_len: float = float(ctl.morph.body_length)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.far = 1500.0
	root.add_child(cam)
	cam.current = true
	var marker := MeshInstance3D.new()       # stands on the C root
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05 * body_len / 3.0
	cm.bottom_radius = cm.top_radius
	cm.height = 0.45 * body_len
	marker.mesh = cm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.95, 0.1, 0.1)
	mm.shaded = false
	marker.material_override = mm
	root.add_child(marker)
	var dt := 1.0 / 30.0
	var ticks := maxi(0, t_brake - BACK)
	z.step_ticks(maxi(0, ticks - 12))              # the rig starts 12 ticks before the first column (enough to settle the run gait)
	var frame := 0
	var shot := 0
	var first_tick := ticks
	var t := ticks - 12
	var s: Dictionary = {}
	while shot < COLS:
		z.step_ticks(1)
		t += 1
		for k in 3:
			s = r.sw.sample(0, float(k + 1) / 3.0)
			host.update(dt, s, {})
			if t >= first_tick:
				if frame % EVERY == 0:
					_place(cam, marker, r, s, body_len)
					await RenderingServer.frame_post_draw
					var img := root.get_texture().get_image()
					img.convert(Image.FORMAT_RGB8)
					img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
					sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i(shot * TW, row * TH))
					shot += 1
					if shot >= COLS:
						break
				frame += 1
	root.remove_child(cam)
	cam.free()
	root.remove_child(marker)
	marker.free()
	z.queue_free()
	await process_frame
	await process_frame

func _place(cam: Camera3D, marker: MeshInstance3D, r: Dictionary, s: Dictionary, body_len: float) -> void:
	var yaw := float(s.yaw)
	var c: Vector3 = s.pos
	c.y = float(r.ground.call(c.x, c.z))
	marker.position = c + Vector3(0, marker.mesh.height * 0.5, 0)
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))      # the creature's left (+x of its frame at yaw 0 is +x world)
	var tgt := c + Vector3(0, 0.30 * body_len, 0)
	cam.position = tgt + side * (0.95 * body_len + 1.0) + Vector3(0, 0.05 * body_len, 0)
	cam.look_at(tgt)
