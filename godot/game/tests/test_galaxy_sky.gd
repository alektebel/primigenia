extends SceneTree
## The start-screen galaxy trial (docs/briefs/start-galaxy.md), headless:
##   godot --headless --fixed-fps 60 --path godot --script res://game/tests/test_galaxy_sky.gd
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

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _menu() -> Control:
	var m: Control = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m)
	await _frames(3)
	return m

func _close(m: Control) -> void:
	m.queue_free()
	await _frames(2)

func _run() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings["skip_opening"] = true
	game.settings["force_opening"] = false
	game.settings["reduced_motion"] = false
	game.settings["quality"] = "auto"
	var Sky = load("res://game/menu/galaxy_sky.gd")
	var m := await _menu()
	ok(m.start.sky == null and m.start.sky_mode == "off", "off by default: the start screen is today's")
	await _close(m)
	for mode in ["a", "b", "c"]:
		Sky.forced_mode = mode
		m = await _menu()
		ok(m.start.sky != null and m.start.sky_mode == mode, "%s: the backdrop is there" % mode)
		await _close(m)
	# the same field every time, and the counts per tier
	var seen: Array = []
	for t in [1, 2, 3]:
		var s: Control = Sky.new()
		s.tier = t
		var r := RandomNumberGenerator.new()
		r.seed = Sky.SEED
		var one: Array = s._points(r)
		var r2 := RandomNumberGenerator.new()
		r2.seed = Sky.SEED
		ok(one == s._points(r2), "tier %d: the same seed gives the same %d points" % [t, one.size()])
		seen.append(one.size())
		s.free()
	ok(seen[0] < seen[1] and seen[1] < seen[2], "more points on higher tiers %s" % str(seen))
	# a under today's opening: in its own pose from the start, hidden until the old galaxy leaves
	game.settings["skip_opening"] = false
	game.settings["force_opening"] = true
	Sky.forced_mode = "a"
	m = await _menu()
	var st = m.start
	st.freeze_opening = true
	st.apply_opening(1.0)
	var mat: ShaderMaterial = st.sky._light
	ok(st.galaxy != null and is_zero_approx(mat.get_shader_parameter("fade")), "a at 1 s: today's galaxy, ours hidden")
	ok((mat.get_shader_parameter("centre") as Vector2).is_equal_approx(Sky.pose("a", st.size).centre), "a during the opening: already in its pose")
	st.apply_opening(4.2)
	ok(is_equal_approx(mat.get_shader_parameter("fade"), 1.0), "a at 4.2 s: fully there")
	await _close(m)
	# c: its own move, any press ends it at once and does nothing else
	Sky.forced_mode = "c"
	m = await _menu()
	st = m.start
	ok(st.opening_active and st.galaxy == null and st._skip_hint == null, "c: its own move, not today's opening, no new words")
	ok(st._g_title.modulate.a == 0.0, "c: no text at the start")
	var focused: Control = root.gui_get_focus_owner()
	var e := InputEventKey.new()
	e.keycode = KEY_DOWN
	e.physical_keycode = KEY_DOWN
	e.pressed = true
	await _frames(20)
	root.push_input(e)
	ok(not st.opening_active and st._g_title.modulate.a == 1.0, "c: a key ends it in the same frame, no blend")
	ok(root.gui_get_focus_owner() == focused, "c: the skipping press does nothing else")
	await _close(m)
	m = await _menu()
	st = m.start
	while st._planet_loading:                 # its clock waits for the planet, which loads in real time while --fixed-fps runs ahead
		await process_frame
	await create_timer(2.6).timeout
	ok(not st.opening_active and st._g_title.modulate.a == 1.0, "c: ends by itself by 2.6 s")
	st.release()
	await _frames(2)
	ok(st.sky == null, "release frees the backdrop")
	await _close(m)
	game.settings["force_opening"] = false
	m = await _menu()
	ok(not m.start.opening_active, "c: not replayed on coming back to the menu")
	await _close(m)
	game.settings["reduced_motion"] = true
	m = await _menu()
	ok(m.start.sky.still, "reduced motion: the galaxy does not turn or shift")
	await _close(m)
	game.settings["reduced_motion"] = false
	Sky.forced_mode = ""
	print("galaxy sky tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
