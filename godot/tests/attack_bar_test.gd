extends SceneTree
## Pixel tests and evidence sheets of the attack bar (A142, A143). Software GL under xvfb:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path godot \
##     --script res://tests/attack_bar_test.gd -- <out dir>
## Checks: the fill measured in pixels at cooldown 1 / .75 / .5 / .25 / 0 (0, .25, .5, .75, 1 of the icon, from the bottom),
## the six states pairwise different in greyscale, then sheets (JPG) of the whole HUD at four resolutions, en and es.

const Modes := preload("res://ui/modes.gd")
const GameUI := preload("res://ui/game_ui.gd")
const Petals := preload("res://ui/petals.gd")
const Palette := preload("res://ui/palette.gd")
const Style := preload("res://ui/style.gd")

var out_dir := ""
var fails := 0
var checks := 0
var bg := Color(0.13, 0.20, 0.17)

func ok(cond: bool, msg: String) -> void:
	checks += 1
	print(("ok   " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _kit() -> Array:
	return [
		{"id": "tail_strike", "name": "Tail strike", "move": 4, "role": "control", "stamina": 14, "cooldown": 60},
		{"id": "bite", "name": "Bite", "move": 0, "role": "basic", "stamina": 9, "cooldown": 0},
		{"id": "", "name": "-", "empty": true, "enabled": false, "move": -1},
		{"id": "spit", "name": "Spit", "move": 3, "role": "poke", "stamina": 12, "cooldown": 40},
	]

# One petals control alone in a viewport of size vs, laid out for that size; returns the image.
func _shoot_petals(vs: Vector2i, items: Array, cds: Array, conds: Array, glyphs: bool) -> Image:
	var vp := SubViewport.new()
	vp.size = vs
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var back := ColorRect.new()
	back.color = bg
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(back)
	var pt = Petals.new()
	vp.add_child(pt)
	pt.draw_glyphs = glyphs
	pt.set_items(items, Modes.ATTACK)
	pt.set_cooldowns(cds)
	pt.set_conditions(conds)
	pt._alpha = 1.0
	pt._rise_t = 10.0
	for i in 4:
		pt._flash[i] = 0.0
	pt.visible = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img

func _close(a: Color, b: Color, tol := 0.04) -> bool:
	return absf(a.r - b.r) < tol and absf(a.g - b.g) < tol and absf(a.b - b.b) < tol

func _blend(under: Color, over: Color, a: float) -> Color:
	return Color(lerpf(under.r, over.r, a), lerpf(under.g, over.g, a), lerpf(under.b, over.b, a))

func _test_fill() -> void:
	var vs := Vector2i(1280, 720)
	var disc := _blend(bg, Palette.INK, 0.5)
	var fill := _blend(disc, Palette.MODE_COLORS[&"attack"], Petals.FILL_ALPHA)
	var item := [{"id": "bite", "name": "Bite", "move": 0, "role": "basic", "stamina": 9, "cooldown": 30}]
	for charge in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var img := await _shoot_petals(vs, item, [1.0 - charge], ["", "", "", ""], false)
		var pt = Petals.new()
		pt.view_size = Vector2(vs)
		pt.items = item
		pt.mode = Modes.ATTACK
		var c: Vector2 = pt.bar_pos(0)
		var r := Style.u(Petals.R_BAR)
		# area: interior pixels (radius r - 3) that are fill-coloured, against the geometric expectation
		var inside := 0
		var filled := 0
		var top_row := -1
		var expect := 0
		var level: float = c.y + r - 2.0 * r * charge
		for y in range(int(c.y - r) + 3, int(c.y + r) - 2):
			for x in range(int(c.x - r) + 3, int(c.x + r) - 2):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				if d > r - 3.0:
					continue
				inside += 1
				var px := img.get_pixel(x, y)
				var is_fill := _close(px, fill, 0.05) or (absf(y + 0.5 - level) <= 2.5 and _luma(px) > 0.55)    # the bone edge belongs to the fill
				if is_fill:
					filled += 1
					if top_row < 0:
						top_row = y
				if y + 0.5 >= level:
					expect += 1
		var got := float(filled) / float(inside)
		var want := float(expect) / float(inside)
		ok(absf(got - want) < 0.04, "fill pixels at charge %.2f: %.3f of the icon, expected %.3f (+-0.04: the 1.5 px edge line is counted as fill)" % [charge, got, want])
		if charge > 0.0 and charge < 1.0:
			ok(absf(float(top_row) - level) <= 3.0, "the top edge of the fill sits at y=%d, expected %.1f (+-3 px)" % [top_row, level])
		# bottom-to-top: no fill pixel above the level, whatever the charge
		var above := 0
		for y in range(int(c.y - r) + 3, int(level) - 3):
			for x in range(int(c.x - r) + 3, int(c.x + r) - 2):
				if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r - 3.0 and _close(img.get_pixel(x, y), fill, 0.03):
					above += 1
		ok(above == 0, "no fill above the edge at charge %.2f (%d px)" % [charge, above])
		pt.free()
	# a move without a cooldown never shows a fill
	var nofill := [{"id": "bite", "name": "Bite", "move": 0, "role": "basic", "stamina": 9, "cooldown": 0}]
	var img := await _shoot_petals(vs, nofill, [0.5], ["", "", "", ""], false)
	var pt2 = Petals.new()
	pt2.view_size = Vector2(vs)
	var c2: Vector2 = pt2.bar_pos(0)
	var n := 0
	for y in range(int(c2.y) - 10, int(c2.y) + 10):
		for x in range(int(c2.x) - 10, int(c2.x) + 10):
			if _close(img.get_pixel(x, y), fill, 0.03):
				n += 1
	ok(n == 0, "no fill pixels on a move without a cooldown (%d)" % n)
	pt2.free()

func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _test_states() -> void:
	var vs := Vector2i(1280, 720)
	var mk := func(cd: int, empty := false) -> Array:
		return [{"id": "tail_strike", "name": "Tail", "move": 4, "role": "control", "stamina": 14, "cooldown": cd}] if not empty else [{"id": "", "name": "-", "empty": true, "enabled": false, "move": -1}]
	var cases := [
		["ready, no cooldown", mk.call(0), [0.0], [""]],
		["ready, with cooldown", mk.call(60), [0.0], [""]],
		["cooling 50%", mk.call(60), [0.5], [""]],
		["too tired", mk.call(0), [0.0], ["stamina"]],
		["out of range", mk.call(0), [0.0], ["range"]],
		["empty slot", mk.call(0, true), [0.0], [""]],
	]
	var crops := []
	for cs in cases:
		var img := await _shoot_petals(vs, cs[1], cs[2], cs[3], true)
		var pt = Petals.new()
		pt.view_size = Vector2(vs)
		var c: Vector2 = pt.bar_pos(0)
		pt.free()
		var cr := img.get_region(Rect2i(Vector2i(c) - Vector2i(40, 40), Vector2i(80, 80)))
		cr.convert(Image.FORMAT_L8)
		crops.append(cr)
	var worst := 1.0
	for a in cases.size():
		for b in range(a + 1, cases.size()):
			var sum := 0.0
			for y in 80:
				for x in 80:
					sum += absf(crops[a].get_pixel(x, y).r - crops[b].get_pixel(x, y).r)
			var d: float = sum / 6400.0
			worst = minf(worst, d)
			ok(d > 0.008, "greyscale: '%s' differs from '%s' (mean abs diff %.4f)" % [cases[a][0], cases[b][0], d])
	print("least greyscale difference between any two states: %.4f" % worst)

# --- sheets ----------------------------------------------------------------------------------------------------------

func _hud(vs: Vector2i, lang: String, cds: Array, conds: Array, hover := -1) -> Image:
	get_root().get_node("Game").settings["language"] = lang
	var vp := SubViewport.new()
	vp.size = vs
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var back := ColorRect.new()
	back.color = bg.lerp(Color(0.3, 0.38, 0.28), 0.5)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(back)
	var ui := GameUI.new()
	vp.add_child(ui)
	await process_frame
	ui.set_mode(Modes.ATTACK)
	ui.set_loadout_abilities(_kit())
	ui.set_cooldowns(cds)
	ui.set_conditions(conds)
	ui.set_player("Test", 70.0, 100.0, 60.0, 100.0)
	ui.quest_card.set_model({"title": "First steps" if lang == "en" else "Primeros pasos", "index": 1, "total": 4, "marks": [true, false, false, false],
		"finished": false, "step_title": "Find something to eat" if lang == "en" else "Busca algo de comer", "hint": "Follow the marker." if lang == "en" else "Sigue la marca.", "parts": []})
	ui.words.whisper("Too far to bite" if lang == "en" else "Demasiado lejos para morder")
	ui.words.set_hint("to attack" if lang == "en" else "para atacar", "1-4")
	ui.defence.centre = Vector2(vs) * Vector2(0.5, 0.55)
	ui.petals.hover = hover
	ui.petals._alpha = 1.0
	ui.petals._rise_t = 10.0
	for k in 40:
		await process_frame
	ui.petals.hover = hover
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img

func _crop_bar(img: Image, vs: Vector2i) -> Image:
	var r := Rect2i(Vector2i(int(vs.x * 0.5) - 190, vs.y - 200), Vector2i(380, 170))
	return img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())))

