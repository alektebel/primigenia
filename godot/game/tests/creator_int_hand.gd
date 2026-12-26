extends "res://game/tests/goals_test.gd"
# creator-int: the creator used by hand at the alpha's own moment (the nest, "Crece con las púas", the first spike earned), with the pointer and the keys, as pictures and a clip.
# Needs a display: xvfb-run -a, LIBGL_ALWAYS_SOFTWARE=1, --rendering-driver opengl3 --fixed-fps 60.
#   ... --script res://game/tests/creator_int_hand.gd -- state=<scenario without extension> out=<dir> [w=1280 h=720] [clip] [steps]
# steps: only what the first-steps strip says inside the creator, to a player who has the tutorial on.
# state: a world saved at the nest before that task (first_steps_test.gd dump=<file>).
var ed = null
var out := ""
var clip := false
var f := 0
var pos := Vector2(640, 360)
var held := 0
var k := 1.0                      # window pixels per canvas unit
var baking := 0                   # until this frame every frame is drawn: the pictures of the tiles are baked while the game draws

func arg(key: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return d

func fr(n := 1) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = f % 2 == 0 if clip else f < baking
		if clip and RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/clip/%05d.jpg" % [out, f / 2], .85)
		await process_frame
		f += 1

func still(what: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, what], .88)
	var s := ""
	if ed != null and is_instance_valid(ed) and ed.is_inside_tree():
		var p: Dictionary = ed.model.doc.parts[-1]
		s = "dna %s, '%s', parts %d, last %s t %.2f ang %.2f size %.2f rot %.2f, camera %.3f, hint '%s'" % [ed.dna_label.text, ed.done_button.text, ed.model.doc.parts.size(), p.type, p.t, p.ang, p.get("size", 0.0), p.get("rot", 0.0), ed._dist, ed.hint_label.text if ed.hint_label.visible else ""]
	print("STILL %d %s: %s" % [f, what, s])

func to(p: Vector2, n := 1) -> void:
	var a := pos
	for i in n:
		pos = a.lerp(p, smoothstep(0.0, 1.0, float(i + 1) / n))
		var e := InputEventMouseMotion.new()
		e.position = pos * k
		e.global_position = e.position
		e.button_mask = held
		Input.warp_mouse(e.position)
		Input.parse_input_event(e)
		await fr()

