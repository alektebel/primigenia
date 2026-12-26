extends "res://game/tests/goals_test.gd"
# A266.5 (docs/briefs/alpha-shell.md): the pause screen and the picture of the controls, in the real game, with real key and mouse events.
#   godot --headless --fixed-fps 60 --path godot --script res://game/tests/pause_test.gd [-- stills=<dir>]
const Picture := preload("res://ui/controls_picture.gd")
const PauseScreen := preload("res://ui/pause_screen.gd")
const Modes := preload("res://ui/modes.gd")
const Style := preload("res://ui/style.gd")

func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	root.push_input(e)

func _tap(code: Key) -> void:
	_key(code)
	_key(code, false)
	await frames(2)

func _mouse(button: MouseButton, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = p
	e.global_position = p
	e.pressed = down
	root.push_input(e, true)

func _click(p: Vector2) -> void:
	_mouse(MOUSE_BUTTON_LEFT, p, true)
	_mouse(MOUSE_BUTTON_LEFT, p, false)
	await frames(2)

func _shot(name: String) -> void:
	if stills == "":
		return
	DirAccess.make_dir_recursive_absolute(stills)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [stills, name], 0.88)
	RenderingServer.render_loop_enabled = false

## `quick`: only the pictures, both languages (each frame of the valley costs seconds in software GL).
func _pictures() -> void:
	await _tap(KEY_ESCAPE)
	for lang in ["es", "en"]:
		ui.pause_screen.set_language(lang)
		await _shot("pausa-%s-%d" % [lang, root.size.y])
		ui.open_controls()
		await frames(2)
		ui.controls._still = true
		await _shot("controles-%s-%d" % [lang, root.size.y])
		await _tap(KEY_G)
		await _shot("controles-tecla-%s-%d" % [lang, root.size.y])
		await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)

