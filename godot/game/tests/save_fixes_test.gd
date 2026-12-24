extends "res://game/tests/first_quest_e2e.gd"
# EV-3 part 2: the small save / continue fixes, on the REAL island (the scene the player is in), one check set each.
#   island.save_game: (1) a queued quest reward is paid before the file is written, (2) the file never carries `paused`,
#   (3) a lost lineage is refused with words and the last good save is left as it is.
#   stage_world.drain_orders: the queue is empty afterwards and each order took one tick.
#   Continue: (4) a save whose state cannot be restored goes back to the start screen, its file set aside. (The menu's side: save_slot_test.gd.)
# Run with an isolated user dir (it writes the Continue slot):
#   XDG_DATA_HOME=build/xdg nice -n 10 timeout 600 godot --headless --audio-driver Dummy --path godot --script res://game/tests/save_fixes_test.gd
const Scenario := preload("res://devtools/scenario.gd")
const V_QUEST_VERB := 21

func _slot() -> String:
	return "%s/%s" % [Scenario.save_dir, Scenario.SAVE_SLOT]

func _run() -> void:
	wall_limit_s = 600.0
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
	island.autosave.on = false                    # here only the player saves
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

	# --- save_game: a lost lineage is refused ---------------------------------------------------------------------------
	state().parts["lost"] = true
	var msg: String = island.save_game()
	check(msg == Strings.t("save_lost") and msg != "", "a lost lineage: save_game answers with the words '%s'" % msg)
	check(FileAccess.get_file_as_bytes(_slot() + ".json") == good_json,
		"a lost lineage: the last good save is untouched")
	game.settings.language = "es"
	check(island.save_game() == Strings.t("save_lost") and Strings.t("save_lost").begins_with("Tu linaje"), "a lost lineage: the Spanish line")
	game.settings.language = "en"
	state().parts["lost"] = false

	# --- Continue lands on the island but the state cannot be restored -------------------------------------------------
	var bad := parsed.duplicate(true)
	bad.dict["hash"] = "0"                        # everything the start screen checks is right; the world itself does not agree
	bad["slot"] = true
	island.autosave.on = false
	game.pending_scenario = bad
	game.enter_island("menu")
	var back := await until_ms(func(): return _scene_is("main_menu.gd"), 180000)
	check(back, "a save that does not load after all: back to the start screen, not a world built around it")
	if back:
		await frames(5)
		check(current_scene.play_button != null and not FileAccess.file_exists(_slot() + ".json"), "the file is set aside")
		check(bool(game.settings.first_loop) and str(game.settings.island) == "greybox", "the next new game keeps its own settings")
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
