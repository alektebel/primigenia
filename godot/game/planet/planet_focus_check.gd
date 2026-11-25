extends SceneTree
## The real focus_home() call, run in frames (round 6): both directions, the epoch-1 go_to() that calls it, reduced motion (a jump), and the rotation resuming.
## Checks the planet's own numbers (the rest position puts home at its screen x) and writes a filmstrip of the frames of each run.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 600 godot --rendering-driver opengl3 --path godot \
##     --script res://game/planet/planet_focus_check.gd -- OUT_DIR
const Geom = preload("res://game/planet/planet_geom.gd")
var _planet
var _fails := 0
var _out := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + text)
	if not ok:
		_fails += 1

func _home_x() -> float:
	var sol: Dictionary = Geom.solve_home(Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON))
	var lon: float = (sol.lon0 as float) + float(_planet.phase_deg) + float(_planet.get("_spin_deg"))
	var v: Vector3 = Geom.basis_of(lon, sol.tilt as float) * Geom.dir_of(Geom.HOME_LAT, Geom.HOME_LON)
	return Geom.CENTER_FRAC.x + v.x * Geom.RADIUS_FRAC * 9.0 / 16.0   # as a fraction of the frame width (16:9)

func _frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _planet.capture_image()
	img.convert(Image.FORMAT_RGB8)
	return img

## Starts from a spin angle, calls `start` and records every frame until the focus tween has finished (at most 300 frames).
func _run_case(name: String, from_deg: float, start: Callable, reduced := false) -> Array:
	_planet.reduced_motion = reduced
	_planet.set("_spin_deg", from_deg)
	_planet.set("_focusing", false)
	await process_frame
	var t0 := Time.get_ticks_msec()
	start.call()
	var degs: Array = [float(_planet.get("_spin_deg"))]
	var frames: Array = []
	var n := 0
	while bool(_planet.get("_focusing")) and n < 300:
		frames.append(await _frame())
		degs.append(float(_planet.get("_spin_deg")))
		n += 1
	frames.append(await _frame())
	print("%s: from %.1f deg, %d frames over %d ms, spin angles %s" % [name, from_deg, n, Time.get_ticks_msec() - t0, str(degs.map(func(d): return snappedf(d, 0.1)))])
	return [degs, frames]

func _strip(name: String, frames: Array) -> void:
	var pick: Array = []
	var k := mini(frames.size(), 6)
	for i in k:
		pick.append(frames[int(round(float(i) * float(frames.size() - 1) / float(maxi(k - 1, 1))))])
	var tw := 320
	var th := 180
	var sheet := Image.create(tw * pick.size(), th, false, Image.FORMAT_RGB8)
	for i in pick.size():
		var im: Image = pick[i].duplicate()
		im.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, tw, th), Vector2i(i * tw, 0))
	sheet.save_jpg("%s/focus-%s.jpg" % [_out, name], 0.8)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "/tmp/planet-focus"
	DirAccess.make_dir_recursive_absolute(_out)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.size = Vector2(1280, 720)
	_planet.render_size = Vector2i(640, 360)
	_planet.frozen_clock = 20.0   # the clouds hold still; the spin below is driven by hand and by the tween, as in the game
	_planet.epoch = 1.0
	var target_x := Geom.HOME_SCREEN_FRAC.x
	_planet.set("_spin_deg", 0.0)
	await process_frame
	_check(absf(_home_x() - target_x) < 0.002, "rest position puts home at x = %.4f w (got %.4f)" % [target_x, _home_x()])
	# forward: 250 degrees is 110 short of a full turn, so the shortest way is on, in the planet's own direction
	var r = await _run_case("forward", 250.0, func(): _planet.focus_home())
	var d: Array = r[0]
	_check(float(d[d.size() - 1]) > 359.9 or absf(float(d[d.size() - 1])) < 0.1 or absf(float(d[d.size() - 1]) - 360.0) < 0.1, "forward run ends at the rest position (%.2f)" % float(d[d.size() - 1]))
	var mono := true
	for i in range(1, d.size()):
		if float(d[i]) < float(d[i - 1]) - 1e-3 and float(d[i - 1]) - float(d[i]) < 180.0:   # the last step wraps 360 to 0: the same angle
			mono = false
	_check(mono, "forward run only ever turns in the planet's direction")
	_check(not bool(_planet.get("_focusing")), "forward run is finished")
	_check(absf(_home_x() - target_x) < 0.002, "forward run: home at x = %.4f w" % _home_x())
	_strip("forward", r[1])
	# backward: 100 degrees past rest, the shortest way is back
	r = await _run_case("backward", 100.0, func(): _planet.focus_home())
	d = r[0]
	var mono_b := true
	for i in range(1, d.size()):
		if float(d[i]) > float(d[i - 1]) + 1e-3:
			mono_b = false
	_check(mono_b, "backward run only ever turns back")
	_check(absf(fposmod(float(d[d.size() - 1]) + 180.0, 360.0) - 180.0) < 0.1, "backward run ends at the rest position (%.2f)" % float(d[d.size() - 1]))
	_check(absf(_home_x() - target_x) < 0.002, "backward run: home at x = %.4f w" % _home_x())
	_strip("backward", r[1])
	# go_to(1) from another epoch brings home into view together with the morph
	_planet.epoch = 3.0
	r = await _run_case("goto1", 200.0, func(): _planet.go_to(1.0))
	await create_timer(1.0).timeout
	_check(absf(_planet.epoch - 1.0) < 0.01, "go_to(1) ends at epoch 1 (%.3f)" % _planet.epoch)
	_check(absf(fposmod(float(_planet.get("_spin_deg")) + 180.0, 360.0) - 180.0) < 0.5, "go_to(1) put the planet at its rest position (%.2f)" % float(_planet.get("_spin_deg")))
	_strip("goto1", r[1])
	# reduced motion: a jump, no tween, and the planet stays still
	_planet.set("_spin_deg", 100.0)
	_planet.reduced_motion = true
	_planet.focus_home()
	_check(not bool(_planet.get("_focusing")), "reduced motion: no tween running")
	_check(absf(fposmod(float(_planet.get("_spin_deg")) + 180.0, 360.0) - 180.0) < 0.01, "reduced motion: jumped to rest at once (%.3f)" % float(_planet.get("_spin_deg")))
	_check(absf(_home_x() - target_x) < 0.002, "reduced motion: home at x = %.4f w" % _home_x())
	var a := float(_planet.get("_spin_deg"))
	for i in 10:
		await process_frame
	_check(absf(float(_planet.get("_spin_deg")) - a) < 1e-6, "reduced motion: the planet stays still afterwards")
	# the rotation resumes after a normal focus
	_planet.reduced_motion = false
	_planet.frozen_clock = -1.0
	_planet.spin_scale = 30.0
	await _run_case("resume", 120.0, func(): _planet.focus_home())
	var b := float(_planet.get("_spin_deg"))
	for i in 12:
		await process_frame
	_check(absf(fposmod(float(_planet.get("_spin_deg")) - b + 180.0, 360.0) - 180.0) > 0.05, "rotation resumes after the focus (%.2f -> %.2f)" % [b, float(_planet.get("_spin_deg"))])
	print("RESULT: %d check(s) failed" % _fails)
	quit(1 if _fails > 0 else 0)
