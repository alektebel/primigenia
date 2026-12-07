extends Node3D
## Live replay of one movement-eval case, from its id (docs/briefs/motion-eval-result.md):
##   godot --path godot -- --zoo-case=bank-20728428:flat_run            window; the case loops at normal speed
##   godot --headless --path godot -- --zoo-case=bank-20728428:flat_run  prints the fault timeline and quits (agents)
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --path godot -- --zoo-case=<id> --frame=120 --shot=/tmp/f.jpg   one picture, then quits
## The id is <body>:<course>; the body's colon may be written as a dash (bank-123, zoo-hero, canon-tragarenas). The case is the same
## simulation the eval measured (motion_eval_core.open / frame), so the frame numbers are the eval's frame numbers.
## Options after "--": --overlay=0 (start with the overlay off), --speed=0.25, --frame=N (start paused at frame N), --fault=<check> (start paused at
## its first frame), --noloop, --shot=<jpg>, --report (print the timeline and quit even with a window).
## Keys:  Space pause / play    Right or .  one frame forward    Left or ,  one frame back    1 2 3 4  speed 1x 1/2 1/4 1/10
##        N or PgDn  jump to the first frame of the next fault    B or PgUp  the previous one    O  overlay on / off    L  loop on / off
##        R  restart    mouse drag  orbit    wheel  zoom    Esc or Q  quit

const Core := preload("res://devtools/zoo/motion_eval_core.gd")
const Overlay := preload("res://devtools/zoo/motion_overlay.gd")
const FPS := 30.0

var body_id := ""
var course := ""
var ctx: Dictionary = {}
var overlay: Node3D
var hits: Dictionary = {}
var faults: Array = []             # [{check, first, leg, worst, frames}] sorted by first frame
var total_frames := 0
var fi := -1                       # index of the frame on screen
var playing := true
var speed := 1.0
var loop := true
var acc := 0.0
var cam_yaw := 1.35
var cam_pitch := 0.18
var cam_zoom := 1.0
var drag := false
var hud := Label.new()
var cam: Camera3D
var shot := ""
var shot_frame := -1
var report_only := false

static func parse_spec(spec: String) -> Array:
	var i := spec.rfind(":")
	if i < 0:
		return ["", ""]
	var b := spec.substr(0, i)
	if not b.contains(":") and b.contains("-"):
		var d := b.find("-")
		b = b.substr(0, d) + ":" + b.substr(d + 1)
	return [b, spec.substr(i + 1)]

func _ready() -> void:
	var spec := ""
	var start_fault := ""
	var start_frame := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zoo-case="):
			spec = a.substr(11)
		elif a.begins_with("--speed="):
			speed = clampf(float(a.substr(8)), 0.02, 4.0)
		elif a.begins_with("--frame="):
			start_frame = int(a.substr(8))
		elif a.begins_with("--fault="):
			start_fault = a.substr(8)
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a == "--noloop":
			loop = false
		elif a == "--overlay=0":
			pass
		elif a == "--report":
			report_only = true
	var pr := parse_spec(spec)
	body_id = pr[0]
	course = pr[1]
	if body_id == "" or not Core.COURSES.has(course):
		printerr("zoo-case: need --zoo-case=<body>:<course>, courses: %s" % ", ".join(Core.COURSE_ORDER))
		get_tree().quit(2)
		return
	# pass one: the whole case, to know where the faults are
	var c0: Dictionary = Core.open(self, body_id, course)
	if c0.has("error"):
		printerr("zoo-case: unknown body %s" % body_id)
		get_tree().quit(2)
		return
	while Core.frame(c0):
		pass
	var res: Dictionary = Core.finish(c0)
	hits = Core.fault_frames(c0)
	total_frames = int(res.frames)
	for chk in res.broken:
		var b: Dictionary = res.broken[chk]
		if bool(b.broken):
			faults.append({"check": chk, "first": int(b.first), "leg": str(b.leg), "worst": float(b.worst), "frames": int(b.frames), "at": int(b.at)})
	faults.sort_custom(func(x, y): return int(x.first) < int(y.first))
	Core.close(c0)
	print("case %s : %s  %d frames (%.1f s)  plausibility %s  broken: %d" % [body_id, course, total_frames, total_frames / FPS, str(res.plausibility), faults.size()])
	for f in faults:
		print("  %-16s first frame %4d  %3d frames  worst %.3f (leg %s, frame %d)" % [f.check, f.first, f.frames, f.worst, f.leg, f.at])
	if report_only or DisplayServer.get_name() == "headless":
		get_tree().quit(0)
		return
	# the window
	var layer := CanvasLayer.new()
	hud.position = Vector2(12, 8)
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	add_child(layer)
	overlay = Overlay.new()
	if "--overlay=0" in OS.get_cmdline_user_args():
		overlay.enabled = false
	add_child(overlay)
	_restart()
	if start_fault != "":
		for f in faults:
			if f.check == start_fault:
				start_frame = int(f.first)
				break
	if start_frame >= 0:
		seek(start_frame)
		playing = false
		if shot != "":
			shot_frame = start_frame
	elif shot != "":
		seek(maxi(0, total_frames / 2))
		shot_frame = fi

func _restart() -> void:
	if not ctx.is_empty():
		Core.close(ctx)
	ctx = Core.open(self, body_id, course)
	ctx.z.hud.get_parent().visible = false
	cam = ctx.z.camera
	fi = -1
	acc = 0.0
	_step()