func _play() -> void:
	game.stage.timescale = 1.0
	var ps = ui.pause_screen
	ui.clear_selection()
	await ticks(5)
	if "quick" in OS.get_cmdline_user_args():
		await _pictures()
		return

	print("== the world and its clock stop")
	await _tap(KEY_ESCAPE)
	check(ui.paused and ps.open and ps.visible and not ui.menu.open and ps.focused_id() == "continue", "Esc opens the pause screen on Continue")
	check(is_equal_approx(ui.veil.flat_now(), 0.62) and ps._a == 1.0, "nothing is animated on the key press")
	await _shot("pausa-%s-%d" % ["es", root.size.y])
	var h: String = game.stage.world.hash()
	var t: int = tick()
	var day := JSON.stringify(state().get("day", {}))
	var cam: Transform3D = game.camera.global_transform
	var dist: float = island.chase.z_target
	var bodies := {}
	for id in island.hosts:
		bodies[id] = island.hosts[id].global_transform
	var played: float = fq.played_s
	_key(KEY_W)
	_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(700, 300), true)
	_mouse(MOUSE_BUTTON_RIGHT, Vector2(700, 300), true)
	_mouse(MOUSE_BUTTON_RIGHT, Vector2(700, 300), false)
	await frames(180)
	_key(KEY_W, false)
	check(tick() == t and game.stage.world.hash() == h and JSON.stringify(state().get("day", {})) == day, "180 frames later: the same tick (%d), hash and hour" % t)
	check(game.camera.global_transform.is_equal_approx(cam) and is_equal_approx(island.chase.z_target, dist), "the camera, the wheel included, stands still")
	check(island.hosts.keys().all(func(id): return bodies[id].is_equal_approx(island.hosts[id].global_transform)), "%d bodies stand still" % bodies.size())
	check(is_equal_approx(fq.played_s, played), "the minutes of play do not run")

	print("== rows, by key and by mouse")
	ps.focus = 0                          # W above walked the focus: the screen has the keyboard
	var seen := {}
	for i in PauseScreen.ROWS.size():
		seen[ps.focused_id()] = true
		await _tap(KEY_DOWN)
	check(seen.size() == 5 and ps.focused_id() == "continue", "Down reaches the five rows and wraps")
	ps.focus = 2
	var audio = root.get_node("Audio")
	audio.set_volume("master", 0.5)
	await _tap(KEY_RIGHT)
	await _tap(KEY_RIGHT)
	check(is_equal_approx(audio.get_volume("master"), 0.6), "Right twice: volume 0.5 -> %.2f" % audio.get_volume("master"))
	var bar: Rect2 = ps.bar_rect()
	_mouse(MOUSE_BUTTON_LEFT, Vector2(bar.position.x + bar.size.x * 0.25, bar.get_center().y), true)
	_mouse(MOUSE_BUTTON_LEFT, Vector2(bar.position.x + bar.size.x * 0.25, bar.get_center().y), false)
	await frames(2)
	check(is_equal_approx(audio.get_volume("master"), 0.25), "a click on the bar: %.2f" % audio.get_volume("master"))
	var stored = preload("res://audio/audio_settings.gd").new(audio.settings.path)
	check(is_equal_approx(float(stored.values.master), 0.25), "the volume is in the settings file")
	await _click(ps.speaker_rect().get_center())
	check(audio.is_muted() and bool(preload("res://audio/audio_settings.gd").new(audio.settings.path).values.mute), "the speaker mutes, kept on disk")
	await frames(30)
	check(AudioServer.is_bus_mute(0), "and it is silent")
	await _tap(KEY_ENTER)
	check(not audio.is_muted(), "Enter on the row unmutes")
	await frames(30)
	check(AudioServer.is_bus_mute(0), "the sample is over: the paused game is silent again")

	print("== language, at once")
	await _click(ps.lang_rect(0).get_center())
	check(Strings.language() == "en" and Strings.t("continue") == "Continue" and game.settings.language == "en", "a click on English")
	await _shot("pausa-%s-%d" % ["en", root.size.y])
	_clip_all("en")
	await _tap(KEY_RIGHT)
	check(Strings.language() == "es", "Right goes to Español")
	_clip_all("es")
	await _tap(KEY_LEFT)
	await _tap(KEY_ESCAPE)
	check(not ui.paused and not ps.visible and ui.veil.flat_now() == 0.0, "Esc continues, at once")
	await ticks(3)
	check(tick() > t, "the world goes on")
	check(String(ui.quest_card.model.get("step_title", "")) == fq.quest.text_of(fq.quest.current().title, "en"), "the task card speaks English: %s" % ui.quest_card.model.get("step_title", ""))
	await _tap(KEY_ESCAPE)
	ps.set_language("es")
	await _tap(KEY_ESCAPE)
	await ticks(3)
	check(String(ui.quest_card.model.get("step_title", "")) == fq.quest.text_of(fq.quest.current().title, "es"), "and Spanish again")

	print("== the picture of the controls is the input map")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	check(ui.controls.open and not ps.visible, "Controls opens the picture alone")
	await _shot("controles-%s-%d" % ["es", root.size.y])
	await _picture()
	await _tap(KEY_ESCAPE)
	check(not ui.controls.open and ps.visible and ui.paused, "Esc goes back to the pause screen")
	await _tap(KEY_ESCAPE)

	await _esc_order()

	print("== Quit saves")
	check(ui.quit_requested.get_connections().any(func(c): return c.callable.get_method() == &"quit_game"), "Quit is wired to Game.quit_game")
	var Scn = load("res://devtools/scenario.gd")
	_drop_saves(Scn)
	check(island.autosave.on, "a new game from the start screen is saved by itself")
	check(game.save_before_quit() == "", "the save hook answers")
	check(FileAccess.file_exists("%s/%s.json" % [Scn.save_dir, Scn.SAVE_SLOT]), "the game is on disk")
	_drop_saves(Scn)

func _drop_saves(Scn) -> void:
	for x in ["json", "cpstate"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/%s.%s" % [Scn.save_dir, Scn.SAVE_SLOT, x]))

## No word outside the window, no two rows over each other, at every size a tester may have.
func _clip_all(lang: String) -> void:
	var was: Vector2i = root.size
	for px in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1366, 768), Vector2i(1024, 768), Vector2i(1920, 1200)]:
		root.size = px
		for scale in [1.0, 1.5]:
			game.settings.ui_scale = scale
			ui.pause_screen.size = ui.root.size
			ui.controls.size = ui.root.size
			var all := Rect2(Vector2.ZERO, ui.root.size)
			var rows: Array = []
			var bad: PackedStringArray = []
			for id in ui.pause_screen.content_rects():
				for r: Rect2 in ui.pause_screen.content_rects()[id]:
					if not all.encloses(r):
						bad.append(id)
					for o in rows:
						if o.intersects(r):
							bad.append("%s over another" % id)
					rows.append(r)
			var lit: Array = ui.controls.placed()
			for a in lit:
				if not all.encloses(a.rect) or not a.glyphs.all(func(g): return all.encloses(g)):
					bad.append(str(a.id))
				var w := Style.text_width(Style.font_sans(true), ui.controls.words_of(a), ui.controls.unit() * 0.42)
				if ui.controls.word_at().x - w * 0.5 < 0.0 or ui.controls.word_at().y + ui.controls.unit() * 0.42 > all.size.y:
					bad.append("word of %s" % a.id)
				if a.has("physical") and Style.text_width(Style.font_sans(true), a.label, ui.controls.unit() * 0.23) > a.rect.size.x - ui.controls.unit() * 0.14:
					bad.append("label of %s" % a.id)
				for b in lit:
					if a != b and a.has("physical") and b.has("physical") and a.rect.intersects(b.rect):
						bad.append("%s over %s" % [a.id, b.id])
			check(bad.is_empty(), "%s %dx%d signs x%.1f: nothing clipped %s" % [lang, px.x, px.y, scale, ", ".join(bad)])
	game.settings.ui_scale = 1.0
	root.size = was

