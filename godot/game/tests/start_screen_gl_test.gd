extends SceneTree
## Renderer test of the start screen (software GL is fine; never asserts a frame rate):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a nice -n 10 timeout 900 godot --rendering-driver opengl3 --path godot --script res://game/tests/start_screen_gl_test.gd
## 1. No text, ruler or Quit pixel overlaps a planet pixel brighter than grey 40, six epochs x four window shapes (16:9 at 1x and 1.5x, 21:9, 4:3).
## 2. Leaving frees the planet and stops its viewport; quality low renders at half size and stops updating when idle.
## 3. The opening draws and ends with the planet in its rest framing (debug framing reset).
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1440, 1080)]
var fails := 0
var checks := 0
var game

func ok(cond: bool, msg: String) -> void:
	checks += 1
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _grey(c: Color) -> float:
	return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0

func _text_rects(s) -> Array:
	var rects: Array = []
	for l in [s.title_label, s.tagline_label, s.name_label, s.line_label, s.genome_label, s.legacy_label, s.soon_label]:
		if l == null or not l.visible:
			continue
		var f: Font = l.get_theme_font("font")
		var fs: int = l.get_theme_font_size("font_size")
		var w := minf(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, l.size.x)
		rects.append(Rect2(l.global_position, Vector2(w, minf(l.size.y, fs * 1.4))))
	for b in [s.enter_button, s.continue_button, s.play_button, s.creator_button, s.plain_button, s.quit_button]:
		if b == null or not b.visible:
			continue
		var f2: Font = b.get_theme_font("font")
		var fs2: int = b.get_theme_font_size("font_size")
		rects.append(Rect2(b.global_position + Vector2(-24, 0), Vector2(f2.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x + 24, fs2 * 1.4)))
	var rr: Rect2 = s.ruler_rect()
	rects.append(Rect2(rr.position + Vector2(10, 0), Vector2(s.ruler.ruler_w, rr.size.y - 6)))
	return rects

func _overlap(s, img: Image) -> int:
	var worst := 0
	var pr: Rect2 = s.planet_rect
	for r: Rect2 in _text_rects(s):
		var a: Vector2 = (r.position - pr.position) / pr.size * Vector2(img.get_size())
		var b: Vector2 = (r.end - pr.position) / pr.size * Vector2(img.get_size())
		var hits := 0
		for y in range(maxi(0, int(a.y)), mini(img.get_height(), int(b.y) + 1)):
			for x in range(maxi(0, int(a.x)), mini(img.get_width(), int(b.x) + 1)):
				if _grey(img.get_pixel(x, y)) > 40.0:
					hits += 1
		worst = maxi(worst, hits)
	return worst