func btn(down: bool, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos * k
	e.global_position = e.position
	e.button_index = b
	e.pressed = down
	if b < 4: held = held | 1 << (b - 1) if down else held & ~(1 << (b - 1))
	e.button_mask = held
	Input.parse_input_event(e)
	await fr()

func click() -> void:
	await btn(true); await fr(3); await btn(false)

func wheel(n: int) -> void:
	for i in absi(n):
		for d in [true, false]:
			await btn(d, MOUSE_BUTTON_WHEEL_UP if n > 0 else MOUSE_BUTTON_WHEEL_DOWN)
		await fr(4)

func key(code: Key, ctrl := false) -> void:
	for d in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code; e.physical_keycode = code; e.pressed = d; e.ctrl_pressed = ctrl
		Input.parse_input_event(e)
		await fr()

func open() -> void:
	await key(KEY_E)
	for i in 60:
		if _editor() != null: break
		await fr()
	ed = _editor()
	baking = f + 60

func scr(v: Vector3) -> Vector2:
	return ed.camera.unproject_position(v) + ed.stage.global_position
func body(t: float, ang: float) -> Vector2:
	return scr(ed.view.part_anchor_at(t, ang))
func part_px() -> Vector2:                     # the middle of the last part, the copy nearer to the camera
	var best := Vector2.ZERO
	var bd := INF
	for e in ed.view.creature.parts:
		if e.index == ed.model.doc.parts.size() - 1:
			var d: float = ed.camera.global_position.distance_to(e.node.global_position)
			if d < bd:
				bd = d
				best = ed.view._screen_box(ed.camera, [e.node]).get_center() + ed.stage.global_position
	return best
func tile(id: String) -> Vector2:
	return ed.palette_buttons[id].get_global_rect().get_center()

func steps() -> void:
	game.settings["first_steps_in_tests"] = true
	island.first_steps.replay()
	await open()
	await fr(90); await still("tira_1")
	await fr(900); await still("tira_2")
	await to(tile("pua"), 25); await btn(true); await to(Vector2(560, 200), 25); await fr(10); await still("tira_3")
	await to(body(.5, .35), 25); await btn(false); await fr(90); await still("tira_4")
	await fr(900); await still("tira_5")
	quit(0)

func _play() -> void:
	out = arg("out", "/tmp/x")
	clip = "clip" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out + "/clip")
	root.size = Vector2i(int(arg("w", "1280")), int(arg("h", "720")))
	print("load '%s'" % island.load_scenario(load("res://devtools/scenario.gd").read(arg("state", ""))))
	game.stage.timescale = 1.0
	game.stage.paused = false
	await frames(60)
	k = float(root.size.x) / root.get_visible_rect().size.x
	print("canvas %s, window %s, DNA %s of %s, task %s" % [root.get_visible_rect().size, root.size, state().social.dna_balance, state().social.dna_total, fq.front()])
	if "steps" in OS.get_cmdline_user_args():
		await steps()
		return
	await to(Vector2(700, 300))
	await fr(20)
	await still("00_mundo")
	await open(); await still("01_entrando")
	await fr(60); await still("02_abierto")
	print("tiles: ", ed.palette_buttons.keys().filter(func(id): return ed.palette_buttons[id].visible))
	await to(tile("pua"), 25); await fr(25); await still("03_sobre_la_pua")
	await btn(true); await to(Vector2(560, 200), 25); await still("04_en_el_aire")
	await to(body(.45, 0.0), 25); await fr(10); await still("05_sobre_el_cuerpo")
	await btn(false); await fr(6); await still("06_al_soltar"); await fr(18); await still("07_precio"); await fr(60)
	await still("08_puesta")
	await to(part_px(), 20); await fr(10); await btn(true); await to(body(.7, .25), 35); await still("09_moviendo"); await btn(false); await fr(60); await still("10_movida")
	var hs: Dictionary = ed._handles()
	if hs.has("rot"):
		var o: Vector2 = ed.stage.global_position
		await to(hs.rot + o, 20); await fr(10); await still("11_arco")
		await btn(true)
		for i in 30:
			await to(hs.c + Vector2.from_angle(hs.a + deg_to_rad(70.0) * (i + 1) / 30.0) * hs.r + o)
		await still("12_girando"); await btn(false); await fr(20)
	await to(part_px(), 12); await wheel(8); await fr(30); await still("13_grande")
	await wheel(-14); await fr(30); await still("14_pequena")
	await key(KEY_Z, true); await fr(30); await still("15_deshacer_1")
	await key(KEY_Z, true); await fr(30); await still("16_deshacer_2")
	await key(KEY_Y, true); await fr(30); await still("17_rehacer_1")
	await key(KEY_Y, true); await fr(30); await still("18_rehacer_2")
	await to(part_px(), 15); await btn(true); await to(Vector2(1000, 170), 30); await fr(8); await still("19_quitando")
	await btn(false); await fr(5); await still("20_escalofrio"); await fr(50); await still("21_quitada")
	if not ed.palette_open:
		await to(ed.category_tabs.weapons.get_global_rect().get_center(), 20); await still("22_pestana"); await click(); await fr(15)
	await to(tile("pua"), 15); await btn(true); await to(body(.5, .4), 35); await btn(false); await fr(70); await still("23_otra_vez")
	await key(KEY_ESCAPE); await fr(4); await still("24_saliendo"); await fr(60); await still("25_mundo_igual")
	print("after leaving: open %s, DNA %s, parts %s" % [_editor() != null, state().social.dna_balance, island._genome.parts.size()])
	await open(); await fr(60); await still("26_reabierto")
	if not ed.palette_open:
		await to(ed.category_tabs.weapons.get_global_rect().get_center(), 20); await click(); await fr(15)
	await to(tile("pua"), 20); await btn(true); await to(body(.5, .35), 35); await btn(false); await fr(80); await still("27_lista")
	await to(ed.done_button.get_global_rect().get_center(), 25); await fr(10); await still("28_evolucionar"); await click()
	ed = null
	for i in 420:
		if i in [6, 60, 110, 140, 150, 165, 190, 215, 230]:
			await still("29_nacer_%03d" % i)
		await fr()
		if i > 60 and sui.hatch == null: break
	await fr(60); await still("30_mundo_nuevo")
	print("after evolving: DNA %s, parts %s, paused %s" % [state().social.dna_balance, str(island._genome.parts.map(func(p): return p.type)), game.stage.paused])
	quit(0)