func _picture() -> void:
	var by := {}
	for e in Picture.entries():
		by[e.id] = e
	for row in Picture.SHOWN:
		var ev: InputEvent = InputMap.action_get_events(row[0])[0] if InputMap.has_action(row[0]) else null
		var id := "" if ev == null else ("k%d" % ev.physical_keycode if ev is InputEventKey else "m%d" % ev.button_index)
		check(by.has(id) and by[id].marks.has([row[1], row[2]]), "%s is drawn where the input map has it (%s)" % [row[0], id])
	# what the game reads without the map must be the same key
	check(InputMap.action_get_events("guard")[0].physical_keycode == KEY_SPACE and InputMap.action_get_events("dodge_right")[0].physical_keycode == KEY_E, "Space and E, which island.gd and stage_ui.gd read directly, are the keys of the map")
	# every key a player has is in the picture or left out for a written reason
	var shown := Picture.SHOWN.map(func(r): return r[0])
	var spec: Dictionary = load("res://devtools/legend.gd").spec().actions
	for a in spec:
		var e: Dictionary = spec[a]
		if not bool(e.get("dev", false)) and not bool(e.get("hidden", false)):
			check(shown.has(a) or Picture.LEFT_OUT.has(a), "%s is shown or left out on purpose" % a)
	# another key: the picture follows
	var old: Array = InputMap.action_get_events("gift")
	for code in [KEY_V, KEY_F5]:
		InputMap.action_erase_events("gift")
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		InputMap.action_add_event("gift", ev)
		var there: Array = ui.controls.placed().filter(func(p): return p.get("action", "") == "gift")
		check(there.size() == 1 and there[0].physical == code and not Picture.entries().any(func(e): return e.get("physical", 0) == KEY_G), "gift on %s: the picture follows" % OS.get_keycode_string(code))
	InputMap.action_erase_events("gift")
	for ev in old:
		InputMap.action_add_event("gift", ev)
	await _tap(KEY_G)
	check(ui.controls.pointed == "k%d" % KEY_G, "pressing a key says its word")
	await _shot("controles-tecla-%d" % root.size.y)

func _esc_order() -> void:
	print("== the order of Esc")
	await _tap(KEY_J)
	check(ui.journal.open, "J opens the journal")
	await _tap(KEY_ESCAPE)
	check(not ui.journal.open and not ui.paused, "journal: Esc closes it, no pause")
	await _tap(KEY_T)
	check(island.process_mode == Node.PROCESS_MODE_DISABLED and not ui.pause_screen.visible, "T: the tree is read alone")
	await _tap(KEY_ESCAPE)
	check(not ui.paused and island.process_mode != Node.PROCESS_MODE_DISABLED, "tree: Esc closes it and the island goes on")
	sui.arm_verb(Modes.EAT)
	await frames(1)
	await _tap(KEY_ESCAPE)
	check(ui.verb_bar.armed == Modes.NONE and not ui.paused, "an armed verb: the first Esc drops it")
	ui.end_card.show_card(5)
	await _tap(KEY_ESCAPE)
	check(not ui.end_card.open and not ui.paused, "end card: Esc keeps playing, no pause")
	ui.begin_death(2, false)
	sui._dying = true
	sui._death_clock = 0.0
	await _tap(KEY_ESCAPE)
	check(not ui.paused and not ui.dying, "death fog: Esc skips it, no pause")
	ui.visible = false                   # what the hatch, the end of the lineage and the cinematics do
	await _tap(KEY_ESCAPE)
	check(not ui.paused, "a cinematic hides the HUD and owns Esc")
	ui.visible = true
	game.stage.debug_now({"op": 1, "id": 0, "x": 0.0, "z": 3.0})
	await ticks(3)
	sui.open_nest_editor()
	await frames(5)
	if check(sui.nest_editor != null, "the creator opens at the nest"):
		await _tap(KEY_ESCAPE)
		await frames(5)
		check(not ui.paused, "creator: Esc is its own")
		check(sui.nest_editor == null, "and it closed, nothing had changed")
	await ticks(2)
	# the fight: one press pauses although a foe is locked
	ui.marker.locked_id = 5
	var pk: bool = ui.pointer_calm
	_key(KEY_ESCAPE)
	check(pk and ui.paused, "in the pointer fight one Esc pauses, locked foe or not")
	await _tap(KEY_ESCAPE)

func _report() -> void:
	pass
