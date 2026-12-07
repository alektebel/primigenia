extends SceneTree
# B1 (docs/briefs/body-first-b1.md): one JPG contact sheet per body x variant of a creature stopping, side view, 8 frames 4 ticks of render apart.
# Made the way loco_review.gd does. Software GL only. args: <out dir> <morph,morph> [variant,variant]   (variants: off soft medium firm)
# godot --rendering-driver opengl3 --fixed-fps 30 --path godot --script ../docs/research/b1_stop_sheet.gd -- <out dir> hero,giant

const TW := 480
const TH := 270
const FRAMES := 8
const EVERY := 4          # rendered frames between shots (0.133 s at --fixed-fps 30)
const BACK := 3           # shots start this many C ticks before the brake begins

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/b1-sheets"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var morphs: Array = Array(args[1].split(",")) if args.size() > 1 else ["hero", "giant"]
	var variants: Array = Array(args[2].split(",")) if args.size() > 2 else ["off", "soft", "medium", "firm"]
	root.size = Vector2i(1280, 720)
	var Gait = load("res://locomotion/loco_gait.gd")
	for m in morphs:
		var t_brake := _brake_tick(str(m))
		for v in variants:
			Gait.body_first = str(v)
			await _one(str(m), str(v), out_dir, t_brake)
	quit(0)

# The C tick where the first stop begins (speed under 0.9 of its peak after passing 1.5 m/s), from a dry run without rig.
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

func _one(m: String, v: String, out_dir: String, t_brake: int) -> void:
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var z = Zoo.new()
	z.course_name = "startstop"
	z.morph_ids = [m]
	z.run_speed = 1.8
	root.add_child(z)
	await process_frame
	await process_frame
	z.follow = 0
	z.cam_pitch = 0.22
	# the 20 settling frames below run the world about 7 ticks: start that early
	z.step_ticks(maxi(0, t_brake - BACK - 7))
	var r = z.runners[0]
	var h: float = r.host.height() if r.host != null else 1.5
	z.cam_dist = clampf(h * 3.2 + 2.0, 4.0, 25.0)
	z.hud.visible = false
	cam = Camera3D.new()          # our own camera: the zoo's follows with a lag and would draw over ours
	cam.fov = 48.0
	cam.far = 1500.0
	root.add_child(cam)
	cam.current = true
	for i in 20:
		await process_frame
		_side_cam(z)
	var sheet := Image.create(TW * 4, TH * 2, false, Image.FORMAT_RGB8)
	var log := PackedStringArray()
	for f in FRAMES:
		for k in EVERY:
			await process_frame
			_side_cam(z)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(TW, TH, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(0, 0, TW, TH), Vector2i((f % 4) * TW, (f / 4) * TH))
		log.append("%.1f" % float(z.stats(0).speed))
	sheet.save_jpg(out_dir.path_join("%s_%s.jpg" % [m, v]), 0.85)
	print("sheet %s %s brake tick %d speeds %s" % [m, v, t_brake, " ".join(log)])
	cam.queue_free()
	z.queue_free()
	await process_frame
	await process_frame

var cam: Camera3D

func _side_cam(z) -> void:
	var r = z.runners[0]
	var s: Dictionary = r.sw.sample(0)
	var yaw := float(s.get("yaw", 0.0)) + PI * 0.5      # side view (the creature faces +z at yaw 0)
	var pitch := 0.12
	var tgt: Vector3 = r.host.global_position if r.host != null else s.pos
	tgt.y += 0.5
	var d: float = z.cam_dist
	var pos := tgt + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * d
	pos.y = maxf(pos.y, float(r.ground.call(pos.x, pos.z)) + 1.5)
	cam.position = pos
	cam.look_at(tgt)
