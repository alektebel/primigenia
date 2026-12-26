extends "res://devtools/tools/patas.gd"
## LEG-1 evidence (docs/briefs/legs-standard.md): one creature, the same cameras before and after. Software GL only, look only.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/legs_std_shots.gd -- <job.json>
##   job: {id, out, size [w,h], frames, segment "views" | "one" | "clip", yaw (clip only, radians; PI/2 = side)}
##   "views": stand_<cam>.jpg and walk_<cam>.jpg (mid-walk), cam = side front q34 game leg. "one": stand_q34.jpg. "clip": walking frames.
const VIEWS := {"side": [PI * .5, .06, 1.0], "front": [0.0, .12, 1.0], "q34": [PI * .25, .22, 1.0], "game": [PI * .3, .42, 2.6]}
const WALK_FRAME := 20   ## the walk still: this many 30 Hz frames after the warm-up

func _run() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	size = Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.make_dir_recursive_absolute(job.out)
	stage = CreaturePreview.new(self, size)
	_build()
	for i in 6:
		await process_frame
	fr = _framing()
	_jaw(0.0)
	for k in 3:
		await RenderingServer.frame_post_draw
	match str(job.segment):
		"one":
			await _view("stand", "q34", Vector3.ZERO)
		"views":
			for n in VIEWS:
				await _view("stand", n, Vector3.ZERO)
			await _leg_view("stand_leg", Vector3.ZERO)
			await _walk_at(false)
		"clip":
			await _walk_at(true)
	quit()

func _view(prefix: String, name: String, at: Vector3) -> void:
	var v: Array = VIEWS[name]
	stage.orbit(fr.mid + at, v[0], v[1], fr.dist * .72 * v[2], fr.fov)
	await _save("%s_%s" % [prefix, name])

## Close side view of the right-hand legs.
func _leg_view(name: String, at: Vector3) -> void:
	var h := _leg_len()
	stage.orbit(Vector3(fr.px, h * .55, fr.pz) + at, PI * .5, .05, maxf(h * 3.4, fr.len * 1.7), 30.0)
	await _save(name)

func _walk_at(clip: bool) -> void:
	var desc := Adapter.loco_describe(c, 1.0)
	var morph = Morph.analyse(desc)
	var ctl = Ctl.new(morph, func(_x, _z): return 0.0)
	ctl.reset(Vector3.ZERO, 0.0)
	var speed := sqrt(GAIT_FROUDE * 9.81 * maxf(morph.hip_height, .1))
	var pos := Vector3.ZERO
	var n := int(job.frames) if clip else WALK_FRAME + 1
	_ground_marks(speed * (n / 30.0 + WALK_WARMUP) + 6.0)
	var dt := 1.0 / 90.0
	var steps := int(WALK_WARMUP / dt)
	var f := -1
	for s in steps + n * 3:
		var v := Vector3(0, 0, speed * minf(1.0, float(s) / 45.0))
		pos += v * dt
		ctl.step(dt, Vector3(pos.x, 0.0, pos.z), 0.0, v)
		Adapter.loco_apply(c, ctl.pose, desc)
		if s >= steps and (s - steps) % 3 == 0:
			f += 1
			if clip:
				stage.orbit(fr.mid + pos, float(job.get("yaw", PI * .5)), .12, fr.dist * .82, fr.fov)
				await _save("%04d" % f)
			elif f == WALK_FRAME:
				for name in VIEWS:
					await _view("walk", name, pos)
				await _leg_view("walk_leg", pos)