func _sheets() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var states := [
		["ready", [0.0, 0.0, 0.0, 0.0], ["", "", "", ""]],
		["cooling_slot1_75_slot4_25", [0.75, 0.0, 0.0, 0.25], ["", "", "", ""]],
		["tired_slot2_range_slot4", [0.0, 0.0, 0.0, 0.0], ["", "stamina", "", "range"]],
	]
	for vs in [Vector2i(1024, 600), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(3440, 1440)]:
		var img := await _hud(vs, "en", [0.5, 0.0, 0.0, 0.0], ["", "", "", ""])
		img.save_jpg(out_dir.path_join("hud_%dx%d_en.jpg" % [vs.x, vs.y]), 0.88)
	var es := await _hud(Vector2i(1024, 600), "es", [0.5, 0.0, 0.0, 0.25], ["", "stamina", "", "range"], 1)
	es.save_jpg(out_dir.path_join("hud_1024x600_es.jpg"), 0.88)
	# a strip of the bar in each state, cropped
	var tiles := []
	for st in states:
		tiles.append(_crop_bar(await _hud(Vector2i(1280, 720), "en", st[1], st[2]), Vector2i(1280, 720)))
	# the fill ladder, 0 .25 .5 .75 1 charge, slot 1
	for f in [1.0, 0.75, 0.5, 0.25, 0.0]:
		tiles.append(_crop_bar(await _hud(Vector2i(1280, 720), "en", [f, 0.0, 0.0, f], ["", "", "", ""]), Vector2i(1280, 720)))
	var w := 380
	var h := 170
	var sheet := Image.create(w * 4, h * 2, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.05, 0.07, 0.06))
	for k in tiles.size():
		sheet.blit_rect(tiles[k], Rect2i(Vector2i.ZERO, tiles[k].get_size()), Vector2i((k % 4) * w, (k / 4) * h))
	sheet.save_jpg(out_dir.path_join("states_sheet.jpg"), 0.88)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "/tmp/attack-bar"
	get_root().get_node("Game").persist_settings = false
	get_root().get_node("Game").settings["language"] = "en"
	await _test_fill()
	await _test_states()
	await _sheets()
	print("attack bar render tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
