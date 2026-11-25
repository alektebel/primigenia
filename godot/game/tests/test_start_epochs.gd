extends SceneTree
## Numeric test of the start-screen planet (spec s2.4): the six epochs must read apart at 200 px in grey.
## Needs a renderer (software GL under xvfb is fine); it never asserts a frame rate:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 600 godot --rendering-driver opengl3 --path godot \
##     --script res://game/tests/test_start_epochs.gd [-- OUT_DIR] [sweep]
## Thresholds are the spec's; round 4 (A110) loosened only: Creature and Band day whites 0.08-0.24, Space night lit fraction 0.10-0.40, and the night
## shares follow the new suns (planet_geom SUN_AZ_KEYS). The grey gaps are unchanged. Exit code 1 if any check fails at the launch longitude.
## `sweep` (round 3, the planet turns): the same checks again at 8 longitudes, 0 45 90 ... 315 degrees from the launch one. Those results are
## printed (SWEEP lines, with every failing check named by epoch or pair and longitude) but do not set the exit code: a failure there is a
## conflict between realism and the grey test that the owner decides, not something to loosen.
const Metrics = preload("res://game/planet/planet_metrics.gd")
const NAMES := ["Cell", "Creature", "Band", "Realm", "Industry", "Space"]
const SIZE := Vector2i(640, 360)
const GAP_ADJACENT := 16.0
const GAP_OTHER := 14.0
# night share target (+-0.04), lit fraction range, day mean range, day std range, day white range
const SPEC := [
	{"night": 0.45, "lit": [0.06, 0.09], "mean": [95.0, 120.0], "std": [0.0, 20.0], "white": [0.0, 0.0]},
	{"night": 0.24, "lit": [0.0, 0.0], "mean": [105.0, 130.0], "std": [50.0, 255.0], "white": [0.08, 0.24], "night_mean_max": 8.0},
	{"night": 0.31, "lit": [0.004, 0.009], "mean": [105.0, 130.0], "std": [50.0, 255.0], "white": [0.08, 0.24]},
	{"night": 0.29, "lit": [0.03, 0.05], "mean": [110.0, 135.0], "std": [45.0, 255.0], "white": [0.0, 1.0]},
	{"night": 0.42, "lit": [0.12, 0.16], "mean": [90.0, 110.0], "std": [25.0, 35.0], "white": [0.0, 0.06]},
	{"night": 0.52, "lit": [0.10, 0.40], "mean": [100.0, 125.0], "std": [40.0, 255.0], "white": [0.0, 1.0]},
]
var _fails := 0
var _planet

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + text)
	if not ok:
		_fails += 1

func _frame(e: float, land := false) -> Image:
	_planet.debug_land = land
	_planet.epoch = e
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _planet.capture_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var holder := Control.new()
	root.add_child(holder)
	_planet = load("res://game/planet/planet.tscn").instantiate()
	holder.add_child(_planet)
	_planet.render_size = SIZE
	_planet.frozen_clock = 20.0    # time frozen at t = 20 s
	_planet.spin = false      # libration 0
	var imgs: Array = []
	var sigs: Array = []
	var smalls: Array = []
	for e in 6:
		var img: Image = await _frame(float(e))
		imgs.append(img)
		sigs.append(Metrics.analyze(img, float(e)))
		smalls.append(Metrics.grey_small(img))
	print("--- 1. grey gap between epochs (mean absolute grey difference over the disc's bounding box at 200 px, 0-255)")
	for i in 6:
		for j in range(i + 1, 6):
			var gap := Metrics.mean_abs_diff(smalls[i], smalls[j])
			var need := GAP_ADJACENT if j == i + 1 else GAP_OTHER
			_check(gap >= need, "gap %s-%s = %.1f (need >= %.0f)" % [NAMES[i], NAMES[j], gap, need])
	print("--- 2. signature of each epoch (spec 2.1)")
	for e in 6:
		var s: Dictionary = sigs[e]
		var sp: Dictionary = SPEC[e]
		print("    %s: night %.3f  lit %.4f  night mean %.1f  day mean %.1f  std %.1f  white %.3f" % [NAMES[e], s.night_share, s.lit_fraction, s.night_mean, s.day_mean, s.day_std, s.day_white])
		_check(absf(s.night_share - sp.night) <= 0.04, "%s night share %.3f within 0.04 of %.2f" % [NAMES[e], s.night_share, sp.night])
		_check(s.lit_fraction >= sp.lit[0] - 1e-6 and s.lit_fraction <= sp.lit[1] + 1e-6, "%s lit fraction %.4f in [%.3f, %.3f]" % [NAMES[e], s.lit_fraction, sp.lit[0], sp.lit[1]])
		_check(s.day_mean >= sp.mean[0] and s.day_mean <= sp.mean[1], "%s day mean grey %.1f in [%.0f, %.0f]" % [NAMES[e], s.day_mean, sp.mean[0], sp.mean[1]])
		_check(s.day_std >= sp.std[0] and s.day_std <= sp.std[1], "%s day std %.1f in [%.0f, %.0f]" % [NAMES[e], s.day_std, sp.std[0], sp.std[1]])
		_check(s.day_white >= sp.white[0] - 1e-6 and s.day_white <= sp.white[1] + 1e-6, "%s day whites (>200) %.3f in [%.2f, %.2f]" % [NAMES[e], s.day_white, sp.white[0], sp.white[1]])
		if sp.has("night_mean_max"):
			_check(s.night_mean < sp.night_mean_max, "%s night zone mean grey %.1f under %.0f" % [NAMES[e], s.night_mean, sp.night_mean_max])
	print("--- 3. lit fraction rises Creature < Band < Realm < Industry < Space")
	for e in range(1, 5):
		_check(sigs[e].lit_fraction < sigs[e + 1].lit_fraction, "lit %s %.4f < %s %.4f" % [NAMES[e], sigs[e].lit_fraction, NAMES[e + 1], sigs[e + 1].lit_fraction])
	print("--- 4. same world: land mask identical in all six epochs at the frozen rotation")
	var ref: PackedByteArray = (await _frame(0.0, true)).get_data()
	for e in range(1, 6):
		var cur: PackedByteArray = (await _frame(float(e), true)).get_data()
		_check(cur == ref, "land mask epoch %d identical to epoch 0 (%d bytes)" % [e, cur.size()])
	_planet.debug_land = false
	if args.size() > 0:
		DirAccess.make_dir_recursive_absolute(args[0])
		var tw: int = smalls[0].get_width()
		var th: int = smalls[0].get_height()
		var sheet := Image.create(6 * tw + 7 * 8, th + 16, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.02, 0.02, 0.02))
		for i in 6:
			sheet.blit_rect(Metrics.to_grey_image(smalls[i]), Rect2i(0, 0, tw, th), Vector2i(8 + i * (tw + 8), 8))
		sheet.save_jpg(args[0] + "/grey-sheet-test.jpg", 0.95)
	print("RESULT: %d check(s) failed" % _fails)
	var launch_fails := _fails
	if args.has("sweep"):
		await _sweep()
	quit(1 if launch_fails > 0 else 0)

