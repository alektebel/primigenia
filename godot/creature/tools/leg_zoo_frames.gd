extends SceneTree
## Walk, run and dig frames of one zoo body for docs/briefs/body-parts-2.md (the legs of the real game rig, side camera, close).
##   xvfb-run -a env LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --resolution 640x360 --fixed-fps 30 --path godot \
##     --script res://creature/tools/leg_zoo_frames.gd -- <body> <walk|gallop|dig> <out.jpg> [level] [near]
## near scales the camera distance (0.5 = twice as close). Six frames, 3 x 2 sheet.
const TW := 640
const TH := 360

var _cam: Camera3D
var _zoo
var _dt := 1.0 / 30.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Loaded at run time: the zoo names the Game autoload, which a preload cannot resolve in a --script run.
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Course = load("res://devtools/zoo/zoo_course.gd")
	var Core = load("res://devtools/zoo/loco_score_core.gd")
	var a := OS.get_cmdline_user_args()
	var body: String = a[0]
	var scen: String = a[1]
	if a.size() > 3:
		CreatureJoints.set_level_name(a[3])
	var near: float = float(a[4]) if a.size() > 4 else 0.3
	root.size = Vector2i(TW, TH)
	_zoo = Zoo.new()
	_zoo.course_name = "figure8"
	_zoo.morph_ids = [body]
	if scen == "dig":
		_zoo.auto_build = false
	else:
		var cfg: Dictionary = Core.SCEN[scen]
		_zoo.run_speed = cfg.run
	root.add_child(_zoo)
	await process_frame
	var r
	if scen == "dig":
		_zoo.build()
		_zoo.set_process(false)
		r = _zoo.runners[0]
		r.sw.set_process(false)
		r.steps = [Course.wait(1000000)]
		r.si = 0
		r.sw.queue_order({"verb": 1})
		_zoo.step_ticks(40)
	else:
		r = _zoo.runners[0]
		_zoo.step_ticks(int(Core.SCEN[scen].skip))
	_zoo.hud.get_parent().visible = false
	var h: float = r.host.height()
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.1
	_cam.far = 800.0
	root.add_child(_cam)
	_cam.current = true
	var sheet := Image.create(TW * 3, TH * 2, false, Image.FORMAT_RGB8)
	var n := 0
	var frame := 0
	var every := 4 if scen == "walk" else (3 if scen == "gallop" else 14)
	var warm := 30
	for f in warm + every * 6 + 2:
		if scen == "dig":
			var tsec := f * _dt
			var s: Dictionary = r.sw.sample(0)
			r.host.update(_dt, s, {"dig": {"on": tsec < 2.0, "t": f, "ticks": 24}})
		_place(r, h, near)
		await process_frame
		if f >= warm and (f - warm) % every == 0 and n < 6:
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, Vector2i(TW, TH)), Vector2i((n % 3) * TW, (n / 3) * TH))
			n += 1
		frame += 1
	sheet.save_jpg(a[2], .8)
	print("saved ", a[2])
	quit()


func _place(r, h: float, near: float) -> void:
	var s: Dictionary = r.sw.sample(0)
	var yaw := float(s.get("yaw", 0.0)) + 1.5708
	var tgt: Vector3 = r.host.global_position + Vector3(0, h * .35, 0)
	var dist := (h * 3.2 + 2.0) * near
	var pos: Vector3 = tgt + Vector3(sin(yaw), .12, cos(yaw)) * dist
	_cam.position = pos
	_cam.look_at(tgt)
