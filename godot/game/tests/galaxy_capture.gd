extends SceneTree
## Evidence for the start-screen galaxy (docs/briefs/start-galaxy.md), software GL. Run with --fixed-fps 30. Args after "--":
##   out=DIR mode=off|a|b|c size=WxH task=still|clip|contrast|cost [quality=low|medium|high] [lang=es]
const PLANET_PATH := "res://game/planet/planet.tscn"
var out := "/tmp/galaxy"
var mode := "off"
var sz := Vector2i(1280, 720)
var task := "still"
var lang := "es"
var quality := "auto"
var game
var menu: Control
var st: Control
var _keep: Resource

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		elif a.begins_with("mode="): mode = a.substr(5)
		elif a.begins_with("size="):
			var p := a.substr(5).split("x")
			sz = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("task="): task = a.substr(5)
		elif a.begins_with("lang="): lang = a.substr(5)
		elif a.begins_with("quality="): quality = a.substr(8)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings["language"] = lang
	game.settings["quality"] = quality
	var moving := task == "clip" and (mode == "off" or mode == "c")     # these two clips are a launch; a and b show the screen at rest
	game.settings["force_opening"] = moving
	game.settings["skip_opening"] = not moving
	load("res://game/menu/galaxy_sky.gd").forced_mode = mode
	# a save, so Continue is on screen as for a returning player (inside this run's isolated user dir)
	var Scenario = load("res://devtools/scenario.gd")
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	FileAccess.open("%s/%s.json" % [Scenario.save_dir, Scenario.SAVE_SLOT], FileAccess.WRITE).store_string("{}")
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size = sz
	DirAccess.make_dir_recursive_absolute(out)
	_keep = load(PLANET_PATH)          # loaded before the menu, so the planet is there from its first frame
	await process_frame
	menu = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	st = menu.start
	match task:
		"clip": await _clip()
		"still": await _still()
		"contrast": await _contrast()
		"cost": await _cost()
	DirAccess.remove_absolute("%s/%s.json" % [Scenario.save_dir, Scenario.SAVE_SLOT])
	quit(0)

func _settle() -> void:
	while st.planet == null:
		await process_frame
	await _frames(12)
	st.planet.spin = false
	st.planet.frozen_clock = 20.0
	if st.sky != null:
		st.sky.pointer = st.size * 0.5
		st.sky.set_process(false)
		st.sky.set_clock(0.0)
	await _frames(3)

func _still() -> void:
	await _settle()
	(await _grab()).save_jpg("%s/%s-%dx%d.jpg" % [out, "hoy" if mode == "off" else mode, sz.x, sz.y], 0.9)

func _clip() -> void:
	for i in 300:                       # 10 s at 30 fps
		if st.sky != null and mode != "c":
			var a := TAU * i / 300.0    # the pointer draws one slow loop, to show the parallax
			st.sky.pointer = st.size * (Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.45)
		await process_frame
		(await _grab()).save_jpg("%s/f%04d.jpg" % [out, i], 0.9)

static func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

static func _lum(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)

## Every menu word on screen as {name, rect (canvas), colour}.
func _words() -> Array:
	var list: Array = []
	for n in [st.title_label, st.name_label, st.genome_label, st.line_label, st.continue_button, st.play_button, st.creator_button, st.quit_button]:
		if n == null or not n.is_visible_in_tree() or n.text == "":
			continue
		var f: Font = n.get_theme_font("font")
		var fs: int = n.get_theme_font_size("font_size")
		var dim: Vector2 = f.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var h: float = n.size.y
		list.append({"name": n.text, "rect": Rect2(n.global_position + Vector2(0, maxf(0.0, (h - dim.y) * 0.5)), dim), "colour": n.get_theme_color("font_color")})
	return list

## Contrast of each word against the brightest pixel behind it, over a full turn of the galaxy and the pointer at rest and in two corners.
func _contrast() -> void:
	await _settle()
	var words := _words()
	for n in [st._ui, menu.version_label]:
		n.visible = false
	var scale_ := Vector2(sz) / st.size
	var worst := {}
	var turns := 24 if st.sky != null else 1
	for k in turns:
		for corner in ([Vector2(0.5, 0.5), Vector2(0.02, 0.02), Vector2(0.98, 0.98)] if st.sky != null else [Vector2(0.5, 0.5)]):
			if st.sky != null:
				st.sky.spin_start = 0.6 + TAU * k / turns
				st.sky.set_clock(0.0)
				st.sky._shift = -(corner - Vector2(0.5, 0.5)) * 20.0
				st.sky.set_param("shift", st.sky._shift)
			await _frames(1)
			var img := await _grab()
			for w in words:
				var r: Rect2 = w.rect
				var top := 0.0
				for y in range(int(r.position.y * scale_.y), mini(img.get_height(), int(r.end.y * scale_.y) + 1)):
					for x in range(int(r.position.x * scale_.x), mini(img.get_width(), int(r.end.x * scale_.x) + 1)):
						top = maxf(top, _lum(img.get_pixel(x, y)))
				worst[w.name] = maxf(worst.get(w.name, 0.0), top)
	for w in words:
		print("CONTRAST %s %dx%d '%s' %.2f" % [mode, sz.x, sz.y, w.name, (_lum(w.colour) + 0.05) / (worst[w.name] + 0.05)])

## Frame time with and without the backdrop, alternating in one process so the machine's load falls on both alike.
func _cost() -> void:
	await _settle()
	st.planet.spin = quality != "low"
	st.planet.frozen_clock = -1.0
	var Sky = load("res://game/menu/galaxy_sky.gd")
	var ms := {}
	var draws := {}
	var points := {}
	for round_ in 5:
		for m in ["off", "a", "b"]:
			if st.sky != null:
				st.sky.free()
				st.sky = null
			st.sky_mode = m
			if m != "off":
				Sky.forced_mode = m
				st._add_sky()
				st._rest_sky()
				points[m] = st.sky.particles
			await _frames(4)
			var t0 := Time.get_ticks_usec()
			for i in 30:
				await process_frame
				await RenderingServer.frame_post_draw
			if not ms.has(m):
				ms[m] = []
			ms[m].append((Time.get_ticks_usec() - t0) / 30000.0)
			draws[m] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	for m in ms:
		var ratio: Array = []
		for i in ms[m].size():
			ratio.append(ms[m][i] / ms["off"][i])     # each round against its own "off" block
		ratio.sort()
		print("COST quality=%s %s points=%d draws=%d ratio=%.2f spread=%.2f..%.2f ms=%s" % [quality, m, points.get(m, 0), draws[m], ratio[2], ratio[0], ratio[4], str(ms[m].map(func(v): return snappedf(v, 1.0)))])
	for m in ["a", "b"]:
		Sky.forced_mode = m
		var s: Control = Sky.new()
		s.tier = 0
		var p: Dictionary = Sky.pose(m, Vector2(1280, 720))
		for t in [1, 2, 3]:
			s.tier = t
			var rng := RandomNumberGenerator.new()
			rng.seed = Sky.SEED
			var all: Array = s._points(rng)
			all.append_array(s._lanes(rng))
			var px := 0.0
			for q in all:
				var side: float = -q[3] * p.radius if q[3] < 0.0 else q[3] * (p.grain if q[2] < 50.0 else 1.0)
				px += side * side
			print("OVERDRAW %s tier=%d points=%d quad_px=%.2fM screens=%.1f" % [m, t, all.size(), px / 1e6, px / (1280.0 * 720.0)])
		s.free()