## The whole check list at 8 longitudes. Report only.
func _sweep() -> void:
	var total_fail := 0
	var total := 0
	for k in 8:
		var ph := 45.0 * float(k)
		_planet.phase_deg = ph
		var sigs: Array = []
		var smalls: Array = []
		for e in 6:
			var img: Image = await _frame(float(e))
			sigs.append(Metrics.analyze(img, float(e)))
			smalls.append(Metrics.grey_small(img))
		var fails: Array = []
		var n := 0
		for i in 6:
			for j in range(i + 1, 6):
				n += 1
				var gap := Metrics.mean_abs_diff(smalls[i], smalls[j])
				var need := GAP_ADJACENT if j == i + 1 else GAP_OTHER
				if gap < need:
					fails.append("gap %s-%s %.1f<%.0f" % [NAMES[i], NAMES[j], gap, need])
		for e in 6:
			var s: Dictionary = sigs[e]
			var sp: Dictionary = SPEC[e]
			n += 5
			if absf(s.night_share - sp.night) > 0.04:
				fails.append("%s night %.3f" % [NAMES[e], s.night_share])
			if s.lit_fraction < sp.lit[0] - 1e-6 or s.lit_fraction > sp.lit[1] + 1e-6:
				fails.append("%s lit %.4f not in [%.3f,%.3f]" % [NAMES[e], s.lit_fraction, sp.lit[0], sp.lit[1]])
			if s.day_mean < sp.mean[0] or s.day_mean > sp.mean[1]:
				fails.append("%s day mean %.1f not in [%.0f,%.0f]" % [NAMES[e], s.day_mean, sp.mean[0], sp.mean[1]])
			if s.day_std < sp.std[0] or s.day_std > sp.std[1]:
				fails.append("%s day std %.1f not in [%.0f,%.0f]" % [NAMES[e], s.day_std, sp.std[0], sp.std[1]])
			if s.day_white < sp.white[0] - 1e-6 or s.day_white > sp.white[1] + 1e-6:
				fails.append("%s whites %.3f not in [%.2f,%.2f]" % [NAMES[e], s.day_white, sp.white[0], sp.white[1]])
			if sp.has("night_mean_max"):
				n += 1
				if s.night_mean >= sp.night_mean_max:
					fails.append("%s night mean %.1f" % [NAMES[e], s.night_mean])
		for e in range(1, 5):
			n += 1
			if sigs[e].lit_fraction >= sigs[e + 1].lit_fraction:
				fails.append("lit order %s>=%s" % [NAMES[e], NAMES[e + 1]])
		total_fail += fails.size()
		total += n
		print("SWEEP lon +%3d deg: %d of %d checks fail%s" % [int(ph), fails.size(), n, "" if fails.is_empty() else ":  " + ";  ".join(PackedStringArray(fails))])
	_planet.phase_deg = 0.0
	print("SWEEP total: %d of %d checks fail over 8 longitudes (report only)" % [total_fail, total])
