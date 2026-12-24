extends "res://game/tests/first_quest_e2e.gd"
# EV-3 part 2: the small save / continue fixes, on the REAL island (the scene the player is in), one check set each.
#   island.save_game: (1) a queued quest reward is paid before the file is written, (2) the file never carries `paused`,
#   (3) a lost lineage is refused with words and the last good save is left as it is.
#   stage_world.drain_orders: the queue is empty afterwards and each order took one tick.
#   Continue: (4) a save the game cannot read says so on the menu (English and Spanish) and starts nothing,
#             (5) a save whose state cannot be restored says so on the island the player lands in.
# Run with an isolated user dir (it writes the Continue slot):
#   XDG_DATA_HOME=build/xdg nice -n 10 timeout 600 godot --headless --audio-driver Dummy --path godot --script res://game/tests/save_fixes_test.gd
const Scenario := preload("res://devtools/scenario.gd")
var MainMenuScript
const V_QUEST_VERB := 21

func _slot() -> String:
	return "%s/%s" % [Scenario.save_dir, Scenario.SAVE_SLOT]

func _run() -> void:
	wall_limit_s = 600.0
	MainMenuScript = load("res://game/menu/main_menu.gd")
	game = root.get_node("Game")
	root.get_node("Dev").enabled = false
	root.size = Vector2i(1280, 720)
	game.persist_settings = false
	game.settings.merge({"seed": seed_n, "first_loop": true, "island": "greybox", "grass": 0, "wild": true, "herds": true, "secrets": false,
		"quality": "low", "onboarding": 0x1ff, "language": "en"}, true)
	change_scene_to_file("res://game/main.tscn")
	if not check(await until(func(): return _scene_is("main_menu.gd"), 3000), "menu boots"):
		return _finish()
	current_scene.play_button.pressed.emit()
	if not check(await until_ms(func(): return _scene_is("island.gd")), "island boots"):
		return _finish()
	island = current_scene
	await frames(5)
	DirAccess.make_dir_recursive_absolute(Scenario.save_dir)
	for ext in [".json", ".cpstate"]:
		DirAccess.remove_absolute(_slot() + ext)

	# --- stage_world.drain_orders ---------------------------------------------------------------------------------------
	await until(func(): return tick() >= 3, 600)      # the scout is in sight at the hatch: the DNA for seeing its species is paid on the first tick, not here
	game.stage.paused = true                      # nothing consumes the queue by itself
	var t0 := tick()
	game.stage.queue_order({"verb": V_QUEST_VERB, "target": 30, "move": 7})
	game.stage.queue_order({"verb": V_QUEST_VERB, "target": 31, "move": 5})
	check(not game.stage._order_queue.is_empty(), "two reward payments wait in the queue")
	var total0 := int(state().social.dna_total)
	game.stage.drain_orders()
	check(game.stage._order_queue.is_empty(), "drain_orders: the queue is empty")
	check(tick() == t0 + 2, "drain_orders: one tick per order (%d -> %d)" % [t0, tick()])
	check(int(state().social.dna_total) == total0 + 12, "drain_orders: both rewards are paid (%d -> %d)" % [total0, int(state().social.dna_total)])
	var t1 := tick()
	game.stage.drain_orders()
	check(tick() == t1, "drain_orders with an empty queue steps nothing")

	# --- save_game: a queued reward is paid before the write; the file does not carry the pause ---------------------------
	game.stage.queue_order({"verb": V_QUEST_VERB, "target": 29, "move": 9})
	var total1 := int(state().social.dna_total)
	check(game.stage.paused, "the player's game is paused (the editor, the hatch and the pause menu do this)")
	check(island.save_game() == "", "save_game succeeds")
	check(game.stage._order_queue.is_empty(), "save_game: no order is left in the queue")
	check(int(state().social.dna_total) == total1 + 9, "save_game: the queued reward is in the world that was saved (%d -> %d)" % [total1, int(state().social.dna_total)])
	var parsed := Scenario.read(_slot())
	check(bool(parsed.ok), "the save reads back")
	check(str(parsed.dict.hash) == str(state().hash) and int(parsed.dict.tick) == tick(), "the file holds the world as it stands (hash and tick)")
	check(not bool(parsed.dict.get("time", {}).get("paused", true)), "the file does not say paused")
	check(game.stage.paused, "saving does not unpause the running game")
	var good_json := FileAccess.get_file_as_bytes(_slot() + ".json")
	var good_state := FileAccess.get_file_as_bytes(_slot() + ".cpstate")

	# --- save_game: a lost lineage is refused ---------------------------------------------------------------------------
	state().parts["lost"] = true
	var msg: String = island.save_game()
	check(msg == Strings.t("save_lost") and msg != "", "a lost lineage: save_game answers with the words '%s'" % msg)
	check(FileAccess.get_file_as_bytes(_slot() + ".json") == good_json and FileAccess.get_file_as_bytes(_slot() + ".cpstate") == good_state,
		"a lost lineage: the last good save is untouched")
	game.settings.language = "es"
	check(island.save_game() == Strings.t("save_lost") and Strings.t("save_lost").begins_with("Tu linaje"), "a lost lineage: the Spanish line")
	game.settings.language = "en"
	state().parts["lost"] = false

	# --- Continue on the menu: unreadable save --------------------------------------------------------------------------
	var sp := _slot() + ".cpstate"
	DirAccess.remove_absolute(sp)                 # the json is there, its state file is gone (a half-written or cleaned folder)
	var mm = MainMenuScript.new()
	root.add_child(mm)
	await process_frame
	game.pending_scenario = {}
	mm.continue_game()
	check(mm.notice_label.text == Strings.t("continue_failed") and mm.notice_label.text.begins_with("That save could not be loaded"), "menu: a save with a missing state file says so ('%s')" % mm.notice_label.text)
	check(game.pending_scenario.is_empty(), "menu: nothing is loaded")
	game.settings.language = "es"
	mm.notice_label.text = ""
	mm.continue_game()
	check(mm.notice_label.text.begins_with("No se pudo cargar"), "menu: the Spanish line")
	game.settings.language = "en"
	mm.notice_label.text = ""
	var f := FileAccess.open(_slot() + ".json", FileAccess.WRITE)
	f.store_string("{ not json")
	f = null
	mm.continue_game()
	check(mm.notice_label.text == Strings.t("continue_failed"), "menu: a half-written file says so")
	mm.queue_free()
	await process_frame

	# --- Continue lands on the island but the state cannot be restored -------------------------------------------------
	var bad := {"ok": true, "dict": parsed.dict, "state": good_state.slice(0, 120), "recipe": "", "path": _slot() + ".json", "error": ""}
	check(not Scenario.state_is_old(bad.state), "the cut state still looks like this version (it is the island's error path that must speak)")
	var old_island = island
	game.pending_scenario = bad
	game.enter_island("menu")
	var swapped := await until_ms(func(): return _scene_is("island.gd") and current_scene != old_island, 120000)
	check(swapped, "the island is built again for the broken Continue")
	if swapped:
		island = current_scene
		await frames(5)
		check(island.stage_ui != null and island.stage_ui.ui.words.whisper_text == Strings.t("continue_failed"),
			"island: the player is told the save could not be loaded ('%s')" % (island.stage_ui.ui.words.whisper_text if island.stage_ui != null else "no ui"))
		check(game.startup_error != "", "island: the error is also kept in Game.startup_error")
	for ext in [".json", ".cpstate"]:
		DirAccess.remove_absolute(_slot() + ext)
	game.startup_error = ""
	_finish()

func _finish() -> void:
	# the logger check of the e2e base is not used: this test provokes errors on purpose (a bad JSON, a cut snapshot)
	OS.remove_logger(log)
	print("save_fixes_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