## Advances the live case one recorded frame. Returns false at the end of the case.
func _step() -> bool:
	if not Core.frame(ctx):
		return false
	fi = ctx.rec.states.size() - 1
	return true

func seek(f: int) -> void:
	f = clampi(f, 0, maxi(0, total_frames - 1))
	if f < fi:
		_restart()
	while fi < f:
		if not _step():
			break
	_show()

func _show() -> void:
	_camera()
	overlay.show_frame(ctx, fi, hits)
	var lines := []
	lines.append("%s : %s    frame %d / %d    %s    speed %s    loop %s    overlay %s" % [body_id, course, fi, total_frames, "playing" if playing else "PAUSED",
		str(speed), "on" if loop else "off", "on" if overlay.enabled else "off"])
	var here := []
	for h in hits.get(fi, []):
		here.append("%s %s %.3f" % [h.check, ("L%d" % h.leg) if h.leg >= 0 else "body", h.value])
	lines.append("faults here: " + (", ".join(here) if not here.is_empty() else "none"))
	var fl := []
	for f in faults:
		fl.append("%s@%d" % [f.check, f.first])
	lines.append("first frames: " + (", ".join(fl) if not fl.is_empty() else "no broken check"))
	lines.append("Space pause  . / , step  1-4 speed  N / B next / prev fault  O overlay  L loop  R restart  Esc quit")
	hud.text = "\n".join(lines)

func _camera() -> void:
	var host = ctx.host
	var r: Dictionary = ctx.r
	var h: float = host.height()
	var g: Dictionary = ctx.genome
	var zmin := INF
	var zmax := -INF
	for nd in g.get("nodes", []):
		zmin = minf(zmin, float(nd.z))
		zmax = maxf(zmax, float(nd.z))
	var span := maxf(zmax - zmin, 1.0)
	var dist := clampf(maxf(h * 3.0 + 2.0, span * 1.5), 3.0, 40.0) * cam_zoom
	var yaw: float = float(ctx.rec.yaw[maxi(fi, 0)]) + cam_yaw if fi >= 0 else cam_yaw
	var tgt: Vector3 = host.global_position + Vector3(0, h * 0.45, 0)
	var pos: Vector3 = tgt + Vector3(sin(yaw) * cos(cam_pitch), sin(cam_pitch), cos(yaw) * cos(cam_pitch)) * dist
	pos.y = maxf(pos.y, float(r.ground.call(pos.x, pos.z)) + 0.6)
	cam.position = pos
	cam.look_at(tgt)

func _process(delta: float) -> void:
	if ctx.is_empty():
		return
	if shot_frame >= 0:
		return
	if playing:
		acc += delta * speed
		var moved := false
		while acc >= 1.0 / FPS:
			acc -= 1.0 / FPS
			if not _step():
				if loop:
					_restart()
				else:
					playing = false
				break
			moved = true
		if moved or not playing:
			_show()
	else:
		_camera()

func _physics_process(_d: float) -> void:
	if shot_frame >= 0 and ctx.size() > 0:
		var f := shot_frame
		shot_frame = -1
		_show()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_jpg(shot, 0.88)
		print("shot %s frame %d" % [shot, f])
		get_tree().quit(0)

func _jump_fault(dir: int) -> void:
	if faults.is_empty():
		return
	var firsts := []
	for f in faults:
		if int(f.first) not in firsts:
			firsts.append(int(f.first))
	var target := -1
	if dir > 0:
		for v in firsts:
			if v > fi:
				target = v
				break
		if target < 0:
			target = firsts[0]
	else:
		for k in range(firsts.size() - 1, -1, -1):
			if firsts[k] < fi:
				target = firsts[k]
				break
		if target < 0:
			target = firsts[-1]
	playing = false
	seek(target)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_zoom = maxf(0.2, cam_zoom * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_zoom = minf(5.0, cam_zoom * 1.1)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			drag = mb.pressed
	elif ev is InputEventMouseMotion and drag:
		var mm := ev as InputEventMouseMotion
		cam_yaw -= mm.relative.x * 0.006
		cam_pitch = clampf(cam_pitch + mm.relative.y * 0.004, 0.02, 1.45)
	elif ev is InputEventKey and (ev as InputEventKey).pressed:
		var k := (ev as InputEventKey).keycode
		match k:
			KEY_SPACE:
				if not (ev as InputEventKey).echo:
					playing = not playing
			KEY_RIGHT, KEY_PERIOD:
				playing = false
				seek(fi + 1)
			KEY_LEFT, KEY_COMMA:
				playing = false
				seek(fi - 1)
			KEY_1:
				speed = 1.0
			KEY_2:
				speed = 0.5
			KEY_3:
				speed = 0.25
			KEY_4:
				speed = 0.1
			KEY_N, KEY_PAGEDOWN:
				if not (ev as InputEventKey).echo:
					_jump_fault(1)
			KEY_B, KEY_PAGEUP:
				if not (ev as InputEventKey).echo:
					_jump_fault(-1)
			KEY_O:
				if not (ev as InputEventKey).echo:
					overlay.enabled = not overlay.enabled
					_show()
			KEY_L:
				if not (ev as InputEventKey).echo:
					loop = not loop
			KEY_R:
				_restart()
				playing = true
			KEY_ESCAPE, KEY_Q:
				get_tree().quit(0)
