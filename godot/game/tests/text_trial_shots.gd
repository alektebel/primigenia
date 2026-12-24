extends "res://game/tests/first_steps_test.gd"
# Text on trial (docs/briefs/text-trial.md): the tutorial-following bot plays the prologue; at every step a still and the list of every string on screen.
#   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path godot --script res://game/tests/text_trial_shots.gd -- seed=1 mode=follow stills=<dir>
# With mode=screens it does not play: menu, settings, journal, creature picked, foe under the cursor, messages, death, lineage end, end card.
const Census := preload("res://game/tests/text_census.gd")
const Palette := preload("res://ui/palette.gd")

var rows := {}

func _hide_dev() -> Array:
	var dev = root.get_node("Dev")
	for c in dev.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for c in dev.find_children("*", "Control", true, false):
		if c.get_parent() is not Control:
			c.visible = false
	return [dev]

func _still(name: String) -> void:
	if mode == "screens" and name == "fin":
		return
	if fs != null:
		fs.hold = true
	var was: bool = game.stage.paused if game.stage != null else false
	if game.stage != null:
		game.stage.paused = true
	await frames(25)
	if ui != null:
		ui.words._floats.map(func(n): n.age = minf(n.age, 0.3))
	var skip := _hide_dev()
	RenderingServer.render_loop_enabled = DisplayServer.get_name() != "headless"
	var list: Array = await Census.take(self, skip)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(stills)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [stills, name], 0.9)
	RenderingServer.render_loop_enabled = false
	rows[name] = list
	var n := Census.total(list)
	print("  still %s: %d words in %d texts" % [name, n.x, n.y])
	var f := FileAccess.open(stills + "/words-%s.json" % mode, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "\t", false))
	f.close()
	if game.stage != null:
		game.stage.paused = was
	if fs != null:
		fs.hold = false

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "mode=menu":
			mode = "menu"
		elif a.begins_with("stills="):
			stills = a.substr(7)
	if mode != "menu":
		await super._run()
		return
	game = root.get_node("Game")
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.language = "es"
	change_scene_to_file("res://game/main.tscn")
	await until(func(): return _scene_is("main_menu.gd"), 3000)
	await frames(90)
	await _still("menu_apertura")
	if current_scene.start != null:
		current_scene.start.skip_opening()
	await create_timer(3.0).timeout
	await _still("menu")
	_finish()

func _pick_creature(test: Callable) -> int:
	for i in range(1, state().entities.size()):
		var e: Dictionary = state().entities[i]
		if not bool(e.get("dead", false)) and not bool(e.get("hidden", false)) and test.call(e):
			return i
	return -1

func _idle_screens() -> void:
	fs.skip()
	await _still("saltado")
	ui.words.drop_answer()
	await ticks(80)
	await _still("nido_sin_tutorial")
	ui.quest_card.quiet = true
	await _still("opcion_sin_linea")
	ui.quest_card.quiet = false
	for row in sui.pack_slots.rows:
		row.label.modulate.a = 0.0
	await _still("opcion_sin_nombres")
	for row in sui.pack_slots.rows:
		row.label.modulate.a = 1.0
	var sib := _pick_creature(func(e): return bool(e.get("family", false)))
	sui.select_id(sib)
	await frames(10)
	await _still("hermano_elegido")
	# the bolder options of docs/briefs/text-trial-result.md, as mocks: nothing in the game turns these on
	ui.info_card.modulate.a = 0.0
	await _still("opcion_sin_ficha")
	ui.info_card.modulate.a = 1.0
	ui.ring.choose_mode(&"befriend")
	await frames(10)
	await _still("hermano_amistad")
	sui.cancel_verb()
	ui.clear_selection()
	ui.nest_prompt.new_parts.append("púa")
	await _still("pieza_nueva")
	ui.nest_prompt.new_parts.clear()
	ui.set_paused(true)
	await frames(20)
	await _still("pausa")
	ui.open_full_menu()
	ui.menu.activate("settings")
	await frames(20)
	await _still("ajustes")
	ui.set_paused(false)
	await frames(20)
	ui.save_requested.emit()
	await frames(10)
	await _still("guardado")
	ui.words.whisper_text = ""
	ui.words._w_t = 0.0
	ui.open_view("journal")
	await frames(40)
	await _still("diario")
	ui.close_view()
	await frames(20)
	# a lost fight: the same three calls as stage_ui.gd's outcome 2
	ui.show_moment(Strings.t("pointer_defeat_alone", ["tres"]))
	ui.begin_death()
	await frames(15)
	await _still("muerte")
	ui.end_death()
	await frames(80)
	ui.words.moment_text = ""
	ui.words.whisper_text = ""
	await _duel()
	ui.end_card.show_card(14)
	await frames(30)
	await _still("tarjeta_final")
	ui.end_card.open = false
	ui.end_card.visible = false
	game.modal_open = false
	sui._lineage_ended()
	await frames(10)
	await _still("fin_del_linaje")

func _duel() -> void:
	game.stage.paused = false
	game.stage.timescale = 1.0
	for i in range(1, state().entities.size()):
		if sui.duel.has_song(i) and sui.social_blocker(i) == "" and sui.duel.begin(i):
			await ticks(12)
			await _still("canto_duelo")
			sui.duel.leave()
			await frames(30)
			return
	print("  no duel here")

func _play() -> void:
	if mode != "screens":
		await super._play()
		return
	fs = island.first_steps
	await _idle_screens()

func _report() -> void:
	if mode == "screens":
		return
	await super._report()