func _run() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings["language"] = "en"
	game.settings["skip_opening"] = true
	var L = load("res://cell/cell_legacy.gd")
	game.legacy_path = "user://cell_legacy_gl_test.json"
	L.save(L.derive({"atp_min": 170, "mem": 98, "tier": 3, "pieces": {"fl": 12, "spn": 4, "ldh": 3, "pk": 3}}, {"cells": 7, "defense": 1}), game.legacy_path)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var runs: Array = []
	for z in SIZES:
		runs.append([z, "en"])
	runs.append([Vector2i(1280, 720), "es"])
	for run_ in runs:
		var sz: Vector2i = run_[0]
		game.settings["language"] = run_[1]
		root.size = sz
		await process_frame
		var m = load("res://game/menu/main_menu.tscn").instantiate()
		root.add_child(m)
		var s = m.start
		var n := 0
		while s.planet == null and n < 900:
			await process_frame
			n += 1
		s.planet.frozen_clock = 20.0
		s.planet.spin = false
		await create_timer(0.4).timeout
		var worst_all := 0
		var worst_e := -1
		for e in 6:
			s.select(e)
			if s.planet._tween != null:
				s.planet._tween.kill()
			s.planet.epoch = float(e)
			s.planet.focus_home(0.0)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = s.planet.capture_image()
			var o := _overlap(s, img)
			if o > worst_all:
				worst_all = o
				worst_e = e
		var probe: Image = s.planet.capture_image()
		var pr: Rect2 = s.planet_rect
		var sample := pr.position + pr.size * Vector2(0.85, 0.5)
		var lit_hits := 0
		for e2 in [Rect2(sample, Vector2(40, 40))]:
			var a2: Vector2 = (e2.position - pr.position) / pr.size * Vector2(probe.get_size())
			for y in range(int(a2.y), int(a2.y) + 20):
				for x in range(int(a2.x), int(a2.x) + 20):
					if _grey(probe.get_pixel(x, y)) > 40.0:
						lit_hits += 1
		ok(lit_hits > 50, "%dx%d %s: the detector sees lit planet pixels where the disc is (%d), so the zero below means something" % [sz.x, sz.y, run_[1], lit_hits])
		ok(worst_all == 0, "%dx%d %s (canvas %s): no text over a planet pixel above grey 40 in any epoch (worst %d px, epoch %d)" % [sz.x, sz.y, run_[1], str(m.size), worst_all, worst_e])
		m.queue_free()
		await process_frame
		await process_frame
	game.settings["language"] = "en"
	# release
	root.size = Vector2i(1280, 720)
	await process_frame
	var m2 = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m2)
	var s2 = m2.start
	var n2 := 0
	while s2.planet == null and n2 < 900:
		await process_frame
		n2 += 1
	var pl = s2.planet
	var view: SubViewport = pl.get_node("View")
	ok(view.render_target_update_mode != SubViewport.UPDATE_DISABLED, "while the menu shows, the planet renders")
	s2.release()
	ok(view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "release: the planet viewport stops rendering at once")
	await process_frame
	await process_frame
	ok(not is_instance_valid(pl), "release: the planet is freed")
	m2.queue_free()
	await process_frame
	# quality low
	game.settings["quality"] = "low"
	var m3 = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m3)
	var s3 = m3.start
	n2 = 0
	while s3.planet == null and n2 < 900:
		await process_frame
		n2 += 1
	await create_timer(0.5).timeout
	var v3: SubViewport = s3.planet.get_node("View")
	ok(v3.size.x <= 700 and v3.size.y <= 400, "quality low: the planet renders at half resolution (%s for a 1280x720 screen)" % str(v3.size))
	ok(not s3.planet.spin, "quality low: the planet is still")
	ok(v3.render_target_update_mode == SubViewport.UPDATE_DISABLED, "quality low: no rendering while nothing changes")
	s3.select(3)
	await process_frame
	ok(v3.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "quality low: an epoch change wakes the render")
	m3.queue_free()
	game.settings["quality"] = "auto"
	await process_frame
	# the opening
	game.settings["skip_opening"] = false
	game.settings["force_opening"] = true
	var m4 = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m4)
	var s4 = m4.start
	n2 = 0
	while s4.planet == null and n2 < 900:
		await process_frame
		n2 += 1
	s4.freeze_opening = true
	s4.apply_opening(1.0)
	ok(not s4.planet.visible, "opening at 1.0 s: the planet is not there yet")
	s4.apply_opening(2.9)
	ok(s4.planet.visible and s4.planet.debug_radius_frac > 0.0 and s4.planet.debug_radius_frac < 0.74, "opening at 2.9 s: the planet is arriving (radius frac %.3f)" % s4.planet.debug_radius_frac)
	s4.freeze_opening = false
	s4.opening_t = 4.3
	await process_frame
	await process_frame
	ok(not s4.opening_active and s4.galaxy == null and s4.planet.debug_radius_frac < 0.0, "opening end: galaxy freed and the planet back in its rest framing")
	m4.queue_free()
	DirAccess.remove_absolute(game.legacy_path)
	print("start screen GL test: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
