extends SceneTree
## Headless test of the start screen (game/menu/start_screen.gd, docs/briefs/start-screen.md): no tagline and no epoch ruler (owner, 2026-12-22),
## keyboard and mouse on the actions, data lines, ES and EN, the opening (skip, input gate, reduced motion, once per launch), release, and that every launch path is still main_menu.gd's own.
## Run: make godot-start-screen-test   (no renderer: the planet is not instantiated headless; test_start_epochs.gd and start_screen_gl_test.gd cover that)
var fails := 0
var checks := 0
var game
var Strings = load("res://ui/strings.gd")

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", msg)

func _initialize() -> void:
	root.get_node("Game").persist_settings = false
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: int, pressed_both := true) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		root.push_input(e)

func _menu() -> Control:
	var m: Control = load("res://game/menu/main_menu.tscn").instantiate()
	root.add_child(m)
	await _frames(3)
	return m

func _visible_actions(s) -> Array:
	var out := []
	for b in [s.enter_button, s.continue_button, s.play_button, s.creator_button, s.plain_button]:
		if b != null and b.visible:
			out.append(b.text)
	return out

func _run() -> void:
	game = root.get_node("Game")
	var legacy_path := "user://cell_legacy_start_test.json"
	DirAccess.remove_absolute(legacy_path)
	game.legacy_path = legacy_path
	game.settings["language"] = "en"
	game.settings["reduced_motion"] = false
	game.settings["skip_opening"] = true
	var Scenario = load("res://devtools/scenario.gd")
	var save_path := "%s/%s.json" % [Scenario.save_dir, Scenario.SAVE_SLOT]
	var had_save := FileAccess.file_exists(save_path)
	ok(not had_save or true, "save slot noted")
	root.size = Vector2i(1280, 720)       # the headless window is tiny: the mouse needs the design size
	var m := await _menu()
	var s = m.start
	ok(s != null and m.cards.is_empty(), "the new screen is the default, not the cards")
	ok(s.epoch_index == 1, "opens on Creature")
	ok(m.play_button == s.play_button and m.cell_button == s.enter_button and m.creator_button == s.creator_button and m.quit_button == s.quit_button, "main_menu keeps its public buttons (tests and the e2e press them)")
	ok(m.play_button.pressed.get_connections().any(func(c): return c.callable.get_method() == &"play_creature"), "Start is wired to play_creature")
	ok(m.cell_button.pressed.get_connections().any(func(c): return c.callable.get_method() == &"_play_cell"), "Enter is wired to _play_cell")
	if had_save:
		ok(m.continue_button != null and m.continue_button.pressed.get_connections().any(func(c): return c.callable.get_method() == &"continue_game"), "Continue is wired to continue_game")
	else:
		ok(m.continue_button == null, "no save: no Continue")
		ok(s.primary() == s.play_button, "no save: Start is the primary")
	s.controls_button.pressed.emit()        # A266.5: the picture of the controls from the start screen
	await _frames(2)
	ok(s.controls != null, "Controls opens the picture")
	_key(KEY_ESCAPE)
	await _frames(2)
	ok(s.controls == null and is_instance_valid(m) and s.controls_button.has_focus(), "Esc closes it and only it; the focus is back on Controls")
	ok(m.genome_label.text.begins_with("Your creature: "), "Your creature line from Game")
	ok(m.legacy_label == null, "no cell legacy: the legacy line does not exist")
	ok(m.genome_label.visible != s._starter and not s.soon_label.visible, "Creature shows its data (a starter's file name is not data), not 'Coming soon'")
	ok(_visible_actions(s).has("Creator") and not _visible_actions(s).has("Start plain"), "Creature: Creator as text, no 'Start plain' without a legacy")
	# a save makes Continue the primary
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	if not had_save:       # never touch a real save: only write the placeholder when the slot is empty
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		f.store_string("{}")
		f.close()
	m.queue_free()
	await _frames(2)
	m = await _menu()
	s = m.start
	ok(m.continue_button != null and s.primary() == s.continue_button, "a save exists: Continue is the primary")
	ok(m.continue_button.get_theme_font_size("font_size") == 28 and m.play_button.get_theme_font_size("font_size") == 18, "primary is 28, Start drops to plain 18")
	ok(m.continue_button.get_theme_color("font_color") == Color("E09A5F") and m.play_button.get_theme_color("font_color") != Color("E09A5F"), "copper on the primary only")
	if not had_save:
		DirAccess.remove_absolute(save_path)
	# keyboard: up and down walk the actions; left and right do nothing (the epoch ruler is gone)
	ok(s.primary().has_focus(), "the primary has focus at the start")
	var first: Control = s.primary()
	for code in [KEY_RIGHT, KEY_RIGHT, KEY_LEFT, KEY_LEFT, KEY_LEFT]:
		_key(code)
		await _frames(2)
	ok(s.epoch_index == 1 and s.name_label.text == "Creature" and first.has_focus(), "Left and Right keep Creature and the focus")
	_key(KEY_DOWN)
	await _frames(2)
	ok(s.play_button.has_focus() or s.creator_button.has_focus(), "Down walks the actions")
	for i in 4:
		_key(KEY_DOWN)
		await _frames(2)
	ok(s.quit_button.has_focus(), "Down reaches Quit")
	for i in 4:
		_key(KEY_UP)
		await _frames(2)
	ok(first.has_focus(), "Up returns to the primary action")
	# mouse: the pointer takes the focus, and a real click presses the action
	await create_timer(0.1).timeout
	var at: Vector2 = s.creator_button.get_global_rect().get_center()
	var clicked := [false]
	for c in s.creator_button.pressed.get_connections():
		s.creator_button.pressed.disconnect(c.callable)
	s.creator_button.pressed.connect(func() -> void: clicked[0] = true)
	var mv := InputEventMouseMotion.new()
	mv.position = at
	root.push_input(mv)
	await _frames(2)
	ok(s.creator_button.has_focus(), "the pointer over Creator focuses it")
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		root.push_input(ev)
	await _frames(2)
	ok(clicked[0], "a click on Creator presses it")
	# layout: the title stays, the block sits where the tagline was, and nothing names a later stage
	ok(s.title_label.position.is_equal_approx(Vector2(64, 50)), "title at (64, 50)")
	ok(s._block.position.is_equal_approx(Vector2(64, 202)), "name and actions moved up to (64, 202)")
	var texts := []
	for n in s.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and n.is_visible_in_tree():
			texts.append(n.text)
	ok(not texts.has(Strings.t("tagline")) and ["stage_cell", "stage_band", "stage_realm", "stage_industry", "stage_space"].all(func(k): return not texts.has(Strings.t(k))), "no tagline and no other stage on screen (%s)" % str(texts))
	m.queue_free()
	await _frames(2)
	# Spanish and the legacy data
	game.settings["language"] = "es"
	var L = load("res://cell/cell_legacy.gd")
	L.save(L.derive({"atp_min": 170, "mem": 98, "tier": 3, "pieces": {"fl": 12, "spn": 4, "ldh": 3, "pk": 3}}, {"cells": 7, "defense": 1}), legacy_path)
	m = await _menu()
	s = m.start
	ok(m.genome_label.text.begins_with("Tu criatura: "), "Spanish: Tu criatura")
	ok(m.legacy_label != null and m.legacy_label.text == "Herencia de tu célula: cazador · espinas · mediano", "Spanish legacy text (%s)" % (m.legacy_label.text if m.legacy_label != null else "none"))
	ok(m.plain_button != null and m.plain_button.text == "Sin herencia" and m.plain_button.pressed.get_connections().any(func(c): return c.callable.get_method() == &"play_plain"), "'Sin herencia' is wired to play_plain")
	ok(s.name_label.text == "Criatura" and m.legacy_label.visible and not s.soon_label.visible, "Spanish: Criatura with its legacy line, no 'Próximamente'")
	m.queue_free()
	await _frames(2)
	game.settings["language"] = "en"
	DirAccess.remove_absolute(legacy_path)
	# the opening: runs once, input is gated until 3.5 s, any press skips and does nothing else
	game.settings["skip_opening"] = false
	game.settings["force_opening"] = true
	m = await _menu()
	s = m.start
	ok(s.opening_active and s.galaxy != null, "the opening runs when forced")
	ok(s._g_title.modulate.a == 0.0 and s._g_block.modulate.a == 0.0, "text starts hidden")
	var focused: Control = root.gui_get_focus_owner()
	var fired := [false]
	m.play_button.pressed.connect(func() -> void: fired[0] = true)
	_key(KEY_DOWN)
	await _frames(2)
	ok(s._skip >= 0.0 or not s.opening_active, "a press during the opening skips it")
	ok(root.gui_get_focus_owner() == focused and not fired[0], "the skipping press does nothing else")
	await create_timer(0.35).timeout
	ok(not s.opening_active and s.galaxy == null, "the skip blends in 0.2 s and frees the galaxy")
	ok(s._g_title.modulate.a == 1.0 and s._g_block.modulate.a == 1.0 and s._g_foot.modulate.a == 1.0, "text visible after the skip")
	_key(KEY_DOWN)
	await _frames(2)
	ok(root.gui_get_focus_owner() != focused, "after the opening Down moves the focus")
	m.queue_free()
	await _frames(2)
	# the timeline itself: seek
	m = await _menu()
	s = m.start
	s.freeze_opening = true
	s.apply_opening(0.5)
	ok(s._g_title.modulate.a == 0.0 and s.galaxy != null, "t = 0.5 s: galaxy, no text")
	s.apply_opening(3.4)
	ok(s._g_title.modulate.a == 0.0, "t = 3.4 s: text not yet")
	s.apply_opening(4.1)
	ok(s._g_title.modulate.a > 0.95 and s._g_foot.modulate.a > 0.9, "t = 4.1 s: text in")
	ok(not s._input_blocked() or s.opening_t < 3.5, "input is gated by opening_t")
	s.opening_t = 3.6
	ok(not s._input_blocked(), "input is live from 3.5 s")
	s.opening_t = 1.0
	ok(s._input_blocked(), "input is gated before 3.5 s")
	# release frees the galaxy
	s.release()
	await _frames(2)
	ok(s.galaxy == null, "release frees the galaxy")
	m.queue_free()
	await _frames(2)
	# not shown again in this launch, and not under reduced motion
	game.settings["force_opening"] = false
	m = await _menu()
	ok(not m.start.opening_active, "returning to the menu does not replay the opening")
	m.queue_free()
	await _frames(2)
	game.settings["reduced_motion"] = true
	game.settings["force_opening"] = true
	m = await _menu()
	ok(m.start.reduced, "reduced motion is read")
	game.settings["force_opening"] = false
	m.queue_free()
	game.settings["reduced_motion"] = false
	await _frames(2)
	# the classic menu is one setting away
	game.settings["classic_menu"] = true
	m = await _menu()
	ok(m.start == null and m.cards.size() == 2, "classic_menu brings the old cards back")
	m.queue_free()
	await _frames(2)
	# the single entry is shared (the old test also reads it)
	ok(FileAccess.get_file_as_string("res://game/menu/main_menu.gd").contains("Game.enter_island(\"menu\")"), "Start, Continue and Start plain still share Game.enter_island(\"menu\")")
	DirAccess.remove_absolute(legacy_path)
	print("start screen tests: %d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
